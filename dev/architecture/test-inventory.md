# Current test inventory

Status: implemented local rollout harness; licensed execution requires another
workstation. Obsolete ArcMap tests are removed; Git history is sufficient.

| Entry point / suite | Actual coverage | Limits |
| --- | --- | --- |
| `tests/run-rollout.ps1` / `tests/harness/run.R` | Local profile selection, isolated child processes, timeouts, identity and artifact aggregation, nonzero incomplete results. | No CI/CD or publication; profiles have different meanings. |
| `tests/check-level-1-elevation.R`, `test_level_1_elevation_wrappers.R` | Existing 217 assertions covering five wrappers, old arguments/defaults/outputs and custom/blank/invalid elevation settings. | Dataset/backend calls captured; not real reports or Bridge. Source-load mode is development only. |
| `tests/check-level-1-atbx.R` | Four registered Level 1 prefixes/order/types/help/filters and external links, plus installer/diagnostic external links and no stale stored R copies. | Read-only ZIP/JSON checks cannot prove ArcGIS parses/executes the archive. |
| `tests/testthat/test_installer_contract.R` | No downloads/upgrades, reinstall policy, output preservation, wrong runtime/library/SHA/lock rejection and secret-safe diagnostics. | R boundaries mocked deliberately; real copy installation is tested separately. |
| `tests/testthat/test_rollout_core.R` | Immutable refs, manifest integrity/traversal, release gate negative cases, output ownership, redaction, failed/timed-out children. | Tiny synthetic evidence is unit testing, never real release evidence. |
| `tests/unit_python/` | Protocol checks, all twelve case identities, default/blank parameters, actual PowerShell copy/idempotence/refusal, unavailable ArcPy cannot pass. | Tiny install fixtures use an explicit fake runtime stub; no installation qualification claim. |
| `tests/harness/environment.R` | Pinned package staging, explicit FG pins after Remotes resolution, lock capture, second empty-library restore, actual installed SHA/API check and bundle manifest. | Network/build compatibility is determined by each candidate run; no guarantee across runtimes. |
| `tests/harness/fixtures.R`, `real-reports.R` | Real FileGDB/native DEM fixtures, standard/b DOCX and graph cases for all settings, complete elevation series and unchanged inputs. | Test-only subset, headless graphics device in R-only runs, manual DOCX figure review retained. |
| `tests/arcgis_pro/` | Actual ImportToolbox and registered calls in fresh licensed workers; actual runtime receipts, outputs/plots and fixture integrity; post-promotion validation. | Implemented, not verified on this workstation without ArcGIS Pro/license. |
| `install/Install-QualifiedBundle.ps1`, `Start-FGArcGISPro.ps1` | Verified side-by-side deployment, refusal to overwrite different release, process-local library selection and rollback foundation. | Pro runtime selection and launching require licensed acceptance; launcher does not rewrite Bridge's chosen R. |
| `tests/testthat/test_04b_Gradient.R` | Retained legacy test with hard-coded path, CSV side effects and no numeric oracle. | Deliberately excluded; do not use unrestricted discovery. |

`pytest.ini` discovers only offline Python tests. Licensed suites are explicitly
selected by profile. The invalid package-style `tests/testthat.R` stub is removed;
this repository has no package DESCRIPTION. All default/optional report settings
are tested independently of deployment policy.

Production `check/_check_*.R`, ArcGIS dialog validators, migration analyzer and
session tools are not independent numerical regression tests. The R install
information tool now prints allowlisted versions instead of the environment;
its stale embedded copy is removed. Bounded archive maintenance scripts validate
unchanged payloads and are not substitutes for licensed parsing/execution.

The backend's separate elevation qualification passed 216 assertions and controlled
default comparisons. These are backend results, not extra toolbox tests. Its six
broader failures remain on hold and block production qualification. See the
[release matrix](../workflows/rollout-release-acceptance.md) for exact gates and
[runbook](../../tests/README.md) for current commands. This focused harness does
not certify every historical tool or the entire accumulated backend release delta.

Local development verification on 2026-12-17 restored/verified 170 locked packages
and passed six real Word reports plus nine native-elevation graph checks. The
wrapper suite retained its 217 assertions; installer/core and Python suites add
release-policy, filesystem and negative-path coverage. Windows PowerShell 5.1
and 7 deployment tests pass, including validation of the complete real candidate
on 5.1. Bundled offline execution checks that test caches do not change payloads.
Licensed preflight returns UNAVAILABLE/exit 2 here. These are development results
from dirty source, not distribution approval or a published release.
