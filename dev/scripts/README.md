# Development scripts

Store maintained automation supporting development workflows here. Scripts should document inputs, outputs, dependencies, and safe execution expectations.

For the Reports diagnostics pilot, run
`python dev/scripts/update-report-diagnostics.py --apply` after runtime or pilot
help changes and before committing. It preserves every other archive payload,
updates only LevelOneReportb help/resource entries and writes the external
`report/diagnostics-manifest.json`. Use `--check` to verify without changing files.
Runtime text hashes normalize CRLF to LF; the binary archive hash is verbatim.
The manifest records its packaging base commit and content ID, not its future
containing commit. Analysts need neither Git nor Python for this manifest.
The manifest also fingerprints decompressed LevelOneReportb entries. Runtime
compares those separately from the whole archive, preserving evidence of ZIP
rewrites, help changes, altered definitions and unexpected embedded scripts.
