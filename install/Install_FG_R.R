# Existing ArcGIS tool name and Boolean reinstall parameter are preserved.
tool_exec <- function(in_params, out_params) {
    repos <- getOption("repos")
    if (is.null(repos) || !"CRAN" %in% names(repos) || identical(repos[["CRAN"]], "@CRAN@"))
        repos["CRAN"] <- "https://cloud.r-project.org"
    if (!any(grepl("r-arcgis.r-universe.dev", repos, fixed = TRUE)))
        repos <- c(EsriArcGIS = "https://r-arcgis.r-universe.dev", repos)
    options(repos = repos)
    # R supplies the version-appropriate default user path. Create it for this
    # noninteractive tool; all package installation remains R/remotes' job.
    user_library <- Sys.getenv("R_LIBS_USER")
    dir.create(user_library, recursive = TRUE, showWarnings = FALSE)
    .libPaths(c(user_library, .libPaths()))
    message("Using R ", getRversion(), "; default package library: ", .libPaths()[[1L]])
    if (!requireNamespace("here", quietly = TRUE))
        utils::install.packages("here", dependencies = NA)
    if (!requireNamespace("here", quietly = TRUE)) stop("Could not install here. See Messages for the download/install error.", call. = FALSE)
    here::i_am("install/Install_FG_R.R")
    source(here::here("install", "FG_utils.R"))
    reinstall <- length(in_params) > 0L && isTRUE(in_params[[1L]])
    developer_tests <- length(in_params) > 1L && isTRUE(in_params[[2L]])
    install_fluvgeo_packages(force = reinstall, developer_tests = developer_tests)
    return(out_params)
}
