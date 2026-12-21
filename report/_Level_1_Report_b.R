#' @title Level 1 Report
#' 
#' @description  Creates a FluvialGeomorph level 1 report.
#'
#' @export
#'
#' @param stream             character; The stream name. The stream name must
#'                           match a stream name in `ReachName` field in the
#'                           other parameters.
#' @param flowline_fc        character; The path to a `flowline` feature class.
#' @param xs_dimensions_fc   character; The path to a Level 1 cross section 
#'                           dimensions feature class.
#' @param flowline_points_1  character; The path to a `flowline_points` feature
#'                           class for the first time period.
#' @param flowline_points_2  character; The path to a `flowline_points` feature
#'                           class for the second time period.
#' @param flowline_points_3  character; The path to a `flowline_points` feature
#'                           class for the third time period.
#' @param flowline_points_4  character; The path to a `flowline_points` feature
#'                           class for the fourth time period.
#' @param xs_points_1        character; The path to a `xs_points` feature
#'                           class for the first time period.
#' @param xs_points_2        character; The path to a `xs_points` feature
#'                           class for the second time period.
#' @param xs_points_3        character; The path to a `xs_points` feature
#'                           class for the third time period.
#' @param xs_points_4        character; The path to a `xs_points` feature
#'                           class for the fourth time period.
#' @param survey_name_1      character: The name or date of the first survey.
#' @param survey_name_2      character: The name or date of the second survey.
#' @param survey_name_3      character: The name or date of the third survey.
#' @param survey_name_4      character: The name or date of the fourth survey.
#' @param features_fc        character; The path to a `features` feature class.
#' @param channel_fc         character; The path to the `channel` polygon
#'                           feature class.
#' @param floodplain_fc      character; The path to the `floodplain` polygon
#'                           feature class.
#' @param dem                character; The path to the DEM raster.
#' @param show_xs_map        logical; Add the cross section maps to the report?
#' @param profile_units      character; The units to be used for the x-axis of
#'                           the longitudinal profile graphs. One of "feet",
#'                           "miles", "meters", "kilometers".
#' @param aerial             logical; Display an overview map with an aerial
#'                           photo background?
#' @param elevation          logical; Display an overview map with an elevation
#'                           background?
#' @param xs_label_freq      numeric; An integer indicating the frequency of
#'                           cross section labels.
#' @param exaggeration       numeric; The degree of terrain exaggeration.
#' @param extent_factor      numeric; The amount the extent is expanded around
#'                           the cross section feature class. Values greater
#'                           than one zoom out, values less than one zoom in.
#' @param output_dir         character; The path to the folder in which to write
#'                           the report.
#' @param output_format      character; The file format of the report. One of
#'                           "html_document", "word_document", "pdf_document".
#' @param vert_units         Native elevation units: "ft" (default) or "m".
#' @param vertical_datum     Elevation reference label; defaults to "NAVD88".
#'                           Supply blank to omit. No datum transformation.
#'
#' @return Produces a FluvialGeomorph Level 1 Report in the `output_dir` in the
#' requested file format.
#'
# Capture a source location without here or other optional packages. Bridge
# hosts that do not retain source references can use the existing toolbox cwd.
.fg_l1_source <- local({
    files <- unlist(lapply(sys.frames(), function(x) x$ofile), use.names = FALSE)
    files <- files[grepl("_Level_1_Report_b[.]R$", files)]
    if (length(files)) normalizePath(tail(files, 1L), winslash = "/", mustWork = FALSE) else ""
})

