.diagnostic_root <- normalizePath(test_path("..", ".."), winslash = "/")
.diagnostic_env <- function(base_only = TRUE) {
    e <- new.env(parent = baseenv())
    sys.source(file.path(.diagnostic_root, "report/diagnostics.R"), e)
    if (base_only) e$requireNamespace <- function(package, ...) {
        if (package == "lgr") FALSE else base::requireNamespace(package, ...)
    }
    e$fg_report_runtime <- function() list(r_version = as.character(getRversion()))
    e
}
.diagnostic_log <- function(directory) {
    file <- utils::tail(list.files(directory, full.names = TRUE, pattern = "[.]log$"), 1L)
    readLines(file, warn = FALSE)
}
.diagnostic_metadata <- function(lines) {
    start <- utils::tail(grep("BEGIN FG METADATA JSON$", lines), 1L)
    end <- grep("END FG METADATA JSON$", lines)
    end <- end[end > start][[1L]]
    jsonlite::fromJSON(paste(lines[seq.int(start + 1L, end - 1L)], collapse = "\n"), simplifyVector = FALSE)
}

test_that("success retains durable context, warnings and safe stdout with no state leak", {
    e <- .diagnostic_env(); directory <- withr::local_tempdir()
    withr::local_envvar(c(FG_TEST_PAT = "fictional-test-secret"))
    before <- sink.number()
    result <- suppressWarnings(suppressMessages(e$fg_report_run(.diagnostic_root,
        list("Private Reach"), function(run) {
            run$stage("Render report")
            run$record("settings", list(path = "C:/Users/Example Person/project/dem.tif", token = "fictional-test-secret"))
            # A crash before the footer still leaves start/context records.
            expect_true(any(grepl("BEGIN FG CONTEXT JSON", .diagnostic_log(directory))))
            cat("1 Private Reach POINT (123 456)\n")
            cat("Output created: C:/Users/Example Person/project/report.docx\n")
            message("native information")
            warning("original warning", call. = FALSE)
            42L
        }, directory = directory)))
    expect_identical(result, 42L)
    lines <- .diagnostic_log(directory); text <- paste(lines, collapse = "\n")
    expect_identical(sink.number(), before)
    expect_false(grepl("Private Reach|Example Person|fictional-test-secret|123 456", text))
    expect_match(text, "native information")
    expect_match(text, "Output created:")
    x <- .diagnostic_metadata(lines)
    expect_identical(x$outcome, "completed_with_warnings")
    expect_identical(x$wrapper_returned, TRUE)
    expect_equal(x$warning_count, 1)
    expect_gte(x$stdout_lines_omitted, 1)
})

test_that("nested errors retain original condition identity, causes and stages", {
    e <- .diagnostic_env(); directory <- withr::local_tempdir()
    cause <- simpleError("service failed https://services.arcgisonline.com/test?token=fictional")
    original <- structure(list(message = "render failed", call = NULL, parent = cause),
                          class = c("report_test_error", "error", "condition"))
    before <- sink.number()
    actual <- tryCatch(suppressMessages(e$fg_report_run(.diagnostic_root, list(), function(run) {
        run$stage("Render report"); stop(original)
    }, directory = directory)), error = identity)
    expect_identical(actual, original)
    expect_identical(sink.number(), before)
    lines <- .diagnostic_log(directory)
    expect_match(paste(lines, collapse = "\n"), "Cause: service failed")
    expect_match(paste(lines, collapse = "\n"), "Call functions:")
    expect_false(any(grepl("fictional", lines)))
    x <- .diagnostic_metadata(lines)
    expect_identical(x$outcome, "failed")
    expect_identical(x$last_stage, "Render report")
    expect_identical(x$wrapper_returned, FALSE)
})

test_that("interrupts are cancelled and sequential runs have independent logs", {
    e <- .diagnostic_env(); directory <- withr::local_tempdir()
    interrupt <- structure(list(message = "test interrupt", call = NULL), class = c("interrupt", "condition"))
    actual <- tryCatch(suppressMessages(e$fg_report_run(.diagnostic_root, list(),
        function(run) stop(interrupt), directory = directory)), interrupt = identity)
    expect_identical(actual, interrupt)
    expect_identical(.diagnostic_metadata(.diagnostic_log(directory))$outcome, "cancelled")
    suppressMessages(e$fg_report_run(.diagnostic_root, list(), function(run) TRUE, directory = directory))
    files <- list.files(directory, full.names = TRUE)
    expect_length(files, 2L)
    outcomes <- vapply(files, function(p) .diagnostic_metadata(readLines(p))$outcome, character(1))
    expect_setequal(outcomes, c("cancelled", "completed"))
})

