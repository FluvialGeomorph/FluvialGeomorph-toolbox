# Current test inventory

| Entry point | Coverage | Limits |
| --- | --- | --- |
| Install > Test Reports | Four supported Reports with preset native-feet Word runs; optional one-report selector; actual registered GP calls, completed diagnostics/runtime/source checks, valid Word body figures, unchanged fixtures. Primary pytest.log includes per-report R logs. | Requires licensed Pro and opt-in fluvgeodata; latest licensed run: all four render, but stale source-manifest checks fail; complete artifact/integrity checks await the corrected-manifest retest. Optional maps are off. No metre/datum or scientific certification; manual failure/cancellation and visual review remain. |
| Install > Test Elevation Reports (Developer) | Four registered tools times feet/default NAVD88, metre/custom and metre/blank; actual Bridge, package identity, native graph series/labels, DOCX figures, unchanged fixtures. | Optional developer workflow; requires licensed Pro and opt-in fluvgeodata; manual figure/value and saved-call review remains. |
| `tests/run-offline.R` | Explicit wrapper, installer/core and read-only archive suites. | Maintainer runner; no Pro and no network installation. |
| `test_level_1_elevation_wrappers.R` | Five wrappers, old arguments/defaults/outputs, custom/blank/invalid settings; 217 original assertions. | Captured data/backend calls rather than real report rendering. |
| `test_bootstrap.R`, `test_installer_contract.R` | Explicit repositories, binary pak bootstrap, retained failure causes, joint pins, bounded reinstall/retry, absent tools, single install target with multiple search libraries, runtime diagnostics and privacy filtering of native output/conditions. | Installation calls mocked; real installation acceptance is separate. |
| `tests/check-installer-live.R` | Opt-in pak helper bootstrap and released-pak sf binary install/reinstall with fresh caches, one worker and CRAN-only repositories; actual repository probes and four pinned FG plans; real-installer new-library mode detects ambient packages. All modes retain filtered subprocess logs. | Network required; bootstrap/binary modes are component checks. Missing Bridge or dirty R_HOME cannot count as a clean FG installation pass. No licensed Pro claim. |
| `test_rollout_core.R` | Fresh child failures/timeouts, credential redaction and fixture integrity helpers. | Synthetic unit cases are not release evidence. |
| `test_report_diagnostics.R` | Per-run logs/JSON, privacy, nested causes, early/missing-package evidence, failure/cancellation, write failure, repeated runs, lgr cleanup, source identity/line endings, issue-form structure, per-tool registered parameter/privacy/header maps, complete L2/L3/Estimate argument forwarding and original failure propagation, active-tool archive baselines, and real FileGDB payload preservation during read-only header inspection. | R-only adapter tests; actual Pro/Bridge severity, cancellation, native C-stack messages and visual reports require licensed qualification. |
| `tests/check-level-1-atbx.R` | Parameter order/types/defaults/help, external links, stored-copy removal and installation/test definitions. | ZIP/JSON checks cannot prove Pro parses/executes the archive. |
| `tests/unit_python/` | Reports presets/required parameters, all/single selection, real tool dispatch, partial-log collection, source/runtime/output rejection and fixture integrity; native-series checks, runtime identity, default/blank parameters, orchestration failures/unavailable Pro, archive update boundaries. | ArcPy is mocked in offline tests. |
| `tests/harness/fixtures.R`, `real-reports.R` | Disposable FileGDB/native DEM data, real standard/b Word reports and graphs with installed backend. | R-only runs use a headless device; fixtures do not qualify dimensions producers or terminal sections. |
| `tests/testthat/test_04b_Gradient.R` | Retained legacy test with external hard-coded input and side effects. | Excluded from explicit discovery; do not run unrestricted testthat discovery. |

The Pro test tool uses the existing Pro Python environment and ArcPy; pytest
runs the offline Python suites. Offline/Pro tests do not install packages;
only the explicit optional maintainer live-install mode does. Obsolete ArcMap
scripts are removed; Git history provides recovery.

Backend elevation qualification previously passed 216 assertions and controlled
default comparisons. These remain backend evidence, not additional toolbox tests.
Broader backend failures stay on hold. See [release acceptance](../workflows/rollout-release-acceptance.md).
Licensed installer/elevation-suite success is recorded in the release matrix.
Level 1 automated licensed execution and fixture/log review pass; remaining
manual/failure/cancellation checks are open. Diagnostics is now implemented for
L2, L3 and Estimate Bankfull; their licensed qualification is pending. This
development workstation has no Pro/license.
