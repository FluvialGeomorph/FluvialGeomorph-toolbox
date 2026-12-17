# Qualified analyst runtime. No downloads, package upgrades or library writes.
fg_qualified_runtime <- function(required = FALSE) {
  root <- Sys.getenv("FG_ROLLOUT_BUNDLE", unset = "")
  if (!nzchar(root)) {
    if (required) stop("Start ArcGIS Pro with Start-FGArcGISPro.ps1 and a qualified bundle. Installation is developer-driven; this tool no longer upgrades the active R library.", call. = FALSE)
    return(invisible(NULL))
  }
  library <- normalizePath(file.path(root, "library"), mustWork = TRUE)
  .libPaths(c(library,.Library),include.site=FALSE)
  if (!requireNamespace("jsonlite", quietly = TRUE) || !requireNamespace("digest", quietly = TRUE))
    stop("The qualified runtime is incomplete. Restore the bundle outside ArcGIS Pro.", call. = FALSE)
  manifest <- jsonlite::fromJSON(file.path(root, "bundle.json"), simplifyVector = FALSE)
  if (!identical(manifest$r_version, as.character(getRversion())) || !identical(manifest$platform, R.version$platform))
    stop("ArcGIS R version/platform is incompatible. Required R ",manifest$r_version," (",manifest$platform,
         "); detected R ",as.character(getRversion())," (",R.version$platform,
         "). Ask the FG maintainer for a bundle matching your organization-approved R/Pro/Bridge combination. Do not install unapproved R to bypass this check.",call.=FALSE)
  d <- utils::packageDescription("fluvgeo")
  if (!identical(normalizePath(find.package("fluvgeo")), normalizePath(file.path(library, "fluvgeo"))) ||
      !identical(d$RemoteSha, manifest$config$packages$fluvgeo$sha))
    stop("ArcGIS loaded a different fluvgeo library/SHA. Restart with the qualified launcher.", call. = FALSE)
  for (name in c("RegionalCurve","fluvgeodata")) {
    p <- utils::packageDescription(name)
    if (!identical(normalizePath(find.package(name)),normalizePath(file.path(library,name))) ||
        !identical(p$RemoteSha,manifest$config$packages[[name]]$sha))
      stop("Qualified package/library SHA mismatch: ",name,call.=FALSE)
  }
  sha <- digest::digest(file = file.path(root, "renv.lock"), algo = "sha256", serialize = FALSE)
  if (!identical(sha, manifest$lock_sha256)) stop("The qualified dependency lock changed.", call. = FALSE)
  locked <- names(jsonlite::fromJSON(file.path(root,"renv.lock"),simplifyVector=FALSE)$Packages)
  if(!is.null(manifest$pandoc_version) &&
     (!rmarkdown::pandoc_available() || !identical(as.character(rmarkdown::pandoc_version()),manifest$pandoc_version)))
    stop("Pandoc differs from the qualified version. Set RSTUDIO_PANDOC to the tested installation before launching Pro.",call.=FALSE)
  # Pro/user startup may have preloaded packages before library selection.
  # Reject a mixed process rather than silently using an analyst's dependency.
  target <- normalizePath(library,winslash="/",mustWork=TRUE)
  base <- normalizePath(.Library,winslash="/",mustWork=TRUE)
  for(name in setdiff(loadedNamespaces(),"base")) {
    path <- normalizePath(getNamespaceInfo(asNamespace(name),"path"),winslash="/",mustWork=TRUE)
    from_bundle <- startsWith(tolower(path),paste0(tolower(target),"/"))
    from_base <- startsWith(tolower(path),paste0(tolower(base),"/")) &&
      !name %in% locked && isTRUE(utils::packageDescription(name)$Priority %in% c("base","recommended"))
    if(!from_bundle && !from_base)
      stop("Package was already loaded outside the qualified runtime: ",name,". Close Pro and restart with the launcher.",call.=FALSE)
  }
  receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
  if (nzchar(receipt)) {
    marker <- file.path(dirname(receipt), ".fg-case")
    if (!file.exists(marker)) stop("Harness receipt directory lacks its case marker.", call. = FALSE)
    x <- list(schema_version = 1L, case_id = readLines(marker, warn = FALSE)[[1]],
              bundle_id = manifest$bundle_id, backend_sha = d$RemoteSha,
              backend_version = d$Version, r_version = as.character(getRversion()),
              pandoc_version = manifest$pandoc_version,
              platform = R.version$platform, lock_sha256 = sha, library_verified = TRUE,
              arcgis_binding_loaded = isNamespaceLoaded("arcgisbinding"))
    if (isNamespaceLoaded("arcgisbinding")) {
      x$arcgis_binding_version <- as.character(utils::packageVersion("arcgisbinding"))
      expected <- manifest$config$arcgis_binding$version
      if (is.null(expected) || !identical(x$arcgis_binding_version,expected) ||
          !identical(normalizePath(find.package("arcgisbinding")),normalizePath(file.path(library,"arcgisbinding"))))
        stop("The running R-ArcGIS Bridge is outside the qualified dependency set.",call.=FALSE)
    }
    if (file.exists(receipt)) x <- utils::modifyList(jsonlite::fromJSON(receipt, simplifyVector = FALSE), x)
    jsonlite::write_json(x, receipt, auto_unbox = TRUE, pretty = TRUE, null = "null")
  }
  invisible(manifest)
}
fg_record_settings <- function(vert_units, vertical_datum) {
  receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
  if (!nzchar(receipt)) return(invisible(NULL))
  x <- jsonlite::fromJSON(receipt, simplifyVector = FALSE)
  x$vert_units <- vert_units; x$vertical_datum <- vertical_datum
  jsonlite::write_json(x, receipt, auto_unbox = TRUE, pretty = TRUE, null = "null")
  invisible(NULL)
}
fg_print_plot <- function(plot) {
  print(plot)
  receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
  if (!nzchar(receipt)) return(invisible(plot))
  fg_qualified_runtime(required = TRUE)
  if (!inherits(plot, "ggplot")) stop("Expected a real plot for licensed graph acceptance.", call. = FALSE)
  x <- jsonlite::fromJSON(receipt, simplifyVector = FALSE)
  x$ylabel <- plot$labels$y
  x$ranges <- list()
  x$series <- list()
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
  # Avoid ggsave's optional ragg auto-selection from a machine's system library.
  ggplot2::ggsave(image, plot = plot, width = 9, height = 7, dpi = 120,
                 device = grDevices::png, type = "cairo")
  fg_qualified_runtime(required=TRUE)
  x$image_sha256 <- digest::digest(file = image, algo = "sha256", serialize = FALSE)
  jsonlite::write_json(x, receipt, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA)
  invisible(plot)
}
