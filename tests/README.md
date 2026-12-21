# Optional developer deployment tests in ArcGIS Pro

## Maintainer Windows binary checks

The [manual backend binary plan](../dev/workflows/windows-binary-release-plan.md)
uses standard R builds and the existing pak installer. Focused tests are
`tests/testthat/test_windows_binaries.R` and the existing bootstrap/installer
tests. Reuse `tests/check-installer-live.R` for maintainer checks; there is no
new catalog, backend builder or fixture test platform. Normal source mode is
still active until real release URLs are supplied and tested. Before binary
adoption, exercise the actual FG installer/reinstall and a representative report
on approved Windows/R/Bridge/Pro without Rtools. Linux deployment is unchanged.

## Test Reports

Pull the checkout and refresh/reopen the toolbox in Pro. Run **Install > Test
Reports**, leave **Report to test** set to **All Reports**, and optionally choose
a results folder. This runs the real L1 b, L2 b, L3 and Estimate Bankfull tools
with preset disposable data, so no report parameters need to be entered.
Select one report in the dropdown for a focused retest.

The optional developer data must already be installed (Install R Packages >
Include developer test data). The test tool never installs packages. If that
data is already present, no package reinstall is required for this new tool.

Messages shows the active case, live output and elapsed heartbeats while quiet.
Cases run sequentially, each with a 20-minute limit. A new results folder is
created every time. PASS requires all selected cases, valid Word reports with
body figures, completed diagnostics from the expected code/runtime and unchanged
fixture files. No skipped or missing required cases can pass.

For troubleshooting or a new issue, review and attach **both `pytest.log` and
`preparation.log`** from that run's Results folder. `pytest.log` includes the
available per-report R logs, including partial logs when a case fails; no
separate Report logs are needed. If preparation failed before tests started,
attach **only `preparation.log`**. If no log exists, export **Pro Messages**.
**`test-results.xml` is only the automated summary; do not upload the whole folder.**
Retests belong in the existing issue.

Review Word products under `licensed/cases/Reports/<tool>/` within the Results
folder. The baseline uses native feet, three historical surveys and the existing
report-test presets. Optional aerial, elevation and cross-section maps are off;
the full original riffle data is retained for Estimate Bankfull. This checks
routine execution/logging, not all options or scientific correctness. Keep the
existing Test Elevation Reports tool for metre/datum and graph checks. Manual
output, controlled failure and cancellation checks remain separate.

The first licensed run passes L1 and L3. L2's line/point selection and Estimate's
missing kableExtra dependency are repaired for retesting. Pull the fix, run
Install R Packages with Reinstall FG packages unchecked, restart Pro, then run
Test Reports again. Existing developer data can be reused; it does not need to
be reinstalled. Submit both logs as described above. Manual output review and
controlled failure/cancellation qualification remain separate.

## Level 1 Report diagnostics pilot

Pull the current toolbox and refresh its catalog connection. No new packages or
package reinstall are required for this pilot. Run **Reports > Report - L1**
normally and find **Diagnostic log:** in Messages. Both successful and failed
runs get one `.log` file in R's per-user cache. Review it before sharing; follow
[Getting help](../.github/SUPPORT.md). The other supported Reports are now
instrumented; see their verification checklist below.

For the licensed pilot test:

1. Run a representative feet/default report and a meters/`NONE` report. Review
   the DOCX/figures and confirm inputs/output paths remain compatible. Messages
   should identify the run, loaded fluvgeo version, stages and log path.
   The latest issue #54 twelve-case suite and fixture checks already pass.
   Retain the full fixture hash check on subsequent relevant runs; a missing
   `.spx` must not be ignored. Vector diagnostics now use explicit read-only GDAL summaries, with
   unavailable metadata recorded when that API is unsupported.
2. Open each log. Look for the source manifest and current-file matches, start/
   loaded/final package identities, safe settings, header metadata and the END
   record. Check useful paths remain while accounts, servers and project/survey
   text are masked. The final JSON block is the final runtime/outcome snapshot;
   earlier snapshots deliberately say incomplete while the run was active.
3. Induce a safe, disposable rendering failure, for example a temporary test
   output directory without write access. Preserve the original error, Pro's
   failed result, last stage and log. Do not modify real project data. Pro may
   reject an invalid input before calling R; use exported Pro Messages if no log
   can be created. Separately cancel a disposable run to check the log is
   cancelled or visibly incomplete, never completed.
