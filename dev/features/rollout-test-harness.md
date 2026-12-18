# Local elevation rollout tests and installation

Status: owner-approved implementation scope. ArcGIS Pro is the analyst interface.
Follow the [project purpose](../goals/project-purpose.md),
[FG role](../architecture/fg-project-role.md) and
[release acceptance matrix](../workflows/rollout-release-acceptance.md).

## Accepted bootstrap hardening

The owner accepted this bounded bootstrap approach on 2026-12-18, with Esri's
Bridge as a prerequisite and pak in place of remotes. The installer and appended
Pro input implement this contract. Offline fault checks and live dependency
planning are separate from a full clean installation and licensed Pro acceptance;
those remaining checks must not be inferred from implementation status.

1. Use `https://cran.rstudio.com` as the explicit CRAN default for every install
   invocation, replacing inherited public-mirror choices such as Berkeley.
   Append an optional CRAN repository String input in the existing Pro installer
   for an organization-approved mirror or Posit Package Manager URL. Existing
   calls keep their current inputs and use the code default when the new input
   is absent/blank. Do not silently combine repositories or cycle through mirrors.
2. Keep native R library defaults and organization-approved R versions. Use
   native install.packages() to bootstrap pak, then pak for dependency planning
   and installation. Do not invent package-management machinery or introduce an
   installed-library bundle, fixed R version, shell launcher or CI/CD.
   Keep the current FG source references and developer-data opt-in unchanged.
3. Before installing packages, use R's own repository-index functions in the
   Pro-selected R session to check the selected repository. Distinguish an
   unreadable index from unavailable/incompatible packages and package build or
   load errors. Stop an unusable bootstrap before further package installation.
   Do not bypass TLS/proxy controls or automatically install system software.
4. Use native R download/installation behavior and timeouts. Any timeout change
   must be explicit in the tool's diagnostic output, scoped to the invocation,
   and preserve a larger existing setting. Prefer available Windows binaries;
   report approved source-build prerequisites when a source build is required.
5. Retain original R warnings/errors in a persistent per-run text log in R's
   standard user-cache directory, while preserving useful Pro Messages output.
   Show the actual log location locally in Pro Messages. Shared logs identify
   the selected public repository, R version, user-library role and stage.
   Retain local path structure needed to distinguish caches and install targets;
   mask profile-account and UNC-server components. Redact workstation/account identities, private addresses,
   non-public repository URLs and credential-bearing URL/header details before
   writing text to disk, including native package/build output. Do not inventory
   OS patches or dump environment variables or credentials. A final missing-package
   message must retain the earlier installation failure context.
6. Re-running the installer uses R's normal installed-package checks and keeps
   completed installations. Do not delete active lock files or overwrite loaded
   DLLs with custom repair logic. Do not change report templates or dependency
   classifications while diagnosing repository access.
   pak owns installation, locking, cache reuse and reinstallation. Do not add
   custom restart, retry, unload or recovery controllers. Use documented pak/R
   facilities for package management rather than local substitutes.
7. Verify with standard testthat/pytest fault cases, an actual R repository probe,
   and an optional maintainer installation test using a new user library and a
   vanilla R installation. The live test must run the real installer and detect
   dependencies satisfied outside the new library; unavailable prerequisites
   cannot count as success. Save its complete subprocess log. It does not install
   developer fixtures unless requested. Licensed Pro execution remains separate.

