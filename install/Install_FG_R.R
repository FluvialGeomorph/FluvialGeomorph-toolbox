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

# Deliberately allowlisted: no OS patch inventory or workstation identities.
fg_install_package_info <- function(packages) {
    for (package in packages) {
        path <- find.package(package, quiet = TRUE)
        if (!length(path)) {
            message("Package ", package, ": not installed")
            next
        }
        metadata <- tryCatch(read.dcf(file.path(path, "DESCRIPTION"),
                                     fields = c("Version", "RemoteSha")),
                             error = function(e) NULL)
        library <- dirname(normalizePath(path, winslash = "/", mustWork = FALSE))
        position <- match(library, .libPaths())
        location <- if (is.na(position)) "outside current search libraries" else paste("search library", position)
        message("Package ", package, ": ",
                if (is.null(metadata)) "metadata unreadable" else metadata[1L, "Version"],
                "; location: ", location,
                "; path: ", normalizePath(path, winslash = "/", mustWork = FALSE),
                "; namespace loaded: ", isNamespaceLoaded(package))
        if (!is.null(metadata) && !is.na(metadata[1L, "RemoteSha"]) &&
            grepl("^[a-fA-F0-9]{40}$", metadata[1L, "RemoteSha"]))
            message("  RemoteSha: ", metadata[1L, "RemoteSha"])
    }
    invisible(NULL)
}

fg_install_session_info <- function() {
    message("R version: ", getRversion())
    message("R platform: ", R.version$platform, "; architecture: ", R.version$arch)
    message("OS family: ", .Platform$OS.type)
    message("Native libcurl available: ", capabilities("libcurl"))
    message("R library search count: ", length(.libPaths()))
    for (i in seq_along(.libPaths()))
        message("Search library ", i, if (i == 1L) " (install target)" else " (lookup only)",
                "; path: ", .libPaths()[[i]],
                "; writable: ", file.access(.libPaths()[[i]], 2L) == 0L)
    fg_install_package_info(c("pak", "here", "pkgbuild", "arcgisbinding",
                              "RegionalCurve", "fluvgeo", "fluvgeodata", "sf", "terra",
                              "Rcpp", "s2", "units"))
    invisible(NULL)
}

fg_redact_install_text <- function(text) {
    # Apply to native package output as well as our own diagnostics. Public
    # distribution URLs remain useful, but credentials and URL queries do not.
    identities <- unique(c(Sys.info()[c("nodename", "user", "login", "effective_user")],
                           Sys.getenv(c("USERNAME", "COMPUTERNAME", "USERDOMAIN"))))
    identities <- identities[!is.na(identities) & nchar(identities) >= 3L]
    vapply(text, function(line) {
        line <- gsub("(?i)(authorization[[:space:]]*:[[:space:]]*)[^\r\n]+",
                     "\\1[redacted]", line, perl = TRUE)
        line <- gsub("(?i)((?:password|passwd|token|api[_-]?key|secret)[[:space:]]*[=:][[:space:]]*)[^[:space:],;]+",
                     "\\1[redacted]", line, perl = TRUE)
        urls <- regmatches(line, gregexpr("(?i)https?://[^[:space:]<>\"']+", line, perl = TRUE))[[1L]]
        safe_urls <- character(length(urls))
        for (i in seq_along(urls)) {
            url <- sub("^(https?://)[^/@]+@", "\\1", urls[[i]], perl = TRUE, ignore.case = TRUE)
            host <- sub("^https?://([^/:?#;,)]+).*", "\\1", url, ignore.case = TRUE)
            public <- grepl("(^|\\.)(github\\.com|githubusercontent\\.com|r-project\\.org|rstudio\\.com|posit\\.co|r-pkg\\.org|r\\.esri\\.com|bioconductor\\.org|r-lib\\.org)$",
                            host, ignore.case = TRUE)
            safe_urls[[i]] <- if (public) sub("[?#].*$", "?[redacted]", url) else "[repository-url]"
            line <- sub(urls[[i]], paste0("__FG_URL_", i, "__"), line, fixed = TRUE)
        }
        # Preserve cache/destination/package structure for filesystem failures.
        # Replace profile-account and UNC-server components, not entire paths.
        line <- gsub("([A-Za-z]:[/\\\\]+Users[/\\\\]+)[^/\\\\\r\n\"'<>;,)]*", "\\1[user]", line, perl = TRUE)
        line <- gsub("(/(?:home|Users)/)[^/\r\n\"'<>;,)]*", "\\1[user]", line, perl = TRUE)
        line <- gsub("(?<![A-Za-z0-9:])([/\\\\]{2,})[^/\\\\\r\n\"'<>;,)]*([/\\\\]+)", "\\1[host]\\2", line, perl = TRUE)
        line <- gsub("\\b(?:10\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}|192\\.168\\.[0-9]{1,3}\\.[0-9]{1,3}|172\\.(?:1[6-9]|2[0-9]|3[01])\\.[0-9]{1,3}\\.[0-9]{1,3})\\b", "[private-address]", line, perl = TRUE)
        for (i in seq_along(safe_urls))
            line <- sub(paste0("__FG_URL_", i, "__"), safe_urls[[i]], line, fixed = TRUE)
        for (identity in identities)
            line <- gsub(paste0("(?i)\\b\\Q", identity, "\\E\\b"), "[identity]", line, perl = TRUE)
        line
    }, character(1), USE.NAMES = FALSE)
}

