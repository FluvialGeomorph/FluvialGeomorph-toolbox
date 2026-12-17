# Local rollout harness

Status: owner-approved implementation, with licensed execution still awaiting a
Pro workstation. Follow the [purpose](../goals/project-purpose.md) and
[FG role boundary](../architecture/fg-project-role.md). No GitHub CI/CD is used.
The [acceptance workflow](../workflows/rollout-release-acceptance.md) owns release
readiness; [tests/README.md](../../tests/README.md) owns executable commands.

## Deployment decision

Build a team-qualified Windows bundle: exact toolbox source, installed R library,
FG package commit pins, `renv.lock`, package inventory, reporting fixtures and a
complete payload hash manifest. Resolve dependencies once on a developer machine,
restore that lock into a second empty library, and test the restored environment.
Apply the explicit FG pins after dependency resolution; disable unpinned Remotes
resolution during restore. The backend's current declarations must not silently
select sibling revisions. Activate renv's system-library sandbox and verify that
every locked package exists in the bundle with its exact version/source SHA;
third-party packages in R_HOME/library cannot silently satisfy a portable restore.
See the supported [renv settings](https://rstudio.github.io/renv/reference/config.html).

GitHub releases remain useful for publishing immutable source tags and qualified
assets. They are not a dependency lock. A version label or latest-release selector
cannot establish the versions of spatial, graphics and reporting dependencies on
an analyst machine. Analyst deployment therefore copies a qualified bundle and
never resolves latest dependencies or upgrades an active library. This keeps the
publishing channel replaceable: a team share or another approved artifact store
can distribute the same verified directory and qualification file.

A bundle targets one tested Windows/R/Bridge/Pro combination. R, ArcGIS Pro,
licensing and Pandoc remain workstation prerequisites; this is not a container
or a promise of arbitrary OS/R compatibility. Dependency licensing and approved
redistribution must be reviewed before publishing the payload. Retain an internal
qualified artifact and its lock for recovery even if upstream repositories change.

## Executable profiles

| Profile | Execution | Passing evidence |
| --- | --- | --- |
| `offline` | Explicit R suites, read-only archive checks and Python protocol/real PowerShell installer tests. No ArcPy or network installation. | Required suites ran without failure, error or skip. Source mode supports development; release mode must select the exact bundle. |
| `candidate-install` | Freeze toolbox source, install SHA-pinned FG packages and dependencies into staging, snapshot, restore into a second empty library, create disposable fixtures, render real installed-backend reports/graphs in sequential fresh R children. | Fresh restore plus six real scenarios: feet/custom metre/blank metre, each with standard and b reports. Nonstandard runs also exercise all three graphs. |
| `arcgis-pro` | Explicit licensed Pro Python, real `arcpy.ImportToolbox()`, delivered external R scripts and actual Bridge. Fresh worker for each of twelve cases. | Four registered tools times three scenarios; actual R/library/SHA/Bridge receipts, valid DOCX/graphs, native elevation series and fixture integrity. |
| `release` | Validate matching candidate/profile evidence, hashes, actual runtime receipts, backend qualification and maintainer review. | All required evidence agrees; clean toolbox source; complete backend check; rollback and visual review accepted. Does not publish anything. |
| `live-install` | After publication, verify an explicitly selected stable tag resolves to the candidate backend, invoke real GUI validation and a default feet report in fresh licensed workers. | Published-tag correspondence, runtime validation and report. Required by `release -Distribution`. An older approved baseline remains valid; no implicit latest selector or analyst downloads. |

The thin PowerShell coordinator chooses profiles/executables; R uses `testthat`,
`callr` and `renv`, Python uses `pytest`. Exit codes are 0 PASS, 1 FAIL, 2
UNAVAILABLE. Missing required capabilities never become passing skips. The old
unbounded package-style test stub and obsolete ArcMap tests are removed. The
unsafe retained gradient test is outside discovery.

## Isolation and evidence

Every run needs a new output directory outside the repository. Candidate builds
use a frozen source snapshot, not files being edited during a long install. Dirty
source is allowed for development but cannot pass release qualification. No
profile repairs the analyst library. Timeouts bound subprocesses; large R jobs
run sequentially. Copies of fixtures include a path with spaces; all source
payloads are checked after execution. Output and installation paths are explicit.

A result contains immutable identity, statuses, hashed logs/reports/images and
case receipts. Logs redact sensitive environment values and personal roots; the
R diagnostics use allowlisted versions instead of dumping the environment.
Artifacts are local build outputs, not routine committed documentation. Hashes
prevent accidental mixing/tampering; qualification is trusted maintainer evidence,
not a cryptographic identity/signature system. Keep the bundle immutable after
creation, including its toolbox source and R library.
Python bytecode and pytest caches are disabled for bundle execution. Profiles
recheck the full payload afterward; test-generated files cannot silently change
the deliverable or count as a passing verification run.

## Fixtures and assertions

[Fixture declaration](../../tests/fixtures/rollout-fixtures.json) and
`tests/harness/fixtures.R` describe the pinned Cole Creek surveys. Select original
sections 63, 64 and 65 coherently across stations/dimensions: the backend requires
a contiguous Seq interval. Do not renumber separated sections to defeat validation.
This bounded report fixture does not qualify terminal sections. Generate a separate native
DEM; convert only raw Z/DEM_Z fields for the metre reporting case. Preserve feet
working fields including Z_smooth. Unused original layers, including the embedded
feet raster, are retained; reports receive the separate native DEM explicitly.
This builder is a reporting fixture, not a new dimensions producer or datum
transformation. Datum text is a test declaration, not verified physical provenance.

Default cases omit the new optional arguments. Graph assertions check actual
labels, full elevation value multisets/NoData counts and PNG hashes. The 1e-12
comparison tolerance covers serialization/roundoff only. Report checks validate
DOCX and embedded images; a maintainer must review their labels, values and
figures. Automated image/OCR equivalence is not claimed. Graph capture is opt-in
through a harness receipt flag; normal printed graph behavior is retained.

R-only real reports substitute the interactive graphics device for a headless
PDF device. Enter knitr with no pre-opened device: an outer null PDF intercepts
the b report's composite figures. Check body drawings as well as media so a
template logo cannot hide missing plots. Opt-in graph PNGs use base R's Cairo
device explicitly, avoiding automatic ragg/systemfonts selection from an
unqualified system library. Dataset reads, backend calculations and report rendering remain real.
Licensed runs make no such substitution and verify actual loaded Bridge version
and library. The standard report has no registered toolbox entry; it is covered
through the real R wrapper, not counted as a thirteenth licensed case.

Fixture review follows the [ArcPy station producer](../../tools/_14_XSPoints.py),
[dimensions wrapper](../../tools/_15a_XSDimensions.R),
[Technical Manual dictionary](../../../FG-Tech-Manual/data_dictionary.csv) and
[FGDB compatibility constraint](../../../FGDB/dev/schemas/legacy-derived-feature-compatibility.md).
The dictionary's historical feet/NAVD88 labels do not establish source units:
the producer samples with z_factor=1. Preserve actual source field spelling
(including Z_smooth) rather than renaming it to match a documentation variation.

## Supported change boundary

This increment qualifies the Level 1 elevation rollout and installation boundary.
It does not certify every historical tool or all backend changes since the last
stable release. Other fluvgeo fixes remain on hold. Missing Pro execution, six
known backend failures and broader release-delta review cannot be hidden behind
these focused passes. No schema migration, ArcPy retirement, FGDB cutover or
publication is authorized by a test run.
