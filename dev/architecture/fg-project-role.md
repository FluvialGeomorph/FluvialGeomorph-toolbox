# Structural role in FluvialGeomorph

## Authority

Verified against the maintained organization context. The owner explicitly
selected `FG-architecture` to inform this repository's scaffolding. It owns
organization roles and accepted migration decisions; this repository retains
authority over its implementation, tests, local releases and toolbox behavior.

| Authority | Consequence here |
| --- | --- |
| [System overview](../../../FG-architecture/dev/architecture/system-overview.md), [authority model](../../../FG-architecture/dev/architecture/authority-model.md), [capability ownership](../../../FG-architecture/dev/architecture/capability-ownership.md) | Maintain an independently versioned production ArcGIS client. Shared backend changes must account for existing consumers; passing tests do not establish scientific approval. |
| [ADR-0007](../../../FG-architecture/dev/decisions/adr-0007-owner-led-toolbox-redesign.md), [ADR-0008](../../../FG-architecture/dev/decisions/adr-0008-shiny-led-new-project-design.md) | Protect customer work and production ArcGIS while the owner designs new workflows. Do not turn testing work into an opportunistic toolbox redesign. |
| [ADR-0009](../../../FG-architecture/dev/decisions/adr-0009-stepwise-open-source-workflow-migration.md) | Develop replacements through shared `fluvgeo` methods and FG Studio, one accepted analyst outcome at a time. Reduce toolbox tools to thin orchestration as replacements qualify. Retiring obsolete tests does not retire production ArcPy derivations. |
| [ADR-0004](../../../FG-architecture/dev/decisions/adr-0004-folder-based-spatial-deliverables.md), [FGDB compatibility profile](../../../FGDB/dev/schemas/legacy-derived-feature-compatibility.md) | GeoPackage vectors/tables plus external GeoTIFF terrain are the developing delivery direction, not authority to convert this rollout's FileGDB inputs or reinterpret fields. Preserve the legacy producer contract. |
| [ADR-0006](../../../FG-architecture/dev/decisions/adr-0006-deterministic-user-tooling.md) | Analyst workflows remain deterministic and do not require AI services. `reproducibleai` supports development governance, not analyst runtime execution. |

## Working division of responsibility

- **This toolbox:** ArcGIS/Python/R orchestration, existing toolbox-specific
  geoprocessing, tool definitions, installation integration and production delivery.
- **fluvgeo:** shared calculations, geospatial contracts, validation, plots and
  reports; reusable open-source replacement methods belong there.
- **fgstudio:** implementation-first Shiny workflow, interaction, review and local
  persistence used to prove the new workflow. This work does not migrate ohwm2
  or customer application runtimes.
- **FGDB:** accepted identity/governance/compatibility and roll-up contracts.
  FG Studio implementation evidence feeds back into still-developing physical
  contracts; neither an app convenience nor an unresolved schema is authoritative.
- **fluvgeodata:** reusable backend fixtures. Their presence does not itself
  establish dataset units, datum provenance or license suitability for redistribution.
- **FG-User-Manual / FG-Tech-Manual:** production procedures and scientific methods
  respectively. Future workflow changes must identify impacts on both.

## Consequences for this harness

The immediate boundary is the installed-backend/legacy-client pair. Verify the
actual `.atbx` entry points as well as direct R calls. FileGDB compatibility and
native-unit preservation are current requirements; enterprise ingestion and new
GeoPackage physical schemas are not release criteria for this narrow rollout.

Numerical equivalence, schema compatibility and analyst acceptance are distinct
claims. Retain required field names/case, types, units and meanings even where a
future replacement improves a scientific method. Future producer tests must
inspect the original producer, both manuals, representative data, downstream
consumers and the applicable FGDB contract before freezing assertions.

Any later ArcPy cutover needs the contract tests, representative data, client
integration, documentation, scientific review where needed and recovery path
required by ADR-0009. Installing a scaffold, removing old tests or obtaining a
green offline check does not meet that cutover condition.

## Project-wide context and reading policy

The [participation agreement](../../../FG-architecture/dev/features/project-context-participation.md)
owns the common scaffold/routing and book-placement requirements. This toolbox's
native spec-book is developer-only ignored `dev-spec/` output, separate from
analyst execution and delivery. Its build procedure is in `spec-book/README.md`.
The [package distribution agreement](../../../FG-architecture/dev/features/r-package-distribution.md)
also applies, with local implementation/qualification gaps retained in the
existing Windows binary requirements. Neither book adoption nor this route
changes those user-owned rollout documents or installs packages for an analyst.

## Supported software and security maintenance

Follow [community-supported R series, verification and hardening evaluation](../../../FG-architecture/dev/features/supported-r-and-security-maintenance.md). Follow published R-community security support information at series level and account for rollout lag; the latest patch is not an automatic prerequisite. Record exact patches in ordinary test evidence and let R manage package constraints/dependencies. Framework/book checks alone do not qualify an application runtime. Reuse existing normal workflows; no new custom test runner, CI service or automatic production update is implied.
