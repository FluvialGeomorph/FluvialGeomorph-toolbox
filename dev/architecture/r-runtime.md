# R selection and package installation

This page describes the implemented installer and its accepted
[bootstrap contract](../features/rollout-test-harness.md#accepted-bootstrap-hardening).
Full clean-installation and licensed Pro acceptance remain separate checks.

Target state: the owner accepted normal Windows ArcGIS Pro installation without
Rtools on 2026-12-21. The [binary requirements](../features/windows-binary-installation.md)
and linked plan specify manual backend binary releases and minimal changes to
the existing installer. `fg_install_distribution` remains `source` while the
R-series/package-URL list in `install/package-refs.R` is empty. In binary mode,
the same joint pak calls receive explicit ZIP URL references and Windows-only
platform settings; pak owns downloads, package metadata and dependencies.
There is no custom artifact catalog, provenance format, builder or archive/DLL
inspection. Follow the [standard R requirement](../goals/project-purpose.md#standard-r-ecosystem-and-thin-toolbox).
The source behavior below remains active until real assets are qualified.
Windows binaries are toolbox distribution only; Linux Shiny deployment is unchanged.

ArcGIS Pro selects R under **Project > Options > Geoprocessing > R-ArcGIS
Support**. That R engine initializes its ordinary package libraries; the toolbox
uses them through R's normal package lookup. A project file does not install R
packages. Install R Packages runs inside that selected R session and delegates
installation and dependency handling to R/pak. It uses R's default user
library from `R_LIBS_USER`, creating that directory if necessary so Pro can install
without an interactive library-creation prompt. R supplies the path and its
normal R-version-specific directory naming.
All pak installation calls receive that one user-library destination, rather
than the complete `.libPaths()` search vector. The remaining R search paths are
retained for normal package loading; they are not additional install targets.
This avoids the installation-plan library-column error reported during pkgbuild
setup in issue #51.

The installer makes no persistent system environment or registry changes and
adds that default user library to the current session with `.libPaths()`.
After restart, R discovers the existing user directory through its normal
startup rules. Restart Pro after installation so tools see the
new packages instead of already-loaded namespaces.

`install/package-refs.R` selects the FG revisions associated with this
toolbox. Native `install.packages()` bootstraps a released Windows pak binary
from the selected repository if needed. pak jointly plans and installs FG sources
and required/reporting dependencies with `upgrade = FALSE`, preferring binaries.
The invocation sets pak's documented `Ncpus` option to one worker for serial
Windows library writes and restores it afterward. pak continues to own
installation, locks, cache reuse and reinstallation; the toolbox adds no custom
restart/retry/unload/recovery code or additional package manager.
The installer checks the planned pins and installed source metadata so legacy
unpinned backend Remotes cannot switch sibling packages. Only required/reporting
dependencies are requested; unrelated
packages and the Bridge are not broadly updated. Users do not edit the file.
Normal installation selects RegionalCurve and fluvgeo. fluvgeodata is included
only when Include developer test data is checked (default false). Do not install
all backend Suggests for normal users. The current references select the elevation
fix before its production release. Commit pins are temporary: dedicated immutable
backend releases, especially fluvgeo releases, are the long-term preference.
Select reviewed release tags after separate validation and publication.

The Bridge is a prerequisite supplied by Esri (`https://r.esri.com`). Select R
through Pro's R-ArcGIS Support controls. If Pro cannot download/install the
Bridge directly, download Esri's matching Windows binary ZIP and use the controls'
install-from-file option. Restart Pro and verify the Bridge before FG installation.
An already-working Bridge is retained. The `arcgis` metapackage is a
separate product. arcgislayers and arcgisutils are available on CRAN. Preserve
the working Bridge. Each installer invocation explicitly selects Posit's
`https://cran.rstudio.com`, or the optional **CRAN repository** input's approved
HTTPS CRAN-compatible endpoint. Blank/omitted uses Posit. Prior repository
options are restored afterward; no mirror fallback or development repository is
added. Before the first pak operation, the installer disables pak's automatic
Bioconductor repositories for this invocation using its documented
`pkg.use_bioconductor = FALSE` and `PKG_USE_BIOCONDUCTOR=false`
[configuration controls](https://pak.r-lib.org/reference/pak-config.html). These
packages use the selected CRAN repository and FG GitHub sources; Bioconductor
configuration is unnecessary. Previous options/environment settings are restored
on success or failure. This fixes the bootstrap lookup reported in
[issue #51](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/51).
See
[arcgislayers on CRAN](https://cran.r-project.org/web/packages/arcgislayers/index.html),
[arcgisutils on CRAN](https://cran.r-project.org/web/packages/arcgisutils/index.html), and
[Esri installation guidance](https://developers.arcgis.com/r-bridge/installation/).

Before installing anything, the selected R reads the repository source and
Windows binary indexes. Original warnings/errors and R/pak output are retained
in a unique text log under `tools::R_user_dir("FluvialGeomorph", "cache")`;
Pro Messages gives the actual local log location. Shareable logs record the
public repository, R version/platform/architecture, OS family, libcurl availability,
library count/roles/paths/write access, and package versions/library roles/loaded status
for pak, here, pkgbuild, the Bridge and FG packages. Valid RemoteSha fields are
included when present, with pak details refreshed after bootstrap. OS patch/build
details and machine/account identities are omitted. Local paths retain cache,
destination and package structure; profile-account and UNC-server components
are masked. Both native stdout and condition text are filtered before disk writes:
private addresses, non-public repository URLs, credentials and URL queries are
filtered. Structured error package/cause fields are retained without introducing
custom recovery behavior. Environment variables are not dumped. Native
timeout is printed and unchanged. Missing pak binaries stop with the documented
stable r-lib binary repository as an explicit support option, never a fallback.

Plans containing compiled source packages require an approved compatible Rtools.
The installer bootstraps pkgbuild and runs its real compile check before FG
installation. It disables automatic system-software installation and does not
delete locks or attempt to replace loaded DLLs. All-binary plans skip the compiler
check. Restart Pro after approved setup or package installation, then retry;
pak retains successful installations and its normal download/build cache.

The toolbox imposes no exact R patch or minor-version rule. Retain
currently organization-approved installations.
R/package declarations, available compatible packages and real loading/execution
establish compatibility. A successful test on one version does not prove all
other versions; record actual R/Pro/Bridge/package versions with test results.
If a required version is unavailable, report the package failure and consult the
maintainer rather than requiring an unapproved R upgrade. Updating packages is
performed with R's standard installation facilities; R itself is a separate
organization-managed installation.

The optional Test Elevation Reports (Developer) tool calls R Session Info to discover the actual R home and
library paths. A derived output passes that information internally; no user path
entry is needed. Disposable fixture preparation uses that R installation and
those libraries. Fresh ArcPy workers invoke the registered tools through the real
Bridge. Opt-in `record_test_runtime()` records the packages actually used by each
case. Ordinary tools neither write those test records nor alter library paths.

This workstation has no licensed Pro installation. Offline tests verify source,
archive structure and orchestration. The owner has confirmed successful normal
and developer-data installation and all twelve registered elevation cases on
the separate licensed Pro computer. C-stack messages and remaining clean-install,
recovery and manual checks are distinguished in the
[release acceptance evidence](../workflows/rollout-release-acceptance.md).
