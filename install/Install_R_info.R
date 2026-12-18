#' @title R Install Info
#' 
#' @description Reports R installation information. 
#' 
#' @export
#' 
#' @return Reports R installation information. 
#'
tool_exec <- function(in_params, out_params) {
    # Allowlisted diagnostics only; environment variables can hold credentials.
    if (!requireNamespace("here", quietly = TRUE) || !requireNamespace("jsonlite", quietly = TRUE)) {
        print(list(r_version = as.character(getRversion()), r_home = R.home(),
                   library_paths = .libPaths()))
        if (!requireNamespace("arcgisbinding", quietly = TRUE))
            stop("Set up Esri's Bridge through Pro's R-ArcGIS Support controls first.", call. = FALSE)
        arcgisbinding::arc.check_product()
        message("Basic R/Bridge check completed. Run Install R Packages for full FG diagnostics.")
        return(out_params)
    }
    here::i_am("install/Install_R_info.R")
    env <- new.env(parent = globalenv())
    sys.source(here::here("install", "runtime-info.R"), env)
    session <- env$fg_session_info()
    print(session)
    # Additive derived output permits the verification tool to discover the
    # actual Pro-selected R and libraries without asking users to copy paths.
    if ("runtime_info" %in% names(out_params))
        out_params[["runtime_info"]] <- as.character(jsonlite::toJSON(session, auto_unbox = TRUE, null = "null"))
    else if (length(out_params) == 1L && is.null(names(out_params)))
        out_params[[1L]] <- as.character(jsonlite::toJSON(session, auto_unbox = TRUE, null = "null"))
    
    return(out_params)
}