4. Run again in the same Pro session. Check messages are not duplicated, report
   outputs are still correct and the previous log remains available. If C-stack
   messages recur, keep **both** the reviewed log and Pro Messages: native
   messages outside R conditions may not reach the custom log.
5. Open [Report a tool problem](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/new?template=report-problem.yml)
   and check the form/attachment guidance. For an existing issue, attach the new
   reviewed log in a comment instead. No new issue is required for a clean test;
   report the run ID, result and visual review in the existing discussion.

`completed` means the R wrapper returned, not scientific certification or proof
that an existing output file is fresh. Abrupt termination may leave no footer.
This workstation cannot qualify Bridge severity routing, cancellation or the
licensed report output; those checks belong on the licensed Pro computer.

## Existing elevation acceptance suite

Regular users do not need this suite or the heavy fluvgeodata fixtures. Follow
the [normal upgrade steps](../install/README.md) and run a report from your own
project. This checklist is for maintainers validating a deployment.

If **R Session Info** works, Bridge setup is complete.

1. Update this repository on your Pro computer and refresh/re-add its toolbox.
2. Run **Install > Install R Packages** with **Include developer test data**
   checked; leave **reinstall** unchecked.
3. Restart Pro normally.
4. Run **Install > Test Elevation Reports (Developer)**. The results folder is optional.
5. Watch **Messages** for case numbers, tool stages and elapsed-time messages
   every 30 seconds while a child is quiet. A successful run reports
   **PASS: all 12 tool/scenario cases**. Each case has a 20-minute limit;
   these limits are safeguards, not expected runtimes.
6. Open the generated Word reports and PNGs. Then check an existing project with
   the new settings left at their defaults.

The verification tool discovers Pro's actual R and Python, creates disposable
Cole Creek fixtures, and calls the four registered report/graph tools for:

| Scenario | Native elevation units | Datum label |
| --- | --- | --- |
| Existing defaults | Feet (`ft`); optional inputs omitted | NAVD88 |
| Native metre data | Metres (`m`) | Test project reference |
| Native metre data, unknown reference | Metres (`m`) | Blank |

It checks actual Bridge execution, installed package identity, graph labels and
all plotted elevation values, Word report figures and unchanged fixture inputs.
Each case runs in a fresh Python worker. No analyst data is touched and the test
never installs or updates packages. The existing Pro Python environment supplies
pytest. A failed preparation or case is reported as a failure;
missing Pro/licensing cannot count as a pass.

Graph cases save directly to `plot.png` without opening transient graphics
windows. Ordinary graph tools still display their plots normally. The automated
blank-datum case passes the explicit `NONE` keyword: ArcPy treats `""`, `None`
and `"#"` as requests for an optional parameter's default. You can also enter
`NONE` in the normal datum field to omit an unknown reference; the old default
remains NAVD88. Verify ordinary dialog clearing separately.

Results include `preparation.log`, `session.json`, `test-results.xml`, and
per-case logs, runtime records, DOCX/PNG outputs. The tool prints their location.
Preparation, pytest and case logs are flushed as output arrives, including
partial output and timeout context when a child fails. A datum mismatch includes
expected and actual settings. The first `Results:` message identifies the run
folder; preserve it outside Pro's scratch folder when needed. Review copies of
completed Word reports while a run is active to avoid locking its output files.
Keep the whole result folder locally. For troubleshooting, review and attach
**both pytest.log and preparation.log**, or **only preparation.log** if
fixture preparation failed before tests started. Available per-report R
diagnostics are included in pytest.log; no separate Report logs are needed. **test-results.xml is an automated summary, not the primary diagnostic
log.** Do not upload session JSON, fixture folders or generated reports unless
the maintainer asks for a specific additional file. If no log exists, export Pro
Messages. Figures and representative
values still need human review; execution is not scientific certification.
Also confirm the datum can be cleared in the normal tool dialog and an existing
saved call/model works when optional inputs are omitted.

See [installation help](../install/README.md) and the
[release acceptance matrix](../dev/workflows/rollout-release-acceptance.md).
The current revision is for testing, not a published production release.

## Remaining Reports diagnostics verification

Diagnostics is implemented for all four supported Reports: L1, L2, L3 and
Estimate Bankfull. ReachMetrics was obsolete and has been removed with owner
approval. The normal tools retain their parameters, defaults and backend calls;
no package reinstall is required for this logging change. Pull the complete
checkout, including the `.atbx` and `report/` folder, and refresh/reopen the
toolbox so Pro reads the changed archive and external execution links.

