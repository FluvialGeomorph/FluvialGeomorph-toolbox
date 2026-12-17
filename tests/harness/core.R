# Local rollout primitives. Standard testthat/callr/renv perform the actual work.
fg_json <- function(path) jsonlite::fromJSON(path, simplifyVector = FALSE)
fg_write_json <- function(value, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(value, path, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA)
  invisible(path)
}
fg_sha <- function(path) digest::digest(file = path, algo = "sha256", serialize = FALSE)
fg_time <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
fg_assert <- function(ok, message) if (!isTRUE(ok)) stop(message, call. = FALSE)
fg_full_sha <- function(x) is.character(x) && length(x) == 1L && !is.na(x) && grepl("^[0-9a-f]{40}$", x)
fg_git <- function(root, ...) {
  x <- suppressWarnings(system2("git", c("-C", shQuote(root), ...), stdout = TRUE, stderr = FALSE))
  fg_assert(is.null(attr(x, "status")), "Git evidence is unavailable.")
  x
}
fg_identity <- function(root) {
  files <- sort(unique(fg_git(root, "ls-files", "--cached", "--others", "--exclude-standard")))
  files <- files[file.exists(file.path(root, files)) & !dir.exists(file.path(root, files))]
  hashes <- setNames(vapply(file.path(root, files), fg_sha, character(1)), files)
  list(toolbox_sha = fg_git(root, "rev-parse", "HEAD")[[1]],
       tree_sha256 = digest::digest(paste(names(hashes), hashes, collapse = "\n"), algo = "sha256", serialize = FALSE),
       dirty = length(fg_git(root, "status", "--porcelain")) > 0L,
       archive_sha256 = fg_sha(file.path(root, "FluvialGeomorph.atbx")))
}
fg_config <- function(path) {
  x <- fg_json(path)
  fg_assert(identical(x$schema_version, 1L), "Unsupported rollout configuration version.")
  fg_assert(setequal(names(x$packages),c("fluvgeo","RegionalCurve","fluvgeodata")),"Configure exactly the three FG package pins.")
  for (name in c("fluvgeo", "RegionalCurve", "fluvgeodata")) {
    p <- x$packages[[name]]
    fg_assert(identical(p$repo, paste0("FluvialGeomorph/", name)) && fg_full_sha(p$sha),
              paste("Pin", name, "to its repository and a full 40-character commit SHA."))
  }
  fg_assert(is.character(x$cran) && grepl("^https://[^/@]+(/|$)", x$cran), "Use an HTTPS CRAN repository without credentials.")
  x
}
fg_owned_directory <- function(path, create = FALSE) {
  if (create) {
    fg_assert(!file.exists(path), "Output directory already exists; choose a new run directory.")
    dir.create(path, recursive = TRUE)
    writeLines("FluvialGeomorph local rollout output", file.path(path, ".fg-rollout-output"))
  }
  fg_assert(file.exists(file.path(path, ".fg-rollout-output")), "Not an owned rollout directory.")
  normalizePath(path, winslash = "/", mustWork = TRUE)
}
fg_inside <- function(path, root) {
  target <- normalizePath(path, winslash = "/", mustWork = FALSE)
  parent <- normalizePath(root, winslash = "/", mustWork = TRUE)
  startsWith(tolower(target), paste0(tolower(parent), "/"))
}
fg_redact <- function(lines, roots = character()) {
  sensitive <- Sys.getenv()
  sensitive <- unname(sensitive[grepl("TOKEN|SECRET|PASSWORD|CREDENTIAL|PRIVATE_KEY|API_KEY|ACCESS_KEY|AUTHORIZATION|(^|_)PAT($|_)", names(sensitive), ignore.case = TRUE)])
  for (value in unique(c(sensitive[nchar(sensitive) >= 4L], roots[nzchar(roots)], path.expand("~"))))
    lines <- gsub(value, "<redacted>", lines, fixed = TRUE)
  lines <- gsub("(https?://)[^ /:@]+:[^ /@]+@", "\\1<redacted>@", lines, perl = TRUE)
  lines <- gsub("(?i)((?:token|password|secret|authorization)[=:][ ]*)[^ ,;]+", "\\1<redacted>", lines, perl = TRUE)
  lines
}
fg_step <- function(id, fn, args, directory, timeout = 1200, libpath = .libPaths()) {
  # Raw child logs stay temporary; only redacted output becomes a run artifact.
  raw <- tempfile("fg-worker-")
  on.exit(unlink(raw), add = TRUE)
  started <- fg_time()
  cat("Starting",id,"at",started,"\n");flush.console()
  value <- tryCatch(callr::r(fn, args = args, libpath = libpath, stdout = raw,
                            stderr = "2>&1", timeout = timeout, user_profile=FALSE,
                            system_profile=FALSE), error = base::identity)
  lines <- if (file.exists(raw)) readLines(raw, warn = FALSE) else character()
  if (inherits(value, "error")) lines <- c(lines, conditionMessage(value))
  log <- file.path(directory, paste0(id, ".log"))
  writeLines(fg_redact(lines, c(directory, libpath)), log)
  list(id = id, status = if (inherits(value, "error")) "FAIL" else "PASS",
       started_utc = started, finished_utc = fg_time(), log = basename(log),
       log_sha256 = fg_sha(log), value = if (inherits(value, "error")) NULL else value)
}
fg_runtime <- function(library = NULL, expected = NULL) {
  if (!is.null(library)) .libPaths(c(normalizePath(library), .Library), include.site = FALSE)
  packages <- c("fluvgeo", "RegionalCurve", "fluvgeodata")
  details <- lapply(packages, function(p) {
    d <- utils::packageDescription(p)
    fg_assert(is.list(d) && !is.na(d$Package), paste("Required package is missing:", p))
    if (!is.null(library)) fg_assert(identical(normalizePath(find.package(p)), normalizePath(file.path(library, p))),
                                   paste("Package resolved outside candidate library:", p))
    if (!is.null(expected)) fg_assert(identical(d$RemoteSha, expected$packages[[p]]$sha), paste("Installed source SHA mismatch:", p))
    list(package = p, version = d$Version, sha = d$RemoteSha %||% NA_character_)
  })
  ns <- asNamespace("fluvgeo")
  for (f in c("level_1_report", "level_1_report_b", "compare_long_profile", "xs_compare_plot_L1", "xs_metrics_plot_L1"))
    fg_assert(all(c("vert_units", "vertical_datum") %in% names(formals(get(f, ns)))), paste("Backend API too old:", f))
  list(r_version = as.character(getRversion()), platform = R.version$platform, packages = details)
}
`%||%` <- function(x, y) if (is.null(x)) y else x
fg_inventory <- function(library) {
  ip <- utils::installed.packages(lib.loc = library, fields = c("RemoteSha", "RemoteRepo", "Repository"))
  lapply(sort(rownames(ip)), function(p) list(package = p, version = ip[p, "Version"],
    sha = if (is.na(ip[p, "RemoteSha"])) NULL else ip[p, "RemoteSha"],
    repository = if (is.na(ip[p, "Repository"])) NULL else ip[p, "Repository"]))
}
fg_files <- function(root) {
  files <- sort(list.files(root, all.files = TRUE, recursive = TRUE, full.names = FALSE, no.. = TRUE))
  files[!dir.exists(file.path(root, files))]
}
fg_payloads <- function(root) {
  files <- fg_files(root)
  setNames(vapply(file.path(root, files), fg_sha, character(1)), files)
}
fg_snapshot_toolbox <- function(root, destination, identity) {
  fg_assert(!dir.exists(destination), "Toolbox snapshot destination already exists.")
  dir.create(destination)
  files <- fg_git(root,"ls-files","--cached","--others","--exclude-standard")
  files <- unique(files[file.exists(file.path(root,files)) & !dir.exists(file.path(root,files))])
  for (p in files) {
    dir.create(dirname(file.path(destination,p)),recursive=TRUE,showWarnings=FALSE)
    fg_assert(file.copy(file.path(root,p),file.path(destination,p)),paste("Snapshot copy failed:",p))
  }
  fg_assert(identical(fg_identity(root),identity), "Toolbox changed while its candidate snapshot was being captured.")
  invisible(destination)
}
fg_validate_payloads <- function(bundle) {
  manifest <- fg_json(file.path(bundle, "bundle.json"))
  fg_assert(identical(manifest$schema_version, 1L), "Unsupported bundle version.")
  listed <- vapply(manifest$payloads, `[[`, character(1), "path")
  actual <- fg_files(bundle)
  fg_assert(!anyDuplicated(listed) && setequal(listed, setdiff(actual, "bundle.json")), "Bundle file inventory changed.")
  for (entry in manifest$payloads) {
    fg_assert(is.character(entry$path) && fg_inside(file.path(bundle, entry$path), bundle), "Unsafe bundle payload path.")
    p <- file.path(bundle, entry$path)
    fg_assert(file.exists(p) && identical(fg_sha(p), entry$sha256), paste("Bundle payload missing or changed:", entry$path))
  }
  fg_assert(identical(fg_sha(file.path(bundle, "renv.lock")), manifest$lock_sha256), "Dependency lock changed.")
  fg_assert(identical(manifest$bundle_id, fg_bundle_id(manifest)), "Bundle manifest identity changed.")
  manifest
}
fg_bundle_id <- function(m) digest::digest(jsonlite::toJSON(m[c("identity", "config", "lock_sha256", "r_version", "platform", "pandoc_version", "payloads")],
  auto_unbox = TRUE, null = "null", digits = NA), algo = "sha256", serialize = FALSE)
