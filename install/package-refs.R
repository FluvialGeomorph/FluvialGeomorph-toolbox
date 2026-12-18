# Maintainer-selected FG sources paired with this toolbox. Tags or commit SHAs
# are supported by pak; no analyst editing is needed. This rollout uses the
# already-pushed elevation fix, not a new production release.
# These commit pins are temporary. Prefer dedicated immutable backend releases
# and select reviewed tags here after separate validation and publication.
# fluvgeodata is used only when Include developer test data is selected.
fg_package_refs <- c(
    RegionalCurve = "FluvialGeomorph/RegionalCurve@907d36432c6dedeb17b62c6ca6301af79ecbb21e",
    fluvgeodata = "FluvialGeomorph/fluvgeodata@f6bc262bd2e0d5501af7174b476d8fcec5e87d0b",
    fluvgeo = "FluvialGeomorph/fluvgeo@660b30b15550ef89e7584dd56e4eda7f83090f51"
)
