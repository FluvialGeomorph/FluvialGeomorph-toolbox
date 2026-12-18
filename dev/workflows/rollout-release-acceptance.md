# Local release acceptance

Maintainers use the [short Pro checklist](../../tests/README.md). This matrix governs the
Level 1 elevation rollout; it does not authorize publication or resume held
backend fixes. Analysts use ArcGIS Pro tools. Maintainers run development tests
locally; no GitHub CI/CD is introduced. Regular users need only the normal
installer and a representative report. Developer data and acceptance testing are
optional for users, while maintainers retain the release checks below.

| Check | Acceptance evidence |
| --- | --- |
| Source pairing | Reviewed toolbox revision and selected FG tags/commits in `install/package-refs.R`; include the elevation API and exclude held working-tree changes. |
| Backend distribution | Prefer dedicated immutable releases for key backend R packages, especially fluvgeo. Current commit pins are temporary; replace with reviewed release tags after separate release validation/publication. |
| Installation | Run Install R Packages on a clean writable test library with the supported organization-approved R/Pro/Bridge combination; detect ambient third-party packages. Verify Posit default/approved override, retained original index/download errors and log path, missing build tools, binary/source selection, exact FG identities with legacy Remotes, retry and explicit reinstall. Repeat on an existing installation. |
| R compatibility | Record the actual R version; no fixed patch/minor-version gate. Test the team's currently approved environments. Diagnose actual dependency failures. |
| Offline regressions | Explicit five-wrapper suite, installer/core tests, archive checks and offline Python tests pass without skipped required checks. |
| Registered tools | Test Elevation Reports (Developer) passes all four tools times three scenarios through the actual Bridge; output data remain unchanged. |
| Reports | Review feet/NAVD88 defaults, metre/custom and metre/blank labels, representative native values and figures in DOCX/PNG outputs. |
| Existing usage | Open tools normally; clear datum in the UI; execute a saved call/model with new optional inputs omitted. |
| Backend release | Full backend tests/package check and review of the release delta are required before production publication; known held failures remain explicit. |
| Recovery | Keep prior toolbox/source references and tested package-version inventory; demonstrate reinstalling the prior FG versions and running a representative feet report. Shared dependencies may also require recovery. |
| Publication | After separate owner authorization, publish immutable paired releases, update source references and test the downloaded toolbox through the normal installer. Never move a published tag. |

Local execution and licensed testing are separate claims. This workstation cannot
execute Pro. Known broader backend failures remain on hold and prevent claiming
that a production release is ready; they do not prevent testing this elevation
patch on a licensed development workstation.

Keep concise test results, actual versions and report review with the release
work. A pass is evidence for the tested scope/environment, not a guarantee across
all R versions or all historical tools. Failed prerequisites or unavailable
licensed checks must never be reported as passes.
