# Update an existing reproducibleai scaffold

## Trigger and outcome

The owner wants newer shared scaffold guidance while preserving the project's
accepted requirements and local rules. A package upgrade alone does not update
these files. Use legacy migration for old layouts without a supported manifest.

## Procedure

1. Read the repository's instructions and governing goals. Inspect the exact
   repository, branch, manifest, working tree, and existing local rules.
2. Run `reproducibleai::plan_agentic_context_update(path)`. Planning changes no
   target files and uses only installed generation assets. Review inventory,
   operation classifications, full comparisons/diffs, and blocking findings.
3. Resolve uncertain meaning with the expert. Verified unchanged seeds can have
   mechanical proposals; mixed/customized text requires reconciliation. Preserve
   project intent and do not invent old seeds or infer authorship from prose.
4. Re-plan with named `resolutions` when needed. Each decision is `retain`,
   `defer`, or `replace`, with a reason; replacements include exact reviewed
   character content. Optional `baselines` must match recorded historical hashes.
   Never edit a frozen plan or change hashes just to suppress findings.
5. Present the final scoped diff and unresolved/deferred work for acceptance.
   Apply only the reviewed plan using `apply_agentic_context_update(plan,
   approved = TRUE)`. Approval of scaffold maintenance does not approve new
   scientific requirements or unrelated implementation. Existing write targets
   must be tracked and clean; unrelated working changes may remain.
6. Inspect the result and Git diff. Consolidate affected requirements/routes and
   resolved questions using `maintain-specification-consistency.md`. Refresh
   affected derived documentation through its normal workflow. Report partial
   alignment honestly; file hashes and structural checks do not prove meaning.

## Boundaries and recovery

A human can perform the complete review and resolution directly; an agent may
assist externally. No model, AI account, network call, or agent runtime is
required by the update functions. Each repository operates independently.

No automatic merge, deletion, rename, profile migration, Git commit/push, stash,
reset, dependency update, book presentation change, or sibling update is implied.
The applier rechecks scoped bytes/Git state, validates staged candidates, and
writes provenance last. On failure it attempts to restore only its own unchanged
writes; later edits are preserved and partial recovery is reported. Inspect that
evidence before further work. Preflight is not a filesystem lock.
