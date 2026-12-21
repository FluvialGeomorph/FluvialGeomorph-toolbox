# Local release acceptance

Maintainers use the [short Pro checklist](../../tests/README.md). This matrix governs the
Level 1 elevation rollout; it does not authorize publication or resume held
backend fixes. Analysts use ArcGIS Pro tools. Maintainers run development tests
locally; no GitHub CI/CD is introduced. Regular users need only the normal
installer and a representative report. Developer data and acceptance testing are
optional for users, while maintainers retain the release checks below.

The accepted Windows-only no-Rtools goal has separate
[accepted requirements](../features/windows-binary-installation.md) and a
[release/installer implementation plan](windows-binary-release-plan.md).
The source-install evidence below does not qualify that future binary path.
Before a release claims normal installation needs no Rtools, satisfy the new
no-toolchain acceptance matrix for every declared supported target. Linux Shiny
deployment is unchanged. No binary publication is authorized by this plan.

| Check | Acceptance evidence |
| --- | --- |
| Source pairing | Reviewed toolbox revision and selected FG source refs or binary release URLs in `install/package-refs.R`; include the elevation API and exclude held working-tree changes. |
| Backend distribution | Manually publish standard Windows package ZIPs alongside backend source releases. Adopt exact URLs only after clean-machine testing; current source commit pins remain temporary. No custom artifact/build framework. |
| Installation | Run Install R Packages on a clean writable test library with the supported organization-approved R/Pro/Bridge combination; detect ambient third-party packages. Verify Posit default/approved override, retained original index/download errors and log path, missing build tools, binary/source selection, exact FG identities with legacy Remotes, retry and explicit reinstall. Repeat on an existing installation. |
| R compatibility | Record the actual R version; no fixed patch/minor-version gate. Test the team's currently approved environments. Diagnose actual dependency failures. |
| Offline regressions | Explicit five-wrapper suite, installer/core tests, archive checks and offline Python tests pass without skipped required checks. |
| Registered tools | Test Elevation Reports (Developer) passes all four tools times three scenarios through the actual Bridge; output data remain unchanged. |
| Reports | Review feet/NAVD88 defaults, metre/custom and metre/blank labels, representative native values and figures in DOCX/PNG outputs. |
| Existing usage | Open tools normally; clear datum in the UI; execute a saved call/model with new optional inputs omitted. |
| Backend release | Full backend tests/package check and review of the release delta are required before production publication; known held failures remain explicit. |
| Recovery | Keep prior toolbox, source refs/binary URLs and tested package-version inventory; demonstrate reinstalling the prior FG versions and running a representative feet report. Shared dependencies may also require recovery. |
| Publication | After separate owner authorization, publish immutable paired releases, update selected source refs/binary URLs and test the downloaded toolbox through the normal installer. Never move a published tag. |

