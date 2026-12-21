# Getting help with FluvialGeomorph tools

For a tool problem, open [Report a tool problem](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/new?template=report-problem.yml).
Briefly describe what you expected, what happened, and the steps that trigger it.
One problem per issue helps us keep fixes and retests together.

**Report - L1** now shows a run ID and **Diagnostic log:** path in ArcGIS Pro's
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
have this pilot's logging; they can still be reported through the same form or
the general issue option.

For a fix retest, pull the identified revision, rerun the tool, and add the new
log and outcome **as a comment on the existing issue**. Keep the previous log
so we can compare attempts. Please confirm whether the output now looks right;
successful execution and correct scientific output are separate checks.

Reports diagnostics currently covers **Report - L1 only**. A completed log
means the wrapper returned; it is not a scientific certification. Retain any
error messages in Pro even if the wrapper returned successfully—native messages
outside R condition handling may require the Pro Messages export as well.

Logs are stored in R's per-user FluvialGeomorph cache, one file per run. The
pilot does not automatically purge logs; keep logs associated with open issues
and remove unneeded old logs manually. Do not share internal runtime JSON files
or whole developer result folders without reviewing their contents separately.