test_that("unwritable log and missing optional packages preserve the primary error", {
    e <- .diagnostic_env(); file <- withr::local_tempfile(); writeLines("not a directory", file)
    expect_warning(expect_error(suppressMessages(e$fg_report_run(.diagnostic_root, list(),
        function(run) stop("primary failure"), directory = file)), "primary failure"), "Diagnostic log unavailable")
    directory <- withr::local_tempdir()
    e$requireNamespace <- function(...) FALSE
    expect_error(suppressMessages(e$fg_report_run(.diagnostic_root, list(),
        function(run) stop("missing here original failure"), directory = directory)), "missing here original failure")
    expect_match(paste(.diagnostic_log(directory), collapse = "\n"), "missing here original failure")
    expect_match(paste(.diagnostic_log(directory), collapse = "\n"), "schema=fg.report.diagnostics/1")
})

test_that("privacy filtering covers paths, structured exports, private URLs and native geometry", {
    inputs <- rep(list(NULL), 30); inputs[[1]] <- "Private Reach"; inputs[[12]] <- "Private Survey"
    inputs[[30]] <- "Private Reference"
    redact <- .diagnostic_env()$fg_report_redactor(inputs)
    text <- redact(c('C:\\Users\\Example Person\\cache\\file.tif', '\\\\private-server\\share\\folder',
        'https://user:password@services.arcgisonline.com/path?token=example',
        'https://internal.private/path', 'Authorization: Bearer example',
        'Private Reach Private Survey Private Reference POINT (123 456)'))
    expect_false(any(grepl("Example Person|private-server|user:password|example|internal.private|Private Reach|Private Survey|Private Reference|123 456", text)))
    expect_true(any(grepl("cache", text)))
    expect_true(any(grepl("services.arcgisonline.com/path", text)))
})

test_that("loaded and on-disk package identities remain distinct", {
    e <- .diagnostic_env()
    e$isNamespaceLoaded <- function(p) p == "fluvgeo"
    e$find.package <- function(p, ...) if (p == "fluvgeo") "/disk/fluvgeo" else character()
    e$getNamespaceVersion <- function(...) "0.9"
    e$getNamespaceInfo <- function(...) "/loaded/fluvgeo"
    e$asNamespace <- function(...) baseenv()
    local_mocked_bindings(packageDescription = function(...) list(Version = "1.0", RemoteSha = "disk-sha"), .package = "utils")
    x <- e$fg_report_packages()$fluvgeo
    expect_identical(x$disk_version, "1.0")
    expect_identical(x$loaded_version, "0.9")
    expect_identical(x$loaded_path, "/loaded/fluvgeo")
    expect_identical(x$disk_path, "/disk/fluvgeo")
    expect_match(x$loaded_source_sha, "unknown")
    expect_identical(x$disk_source_sha, "unknown") # A tag/version is not a commit SHA.
})

test_that("literal project text and named optional datum inputs remain safe", {
    e <- .diagnostic_env()
    inputs <- c(rep(list(NULL), 28L), list(vertical_datum = "Private\\E(reference"))
    inputs[[1L]] <- "abc"
    text <- e$fg_report_redactor(inputs)(c("Private\\E(reference", paste(rep("abc0", 16), collapse = "")))
    expect_identical(text[[1L]], "[project-text]")
    expect_identical(text[[2L]], paste(rep("abc0", 16), collapse = ""))
    x <- e$fg_report_inputs(inputs, list(vert_units = "ft", vertical_datum = "Private\\E(reference"))
    expect_identical(x$parameters[[29L]]$state, "absent/default")
    expect_identical(x$parameters[[30L]]$value, "[custom reference text omitted]")
})

test_that("diagnostic collection failure does not change a successful tool result", {
    e <- .diagnostic_env(); directory <- withr::local_tempdir()
    value <- suppressMessages(e$fg_report_run(.diagnostic_root, list(), function(run) {
        run$record("headers", stop("header probe unavailable")); "original result"
    }, directory = directory))
    expect_identical(value, "original result")
    expect_identical(.diagnostic_metadata(.diagnostic_log(directory))$headers$status, "unavailable")
})

