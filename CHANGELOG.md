# Changelog

Completed work for the FluSight Forecast Hub fork. Upstream contributions are
recorded in the upstream repository's history.

## [Unreleased]

### Fixed

- Align the citation, CodeMeta and README license with the MIT grant.
- Pin the three actions in the fork's R regression workflow to full commits.
- Check the maintained API guide and index links through the compliance
  profile and the repository-standard tests.
- Consolidate the duplicate dependency-cache workflows, move the upstream
  archive, pull and target-data jobs from macOS to Ubuntu, pin every workflow
  action to a full commit, and add timeouts, concurrency and path filters
  across the workflow suite.

## [0.1.0] - 2026-12-26

### Added

- Docxology public-repository standard compliance surfaces (docs/, docs/manuscript/, docs/api/, guides, verification, citation metadata and repository-standard CI).

## Audit remediation — round 2 (2026-12-24)

- Added `FluSight-equal_cat` to the ensemble pull list (issue #20).
- Added deterministic `$order`, duplicate-key detection, and a page limit to
  Socrata target fetches (issue #16).
- Weekly summaries now read the target-data vintage corresponding to
  `--reference_date`, and the ED generator accepts `--truth_data_path`
  (issue #17).
- Added a GitHub Actions workflow that runs the R `testthat` regression suite
  (issue #18).
- Replaced the stale fork backlog with a pointer to this changelog (issue #19).

## Audit remediation — round 1 (PR #15)

- FS-001: Forecast ingestion fails closed and always writes the diagnostic
  report.
- FS-002: Socrata target fetches paginate without silent row ceilings.
- FS-003: Hubverse target generation is idempotent across release vintages.
- FS-004: Hospital plausibility bound matches the configured fraction.
- FS-005: Archive filenames use each dataset's own latest date.
- FS-006: Weekly-summary scripts parse their documented CLI arguments.