The existing **Test Elevation Reports** tool exercises L1 and three Graphs.
The new **Test Reports** tool exercises all four supported Reports. To qualify
the three additions in licensed Pro:

1. Run **Install > Test Reports** for the repeatable preset baseline described
   above. Also use a small, known project for representative normal tool runs;
   reuse Geoprocessing History to avoid retyping their parameters.
2. Confirm a run ID, stage messages and **Diagnostic log:** path appear. Review
   the output, then attach **that one `.log` file** with the result to the issue.
   Keep other outputs locally unless a specific file is requested.
3. Check the log identifies the correct tool, source matches, runtime, input
   names/settings, dataset headers and requested output. L2, L3 and Estimate
   do not expose native vertical settings: unknown/not declared is deliberate.
4. Exercise a controlled render failure and cancellation on disposable outputs
   when practical. Preserve the original error/severity. If a failure occurs
   before script entry, attach exported Pro Messages instead. If native errors
   appear despite a completed log, attach both the log and Pro Messages.
5. Repeat a normal run and confirm a new independent log. Review paths and
   project privacy before public upload. Compare actual report content separately
   from execution status; existence alone does not prove a fresh/correct report.

Automated offline forwarding/privacy/failure checks pass; these steps are still
pending on the separate licensed computer. The remaining L1 manual and native
C-stack acceptance gaps are not silently marked complete by this extension.

## Maintainer checks without Pro

Run from the repository root with the intended installed backend:

```r
# Command line: Rscript tests/run-offline.R
# Optional development source: Rscript tests/run-offline.R /path/to/backend
```

The explicit R runner requires testthat, here, tibble, dplyr, purrr, pak, pkgbuild,
callr, jsonlite, digest, withr, yaml, zip and lgr. lgr is needed for development tests
of the optional adapter; it is not required by the report at runtime. Use standard R package installation for these
development dependencies. It runs the five-wrapper default/custom/blank/invalid
checks, installer/core tests and read-only archive checks. Do not run unrestricted
testthat discovery: the retained gradient script has hard-coded external inputs
and writes beside them.

Offline Python checks use `python -m pytest tests/unit_python -q`. Licensed
tooling uses pytest and ArcPy from the Pro Python environment.
`tests/harness/real-reports.R` retains installed-backend standard/b report
and graph checks for fresh-child R runs. These complement the four actual tool
entry points exercised by the Pro tool.

Tests run locally; there is no GitHub CI/CD. See the
[test inventory](../dev/architecture/test-inventory.md) for coverage limits.

For optional maintainer network checks, run
`Rscript --vanilla tests/check-installer-live.R probe` from the toolbox root.
It checks the actual repository indexes and all normal/developer, retry/reinstall
dependency plans against the selected FG references, including legacy Remotes.
It saves plans and a complete subprocess log in R's user-cache directory; it
does not install FG packages or qualify Pro execution.

`Rscript --vanilla tests/check-installer-live.R bootstrap` checks the issue #51
fix with the real pak subprocess, fresh package/metadata caches and an empty
helper library. It verifies that only the selected CRAN repository is active,
then installs, retries and reinstalls here and its required dependency. It also
exercises the actual pkgbuild helper install and real compile probe with multiple
R search libraries and a single user-library target, and checks that an inherited
enabled Bioconductor setting is restored afterward. This component test requires
approved build tools but has no Bridge dependency and does not qualify a complete FG
installation. Like the other live checks, it retains a subprocess log using the
installer's privacy filter before text is written to disk. Ambient-package
detection records a count, not the workstation's unrelated package inventory.

`Rscript --vanilla tests/check-installer-live.R binary` installs released binary
pak from the selected CRAN repository into the disposable test library, then
uses pak to install and explicitly reinstall the Windows sf binary and required
dependencies with one worker. It exercises native binary extraction/replacement
without a custom retry controller or Bridge dependency. It does not qualify Pro.

`Rscript --vanilla tests/check-installer-live.R install` runs the real installer
in a new user library in a fresh child process. Use `install-developer` only when
fixture installation is intended. An optional second argument chooses the result
folder. The child retains only the test library and R's base library, records
third-party packages in R_HOME/library and refuses a clean PASS if any are
present. Missing Bridge/build tools are failures, never skipped prerequisites.
Use a vanilla organization-approved R installation for clean-install acceptance.
Keep the complete subprocess log, including failures. Repeat the normal Pro
installer on an existing installation and test saved calls with the appended
repository input omitted as part of licensed acceptance.