Observed installer success, 2026-12-18: the owner's
[issue #51 success log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/51#issuecomment-7850288671)
records completion in ArcGIS Pro after toolbox `13ef600`, using R 4.5.3 x64,
pak 0.9.4, arcgisbinding 1.0.1.311 and one pak worker. It built and installed
fluvgeo 2026.11.12.9074 at `660b30b15550ef89e7584dd56e4eda7f83090f51`,
verified RegionalCurve 2026.12.11 at `907d36432c6dedeb17b62c6ca6301af79ecbb21e`,
then passed selected FG source verification/loading and reported installation
complete. This confirms the retry on that existing workstation. Fresh-library
isolation, explicit reinstall/recovery, approved-repository override and ordinary
dialog/saved-call manual checks remain pending; the licensed suite result is
recorded below. The exact Pro
product version is not present in this log. The prior filesystem move failure
did not recur; its specific cause is not established by the successful retry.

The [subsequent developer-data install log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/51#issuecomment-7850430522)
also reports successful installation. It built/installed fluvgeodata 2025.04.12
at `f6bc262bd2e0d5501af7174b476d8fcec5e87d0b` and verified/loaded all three
selected FG revisions under the same R/pak/Bridge versions.

Licensed report evidence, 2026-12-18: the owner confirms that Level 1 b report
outputs look correct and elevation labels correctly handle DEMs in feet and
meters. The [issue #52 test log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/52#issuecomment-7855012345)
records passing `feet/LevelOneReportb` and `meters/LevelOneReportb` cases, but
the full suite failed: 2 passed, 10 failed in 3:02:34 (Pro tool elapsed 3:03:03).
All nine standalone graph cases exceeded their 1200-second worker timeout.
The blank-datum report generated a DOCX, then failed the worker assertion
`Actual report settings differ`; its captured output also contains C-stack
limit errors. Root causes are not established. Python was 3.13.7 with pytest
8.4.2; the log does not give the Pro product version. Feet/meters Level 1 b
execution and owner visual review are confirmed; blank-datum behavior and the
standalone graph suite remain unqualified. Preserve the saved reports, PNGs,
runtime receipts and logs; a visible output is not a full-suite pass.

Issue #52 repair prepared for retesting: opt-in graph capture no longer prints
to the interactive device before writing its PNG. That was the shared interactive
operation in all graph cases; the original logs contain no graph-worker output
to establish where those workers stalled, so licensed confirmation is required.
The explicit `NONE` keyword now reaches the R wrapper as a real String and is
normalized to a blank datum, avoiding ArcPy's empty-argument default semantics.
Live redacted preparation/case output, case numbers, 30-second elapsed messages
and partial timeout logs replace end-of-suite-only reporting. Time limits and
all twelve cases remain required; no restart/retry behavior was added.

Offline verification on 2026-12-18: 32 Python tests and 226 focused R assertions
passed, including real subprocess streaming/timeout tests and real PNG rendering
with an interactive device configured to fail. Wrapper checks passed 264
assertions against function definitions read from committed fluvgeo `660b30b`.
Calls remain mocked as designed; this workstation's installed backend predates
the elevation API and its signatures fail the suite. The passing wrapper check
temporarily supplied the five committed definitions in memory, without loading
held source edits or changing installed packages. Read-only archive checks and
updater idempotence pass. Only six archive help/resource entries changed; tool
definitions, defaults, links and unrelated payloads remain unchanged. These
checks do not qualify licensed execution or resolve the observed C-stack errors.

Licensed retest after `2108acf`, 2026-12-18: the
[latest issue #52 log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/52#issuecomment-7855575509)
records **12 passed in 275.94 seconds (4:35)**; total Pro tool time was **5:27**.
All nine graph cases returned successfully, the blank-datum report case passed,
and fixture payload checks passed. The owner confirms live progress is much more
informative. This supersedes the pending retest for those repairs. C-stack error
messages still appear during all three report cases despite successful GP
returns and output/runtime assertions. Preserve that unresolved diagnostic
finding; passing the twelve assertions does not prove an error-free run or a
known cause. The accepted
[Reports diagnostics pilot](../features/tool-diagnostics-and-issue-support.md)
must distinguish that native-error evidence from successful output checks.
Existing feet/meters visual acceptance remains recorded above. Ordinary dialog
clearing, saved-call compatibility, fresh-install/recovery checks and broader
release qualification remain separate acceptance work.

Local execution and licensed testing are separate claims. This workstation cannot
execute Pro. Known broader backend failures remain on hold and prevent claiming
that a production release is ready; they do not prevent testing this elevation
patch on a licensed development workstation.

Level 1 Report diagnostics pilot, 2026-12-21: the existing registered wrapper
now writes a per-run support log and live stages without changing its parameters,
backend argument forwarding or outputs. The companion helper, source manifest,
support guide, issue form and triage procedure are ready for owner testing.
Other Reports entries, Levels and Graphs were not instrumented. Only the pilot's
two help/resource archive entries changed; other archive payloads are preserved.

Offline checks passed on R 4.6.0: 288 focused assertions (including real lgr 0.5.2
and base-fallback logging), plus 264 wrapper assertions using the five immutable
committed fluvgeo definitions from `660b30b` as documented above. Python suite:
35 passed. Source-manifest checks and read-only archive checks pass. A real
local metadata-only example produced a 29,645-byte log; this is not a licensed
report-size or retention baseline. sessioninfo 1.2.4 was evaluated; filtered
base-R namespace/disk fields meet this pilot's provenance needs without making
it a mandatory runtime dependency. No installer/package-reference change or
backend working-tree code was needed.

Remaining pilot qualification: ordinary GUI/saved-call and visual review,
native severity/error routing, disposable rendering failure,
cancellation, repeated execution in one Pro session, privacy review and the
GitHub form/attachment UI. Follow the
[pilot checklist](../../tests/README.md#level-1-report-diagnostics-pilot).
The pilot preserves the unresolved C-stack evidence and does not claim a fix
for those messages. No clean-install, recovery or production-release claim is
added by these offline diagnostics checks.

Issue #54 follow-up, 2026-12-21: preparation completed in a fresh run directory
and all twelve registered-tool workers returned zero with output/runtime checks
complete. The suite nevertheless correctly failed all twelve cases because a
recorded `feet/survey-2006.gdb/a00000024.spx` file was missing during the shared
fixture hash check. This is post-execution fixture-integrity failure, not a
report rendering exception or evidence of reused stale session files. Native
C-stack messages also remain in the attached console output.

The new diagnostic `arc.open` calls are the leading source of index maintenance
on input FileGDBs. Remove those dataset opens and use sf/GDAL `ogrinfo` with
explicit read-only access and summary/no-count/no-extent/no-metadata-domain
options. Unsupported APIs report unavailable metadata; analysis never installs
or upgrades packages to collect it. A real synthetic FileGDB regression confirms
all payload hashes and filenames, including `.spx`, remain unchanged by the new
probe, and attribute values/coordinates are excluded. The actual Pro deletion
mechanism is not independently reproduced here. All existing fixture hash and
output checks remain enforced; licensed rerun is pending.

Follow-up verification: 300 focused R assertions and 35 Python tests pass,
including the real FileGDB byte-preservation regression and unsupported-API
behavior. The updated source manifest passes both R runtime and packaging
checks. The registered-tool wrapper, archive, installer, package references and
shared fixture integrity assertion are unchanged by this fix.

Licensed issue #54 retest, 2026-12-21: the owner's
[new pytest.log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/54#issuecomment-7922723134)
records **12 passed in 242.03 seconds (4:02)**, with all twelve full fixture hash
checks passing. The three unique Level 1 Report runs completed with zero
observed R warning conditions, including feet/default, meters/custom and
meters/blank. R 4.5.3, Python 3.13.7 and pytest 8.4.2 are recorded; the manifest
source ID matches the read-only inspection fix. This confirms that the missing
`.spx` failure did not recur in the licensed retest, without weakening checks.
It does not independently identify the exact original deletion mechanism.

The console still contains C-stack messages; some native report messages are
echoed twice by the worker, so repeated lines are not additional report runs.
Per-run support-log contents/privacy and availability of vector metadata still
need review: pytest.log shows log locations, not the full support JSON snapshots.
Request just the named report log, such as
`report-l1-20261221T183629-68f46a256ae7.log` from its printed Diagnostic log path,
not the entire cache/results directory. Controlled failure/cancellation and
same-session GUI checks remain unqualified.

The owner subsequently attached the three requested per-run report logs to the
same comment. They confirm correct native unit/default/custom/blank settings,
matching loaded/on-disk FG versions, completed footers, Word output existence
and zero observed R warning conditions. Base-R fallback logging works without
lgr. Reviewed profile paths and credential-bearing URLs are masked; full public
sharing still requires user review. C-stack output remains in pytest.log but
not in the custom logs, so it is not resolved by their completed status.

Two gaps require another diagnostics retest: vector headers were unavailable
because the GDAL options parser consumed the layer as its datasource argument;
and the GFE archive hash differs while all five runtime script hashes match.
Correct the layer selection by supplying datasource and layer together, keeping
read-only/no-count/no-extent/no-feature-listing behavior. A multiple-layer
FileGDB regression with a spaced path verifies selection and unchanged bytes.
Record per-entry pilot archive fingerprints alongside the original full hash
so the next log distinguishes container/help changes from runtime-definition
changes; the current archive difference is not assumed harmless. SHA fields
also reject release/version text masquerading as commit evidence. No report
calculations, inputs, outputs or package references change in this follow-up.

Follow-up checks pass: 311 focused R assertions and 35 Python tests. New
regressions reproduce multi-layer selection and distinguish container-only
ZIP rewrites, changed help, changed definitions and unexpected embedded scripts.
All FileGDB bytes remain unchanged by inspection. The GFE entry comparisons
and corrected vector headers are now verified in the licensed log below.

Latest licensed retest and log review, 2026-12-21: the
[new issue #54 attachments](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/54#issuecomment-7923548731)
show **12 passed in 281.86 seconds (4:41)** and all twelve fixture-integrity
checks passing. The supplied feet report log has a completed footer, correct
ft/NAVD88 settings, zero observed R warnings and an existing Word output.
Every supplied vector role now includes the requested field/type and geometry-
reference metadata; optional fourth surveys are explicitly not supplied. Raster
header dimensions are present. Checked profile paths and credential URLs remain
redacted. This qualifies the metadata-selection repair on the licensed computer.

All five runtime script fingerprints and all five decompressed LevelOneReportb
archive entries match the manifest, including runtime definitions, validation,
execution link, help and metadata. The full archive hash still differs, so the
difference lies in the ZIP container representation and/or entries outside the
pilot comparison. Its exact cause remains unknown; do not claim the entire
archive is identical or that other tools were verified. No pilot entry drift
is evidenced by this log, and no further archive upload is needed for this review.

C-stack text remains in pytest.log but is absent from the custom report log;
that native observation is still unresolved. Fixture-based log review and
automated execution now pass. Intentional failure, cancellation, repeated
ordinary GUI execution and representative project visual/privacy checks remain
for full pilot qualification. The owner subsequently authorized extending the
verified pattern to the other Reports while retaining these gaps. Do not request
another full-suite rerun solely to reconfirm the now-verified metadata fixes.

Reports extension, 2026-12-21: all four supported Reports use the same early
logging boundary with their own parameter/privacy/header maps and tool identity.
The owner approved removing obsolete ReachMetrics (source deleted in 028b1e8,
2024-02-03) and requires external execution scripts. Reports embedded copies are
removed; L2's external 28-parameter b script matches the registered interface,
unlike its stale embedded 27-parameter standard script. Other toolsets, installer
references, scientific calls and held fluvgeo changes are outside this increment.
Remaining embedded copies elsewhere are deferred remediation.

The added checks exercise complete backend argument forwarding (including
region flattening and Estimate's original elevation sequence), unchanged output
return values, safe label positions, dataset role selection, original setup and
render failure propagation, per-tool identities and archive update boundaries.
Local verification: 388 focused R assertions, 264 existing elevation-wrapper
assertions against immutable selected-backend signatures, 37 Python tests,
manifest validation and read-only Level 1 archive checks pass. Whole-archive
comparison against the prior commit confirms supported parameter definitions
and execution links are unchanged and other toolset payloads are untouched.
Licensed normal success/failure/cancellation and output review for the three
additions are pending; follow the Reports checklist in tests/README.md. Existing
Test Elevation Reports does not qualify these three tools.

Keep concise test results, actual versions and report review with the release
work. A pass is evidence for the tested scope/environment, not a guarantee across
all R versions or all historical tools. Failed prerequisites or unavailable
licensed checks must never be reported as passes.
