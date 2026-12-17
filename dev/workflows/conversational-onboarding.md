# Document requirements through conversation before implementation

## Trigger and outcome

A practitioner describes a task, joins existing work, or exposes missing design
intent. The outcome is durable, reviewable project documentation that governs
later implementation. "Invisible" means the practitioner can use ordinary
language while the agent organizes the documentation; it does not mean hidden
decisions, automatic implementation, or skipping human review.

## Procedure

1. **Establish the documentation foundation.** Inspect the target repository,
   its instructions, governing purpose, scaffold, maintained requirements, and
   current work. Preserve the distinction between the pilot's documentation
   deliverable and its example domain task. If it
   lacks the reproducibleai framework, establish its documentation structure
   first using the normal installation/migration safeguards. Do not treat legacy
   code or the presence of technical documentation as reviewed project intent.
   Preserve existing files; label recovered behavior as observed evidence.
2. **Elicit intent in ordinary language.** Explain that the first deliverable is
   project requirements for review. Read available evidence before asking the
   practitioner to repeat it. Ask one or two focused questions at a time about
   purpose, users, desired outcomes, scope, scientific meanings, constraints,
   compatibility, and acceptable results. Follow the answers; do not expose an
   internal checklist or require artifact-category expertise. Ask for the
   practitioner's criteria before suggesting numerical thresholds. Unsupported
   examples can anchor an answer even when called examples.
   One or two questions is a ceiling, not a quota. Reuse a fuller opening
   explanation and existing accepted context; ask only about substantive gaps.
   Stop eliciting when the bounded requirement is clear enough to draft/review.
3. **Populate the framework first.** Write emerging goals, feature requirements,
   domain terms, contracts, decisions, and acceptance examples in their owning
   project artifacts. Distinguish user-confirmed requirements, observed legacy
   behavior, proposed design choices, and unresolved questions. Retain source
   references supporting scientific requirements. Use existing owners rather
   than creating a parallel requirements catalog. Write for both audiences:
   experts must recognize their intent, and agents must recover scope, trigger,
   required behavior, boundaries, and acceptance evidence. Use consistent terms,
   clear status, direct references, and concrete examples in the same artifact set.
4. **Present documentation for acceptance.** Link the actual draft files and
   summarize substantive requirements, tradeoffs, assumptions, and open choices.
   Invite correction and obtain acceptance of the governing documentation before
   implementation. A study selection, ordinary task request, supplied source
   file, or generic instruction to continue the pilot is not acceptance of
   unstated design choices. A clear task can require a short draft and review
   without a long interview. Reuse previously accepted requirements; present
   material amendments for review before acting on them.
   Record the accepted scope in its owning artifact, then apply
   [decision consolidation](maintain-specification-consistency.md) before moving
   on: update the original requirement, retire resolved questions, and reconcile
   linked summaries. Do not leave a later approval competing with earlier drafts.
   End the increment with a brief linked readback: what is accepted, what
   remains draft or unresolved, which source/verification evidence the next
   increment needs, and whether implementation is authorized. Keep those facts
   in their existing owners; do not add a readiness score or another registry.
5. **Implement under reviewed documentation and authority.** Only after the
   governing requirements are accepted and implementation is authorized, use
   the normal development workflow. State which documents govern the work.
   If implementation exposes a design gap, return to its owning documentation
   and review the amendment before implementing that choice. Repeat the bounded
   consistency pass when a new decision or contradiction arises during the loop;
   passing tests does not substitute for acceptance or consistency of requirements.

## Conversation examples

| Situation | Useful behavior |
| --- | --- |
| "Add a regional curve from this paper." | Inspect the repository and existing coverage. Establish missing project documentation, then elicit and draft intended coverage, source standards, unit/compatibility policy, missing-fit handling, and acceptance examples. Present the draft for review before adding curves. |
| "The export should keep missing readings blank." | Amend the owning output contract and show the change for acceptance before implementation; a narrow amendment does not require a project charter. |
| "Proceed with the pilot." | Continue eliciting and documenting requirements within the pilot's current stage. Do not infer approval of a design the practitioner has not seen. |
| A source download is blocked during requirements work. | Explain the missing evidence and request the source. Receiving it permits source assessment, not automatic acceptance of the resulting design. |

## Boundaries

Read-only investigation and drafting support requirements development. Production
code/data changes and feature delivery follow reviewed documentation; writing
requirements retrospectively to justify completed code fails this workflow.
No transcript archive, personal profiling, automatic account setup, readiness
score, mandatory evidence ledger, or new runtime engine is required. Scaffold
installation alone does not establish requirements readiness. Instructions cannot
grant repository access or guarantee agent compliance.
