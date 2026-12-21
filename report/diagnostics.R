# Parameter contracts are tool-specific: survey/path positions differ between Reports.
fg_report_profile <- function(tool = "LevelOneReportb") {
    parameters <- switch(tool,
        LevelOneReportb = c("stream", "flowline_fc", "xs_dimensions_fc", "flowline_points_1",
            "flowline_points_2", "flowline_points_3", "flowline_points_4", "xs_points_1", "xs_points_2",
            "xs_points_3", "xs_points_4", "survey_name_1", "survey_name_2", "survey_name_3",
            "survey_name_4", "features_fc", "channel_fc", "floodplain_fc", "dem", "show_xs_map",
            "profile_units", "aerial", "elevation", "xs_label_freq", "exaggeration", "extent_factor",
            "output_dir", "output_format", "vert_units", "vertical_datum"),
        Level2Reportb = c("stream", "flowline_fc", "xs_fc", "xs_dims_fc", "xs_points_1", "xs_points_2",
            "xs_points_3", "xs_points_4", "survey_name_1", "survey_name_2", "survey_name_3",
            "survey_name_4", "features_fc", "channel_fc", "floodplain_fc", "dem", "bf_estimate",
            "regions", "label_xs", "show_xs_map", "profile_units", "aerial", "elevation",
            "xs_label_freq", "exaggeration", "extent_factor", "output_dir", "output_format"),
        Level3Report = c("stream", "flowline_fc", "xs_fc", "xs_dims_fc", "xs_points_1", "xs_points_2",
            "xs_points_3", "xs_points_4", "survey_name_1", "survey_name_2", "survey_name_3",
            "survey_name_4", "dem", "banklines_fc", "features_fc", "bf_estimate", "regions", "label_xs",
            "show_xs_map", "profile_units", "aerial", "elevation", "xs_label_freq", "exaggeration",
            "extent_factor", "output_dir", "output_format"),
        EstimateBankfull = c("stream", "flowline_fc", "xs_dims_fc", "xs_points_ch_1", "xs_points_ch_2",
            "xs_points_ch_3", "xs_points_ch_4", "xs_points_fp_1", "xs_points_fp_2", "xs_points_fp_3",
            "xs_points_fp_4", "survey_name_1", "survey_name_2", "survey_name_3", "survey_name_4",
            "features_fc", "dem", "show_xs_map", "regions", "from_elevation", "to_elevation",
            "by_elevation", "bf_estimate", "stat", "label_xs", "profile_units", "aerial", "elevation",
            "xs_label_freq", "exaggeration", "extent_factor", "output_dir", "output_format"),
        stop("Unsupported Reports diagnostics tool: ", tool, call. = FALSE))
    datasets <- which(grepl("_fc$|^(flowline_points|xs_points)_|^dem$", parameters))
    roles <- sub("_fc$", "", parameters[datasets])
    roles[roles %in% c("xs_dimensions", "xs_dims")] <- "dimensions"
    list(parameters = parameters, private = which(grepl("^stream$|^survey_name_|^vertical_datum$", parameters)),
         datasets = stats::setNames(datasets, roles),
         label = switch(tool, LevelOneReportb = "Level 1 Report", Level2Reportb = "Level 2 Report",
                        Level3Report = "Level 3 Report", EstimateBankfull = "Estimate Bankfull"))
}

