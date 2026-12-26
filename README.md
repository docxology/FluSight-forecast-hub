# FluSight 2026–2027

This fork retains the CDC FluSight forecast-hub layout for published weekly
influenza hospitalization forecasts and related seasonal targets. The
[documentation index](docs/README.md) explains the layout, the archived
example, and how to verify and render the technical note.

- [Upstream season guide](docs/upstream-season.md) for the challenge scope,
  evaluation data, and attribution.
- [Forecast contribution instructions](model-output/README.md) for the
  existing submission contract.
- [Archived forecast readback](docs/readback.md) for a bounded local check of
  public quantile rows.

## Quick start and verification

Prerequisites: Python 3.11+ for the standard-library readback; R with the
packages listed in [tests/README.md](tests/README.md) for the testthat suite;
the technical note render additionally uses the pinned external Template
engine described in [docs/rendering.md](docs/rendering.md).

```bash
# local archived forecast readback (writes output/data/archived-quantiles.json)
python3 docs/examples/read_forecast.py

# repository-standard Python checks
python3 -m pytest -q tests/test_repository_standard.py

# R regression suite
Rscript -e 'testthat::test_dir("tests/testthat", stop_on_failure = TRUE)'
```

Render the technical note with the pinned Template checkout and stage commands
in [docs/rendering.md](docs/rendering.md). See [docs/api/README.md](docs/api/README.md)
for the entry-point reference and [CHANGELOG.md](CHANGELOG.md) for fork changes.

The CDC hosts the [upstream hub](https://github.com/cdcepi/FluSight-forecast-hub).
See the upstream guide for attribution and the [archive DOI](https://doi.org/10.5281/zenodo.22101289).


## Documentation, tests and citation

- Documentation lives under [`docs/`](docs/README.md), with the technical note in [`docs/manuscript/`](docs/manuscript/README.md).
- Tests: the R `testthat` suite in `tests/testthat/` runs via `.github/workflows/run-r-tests.yaml`, and the repository-standard contract tests in `tests/test_repository_standard.py` run via `.github/workflows/repository-standard.yml`.
- License: see [LICENSE](LICENSE) (Apache-2.0).
- Citation: see [CITATION.cff](CITATION.cff) and the [archive DOI](https://doi.org/10.5281/zenodo.22101289).
