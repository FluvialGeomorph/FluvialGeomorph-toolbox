# Complete a development task

## Trigger

A requested repository change is ready to implement.

## Procedure

1. Read the governing project purpose and requirements through `AGENTS.md`, then
   the workflow named by the applicable route before choosing implementation or
   tools. Resolve any conflict with the governing purpose before proceeding.
2. Confirm the requested scope and current Git evidence. Before implementation,
   identify the governing, human-accepted requirements. If the framework or
   requirements are missing, use `conversational-onboarding.md` to establish and
   populate documentation first, then present it for acceptance. Do not substitute
   code inspection, plausible assumptions, or retrospective documentation for
   that review.
   If material intent or expected behavior is missing, use
   `conversational-onboarding.md` to ask a focused question and preserve progress.
3. Apply the [standard R / thin toolbox requirement](../goals/project-purpose.md#standard-r-ecosystem-and-thin-toolbox)
   before selecting mechanisms, including artifact/build and verification work.
   Name the existing R/package API that will own the behavior. If adding a custom
   layer, demonstrate a concrete required capability gap and surface the departure
   explicitly; do not infer one from hypothetical failures or generic feature
   approval. Prefer a short manual release procedure when it meets the need.
   Implement the smallest coherent change while preserving unrelated work.
4. Run checks proportionate to risk. If `.atbx` or a runtime file listed in
   `report/diagnostics-manifest.json` changes, refresh and check that manifest
   using the [source identity procedure](../schemas/report-diagnostics.md#maintaining-the-shipped-source-identity).
   Include the refreshed manifest in the same commit. This also applies to
   installer helpers/package references shared with Reports; a passing installer
   test alone does not verify Reports source identity.
5. Edit the existing artifact that owns the changed requirement or procedure; remove conflicting guidance rather than appending a completion narrative.
6. Review the final status and diff. Verify that the task route reaches current instructions without a historical report, and remove duplicate or superseded machinery.
7. Create a checkpoint only if useful unfinished state remains.

Use [specification consistency](maintain-specification-consistency.md) after
accepted decisions, when investigation/implementation exposes a contradiction,
and before handoff or completion. Reconcile affected owners and retire resolved
questions as work proceeds, not only in a final documentation update.

## Completion evidence

For an accepted specification change, identify affected design, code, data,
tests, and derived documentation, and bring them into conformance within the
authorized scope. Verify against the changed requirements. Keep any remaining
mismatch explicit in the owning feature or a useful checkpoint; do not declare
the affected implementation complete or compliant until it catches up.

Report changed behavior, verification performed, remaining risks, and any durable artifacts updated.

## Cross-repository completion and human review

Use the [local project role](../architecture/fg-project-role.md) before shared-boundary work. Select standard R/ecosystem facilities first and justify any custom layer against a demonstrated required gap. Follow [specification consistency](maintain-specification-consistency.md) during the loop: reconcile owners, affected consumers and remaining implementation/evidence gaps. Keep historical approval separate from current verification.

Refresh affected specification-book output with the native build/check commands in `spec-book/README.md`, using the local package-site/developer-only policy. Retain existing package, licensed GIS, manual and deployment verification gates; a scaffold or book check does not replace them. Preserve unrelated edits. No commit, push or publication is implied.