# Reports-only context/privacy adapter. Native R conditions and lgr own logging;
# this module never installs packages or changes an analysis method.
fg_report_redactor <- function(inputs, tool = "LevelOneReportb") {
    identities <- unique(c(Sys.info()[c("nodename", "user", "login", "effective_user")],
                           Sys.getenv(c("USERNAME", "COMPUTERNAME", "USERDOMAIN"))))
    secrets <- Sys.getenv()
    secrets <- unname(secrets[grepl("TOKEN|SECRET|PASSWORD|CREDENTIAL|PRIVATE_KEY|API_KEY|ACCESS_KEY|AUTHORIZATION|(^|_)PAT($|_)",
                                   names(secrets), ignore.case = TRUE)])
    private_text <- unlist(inputs[intersect(fg_report_profile(tool)$private, seq_along(inputs))], use.names = FALSE)
    if ("vertical_datum" %in% names(inputs)) private_text <- c(private_text, inputs[["vertical_datum"]])
    private_text <- private_text[is.character(private_text) & !is.na(private_text) & nchar(private_text) >= 3L]
    private_text <- private_text[!toupper(trimws(private_text)) %in% c("NAVD88", "NONE")]
    private_text <- private_text[grepl("[[:alpha:]]", private_text)]
    private_text <- unique(c(private_text, gsub(" ", "_", private_text, fixed = TRUE)))
    function(text) {
        text <- as.character(text)
        for (value in unique(secrets[nchar(secrets) >= 4L])) text <- gsub(value, "[secret]", text, fixed = TRUE)
        hashes <- grepl("^(?:[a-fA-F0-9]{40}|[a-fA-F0-9]{64})$", text, perl = TRUE)
        for (value in private_text)
            text[!hashes] <- gsub(value, "[project-text]", text[!hashes], fixed = TRUE)
        text <- gsub("(?i)(authorization\\s*:\\s*)[^\r\n]+", "\\1[secret]", text, perl = TRUE)
        text <- gsub("(?i)((?:password|passwd|token|api[_-]?key|secret)\\s*[=:]\\s*)[^[:space:],;]+",
                     "\\1[secret]", text, perl = TRUE)
        text <- gsub("(?i)(https?://)[^ /@]+@", "\\1", text, perl = TRUE)
        text <- gsub("(?i)(https?://[^[:space:]<>\"'?#]+)[?#][^[:space:]<>\"']*", "\\1?[redacted]", text, perl = TRUE)
        text <- vapply(text, function(line) {
            urls <- regmatches(line, gregexpr("(?i)https?://[^[:space:]<>\"']+", line, perl = TRUE))[[1L]]
            for (url in urls) {
                host <- sub("^https?://([^/:?#]+).*", "\\1", url, ignore.case = TRUE)
                if (!grepl("(^|\\.)(github\\.com|githubusercontent\\.com|r-project\\.org|rstudio\\.com|posit\\.co|r-lib\\.org|r\\.esri\\.com|arcgis\\.com|arcgisonline\\.com|usgs\\.gov|nationalmap\\.gov|openstreetmap\\.org)$", host, ignore.case = TRUE))
                    line <- gsub(url, "[private-or-unreviewed-url]", line, fixed = TRUE)
            }
            line
        }, character(1), USE.NAMES = FALSE)
        text <- gsub("([A-Za-z]:[/\\\\]+Users[/\\\\]+)[^/\\\\\r\n\"'<>;,)]*", "\\1[user]", text, perl = TRUE)
        text <- gsub("(/(?:home|Users)/)[^/\r\n\"'<>;,)]*", "\\1[user]", text, perl = TRUE)
        text <- gsub("(?<![A-Za-z0-9:])([/\\\\]{2,})[^/\\\\\r\n\"'<>;,)]*([/\\\\]+)",
                     "\\1[host]\\2", text, perl = TRUE)
        text <- gsub("\\b(?:10\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}|192\\.168\\.[0-9]{1,3}\\.[0-9]{1,3}|172\\.(?:1[6-9]|2[0-9]|3[01])\\.[0-9]{1,3}\\.[0-9]{1,3})\\b",
                     "[private-address]", text, perl = TRUE)
        text <- gsub("(?i)\\b(?:MULTI)?(?:POINT|LINESTRING|POLYGON)\\s*(?:ZM|Z|M)?\\s*\\([^\r\n]*", "[geometry omitted]", text, perl = TRUE)
        for (identity in identities[!is.na(identities) & nchar(identities) >= 3L])
            text <- gsub(paste0("(?i)\\b\\Q", identity, "\\E\\b"), "[identity]", text, perl = TRUE)
        text
    }
}

