.level1_toolbox_root <- normalizePath(test_path("..", ".."), winslash = "/")

.level1_source_utils <- function(env) {
    # Isolate utility definitions; the production source() call normally uses
    # the global environment. Keep the actual parameter-comparison functions.
    sys.source(file.path(.level1_toolbox_root, "install/FG_utils.R"), env)
    env$load_packages <- function(...) invisible(NULL)
    env$set_pandoc <- function(...) invisible(NULL)
    env$tibble <- tibble::tibble
}

test_that("optional trailing inputs distinguish old defaults from omitted datum", {
    env <- new.env(parent = globalenv())
    local_mocked_bindings(i_am = function(...) NULL, .package = "here")
    .level1_source_utils(env)
    read <- env$level_1_elevation_settings
    old <- as.list(1:5)
    expect_identical(read(old, 5L), list(vert_units = "ft", vertical_datum = "NAVD88"))
    expect_identical(read(c(old, list("m")), 5L),
                     list(vert_units = "m", vertical_datum = "NAVD88"))
    for (blank in list(NULL, "", "  ", "NONE", " none "))
        expect_identical(read(c(old, list("m", blank)), 5L),
                         list(vert_units = "m", vertical_datum = ""))
    expect_identical(read(c(old, list(NULL, "Local reference")), 5L),
                     list(vert_units = "ft", vertical_datum = "Local reference"))
    # Named input is supported even if only datum was supplied by a caller.
    expect_identical(read(c(old, list(vertical_datum = " Local reference ")), 5L),
                     list(vert_units = "ft", vertical_datum = "Local reference"))
    for (bad in list("meters", "yards", NA_character_, character(), c("m", "ft"), 1))
        expect_error(read(c(old, list(bad)), 5L), "Native elevation units")
    for (bad in list(NA_character_, character(), c("A", "B"), 1))
        expect_error(read(c(old, list("ft", bad)), 5L), "Vertical datum")
})

.level1_wrappers <- list(
    `_Level_1_Report.R` = list(target = "level_1_report", count = 26L),
    `_Level_1_Report_b.R` = list(target = "level_1_report_b", count = 28L),
    `_Longitudinal_Profile_Compare.R` = list(target = "compare_long_profile", count = 11L),
    `_XS_Compare_Plot_L1.R` = list(target = "xs_compare_plot_L1", count = 11L),
    `_XS_Metrics_Plot_L1.R` = list(target = "xs_metrics_plot_L1", count = 5L))

.level1_wrapper_inputs <- function(spec) {
    # Paths are opaque at this boundary. Dataset reads and the final backend
    # call are captured; real data/report rendering is qualified in fluvgeo.
    inputs <- as.list(paste0("legacy-", seq_len(spec$count)))
    if (spec$target == "xs_metrics_plot_L1") inputs[3:5] <- list(TRUE, 5, "feet")
    if (spec$target == "xs_compare_plot_L1") inputs[c(2, 11)] <- list(64, "all")
    if (spec$target == "compare_long_profile") inputs[[11]] <- "feet"
    inputs
}

test_that("all five R wrappers preserve old inputs and forward elevation settings", {
    withr::local_envvar(c(R_USER_CACHE_DIR = withr::local_tempdir()))
    local_mocked_bindings(i_am = function(...) NULL,
        here = function(...) file.path(.level1_toolbox_root, ...), .package = "here")
    for (file in names(.level1_wrappers)) {
        spec <- .level1_wrappers[[file]]
        env <- new.env(parent = globalenv())
        sys.source(file.path(.level1_toolbox_root, "report", file), env)
        env$source <- function(...) .level1_source_utils(env)
        old <- .level1_wrapper_inputs(spec)
        outputs <- list(unchanged = "output sentinel")
        received <- NULL
        read_count <- 0L
        capture <- function(...) { received <<- list(...); invisible(NULL) }
        bindings <- stats::setNames(list(capture), spec$target)
        bindings$fc2sf <- function(path, ...) {
            read_count <<- read_count + 1L
            data.frame(path = path, Z = 123.456)
        }
        exercise <- function(inputs) {
            do.call(testthat::with_mocked_bindings,
                c(list(code = quote(env$tool_exec(inputs, outputs))), bindings,
                  list(.package = "fluvgeo")))
        }
        for (settings in list(list(), list("m", "Local reference"), list("m", NULL),
                              list("ft", ""), list("m", "NONE"))) {
            expect_output(expect_message(result <- exercise(c(old, settings))))
            expect_identical(result, outputs, info = file)
            expected_unit <- if (length(settings)) settings[[1]] else "ft"
            expected_datum <- if (!length(settings)) "NAVD88" else
                if (is.null(settings[[2]]) || identical(settings[[2]], "NONE")) "" else settings[[2]]
            expect_identical(received$vert_units, expected_unit, info = file)
            expect_identical(received$vertical_datum, expected_datum, info = file)
            if (spec$target %in% c("level_1_report", "level_1_report_b"))
                expect_identical(unname(received[seq_along(old)]), old, info = file)
            if (spec$target == "compare_long_profile") {
                expect_identical(received$stream, old[[1]])
                expect_identical(received$profile_units, old[[11]])
                expect_identical(unname(vapply(received$flowline_pts_sf_list,
                    function(x) x$path, character(1))), unlist(old[2:5]))
                expect_identical(received$features_sf, data.frame(path = old[[10]], Z = 123.456))
            }
            if (spec$target == "xs_compare_plot_L1") {
                expect_identical(received$stream, old[[1]])
                expect_identical(received$xs_number, old[[2]])
                expect_identical(received$extent, old[[11]])
                expect_identical(unname(vapply(received$xs_pts_sf_list,
                    function(x) x$path, character(1))), unlist(old[3:6]))
            }
            if (spec$target == "xs_metrics_plot_L1") {
                expect_identical(received$xs_dims_sf, data.frame(path = old[[1]], Z = 123.456))
                expect_identical(received$features_sf, data.frame(path = old[[2]], Z = 123.456))
                expect_identical(received$label_xs, old[[3]])
                expect_identical(received$xs_label_freq, old[[4]])
                expect_identical(received$profile_units, old[[5]])
            }
            # Match every supplied argument against the real backend signature.
            target <- getExportedValue("fluvgeo", spec$target)
            call <- as.call(c(list(as.name("target")), received))
            expect_no_error(match.call(definition = target, call = call))
        }
        before <- read_count
        expect_error(exercise(c(old, list("yards", "Local"))), "Native elevation units")
        expect_identical(read_count, before, info = file)
        expect_error(exercise(c(old, list("m", NA_character_))), "Vertical datum")
        expect_identical(read_count, before, info = file)
    }
})
