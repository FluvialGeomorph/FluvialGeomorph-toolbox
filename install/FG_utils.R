# Utility R functions for the ArcGIS FluvialGeomorph toolbox. 

# Declare location of script within the toolbox
here::i_am("install/FG_utils.R")
base::sys.source(here::here("install", "runtime-info.R"), envir = environment())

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
    invisible(lapply(need_pkgs, library, character.only = TRUE))
    record_test_runtime()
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
    pak::pkg_install(need_pkgs, lib = .libPaths()[[1L]], dependencies = NA,
                     upgrade = FALSE, ask = FALSE)
    invisible(lapply(need_pkgs, loadNamespace))
    invisible(TRUE)
}


#' @title Install FluvialGeomorph R packages
#' 
#' @description Installs the required R packages for the ArcGIS FluvialGeomorph
#'     toolbox. 
#' 
#' @export
#' @param force      logical; Force installation? Defaults to FALSE.
#' @param developer_tests logical; Include developer test data? Defaults to FALSE.
#'  
#' @return Installs the required ArcGIS FluvialGeomorph R packages. 
#' 
#' @details Uses the FG references shipped with this toolbox and standard R
#'     dependency installation. Does not upgrade unrelated packages or R itself.
#' 
install_fluvgeo_packages <- function(force = FALSE, developer_tests = FALSE) {
    refs <- new.env(parent = baseenv())
    sys.source(here::here("install", "package-refs.R"), refs)
    if (!isTRUE(developer_tests))
        refs$fg_package_refs <- refs$fg_package_refs[names(refs$fg_package_refs) != "fluvgeodata"]
    packages <- names(refs$fg_package_refs)
    binary <- identical(refs$fg_install_distribution, "windows-binary")
    if (!identical(refs$fg_install_distribution, "source") && !binary)
        stop("Unknown FG installation distribution.", call. = FALSE)
    if (binary) {
        if (.Platform$OS.type != "windows" || R.version$arch != "x86_64")
            stop("FG Windows binaries are for x86_64 ArcGIS Pro installations.", call. = FALSE)
        series <- paste(strsplit(as.character(getRversion()), ".", fixed = TRUE)[[1L]][1:2], collapse = ".")
        urls <- refs$fg_windows_binaries[[series]][packages]
        if (length(urls) != length(packages) || anyNA(urls) || any(!nzchar(urls)))
            stop("Missing FG Windows binary URLs for R ", series,
                 ". Ask the maintainer for the matching release; no source build was attempted.", call. = FALSE)
        refs$fg_package_refs <- setNames(paste0(packages, "=url::", unname(urls)), packages)
        # pak owns download/cache/install; exclude source on every solve, including
        # the solve performed internally by pkg_install. Environment beats options.
        old <- options(pkg.platforms = R.version$platform)
        previous <- Sys.getenv("PKG_PLATFORMS", unset = NA_character_)
        on.exit({options(old); if (is.na(previous)) Sys.unsetenv("PKG_PLATFORMS") else
            Sys.setenv(PKG_PLATFORMS = previous)}, add = TRUE)
        Sys.setenv(PKG_PLATFORMS = R.version$platform)
    }
    targets <- unname(refs$fg_package_refs)
    if (isTRUE(force)) targets <- paste0(targets, "?reinstall")
    targets <- c(targets, "here", "jsonlite", "digest", "rmarkdown", "knitr",
                 "raster", "tmap", "terrainr", "maptiles", "pander", "ggrepel", "kableExtra")
    message("Stage: joint FG dependency plan (required dependencies; ",
            if (binary) "Windows binaries only" else "prefer binaries", ")")
    plan <- pak::pkg_deps(targets, dependencies = NA, upgrade = FALSE)
    fg_check_plan(plan, refs$fg_package_refs)
    if (binary && any(is.na(plan$platform) | plan$platform == "source"))
        stop("A required Windows binary is unavailable. Ask the maintainer; no source build was attempted.", call. = FALSE)
    # pkg_deps reports source metadata before package downloads/builds. Even an
    # already installed fluvgeo may require a new compiled dependency.
    native <- plan$platform == "source" & plan$needscompilation %in% TRUE
    if ("lib_status" %in% names(plan))
        native <- native & (!plan$lib_status %in% c("current", "no-update") |
                            (isTRUE(force) & plan$package %in% packages))
    if (!binary && any(native, na.rm = TRUE)) fg_check_build_tools()
    message("Stage: pak package installation")
    pak::pkg_install(targets, lib = .libPaths()[[1L]], dependencies = NA,
                     upgrade = FALSE, ask = FALSE)
    message("Stage: installed FG package verification and loading")
    for (package in packages) {
        description <- utils::packageDescription(package)
        if (binary) {
            expected <- plan$version[plan$package == package]
            if (!is.list(description) || !identical(description$Package, package) ||
                !identical(description$Version, expected))
                stop("Installed ", package, " does not match the planned binary version.", call. = FALSE)
            if (package %in% loadedNamespaces() && as.character(getNamespaceVersion(package)) != expected)
                stop("Restart ArcGIS Pro to load the installed ", package, " version.", call. = FALSE)
            message(package, " ", description$Version, " (Windows binary)")
            next
        }
        ref <- sub(".*@", "", refs$fg_package_refs[[package]])
        if (!is.list(description) || !identical(tolower(description$RemoteUsername), "fluvialgeomorph") ||
            !identical(description$RemoteRepo, package) ||
            (grepl("^[a-f0-9]{40}$", ref) && !identical(description$RemoteSha, ref)) ||
            (!grepl("^[a-f0-9]{40}$", ref) && !identical(description$RemoteRef, ref)))
            stop("Installation did not select the requested ", package,
                 " revision. See Messages for errors; restart Pro before retrying.", call. = FALSE)
        message(package, " ", description$Version, " (", description$RemoteSha, ")")
    }
    load_packages(packages)
    message("Installation completed. Restart ArcGIS Pro before running reports.")
    invisible(TRUE)
}