fg_report_scrub <- function(value, redact) {
    if (is.character(value)) return(redact(value))
    if (is.list(value)) return(lapply(value, fg_report_scrub, redact = redact))
    value
}

fg_report_packages <- function() {
    packages <- c("fluvgeo", "RegionalCurve", "arcgisbinding", "here", "lgr", "sessioninfo",
                  "jsonlite", "digest", "rmarkdown", "knitr", "pander", "sf", "terra",
                  "raster", "tmap", "terrainr", "maptiles", "ggplot2", "purrr", "tibble", "kableExtra", "Metrics", "reshape2")
    stats::setNames(lapply(packages, function(p) {
        loaded <- isNamespaceLoaded(p)
        path <- find.package(p, lib.loc = .libPaths(), quiet = TRUE)
        if (!length(path)) return(list(installed = FALSE, loaded = loaded))
        d <- utils::packageDescription(p, lib.loc = dirname(path))
        sha <- d[["RemoteSha", exact = TRUE]]
        if (is.null(sha) || length(sha) != 1L || !grepl("^[a-fA-F0-9]{40}$", sha)) sha <- "unknown"
        list(installed = TRUE, disk_version = d$Version, disk_path = path,
             disk_source_sha = sha,
             loaded = loaded,
             loaded_version = if (loaded) as.character(getNamespaceVersion(p)) else NULL,
             loaded_path = if (loaded) getNamespaceInfo(asNamespace(p), "path") else NULL,
             loaded_source_sha = "unknown (DESCRIPTION is on-disk evidence)")
    }), packages)
}

fg_report_runtime <- function() {
    product <- list(app = "unknown", version = "unknown", build = "unknown")
    if (isNamespaceLoaded("arcgisbinding")) {
        x <- tryCatch(arcgisbinding::arc.check_product(), error = function(e) NULL)
        if (!is.null(x)) product[names(x)[names(x) %in% names(product)]] <- unclass(x)[names(x) %in% names(product)]
    }
    list(r_version = as.character(getRversion()), platform = R.version$platform, r_home = normalizePath(R.home(), winslash = "/", mustWork = FALSE),
         architecture = R.version$arch, pro = product,
         libraries = lapply(.libPaths(), function(path) list(path = path,
             role = if (identical(path, .libPaths()[[1L]])) "first/default target" else "R search library")),
         packages = fg_report_packages(),
         pandoc = if (isNamespaceLoaded("rmarkdown") && rmarkdown::pandoc_available())
             as.character(rmarkdown::pandoc_version()) else "unknown/not available",
         spatial_libraries = if (isNamespaceLoaded("sf")) as.list(sf::sf_extSoftVersion()) else NULL)
}

fg_report_identity <- function(root, tool = "LevelOneReportb") {
    path <- file.path(root, "report", "diagnostics-manifest.json")
    if (!requireNamespace("jsonlite", quietly = TRUE) || !file.exists(path))
        return(list(status = "manifest unavailable", release = "unknown"))
    x <- jsonlite::fromJSON(path, simplifyVector = FALSE)
    x$toolbox_root <- normalizePath(root, winslash = "/", mustWork = FALSE)
    x$actual <- lapply(names(x$files), function(name) {
        file <- file.path(root, name)
        hash <- "unknown"
        if (file.exists(file) && requireNamespace("digest", quietly = TRUE)) {
            content <- readBin(file, "raw", n = file.info(file)$size)
            if (!grepl("[.]atbx$", file)) content <- charToRaw(gsub("\r\n", "\n", rawToChar(content), fixed = TRUE))
            hash <- digest::digest(content, algo = "sha256", serialize = FALSE)
        }
        list(file = name, sha256 = hash,
             matches_manifest = if (identical(hash, "unknown")) NA else identical(hash, x$files[[name]]))
    })
    baseline <- x$report_archive_entries[[tool]]
    if (is.null(baseline) && tool == "LevelOneReportb") baseline <- x$pilot_archive_entries
    x$pilot_archive_audit <- tryCatch(fg_report_archive_identity(root, baseline, tool),
        error = function(e) list(status = "unavailable", cause = conditionMessage(e)))
    x
}

