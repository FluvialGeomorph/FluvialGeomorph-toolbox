# Getting help with FluvialGeomorph tools

For a tool problem, open [Report a tool problem](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/new?template=report-problem.yml).
Briefly describe what you expected, what happened, and the steps that trigger it.
One problem per issue helps us keep fixes and retests together.

## Which file should I attach?

| Tool or situation | Files to attach |
| --- | --- |
| **Test Reports** or **Test Elevation Reports (Developer)**: tests started, including failed tests | **Both `pytest.log` and `preparation.log`** in the run's Results folder. These contain test output/failures and setup context. Available Report diagnostic logs are included in `pytest.log`; do not attach those separately. |
| That tool failed while preparing fixtures, before tests started | **`preparation.log`** in the Results folder. |
| **Reports tools** (L1, L2, L3, Estimate Bankfull) | The one `.log` file named by **Diagnostic log:** in Messages. |
| No diagnostic log exists | Export or copy the tool's **Pro Messages**. |

For either test tool, **`test-results.xml` is an automated test summary**.
It is useful to maintainers but does not replace the requested logs.
Both test tools include the available per-report R logs inside `pytest.log`. Keep
the Results folder locally; you do not need to upload it all. Other files
such as `session.json`, `pro-session.json`, per-case logs, reports or screenshots
will be requested by name if needed. No need to choose among them yourself.

## Report logs and retests

Each supported **Reports** tool shows a run ID and **Diagnostic log:** path in ArcGIS Pro's
Messages, on success as well as failure. Open that `.log` file, review it for
restricted project information, and attach it to the issue. The log includes
relevant software versions, settings, stages and failure context, so you do not
need to collect or retype those details. A technically completed report can
still have incorrect-looking output: explain what looks wrong and optionally
attach a reviewed screenshot.

Logs preserve useful paths while masking profile accounts, UNC server names,
known secrets and project/survey text. Automated filtering cannot identify every
restricted project detail. Do not post project datasets or full reports by
default. If a small reproduction is needed, we will agree an appropriate
transfer route first.

If no log was created, choose that option in the form and attach or paste the
available Pro Messages. Failures before script entry, missing helper files, or
an unwritable log location may prevent a custom log. Other tools do not yet
have Reports logging; they can still be reported through the same form or
the general issue option.

For a fix retest, pull the identified revision, rerun the tool, and add the new
log and outcome **as a comment on the existing issue**. Keep the previous log
so we can compare attempts. Please confirm whether the output now looks right;
successful execution and correct scientific output are separate checks.

Reports diagnostics covers **Report - L1, Report - L2, Report - L3 and
Estimate Bankfull**. The obsolete ReachMetrics entry has been removed.
All four reports now complete rendering; the complete baseline awaits a retest
with corrected source metadata. Manual output/failure/cancellation review remains. A completed log
means the wrapper returned; it is not a scientific certification. Retain any
error messages in Pro even if the wrapper returned successfully—native messages
outside R condition handling may require the Pro Messages export as well.

Logs are stored in R's per-user FluvialGeomorph cache, one file per run. There is
no automatic purge of logs; keep logs associated with open issues
and remove unneeded old logs manually. Do not share internal runtime JSON files
or whole developer result folders without reviewing their contents separately.
