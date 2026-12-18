# Base-R entry point: diagnostics must work before here/pak is installed.
fg_cran_repository <- function(value = NULL) {
    if (is.null(value) || identical(value, "")) return("https://cran.rstudio.com")
    if (!is.character(value) || length(value) != 1L || is.na(value))
        stop("CRAN repository must be a single HTTPS URL.", call. = FALSE)
    value <- sub("/+$", "", trimws(value))
    if (!nzchar(value)) return("https://cran.rstudio.com")
    # Credentials in URLs would leak through native download diagnostics.
    if (!grepl("^https://[^/?#@[:space:]]+(/[^?#[:space:]]*)?$", value))
        stop("Use an HTTPS CRAN repository URL without credentials, query or fragment.", call. = FALSE)
    value
}

fg_repository_preflight <- function(repository) {
    for (type in c("source", if (.Platform$OS.type == "windows") "win.binary")) {
        url <- utils::contrib.url(repository, type = type)
        message("Checking ", type, " index: ", url)
        failed <- character()
        index <- withCallingHandlers(
            utils::available.packages(contriburl = url, type = type, filters = list()),
            warning = function(w) failed <<- c(failed, conditionMessage(w)))
        if (!nrow(index))
            stop("Repository index unreadable or empty for ", type, ": ", url,
                 if (length(failed)) paste0("\n", paste(failed, collapse = "\n")), call. = FALSE)
    }
    invisible(TRUE)
}

fg_bootstrap_pak <- function(library) {
    if (requireNamespace("pak", quietly = TRUE)) return(invisible(TRUE))
    if (.Platform$OS.type != "windows")
        stop("This ArcGIS Pro installer requires a released Windows pak binary.", call. = FALSE)
    index <- utils::available.packages(type = "win.binary")
    if (!"pak" %in% rownames(index))
        stop("No compatible released pak Windows binary at the selected repository. ",
             "Ask support about https://pak.r-lib.org/reference/install.html and the explicit ",
             "stable r-lib binary repository option; no fallback was attempted.", call. = FALSE)
    utils::install.packages("pak", lib = library, type = "win.binary", dependencies = NA)
    if (!requireNamespace("pak", quietly = TRUE))
        stop("pak did not load after binary installation; see preceding download/install diagnostics.", call. = FALSE)
    invisible(TRUE)
}

fg_bridge_preflight <- function() {
    if (!requireNamespace("arcgisbinding", quietly = TRUE))
        stop("Esri arcgisbinding is required. Select R in Pro's R-ArcGIS Support controls; ",
             "install Esri's matching Windows ZIP from https://r.esri.com using install-from-file ",
             "if direct setup fails. Restart Pro and verify R Session Info.", call. = FALSE)
    arcgisbinding::arc.check_product()
    invisible(TRUE)
}

fg_install_log <- function(code) {
    directory <- tools::R_user_dir("FluvialGeomorph", "cache")
    dir.create(directory, recursive = TRUE, showWarnings = FALSE)
    path <- tempfile(paste0("install-", format(Sys.time(), "%Y%m%d-%H%M%S"), "-"),
                     tmpdir = directory, fileext = ".log")
    log <- file(path, "at")
    on.exit(close(log), add = TRUE)
    message("Installer log: ", path)
    writeLines(paste("Installer log:", path), log)
    sink(log, split = TRUE)
    on.exit(sink(), add = TRUE, after = FALSE)
    append_condition <- function(c) {
        flush(log)
        # A separate append connection avoids teeing the condition into Pro
        # twice; the original condition still reaches its normal handler.
        cat(class(c)[[1L]], ": ", conditionMessage(c), "\n", file = path, append = TRUE, sep = "")
    }
    tryCatch(withCallingHandlers(force(code), message = append_condition,
                                warning = append_condition, error = append_condition),
        error = function(e) stop(conditionMessage(e), "\nInstaller log: ", path, call. = FALSE))
}

# pak adds Bioconductor by default, independently of options(repos). Keep every
# pak subprocess on the selected CRAN endpoint for this installer invocation.
fg_with_install_repositories <- function(repository, code) {
    old <- options(repos = c(CRAN = repository), pkg.sysreqs = FALSE,
                   pkg.use_bioconductor = FALSE)
    on.exit(options(old), add = TRUE)
    keys <- c("PKG_SYSREQS", "PKG_USE_BIOCONDUCTOR")
    previous <- Sys.getenv(keys, unset = NA_character_)
    Sys.setenv(PKG_SYSREQS = "false", PKG_USE_BIOCONDUCTOR = "false")
    on.exit({
        Sys.unsetenv(keys[is.na(previous)])
        if (any(!is.na(previous)))
            do.call(Sys.setenv, as.list(previous[!is.na(previous)]))
    }, add = TRUE)
    message("pak repository policy: selected CRAN only; automatic Bioconductor repositories disabled for this run.")
    force(code)
}

# Existing input positions and outputs remain unchanged; CRAN is appended.
tool_exec <- function(in_params, out_params) {
    fg_install_log({
        stage <- function(name) message("Stage: ", name)
        stage("session and repository selection")
        repository <- fg_cran_repository(if (length(in_params) > 2L) in_params[[3L]] else NULL)
        fg_with_install_repositories(repository, {
            message("Repository: ", repository, "; R ", getRversion(), "; timeout: ", getOption("timeout"), " seconds (unchanged)")
            user_library <- strsplit(Sys.getenv("R_LIBS_USER"), .Platform$path.sep, fixed = TRUE)[[1L]]
            if (!length(user_library) || !nzchar(user_library[[1L]]))
                stop("R_LIBS_USER has no default user library. Check the selected R installation.", call. = FALSE)
            user_library <- path.expand(user_library[[1L]])
            dir.create(user_library, recursive = TRUE, showWarnings = FALSE)
            if (!dir.exists(user_library) || file.access(user_library, 2L) != 0L)
                stop("Default R user library is not writable: ", user_library, call. = FALSE)
            .libPaths(c(user_library, .libPaths()))
            message("User library: ", .libPaths()[[1L]])
            stage("Esri Bridge prerequisite")
            fg_bridge_preflight()
            stage("repository preflight")
            fg_repository_preflight(repository)
            stage("released pak binary bootstrap")
            fg_bootstrap_pak(.libPaths()[[1L]])
            stage("installer helper dependencies")
            pak::pkg_install("here", lib = .libPaths(), dependencies = NA, upgrade = FALSE, ask = FALSE)
            here::i_am("install/Install_FG_R.R")
            source(here::here("install", "FG_utils.R"), local = environment())
            reinstall <- length(in_params) > 0L && isTRUE(in_params[[1L]])
            developer_tests <- length(in_params) > 1L && isTRUE(in_params[[2L]])
            install_fluvgeo_packages(force = reinstall, developer_tests = developer_tests)
            out_params
        })
    })
}
