# FluSight fork documentation

- [Hub layout](layout.md) for forecasts, metadata, configurations, and
  observational data.
- [Archived forecast readback](readback.md) for a small local check of public
  hospitalization quantiles.
- [Technical note](manuscript/README.md) and [pinned render recipe](rendering.md).
- [Upstream season guide](upstream-season.md) and
  [existing contribution instructions](../model-output/README.md).
- [Fork backlog](TODO.md) for outstanding maintenance work, and the
  [changelog](../CHANGELOG.md) for completed work.
- [R regression tests](../tests/README.md) for the local test command and
  package requirements.

## Pinned readback inputs

The [readback guide](readback.md) can be reproduced from signed commit
`845fc2ec4436acbb25a855d4b1269a71b372875e` using these files.

| File | SHA-256 |
| --- | --- |
| [Reader script](https://github.com/docxology/FluSight-forecast-hub/blob/845fc2ec4436acbb25a855d4b1269a71b372875e/docs/examples/read_forecast.py) | `db8958a4cbc05a6849674961555bf282de3492b05e4c9ea62f6a8fcc1f7b8608` |
| [Task configuration](https://github.com/docxology/FluSight-forecast-hub/blob/845fc2ec4436acbb25a855d4b1269a71b372875e/hub-config/tasks.json) | `1d24e40548e1b4ab09743f9e205dd665060abd011f6ad6544acc757cf5321fa3` |
| [Published forecast CSV](https://github.com/docxology/FluSight-forecast-hub/blob/845fc2ec4436acbb25a855d4b1269a71b372875e/model-output/docxology-panelqr/2026-10-31-docxology-panelqr.csv) | `9e6a9339cabbd60f3eae018ebb6166a5c00ebdd4f4684e512a0e57bbaec50af9` |

- [API reference](api/README.md) — readback, validation, submission, and target-data entry points.
