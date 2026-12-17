# Install or upgrade in ArcGIS Pro

1. Download the toolbox release ZIP, or pull the requested testing revision.
   Unzip it into a new folder. Keep your previous version until testing passes.
2. Add `FluvialGeomorph.atbx` to your Pro project. Keep its accompanying folders.
3. Close other R applications. In Pro, run **Install > Install R Packages**.
   Leave **reinstall** and **Include developer test data** unchecked. Read
   **Messages** for progress.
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
Bridge installation/check controls. `arcgisbinding` comes from Esri, separately
from CRAN and the `arcgis` metapackage. The toolbox installer leaves it alone.
Esri also documents this R command for support staff:

```r
install.packages("arcgisbinding", repos = "https://r.esri.com", type = "win.binary")
```

Source: [Esri Bridge installation](https://developers.arcgis.com/r-bridge/installation/).

Packages go into R's default user library (`R_LIBS_USER`); its directory is
created if needed. No administrator installation is required. R determines the
path for the installed R version.

The installer preserves R's configured repositories and supplies CRAN for a
vanilla installation. arcgislayers and arcgisutils are available on CRAN;
arcgisbinding still comes separately from Esri as described above. R/remotes
installs and updates dependencies for the selected packages; it does not run a
global update of unrelated packages. Network access to the configured repositories
and GitHub is required. Required compiled source packages may need approved build tools.

If repository downloads time out, retain the complete warning URL and duration
from Messages. Restart Pro after updating the toolbox to clear prior session
repository settings, then retry Install R Packages. Distinguish a slow download
from a blocked/unreachable host before changing R's native timeout setting;
repeated retries or a larger timeout cannot repair a blocked host.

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
