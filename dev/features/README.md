# Features

- [Windows installation without Rtools](windows-binary-installation.md): accepted
  manual backend binary releases and minimal changes to the existing pak installer;
  activation awaits real tested release assets. No custom artifact/build framework.
  Current normal installation still uses FG sources. Linux Shiny deployment is separate.
- [Tool diagnostics and issue support](tool-diagnostics-and-issue-support.md):
  accepted highest-priority contract; pilot Level 1 Report, then Reports only.
  Level 1 pilot passes automated Pro/fixture checks and fixture log review;
  manual/failure checks remain. Diagnostics is implemented for all four supported
  Reports; the three additions await licensed tests. ReachMetrics is removed
  with owner approval. Other toolsets remain deferred.
- [Local rollout harness](rollout-test-harness.md): installation and test
  contract; licensed execution remains a separate verification step.

Describe cohesive user-visible or cross-cutting capabilities here when their behavior spans more than one implementation file. Link to authoritative decisions and schemas instead of duplicating them.

Before implementation, write the expert's intended outcome, scope, domain
meaning, invariants/constraints, missing or invalid-input behavior, unresolved
choices, and concrete acceptance examples here or in linked owners. Retain
source authority where relevant. Mark proposals and present the governing draft
for human acceptance; a feature description inferred from code is not approval.
After implementation, link verification and keep remaining drift explicit.
