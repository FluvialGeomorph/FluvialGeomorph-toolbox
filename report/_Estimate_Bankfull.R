#' @title Estimate Bankfull Report
#' 
#' @description Produces the FluvialGeomorph Bankfull Estimate report.
#' 
#' @export
#' @param stream              character; The stream name. The stream name must
#'                            match a stream name in `ReachName` field in the
#'                            other parameters.
#' @param flowline_fc         character; The path to the `flowline` feature
#'                            class.
#' @param xs_dims_fc          character; The path to the 
#'                            `riffle_channel_dims_L2` feature class. 
#'                            This is for the "base year" survey.
#' @param xs_points_ch_1      character; The path to the `riffle_channel_points`
#'                            feature class for the "base year".
#' @param xs_points_ch_2      character; The path to the `riffle_channel_points`
#'                            feature class for the second time period.
#' @param xs_points_ch_3      character; The path to the `riffle_channel_points`
#'                            feature class for the third time period.
#' @param xs_points_ch_4      character; The path to the `riffle_channel_points`
#'                            feature class for the fourth time period.
#' @param xs_points_fp_1      character; The path to the 
#'                            `riffle_floodplain_points` feature class for 
#'                            the "base year".
#' @param xs_points_fp_2      character; The path to the 
#'                            `riffle_floodplain_points` feature class for the 
#'                            second time period.
#' @param xs_points_fp_3      character; The path to the 
#'                            `riffle_floodplain_points` feature class for the 
#'                            third time period.
#' @param xs_points_fp_4      character; The path to the 
#'                            `riffle_floodplain_points` feature class for the 
#'                            fourth time period.
#' @param survey_name_1       character: The name or date of the "base year"
#'                            survey.
#' @param survey_name_2       character: The name or date of the second survey.
#' @param survey_name_3       character: The name or date of the third survey.
#' @param survey_name_4       character: The name or date of the fourth survey.
#' @param features_fc         character; The path to a `features` feature class.
#' @param dem                 character; The path to the DEM raster.
#' @param show_xs_map         logical; Add the cross section maps to the report?
#' @param regions             character; The regions that a dimension will be
#'                            calculated for. See the regional_curves$region
#'                            field for a complete list.
#' @param from_elevation      numeric; The detrended elevation (in feet) to 
#'                            begin calculating Goodness of Fit (GOF) measures.
#' @param to_elevation        numeric; The detrended elevation (in feet) to end
#'                            calculating Goodness of Fit (GOF) measures.
#' @param by_elevation        numeric; The detrended elevation (in feet) to 
#'                            step by for calculating Goodness of Fit (GOF) 
#'                            measures.
#' @param bf_estimate         numeric; The detrended bankfull elevation (in
#'                            feet) that is used to calculate hydraulic
#'                            geometry.
#' @param stat                character; The statistic to graph "RMSE", "MAE"
#'                            (the default).
#' @param label_xs            logical; Label cross sections?
#' @param profile_units       character; The units of the longitudinal profile.
#'                            One of "kilometers", "meters", "miles", or "feet"
#' @param aerial              logical; Display an overview map with an aerial
#'                            photo background?
#' @param elevation           logical; Display an overview map with an elevation
#'                            background?
#' @param xs_label_freq       numeric; An integer indicating the frequency of
#'                            cross section labels.
#' @param exaggeration        numeric; The degree of terrain exaggeration.
#' @param extent_factor       numeric; The amount the extent is expanded around
#'                            the cross section feature class. Values greater
#'                            than one zoom out, values less than one zoom in.
#' @param output_dir          character; The output directory for the report.
#' @param output_format       character; The output format of the report. One
#'                            of "html_document", "word_document",
#'                            "pdf_document".
#'
#' @return A report written to the file system in the output format requested.
#'
# Capture a source location without here or other optional packages. Bridge
# hosts that do not retain source references can use the existing toolbox cwd.
.fg_report_source <- local({
    files <- unlist(lapply(sys.frames(), function(x) x$ofile), use.names = FALSE)
    files <- files[grepl("_Estimate_Bankfull[.]R$", files)]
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
    here::i_am("report/_Estimate_Bankfull.R")
    # Load utility R functions
    fg_utils <- here::here("install", "FG_utils.R")
    source(fg_utils)
    message("Sourced utility functions: ", fg_utils)
    # Load required libraries
    run$stage("Load report packages")
    load_packages(c("tibble", "purrr", "rmarkdown", 
                    "sf", "raster", "tmap", 
                    "ggplot2", "maptiles","terrainr","terra", "fluvgeo"))
    
    run$record("runtime_loaded", diagnostics$fg_report_runtime())

    # Ensure pandoc can be found
    message("Setting pandoc directory...")
    run$stage("Find Pandoc")
    set_pandoc()
    
    # gp tool parameters
    stream              <- in_params[[1]]
    flowline_fc         <- in_params[[2]]
    xs_dims_fc          <- in_params[[3]]
    xs_points_ch_1      <- in_params[[4]]
    xs_points_ch_2      <- in_params[[5]]
    xs_points_ch_3      <- in_params[[6]]
    xs_points_ch_4      <- in_params[[7]]
    xs_points_fp_1      <- in_params[[8]]
    xs_points_fp_2      <- in_params[[9]]
    xs_points_fp_3      <- in_params[[10]]
    xs_points_fp_4      <- in_params[[11]]
    survey_name_1       <- in_params[[12]]
    survey_name_2       <- in_params[[13]]
    survey_name_3       <- in_params[[14]]
    survey_name_4       <- in_params[[15]]
    features_fc         <- in_params[[16]]
    dem                 <- in_params[[17]]
    show_xs_map         <- in_params[[18]]
    regions             <- c(in_params[[19]], recursive = TRUE)
    from_elevation      <- in_params[[20]]
    to_elevation        <- in_params[[21]]
    by_elevation        <- in_params[[22]]
    bf_estimate         <- in_params[[23]]
    stat                <- in_params[[24]]
    label_xs            <- in_params[[25]]
    profile_units       <- in_params[[26]]
    aerial              <- in_params[[27]]
    elevation           <- in_params[[28]]
    xs_label_freq       <- in_params[[29]]
    exaggeration        <- in_params[[30]]
    extent_factor       <- in_params[[31]]
    output_dir          <- in_params[[32]]
    output_format       <- in_params[[33]]
    
    run$stage("Record effective inputs and dataset headers")
    run$record("inputs", diagnostics$fg_report_inputs(in_params, tool = "EstimateBankfull"))
    run$record("data_context", diagnostics$fg_report_data_context(in_params, tool = "EstimateBankfull"))

    # Verify parameters
    ## Create list of parameters (named using the parameter names)
    param_list <- tibble::lst(stream, flowline_fc, xs_dims_fc,
                              xs_points_ch_1, xs_points_ch_2,
                              xs_points_ch_3, xs_points_ch_4,
                              xs_points_fp_1, xs_points_fp_2,
                              xs_points_fp_3, xs_points_fp_4,
                              survey_name_1, survey_name_2,
                              survey_name_3, survey_name_4,
                              features_fc, dem, show_xs_map, regions, 
                              from_elevation, to_elevation, by_elevation, 
                              bf_estimate, stat, label_xs, profile_units,
                              aerial, elevation, xs_label_freq,
                              exaggeration, extent_factor,
                              output_dir, output_format)
    
    ## Get parameter verification table
    message("Compare input tool parameters")
    param_table <- compare_params(in_params, param_list)
    print(tibble::as_tibble(param_table), n = 33)
    
    # Bankfull elevations to examine for sensitivity analysis
    bankfull_elevations <- seq(from = from_elevation,
                               to = to_elevation,
                               by = by_elevation)
    
    # Call the estimate_bankfull function to create the report
    run$stage("Render Estimate Bankfull (fluvgeo)")
    fluvgeo::estimate_bankfull(stream, flowline_fc, xs_dims_fc,
                               xs_points_ch_1, xs_points_ch_2,
                               xs_points_ch_3, xs_points_ch_4,
                               xs_points_fp_1, xs_points_fp_2,
                               xs_points_fp_3, xs_points_fp_4,
                               survey_name_1, survey_name_2,
                               survey_name_3, survey_name_4,
                               features_fc, dem, show_xs_map, regions, 
                               bankfull_elevations, 
                               bf_estimate, stat, label_xs, profile_units,
                               aerial, elevation, xs_label_freq,
                               exaggeration, extent_factor,
                               output_dir, output_format)
    
    run$stage("Check report output")
    stem <- paste0(gsub(" ", "_", stream, fixed = TRUE), "_",
                   gsub(".", "_", bf_estimate, fixed = TRUE), "_bankfull_estimate")
    extension <- switch(output_format, word_document = ".docx", html_document = ".html", pdf_document = ".pdf", "")
    file <- file.path(output_dir, paste0(stem, extension))
    run$record("output", list(path = file, exists = file.exists(file),
        bytes = if (file.exists(file)) unname(file.info(file)$size) else NULL,
        note = "Existence is not proof of fresh output or scientific correctness"))
    return(out_params)
    }, tool = "EstimateBankfull")
}