fg_required_cases <- c("LevelOneReportb", "LongitudinalProfileCompare", "XSComparePlotL1", "XSMetricsPlotL1")
fg_required_arcgis <- as.vector(outer(c("feet", "meters", "blank"), fg_required_cases, paste, sep = "/"))
fg_stable_release <- function(release, resolved_sha, expected_sha, tag) {
  fg_assert(is.character(tag) && length(tag)==1L && nzchar(tag) &&
    !tag %in% c("main","master","HEAD","latest","*release"),"Select an explicit published stable release tag.")
  fg_assert(identical(release$tag_name,tag) && identical(release$draft,FALSE) && identical(release$prerelease,FALSE),
            "Source publication is not the selected stable release.")
  fg_assert(fg_full_sha(expected_sha) && identical(resolved_sha,expected_sha),"Published stable tag does not identify this candidate backend.")
  list(tag=tag,sha=resolved_sha)
}
fg_release_gate <- function(bundle, evidence, review, backend, distribution = FALSE, live = NULL) {
  m <- fg_validate_payloads(bundle)
  errors <- character()
  require <- function(ok, message) if (!isTRUE(ok)) errors <<- c(errors, message)
  require(!isTRUE(m$identity$dirty), "Candidate toolbox tree is dirty.")
  require(!is.null(m$config$arcgis_binding$version), "Release qualification requires a pinned R-ArcGIS Bridge.")
  require(is.character(m$pandoc_version) && length(m$pandoc_version)==1L && nzchar(m$pandoc_version),"Release requires the tested Pandoc version.")
  check_artifacts <- function(x, base) {
    require(length(x$artifacts)>0L,"No hashed supporting artifacts.")
    for(a in x$artifacts) {
      safe <- is.character(a$path) && length(a$path)==1L && fg_inside(file.path(base,a$path),base)
      require(safe,"Unsafe evidence artifact path.")
      if(!safe) next
      require(file.exists(file.path(base,a$path)) && identical(fg_sha(file.path(base,a$path)),a$sha256),
              "Evidence artifact is missing or changed.")
    }
  }
  check_cases <- function(x, base, expected) {
    cases <- x$cases
    ids <- vapply(cases, `[[`, character(1), "id")
    require(!anyDuplicated(ids) && setequal(ids,expected), "All required unique licensed cases are required (12 for ArcGIS acceptance).")
    require(isTRUE(x$fixture_payloads_unchanged), "Licensed fixture integrity was not verified.")
    for(z in cases) {
      require(identical(z$status,"PASS") && isTRUE(z$runtime_verified),"Licensed cases lack verified Bridge execution.")
      if(!z$id %in% expected) next
      receipt <- paste0("licensed/cases/",z$id,"/runtime.json")
      require(receipt %in% vapply(x$artifacts,`[[`,character(1),"path"),"Actual Bridge runtime receipt is not hashed evidence.")
      path <- file.path(base,receipt)
      if(!file.exists(path)) {require(FALSE,"Actual Bridge runtime receipt is missing.");next}
      r <- fg_json(path)
      require(identical(r$case_id,z$id) && identical(r$bundle_id,m$bundle_id) &&
        identical(r$backend_sha,m$config$packages$fluvgeo$sha) && identical(r$lock_sha256,m$lock_sha256) &&
        identical(r$r_version,m$r_version) && identical(r$platform,m$platform) && isTRUE(r$library_verified) &&
        identical(r$pandoc_version,m$pandoc_version) &&
        isTRUE(r$arcgis_binding_loaded) && identical(r$arcgis_binding_version,m$config$arcgis_binding$version),
        "Actual Bridge runtime receipt does not match the candidate.")
    }
  }
  records <- lapply(evidence, fg_json)
  for (profile in c("offline", "candidate-install", "arcgis-pro")) {
    found <- Filter(function(x) identical(x$profile, profile), records)
    require(length(found) == 1L, paste("Exactly one evidence file required:", profile))
    if (length(found) != 1L) next
    x <- found[[1]]
    require(identical(x$status, "PASS"), paste("Profile is incomplete:", profile))
    require(identical(x$identity, m$identity), paste("Toolbox identity mismatch:", profile))
    require(identical(x$bundle_id, m$bundle_id), paste("Bundle identity mismatch:", profile))
    require(identical(x$lock_sha256, m$lock_sha256), paste("Dependency lock mismatch:", profile))
    require(identical(x$backend_sha, m$config$packages$fluvgeo$sha), paste("Backend SHA mismatch:", profile))
    base <- dirname(evidence[[match(profile, vapply(records, `[[`, character(1), "profile"))]])
    check_artifacts(x,base)
    if(profile %in% c("offline","candidate-install")) {
      expected <- if(profile=="offline") c("offline","python-unit") else c("environment", "real-feet","real-feet-standard","real-meters","real-meters-standard","real-blank","real-blank-standard")
      ids <- vapply(x$results,`[[`,character(1),"id")
      require(!anyDuplicated(ids) && setequal(ids,expected) &&
              all(vapply(x$results,function(s)identical(s$status,"PASS"),logical(1))),
              paste("Required profile steps are incomplete:",profile))
      if(profile=="candidate-install")
        require("environment" %in% ids && isTRUE(x$results[[match("environment",ids)]]$value$restored_from_lock),"Fresh-library restore was not verified.")
    }
    if (profile == "arcgis-pro") {
      check_cases(x,base,fg_required_arcgis)
    }
  }
  r <- fg_json(review); b <- fg_json(backend)
  for (x in list(r, b)) require(identical(x$bundle_id, m$bundle_id), "Review/check evidence belongs to another bundle.")
  require(isTRUE(r$approved) && isTRUE(r$delta_reviewed) && isTRUE(r$rollback_verified) &&
          isTRUE(r$report_figures_reviewed) && isTRUE(r$warnings_reviewed) && isTRUE(r$redistribution_reviewed) &&
          isTRUE(r$launcher_ui_verified) && isTRUE(r$approved_runtime_verified) &&
          nzchar(r$reviewer_role %||% ""), "Maintainer review/rollback/visual acceptance is incomplete.")
  require(identical(b$status, "PASS") && identical(b$backend_sha, m$config$packages$fluvgeo$sha) &&
          identical(b$failures, 0L) && identical(b$errors, 0L) && isTRUE(b$tests_run) &&
          isTRUE(b$package_check_completed) && identical(b$check_exit_status,0L),
          "Backend package qualification is not clean/complete for this SHA.")
  check_artifacts(r,dirname(review));check_artifacts(b,dirname(backend))
  if (distribution) {
    require(!is.null(live), "Live stable-installer evidence is required after promotion.")
    if (!is.null(live)) {
      l <- fg_json(live)
      require(identical(l$profile,"live-install") && identical(l$bundle_id, m$bundle_id) &&
              identical(l$lock_sha256,m$lock_sha256) && identical(l$backend_sha,m$config$packages$fluvgeo$sha) &&
              identical(l$status, "PASS") && isTRUE(l$stable_release_verified) &&
              is.character(l$stable_tag) && length(l$stable_tag)==1L && nzchar(l$stable_tag) &&
              !l$stable_tag %in% c("main","master","HEAD","latest","*release"), "Live installer did not verify this stable release.")
      check_artifacts(l,dirname(live))
      check_cases(l,dirname(live),c("live/InstallFGRpackages","feet/LevelOneReportb"))
    }
  }
  list(status = if (length(errors)) "FAIL" else "PASS", errors = unique(errors), bundle_id = m$bundle_id,
       distribution = distribution, checked_utc = fg_time())
}
