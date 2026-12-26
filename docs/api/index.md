# API index — FluSight-forecast-hub

## Fork entry points

| Surface | Entry point | Contract |
| --- | --- | --- |
| Archived readback | [`docs/examples/read_forecast.py`](../examples/read_forecast.py) | Standard-library Python 3.11+ CLI reading a tracked forecast CSV and `hub-config/tasks.json`; validates columns/options/date alignment/quantile grid/count ordering and writes `output/data/archived-quantiles.json`. |
| Validation notes | [`src/validations/README.md`](../../src/validations/README.md) | Documents fork-added validation boundaries over the upstream hub configuration. |
| Submission contract | [`model-output/README.md`](../../model-output/README.md) | Forecast file naming, columns, and submission rules retained from the hub. |
| Target data | [`auxiliary-data/`](../../auxiliary-data/) and [`target-data/`](../../target-data/) | Upstream observational/target inputs and helper scripts used by the hub layout. |
| Technical note | [`docs/manuscript/README.md`](../manuscript/README.md) | Source sections and pinned render recipe for the fork technical note. |

## Validation and tests

- `python3 docs/examples/read_forecast.py` — run the local archived readback check.
- `python3 -m pytest -q tests/test_repository_standard.py` — repository-standard checks.
- `Rscript -e 'testthat::test_dir("tests/testthat", stop_on_failure = TRUE)'` — R regression suite (see [`tests/README.md`](../../tests/README.md) for package setup).

## License and citation

Repository code and fork documentation use the root MIT license (see [`LICENSE`](../../LICENSE) and [`REUSE.toml`](../../REUSE.toml)); cite via [`CITATION.cff`](../../CITATION.cff) and the archive DOI recorded in the README.
