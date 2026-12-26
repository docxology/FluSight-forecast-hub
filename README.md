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

The CDC hosts the [upstream hub](https://github.com/cdcepi/FluSight-forecast-hub).
See the upstream guide for attribution and the [archive DOI](https://doi.org/10.5281/zenodo.22101289).


## Documentation, tests and citation

- Documentation lives under [`docs/`](docs/README.md), with the technical note in [`docs/manuscript/`](docs/manuscript/README.md).
- Tests: the R `testthat` suite in `tests/testthat/` runs via `.github/workflows/run-r-tests.yaml`, and the repository-standard contract tests in `tests/test_repository_standard.py` run via `.github/workflows/repository-standard.yml`.
- License: see [LICENSE](LICENSE) (Apache-2.0).
- Citation: see [CITATION.cff](CITATION.cff) and the [archive DOI](https://doi.org/10.5281/zenodo.22101289).
