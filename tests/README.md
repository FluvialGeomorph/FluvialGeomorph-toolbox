# Local rollout verification and deployment

This mixed R/Python toolbox is not an R package. All commands are local and
maintainer driven; there is no GitHub CI/CD. Developer profiles require PowerShell
**7.2 or newer**; analyst install/launch scripts also support built-in Windows
PowerShell **5.1**, with no new staff shell installation required.
Read the [harness contract](../dev/features/rollout-test-harness.md) and
[release matrix](../dev/workflows/rollout-release-acceptance.md) for scope and gates.
Run from the toolbox root. Keep outputs outside all source repositories.

## 1. Select runtimes and bootstrap developer tools

```powershell
$rInstall = (Get-ItemProperty 'HKCU:\SOFTWARE\R-core\R').InstallPath
$rScript = Join-Path $rInstall 'bin/Rscript.exe'
# Override with the exact R selected by the target Pro R-ArcGIS Bridge.
$python = 'C:/path/to/developer-python/python.exe'
$tools = 'C:/FG/tools/r-library' # NEW dedicated directory
& $rScript --vanilla tests/bootstrap-local-tools.R $tools
$env:R_LIBS = $tools
$env:LC_ALL = '.UTF-8'
$env:RSTUDIO_PANDOC = 'C:/path/to/pandoc-directory'
```

Offline deployment tests default to Windows PowerShell 5.1 when present. Select
another approved target with `-AnalystPowerShell C:/path/to/pwsh.exe`; the result
records its version. Script signing/execution must follow organization policy;
do not bypass that policy. Qualification must exercise the staff deployment shell.

Supply Python with pytest (the development verification used pytest 8.4.2).
Install it explicitly into a dedicated virtual environment. For licensed runs,
use a **Pro-cloned** environment with ArcPy, a usable license and pytest; do not
modify the vendor's default Python environment. Pro, R, Bridge, Pandoc and any
native build tools are explicit workstation prerequisites. Record their versions;
do not assume registry-default R equals Pro's selected R. This workstation lacks
ArcGIS Pro and cannot certify the licensed profile.

