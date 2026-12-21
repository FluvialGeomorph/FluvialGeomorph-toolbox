# Install or upgrade in ArcGIS Pro

1. Download the toolbox release ZIP, or pull the requested testing revision.
   Unzip it into a new folder. Keep your previous version until testing passes.
2. Add `FluvialGeomorph.atbx` to your Pro project. Keep its accompanying folders.
3. Close other R applications. In Pro, run **Install > Install R Packages**.
   Leave **reinstall** and **Include developer test data** unchecked.
   **CRAN repository** defaults to Posit's `https://cran.rstudio.com`; change it
   only for an organization-approved HTTPS CRAN-compatible endpoint. Blank uses
   that default. Read **Messages** for progress and the persistent run log path.
4. Restart ArcGIS Pro normally.
5. Run **Install > R Session Info**, then a representative report from your own
   project. Normal users do not need the developer test suite or fluvgeodata.

## Optional developer deployment tests

To test a new release, rerun Install R Packages with **Include developer test
data** checked, restart Pro, then run **Install > Test Elevation Reports
(Developer)**. This downloads the large fluvgeodata fixture package. It is not
part of normal installation and is never downloaded automatically by the test
itself. See the [developer test checklist](../tests/README.md).

For this development rollout, the installer selects the already-pushed elevation
fix recorded in `install/package-refs.R`; it does not depend on a new fluvgeo
release being published. Maintainers update these references when publishing
paired toolbox/backend releases. Other fluvgeo fixes are excluded.

## Prerequisites and troubleshooting

Keep using your organization-approved R and licensed ArcGIS Pro. There is no
exact R patch/minor-version requirement imposed by this toolbox. Individual R
packages and the Bridge still have their own requirements. Installation/loading
errors are failures to resolve, rather than reasons to force an R upgrade.
See [R selection and package installation](../dev/architecture/r-runtime.md).

If **R Session Info** already runs, the Bridge is working. Otherwise select R
under **Project > Options > Geoprocessing > R-ArcGIS Support**, and use Pro's
Bridge installation/check controls. If direct installation fails, download the
matching Windows binary ZIP from Esri's site and use Pro's install-from-file
option. Restart Pro and check the Bridge before running Install R Packages.
`arcgisbinding` comes from Esri, separately
from CRAN and the `arcgis` metapackage. The toolbox installer leaves it alone.
Esri also documents this R command for support staff:

```r
install.packages("arcgisbinding", repos = "https://r.esri.com", type = "win.binary")
```

Source: [Esri Bridge installation](https://developers.arcgis.com/r-bridge/installation/).

Packages go into R's default user library (`R_LIBS_USER`); its directory is
created if needed. No administrator installation is required. R determines the
path for the installed R version.
pak is given this single destination; other R library search paths remain
available for normal package loading.

The installer selects the Posit default or your explicit approved override for
this run, checks its source and Windows binary indexes, and restores previous
repository settings afterward. It does not cycle through mirrors. arcgislayers
and arcgisutils are available on CRAN; arcgisbinding comes separately from Esri.
Native R bootstraps released binary pak; pak plans and installs the selected FG
revisions and required reporting dependencies, preferring binaries and retaining
its normal cache for retries. Unrelated packages are not broadly updated.
pak uses one installation worker for this invocation. Installation, locks and
rerunning/reinstallation remain pak's responsibility; there is no custom
restart, retry or file-repair mechanism.
Network access to the selected repository and GitHub is required. Automatic
Bioconductor repositories are disabled for this installation, so pak does not
need to download Bioconductor's configuration to install the FG/report stack.
Previous settings are restored afterward.

Maintainers will manually publish FG Windows binaries, selected by a small
R-series/package-URL list and installed through the existing pak calls. There
is no custom artifact/build framework in the toolbox. This removes Rtools
from the intended normal analyst setup;
this checkout still selects the existing source distribution until real FG
release assets and supported-target qualification are ready. See the
[implementation and release plan](../dev/workflows/windows-binary-release-plan.md).
Linux Shiny deployments continue using their own source/build process.

The current fluvgeo source includes native code. Before FG builds, the installer
uses pkgbuild's real compile check. Missing tools stop with the official
[Rtools instructions](https://cran.r-project.org/bin/windows/Rtools/); obtain
organization approval for installation, restart Pro, then retry. The toolbox
does not install system software. If no compatible pak binary is available,
support can review the documented [stable pak binary repository option](https://pak.r-lib.org/reference/install.html);
it is never selected automatically.

For failures, retain the complete per-run text log whose location is printed in
Messages (the actual local path is not stored in the shared log). Logs are in
R's standard FluvialGeomorph user-cache directory and
include the selected repository, R version, library, stages and original warnings
and errors with sensitive details redacted. They also record R's version/platform/
architecture, OS family, library count/roles/paths/write access, and relevant package
versions and loaded status. pak details are refreshed after bootstrap. Path
structure is retained so cache and install destinations can be distinguished;
profile account names and network server identities are masked. Workstation/account
identities, private addresses, credentials,
URL queries and non-public repository URLs are filtered from native output too.
OS patch/build details and environment dumps are excluded. The native timeout is printed
and left unchanged. Distinguish an
unreadable repository index, an unavailable/incompatible package and a build/load
failure. Retry after resolving the reported cause; completed installations and
pak's cache remain available. An approved repository can be entered explicitly;
no TLS/proxy bypass is attempted.

If packages cannot be replaced, close Pro and other R applications, reopen Pro,
and run Install R Packages before analysis tools. Never delete another running
session's lock files. If a package has no compatible version for your approved
R, send the Messages output to the maintainer. Reports also need Pandoc; the
runtime discovers standard RStudio, Quarto and Positron locations automatically.

Rollback: keep the old toolbox folder, close Pro, reopen the previous toolbox and
run its installer before testing a representative report. Dependencies are shared
through ordinary R libraries, so restoring the old toolbox folder alone does not
restore earlier dependency versions. Maintainers should retain the prior tested
package/version inventory for diagnosis and recovery.
