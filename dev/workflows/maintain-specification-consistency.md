# Consolidate decisions and keep the specification consistent

## When to use this procedure

Use during the agent loop: after a material decision is accepted, when new
evidence or changed scope exposes a conflict, and before a handoff or completion.
Do not defer consolidation until implementation ends. Follow affected concepts
and references; a full-repository rewrite or scan after every chat turn is not
required. Expand the search when a finding reveals another affected owner.

## Procedure

1. **Recover authority and scope.** Identify the governing requirement, the
   accepted decision or new evidence, and its owning artifact. Distinguish draft,
   accepted, implemented, and verified states. Acceptance resolves only its stated
   scope; it does not deliver a feature or settle unrelated choices. If accepted
   requirements genuinely disagree, use their governing authority and consult
   the accountable expert where meaning is unresolved. Do not choose by recency
   or convenience alone.
2. **Search beyond the latest paragraph.** Use repository search for the affected
   concepts, symbols, former wording, and open-question/proposal language. Follow
   incoming links and inspect relevant goals, features, contracts, decisions,
   procedures, indexes, and resumable state. Include user/API documentation,
   examples, and derived copies when they convey the affected requirement.
   Search synonyms and read context; exact-word matching alone misses conflicts.
3. **Consolidate in place.** Update the owning requirement and its current status,
   retaining accepted scope, authority, and useful rationale. Retire resolved
   questions and superseded alternatives from standing instructions; replace
   duplicate summaries with concise owner links. Update affected references in
   the same pass instead of appending another chronological approval paragraph.
   Preserve genuinely open questions and their reason. Historical decisions may
   remain with an explicit historical/superseded boundary; Git preserves earlier
   wording without making it current guidance.
4. **Reconcile consequences within authority.** Identify affected implementation,
   tests, and derived documentation. Regenerate affected outputs from their
   sources. Perform only authorized changes; keep outstanding code/data drift
   and out-of-scope consumer work explicit in the owning requirement or useful
   checkpoint. Do not rewrite scientific intent, change coefficients, approve a
   draft, or refresh evidence baselines merely to remove a contradiction.
5. **Verify the current route and remaining gaps.** Repeat the targeted search
   and read the affected entry point -> governing owner -> contract/procedure
   chain without relying on chat history. Check that resolved questions no
   longer invite repeated elicitation, linked summaries agree, and pending work
   is still labeled accurately. Use link/structural checks where applicable,
   while reviewing semantics separately. If ambiguity changes scientific meaning
   or permitted action, surface the conflict for review rather than guess.

## Completion evidence

Briefly report the consolidated decision, affected owners/routes, checks, and
remaining conflicts or implementation gaps. Update existing owners; no parallel
requirements registry, routine consolidation report, or new execution engine is
needed. Consistency checks support instruction quality but do not by themselves
prove effective agent behavior or scientific validity.