test_that("a mid-run log write failure cannot replace the original report error", {
    e <- .diagnostic_env(); directory <- withr::local_tempdir()
    e$fail_write <- FALSE
    e$writeLines <- function(...) {
        if (e$fail_write) stop("simulated disk failure")
        base::writeLines(...)
    }
    expect_error(suppressMessages(e$fg_report_run(.diagnostic_root, list(), function(run) {
        e$fail_write <- TRUE
        message("after disk failure")
        stop("original report error")
    }, directory = directory)), "original report error")
})

test_that("lgr appender writes a parseable log and restores previous configuration", {
    expect_true(requireNamespace("lgr", quietly = TRUE), info = "Install lgr with pak for the optional-adapter development tests")
    e <- .diagnostic_env(FALSE); directory <- withr::local_tempdir()
    logger <- lgr::get_logger("FluvialGeomorph/Reports/pilot")
    before <- list(appenders = logger$appenders, propagate = logger$propagate, threshold = logger$threshold)
    suppressMessages(e$fg_report_run(.diagnostic_root, list(), function(run) {
        run$stage("literal 50% stage"); TRUE
    }, directory = directory))
    x <- .diagnostic_metadata(.diagnostic_log(directory))
    expect_match(.diagnostic_log(directory)[[1L]], "START.*LevelOneReportb")
    expect_identical(x$logger, "lgr")
    expect_identical(x$outcome, "completed")
    expect_identical(logger$appenders, before$appenders)
    expect_identical(logger$propagate, before$propagate)
    expect_identical(logger$threshold, before$threshold)
    expect_error(suppressMessages(e$fg_report_run(.diagnostic_root, list(),
        function(run) stop("lgr primary failure"), directory = directory)), "lgr primary failure")
    expect_identical(logger$appenders, before$appenders)
    expect_identical(logger$propagate, before$propagate)
    expect_identical(logger$threshold, before$threshold)
})

test_that("the support form preserves reporting without a log and requests no duplicate versions", {
    form <- yaml::read_yaml(file.path(.diagnostic_root, ".github/ISSUE_TEMPLATE/report-problem.yml"))
    ids <- vapply(Filter(function(x) !is.null(x$id), form$body), `[[`, character(1), "id")
    expect_false(anyDuplicated(ids) > 0L)
    expect_false(any(c("r_version", "pro_version", "package_versions") %in% ids))
    log <- Filter(function(x) identical(x$id, "logs"), form$body)[[1L]]
    expect_false(log$validations$required)
    expect_null(log$attributes$render) # Rendered code blocks disable attachments.
    evidence <- Filter(function(x) identical(x$id, "evidence"), form$body)[[1L]]
    expect_true("No diagnostic log was created" %in% evidence$attributes$options)
    expect_true(yaml::read_yaml(file.path(.diagnostic_root, ".github/ISSUE_TEMPLATE/config.yml"))$blank_issues_enabled)
})

test_that("runtime fingerprints match the shipped manifest and detect modified scripts", {
    e <- .diagnostic_env()
    actual <- e$fg_report_identity(.diagnostic_root)
    expect_true(all(vapply(actual$actual, `[[`, logical(1), "matches_manifest")))
    expect_true(actual$pilot_archive_audit$all_pilot_entries_match)
    expect_true(actual$pilot_archive_audit$pilot_runtime_entries_match)
    root <- withr::local_tempdir(); dir.create(file.path(root, "report"))
    script <- file.path(root, "sample.R"); writeBin(charToRaw("code\r\n"), script)
    expected <- digest::digest(charToRaw("code\n"), algo = "sha256", serialize = FALSE)
    jsonlite::write_json(list(files = list(sample.R = expected)),
                         file.path(root, "report/diagnostics-manifest.json"), auto_unbox = TRUE)
    expect_true(e$fg_report_identity(root)$actual[[1L]]$matches_manifest)
    writeLines("changed code", script)
    expect_false(e$fg_report_identity(root)$actual[[1L]]$matches_manifest)
})