tool_exec <- function(in_params, out_params) {
    candidate <- if (exists(".fg_l1_source") && nzchar(.fg_l1_source)) dirname(dirname(.fg_l1_source)) else getwd()
    while (!file.exists(file.path(candidate, "report", "diagnostics.R"))) {
        parent <- dirname(candidate)
        if (identical(parent, candidate))
            stop("Cannot locate report/diagnostics.R. Keep the toolbox and report directory together. See https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/blob/main/.github/SUPPORT.md", call. = FALSE)
        candidate <- parent
    }
    diagnostics <- new.env(parent = baseenv())
    sys.source(file.path(candidate, "report", "diagnostics.R"), diagnostics)
    diagnostics$fg_report_run(candidate, in_params, function(run) {
    run$stage("Load toolbox utilities")
    # Declare location of script within the toolbox
    here::i_am("report/_Level_1_Report_b.R")
    # Load utility R functions
    fg_utils <- here::here("install", "FG_utils.R")
    source(fg_utils)
    message("Sourced utility functions: ", fg_utils)
    # Load required libraries
    run$stage("Load report packages")
    load_packages(c("purrr", "sf", "raster", "tmap", 
                    "ggplot2", "tibble", "terrainr", "terra", "maptiles", 
                    "fluvgeo"))
    run$record("runtime_loaded", diagnostics$fg_report_runtime())
    message("Loaded fluvgeo: ", getNamespaceVersion("fluvgeo"),
            "; installed: ", utils::packageVersion("fluvgeo"))
    
    # Ensure pandoc can be found
    message("Setting pandoc directory...")
    run$stage("Find Pandoc")
    set_pandoc()

    # gp tool parameters
    stream             <- in_params[[1]]
    flowline_fc        <- in_params[[2]]
    xs_dimensions_fc   <- in_params[[3]]
    flowline_points_1  <- in_params[[4]]
    flowline_points_2  <- in_params[[5]]
    flowline_points_3  <- in_params[[6]]
    flowline_points_4  <- in_params[[7]]
    xs_points_1        <- in_params[[8]]
    xs_points_2        <- in_params[[9]]
    xs_points_3        <- in_params[[10]]
    xs_points_4        <- in_params[[11]]
    survey_name_1      <- in_params[[12]]
    survey_name_2      <- in_params[[13]]
    survey_name_3      <- in_params[[14]]
    survey_name_4      <- in_params[[15]]
    features_fc        <- in_params[[16]]
    channel_fc         <- in_params[[17]]
    floodplain_fc      <- in_params[[18]]
    dem                <- in_params[[19]]
    show_xs_map        <- in_params[[20]]
    profile_units      <- in_params[[21]]
    aerial             <- in_params[[22]]
    elevation          <- in_params[[23]]
    xs_label_freq      <- in_params[[24]]
    exaggeration       <- in_params[[25]]
    extent_factor      <- in_params[[26]]
    output_dir         <- in_params[[27]]
    output_format      <- in_params[[28]]
    elevation_settings <- level_1_elevation_settings(in_params, 28L)
    run$stage("Record effective inputs and dataset headers")
    run$record("inputs", diagnostics$fg_report_inputs(in_params, elevation_settings))
    run$record("data_context", diagnostics$fg_report_data_context(in_params))
    
    # Verify parameters
    ## Create list of parameters (named using the parameter names)
    param_list <- tibble::lst(stream, flowline_fc, xs_dimensions_fc,
                              flowline_points_1, flowline_points_2,
                              flowline_points_3, flowline_points_4,
                              xs_points_1, xs_points_2, 
                              xs_points_3, xs_points_4,
                              survey_name_1, survey_name_2,
                              survey_name_3, survey_name_4,
                              features_fc, channel_fc, floodplain_fc,
                              dem, show_xs_map, profile_units,
                              aerial, elevation,
                              xs_label_freq, exaggeration,
                              extent_factor,
                              output_dir, output_format)
    
    ## Get parameter verification table
    message("Compare input tool parameters")
    param_table <- compare_params(in_params[seq_along(param_list)], param_list)
    print(tibble::as_tibble(param_table), n = 24)
    
    # Render the report
    run$stage("Render Level 1 Report (fluvgeo)")
    fluvgeo::level_1_report_b(stream, flowline_fc, xs_dimensions_fc,
                             flowline_points_1, flowline_points_2,
                             flowline_points_3, flowline_points_4,
                             xs_points_1, xs_points_2, xs_points_3, xs_points_4,
                             survey_name_1, survey_name_2,
                             survey_name_3, survey_name_4,
                             features_fc, channel_fc, floodplain_fc,
                             dem, show_xs_map, profile_units,
                             aerial, elevation,
                             xs_label_freq, exaggeration,
                             extent_factor,
                             output_dir, output_format,
                             vert_units = elevation_settings$vert_units,
                             vertical_datum = elevation_settings$vertical_datum)
    
    run$stage("Check report output")
    # Do not claim an old file was produced by this invocation. The backend's
    # returned value/API is unchanged; inspect the requested output directory.
    stem <- paste0(gsub(" ", "_", stream, fixed = TRUE), "_level_1_report_b")
    extension <- switch(output_format, word_document = ".docx", html_document = ".html", pdf_document = ".pdf", "")
    file <- file.path(output_dir, paste0(stem, extension))
    run$record("output", list(path = file, exists = file.exists(file),
        bytes = if (file.exists(file)) unname(file.info(file)$size) else NULL,
        note = "Existence is not proof of fresh output or scientific correctness"))
    record_test_runtime()
    return(out_params)
    })
}
