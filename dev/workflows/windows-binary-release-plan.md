# Manual Windows binary releases and minimal toolbox installation

Accepted scope: [Windows no-Rtools requirements](../features/windows-binary-installation.md).
The owner explicitly removed the custom catalog/provenance/build framework.
The toolbox remains a thin ArcGIS Pro client using standard R and pak.

## 1. Prepare backend release assets manually

Read the backend repository's instructions and release requirements. Use the
reviewed release sources and standard R Windows package build/check procedure
(for example `R CMD INSTALL --build` with the matching approved maintainer
Rtools). Build fluvgeo and RegionalCurve for each supported R series/architecture;
R 4.5.x and 4.6.x x86_64 are the initial candidates. No per-patch build matrix is
required by toolbox policy. Exclude held backend changes and complete the
backend's own release checks.

Attach standard package ZIPs to the backend's versioned GitHub release along
with its portable source tarball, under the usual release authorization. Use
unambiguous asset names for the R series if both builds share a release. Keep
published release assets stable. A short backend release checklist is sufficient;
no toolbox build script, custom provenance metadata or artifact schema is needed.
Linux Shiny deployments continue using their existing sources and Linux process.

## 2. Select release URLs in the existing toolbox configuration

`install/package-refs.R` retains `fg_install_distribution = "source"` for the
current transition and an initially empty `fg_windows_binaries` list. To prepare
a binary candidate, fill each supported R-series entry with named package URLs:

```r
# Shape only: replace with actual, tested release asset URLs.
fg_windows_binaries <- list(
    "4.5" = c(RegionalCurve = "<HTTPS release ZIP URL>",
              fluvgeo = "<HTTPS release ZIP URL>"),
    "4.6" = c(RegionalCurve = "<HTTPS release ZIP URL>",
              fluvgeo = "<HTTPS release ZIP URL>")
)
```

Include fluvgeodata only for supported developer opt-in installation. Set the
distribution to `windows-binary` for the candidate. Never populate production
configuration with these placeholders. The installer selects the running R's
major/minor entry, passes explicit binary URL references to pak and constrains
dependencies to Windows binaries. Missing entries fail with support guidance;
binary mode never falls back to the transitional GitHub source path.

## 3. Test and adopt

Run focused installer tests and the existing maintainer installer checks. On a
clean approved Windows/R/Bridge environment without Rtools, run the actual Pro
installer, load the packages and execute a representative report. Check existing
installation, upgrade, retry, explicit reinstall and an approved CRAN override.
Record versions tested, inspect ordinary logs and retain the preceding backend
release URLs for recovery. Native code must actually execute; a solver plan or
a test on the compiler-equipped maintainer machine is insufficient.

Complete the existing [release checklist](rollout-release-acceptance.md), update
installer help for the now-qualified binary path through the existing updater,
and publish/adopt the paired toolbox under the normal release authorization.
Until then, source mode remains explicitly active and may require Rtools.
No customer/Linux deployment changes, CI/CD or held backend scientific fixes
are authorized by this installer work.
