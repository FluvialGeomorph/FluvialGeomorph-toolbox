# Optional maintainer checks, from the toolbox root. Never used by analysts.
# Rscript --vanilla tests/check-installer-live.R bootstrap|binary|probe|install|install-developer [results-folder]
args <- commandArgs(trailingOnly = TRUE)
source("install/Install_FG_R.R")
mode <- if (length(args)) args[[1L]] else "probe"
if (!mode %in% c("bootstrap", "binary", "probe", "install", "install-developer", "--child")) stop("Unknown mode")
if (mode != "--child") {
    folder <- if (length(args) > 1L) args[[2L]] else
        file.path(tools::R_user_dir("FluvialGeomorph", "cache"),
                  paste0("maintainer-", mode, "-", format(Sys.time(), "%Y%m%d-%H%M%S")))
    dir.create(folder, recursive = TRUE, showWarnings = FALSE)
    folder <- normalizePath(folder, winslash = "/", mustWork = TRUE)
    log <- file.path(folder, "subprocess.log")
    writeLines(character(), log)
    message("Complete subprocess log: ", log)
    result <- tryCatch({
        processx::run(file.path(R.home("bin"), "Rscript.exe"),
                      c("--vanilla", "tests/check-installer-live.R", "--child", mode, folder),
                      stdout = "|", stderr_to_stdout = TRUE, timeout = 3600,
                      stdout_line_callback = function(lines, process)
                          write(fg_redact_install_text(lines), file = log, append = TRUE))
        TRUE
    }, error = function(e) {message(fg_redact_install_text(conditionMessage(e))); FALSE})
    quit(status = if (result) 0L else 1L)
}

mode <- args[[2L]]; folder <- args[[3L]]
if (mode %in% c("bootstrap", "binary")) {
    # Exercise the real pak subprocess with fresh caches and an empty target
    # library. This component test does not require or stand in for licensed Pro.
    library <- file.path(folder, "helper-library")
    dir.create(library, showWarnings = FALSE)
    .libPaths(c(library, .libPaths()))
    if (mode == "binary")
        utils::install.packages("pak", lib = library, repos = fg_cran_repository(),
                               type = "win.binary", dependencies = NA)
    message("pak ", utils::packageVersion("pak"), "; R library search paths: ", length(.libPaths()))
    fg_install_session_info()
    Sys.setenv(PKG_CACHE_DIR = file.path(folder, "cache"),
               PKG_METADATA_CACHE_DIR = file.path(folder, "metadata-cache"),
               PKG_PACKAGE_CACHE_DIR = file.path(folder, "package-cache"))
    # Override an inherited enabled setting, then verify restoration on return.
    options(pkg.use_bioconductor = TRUE)
    Sys.setenv(PKG_USE_BIOCONDUCTOR = "true")
    fg_with_install_repositories(fg_cran_repository(), {
        stopifnot(identical(getOption("Ncpus"), 1L))
        repos <- pak::repo_get()
        print(repos)
        stopifnot(identical(repos$name, "CRAN"),
                  identical(repos$url, fg_cran_repository()))
        pak::pkg_install("here", lib = library, dependencies = NA, upgrade = FALSE, ask = FALSE)
        stopifnot(file.exists(file.path(library, "here", "DESCRIPTION")))
        pak::pkg_install("here", lib = library, dependencies = NA, upgrade = FALSE, ask = FALSE)
        pak::pkg_install("here?reinstall", lib = library, dependencies = NA, upgrade = FALSE, ask = FALSE)
        # Exercise the actual installer helper with the ordinary multi-library
        # search path: passing that entire vector as pak's target caused #51.
        source("install/FG_utils.R")
        if (mode == "binary") {
            # Native pak owns binary extraction, cache, replacement and locks.
            pak::pkg_install("sf", lib = library, dependencies = NA, upgrade = FALSE, ask = FALSE)
            pak::pkg_install("sf?reinstall", lib = library, dependencies = NA, upgrade = FALSE, ask = FALSE)
            stopifnot(file.exists(file.path(library, "sf", "DESCRIPTION")))
        } else {
            fg_check_build_tools()
            stopifnot(file.exists(file.path(library, "pkgbuild", "DESCRIPTION")))
        }
    })
    stopifnot(isTRUE(getOption("pkg.use_bioconductor")),
              identical(Sys.getenv("PKG_USE_BIOCONDUCTOR"), "true"))
    message("PASS: real pak ", mode, " component installation/reinstallation with multiple search libraries, one worker, one user target and CRAN-only repositories. Not a Pro qualification.")
} else if (mode == "probe") {
    fg_with_install_repositories(fg_cran_repository(), {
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
    })
} else {
    library <- file.path(folder, "user-library")
    dir.create(library, showWarnings = FALSE)
    Sys.setenv(R_LIBS_USER = library)
    .libPaths(library, include.site = FALSE)
    ambient <- utils::installed.packages(lib.loc = .Library)
    ambient <- ambient[is.na(ambient[, "Priority"]) | !ambient[, "Priority"] %in% c("base", "recommended"), , drop = FALSE]
    message("Non-base/recommended packages in R_HOME/library: ", nrow(ambient))
    # The real entry point; no mocked Bridge, build tools or package installer.
    tool_exec(list(FALSE, identical(mode, "install-developer")), list())
    fg_install_session_info()
    if (nrow(ambient))
        stop("NOT A CLEAN PASS: ambient third-party packages are visible in R_HOME/library. Repeat with vanilla R.")
    message("PASS: actual installer in a clean user library. Licensed Pro execution remains separate.")
}
