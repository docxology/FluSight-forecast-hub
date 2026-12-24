# R regression tests

The `tests/testthat` suite covers forecast ingestion, Socrata target fetches,
Hubverse target vintages, archive naming, custom validation bounds, and the
weekly-summary CLI.

## Local run

Install the packages used by the suite:

- testthat, withr, dplyr, lubridate, jsonlite, purrr, stringr, readr, fs,
  here, cli, tidyr, checkmate
- hubData and hubValidations from
  <https://hubverse-org.r-universe.dev>
- forecasttools from <https://github.com/CDCgov/forecasttools>

Then from the repository root:

```sh
Rscript -e 'testthat::test_dir("tests/testthat", stop_on_failure = TRUE)'
```

Tests for the weekly-summary scripts and custom validations are skipped when
their optional dependencies (hubData, forecasttools, hubValidations, checkmate)
are unavailable. The `R Regression Tests` workflow installs all of these
packages so the suite runs in full; watch for `SKIP` lines in local output if
a package is missing.