# Verification — FluSight-forecast-hub

Use Python 3.11 or later with pytest and PyYAML in a clean checkout.
Run the repository checks from the root.

```bash
python -m pytest -q

# when actionlint is installed
actionlint -shellcheck= -pyflakes=
```

| Surface | Verified by |
| --- | --- |
| Tests | `python -m pytest -q` |
| [API reference](api/README.md) | `python -m pytest -q tests/test_repository_standard.py::test_api_documentation` checks the hand-maintained index and local links |
| Workflows | `python -m pytest -q tests/test_repository_standard.py -k workflow` checks commit pins, unique names, Ubuntu runners, timeouts, concurrency and path filters; `actionlint -shellcheck= -pyflakes=` parses every workflow |
| Manuscript sources | files listed in `docs/manuscript/config.yaml` exist, are non-empty, and contain no unresolved placeholders |
| Documentation | `docs/` pages and local links resolve |
| Versioning | version `0.1.0` is consistent across metadata files |

## Expected results

Tests pass and the repository satisfies the required checks of
`docs/repository-standard.md`. Record exact command output when changing
results, figures, or manuscript claims.
