# Utility R functions for the ArcGIS FluvialGeomorph toolbox. 

# Declare location of script within the toolbox
here::i_am("install/FG_utils.R")
.fg_bundle_root <- Sys.getenv("FG_ROLLOUT_BUNDLE", unset = "")
if (!nzchar(.fg_bundle_root) && file.exists(here::here("..","bundle.json")))
    stop("This bundled toolbox requires Start-FGArcGISPro.ps1. Close Pro and launch the selected bundle before opening the project.",call.=FALSE)
if (nzchar(.fg_bundle_root) && !identical(normalizePath(here::here()),
    normalizePath(file.path(.fg_bundle_root,"toolbox"),mustWork=TRUE)))
    stop("Toolbox source is outside the selected qualified bundle. Open that bundle's .atbx and restart Pro.",call.=FALSE)
rm(.fg_bundle_root)
base::sys.source(here::here("install", "qualified-library.R"), envir = environment())

#' @title Load needed packages
#' 
#' @description Loads specified packages. 
#' 
#' @export
#' @param need_pkgs      A character vector of package names.
#' 
#' @return Loads the requested packages.
#' 
load_packages <- function(need_pkgs) {
    missing <- need_pkgs[!vapply(need_pkgs, requireNamespace, logical(1), quietly = TRUE)]
    if (length(missing)) stop("Required runtime packages are missing: ", paste(missing, collapse = ", "),
                              ". Restore the qualified bundle outside ArcGIS Pro.", call. = FALSE)
    invisible(lapply(need_pkgs, library, character.only = TRUE))
    fg_qualified_runtime()
}


#' @title Install needed packages
#' 
#' @description Tests if packages are installed and if not installs them.
#' 
#' @export
#' @param need_pkgs      A character vector of package names.
#' 
#' @return Installs the requested packages.
#' 
install_needed_packages <- function(need_pkgs) {
    # Compatibility entry point: dependencies are supplied by the tested bundle.
    fg_qualified_runtime(required = TRUE)
    load_packages(need_pkgs)
}


#' @title Install FluvialGeomorph R packages
#' 
#' @description Installs the required R packages for the ArcGIS FluvialGeomorph
#'     toolbox. 
#' 
#' @export
#' @param force      logical; Force installation? Defaults to FALSE.
#'  
#' @return Installs the required ArcGIS FluvialGeomorph R packages. 
#' 
#' @details Validates the active qualified bundle. Dependency resolution and
#'     repair are performed in a new library by the local developer workflow.
#' 
install_fluvgeo_packages <- function(force = FALSE) {
    if (isTRUE(force)) stop("Repair by installing the qualified bundle into a NEW directory with Install-QualifiedBundle.ps1, then restart Pro. The active library is never overwritten.", call. = FALSE)
    fg_qualified_runtime(required = TRUE)
    message("Qualified runtime verified. No analyst dependencies were upgraded.")
    invisible(TRUE)
}


#' @title Set pandoc path
#' 
#' @export
#' 
#' @description Determine if \code{pandoc} is installed and set an R environment
#'     variable and tell rmarkdown. 
#' 
#' @details This function is needed to be able to use pandoc outside of an 
#'     RStudio session. It detects the pandoc installation path and sets the 
#'     R environment variable \code{RSTUDIO_PANDOC} to the installation path. 
#'     It also tells rmarkdown where to find pandoc. 
#' 
set_pandoc <- function() {
    if (rmarkdown::pandoc_available()) {
        # pandoc already available
        message(paste("Pandoc available: ", rmarkdown::pandoc_available()))
        message("pandoc version: ", rmarkdown::pandoc_version())
        message("Find pandoc: ",  rmarkdown::find_pandoc()$dir)
    } else if (!Sys.which("pandoc") == "") {
        # Check if pandoc location detectable by Sys.which
        # Set R environment variable
        Sys.setenv(RSTUDIO_PANDOC = dirname(Sys.which("pandoc")))
        # Tell rmarkdown directly
        rmarkdown::find_pandoc(dir = dirname(Sys.which("pandoc")))
        message("pandoc discovery method: Sys.which")
        message("Using pandoc: ", dirname(Sys.which("pandoc")))
        message("Find pandoc: ",  rmarkdown::find_pandoc()$dir)
    } else if (file.exists("C:/Program Files/RStudio/resources/app/bin/quarto/bin/tools/pandoc.exe")) {
        # Check if pandoc is installed by RStudio, current RStudio
        # Set R environment variable
        Sys.setenv(RSTUDIO_PANDOC  = "C:/Program Files/RStudio/resources/app/bin/quarto/bin/tools")
        # Tell rmarkdown directly
        rmarkdown::find_pandoc(dir = "C:/Program Files/RStudio/resources/app/bin/quarto/bin/tools")
        message("pandoc discovery method: RStudio Quarto")
        message("Using pandoc: C:/Program Files/RStudio/resources/app/bin/quarto/bin/tools" )
        message("Find pandoc: ",  rmarkdown::find_pandoc()$dir)
    } else if (file.exists("C:/Program Files/Quarto/bin/tools/pandoc.exe")) {
        # Check if pandoc is installed by Quarto, current quarto
        # Set R environment variable
        Sys.setenv(RSTUDIO_PANDOC  = "C:/Program Files/Quarto/bin/tools")
        # Tell rmarkdown directly
        rmarkdown::find_pandoc(dir = "C:/Program Files/Quarto/bin/tools")
        message("pandoc discovery method: Quarto")
        message("Using pandoc: C:/Program Files/Quarto/bin/tools" )
        message("Find pandoc: ",  rmarkdown::find_pandoc()$dir)
    } else if (file.exists("C:/Program Files/RStudio/bin/quarto/bin/pandoc.exe")) {
        # Check if pandoc is installed by RStudio, early RStudio Quarto
        # Set R environment variable
        Sys.setenv(RSTUDIO_PANDOC  = "C:/Program Files/RStudio/bin/quarto/bin")
        # Tell rmarkdown directly
        rmarkdown::find_pandoc(dir = "C:/Program Files/RStudio/bin/quarto/bin")
        message("pandoc discovery method: Early RStudio Quarto")
        message("Using pandoc: C:/Program Files/RStudio/bin/quarto/bin" )
        message("Find pandoc: ",  rmarkdown::find_pandoc()$dir)
    } else if (file.exists("C:/Program Files/RStudio/bin/pandoc/pandoc.exe")) {
        # Check if pandoc is installed by RStudio, pre quarto
        # Set R environment variable
        Sys.setenv(RSTUDIO_PANDOC  = "C:/Program Files/RStudio/bin/pandoc")
        # Tell rmarkdown directly
        rmarkdown::find_pandoc(dir = "C:/Program Files/RStudio/bin/pandoc")
        message("pandoc discovery method: RStudio Pre Quarto")
        message("Using pandoc: C:/Program Files/RStudio/bin/pandoc" )
        message("Find pandoc: ",  rmarkdown::find_pandoc()$dir)
    } else {
        message("pandoc installation not detected.")
    }
}


