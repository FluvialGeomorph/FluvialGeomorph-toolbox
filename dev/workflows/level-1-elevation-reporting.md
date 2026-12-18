# Level 1 elevation-report integration and verification

Updated 2026-12-17. Scope: the fluvgeo issue 52 presentation fix. The unrelated
overview-legend rendering and terminal-section orientation defects are on hold.

For installation and testing use the [short Pro checklist](../../tests/README.md)
and [release acceptance](rollout-release-acceptance.md). The toolbox installer
selects the associated FG package references using standard R package management.

## Verified call path and compatibility

The report/graph tools run R `tool_exec(in_params, out_params)` wrappers directly
through the R-ArcGIS Bridge. There is no intervening Python report wrapper.
Five source wrappers call the changed fluvgeo APIs. Only four of those tools
are registered in the current `FluvialGeomorph.atbx`:

| Toolbox tool name | External R script | Existing inputs | Append R positions / zero-based ArcGIS indexes |
| --- | --- | ---: | --- |
| `LevelOneReportb` | `report/_Level_1_Report_b.R` | 28 | `vert_units`: 29 / 28; `vertical_datum`: 30 / 29 |
| `LongitudinalProfileCompare` | `report/_Longitudinal_Profile_Compare.R` | 11 | 12 / 11; 13 / 12 |
| `XSComparePlotL1` | `report/_XS_Compare_Plot_L1.R` | 11 | 12 / 11; 13 / 12 |
| `XSMetricsPlotL1` | `report/_XS_Metrics_Plot_L1.R` | 5 | 6 / 5; 7 / 6 |
| Not registered: standard Level 1 report source | `report/_Level_1_Report.R` | 26 | 27 / 26; 28 / 27, if a separate tool is deliberately added later |

The wrapper edits append settings and pass them by name to fluvgeo. Existing
parameter positions and outputs are retained. The shared utility reads named
or trailing positional settings; absent settings preserve `ft`/`NAVD88`.
Supplied blank/NULL datum becomes an omitted label. The explicit `NONE` datum
keyword (case-insensitive, trimmed) also omits the label. Use it for ArcPy and
saved calls: an empty optional GP argument requests the NAVD88 default before
the wrapper receives it. Missing/blank units use
`ft`; nonblank units must be exactly `ft` or `m`. Invalid settings fail before
feature-class reads or report generation. Parameter diagnostics compare the
existing parameter prefix so the added inputs do not break the old table.

The new fluvgeo arguments already have defaults, so existing wrappers did not
require edits just to remain callable. These edits expose the new choices.
Install the matching fluvgeo implementation into the R library used by ArcGIS
Pro **before** deploying the updated wrapper scripts. A source checkout loaded
for tests is not an installation in that ArcGIS R library.

## Meaning of the settings

- `vert_units` declares native DEM / raw `Z` / `DEM_Z` units shared by all
  surveys. It does not convert those values or change horizontal units.
- `vertical_datum` is reference text only. Feet do not establish NAVD88, and
  metres do not establish another datum. Blank omits an unknown reference.
- Dimensions must already have been calculated with the correct source unit
  in `15a - XS Dimensions, Level 1`. Its existing `vert_units` input and
  smoothing behavior are unchanged. Working `Z_smooth` is feet with either
  smoothing setting; the metre metrics plot converts only its local copy.
- The optional remotely fetched elevation overview retains its independent
  feet-valued source/legend. Its existing rendering defect remains deferred.
- No Python producer, vector schema, stored field, REM threshold, analytical
  method, or Level 2/3 calculation is changed by this integration.

## Automated toolbox definition update

The `.atbx` extension is not an opaque legacy `.tbx` binary: the current file
is a ZIP archive with readable JSON definitions. Git treats it as binary through
`.gitattributes`. It also contains both external-script links and stored R
copies. Originally three affected tools had external links; `XSMetricsPlotL1`
had only embedded R. This patch updates the archive here without ArcGIS Pro.
All four affected tools now link to their repository R scripts, with their
stored R execution copies removed. The installation and safe-diagnostic
tools also use external scripts only; other tools' storage is unchanged.

For each of the four registered tools above, these two rows are appended
**after every existing row**. Existing names, order, types, defaults, filters,
direction settings, toolsets and validators are preserved.

