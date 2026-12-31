"""Repository-standard sanity tests for FluSight-forecast-hub."""

import json
import re
import tomllib
from pathlib import Path
from urllib.parse import unquote, urlsplit

import yaml

ROOT = Path(__file__).resolve().parents[1]


def test_required_docs_exist() -> None:
    for rel in (
        "docs/README.md",
        "docs/repository-standard.md",
        "docs/documentation-index.md",
        "docs/verification.md",
        "docs/manuscript/config.yaml",
        "docs/manuscript/references.bib",
        "docs/api/README.md",
    ):
        assert (ROOT / rel).is_file(), rel


def test_manuscript_sections_exist() -> None:
    text = (ROOT / "docs" / "manuscript" / "config.yaml").read_text(encoding="utf-8")
    assert "files:" in text


def test_api_documentation() -> None:
    """The maintained API guide links its index and real local entry points."""
    directory = ROOT / "docs" / "api"
    for name, required in (
        ("README.md", {"index.md"}),
        ("index.md", {"../examples/read_forecast.py", "../../src/validations/README.md"}),
    ):
        page = directory / name
        links = set(re.findall(r"\]\(([^)\s]+)\)", page.read_text(encoding="utf-8")))
        assert required <= links, f"{name} is missing {required - links}"
        for link in links:
            url = urlsplit(link)
            if url.scheme or url.netloc or not url.path:
                continue
            target = (directory / unquote(url.path)).resolve()
            assert target.is_relative_to(ROOT) and target.exists(), (page, link)


def _workflow_paths() -> list[Path]:
    return sorted((ROOT / ".github" / "workflows").glob("*.y*ml"))


def _load_workflow(path: Path) -> dict:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def _action_refs(workflow: dict) -> list[str]:
    refs = []
    for job in workflow["jobs"].values():
        if "uses" in job:
            refs.append(job["uses"])
        for step in job.get("steps", []):
            if "uses" in step:
                refs.append(step["uses"])
    return refs


def test_workflow_action_pins() -> None:
    """Pin every action and reusable workflow to an immutable commit."""
    directory = ROOT / ".github" / "workflows"
    paths = _workflow_paths()
    assert paths
    for path in paths:
        workflow = _load_workflow(path)
        refs = _action_refs(workflow)
        for ref in refs:
            action, separator, revision = ref.partition("@")
            assert separator and action, (path.name, ref)
            assert re.fullmatch(r"[0-9a-f]{40}", revision), (path.name, ref)
    r_refs = _action_refs(_load_workflow(directory / "run-r-tests.yaml"))
    assert len(r_refs) == 3
    assert any(ref.startswith("actions/checkout@") for ref in r_refs)
    assert sum(ref.startswith("r-lib/actions/setup-r@") for ref in r_refs) == 1
    assert sum(ref.startswith("r-lib/actions/setup-r-dependencies@") for ref in r_refs) == 1


def test_workflow_suite_hygiene() -> None:
    """Keep one cache workflow, Linux runners, timeouts and concurrency."""
    directory = ROOT / ".github" / "workflows"
    paths = _workflow_paths()
    assert not (directory / "cache-deps.yaml").exists()
    names = []
    for path in paths:
        workflow = _load_workflow(path)
        names.append(workflow["name"])
        concurrency = workflow.get("concurrency") or {}
        assert concurrency.get("group"), path.name
        for job_name, job in workflow["jobs"].items():
            where = f"{path.name}:{job_name}"
            if "uses" in job:
                # Reusable workflow calls do not accept runs-on or timeout-minutes.
                continue
            runs_on = job["runs-on"]
            assert isinstance(runs_on, str) and runs_on.startswith("ubuntu-"), where
            timeout = job.get("timeout-minutes")
            assert isinstance(timeout, int) and 0 < timeout <= 120, where
    assert len(names) == len(set(names)), "workflow names must be unique"
    assert names.count("Build dependency cache on main branch") == 1


def test_fork_workflows_filter_paths_and_cancel_stale_prs() -> None:
    """Scope path-filtered fork checks and cancel only superseded PR runs."""
    directory = ROOT / ".github" / "workflows"
    for name in ("run-r-tests.yaml", "manuscript-validation.yml"):
        workflow = _load_workflow(directory / name)
        triggers = workflow.get("on", workflow.get(True)) or {}
        assert triggers["pull_request"]["paths"], name
        assert workflow["concurrency"]["group"] == "${{ github.workflow }}-${{ github.ref }}"
        assert (
            workflow["concurrency"]["cancel-in-progress"]
            == "${{ github.event_name == 'pull_request' }}"
        ), name
    r_workflow = _load_workflow(directory / "run-r-tests.yaml")
    r_triggers = r_workflow.get("on", r_workflow.get(True)) or {}
    r_paths = r_triggers["pull_request"]["paths"]
    assert "hub-config/**" in r_paths and "model-metadata/**" in r_paths


def test_license_metadata() -> None:
    """Match the fork's software citations to the MIT grant and REUSE map."""
    citation = yaml.safe_load((ROOT / "CITATION.cff").read_text(encoding="utf-8"))
    metadata = json.loads((ROOT / "codemeta.json").read_text(encoding="utf-8"))
    reuse = tomllib.loads((ROOT / "REUSE.toml").read_text(encoding="utf-8"))
    assert (ROOT / "LICENSE").read_text(encoding="utf-8").startswith("MIT License")
    assert citation["license"] == "MIT"
    assert metadata["license"] == "https://spdx.org/licenses/MIT"
    assert {row["SPDX-License-Identifier"] for row in reuse["annotations"]} == {"MIT"}
