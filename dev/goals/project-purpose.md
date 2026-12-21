# Purpose and current rollout boundaries

## Authority and status

The owner approved simplifying installation on 2026-12-17. ArcGIS Pro is the
analyst interface: Install R Packages installs the intended FG revisions through
standard R package management; Test Elevation Reports automates licensed smoke
tests. Analysts install and test through toolbox tools. Keep useful local R/Python tests.
Regular users do not need developer acceptance tests or the heavy fluvgeodata
fixtures. Developer test-data installation is an explicit, default-off option.
**Do not introduce GitHub CI/CD.**

On 2026-12-21 the owner accepted normal toolbox installation without Rtools as
the goal for Windows ArcGIS Pro users and requested a plan for FG Windows binary
release assets and installer adoption. The [requirements](../features/windows-binary-installation.md)
and linked plan specify manual backend binaries and a minimal pak-based installer
change; the owner explicitly rejected the custom artifact/build framework.
Linux Shiny deployments retain their own source/build process.
The current installer still uses FG sources pending binary qualification;
release publication and licensed Pro qualification remain separate.

Assume a vanilla R installation and R defaults. Install packages in the default
user library. USACE staff use the currently organization-approved R/Pro versions.
Do not impose an exact R patch or minor version. Package-declared
requirements and actual installation/loading determine compatibility; record the
versions tested without claiming that every untested combination works. Explain
failures without asking staff to bypass software approval. Other fluvgeo fixes
remain on hold.

## Standard R ecosystem and thin toolbox

Use standard R and established R ecosystem capabilities for installation,
dependencies, package identity/compatibility, downloads, caching, locking and
reinstallation. The toolbox supplies only the small integration needed to select
backend releases and expose them through ArcGIS Pro. Manual backend binary
publication is a release task, not a reason to build a distribution framework here.

Do not add custom artifact catalogs/schemas, embedded package provenance,
archive/DLL inspectors, qualified-library bundles, backend build frameworks or
recovery controllers to satisfy ordinary installation. Before proposing another
layer, identify the standard API considered, demonstrate the concrete required
capability it cannot provide, and explain the smallest necessary addition and
maintenance cost. Surface a departure explicitly for review; general approval
of a feature or a detailed proposal does not silently waive this constraint.
Routine parameter selection and small wrappers around existing APIs need no
additional approval. Feature documents and verification plans must obey this
requirement rather than expanding it through speculative safeguards.

This preserves the earlier removal of the qualified-bundle framework in
`1bf52ae` (Restore standard R installation and ArcGIS Pro test tools) and the
pak contract's instruction not to invent package-management machinery. Those
requirements were already routed through AGENTS -> goals -> runtime/harness;
the repeated failure was applying them too narrowly to dependency solving,
while treating custom artifact/build machinery as exempt.

## Purpose

