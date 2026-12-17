# Local release acceptance

Status: local gate implemented; production release **not qualified**. Read the
[purpose](../goals/project-purpose.md), [harness contract](../features/rollout-test-harness.md)
and [command runbook](../../tests/README.md). No GitHub CI/CD or automatic
publication. Other fluvgeo fixes remain on hold.

## Acceptance matrix

All evidence must identify the same immutable toolbox tree, backend commit,
bundle and dependency lock. Development passes from dirty source are useful but
cannot qualify distribution. A push or GitHub release alone is not acceptance.

| ID | Required evidence | Current disposition |
| --- | --- | --- |
| GOV-01 | Accepted local harness/bundle scope and declared base-profile adoption. | Owner accepted; implemented locally. Organization catalog is not modified. |
| SRC-01 | Clean toolbox commit and exact backend/sibling pins; complete delta since prior stable release reviewed, including versions, NEWS and licenses. | Pending clean candidate and maintainer delta review. The elevation suite cannot certify all accumulated backend features. |
| ENV-01 | Target R/Pro/Bridge combination is approved for staff use; incompatible installers report required/detected R and stop before copying. | Local guard/tests implemented. Actual USACE-approved target matrix must be recorded before production qualification. |
| DEF-01 | Four original parameter prefixes/defaults preserved; optional ft/m and datum settings appended; six report/install tools use external R only. Unrelated archive entries unchanged. | Read-only checker and bounded archive maintenance implemented. Pro parsing remains licensed acceptance. |
| WRP-01 | All five wrappers preserve original arguments/outputs and feet/NAVD88 defaults; custom/blank datum and invalid settings. | Existing 217 assertions retained in offline profile. |
| INS-01 | No active-library download/upgrade; qualified copy is verified, idempotent and refuses a different existing deployment. Unsafe reinstall directs to a new directory. | R contract and real PowerShell filesystem tests implemented. |
| INS-02 | Fresh SHA-pinned install, lock capture and second empty-library restore; actual package metadata and backend API match. | Development exercise passed with 170 locked packages; real bundle validation also passed under Windows PowerShell 5.1. Rebuild/requalify clean source for release. |
| FIX-01 | Pinned legacy data, reproducible feet/metre fixtures, exact source counts, selected sections, expected values and payload integrity. | Builder/declaration implemented. Test declarations do not establish a datum. |
| RPT-01 | Real installed-backend standard/b reports in all three scenarios with local maps, valid embedded figures and graph elevation series. | Development run passed all six reports and nine graphs; body figures, full elevation series and source payload integrity checked. Not a licensed or production qualification. |
| PRO-01 | Real delivered .atbx resolves scripts through actual Bridge and selected R/library/SHA. Witness actual GUI launcher/validation/tool execution separately. | Twelve-case Pro-Python automation implemented, unverified here: no Pro/license. GUI startup is a required manual review flag. |
| ELEV-FT | Four tools, defaults omitted: native feet, NAVD88 labels and representative figures. | Licensed case set `feet/*`; pending licensed run. |
| ELEV-M | Four tools, native metres/custom datum: raw and local smoothed elevations display metres. | Licensed case set `meters/*`; pending licensed run. |
| ELEV-BLANK | Four tools, native metres/blank datum: no NAVD88 or invented reference. Actual Bridge blank behavior must pass. | Licensed case set `blank/*`; pending licensed run. |
| SAFE-01 | Disposable fixture copies unchanged; real runtime receipts; no analyst package upgrades or credential dumps. | Implemented checks; licensed fixture/runtime evidence remains required. |
| BACK-01 | Full backend tests AND completed package check, no unresolved errors/failures, review of warnings and full release delta. | BLOCKED: six known failures remain unresolved and on hold. Do not relabel as expected passes. |
| ROLL-01 | Maintainer restores the previous qualified bundle and runs a representative feet report, retaining both environments. | Manual witnessed rollback evidence required. |
| LIVE-01 | Explicitly selected published stable tag matches candidate SHA; real GUI validation and feet report pass after restart. | Future post-promotion licensed run, required before distribution. Older approved baselines may qualify without following latest. |
| DIST-01 | Local gate passes with `-Distribution`, all artifacts agree, payload licensing reviewed. | Pending all preceding evidence. No publication performed by harness. |

## Maintainer procedure

1. Review the requested scope and all changes since prior stable versions. Keep
   unrelated backend fixes held. A release remains blocked until the backend's
   separate failures and package-check disposition are resolved under later scope.
2. Commit only reviewed candidate source when authorized, then build from a clean
   checkout. Pin every FG package SHA and the supported Bridge version. Retain the
   previous known-good bundle. Do not select a moving main/tag in configuration.
3. Run candidate preparation, bundled offline checks and the licensed profile.
   Review warnings and actual reports/figures. No missing/skipped/unavailable case
   can qualify release. Record tested R, Pro, Python, Bridge and Pandoc versions.
4. Complete review/backend evidence from the false-by-default templates. Attach
   real hashed logs, report review and rollback evidence; do not merely edit PASS
   into a summary. Run the local pre-promotion gate.
5. Only under separate publication authorization, tag/publish the exact tested
   backend and compatible toolbox source. Never move a published tag to repair a
   failed rollout. GitHub is a distribution channel, not an auto-deployment trigger.
6. Run `live-install -ReleaseTag <exact-stable-tag>`, then the distribution gate. Ship the exact bundle directory
   with the resulting qualification JSON. ZIP transport is optional; extraction
   must preserve every payload. Do not rebuild/resnapshot after qualification.
7. Install side by side and launch explicitly. For rollback, close Pro completely,
   launch the previous qualified bundle and verify a representative report. Never
   overwrite a loaded R library. Failed acceptance stops distribution.

The gate validates evidence consistency, not human truthfulness or universal
scientific correctness. Manual figure review, broader feature review and rollback
remain explicit responsibilities. Qualification on one runtime is not approval of
an untested Pro/R/Pandoc combination. The registered four-tool matrix is twelve
cases; the standard R report companion is tested separately in candidate mode.
