# Development context

This directory contains durable, repository-owned context for human and agentic development. `AGENTS.md` routes tasks here; the artifacts below hold the detail.

- `goals/`: scope, outcomes, and success criteria
- `architecture/`: system structure and ownership boundaries
- `decisions/`: accepted architectural decision records
- `governance/`: artifact authority and lifecycle rules
- `workflows/`: repeatable procedures
- `schemas/`: exact structural contracts
- `features/`: cohesive capability specifications
- `checkpoints/`: concise resumable state
- `scripts/`: supporting development automation

## Documentation first

Start with `goals/README.md` and its linked purpose/requirements. Help the project
experts express their intent in the owning artifacts, present the written spec
for review, and implement only within accepted requirements and authority.
Design, code, tests, and verification derive from that spec. Changed requirements
create reconciliation work; keep unresolved mismatches explicit.

The scaffold supplies places to write the spec. Empty directories and structural
validation do not supply or approve its contents. Reuse accepted requirements
for routine work; elicit and review substantive gaps or amendments first.
Chat transcripts and generated output are not canonical project context.
