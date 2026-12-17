# R selection and package installation

ArcGIS Pro selects R under **Project > Options > Geoprocessing > R-ArcGIS
Support**. That R engine initializes its ordinary package libraries; the toolbox
uses them through R's normal package lookup. A project file does not install R
packages. Install R Packages runs inside that selected R session and delegates
installation and dependency handling to R/remotes. It uses R's default user
library from `R_LIBS_USER`, creating that directory if necessary so Pro can install
without an interactive library-creation prompt. R supplies the path and its
normal R-version-specific directory naming.

The installer makes no persistent system environment or registry changes and
adds that default user library to the current session with `.libPaths()`.
After restart, R discovers the existing user directory through its normal
startup rules. Restart Pro after installation so tools see the
new packages instead of already-loaded namespaces.

`install/package-refs.R` selects the FG revisions associated with this
toolbox. Standard `install.packages()`/`update.packages()` and remotes handle
dependencies. The toolbox then reapplies the selected FG revisions without
dependency resolution so legacy unpinned backend Remotes cannot switch
sibling packages. Only required/reporting dependencies are requested; unrelated
packages and the Bridge are not broadly updated. Users do not edit the file.
Normal installation selects RegionalCurve and fluvgeo. fluvgeodata is included
only when Include developer test data is checked (default false). Do not install
all backend Suggests for normal users. The current references select the elevation
fix before its production release.

The Bridge is a prerequisite supplied by Esri (`https://r.esri.com`), preferably
installed through Pro's R-ArcGIS Support controls. The `arcgis` metapackage is a
separate product. arcgislayers and arcgisutils are available on CRAN. Preserve
R's configured repositories and supply the CRAN mirror only for an unset/vanilla
CRAN setting; do not automatically add a development repository. See
[arcgislayers on CRAN](https://cran.r-project.org/web/packages/arcgislayers/index.html),
[arcgisutils on CRAN](https://cran.r-project.org/web/packages/arcgisutils/index.html), and
[Esri installation guidance](https://developers.arcgis.com/r-bridge/installation/).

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
archive structure and orchestration; actual toolbox open/run confirmation remains
required on the target Pro computer.