fg_report_archive_identity <- function(root, expected, tool = "LevelOneReportb") {
    if (!length(expected) || !requireNamespace("digest", quietly = TRUE))
        return(list(status = "entry baseline or digest unavailable"))
    archive <- file.path(root, "FluvialGeomorph.atbx")
    entries <- utils::unzip(archive, list = TRUE)
    if (anyDuplicated(entries$Name)) stop("Duplicate archive entries prevent reliable source identity", call. = FALSE)
    prefix <- paste0(tool, ".tool/")
    present <- entries$Name[startsWith(entries$Name, prefix) & !endsWith(entries$Name, "/")]
    names <- unique(c(base::names(expected), present))
    actual <- lapply(names, function(name) {
        exists <- name %in% present
        hash <- if (exists) {
            connection <- unz(archive, name, open = "rb")
            content <- tryCatch(readBin(connection, "raw", n = entries$Length[match(name, entries$Name)]),
                                finally = close(connection))
            digest::digest(content, algo = "sha256", serialize = FALSE)
        } else "missing"
        list(file = name, present = exists, expected = name %in% base::names(expected),
             runtime = identical(name, paste0(prefix, "tool.content")) ||
                       startsWith(name, paste0(prefix, "tool.script.")),
             sha256 = hash, matches_manifest = exists && identical(hash, expected[[name]]))
    })
    runtime <- vapply(actual, `[[`, logical(1), "runtime")
    matches <- vapply(actual, `[[`, logical(1), "matches_manifest")
    list(status = "compared active Report entries", tool = tool, all_pilot_entries_match = all(matches),
         pilot_runtime_entries_match = all(matches[runtime]), entries = actual,
         note = paste("Whole-archive hash differences remain recorded; this comparison covers only", tool, "entries"))
}

fg_report_inputs <- function(inputs, settings = NULL, tool = "LevelOneReportb") {
    profile <- fg_report_profile(tool)
    names <- profile$parameters
    roles <- c(unname(profile$datasets), match("output_dir", names))
    values <- lapply(seq_along(names), function(i) {
        position <- i
        if (names[[i]] %in% c("vert_units", "vertical_datum")) {
            if (names[[i]] %in% base::names(inputs)) position <- match(names[[i]], base::names(inputs)) else
                if (i <= length(inputs) && !is.null(base::names(inputs)) &&
                    !is.na(base::names(inputs)[[i]]) && nzchar(base::names(inputs)[[i]])) position <- length(inputs) + 1L
        }
        supplied <- position <= length(inputs)
        x <- if (supplied) inputs[[position]] else NULL
        list(name = names[[i]], state = if (!supplied) "absent/default" else if (is.null(x)) "NULL" else
            if (identical(x, "")) "blank" else "supplied", type = typeof(x),
            value = if (names[[i]] == "stream" || startsWith(names[[i]], "survey_name_")) "[project-text omitted]" else
                if (names[[i]] == "vertical_datum" && !is.null(x) && !toupper(trimws(x)) %in% c("", "NONE", "NAVD88"))
                    "[custom reference text omitted]" else x,
            role = if (i %in% roles) "dataset/output path" else "setting")
    })
    if (is.null(settings)) settings <- list(vert_units = "unknown/not declared by this tool",
        vertical_datum = "unknown/not declared by this tool")
    if (!is.null(settings$vertical_datum) && !settings$vertical_datum %in% c("", "NAVD88", "unknown/not declared by this tool")) settings$vertical_datum <- "[custom reference text omitted]"
    list(parameters = values, effective_elevation = settings)
}