fg_install_error_details <- function(error) {
    details <- character()
    current <- error
    for (depth in seq_len(10L)) {
        if (!inherits(current, "condition")) break
        package <- current$package
        if (is.character(package) && length(package) == 1L && !is.na(package) &&
            grepl("^[A-Za-z][A-Za-z0-9.]*$", package))
            details <- c(details, paste0("Failed package: ", package,
                                        "; namespace loaded in Pro R: ", isNamespaceLoaded(package)))
        if (depth > 1L && !grepl(conditionMessage(current), conditionMessage(error), fixed = TRUE))
            details <- c(details, paste0("Cause: ", conditionMessage(current)))
        current <- current$parent
    }
    unique(details)
}

fg_install_log <- function(code) {
    directory <- tools::R_user_dir("FluvialGeomorph", "cache")
    dir.create(directory, recursive = TRUE, showWarnings = FALSE)
    path <- tempfile(paste0("install-", format(Sys.time(), "%Y%m%d-%H%M%S"), "-"),
                     tmpdir = directory, fileext = ".log")
    log <- file(path, "at")
    on.exit(close(log), add = TRUE)
    message("Installer log: ", path)
    writeLines(paste("Installer log file:", basename(path)), log)
    # Native stdout stays in memory until identities/credentials are filtered.
    # Keep useful path structure. Flush at each condition and on exit.
    output <- textConnection(NULL, "w")
    cursor <- 0L
    drain_output <- function() {
        lines <- textConnectionValue(output)
        if (length(lines) > cursor) {
            writeLines(fg_redact_install_text(lines[seq.int(cursor + 1L, length(lines))]), log)
            cursor <<- length(lines)
        }
        flush(log)
    }
    sink(output, split = TRUE)
    on.exit({
        sink()
        cat("\n", file = output)
        drain_output()
        close(output)
    }, add = TRUE, after = FALSE)
    append_condition <- function(c) {
        drain_output()
        writeLines(fg_redact_install_text(paste0(class(c)[[1L]], ": ", conditionMessage(c))), log)
        if (inherits(c, "error"))
            writeLines(fg_redact_install_text(fg_install_error_details(c)), log)
        flush(log)
    }
    tryCatch(withCallingHandlers(force(code), message = append_condition,
                                warning = append_condition, error = append_condition),
        error = function(e) stop(paste(fg_redact_install_text(c(conditionMessage(e), fg_install_error_details(e))),
                                       collapse = "\n"), "\nInstaller log: ", path, call. = FALSE))
}

# pak adds Bioconductor by default, independently of options(repos). Keep every
# pak subprocess on the selected CRAN endpoint for this installer invocation.
fg_with_install_repositories <- function(repository, code) {
    old <- options(repos = c(CRAN = repository), pkg.sysreqs = FALSE,
                   pkg.use_bioconductor = FALSE, Ncpus = 1L)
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
    message("pak installation workers: 1 (serial Windows package installation for this run).")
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
                stop("Default R user library is not writable: '", user_library, "'", call. = FALSE)
            .libPaths(c(user_library, .libPaths()))
            message("User library: search library 1 (default R user library)")
            fg_install_session_info()
            stage("Esri Bridge prerequisite")
            fg_bridge_preflight()
            stage("repository preflight")
            fg_repository_preflight(repository)
            stage("released pak binary bootstrap")
            fg_bootstrap_pak(.libPaths()[[1L]])
            fg_install_package_info("pak")
            stage("installer helper dependencies")
            if (!requireNamespace("here", quietly = TRUE))
                utils::install.packages("here", lib = .libPaths()[[1L]], type = "win.binary", dependencies = NA)
            here::i_am("install/Install_FG_R.R")
            source(here::here("install", "FG_utils.R"), local = environment())
            reinstall <- length(in_params) > 0L && isTRUE(in_params[[1L]])
            developer_tests <- length(in_params) > 1L && isTRUE(in_params[[2L]])
            install_fluvgeo_packages(force = reinstall, developer_tests = developer_tests)
            out_params
        })
    })
}
