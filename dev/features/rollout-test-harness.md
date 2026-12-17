# Local elevation rollout tests and installation

Status: owner-approved implementation scope. ArcGIS Pro is the analyst interface.
Follow the [project purpose](../goals/project-purpose.md),
[FG role](../architecture/fg-project-role.md) and
[release acceptance matrix](../workflows/rollout-release-acceptance.md).

## Installation contract

Install R Packages retains the existing GP name `InstallFGRpackages`, Boolean
`reinstall` input and false default. It uses Pro's selected R, standard R libraries
and the FG references shipped with the toolbox. False installs/updates selected
FG revisions as needed; true forces their reinstallation. Required dependencies
are installed through R/remotes. Do not update unrelated packages or replace the
running Bridge. Let native R installation/loading errors reach Messages and require restart
after installation. Use R's default user library (`R_LIBS_USER`), creating the directory if needed.
Use install.packages(), update.packages() and remotes; R owns installation and
package compatibility checks.
Preserve the configured R repositories; supply CRAN only when its vanilla
placeholder is unset. Do not automatically add a development repository.
No exact R patch or minor version is required by toolbox policy. Organization
software approval remains authoritative. See [runtime selection](../architecture/r-runtime.md).

Append optional Boolean `developer_tests`, default false, labeled Include
developer test data. Ordinary installation excludes fluvgeodata and does not
require the full test suite. Checking this option installs the selected
fluvgeodata revision for optional developer acceptance testing. Do not install
all backend Suggests as normal runtime dependencies. Preserve saved calls that
omit the added option.

## Optional developer verification contract

Test Elevation Reports (Developer) has an optional output-folder input and derived results
file. It discovers Pro's actual R/libraries through R Session Info's additive
derived output, prepares test-only data, and invokes four registered tools across
three scenarios in fresh Python workers. It requires no analyst commands or
additional Python testing dependencies. Preparation and workers have time limits. Use standard pytest assertions and
JUnit XML results. All twelve cases and unchanged fixture inputs are required
for PASS; failures, errors or skipped required tests cannot pass. Report progress and result paths
through Pro Messages. Tests never install packages or mutate analyst data.

Runtime records must establish real Bridge execution and consistent FG package
versions/source/library paths, without enforcing a fixed R version. Graph checks
cover labels, full elevation value multisets and NoData counts, with tolerance
1e-12 only for serialization/roundoff. Word checks require valid archives and
embedded body figures; manual figure/value review remains necessary. Test capture
is opt-in and ordinary graph printing remains unchanged.

## Fixture and scientific boundary

[Fixture declaration](../../tests/fixtures/rollout-fixtures.json) and
`tests/harness/fixtures.R` select original sections 63, 64 and 65 from the three
Cole Creek surveys in the selected fluvgeodata revision. Preserve the contiguous
Seq interval and identifiers. Build separate native DEMs; multiply raw Z/DEM_Z
and the supplied DEM by 0.3048 for the metre case. Keep feet working Z_smooth;
only the metrics plot's local copy is converted. Unused original layers remain
unchanged. Datum strings are test declarations, not datum transformations.
This is a reporting fixture, not a new dimensions producer.

Fixture review follows the [ArcPy station producer](../../tools/_14_XSPoints.py),
[dimensions wrapper](../../tools/_15a_XSDimensions.R),
[Technical Manual dictionary](../../../FG-Tech-Manual/data_dictionary.csv), and
[FGDB compatibility contract](../../../FGDB/dev/schemas/legacy-derived-feature-compatibility.md).
Do not change stored fields, units or scientific calculations.

## Maintainer verification

Keep the five-wrapper regression suite, read-only ZIP/JSON/archive-link checks,
installer failure tests, Python protocol/orchestration tests, and real installed
backend standard/b report tests. R-only report runs substitute the interactive
graphics device for a headless device; licensed workers use actual Pro execution.
Enter knitr without an outer PDF device so composite figures remain in reports.
Default cases omit new arguments; custom and blank datum cases are explicit.

Run locally with R/testthat/callr and Python/pytest as appropriate. No GitHub
CI/CD. Distinguish offline passes from licensed execution and production release
approval. Other fluvgeo fixes remain on hold; these tests do not certify all
historical tools or the broader accumulated backend release changes.