Posit's documented alternatives are `https://cloud.r-project.org` and
`https://packagemanager.posit.co/cran/latest`. Public CDN hosting is an availability
improvement, not an always-reachable guarantee or a dependency-version lock.
Source: [RStudio repositories](https://docs.posit.co/ide/user/ide/guide/environments/r/packages.html),
[Posit repository configuration](https://docs.posit.co/rspm/user/configure-r.html),
[Posit binary support](https://docs.posit.co/rspm/user/r-binary-packages.html).

Acceptance: the selected Posit default replaces a stale inherited mirror; an
explicit approved override works; a failed index/download retains its original
reason and log path; successful work is reusable after a retry; normal users
operate solely through Pro without the developer dataset or extra test tools.

The appended parameter is `cran_repository`: Optional / Input /
GPString, default `https://cran.rstudio.com`. Its help identifies the public
Posit default and permits an organization-approved CRAN-compatible endpoint.
It changes only the installation invocation, not the user's startup files.

Preliminary live evidence (2026-12-18): native R 4.6.0 downloaded and read source
indexes from all three endpoints. RStudio and Public Package Manager both served
Windows indexes for R 4.3 and R 4.6, including pander 0.6.6. A separate new user
library successfully downloaded, installed and loaded pander plus its non-base
dependency closure (Rcpp and digest) from the RStudio mirror. This is a component
installation test, not a complete fluvgeo install or licensed Pro qualification.
Both local R installations have third-party packages in R_HOME/library; a full
vanilla-R acceptance run must not silently use those packages and claim success.

### Package installation through pak

Use pak's dependency solver, binary preference, download cache and installation
diagnostics instead of extending the remotes retry/two-pass workaround. Submit
the selected FG references and necessary reporting packages for a joint plan;
use only required dependencies and keep developer data opt-in. Preserve the
explicit Posit/approved repository and standard user library. Avoid updating
unrelated packages. Use noninteractive installation and verify the requested FG
source identities after installation.

Bootstrap a compatible released Windows binary of pak from the selected CRAN
repository. If unavailable, report the prerequisite and the documented stable
r-lib binary repository as an explicit support option, not a silent fallback.
Do not build pak from source merely to discover that Rtools is missing. This
keeps the normal path on the selected repository without adding another host.

Prove the existing pinned FG references work with legacy unpinned Remotes before
replacing the current two-pass installation. The solver can reject conflicting
source requirements; do not silently relax an FG pin to make it succeed. Test
reinstallation semantics as well as retrying an incomplete install. Keep report
dependencies and templates unchanged during this installer change.

pak is an established R installation tool, not a workaround for a blocked
repository or missing build tools. Its standard cache and solver replace custom
logic; they do not create an exact dependency lock or a qualified library bundle.
Sources: [pak installation](https://pak.r-lib.org/reference/install.html),
[dependency solver](https://pak.r-lib.org/reference/pak_solver.html),
[installation options](https://pak.r-lib.org/reference/pkg_install.html),
[pak overview](https://pak.r-lib.org/).

### Prerequisites and future binary releases

Check the selected R engine and Bridge before FG installation. A missing Bridge
prevents the R geoprocessing installer itself from starting, so first-time setup
must select R under Pro's Project > Options > Geoprocessing > R-ArcGIS Support.
Support downloading the matching arcgisbinding Windows binary ZIP from Esri and
installing it from file through Pro's R support controls; this is needed on
workstations where Pro's direct download/install fails. Use Esri's documented
`https://r.esri.com` distribution, not CRAN or a GitHub source install. Restart Pro
after installing/updating the Bridge or changing the R selection, then verify
the R session/product. This is a workflow safeguard against an already-loaded
runtime, not a claim that Esri universally requires a restart after every install.
An already-working Bridge is retained. Basic initial session verification must
not depend on the FG package stack already being installed.

Building the selected fluvgeo package from source requires compatible Rtools:
it contains `src/priority_flood.cpp` and native registration code. This remains
true even when its CRAN dependencies have binaries. Before substantial FG
downloads/builds, use pkgbuild's supported build-tools checks and a real compile
probe, not directory
existence or a hand-maintained R/Rtools lookup table. Bootstrap the minimal check
helper first if necessary. The check must not launch a system-software installer;
missing tools stop with the official Rtools link and organization-approval
instructions. Do not impose a fixed R patch version or require compilers for an
installation that can use compatible binaries throughout.

Recommended future distribution: standard Windows R binary ZIP assets alongside
source tarballs on versioned GitHub releases, starting with fluvgeo's native code.
Build locally using R's standard binary-build tooling and test on the currently
organization-approved R/platform families; no GitHub CI/CD or whole-library
distribution. Preserve reviewed source identity and normal package metadata.
GitHub's automatic source-code ZIP is not a Windows R binary. Publishing binary
assets does not make a GitHub source reference select them: a future installer
must select the appropriate artifact and verify its standard binary-installation
and dependency-resolution path. Dependency installation must use the configured
Posit/approved repository; installing a ZIP with repos=NULL alone does not resolve
dependencies. A standard CRAN-style package index is a later option if the number
of maintained artifacts warrants it, not a requirement for this patch.

Acceptance additions: missing/wrong Rtools fails before FG compilation; pure-R
or all-binary paths do not require a compiler; a missing Bridge directs users to
Pro's native setup; source and binary selection are tested separately; binary
tests run without build tools and verify dependency resolution and source identity.
Publishing binaries remains a separate release decision; no binaries are supplied
by the currently shipped installer.

Sources: [Rtools](https://cran.r-project.org/bin/windows/Rtools/),
[pkgbuild checks](https://pkgbuild.r-lib.org/reference/has_build_tools.html),
[Esri setup](https://developers.arcgis.com/r-bridge/installation/).

## Current implementation

Install R Packages retains the existing GP name `InstallFGRpackages`, Boolean
`reinstall` input and false default. It uses Pro's selected R, standard R libraries
and the FG references shipped with the toolbox. False installs/updates selected
FG revisions as needed; true requests their reinstallation through pak's
`?reinstall` reference parameter. A joint required-dependency plan includes the
selected FG sources and unchanged report packages. `upgrade = FALSE` prefers
binaries and limits dependency changes. Pins are checked in the plan and source
metadata is checked again after installation; legacy Remotes cannot silently
switch the selected FG sources. pak retains its standard cache across retries.
Every `pkg_install()` call receives the single default user-library destination
(`.libPaths()[[1L]]`), including here, pkgbuild and FG installation. Do not pass
the entire R search-path vector as the install destination: pak versions may
assign it directly into an installation-plan column. Normal R lookup paths are
retained; logs describe their roles, path structure and write access with identities masked.
For Windows installs, pak's documented `Ncpus` option is set to one worker for
the invocation and restored afterward, keeping package-library writes serial.
This is native pak configuration, not an installer retry/repair mechanism.
Structured pak error package/cause fields are retained for diagnostics. A move
failure alone does not establish a loaded DLL or a specific filesystem cause.

The appended `cran_repository` defaults to `https://cran.rstudio.com`, including
when old saved calls omit it. Only that repository is selected for this run.
Before any pak call, disable its automatic Bioconductor repositories with its
documented `pkg.use_bioconductor` option and `PKG_USE_BIOCONDUCTOR` setting.
The required FG/report dependency closure uses CRAN and selected GitHub sources;
it does not require a Bioconductor configuration download. Restore all prior
repository options and installer-controlled environment settings on success or
failure, including an originally unset setting. Native R preflights
source and Windows-binary indexes before installation and bootstraps a released
pak binary when absent. Timeout is printed and left unchanged. No repository
fallback, system-tool installation or Bridge upgrade is attempted.

Base-R logging starts before package bootstrap, writes to
`tools::R_user_dir("FluvialGeomorph", "cache")` and prints the unique run log path
in Messages and errors. It retains warnings, errors, stages and ordinary R/pak
output with sensitive details redacted. Allowlisted diagnostics include the R
version/platform/architecture, OS family, native libcurl availability, library
count/roles/paths/write access, and bootstrap/Bridge/FG package versions, library roles
and loaded namespace status. Valid GitHub commit SHAs are included when present;
pak information is refreshed after bootstrap. Local paths retain diagnostic
structure with profile accounts and UNC servers masked; do not replace entire
cache and destination paths with identical placeholders. OS patch/build details,
host/user identity and environment dumps do not belong in shared logs.
Native stdout is buffered in memory and redacted before log writes; conditions
are redacted and flushed as they occur. Plans containing compiled source packages
trigger pkgbuild's real compile
probe before FG installation; all-binary plans skip this check. Use R's default
user library (`R_LIBS_USER`), creating its directory if needed.
No exact R patch or minor version is required by toolbox policy. Organization
software approval remains authoritative. See [runtime selection](../architecture/r-runtime.md).

Append optional Boolean `developer_tests`, default false, labeled Include
developer test data. Ordinary installation excludes fluvgeodata and does not
require the full test suite. Checking this option installs the selected
fluvgeodata revision for optional developer acceptance testing. Do not install
all backend Suggests as normal runtime dependencies. Preserve saved calls that
omit the added option.

Dedicated, immutable backend releases, especially for fluvgeo, are the preferred
long-term distribution. The current commit references are a temporary bridge for
this elevation fix. After separate release validation and publication, select
reviewed release tags in `install/package-refs.R`; do not make permanent commit
pinning the release workflow. Backend release publication and binary asset
publication remain separately authorized work.

## Optional developer verification contract

Issue #52 follow-up, owner-authorized 2026-12-18: repair the unattended graph
timeouts and explicit blank-datum case, provide live preparation/case/stage
messages with elapsed time, and commit/push for licensed retesting. Preserve
the twelve-case assertions and existing time limits; do not hide failures by
extending timeouts. Capture test graphs directly through R's PNG device without
opening the interactive display; ordinary analyst printing stays unchanged.
Accept the explicit `NONE` datum keyword as an omitted label, retaining old
NAVD88 defaults. ArcPy treats an empty optional string as a default request,
so automated blank cases must pass `NONE` and verify the resulting empty label.
Stream redacted child stdout/stderr into durable logs and Pro Messages, including
quiet-period elapsed messages and partial logs on timeout. Use standard Python
subprocess/pytest and R graphics facilities, with no restart/retry machinery.
This authorizes this test-tool repair, not the proposed all-tool rollout or
held backend work. Licensed retesting remains required to confirm the diagnosis.

Test Elevation Reports (Developer) has an optional output-folder input and derived results
file. It discovers Pro's actual R/libraries through R Session Info's additive
derived output, prepares test-only data, and invokes four registered tools across
three scenarios in fresh Python workers. It requires no analyst commands or
additional Python testing dependencies. Preparation and workers have time limits. Use standard pytest assertions and
JUnit XML results. All twelve cases and unchanged fixture inputs are required
for PASS; failures, errors or skipped required tests cannot pass. Report progress and result paths
through Pro Messages. Tests never install packages or mutate analyst data.

Runtime records must establish real Bridge execution and consistent FG package
versions/source/library paths, without enforcing a fixed R version. Graph checks
cover labels, full elevation value multisets and NoData counts, with tolerance
1e-12 only for serialization/roundoff. Word checks require valid archives and
embedded body figures; manual figure/value review remains necessary. Test capture
is opt-in and ordinary graph printing remains unchanged.

## Fixture and scientific boundary

[Fixture declaration](../../tests/fixtures/rollout-fixtures.json) and
`tests/harness/fixtures.R` select original sections 63, 64 and 65 from the three
Cole Creek surveys in the selected fluvgeodata revision. Preserve the contiguous
Seq interval and identifiers. Build separate native DEMs; multiply raw Z/DEM_Z
and the supplied DEM by 0.3048 for the metre case. Keep feet working Z_smooth;
only the metrics plot's local copy is converted. Unused original layers remain
unchanged. Datum strings are test declarations, not datum transformations.
This is a reporting fixture, not a new dimensions producer.

Fixture review follows the [ArcPy station producer](../../tools/_14_XSPoints.py),
[dimensions wrapper](../../tools/_15a_XSDimensions.R),
[Technical Manual dictionary](../../../FG-Tech-Manual/data_dictionary.csv), and
[FGDB compatibility contract](../../../FGDB/dev/schemas/legacy-derived-feature-compatibility.md).
Do not change stored fields, units or scientific calculations.

## Maintainer verification

Keep the five-wrapper regression suite, read-only ZIP/JSON/archive-link checks,
installer failure tests, Python protocol/orchestration tests, and real installed
backend standard/b report tests. R-only report runs substitute the interactive
graphics device for a headless device; licensed workers use actual Pro execution.
Enter knitr without an outer PDF device so composite figures remain in reports.
Default cases omit new arguments; custom and blank datum cases are explicit.

Run locally with R/testthat/callr and Python/pytest as appropriate. No GitHub
CI/CD. Distinguish offline passes from licensed execution and production release
approval. Other fluvgeo fixes remain on hold; these tests do not certify all
historical tools or the broader accumulated backend release changes.
