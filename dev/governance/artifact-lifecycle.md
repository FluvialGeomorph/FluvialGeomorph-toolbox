# Agentic-context artifact authority and lifecycle

1. Recover governing purpose and accepted requirements through `AGENTS.md` and
   `dev/goals/README.md` before selecting a feature procedure. The written spec
   governs design, implementation, tests, and verification.
2. Help experts draft missing requirements in the owning goal, feature, decision,
   or schema. Distinguish draft, accepted, implemented, and verified status;
   present substantive requirements and amendments for human acceptance before
   implementation. A clear task or available legacy code does not fill this gap.
3. Treat code/tests as evidence of behavior, accepted decisions and contracts as
   authority within their scope, and workflows as procedures constrained by the
   governing spec. Generated outputs, proposals, checkpoints, and historical
   documents do not silently supersede accepted requirements.
4. Implement within accepted scope and authority. When requirements change,
   reconcile affected code, data, tests, workflows, and derived documentation;
   verify against the current spec. Keep unresolved drift explicit rather than
   refreshing baselines or rewriting intent to make findings disappear.
5. After accepted decisions and discovered inconsistencies, use
   [decision consolidation](../workflows/maintain-specification-consistency.md)
   during the loop and before handoff/completion. Retire resolved questions,
   reconcile incoming references, and keep genuinely open work explicit.
   Maintain current rules in their existing purpose-named artifacts. Completion
   updates record conformance and evidence; they do not replace prior requirements
   review. Remove conflicting guidance and verify the direct task route.
6. Use checkpoints only for useful unfinished state. Retain historical decisions
   with their status and Git history; do not make transcripts or dated reports
   prerequisites for recovering current requirements.
