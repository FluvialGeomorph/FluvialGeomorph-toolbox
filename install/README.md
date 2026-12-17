# Qualified ArcGIS Pro installation

The forthcoming rollout uses team-qualified bundles instead of downloading the
latest R packages on each analyst machine. GitHub releases remain a publishing
channel. No GitHub CI/CD is required. The current candidate is not yet approved
for production distribution.

Use the [local installation, testing and rollback runbook](../tests/README.md).
For the unfamiliar R-library selection mechanism, read
[how a Pro project uses its bundled packages](../dev/architecture/qualified-r-runtime.md):
Pro chooses the R engine, the launcher selects the package directory, and actual
runtime checks reject mismatches. Adding a toolbox to a project alone does not
select or install the qualified package library.

Each bundle targets its exact tested R version/platform. R itself is a separate
prerequisite. USACE-approved staff versions govern the supported combinations;
provide a compatible qualified bundle instead of requesting unapproved software.
Side-by-side R is appropriate only when that version is approved too. The installer
reports required/detected R before copying if they differ. Multiple supported R/Pro combinations require
separately qualified bundles. The development machine does not set a permanent
team R version.

`Install-QualifiedBundle.ps1` verifies and copies a qualified release into a new
directory. `Start-FGArcGISPro.ps1` launches a new Pro process with that library.
Both support the Windows-provided PowerShell 5.1; follow local script-signing and
execution policy. PowerShell 7.2 is required only for the developer coordinator.
Keep the toolbox's report/install folders together. The existing GP installer
tool now validates the selected runtime; true/reinstall gives safe repair
instructions rather than upgrading loaded libraries. Retain the prior bundle
and close Pro completely before switching releases.