#' @title Parameter information
#' 
#' @description Calculates the characteristics of a parameter. 
#' 
#' @param param        character; The parameter.
#' @param param_name   character; The name of the parameter. 
#' 
#' @return A single-row data frame containing the characteristics of a parameter.
#' 
param_info <- function(param, param_name) {
    # Calculate param info fields
    type <- typeof(param)
    
    # Convert into a data frame
    param_row <- tibble(param_name, type)
}


#' @title Parameters information table
#' 
#' @description Calculates a table of parameter characteristics for a set of 
#' parameters. 
#' 
#' @param param_list   list; A list of named parameter values.
#' 
#' @return A data frame of parameters and their characteristics. 
#' 
param_table <- function(param_list) {
    # Get a list of parameter names
    param_names <- as.list(names(param_list))
    
    # Get info on each parameter
    param_info_table <- purrr::map2(.x = param_list, .f = param_info, 
                                    .y = param_names)
    
    # Combine all parameters into a single data frame
    info_table <- dplyr::bind_rows(param_info_table)
}


#' @title Compare tool parameters
#' 
#' @description Compares the parameters passed by ESRI to R. The table returned 
#' helps to troubleshoot data types conversion between ESRI and R. 
#' 
#' @param in_params    list; List of parameter values created by an ESRI 
#'                     script tool.
#' @param param_list   list; List of parameter values in R. List items should 
#'                     be named by the names of the parameters. 
#'                     
#' @return A data frame of parameters and their characteristics. 
#' 
compare_params <- function(in_params, param_list) {
    # Set parameter names for in_params
    param_names <- as.list(names(param_list))
    in_params <- setNames(in_params, param_names)
    
    # Get parameters from ESRI and rename fields
    params_esri <- param_table(in_params)
    params_esri <- dplyr::rename(params_esri, esri_type = type)
    
    # Get parameters in R and rename fields
    params_r <- param_table(param_list)
    params_r <- dplyr::rename(params_r, r_type = type)
    
    # Build a table to comapre the two
    param_table <- dplyr::left_join(params_esri, params_r,
                                    by = "param_name")
    # param_table <- merge(params_esri, params_r, 
    #                      by = "param_name")
}

# Read appended Level 1 presentation inputs without shifting existing tool
# parameters. An absent datum preserves the old toolbox default; a present
# NULL/blank datum deliberately omits the reference label.
level_1_elevation_settings <- function(in_params, legacy_count) {
    fg_qualified_runtime()
    read_setting <- function(name, offset, default) {
        if (name %in% names(in_params)) return(in_params[[name]])
        position <- legacy_count + offset
        if (length(in_params) < position) return(default)
        parameter_name <- names(in_params)[position]
        if (length(parameter_name) && !is.na(parameter_name) && nzchar(parameter_name))
            return(default)
        in_params[[position]]
    }
    vert_units <- read_setting("vert_units", 1L, "ft")
    if (is.null(vert_units) || identical(vert_units, "")) vert_units <- "ft"
    vertical_datum <- read_setting("vertical_datum", 2L, "NAVD88")
    if (is.null(vertical_datum)) vertical_datum <- ""
    if (!is.character(vert_units) || length(vert_units) != 1L ||
        is.na(vert_units) || !vert_units %in% c("ft", "m"))
        stop("Native elevation units must be 'ft' or 'm'.", call. = FALSE)
    if (!is.character(vertical_datum) || length(vertical_datum) != 1L ||
        is.na(vertical_datum))
        stop("Vertical datum must be a single string or blank.", call. = FALSE)
    fg_record_settings(vert_units, trimws(vertical_datum))
    list(vert_units = vert_units, vertical_datum = trimws(vertical_datum))
}
