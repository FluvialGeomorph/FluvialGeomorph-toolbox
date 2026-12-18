# Optional maintainer checks, from the toolbox root. Never used by analysts.
# Rscript --vanilla tests/check-installer-live.R probe|install|install-developer [results-folder]
args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args)) args[[1L]] else "probe"
if (!mode %in% c("probe", "install", "install-developer", "--child")) stop("Unknown mode")
if (mode != "--child") {
    folder <- if (length(args) > 1L) args[[2L]] else
        file.path(tools::R_user_dir("FluvialGeomorph", "cache"),
                  paste0("maintainer-", mode, "-", format(Sys.time(), "%Y%m%d-%H%M%S")))
    dir.create(folder, recursive = TRUE, showWarnings = FALSE)
    folder <- normalizePath(folder, winslash = "/", mustWork = TRUE)
    log <- file.path(folder, "subprocess.log")
    message("Complete subprocess log: ", log)
    result <- tryCatch({
        processx::run(file.path(R.home("bin"), "Rscript.exe"),
                      c("--vanilla", "tests/check-installer-live.R", "--child", mode, folder),
                      stdout = log, stderr = "2>&1", timeout = 3600)
        TRUE
    }, error = function(e) {message(conditionMessage(e)); FALSE})
    quit(status = if (result) 0L else 1L)
}

mode <- args[[2L]]; folder <- args[[3L]]
source("install/Install_FG_R.R")
if (mode == "probe") {
    options(repos = c(CRAN = fg_cran_repository()), pkg.sysreqs = FALSE)
    fg_repository_preflight(fg_cran_repository())
    source("install/package-refs.R")
    # Load only helper definitions without changing their ordinary here routing.
    source("install/FG_utils.R")
    records <- list()
    for (developer in c(FALSE, TRUE)) for (force in c(FALSE, TRUE)) {
        refs <- if (developer) fg_package_refs else fg_package_refs[names(fg_package_refs) != "fluvgeodata"]
        targets <- unname(refs)
        if (force) targets <- paste0(targets, "?reinstall")
        plan <- pak::pkg_deps(c(targets, "here", "jsonlite", "digest", "rmarkdown", "knitr",
                               "raster", "tmap", "terrainr", "maptiles", "pander", "ggrepel"),
                              dependencies = NA, upgrade = FALSE)
        fg_check_plan(plan, refs)
        stopifnot(developer || !"fluvgeodata" %in% plan$package)
        print(as.data.frame(plan[plan$package %in% names(refs), c("package", "ref", "platform", "status")]))
        records[[paste(developer, force)]] <- plan
    }
    saveRDS(records, file.path(folder, "plans.rds"))
    message("PASS: live repository indexes and all four pinned dependency plans. No FG install or Pro qualification.")
} else {
    library <- file.path(folder, "user-library")
    dir.create(library, showWarnings = FALSE)
    Sys.setenv(R_LIBS_USER = library)
    .libPaths(library, include.site = FALSE)
    ambient <- utils::installed.packages(lib.loc = .Library)
    ambient <- ambient[is.na(ambient[, "Priority"]) | !ambient[, "Priority"] %in% c("base", "recommended"), , drop = FALSE]
    message("Non-base/recommended packages in R_HOME/library: ", nrow(ambient))
    if (nrow(ambient)) print(ambient[, c("Package", "Version", "LibPath"), drop = FALSE])
    # The real entry point; no mocked Bridge, build tools or package installer.
    tool_exec(list(FALSE, identical(mode, "install-developer")), list())
    installed <- utils::installed.packages(lib.loc = library)
    print(installed[, c("Package", "Version", "LibPath"), drop = FALSE])
    if (nrow(ambient))
        stop("NOT A CLEAN PASS: ambient third-party packages are visible in R_HOME/library. Repeat with vanilla R.")
    message("PASS: actual installer in a clean user library. Licensed Pro execution remains separate.")
}