test_that("archive identity separates ZIP rewrites from runtime and help changes", {
    e <- .diagnostic_env(); root <- withr::local_tempdir()
    dir.create(file.path(root, "report"))
    files <- c("LevelOneReportb.tool/tool.content", "LevelOneReportb.tool/tool.script.execute.link",
               "LevelOneReportb.tool/tool.metadata.xml")
    contents <- c("definition", "../../report/_Level_1_Report_b.R", "help")
    for (i in seq_along(files)) {
        dir.create(dirname(file.path(root, files[[i]])), recursive = TRUE, showWarnings = FALSE)
        writeLines(contents[[i]], file.path(root, files[[i]]))
    }
    archive <- file.path(root, "FluvialGeomorph.atbx")
    pack <- function(level) {
        unlink(archive)
        zip::zipr(archive, files = files, root = root, mode = "mirror", compression_level = level)
    }
    pack(0L)
    expected <- stats::setNames(lapply(files, function(name)
        digest::digest(file = file.path(root, name), algo = "sha256", serialize = FALSE)), files)
    before <- digest::digest(file = archive, algo = "sha256", serialize = FALSE)
    pack(9L)
    expect_false(identical(before, digest::digest(file = archive, algo = "sha256", serialize = FALSE)))
    expect_true(e$fg_report_archive_identity(root, expected)$all_pilot_entries_match)
    writeLines("changed help", file.path(root, files[[3L]])); pack(9L)
    audit <- e$fg_report_archive_identity(root, expected)
    expect_false(audit$all_pilot_entries_match)
    expect_true(audit$pilot_runtime_entries_match)
    writeLines("changed definition", file.path(root, files[[1L]])); pack(9L)
    expect_false(e$fg_report_archive_identity(root, expected)$pilot_runtime_entries_match)
    extra <- "LevelOneReportb.tool/tool.script.execute.R"
    writeLines("unexpected embedded script", file.path(root, extra))
    files <- c(files, extra); pack(9L)
    audit <- e$fg_report_archive_identity(root, expected)
    expect_false(audit$pilot_runtime_entries_match)
    expect_true(any(!vapply(audit$entries, `[[`, logical(1), "expected")))
})

test_that("vector metadata is read-only and leaves real FileGDB payloads unchanged", {
    expect_true(requireNamespace("sf", quietly = TRUE))
    e <- .diagnostic_env(); directory <- withr::local_tempdir()
    gdb <- file.path(directory, "project with spaces", "probe.gdb")
    dir.create(dirname(gdb))
    points <- sf::st_as_sf(data.frame(id = 1:2,
        label = c("sentinel-attribute-not-for-logs", "another-private-value"),
        x = c(12345.67891, 23456.78912), y = c(34567.89123, 45678.91234)),
        coords = c("x", "y"), crs = 3857)
    sf::st_write(points, gdb, layer = "metadata_probe", driver = "OpenFileGDB",
                 layer_options = "FEATURE_DATASET=feature_dataset", quiet = TRUE)
    unrelated <- points
    names(unrelated)[names(unrelated) == "label"] <- "unrelated_field"
    sf::st_write(unrelated, gdb, layer = "other_layer", driver = "OpenFileGDB",
                 layer_options = "FEATURE_DATASET=feature_dataset", quiet = TRUE)
    fingerprint <- function() {
        files <- sort(list.files(gdb, recursive = TRUE, all.files = TRUE, full.names = TRUE))
        stats::setNames(vapply(files, function(p) digest::digest(file = p, algo = "sha256", serialize = FALSE), character(1)),
                        basename(files))
    }
    before <- fingerprint()
    expect_true(any(grepl("[.]spx$", names(before))))
    path <- file.path(gdb, "feature_dataset", "metadata_probe")
    header <- e$fg_report_vector_header(path)
    expect_identical(fingerprint(), before)
    expect_setequal(vapply(header$fields, `[[`, character(1), "name"), c("id", "label"))
    expect_false("unrelated_field" %in% vapply(header$fields, `[[`, character(1), "name"))
    expect_match(header$geometry_fields[[1L]]$type, "Point", ignore.case = TRUE)
    expect_match(header$geometry_fields[[1L]]$crs_wkt, "3857")
    exported <- jsonlite::toJSON(header, auto_unbox = TRUE)
    expect_false(grepl("sentinel-attribute|another-private-value|12345[.]67891|23456[.]78912", exported))
    expect_false(any(c("featureCount", "extent", "features") %in% names(header)))
})

test_that("vector metadata requires the explicit read-only API and never falls back to ArcGIS", {
    expect_true(requireNamespace("sf", quietly = TRUE))
    e <- .diagnostic_env()
    local_mocked_bindings(gdal_utils = function(util, source, options, quiet) stop("must not call legacy API"), .package = "sf")
    expect_error(e$fg_report_vector_header("project.gdb/feature_dataset/points"), "read-only vector metadata API unavailable")
    inputs <- rep(list(NULL), 19L)
    inputs[[2L]] <- "project.gdb/feature_dataset/points"
    result <- e$fg_report_data_context(inputs)
    expect_identical(result$flowline$status, "unavailable")
    expect_match(result$flowline$cause, "read-only vector metadata API unavailable")
})


