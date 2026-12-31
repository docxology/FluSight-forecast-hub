# API reference — FluSight-forecast-hub

This fork adds a bounded archived-forecast readback and repository-standard
integration surface on top of the CDC FluSight hub layout.

- [index.md](index.md) — readback, validation, submission, and target-data entry points with source links.
- [Readback guide](../readback.md) — public hospitalization quantile readback workflow.
- [Upstream season guide](../upstream-season.md) — challenge scope, evaluation data, and attribution.
- [R regression tests](../../tests/README.md) — testthat suite and optional dependencies.

## Maintaining the index

Edit `index.md` alongside changes to the entry points it describes. The index
is maintained by hand. To check the guide, index and local link targets,
run this command at the repository root with pytest and PyYAML installed.

```sh
python -m pytest -q tests/test_repository_standard.py::test_api_documentation
```
