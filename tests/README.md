# Optional developer deployment tests in ArcGIS Pro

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
Keep the whole result folder when reporting a problem. Figures and representative
values still need human review; execution is not scientific certification.
Also confirm the datum can be cleared in the normal tool dialog and an existing
saved call/model works when optional inputs are omitted.

See [installation help](../install/README.md) and the
[release acceptance matrix](../dev/workflows/rollout-release-acceptance.md).
The current revision is for testing, not a published production release.

## Maintainer checks without Pro

Run from the repository root with the intended installed backend:

```r
# Command line: Rscript tests/run-offline.R
# Optional development source: Rscript tests/run-offline.R /path/to/backend
```

The explicit R runner requires testthat, here, tibble, dplyr, purrr, pak, pkgbuild,
callr, jsonlite, digest and withr. Use standard R package installation for these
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
