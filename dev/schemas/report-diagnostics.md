# Reports support-record contract

Owner: [Reports diagnostics feature](../features/tool-diagnostics-and-issue-support.md).
Covered tools: `LevelOneReportb`, `Level2Reportb`, `Level3Report`,
`EstimateBankfull`. Other toolsets are not covered.

One UTF-8 `.log` file contains readable events and versioned JSON snapshots.
Events have INFO/WARN/ERROR prefixes. JSON appears **without event prefixes**
between `BEGIN FG METADATA JSON` / `END FG METADATA JSON` or
`BEGIN FG CONTEXT JSON` / `END FG CONTEXT JSON` marker lines. A marker line may
have the event prefix. Use the last complete metadata block for the final
snapshot and the final END run record for completion. A partial block/footer
must never establish completion. If jsonlite is missing, the base-R boundary
retains text conditions and explicitly reports JSON unavailable.

| Metadata field | Meaning |
| --- | --- |
| `schema` | Literal `fg.report.diagnostics/1`. |
| `run_id`, `tool` | Unique native temporary-name-based run identity; stable GP tool ID from the covered set. |
| `started_utc`, `finished_utc`, `elapsed_seconds` | Start timestamp; final timestamp/duration appear only at finalization. |
| `outcome` | `incomplete` initially; `completed`, `completed_with_warnings`, `failed` or `cancelled` on normal finalization. |
| `wrapper_returned` | Whether the report wrapper body returned normally; not a scientific acceptance or GP severity assertion. |
| `last_stage`, `warning_count` | Last named wrapper stage; observed R warning conditions, not a keyword count in native console text. |
| `parent_case`, `parent_run_id` | Optional developer case marker; unknown parent run explicitly labelled when not supplied. |
| `identity` | Shipped source ID/base revision and per-file expected/actual fingerprints, plus toolbox root and a separate audit of decompressed archive entries for the active Report. Unknown values remain explicit. |
| `runtime_start`, `runtime_loaded`, `runtime_final` | Actual R/Pro/Bridge and relevant package metadata before report setup, after package loading, and at completion/failure. Missing measurements carry unavailable status/reason. |
| `inputs` | Parameter name/type, absent/default/NULL/blank state, allowed settings and dataset/output roles, plus effective unit/datum interpretation. |
| `data_context` | Read-only dataset headers when obtainable; unavailable status/cause otherwise. No attribute rows, coordinates, geometries or new data validators. |
| `output` | Expected report path, existence and size; these do not prove freshness or scientific correctness. |
| `stdout_lines_omitted` | Non-allowlisted printed lines excluded from this public-facing support record. |
| `logger` | `lgr` or the minimal `base-R fallback`. |

Context blocks contain `schema`, `run_id`, `section` and `value`; they persist
effective settings and loaded runtime before rendering, including when a later
hard termination prevents finalization. Relevant events retain condition class,
original redacted message, bounded parent-cause chain and function names from
the call stack before unwinding. They never serialize exception locals or call
argument values. Native Pro/C++ messages outside R handlers are not promised;
retain exported Pro Messages when needed, particularly for the unresolved
C-stack output in issue #52.
The Pro version is the literal value returned by `arc.check_product`; it may
be an internal runtime version. Do not silently translate it to a marketing/UI
version or invent a build number.

The per-tool allowlist retains dataset/output paths, numeric/Boolean/enumerated
options and native units. Stream and survey labels are omitted. Custom datum
text is classified as custom/omitted rather than exported; NAVD88 and blank
remain distinguishable. Header metadata uses sf/GDAL `ogrinfo` in explicit
read-only summary mode for vector field/type/CRS information and Terra raster
dimensions, cell size and CRS, without reading
feature values or raster cells. Failures in header inspection do not change
the report's outcome. Vector inspection disables feature counts, extents and
metadata domains as well as feature listings. If the installed sf API cannot
guarantee explicit read-only access, vector headers are labelled unavailable;
do not fall back to ArcGIS dataset opens or upgrade packages during analysis.
All text/JSON exports share the same redaction function;
user review remains necessary. Only rendering-progress/error stdout lines are
retained; arbitrary printed data and full command lines are omitted.

`report/diagnostics-manifest.json` uses `fg.report.source/1`. Its `source_id`
identifies the runtime-file hash mapping. `git_base_commit` identifies the local
packaging base, not the future commit containing the manifest. SHA256 covers
the binary archive verbatim and text after CRLF-to-LF normalization. Runtime
reports actual hashes/matches and labels unavailable hashes unknown. The
manifest is content identity, not a package lock or production release claim.
The whole-archive hash is retained even when it differs. The active-tool entry audit
separately compares runtime definitions/scripts and help/metadata payloads; it
does not assume an archive difference is benign. A container-only rewrite can
leave all active-tool payloads matching; altered help can leave runtime entries
matching; a changed definition or unexpected embedded execution script fails
the runtime comparison. This audit covers only the active Report, not every toolbox
entry. A new log can identify which active Report entries differ without uploading the
archive itself. Package source-SHA fields accept commit-shaped hashes only;
release tags/version strings remain version evidence rather than SHA evidence.

Keep one complete file per run; the pilot uses no automatic rotation or purge
until licensed log sizes/retention needs are measured. Standard lgr file output
is used when installed; base R preserves early/missing-package evidence when
it is not. No analysis invocation installs packages. Logger configuration and
output sinks are restored on success, failure and R interrupts; abrupt process
termination can leave a visibly incomplete file.

Each report has its own ordered parameter/privacy/dataset profile. Level 1 alone
exposes native vertical-unit/datum inputs; the other tools explicitly record
these as unknown/not declared, while retaining their profile-unit setting and
raster CRS evidence. Estimate Bankfull retains from/to/by inputs and the
existing sequence calculation; region lists are flattened by the wrappers as
before. No extra analyst parameters are added.

`report_archive_entries` holds baselines keyed by tool ID. For compatibility,
`pilot_archive_entries` remains the Level 1 baseline and runtime field names
`pilot_archive_audit`, `all_pilot_entries_match`, `pilot_runtime_entries_match`
are retained. Their audit now names the active `tool` explicitly and compares
only that tool's entries. Unexpected embedded execution payloads fail the
runtime comparison. All four wrapper files are fingerprinted as shipped source;
this does not claim that all four were loaded in one run.

Test Reports sets R's standard `R_USER_CACHE_DIR` inside each fresh case and
sets the existing optional parent-case marker. It does not change the schema.
Both test tools include available per-run R logs inside pytest.log. Their
issue guidance requests both pytest.log and preparation.log after tests start,
or only preparation.log if setup fails first; separate Report logs are not needed. Test-source files are also included in the shipped content manifest.
A whole-archive difference remains recorded; if every active Report entry and
all individual source files match, the smoke check may pass for that Report
without claiming the rest of the toolbox archive is identical.


## Maintaining the shipped source identity

When any fingerprinted runtime file changes (including shared installer helpers
and package references), refresh the existing manifest from the reviewed checkout
before committing:

```text
python dev/scripts/update-report-diagnostics.py --apply
python dev/scripts/update-report-diagnostics.py --check
```

Include the regenerated `report/diagnostics-manifest.json` with the source
change. The Python manifest regression also checks these fingerprints. A
mismatch must first be explained against the intended Git revision; regenerating
a baseline is not a way to accept unknown changes. Analysts retain/submit the
logs and receive a corrected checkout, rather than regenerating their own
baseline. These are maintainer packaging commands, not report-time recovery.
