# ArcGIS entry point retained for existing calls. Dependencies are deployed
# side-by-side by Install-QualifiedBundle.ps1, never into a live DLL library.
tool_exec <- function(in_params, out_params) {
    if (!requireNamespace("here", quietly = TRUE))
        stop("Install a qualified bundle with Install-QualifiedBundle.ps1, then use Start-FGArcGISPro.ps1.", call. = FALSE)
    here::i_am("install/Install_FG_R.R")
    source(here::here("install", "FG_utils.R"))
    reinstall <- in_params[[1]]
    install_fluvgeo_packages(force = isTRUE(reinstall))
    return(out_params)
}