Each bundle requires its exact tested R version/platform. USACE-approved staff
versions constrain the supported matrix. Build a compatible bundle for those
versions; side-by-side R is an option only when that version is approved too.
Incompatibility reports required/detected R before copying and directs staff to
the FG maintainer, never an unapproved upgrade. The framework can produce separate bundles for supported team combinations;
this development workstation does not determine the production R standard. See
[R-version policy](../dev/architecture/qualified-r-runtime.md#a-user-machine-with-another-r-version).

## 2. Prepare an installed candidate

Copy `tests/rollout.example.json` to a local configuration (for example
`tests/qualification.local.json`, ignored by Git). Set all three FG package refs
to full immutable commit SHAs. For licensed qualification set `arcgis_binding` to:

```json
{"version": "THE_SUPPORTED_NUMERIC_BRIDGE_VERSION", "repository": "https://r.esri.com"}
```

The example's null Bridge permits R-only development; it cannot pass the release
gate. Select the Bridge version supported by your actual Pro/R installation,
not a guessed version. The fixture declaration identifies the baseline data.
Review fixture/schema changes before choosing another data revision.

```powershell
$candidate = 'C:/FG/qualification/candidate-001' # must not exist
& ./tests/run-rollout.ps1 -Profile candidate-install -RScript $rScript `
  -Config tests/qualification.local.json -Output $candidate -TimeoutSeconds 2400
$bundle = Join-Path $candidate 'bundle'
```

This freezes source, resolves dependencies in a new staging library, applies
explicit FG pins last, snapshots a lock and restores it into a second empty
library before running real reports. Unpinned Remotes resolution is disabled;
renv's system sandbox plus complete per-package checks prevent dependencies in
R_HOME/library from hiding missing bundle payloads. Source/package/API mismatch fails. No
analyst library is updated. Network/native-build failures remain failures.

For a controlled retry with the **same** package pins and R, use
`-DependencyLock C:/prior-run/resolved.lock` and a new output directory. The lock
must match configured SHAs. To start from versions already installed on a
developer workstation, opt in to `-SeedInstalled`; this copies dependencies into
staging read-only, but still requires lock capture and second-library restore.
It does not qualify those dependencies without the subsequent tests.

Dirty source is permitted for development exercises. A distributable candidate
must be rebuilt from a clean reviewed commit; editing or committing source after
bundle creation does not change or qualify that frozen bundle. Never hand-edit
a finished library, manifest or frozen toolbox to repair a run.

## 3. Run bundled offline checks

```powershell
& ./tests/run-rollout.ps1 -Profile offline -RScript $rScript -Python $python `
  -Bundle $bundle -Output 'C:/FG/qualification/offline-001'
```

Release evidence must use `-Bundle`. Development-only source verification can
omit that flag and select `-BackendSource C:/clean/fluvgeo-checkout`; it cannot
establish installation or ArcGIS readiness. The older focused commands remain:

```powershell
& $rScript --vanilla tests/check-level-1-atbx.R
& $rScript --vanilla tests/check-level-1-elevation.R
```

Do not run unrestricted testthat discovery. The retained gradient test has a
hard-coded fixture and writes beside inputs; it is deliberately excluded.
Obsolete ArcMap tests and the invalid package-style stub are removed; Git history
is sufficient recovery.

## 4. Automate acceptance on a licensed Pro workstation

Close existing Pro sessions. Select the exact licensed Pro Python and R pair,
set the Pandoc environment variable above and use the **same immutable bundle**:

```powershell
$proPython = 'C:/path/to/Pro-cloned-environment/python.exe'
& ./tests/run-rollout.ps1 -Profile arcgis-pro -RScript $rScript `
  -Python $proPython -Bundle $bundle `
  -Output 'C:/FG/qualification/pro-001' -TimeoutSeconds 18000
```

No clicking is required for the twelve cases: the runner imports the actual
`.atbx` using ArcPy and invokes four registered tools with feet/default NAVD88,
metres/custom reference and metres/blank reference. Each gets a fresh worker,
real Bridge receipt, disposable fixture copy and checked DOCX or graph. Actual
loaded package SHA/library, R and Bridge must match the candidate. Missing Pro,
license, Bridge configuration or pytest returns UNAVAILABLE, exit 2, never PASS.

Inspect `result.json`, `licensed/junit.xml`, case `runtime.json`, DOCX and PNG
outputs. Automated checks cover execution, input integrity, graph labels and all
elevation values. Maintainers still review report figures/labels/representative
values and exercise existing saved calls and the UI's blank-datum behavior.
Automation does not certify every historical tool or replace scientific review.
Also launch the actual GUI through the qualified launcher and run validation plus
a representative tool; record `launcher_ui_verified`. The automated ArcPy profile
does not itself exercise ArcGISPro.exe startup or existing-process reuse.

## 5. Review and gate promotion/distribution

Copy the [review](evidence/review.example.json) and
[backend-check](evidence/backend-check.example.json) templates into a local
qualification folder. They intentionally start incomplete. Bind them to the
bundle ID and actual backend SHA; attach relative supporting artifact paths and
SHA-256 hashes (`Get-FileHash -Algorithm SHA256`). Record real backend full tests,
completed package check, broader release-delta review, warnings disposition,
report review, approved-runtime confirmation, payload redistribution approval and witnessed rollback. Never
change evidence merely to silence a failure. Six known backend failures remain
on hold and block a release today.

```powershell
$evidence = @('C:/FG/qualification/offline-001/result.json',
  "$candidate/result.json", 'C:/FG/qualification/pro-001/result.json')
& ./tests/run-rollout.ps1 -Profile release -Bundle $bundle -Evidence $evidence `
  -Review 'C:/FG/qualification/review.json' `
  -BackendCheck 'C:/FG/qualification/backend-check.json' `
  -Output 'C:/FG/qualification/gate-001'
```

Only after separate publication authorization and passing pre-promotion review,
publish the exact stable backend/toolbox source. Do not move a published tag.
Then run the actual installer-validation tool and default report after restart:

```powershell
& ./tests/run-rollout.ps1 -Profile live-install -RScript $rScript -ReleaseTag 'vYYYY.MM.DD' `
  -Python $proPython -Bundle $bundle -Output 'C:/FG/qualification/live-001' `
  -TimeoutSeconds 6000
& ./tests/run-rollout.ps1 -Profile release -Bundle $bundle -Evidence $evidence `
  -Review 'C:/FG/qualification/review.json' `
  -BackendCheck 'C:/FG/qualification/backend-check.json' -Distribution `
  -LiveEvidence 'C:/FG/qualification/live-001/result.json' `
  -Output 'C:/FG/qualification/distribution-001'
```

`live-install` checks the explicitly selected published stable backend tag; it does not
resolve or upgrade analyst dependencies. The final gate writes `qualification.json`
only on PASS. Publish/distribute the exact bundle plus this sidecar, renamed to
`<bundle-directory>.qualified.json` or passed explicitly to the installer. Review
package/data license terms before external redistribution. GitHub release assets,
a controlled team share or another approved store can carry the same payload.
No profile publishes, pushes, tags or changes Git state.
Selecting an older published tag is supported when it is the approved staff
baseline. A newer FGDB/FG Studio backend release does not invalidate an unchanged
qualified legacy bundle. Never move a published tag or implicitly follow latest.

## 6. Install, launch and roll back

Read [how Pro finds and verifies bundled R packages](../dev/architecture/qualified-r-runtime.md)
before the first deployment. The Bridge R-home choice and the launcher's package
library choice are separate; an .aprx file does not make either choice for you.

```powershell
& ./install/Install-QualifiedBundle.ps1 -BundleRoot 'D:/received/bundle' `
  -Qualification 'D:/received/qualification.json' `
  -Destination 'C:/FG/releases/release-001' -RScript $rScript
& ./install/Start-FGArcGISPro.ps1 -BundleRoot 'C:/FG/releases/release-001' `
  -RScript $rScript -ArcGISProExe 'C:/path/to/ArcGISPro.exe' `
  -PandocDirectory 'C:/path/to/tested/pandoc-directory'
```

Use a local directory with sufficient disk space and the tested R/Pandoc/Pro
versions. Fully close existing Pro first so a new process receives its library
selection. Keep `.atbx`, report and install files together inside the bundle;
add **that bundle's toolbox** to the project. Do not copy only the archive into
another checkout. Runtime checks reject mixed copies and changed package SHAs.
For manual candidate testing, the launcher has an explicit `-AllowCandidate`
flag; it is not distribution approval.

The existing `InstallFGRpackages` GP name and Boolean parameter remain callable.
Its purpose is now validation of the selected qualified runtime. False validates;
true stops with safe repair instructions. Repair means a NEW qualified directory,
not reinstalling into loaded DLLs. This is a deliberate installer policy change.

Rollback: close Pro, launch the retained previous qualified directory and run a
representative feet report. If it targets another R version, first restore that
R-home selection in Pro. No package uninstall, global R-library rewrite or
system environment change is necessary. Identical deployment is idempotent;
an existing different destination is refused. If copying fails, a uniquely named
staging directory may remain for diagnosis; the active release stays untouched.

Every run writes result.json plus hashed evidence. Exit 0 means its profile
passed, 1 failed, 2 unavailable. A profile pass is narrower than release approval.
Review logs before external sharing; keep restricted project data and credentials
out of artifacts. Qualification hashes detect accidental changes, not malicious
maintainer forgery; distribute through a trusted team channel.