test_that("each Report profile matches its registered parameter order and protects the right labels", {
    e <- .diagnostic_env()
    archive <- file.path(.diagnostic_root, "FluvialGeomorph.atbx")
    for (tool in c("LevelOneReportb", "Level2Reportb", "Level3Report", "EstimateBankfull")) {
        profile <- e$fg_report_profile(tool)
        connection <- unz(archive, paste0(tool, ".tool/tool.content"))
        definition <- tryCatch(jsonlite::fromJSON(paste(readLines(connection, warn = FALSE), collapse = "\n"),
                                                simplifyVector = FALSE), finally = close(connection))
        expect_identical(profile$parameters, names(definition$params), info = tool)
        inputs <- as.list(paste0("setting-", seq_along(profile$parameters)))
        private <- grep("^stream$|^survey_name_", profile$parameters)
        inputs[private] <- as.list(paste0("PrivateLabel", private))
        redactor <- e$fg_report_redactor(inputs, tool)
        text <- redactor(paste(unlist(inputs), collapse = " "))
        expect_false(any(vapply(unlist(inputs[private]), grepl, logical(1), x = text, fixed = TRUE)), info = tool)
        safe <- e$fg_report_inputs(inputs, tool = tool)
        settings <- which(!seq_along(inputs) %in% c(private, match("vertical_datum", profile$parameters)))
        expect_identical(lapply(safe$parameters[settings], `[[`, "value"), inputs[settings], info = tool)
        if (tool != "LevelOneReportb")
            expect_match(safe$effective_elevation$vert_units, "unknown/not declared")
        seen <- character()
        e$fg_report_vector_header <- function(path) { seen <<- c(seen, path); list(reader = "captured") }
        # No terra namespace is needed to prove path selection; it may be
        # loaded by other tests, so the DEM is explicitly unavailable here.
        inputs[match("dem", profile$parameters)] <- list(NULL)
        context <- e$fg_report_data_context(inputs, tool)
        expect_identical(names(context), names(profile$datasets), info = tool)
        vector_positions <- profile$datasets[names(profile$datasets) != "dem"]
        expect_identical(seen, unlist(inputs[vector_positions], use.names = FALSE), info = tool)
        identity <- e$fg_report_identity(.diagnostic_root, tool)
        expect_identical(identity$pilot_archive_audit$tool, tool)
        expect_true(identity$pilot_archive_audit$pilot_runtime_entries_match, info = tool)
        expect_true(all(startsWith(vapply(identity$pilot_archive_audit$entries, `[[`, character(1), "file"), paste0(tool, ".tool/"))))
    }
})

