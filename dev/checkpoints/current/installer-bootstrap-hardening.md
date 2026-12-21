# Checkpoint: Installer bootstrap hardening

- Updated: 2026-12-18
- Status: installer and all twelve elevation cases verified on Pro; C-stack messages unresolved, clean-install pending

## Authority and scope

The accepted [bootstrap contract](../../features/rollout-test-harness.md#accepted-bootstrap-hardening)
is implemented in the existing Pro installer and helpers. No new approval is
needed for the accepted implementation. Other fluvgeo fixes remain on hold.

The owner prefers dedicated immutable backend releases, especially fluvgeo,
long term. Current source commits are a temporary bridge for this fix. Select
reviewed release tags after separately validated/authorized publication; do not
turn permanent commit pinning into the release workflow. This preference is
recorded in the feature, runtime and release-acceptance owners.

## Implemented installer

- Explicit Posit default with appended optional `cran_repository` input;
  approved HTTPS overrides, no mirror cycling, restored invocation options.
- Base-R index preflight and durable per-run logs before package bootstrap.
  Native timeout is printed and unchanged; original warning/error context stays.
- pak's automatic Bioconductor repositories are disabled before the first pak
  call and previous options/environment settings are restored on success or
  failure. The same repository scope is used by maintainer bootstrap/probe tests.
- Native released Windows-binary pak bootstrap; joint required FG/report package
  planning/installation, binary preference, bounded reinstall, normal cache/retry.
- Planned FG pins and installed GitHub identities checked. Developer data remains
  opt-in; Bridge is retained and checked as an Esri prerequisite.
- All pak install calls receive one default user-library target, rather than the
  complete R search path. The next issue #51 log failed assigning two library
  paths to a seven-row pkgbuild plan; the scalar destination avoids that case.
- Shareable logs record R/package versions, architecture, library roles/paths/write
  access and loaded status. Useful path structure is retained, with profile
  account names and UNC server components masked. Identities, private addresses,
  non-public repository URLs and credentials/URL queries are filtered before
  disk writes, including native stdout and maintainer subprocess output. OS
  patch/build details and environment/package-inventory dumps are omitted. The
  actual log location is shown only locally in Pro Messages.
- pak owns all install/cache/locking/reinstallation behavior; no custom restart,
  retry, unload or recovery controller is authorized. Native `Ncpus = 1L` is
  scoped to this installer invocation and restored afterward. Diagnostic code
  retains package/cause fields but does not attempt filesystem repair.
- pkgbuild real compile probe before needed compiled-source FG installation;
  no automatic system tools, custom locks/DLL repairs, or fixed R-version gate.
- Basic R Session Info works before the here/jsonlite/FG stack is installed.
- Archive updater changed only the installer's content, resource/help and metadata
  payloads. Appended input preserves both old parameter positions.
- Runtime/operator/test docs and release criteria reconciled with implementation.
  Report templates/dependency classifications and FG source identities unchanged.

## Verification evidence

On R 4.6.0, 2026-12-18:

- Focused bootstrap, existing installer diagnostics and rollout-core testthat
  suites pass: 218 assertions, no skipped checks. Read-only archive validation passes.
- Python offline suite: 29 passed; updater idempotence passes.
- Actual Posit source/Windows indexes and all four normal/developer by
  normal/reinstall pak dependency plans pass with exact selected FG refs.
  They pass with automatic Bioconductor repositories disabled; normal plans
  exclude fluvgeodata despite legacy unpinned Remotes.
- Issue #51's Pro log (R 4.5.3) passed Bridge and repository preflight, then
  failed during helper installation while pak fetched Bioconductor config.yaml.
  The fix uses pak's supported CRAN-only configuration for this invocation.
  A real pak subprocess with fresh caches and an empty helper library reports
  only the selected CRAN repository and passes here installation, repeat run and
  forced reinstall. Inherited enabled Bioconductor settings are restored.
- The second Pro log passed helper bootstrap and FG planning, then stopped
  during pkgbuild installation with `replacement has 2 rows, data has 7`.
  Scalar-target unit coverage models that failure. A fresh-cache real pak 0.11.1
  subprocess with multiple R search libraries installs pkgbuild and dependencies
  in the single user-library target, then passes the real native compile probe.
  Pro's pak version was not in the earlier log; future logs record it. The exact
  Pro subprocess error is not independently reproduced with local pak 0.11.1.
- Privacy tests exercise native stdout, warnings/errors, paths containing spaces,
  UNC paths, private addresses, identities, headers and URL credentials/queries;
  failure causes and useful public download URLs remain in the saved log.
- The preceding Pro log (R 4.5.3/pak 0.9.4) passed the compiler probe and installed
  most requested packages, then failed in native binary staging with "Unable to
  move package"; sf was the last active install. Entire source/destination paths
  had been redacted, obscuring evidence. Preserve their useful structure and
  record pak's structured package/cause fields. The specific filesystem root
  cause remains unverified. A subsequent one-worker
  Pro run completed successfully; see the recorded acceptance evidence below.
- Native binary component test: R 4.6.0, released CRAN pak 0.11.2, one worker,
  fresh disposable library: sf 1.1-4 installation and pak-requested explicit
  reinstallation pass with standard cache reuse. This does not reproduce the
  original Pro filesystem condition or qualify the full FG/Pro installation.
- pkgbuild real native compile/load probe passed on this workstation.
- The optional new-library runner invoked the actual installer, detected 236
  ambient third-party packages in R_HOME/library, and stopped at missing Esri
  arcgisbinding with original prerequisite error and durable log path. This is
  failure-path evidence, NOT a full clean installation pass.
- Combined offline runner cannot pass against the installed backend because its
  elevation API is old. A clean `git archive` of the selected fluvgeo commit was
  used instead of held source edits; package loading then stopped at missing
  `centerline`. No held backend fixes were resumed to bypass these prerequisites.
- The owner confirmed successful Pro installation in the
  [latest issue #51 log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/51#issuecomment-7850288671):
  R 4.5.3 x64, pak 0.9.4, arcgisbinding 1.0.1.311, one pak worker. The log shows
  fluvgeo 2026.11.12.9074 built/installed at the selected `660b30b` commit,
  RegionalCurve 2026.12.11 verified at `907d364`, selected FG namespaces loaded,
  and "Installation completed." Developer data was excluded. This was a retry
  on an existing workstation, not a clean-library qualification. The Pro product
  version is not in the log. The previous move failure did not recur; causality
  is not proven. Full details are owned by the release acceptance matrix.
- Developer-data installation also completed successfully in the
  [next issue #51 log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/51#issuecomment-7850430522):
  fluvgeodata 2025.04.12 at the selected `f6bc262` revision, with all three FG
  packages verified/loaded.
- The [issue #52 result](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/52#issuecomment-7855012345)
  records 2 passed and 10 failed in 3:02:34. Feet/meters Level 1 b cases passed;
  the owner confirms correct-looking outputs and native-unit elevation labels.
  Nine graph cases timed out at 1200 seconds each. The blank-datum report failed
  `Actual report settings differ` after generating a DOCX; C-stack limit errors
  also appear. Causes remain unverified. See the release matrix for acceptance
  boundaries. Lack of live progress concealed these failures during execution.
- Issue #52 follow-up removes interactive printing from opt-in graph capture,
  adds an explicit `NONE` datum keyword and streams redacted child output with
  case numbers/elapsed messages and partial timeout logs. No increased timeouts
  or custom restart/retry logic. Offline checks: 32 Python tests, 226 focused R
  assertions and 264 wrapper assertions against the selected committed backend
  function definitions; archive checks/idempotence pass. See the release matrix
  for the old installed-backend limitation and the licensed retest below.
- The [latest issue #52 log](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/52#issuecomment-7855575509)
  confirms all twelve cases passed after `2108acf`: pytest 4:35, total tool 5:27.
  Graph timeouts and blank-datum assertion failure did not recur. The owner
  confirms useful live progress. C-stack errors still appear in the three report
  cases; their cause/severity remains unresolved despite passing output checks.
  The accepted Reports diagnostics pilot must preserve that evidence. Do not
  infer clean-install qualification or an error-free backend from the suite pass.
- Fresh-library FG installation, explicit reinstall/recovery, approved endpoint
  override and ordinary dialog/saved-call manual acceptance remain pending. Mocked fault
  checks, live solver plans and installer success do not substitute for them.

Complete live subprocess logs and plan RDS files are under:

- `C:/Users/R1Suser/AppData/Local/R/cache/R/FluvialGeomorph/maintainer-bootstrap-20261218-123214/`
- `C:/Users/R1Suser/AppData/Local/R/cache/R/FluvialGeomorph/maintainer-binary-20261218-124634/`
- `C:/Users/R1Suser/AppData/Local/R/cache/R/FluvialGeomorph/maintainer-probe-20261218-121601/`
- `C:/Users/R1Suser/AppData/Local/R/cache/R/FluvialGeomorph/maintainer-install-20261218-112733/`

Logs remain outside Git. The earlier component pander install was not a complete
FG install; pander and original report dependencies/templates remain in place.

## Repository state and next safe work

- Toolbox hardening targets main for owner-requested ArcGIS Pro testing. Git
  records the commit and remote state; this checkpoint retains the outstanding
  acceptance work. Existing documentation edits were consolidated in place.
- Root Readme.md's unrelated user changes are preserved; SHA256 remains
  `602AC1DDC8CB5ADC48A5B0AEF6822B6468FC2C6802576426DD709802D5A836B5`.
- Installer references retain selected fluvgeo `660b30b15550ef89e7584dd56e4eda7f83090f51`.
  Independent fluvgeo working-tree/history changes are outside this task; no
  fluvgeo files are changed or staged by the Reports extension. A held
  authorization-test HEAD contains a legacy credential: never print whole diffs.
- Read `.agents/workstation.md` before R. Resolve Rscript from HKCU registry and
  run substantial R jobs sequentially. Use a working Python with pytest for
  offline checks; the latest checks used Miniforge Python, with pytest in a
  disposable external test-dependency directory. Do not assume OSGeo4W is present.
- The installer/test repair increment is complete for the owner's existing
  licensed workstation; do not repeat that troubleshooting or mark the separate
  release-qualification gaps as passed. Next priority is licensed testing of the
  accepted [Reports diagnostics contract](../../features/tool-diagnostics-and-issue-support.md),
  now implemented across the four supported Reports after successful Level 1
  fixture/log review and owner authorization. Its verification section owns
  licensed qualification of the three additions and remaining pilot gaps.
- On a vanilla approved R/Bridge installation, use the optional maintainer
  `tests/check-installer-live.R install` runner (developer fixtures off). Its
  ambient-package check must not be bypassed to claim a clean pass.
- On licensed Pro, run the normal installer, retry/reinstall and approved-repo
  override checks, restart, then the optional developer acceptance suite and
  saved-call/manual report checks. Follow the maintained release matrix; no
  release readiness claim or backend release publication is authorized here.

## Routine Reports check

Owner requested Install > Test Reports on 2026-12-21. It runs all four supported
Reports, or one selected Report, with preset disposable native-feet data and
optional maps off. The owning diagnostics feature and tests/README.md specify
scope and exact attachments: both pytest.log and preparation.log once tests
start; only preparation.log if setup fails first. Available Report logs are
included in pytest.log; neither test tool needs separate Report log attachments.
Existing Test Elevation Reports remains separate. All four Reports now render;
complete suite qualification awaits a rerun with the corrected source manifest.
The existing R installation can be reused for that retest. Keep unrelated
Windows-binary release work outside this diagnostics metadata repair.