| Property | Native elevation units | Vertical datum / reference |
| --- | --- | --- |
| Name | `vert_units` | `vertical_datum` |
| Data type | String (`GPString`), single value | String (`GPString`), single value |
| Type / direction | Optional / Input | Optional / Input |
| Default | `ft` | `NAVD88` |
| Filter | Value List: `ft`, `m` | None; allow blank and free text |
| Help | Native units of project DEM and sampled elevations; match dimensions input units. No source-value conversion. | Elevation reference label only. Enter NONE to omit an unknown datum, including in saved calls; no datum transformation. |

The archive uses external report scripts and appended optional settings.
`tests/check-level-1-atbx.R` validates definitions read-only. The
[Install tool updater](../scripts/update-install-tools.py) maintains the installer,
session-info output and automated test-tool definitions, preserving other entry
payloads. Its offline tests check idempotence and the allowed change boundary.

No parameter point-and-click editing is required. On a licensed workstation,
refresh the catalog connection and confirm the four tools open and run with
the external files in the table. Keep the `report` and `install` directories
with the `.atbx` so the relative links and shared utility resolve.
The current validation scripts for these four tools are empty stubs: no Python
validation changes are needed for static optional String parameters and a
value-list filter. Do not alter Level 2/3 validators.

There is no need to create a standard Level 1 report tool to finish this patch:
the currently registered report tool uses the b wrapper. Its source companion
is updated for consistency and for callers that use it directly.

## Verification and completion boundary

Run offline wrapper qualification from the toolbox root, following workstation
R routing. With the sibling backend source under review:

```r
# Maintainer command: Rscript tests/run-offline.R /path/to/backend-source
```

Omit `../fluvgeo` to check the installed backend instead. These tests execute
all five wrappers with captured dataset/backend calls. They check original
parameter forwarding, old short input lists, custom metre references, blank
datum, invalid settings, output preservation and matching backend signatures.
They do not load ArcPy or `arcgisbinding`, authenticate, fetch terrain, or prove
licensed tool execution. Actual native elevations/maps and full report content
are qualified by fluvgeo's separate real-fixture regression tests.

Run `Rscript --vanilla tests/check-level-1-atbx.R` from this root to check
parameter definitions, help references, external links and absence of stored
R execution copies for the four affected tools. It never rewrites the archive.

On the licensed workstation, smoke-test all four updated tools:

1. Existing feet inputs with both new settings at defaults: labels, values and
   figures should match prior output. Use local section maps and disable the
   independent remote overview while its rendering defect is on hold.
2. Correctly derived native-metre inputs: select `m` and an accurate reference;
   raw elevations stay native and the metrics elevation facets agree in metres.
3. Enter `NONE` for the datum: output must omit NAVD88. The automated blank case
   uses this explicit keyword. Separately test clearing the ordinary dialog and
   record whether Pro restores its default. Test a custom datum containing spaces.
4. Existing saved calls/models with the new optional arguments omitted: retain
   feet/NAVD88 behavior. Confirm the selected ArcGIS R runtime loads the patched
   installed package.

The source and archive work can be reviewed here. Offline verification proves
the intended edits and preserved unrelated payloads; it cannot prove ArcGIS Pro
opens/executes the toolbox. Licensed confirmation is partial: the owner's
2026-12-18 [issue #52 run](https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/52#issuecomment-7855012345)
passed the feet/meters Level 1 b cases, and the owner visually confirmed correct
elevation labels. Nine graph cases timed out and the blank-datum report failed
its actual-settings assertion; full-suite acceptance remains open. See the
[release matrix](rollout-release-acceptance.md) for details. Readable JSON alone
does not establish full format/runtime compatibility.

Offline wrapper evidence: **217 assertions passed, zero failures/errors/skips**.
The read-only archive verifier also checks installer/diagnostic external links.
## References

- [fluvgeo issue 52 audit](../../../fluvgeo/dev/architecture/level-1-elevation-unit-audit.md).
- [Esri R tool input/output contract](https://developers.arcgis.com/r-bridge/geoprocessing/making-gp-tools/).
- [Esri Parameters and Execution properties](https://pro.arcgis.com/en/pro-app/3.6/help/analysis/geoprocessing/basics/create-a-python-script-tool.htm).
- [Esri toolbox formats](https://doc.esri.com/en/arcgis-pro/latest/help/projects/connect-to-a-toolbox.html).
