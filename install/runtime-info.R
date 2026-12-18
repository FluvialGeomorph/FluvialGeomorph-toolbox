# Diagnostics and opt-in test capture. Ordinary tools do not change libraries
# or enforce a particular R, Pandoc or Bridge version.
fg_session_info <- function() {
    packages <- c("fluvgeo", "RegionalCurve", "fluvgeodata", "arcgisbinding")
    details <- setNames(lapply(packages, function(p) {
        path <- find.package(p, quiet = TRUE)
        if (!length(path)) return(list(status = "not installed"))
        d <- utils::packageDescription(p)
        list(version = d$Version, sha = d$RemoteSha, path = normalizePath(path, winslash = "/"))
    }), packages)
    list(r_version = as.character(getRversion()), r_home = normalizePath(R.home(), winslash = "/"),
         platform = R.version$platform, library_paths = as.list(.libPaths()), packages = details,
         arcgis_binding_loaded = isNamespaceLoaded("arcgisbinding"))
}
record_test_runtime <- function() {
    receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
    if (!nzchar(receipt)) return(invisible(NULL))
    marker <- file.path(dirname(receipt), ".fg-case")
    if (!file.exists(marker)) stop("Test receipt directory lacks its case marker.", call. = FALSE)
    x <- fg_session_info()
    x$case_id <- readLines(marker, warn = FALSE)[[1L]]
    x$pandoc_version <- if (requireNamespace("rmarkdown", quietly = TRUE) && rmarkdown::pandoc_available())
        as.character(rmarkdown::pandoc_version()) else NULL
    if (file.exists(receipt)) x <- utils::modifyList(jsonlite::fromJSON(receipt, simplifyVector = FALSE), x)
    jsonlite::write_json(x, receipt, auto_unbox = TRUE, pretty = TRUE, null = "null")
    invisible(x)
}
fg_record_settings <- function(vert_units, vertical_datum) {
    receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
    if (!nzchar(receipt)) return(invisible(NULL))
    record_test_runtime()
    x <- jsonlite::fromJSON(receipt, simplifyVector = FALSE)
    x$vert_units <- vert_units; x$vertical_datum <- vertical_datum
    jsonlite::write_json(x, receipt, auto_unbox = TRUE, pretty = TRUE, null = "null")
    invisible(NULL)
}
fg_print_plot <- function(plot) {
    receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
    if (!nzchar(receipt)) {
        print(plot)
        return(invisible(plot))
    }
    # Unattended Bridge workers must not open an interactive graphics device.
    # ggsave below renders the actual plot directly to the persistent PNG.
    message("Test capture: rendering graph directly to plot.png")
    record_test_runtime()
    if (!inherits(plot, "ggplot")) stop("Expected a real plot for graph acceptance.", call. = FALSE)
    x <- jsonlite::fromJSON(receipt, simplifyVector = FALSE)
    x$ylabel <- plot$labels$y; x$ranges <- list(); x$series <- list()
    for (field in intersect(c("Z", "DEM_Z"), names(plot$data))) {
        x$ranges[[field]] <- as.list(range(plot$data[[field]], na.rm = TRUE))
        x$series[[field]] <- as.list(plot$data[[field]])
    }
    if (all(c("metrics", "values") %in% names(plot$data))) {
        x$facets <- levels(plot$data$metrics)
        for (label in grep("Elevation", x$facets, value = TRUE)) {
            x$ranges[[label]] <- as.list(range(plot$data$values[plot$data$metrics == label], na.rm = TRUE))
            x$series[[label]] <- as.list(plot$data$values[plot$data$metrics == label])
        }
    }
    image <- file.path(dirname(receipt), "plot.png")
    ggplot2::ggsave(image, plot = plot, width = 9, height = 7, dpi = 120,
                   device = grDevices::png, type = "cairo")
    x$image_sha256 <- digest::digest(file = image, algo = "sha256", serialize = FALSE)
    jsonlite::write_json(x, receipt, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA)
    message("Test capture: graph and runtime receipt saved")
    invisible(plot)
}
