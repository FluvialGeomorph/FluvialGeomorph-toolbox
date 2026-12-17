# Developer-only dependency resolution. Analyst deployment copies the verified
# Windows library payload rather than resolving dependencies again.
fg_prepare_environment <- function(root, output, config, lockfile = NULL, seed_installed = FALSE) {
  fg_assert(requireNamespace("renv", quietly = TRUE), "Install the developer prerequisite renv first.")
  for(p in c("jsonlite","digest")) fg_assert(requireNamespace(p,quietly=TRUE),paste("Missing developer prerequisite:",p))
  developer_libraries <- .libPaths()
  project <- file.path(output, "renv-project")
  dir.create(project)
  library <- file.path(output, "bundle", "library")
  dir.create(library, recursive = TRUE)
  Sys.setenv(RENV_CONFIG_CACHE_SYMLINKS = "FALSE", RENV_CONFIG_AUTOLOADER_ENABLED = "FALSE",
             RENV_CONFIG_INSTALL_REMOTES = "FALSE", RENV_CONFIG_INSTALL_SHORTCUTS = "FALSE",
             RENV_CONFIG_INSTALL_JOBS = "1")
  repositories <- c(CRAN = config$cran)
  if (!is.null(config$arcgis_binding)) {
    fg_assert(grepl("^[0-9]+([.][0-9]+)+$", config$arcgis_binding$version), "Pin the R-ArcGIS Bridge version supported by the selected Pro runtime.")
    fg_assert(identical(config$arcgis_binding$repository,"https://r.esri.com"), "Use the Esri R-Bridge package repository.")
    repositories <- c(repositories, Esri = config$arcgis_binding$repository)
  }
  options(repos = repositories)
  # Activate renv's base/recommended-only system sandbox. A workstation may
  # have third-party packages inside R_HOME/library; they must not satisfy the
  # restore implicitly and leave an incomplete portable library behind.
  renv::load(project=project,quiet=TRUE)
  if (is.null(lockfile)) {
    staging <- file.path(output, "resolved-library")
    dir.create(staging)
    if (seed_installed) {
      roots <- c("here","testthat","callr","jsonlite","digest","xml2","withr","rmarkdown","knitr","raster","tmap","terrainr","maptiles","pander")
      for (p in config$packages) {
        description <- tempfile(fileext=".dcf")
        utils::download.file(paste0("https://raw.githubusercontent.com/",p$repo,"/",p$sha,"/DESCRIPTION"),description,quiet=TRUE,mode="wb")
        d <- read.dcf(description);unlink(description)
        fields <- intersect(c("Depends","Imports","LinkingTo"),colnames(d))
        roots <- c(roots,trimws(unlist(strsplit(gsub("\\([^)]*\\)","",paste(d[1,fields],collapse=",")),","))))
      }
      ip <- utils::installed.packages(lib.loc=developer_libraries)
      deps <- tools::package_dependencies(unique(roots),db=ip,which=c("Depends","Imports","LinkingTo"),recursive=TRUE)
      seeds <- intersect(unique(c(roots,unlist(deps))),rownames(ip))
      seeds <- setdiff(seeds,c(names(config$packages),rownames(ip)[!is.na(ip[,"Priority"])]))
      renv::hydrate(packages=seeds,library=staging,project=project,sources=developer_libraries,prompt=FALSE)
    }
    refs <- vapply(config$packages, function(p) paste0(p$repo, "@", p$sha), character(1))
    renv::install(unname(refs), library = staging, project = project, prompt = FALSE,
                  dependencies = c("Depends", "Imports", "LinkingTo"), transactional = TRUE)
    # Report and qualification dependencies that are legitimately optional in
    # the backend package are explicit in the deployment environment.
    renv::install(c("here", "testthat", "callr", "jsonlite", "digest", "xml2", "withr",
                    "rmarkdown", "knitr", "raster", "tmap", "terrainr", "maptiles", "pander"),
                  library = staging, project = project, prompt = FALSE,
                  dependencies = c("Depends", "Imports", "LinkingTo"), transactional = TRUE)
    if (!is.null(config$arcgis_binding)) {
      fg_assert(grepl("^[0-9]+([.][0-9]+)+$", config$arcgis_binding$version), "Pin the R-ArcGIS Bridge version supported by the selected Pro runtime.")
      fg_assert(identical(config$arcgis_binding$repository,"https://r.esri.com"), "Use the Esri R-Bridge package repository.")
      renv::install(paste0("arcgisbinding@",config$arcgis_binding$version),library=staging,project=project,
                    repos=c(Esri=config$arcgis_binding$repository),prompt=FALSE,transactional=TRUE)
    }
    # fluvgeo's unpinned DESCRIPTION Remotes can supersede a sibling ref during
    # dependency resolution. Apply all three explicit pins LAST, independently,
    # without re-resolving their dependencies, then verify the actual metadata.
    for(name in c("RegionalCurve","fluvgeodata","fluvgeo")) {
      renv::install(refs[[name]],library=staging,project=project,prompt=FALSE,
                    dependencies=FALSE,rebuild=name,transactional=TRUE)
      installed <- utils::packageDescription(name,lib.loc=staging)
      fg_assert(identical(installed$RemoteSha,config$packages[[name]]$sha),paste("Pinned installation resolved a different SHA:",name))
    }
    lockfile <- file.path(output, "resolved.lock")
    # Explicit package inventory matters: renv 1.2.x type="all" enumerates
    # active .libPaths(), even when a different snapshot library is supplied.
    renv::snapshot(project = project, library = c(staging,.Library), lockfile = lockfile,
                   packages = rownames(utils::installed.packages(lib.loc=staging)), prompt = FALSE)
  }
  lock <- fg_json(lockfile)
  fg_assert(identical(lock$R$Version, as.character(getRversion())), "Dependency lock R version differs from the selected runtime.")
  for (name in names(config$packages))
    fg_assert(identical(lock$Packages[[name]]$RemoteSha, config$packages[[name]]$sha), paste("Lock does not pin candidate:", name))
  if (!is.null(config$arcgis_binding))
    fg_assert(identical(lock$Packages$arcgisbinding$Version,config$arcgis_binding$version), "Lock does not pin the selected R-ArcGIS Bridge.")
  # A second, initially empty library is restored: successful resolution alone
  # is not accepted as evidence of lockfile reproducibility.
  renv::restore(project = project, library = library, lockfile = lockfile,
                prompt = FALSE, clean = TRUE, transactional = TRUE)
  installed <- utils::installed.packages(lib.loc=library,fields="RemoteSha")
  # renv can intentionally use the R installation's recommended packages.
  # Include any locked ones as real payloads too, for complete verification.
  for(name in setdiff(names(lock$Packages),rownames(installed))) {
    d <- utils::packageDescription(name,lib.loc=.Library)
    fg_assert(isTRUE(d$Priority %in% c("base","recommended")) && identical(d$Version,lock$Packages[[name]]$Version),
              paste("Restore omitted a locked package:",name))
    fg_assert(file.copy(find.package(name,lib.loc=.Library),library,recursive=TRUE),paste("Cannot include locked R package:",name))
  }
  installed <- utils::installed.packages(lib.loc=library,fields="RemoteSha")
  for(name in names(lock$Packages)) {
    fg_assert(name %in% rownames(installed),paste("Restore omitted a locked package:",name))
    fg_assert(identical(installed[name,"Version"],lock$Packages[[name]]$Version),paste("Restored dependency version differs:",name))
    if(!is.null(lock$Packages[[name]]$RemoteSha))
      fg_assert(identical(installed[name,"RemoteSha"],lock$Packages[[name]]$RemoteSha),paste("Restored dependency SHA differs:",name))
  }
  file.copy(lockfile, file.path(output, "bundle", "renv.lock"))
  runtime <- fg_runtime(library, config)
  fg_write_json(fg_inventory(library), file.path(output, "bundle", "packages.json"))
  list(runtime = runtime, library = library)
}
fg_package_bundle <- function(root, output, config, identity) {
  bundle <- file.path(output, "bundle")
  dest <- file.path(bundle, "toolbox")
  dir.create(dest)
  files <- list.files(root,recursive=TRUE,all.files=TRUE,no..=TRUE)
  files <- files[file.exists(file.path(root, files)) & !dir.exists(file.path(root, files))]
  for (file in files) {
    dir.create(dirname(file.path(dest, file)), recursive = TRUE, showWarnings = FALSE)
    fg_assert(file.copy(file.path(root, file), file.path(dest, file)), paste("Cannot package:", file))
  }
  fg_write_json(config, file.path(bundle, "candidate.json"))
  payloads <- fg_payloads(bundle)
  m <- list(schema_version = 1L, identity = identity, config = config,
            lock_sha256 = fg_sha(file.path(bundle, "renv.lock")),
            r_version = as.character(getRversion()), platform = R.version$platform,
            pandoc_version = as.character(rmarkdown::pandoc_version()),
            payloads = lapply(names(payloads), function(p) list(path = p, sha256 = payloads[[p]])))
  m$bundle_id <- fg_bundle_id(m)
  fg_write_json(m, file.path(bundle, "bundle.json"))
  fg_validate_payloads(bundle)
}
