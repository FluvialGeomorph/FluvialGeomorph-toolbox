#' @title Level 3 Report
#' 
#' @description  Creates the FluvialGeomorph Level 3 report.
#'
#' @export
#' @param stream             character; The stream name. The stream name must
#'                           match a stream name in `ReachName` field in the
#'                           other parameters.
#' @param flowline_fc        character; The path to a `flowline` feature class.
#' @param xs_fc              character; The path to the cross section feature
#'                           class.
#' @param xs_dims_fc         character; The path to a "*_dims_L3" feature class.
#' @param xs_points_1        character; The path to a `xs_points` feature
#'                           class for the "base year".
#' @param xs_points_2        character; The path to a `xs_points` feature
#'                           class for the second time period.
#' @param xs_points_3        character; The path to a `xs_points` feature
#'                           class for the third time period.
#' @param xs_points_4        character; The path to a `xs_points` feature
#'                           class for the fourth time period.
#' @param survey_name_1      character: The name or date of the "base year"
#'                           survey.
#' @param survey_name_2      character: The name or date of the second survey.
#' @param survey_name_3      character: The name or date of the third survey.
#' @param survey_name_4      character: The name or date of the fourth survey.
#' @param dem                character; The path to the DEM raster.
#' @param banklines_fc       character: The path to the banklines feature class.
#' @param features_fc        character; The path to a `features` feature class.
#' @param bf_estimate        numeric; Detrended bankfull estimate (units:
#'                           detrended feet).
#' @param regions            character vector; Regions to calculate hydraulic
#'                           dimensions for. See the `RegionalCurve` package for
#'                           a list of regions.
#' @param label_xs           logical; Label cross sections?
#' @param show_xs_map        logical; Add the cross section maps to the report?
#' @param profile_units      character; The units of the longitudinal profile.
#'                           One of "kilometers", "meters", "miles", or "feet".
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
#' @param output_dir         character; The path to the folder in which to
#'                           write the report.
#' @param output_format      character; The file format of the report. One of
#'                           "html_document", "word_document", "pdf_document".
#'
#' @return Produces a FluvialGeomorph Level 2 Report in the `output_dir` in the
#' requested file format.
#'
# Capture a source location without here or other optional packages. Bridge
# hosts that do not retain source references can use the existing toolbox cwd.
.fg_report_source <- local({
    files <- unlist(lapply(sys.frames(), function(x) x$ofile), use.names = FALSE)
    files <- files[grepl("_Level_3_Report[.]R$", files)]
    if (length(files)) normalizePath(tail(files, 1L), winslash = "/", mustWork = FALSE) else ""
})

tool_exec <- function(in_params, out_params) {
    candidate <- if (exists(".fg_report_source") && nzchar(.fg_report_source)) dirname(dirname(.fg_report_source)) else getwd()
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
    here::i_am("report/_Level_3_Report.R")
    # Load utility R functions
    fg_utils <- here::here("install", "FG_utils.R")
    source(fg_utils)
    message("Sourced utility functions: ", fg_utils)
    # Load required libraries
    run$stage("Load report packages")
    load_packages(c("sf", "tmap","terra","maptiles","terrainr", 
                    "rmarkdown", "ggplot2", "tibble", "fluvgeo"))
    
    run$record("runtime_loaded", diagnostics$fg_report_runtime())

    # Ensure pandoc can be found
    message("Setting pandoc directory...")
    run$stage("Find Pandoc")
    set_pandoc()
    
    # gp tool parameters
    stream             <- in_params[[1]]
    flowline_fc        <- in_params[[2]]
    xs_fc              <- in_params[[3]]
    xs_dims_fc         <- in_params[[4]]
    xs_points_1        <- in_params[[5]]
    xs_points_2        <- in_params[[6]]
    xs_points_3        <- in_params[[7]]
    xs_points_4        <- in_params[[8]]
    survey_name_1      <- in_params[[9]]
    survey_name_2      <- in_params[[10]]
    survey_name_3      <- in_params[[11]]
    survey_name_4      <- in_params[[12]]
    dem                <- in_params[[13]]
    banklines_fc       <- in_params[[14]]
    features_fc        <- in_params[[15]]
    bf_estimate        <- in_params[[16]]
    regions            <- c(in_params[[17]], recursive = TRUE)
    label_xs           <- in_params[[18]]
    show_xs_map        <- in_params[[19]]
    profile_units      <- in_params[[20]]
    aerial             <- in_params[[21]]
    elevation          <- in_params[[22]]
    xs_label_freq      <- in_params[[23]]
    exaggeration       <- in_params[[24]]
    extent_factor      <- in_params[[25]]
    output_dir         <- in_params[[26]]
    output_format      <- in_params[[27]]
    
    run$stage("Record effective inputs and dataset headers")
    run$record("inputs", diagnostics$fg_report_inputs(in_params, tool = "Level3Report"))
    run$record("data_context", diagnostics$fg_report_data_context(in_params, tool = "Level3Report"))

    # Verify parameters
    ## Create list of parameters (named using the parameter names)
    param_list <- tibble::lst(stream, flowline_fc, xs_fc, xs_dims_fc,
                              xs_points_1, xs_points_2,
                              xs_points_3, xs_points_4,
                              survey_name_1, survey_name_2,
                              survey_name_3, survey_name_4,
                              dem, banklines_fc, features_fc, 
                              bf_estimate, regions, label_xs, 
                              show_xs_map, profile_units,
                              aerial, elevation, 
                              xs_label_freq, exaggeration, extent_factor,
                              output_dir, output_format)
    
    ## Get parameter verification table
    message("Compare input tool parameters")
    param_table <- compare_params(in_params, param_list)
    print(tibble::as_tibble(param_table), n = 27)
    
    # Render the report
    run$stage("Render Level 3 Report (fluvgeo)")
    fluvgeo::level_3_report(stream, flowline_fc, xs_fc, xs_dims_fc,
                            xs_points_1, xs_points_2,
                            xs_points_3, xs_points_4,
                            survey_name_1, survey_name_2,
                            survey_name_3, survey_name_4,
                            dem, banklines_fc, features_fc, 
                            bf_estimate, regions, label_xs, 
                            show_xs_map, profile_units,
                            aerial, elevation, 
                            xs_label_freq, exaggeration, extent_factor,
                            output_dir, output_format)
    
    run$stage("Check report output")
    stem <- paste0(gsub(" ", "_", stream, fixed = TRUE), "_",
                   gsub(".", "_", bf_estimate, fixed = TRUE), "_level_3_report")
    extension <- switch(output_format, word_document = ".docx", html_document = ".html", pdf_document = ".pdf", "")
    file <- file.path(output_dir, paste0(stem, extension))
    run$record("output", list(path = file, exists = file.exists(file),
        bytes = if (file.exists(file)) unname(file.info(file)$size) else NULL,
        note = "Existence is not proof of fresh output or scientific correctness"))
    return(out_params)
    }, tool = "Level3Report")
}