# Explicit read-only GDAL metadata. Native ArcGIS dataset opens may maintain
# FileGDB indexes even when the caller only asks for header information.
fg_report_vector_header <- function(path) {
    if (!isNamespaceLoaded("sf") || !requireNamespace("jsonlite", quietly = TRUE) ||
        !"read_only" %in% names(formals(sf::gdal_utils)))
        stop("Explicit read-only vector metadata API unavailable; report execution is unchanged", call. = FALSE)
    source <- dirname(dirname(path))
    if (tolower(tools::file_ext(source)) != "gdb")
        stop("Vector metadata requires a FileGDB feature-dataset path", call. = FALSE)
    text <- sf::gdal_utils("ogrinfo", source = source, read_only = TRUE, quiet = TRUE,
        # GDAL's options parser consumes the first positional value as a
        # datasource name even though sf already opened `source` separately.
        # Passing only the layer there silently leaves the layer filter unset.
        options = c("-so", "-nocount", "-noextent", "-nomd", "-json", source, basename(path)))
    layers <- jsonlite::fromJSON(text, simplifyVector = FALSE)$layers
    if (length(layers) != 1L) stop("Expected one vector metadata layer", call. = FALSE)
    layer <- layers[[1L]]
    list(reader = "GDAL ogrinfo read-only summary", fields = lapply(layer$fields, function(field)
             field[intersect(names(field), c("name", "type", "subType", "width", "precision", "nullable"))]),
         geometry_fields = lapply(layer$geometryFields, function(field)
             list(name = field$name, type = field$type, crs_wkt = field$coordinateSystem$wkt)))
}

# Header-only inspection: no feature selection, data scans or scientific checks.
fg_report_data_context <- function(inputs, tool = "LevelOneReportb") {
    profile <- fg_report_profile(tool)
    roles <- profile$datasets
    lapply(as.list(roles), function(i) tryCatch({
        path <- if (i <= length(inputs)) inputs[[i]] else NULL
        if (is.null(path) || !is.character(path) || length(path) != 1L) return(list(status = "not supplied"))
        if (profile$parameters[[i]] == "dem" && isNamespaceLoaded("terra")) {
            r <- terra::rast(path)
            return(list(rows = nrow(r), columns = ncol(r), cell_size = as.list(terra::res(r)),
                        crs = terra::crs(r, proj = TRUE)))
        }
        fg_report_vector_header(path)
    }, error = function(e) list(status = "unavailable", cause = conditionMessage(e))))
}

