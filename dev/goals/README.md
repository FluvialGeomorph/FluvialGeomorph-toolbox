# Goals

Start with [project purpose and rollout boundaries](project-purpose.md).
The owner accepted the Windows ArcGIS Pro goal of normal installation without
Rtools on 2026-12-21. Follow the [accepted binary requirements](../features/windows-binary-installation.md)
and [implementation plan](../workflows/windows-binary-release-plan.md).
The owner requires manual backend binaries and minimal toolbox changes using
standard R/pak; the [standard R requirement](project-purpose.md#standard-r-ecosystem-and-thin-toolbox)
governs proposed mechanisms as well as code. Current source installation can
still require Rtools until real release assets are tested and selected.
This decision does not change Linux Shiny deployment.

The owner identified tool-generated diagnostics and issue-driven support as the
highest-priority improvement on 2026-12-18. The
[accepted Reports diagnostics contract](../features/tool-diagnostics-and-issue-support.md)
started with Level 1 Report. After successful automated licensed execution and
fixture/log review, the owner authorized extension to all supported Reports on
2026-12-21 while keeping manual/failure/cancellation gaps explicit. The three
added Reports await licensed verification. Levels and other toolsets are deferred. The broader
inventory remains background; this does not resume held backend fixes or
authorize a general toolbox rewrite. The elevation-report rollout harness
remains the local verification foundation.

Help project experts express and review the written specification that governs
the work. Tooling supports their authorship; experts retain authority over intent.

Record maintained project scope, desired outcomes, constraints, and success criteria here. Update these artifacts when the repository's intended outcomes change.

Before feature implementation, populate purpose-named goal/requirement artifacts
and link them here. State the project's core problem, users, desired outcomes,
scope, design boundaries, and acceptance criteria; distinguish confirmed intent,
observed legacy behavior, proposals, and unknowns. Present the governing documents
for human acceptance. Creating this scaffold does not populate or accept them.

Keep stable purpose distinct from the current increment. Subsequent agents must
read the linked governing purpose and requirements before selecting feature
workflows; those workflows must not silently weaken the project's goals.
