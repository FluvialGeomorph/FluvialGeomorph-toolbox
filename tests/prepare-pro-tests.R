# Internal helper invoked by the Test Elevation Reports ArcGIS tool.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 3L)
root <- normalizePath(args[[1L]], mustWork = TRUE)
session <- jsonlite::fromJSON(args[[2L]], simplifyVector = FALSE)
.libPaths(unlist(session$library_paths))
setwd(root)
source("tests/harness/core.R")
source("tests/harness/fixtures.R")
source("install/FG_utils.R")
if (!requireNamespace("fluvgeodata", quietly = TRUE))
    stop("Developer test data is not installed. Run Install R Packages with Include developer test data checked, restart Pro, then run this optional developer test tool.", call. = FALSE)
fg_runtime()
set_pandoc()
source("install/package-refs.R")
for (package in names(fg_package_refs)) {
    ref <- sub(".*@", "", fg_package_refs[[package]])
    if (grepl("^[a-f0-9]{40}$", ref))
        fg_assert(identical(utils::packageDescription(package)$RemoteSha, ref),
                  paste("Installed", package, "does not match this toolbox. Run Install R Packages and restart Pro."))
}
directory <- normalizePath(args[[3L]], mustWork = TRUE)
invisible(fg_prepare_fixtures(file.path(directory, "fixtures"), session$packages$fluvgeodata))
session$pandoc_directory <- rmarkdown::find_pandoc()$dir
fg_write_json(session, file.path(directory, "session.json"))
cat("Disposable elevation fixtures ready.\n")
