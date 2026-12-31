# Testing

Tests live under `tests/` and run with:

```bash
python -m pytest -q
```

CI in `.github/workflows/` invokes the test suite. The fork's pull-request
checks are `repository-standard.yml`, `manuscript-validation.yml`, and
`run-r-tests.yaml`; the path-filtered checks cancel superseded pull-request
runs on the same ref. The upstream hub maintenance and validation workflows
are retained and use Ubuntu runners, and every workflow pins its actions to a
full commit.

Keep tests deterministic, offline, and based on real files or crafted
temporary fixtures.
