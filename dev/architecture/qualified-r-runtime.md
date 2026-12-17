# How a Pro project uses the qualified R library

This is the runtime-selection contract for the local bundle deployment. Follow
the [installation commands](../../tests/README.md) and
[release acceptance](../workflows/rollout-release-acceptance.md). A project file
does not itself install, pin or choose these R packages.

## Two separate selections

| Selection | Where it is made | What it controls |
| --- | --- | --- |
| R installation | Pro Options -> Geoprocessing -> R-ArcGIS Support, R home directory | Which R engine the Bridge starts. Select the exact R version used for qualification. |
| R package library | `Start-FGArcGISPro.ps1 -BundleRoot ...` | Which installed package directory that new Pro process and its R workers use. |
| Source/dependency identity | Developer candidate JSON, resulting renv.lock and bundle.json | What was built/tested, expected package SHAs, R/platform and file hashes. These JSON files do not automatically configure Pro. |
| Project/toolbox connection | Add `<bundle>/toolbox/FluvialGeomorph.atbx` to the project | Which external R scripts execute; relative report/install links must remain with that archive. |

Esri documents [R engine selection](https://developers.arcgis.com/r-bridge/installation/)
separately from [R GP tool execution](https://developers.arcgis.com/r-bridge/geoprocessing/making-gp-tools/).
The launcher's `-RScript` checks the chosen engine but does **not** rewrite Pro's
R-home setting. Neither an .aprx file nor candidate JSON replaces that setting.

## A user machine with another R version

Each bundle currently requires the **exact R version, including patch number,
and platform used to build/test it**. bundle.json records the selected build R;
the lock, launch preflight and in-tool guard check that selection. A mismatch
stops; it does not rebuild packages or silently use the user's other installation.

This is a conservative qualification policy, not a claim that every R patch
release is incompatible. Compiled spatial dependencies, Bridge support and report
behavior need evidence for the actual runtime. A dependency lock alone does not
qualify a different R engine. We are deliberately not assuming a compatibility
range without tests.

The bundle includes an installed **package library**, not an R installation or
an ArcGIS license. **USACE-approved software versions constrain the supported
matrix.** Qualify against staff-approved R/Pro/Bridge combinations first. If the
bundle does not support a staff member's approved R, provide another qualified
bundle; do not ask them to install unapproved software. Side-by-side R is an
option only when the additional version is already organization-approved.
In Pro, select the matching R home, close Pro fully and launch the bundle
with its matching -RScript. Their existing R installation and libraries are not
upgraded by the deployment scripts. Pro's R-home preference is separate and may
need to be switched again when returning to another runtime.

The framework does not mandate one permanent R version. A maintainer can build
and qualify separate bundles for supported R/Pro/Bridge combinations, using the
same source pins where compatible. Keep each bundle's own lock, evidence and
qualification sidecar. Choose a small supported team matrix before the first
production release; the development machine's R is not that policy decision.
A future tested runtime range could relax this rule, but that is not implemented
or inferred from successful testing on one version.

The installer probes base R before loading any bundled compiled packages and
before copying a deployment directory. Its error reports required and detected
R/platform and directs the user to an approved compatible bundle or the FG
maintainer. It does not upgrade R. Release review must record the actual approved
target combination (`approved_runtime_verified`) with supporting evidence.

## What the launcher does

1. Verify the bundle file inventory/hashes and its passing distribution sidecar.
   `-AllowCandidate` is an explicit developer exception, not release approval.
2. Run the explicitly selected Rscript with `--vanilla` against the bundle's
   runtime checker. R version/platform, FG package paths/SHAs and lock must match.
3. Start a NEW ArcGISPro.exe process with these child-process environment values:

```text
R_LIBS=<bundle>/library
R_LIBS_USER=<bundle>/library
FG_ROLLOUT_BUNDLE=<bundle>
FG_ROLLOUT_RECEIPT=                 (empty during ordinary analyst use)
```

`R_LIBS` and `R_LIBS_USER` are standard R settings: R uses them to initialize
its package search path **at startup**. See [R's package-path documentation](https://stat.ethz.ch/R-manual/R-devel/library/base/html/libPaths.html).
`FG_ROLLOUT_BUNDLE` is our own variable identifying the manifest to verify.
The receipt variable enables extra test artifacts only in harness workers.

These values are set through ProcessStartInfo.Environment for the new process.
They are not written into Windows system/user settings, a global .Renviron, the
registry or the project. Already-running Pro/R processes cannot be reconfigured
this way. Close Pro completely, launch through this script, then open the project
(or pass `-Project C:/projects/example.aprx`). Supply the tested Pandoc directory
through `RSTUDIO_PANDOC` when required by that workstation.

## How the running tool checks the selection

The archive links to its R wrapper. The wrapper locates FG_utils.R, which detects
a delivered bundle by its adjacent bundle.json and refuses to run if launcher
settings are absent. It also rejects source outside the selected bundle. The shared qualified-runtime guard
puts `<bundle>/library` first with `.libPaths(..., include.site=FALSE)`. This
also prevents site libraries from being added to the intended search path.

The guard checks actual resolved fluvgeo, RegionalCurve and fluvgeodata package
directories and RemoteSha metadata against the bundle. It verifies R/platform
and the dependency lock hash, plus the exact tested Pandoc version. Shared package loading checks again afterward:
an already-loaded third-party namespace outside the bundle is rejected, including
one accidentally installed in R_HOME/library. Only R base/recommended packages
not explicitly locked in the bundle may resolve from the R installation. The
full locked package payload is verified
before launch/deployment. No package is downloaded or upgraded by these checks.

R can have packages loaded before a tool starts, so changing a path alone is
insufficient. A mismatch stops with restart/repair instructions; we do not unload
and replace DLLs inside a live Pro session. The GUI install tool validates this
selected environment. Repair installs into a NEW directory and requires restart.

## What is guaranteed, and what still needs licensed evidence

The contract is **verify or stop**, not an assumption that environment inheritance
always works. The `arcgis-pro` profile uses Pro's Python to invoke the actual registered tools and
requires receipts produced inside their running R sessions: actual R/platform,
bundle ID, backend SHA, library validation and loaded Bridge version/path. The
Bridge must be loaded from the bundle and match its configured version. This
tests the Pro Python/ArcPy -> Bridge -> R path rather than an unrelated command-line R.
It does not launch the interactive GUI. Release review separately requires a
witnessed launch through Start-FGArcGISPro.ps1 and successful GUI validation/tool
execution (`launcher_ui_verified`), with a supporting review artifact.
Analyst helpers support built-in Windows PowerShell 5.1 as well as PowerShell 7;
the developer coordinator requires 7.2+. Offline copy/mismatch tests can select
the staff shell explicitly and record its version. Include local script-signing
and execution policy in qualification. Do not ask staff to install an unapproved
shell or bypass policy; use the organization's approved provisioning route.

This workstation cannot yet prove that path: no licensed Pro installation is
available. The first licensed run must establish inheritance and registered
execution for the target Pro/R/Bridge pair. It cannot be replaced by offline
tests or the launcher's preliminary Rscript check. An untested runtime upgrade
requires qualification again. Report/graph values and figures have their own
acceptance checks in addition to runtime identity.

Opening an .aprx normally, launching Pro from its usual shortcut, using an old
Pro session or connecting a different checkout's toolbox does not select this
bundle; a bundled tool refuses missing launch settings. Legacy unbundled source
calls remain possible for backward compatibility and
are outside qualified deployment. Use the qualified launcher consistently.
The same project data can be used with different qualified releases by closing
Pro and choosing another retained bundle; its data is not rewritten by selection.

Rollback uses the same mechanism: fully close Pro, restore Pro's matching R-home
selection if the older bundle targets another R, and launch the previous
qualified bundle. Keep both bundle directories immutable and retain their
matching R/Pandoc/Pro prerequisites. The launcher is intentionally a small local
script; GitHub releases, a team share or another approved distribution channel
can carry the identical qualified payload without changing package resolution.
