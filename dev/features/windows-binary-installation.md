# Windows installation without Rtools

## Accepted scope and status

On 2026-12-21 the owner selected normal installation without Rtools for Windows
ArcGIS Pro users, then explicitly simplified the design to **manual backend
Windows binaries and a minimal toolbox installer change**. This replaces the
earlier custom catalog, provenance, verification and build framework.
Follow the [standard R / thin toolbox requirement](../goals/project-purpose.md#standard-r-ecosystem-and-thin-toolbox)
and [manual release plan](../workflows/windows-binary-release-plan.md).

The installer supports explicit binary release URLs through pak. Existing source
installation remains selected until real release assets are supplied and tested.
No binaries have been published or licensed Pro qualification claimed here.

## Requirements

1. **Maintainers publish standard package binaries.** Manually build and test
   fluvgeo and RegionalCurve Windows R package ZIPs with standard R tooling, and
   attach them to the backend packages' versioned GitHub releases. Retain source
   tarballs. Start with separate builds for approved R 4.5.x and 4.6.x x86_64
   environments; ordinarily reuse them across patch updates within each series.
   Those series are candidate targets until tested, not an exact R patch gate.
   A GitHub automatic source ZIP is not a Windows package binary.
2. **The toolbox selects assets, not a custom distribution system.** Keep the
   distribution choice and a named list of R-series-to-package-URL mappings in
   the existing `install/package-refs.R`. Use exact versioned release URLs, not
   `latest`. A missing target/package URL gives a clear maintainer-support error.
   There is no separate catalog schema, embedded provenance file, custom archive
   inspection, digest layer, build service or toolbox-owned backend builder.
3. **pak owns installation and dependencies.** Pass explicit
   `<package>=url::<binary ZIP URL>` references and existing reporting packages
   to the current joint pak plan/install calls. Keep required dependencies,
   `upgrade = FALSE`, the default user library and native cache/reinstall behavior.
   Scope pak's documented platform option/environment to Windows binaries for
   both planning and installation. A missing dependency binary stops rather than
   compiling; do not probe/install Rtools in binary mode. Restore prior settings.
   Standard package metadata and pak's plan provide name/version checks; do not
   invent another package identity or compatibility framework.
4. **Keep the analyst interface.** Preserve Install R Packages inputs, saved
   calls, Bridge prerequisite, configured CRAN endpoint, scoped settings and
   existing redacted diagnostics. Bootstrap helpers from standard Windows
   binaries. fluvgeodata remains developer opt-in; provide its binary URL only
   when that optional installation is supported. No broad dependency upgrades,
   custom retries, DLL repairs or library bundles.
5. **Keep platform responsibilities separate.** This feature removes compiler
   setup for the Windows ArcGIS Pro toolbox. FG Shiny deployments remain Linux
   deployments using their existing source/build process. Do not change ohwm2,
   customer apps, lockfiles or Linux recipes. Rtools remains a maintainer Windows
   build tool. Shared package APIs, scientific results and dataset contracts stay
   unchanged. No GitHub CI/CD or automatic release publication.

## Verification and release acceptance

- Focused tests cover R-series selection, developer opt-in, binary-only planning
  and installation, exact requested package references, failure before a source
  build, reinstall, option restoration and standard installed-version checks.
- A real pak 0.11.1/R 4.6.0 component probe successfully planned and installed a
  compiled digest Windows ZIP directly from an HTTPS repository URL, without
  a custom downloader or verification layer. That proves the chosen package
  manager integration, not FG or Pro qualification.
- Earlier dependency projections for R 4.5 and 4.6 had 153 plan rows and no
  non-FG source/missing-binary-name gaps. Treat this as preliminary metadata
  evidence; do not retain a new toolbox inventory/build framework to produce it.
- Before enabling binary distribution, manually test the actual FG release ZIPs
  on a fresh approved Windows/R/Bridge installation without Rtools, including
  required dependencies, loading, a representative licensed Pro report, retry
  and explicit reinstall. Check an existing user's upgrade too. Record actual
  R/Pro/Bridge/pak/backend versions and retain previous release URLs for recovery.
  Use the existing installer checks and release checklist; no new test platform.
- Missing packages, blocked release URLs and native R/pak errors remain visible.
  No-Rtools installation does not promise error-free networks, frozen CRAN
  dependencies or support for every future R version. No binary-to-source fallback.