fg_report_run <- function(root, inputs, code, directory = tools::R_user_dir("FluvialGeomorph", "cache"),
                          tool = "LevelOneReportb") {
    started <- Sys.time()
    profile <- fg_report_profile(tool)
    prefix <- if (tool == "LevelOneReportb") "report-l1-" else paste0("report-", tolower(tool), "-")
    id <- basename(tempfile(paste0(prefix, format(started, "%Y%m%dT%H%M%S", tz = "UTC"), "-")))
    path <- file.path(directory, paste0(id, ".log"))
    redact <- fg_report_redactor(inputs, tool)
    stage <- "startup"; outcome <- "incomplete"; warnings <- 0L; logging_ok <- TRUE
    logger <- NULL; restore_logger <- function() NULL
    metadata <- list(schema = "fg.report.diagnostics/1", run_id = id, tool = tool,
                     started_utc = format(started, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
                     outcome = "incomplete", wrapper_returned = FALSE)
    receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
    marker <- file.path(dirname(receipt), ".fg-case")
    metadata$parent_case <- if (nzchar(receipt) && file.exists(marker))
        readLines(marker, n = 1L, warn = FALSE) else NULL
    metadata$parent_run_id <- "unknown/not supplied"
    open <- tryCatch({ dir.create(directory, recursive = TRUE, showWarnings = FALSE)
        file(path, "at", encoding = "UTF-8") }, error = function(e) NULL)
    if (is.null(open)) {
        logging_ok <- FALSE
        warning("Diagnostic log unavailable; continuing with native Messages. Report a problem: https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/new/choose", call. = FALSE)
    }
    emit <- function(level, text) {
        if (!logging_ok) return(invisible(NULL))
        tryCatch({
            text <- redact(text)
            if (!is.null(logger)) logger$log(level, "%s", paste(text, collapse = "\n")) else {
                writeLines(paste(toupper(level), text), open); flush(open)
            }
        }, error = function(e) { logging_ok <<- FALSE
            cat("Diagnostic log write failed; native tool result is preserved.\n", file = stderr()) })
        invisible(NULL)
    }
    emit("info", paste("START", id, tool, "schema=fg.report.diagnostics/1; no END record means incomplete"))
    message(profile$label, " run: ", id, "\nDiagnostic log: ", if (!is.null(open)) path else "unavailable")
    on.exit({ restore_logger(); if (!is.null(open)) close(open) }, add = TRUE)
    # lgr is optional: the base-R boundary must survive missing report packages.
    if (requireNamespace("lgr", quietly = TRUE) && logging_ok) tryCatch({
        candidate <- lgr::get_logger("FluvialGeomorph/Reports/pilot")
        if (!all(vapply(c("set_appenders", "set_propagate", "set_threshold", "log"),
                        function(name) is.function(candidate[[name]]), logical(1))))
            stop("Optional lgr API unavailable")
        appender <- lgr::AppenderFile$new(path, layout = lgr::LayoutFormat$new(fmt = "%L %m"))
        logger <- candidate
        previous <- list(appenders = logger$appenders, propagate = logger$propagate, threshold = logger$threshold)
        restore_logger <- function() tryCatch({ logger$set_appenders(previous$appenders)
            logger$set_propagate(previous$propagate); logger$set_threshold(previous$threshold) },
            error = function(e) cat("Optional logger cleanup incomplete; native tool result is preserved.\n", file = stderr()))
        logger$set_appenders(list(pilot = appender))
        logger$set_propagate(FALSE); logger$set_threshold("info")
    }, error = function(e) { restore_logger(); logger <<- NULL })
    metadata$logger <- if (is.null(logger)) "base-R fallback" else "lgr"
    snapshot <- function(value, kind) {
        if (!logging_ok) return(invisible(NULL))
        tryCatch({
            if (!requireNamespace("jsonlite", quietly = TRUE)) {
                emit("warn", "JSON metadata unavailable: jsonlite is missing; native conditions retained")
            } else {
                emit("info", paste("BEGIN FG", kind, "JSON"))
                writeLines(jsonlite::toJSON(fg_report_scrub(value, redact), auto_unbox = TRUE,
                                           pretty = TRUE, null = "null", na = "null"), open)
                flush(open)
                emit("info", paste("END FG", kind, "JSON"))
            }
        }, error = function(e) { logging_ok <<- FALSE
            cat("Diagnostic metadata incomplete; native tool result is preserved.\n", file = stderr()) })
        invisible(NULL)
    }
    stdout <- textConnection(NULL, "w", local = TRUE)
    cursor <- 0L; omitted <- 0L; sink_depth <- sink.number()
    drain <- function() {
        lines <- textConnectionValue(stdout)
        if (length(lines) > cursor) {
            new <- lines[seq.int(cursor + 1L, length(lines))]
            # Keep engine progress/causes, not arbitrary printed attribute rows,
            # geometry/coordinate output or report content.
            keep <- grepl("^\\s*(Error|Warning|Quitting|processing file:|output file:|Output created:|[|. #= -]*[0-9]+%)", new, perl = TRUE)
            omitted <<- omitted + sum(!keep)
            if (any(keep)) emit("info", new[keep])
            cursor <<- length(lines)
        }
    }
    sink(stdout, split = TRUE)
    on.exit({ while (sink.number() > sink_depth) sink(); close(stdout) }, add = TRUE, after = FALSE)
    safe <- function(fn) tryCatch(fn(), error = function(e) list(status = "unavailable", cause = redact(conditionMessage(e))))
    run <- list(stage = function(name) {
        drain(); stage <<- name
        text <- sprintf("Stage: %s; elapsed %.1fs", name, as.numeric(difftime(Sys.time(), started, units = "secs")))
        message(text) # The native condition handler records this once.
        if (isNamespaceLoaded("arcgisbinding")) try(arcgisbinding::arc.progress_label(text), silent = TRUE)
    }, record = function(name, value) {
        metadata[[name]] <<- safe(function() fg_report_scrub(value, redact))
        snapshot(list(schema = metadata$schema, run_id = id, section = name,
                      value = metadata[[name]]), "CONTEXT")
    })
    condition <- function(c) tryCatch({
        drain()
        level <- if (inherits(c, "error")) "error" else if (inherits(c, "warning")) "warn" else "info"
        if (inherits(c, "warning")) warnings <<- warnings + 1L
        emit(level, paste(class(c)[[1L]], conditionMessage(c), sep = ": "))
        if (inherits(c, "error")) {
            # Capture calls before unwinding, without arguments or local values.
            calls <- vapply(sys.calls(), function(x) {
                head <- x[[1L]]
                if (is.symbol(head)) as.character(head) else if (is.call(head) && is.symbol(head[[1L]]) &&
                    as.character(head[[1L]]) %in% c("::", ":::")) paste(deparse(head), collapse = "") else "<anonymous call>"
            }, character(1))
            emit("error", paste("Call functions:", paste(utils::tail(calls, 25L), collapse = " -> ")))
            parent <- c$parent
            for (i in seq_len(8L)) {
                if (!inherits(parent, "condition")) break
                emit("error", paste("Cause:", conditionMessage(parent))); parent <- parent$parent
            }
        }
    }, error = function(ignored) { logging_ok <<- FALSE; invisible(NULL) })
    finish <- function() {
        cat("\n", file = stdout); drain()
        metadata$outcome <- outcome; metadata$last_stage <- stage
        metadata$warning_count <- warnings; metadata$stdout_lines_omitted <- omitted
        metadata$elapsed_seconds <- as.numeric(difftime(Sys.time(), started, units = "secs"))
        metadata$finished_utc <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
        metadata$runtime_final <- safe(fg_report_runtime)
        snapshot(metadata, "METADATA")
        summary <- paste("END", id, outcome, "last stage:", stage, "warnings:", warnings)
        emit("info", summary)
        message(summary, "\nDiagnostic log: ", if (logging_ok) path else "unavailable/incomplete",
                "\nReport a problem: https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/issues/new?template=report-problem.yml",
                "\nReview and attach the log; for a retest, use the existing issue.")
    }
    on.exit(tryCatch(finish(), error = function(e)
        cat("Diagnostic finalization incomplete; native tool result is preserved.\n", file = stderr())),
        add = TRUE, after = FALSE)
    tryCatch(withCallingHandlers({
        metadata$identity <- safe(function() fg_report_identity(root, tool))
        metadata$runtime_start <- safe(fg_report_runtime)
        snapshot(metadata, "METADATA")
        r <- metadata$runtime_start
        source <- if (is.null(metadata$identity$source_id)) "unknown" else metadata$identity$source_id
        message("Runtime: R ", getRversion(), "; manifest source ", source)
        for (name in intersect(c("fluvgeo", "RegionalCurve", "arcgisbinding", "here", "jsonlite", "rmarkdown"), names(r$packages))) {
            p <- r$packages[[name]]
            emit("info", paste(name, "disk version:", p$disk_version, "loaded:", p$loaded,
                               "loaded version:", p$loaded_version, "disk source:", p$disk_source_sha,
                               "disk path:", p$disk_path, "loaded path:", p$loaded_path))
        }
        value <- code(run)
        metadata$wrapper_returned <- TRUE
        outcome <- if (warnings) "completed_with_warnings" else "completed"
        value
    }, message = condition, warning = condition, error = condition),
    interrupt = function(e) { outcome <<- "cancelled"; emit("warn", "R interrupt received"); stop(e) },
    error = function(e) { outcome <<- "failed"; stop(e) })
}