Read [the toolbox's FG structural role](../architecture/fg-project-role.md)
for organization authority and the maintained production/migration boundary.

Maintain the production legacy ArcGIS Pro workflow while `fluvgeo` supplies
reusable scientific functions, FG Studio proves replacements, and FGDB develops
the shared data contracts. Analysts need reproducible installation, compatible
tools and trustworthy reports for existing projects.

`reproducibleai` governs written requirements, ownership, decisions and evidence.
It is development tooling, not an ArcGIS runtime dependency, scientific validator
or substitute for licensed integration tests. This mixed R/Python repository uses
the **base** profile; it is not being converted into an R package.

## Confirmed scope for this increment

- Implement a bounded local harness and release acceptance checks for the
  elevation-report rollout and its installer/backend boundary.
- Develop the accepted diagnostics and issue-support pattern first on Level 1
  Report, then on the Reports toolset only. Defer Levels while its functions
  evolve through fgstudio/fluvgeo; Graphs and other toolsets are also deferred.
- Preserve native elevation values and existing feet/NAVD88 defaults. Report
  units and datum text are explicit declarations, not source/datum conversions.
- Preserve established feature names, field names/case, logical types, units and
  meanings. Future FGDB normalization cannot silently change legacy outputs.
- Keep the other `fluvgeo` fixes on hold. Describe their effect on release
  readiness; do not repair or commit them as part of harness implementation.
- Remove obsolete ArcMap testing at the owner's request. Git history provides
  recovery; maintain no detailed retirement archive or retrospective test ledger.
- Preserve unrelated changes, including the existing root `Readme.md` edits.

## Design boundaries

The current increment covers four registered Level 1 report/graph tools,
their five R source wrappers, archive integrity and external script links,
candidate installation and the supported native-unit scenarios. It does not
promise every historical tool is covered or certify all 52 commits accumulated
since the prior backend release. Broader release changes require their own review.

The separately accepted diagnostics increment covers the four supported Reports
entries, starting with `LevelOneReportb`. Level 1 and Level 2 use their newer b
scripts; obsolete ReachMetrics is removed with owner approval. Install > Test
Reports now provides the preset smoke/logging check for these four tools;
licensed execution is still pending. The four-tool elevation test suite does
not expand production logging
scope into the separate Graphs toolset. User guidance and issue-entry support
are part of the Reports diagnostics work.

New reusable replacement methods belong in `fluvgeo`; existing toolbox-specific
ArcPy derivations remain supported here until a qualified cutover. This increment
tests orchestration, definitions, version selection, ArcGIS execution and delivery.
Accepted FGDB compatibility contracts constrain output assertions. Unresolved
physical schemas remain unresolved, rather than becoming inferred requirements.

## Deliverables and acceptance

### Highest-priority capability: Reports diagnostics and issue support

The owner identified this as the project's highest-priority improvement on
2026-12-18: extend the tool-log -> GitHub issue -> maintainer/agent investigation
-> identifiable fix -> user retest workflow demonstrated by issue #51 to all
supported tools over time. On 2026-12-18 the owner accepted the
[diagnostics contract](../features/tool-diagnostics-and-issue-support.md) with a
Level 1 Report pilot and implementation restricted to Reports for this phase.
Verify the logging procedure there, then retain the pattern for later toolsets.
The owner plans to repoint many Levels tools to functions proved through
fgstudio in fluvgeo, so their logging overhaul is deferred. Provide advice and
the accepted simple guidance for users submitting issues. The owner reaffirmed
the two-computer issue/log/retest workflow at session close and wants it reused.
The earlier 71-tool audit is
background, not authorization for an all-tool rollout. This does not resume
held backend fixes, authorize automated issue posting or change scientific/data
contracts. Following successful Level 1 fixture/log review, the owner authorized
extension on 2026-12-21. All four supported Reports are instrumented; qualify
the three additions in licensed Pro. Remaining pilot acceptance gaps stay open.

### Existing elevation-rollout deliverables

1. [Current test inventory](../architecture/test-inventory.md) with actual
   entry points, coverage limits and remaining gaps.
2. [Concrete harness design](../features/rollout-test-harness.md) specifying
   profiles, isolation, fixtures, outputs and implementation order.
3. [Release acceptance matrix](../workflows/rollout-release-acceptance.md)
   distinguishing observed passes, missing tests and unavailable licensed checks.
4. Executable local tests, the familiar toolbox installer and the
   [operator runbook](../../tests/README.md), with actual verification evidence.

Implementation and its verification must distinguish completed local checks from
unavailable licensed execution. No scaffold, test count or local source load can
certify deployment. No GitHub Actions, release publication or application/data
cutover is part of this work.

## Cross-project authorities

- [FGDB legacy producer compatibility](../../../FGDB/dev/schemas/legacy-derived-feature-compatibility.md).
- [Backend elevation audit](../../../fluvgeo/dev/architecture/level-1-elevation-unit-audit.md).
- [Current toolbox elevation integration](../workflows/level-1-elevation-reporting.md).
