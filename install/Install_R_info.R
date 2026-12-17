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
    print(list(R = as.character(getRversion()), platform = R.version$platform,
               packages = lapply(c("fluvgeo", "RegionalCurve", "fluvgeodata", "arcgisbinding"),
                 function(p) if (requireNamespace(p, quietly = TRUE))
                   list(package = p, version = as.character(utils::packageVersion(p)),
                        sha = utils::packageDescription(p)$RemoteSha)
                 else list(package = p, status = "not installed"))))
    
    return(out_params)
}