test_that("remaining Report wrappers forward original inputs and preserve backend failures", {
    withr::local_envvar(c(R_USER_CACHE_DIR = withr::local_tempdir()))
    local_mocked_bindings(i_am = function(...) NULL,
        here = function(...) file.path(.diagnostic_root, ...), .package = "here")
    definitions <- list(
        Level2Reportb = c("_Level_2_Report_b.R", "level_2_report_b", "_level_2_report_b"),
        Level3Report = c("_Level_3_Report.R", "level_3_report", "_level_3_report"),
        EstimateBankfull = c("_Estimate_Bankfull.R", "estimate_bankfull", "_bankfull_estimate"))
    diagnostics <- .diagnostic_env()
    for (tool in names(definitions)) {
        spec <- definitions[[tool]]
        profile <- diagnostics$fg_report_profile(tool)
        inputs <- as.list(paste0("value-", seq_along(profile$parameters)))
        names(inputs) <- profile$parameters
        inputs$stream <- "Private Reach"
        for (name in grep("^survey_name_", names(inputs), value = TRUE)) inputs[[name]] <- paste0("PrivateSurvey", name)
        inputs$regions <- list("region one", "region two")
        inputs$bf_estimate <- 2.5
        inputs$output_dir <- withr::local_tempdir()
        inputs$output_format <- "word_document"
        if (tool == "EstimateBankfull") inputs[c("from_elevation", "to_elevation", "by_elevation")] <- list(1, 2, 0.5)
        inputs <- unname(inputs)
        env <- new.env(parent = globalenv())
        sys.source(file.path(.diagnostic_root, "report", spec[[1L]]), env)
        env$source <- function(...) {
            sys.source(file.path(.diagnostic_root, "install/FG_utils.R"), env)
            env$load_packages <- function(...) invisible(NULL)
            env$set_pandoc <- function(...) invisible(NULL)
            env$tibble <- tibble::tibble
        }
        received <- NULL
        capture <- function(...) { received <<- list(...); invisible(NULL) }
        outputs <- list(unchanged = "sentinel")
        exercise <- function(fn) do.call(testthat::with_mocked_bindings,
            c(list(code = quote(env$tool_exec(inputs, outputs))), stats::setNames(list(fn), spec[[2L]]),
              list(.package = "fluvgeo")))
        expect_output(expect_message(result <- exercise(capture)))
        expect_identical(result, outputs, info = tool)
        expected <- inputs
        region <- match("regions", profile$parameters)
        expected[[region]] <- c(inputs[[region]], recursive = TRUE)
        if (tool == "EstimateBankfull") expected <- c(expected[1:19], list(seq(1, 2, 0.5)), expected[23:33])
        expect_identical(received, expected, info = tool)
        directory <- tools::R_user_dir("FluvialGeomorph", "cache")
        files <- list.files(directory, pattern = paste0("^report-", tolower(tool)), full.names = TRUE)
        expect_length(files, 1L)
        lines <- readLines(files[[1L]], warn = FALSE)
        metadata <- .diagnostic_metadata(lines)
        expect_identical(metadata$tool, tool)
        expect_identical(metadata$outcome, "completed")
        expect_length(metadata$inputs$parameters, length(profile$parameters))
        expect_false(any(grepl("Private Reach|PrivateSurvey", lines)))
        expect_identical(basename(metadata$output$path), paste0("[project-text]_2_5", spec[[3L]], ".docx"))
        original <- structure(list(message = "original render error", call = NULL), class = c("report_test_error", "error", "condition"))
        actual <- tryCatch({ invisible(capture.output(suppressMessages(exercise(function(...) stop(original))))) }, error = identity)
        expect_identical(actual, original, info = tool)
        # Dependency failure also starts a durable log before package setup.
        env$source <- function(...) stop("original setup failure", call. = FALSE)
        expect_error(suppressMessages(env$tool_exec(inputs, outputs)), "original setup failure")
        files <- list.files(directory, pattern = paste0("^report-", tolower(tool)), full.names = TRUE)
        states <- lapply(files, function(p) .diagnostic_metadata(readLines(p, warn = FALSE)))
        expect_equal(sum(vapply(states, function(x) x$outcome == "failed", logical(1))), 2L)
        expect_true(any(vapply(states, function(x) identical(x$last_stage, "Load toolbox utilities"), logical(1))))
    }
})


test_that("Reports fixtures pair every rendered line with the selected survey sections", {
    e <- new.env(parent = globalenv())
    sys.source(file.path(.diagnostic_root, "tests/harness/core.R"), e)
    sys.source(file.path(.diagnostic_root, "tests/harness/fixtures.R"), e)
    lines <- sf::st_sf(Seq = as.integer(1:128), value = as.double(1:128) / 10,
        geometry = sf::st_sfc(lapply(1:128, function(i)
            sf::st_linestring(matrix(c(i, 0, i, 1), ncol = 2, byrow = TRUE))), crs = 26914))
    roles <- c("xs_50", "xs_50_dims_L1", "xs_50_dims_L2", "xs_50_dims_L3")
    data <- stats::setNames(rep(list(lines), length(roles)), roles)
    data$riffle_channel_dims_L2 <- lines[1:20, ]
    selected <- c(63, 64, 65)
    result <- e$fg_select_report_sections(data, selected)
    for (role in roles) {
        expect_identical(result[[role]], lines[lines$Seq %in% selected, ], info = role)
        # This is the set the L2 template actually iterates; it must match
        # the station-point selection rather than all 128 source lines.
        expect_identical(sort(as.numeric(result[[role]]$Seq)), selected, info = role)
    }
    expect_identical(result$riffle_channel_dims_L2, data$riffle_channel_dims_L2)
    data$xs_50 <- data$xs_50[data$xs_50$Seq != 64, ]
    expect_error(e$fg_select_report_sections(data, selected), "Missing Reports sections: xs_50")
})