fg_check_plan <- function(plan, refs) {
    if (any(plan$status != "OK")) {
        print(plan[plan$status != "OK", ])
        stop("Dependency plan contains unavailable/incompatible packages. See pak diagnostics.", call. = FALSE)
    }
    for (package in names(refs)) {
        selected <- plan[plan$package == package, , drop = FALSE]
        if (nrow(selected) != 1L ||
            !identical(sub("\\?.*$", "", selected$ref), unname(refs[[package]])))
            stop("Dependency solver did not preserve the requested ", package, " pin.", call. = FALSE)
    }
    invisible(TRUE)
}

fg_check_build_tools <- function() {
    message("Stage: source-build prerequisite (real compile probe)")
    install_needed_packages("pkgbuild")
    old <- options(buildtools.check = NULL, pkgbuild.has_compiler = NULL)
    on.exit(options(old), add = TRUE)
    if (!pkgbuild::has_build_tools(debug = TRUE))
        stop("Source packages require compatible, organization-approved Rtools. ",
             "See https://cran.r-project.org/bin/windows/Rtools/ . ",
             "No system software was installed. Restart Pro after approved setup and retry.", call. = FALSE)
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
    if (!rmarkdown::pandoc_available()) {
        candidates <- c(dirname(Sys.which("pandoc")),
            file.path(Sys.getenv("ProgramFiles"), c("RStudio/resources/app/bin/quarto/bin/tools",
                "Quarto/bin/tools", "RStudio/bin/quarto/bin", "RStudio/bin/pandoc")),
            file.path(Sys.getenv("LOCALAPPDATA"), c("Programs/RStudio/resources/app/bin/quarto/bin/tools",
                "Programs/Positron/resources/app/quarto/bin/tools")))
        candidates <- candidates[file.exists(file.path(candidates, "pandoc.exe"))]
        if (length(candidates)) {
            Sys.setenv(RSTUDIO_PANDOC = candidates[[1L]])
            rmarkdown::find_pandoc(cache = FALSE, dir = candidates[[1L]])
        }
    }
    if (rmarkdown::pandoc_available())
        message("Pandoc ", rmarkdown::pandoc_version(), ": ", rmarkdown::find_pandoc()$dir)
    else stop("Pandoc was not found. Install an organization-approved RStudio or Quarto with Pandoc, then retry.", call. = FALSE)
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
    record_test_runtime()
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
    vertical_datum <- trimws(vertical_datum)
    # ArcPy uses ""/None/# to request an optional parameter's default. A real
    # String keyword is needed to deliberately omit the reference in saved calls.
    if (toupper(vertical_datum) == "NONE") vertical_datum <- ""
    fg_record_settings(vert_units, vertical_datum)
    list(vert_units = vert_units, vertical_datum = vertical_datum)
}
