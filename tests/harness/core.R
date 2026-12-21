# Shared local test helpers. Tests do not install packages or alter user data.
fg_json <- function(path) jsonlite::fromJSON(path, simplifyVector = FALSE)
fg_write_json <- function(value, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(value, path, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA)
  invisible(path)
}
fg_sha <- function(path) digest::digest(file = path, algo = "sha256", serialize = FALSE)
fg_time <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
fg_assert <- function(ok, message) if (!isTRUE(ok)) stop(message, call. = FALSE)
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
fg_runtime <- function(elevation = TRUE) {
  packages <- c("fluvgeo", "RegionalCurve", "fluvgeodata")
  details <- lapply(packages, function(p) {
    d <- utils::packageDescription(p)
    fg_assert(is.list(d) && !is.na(d$Package), paste("Required package is missing:", p))
    list(package = p, version = d$Version, sha = d$RemoteSha %||% NA_character_)
  })
  ns <- asNamespace("fluvgeo")
  required <- if (elevation) c("level_1_report", "level_1_report_b", "compare_long_profile", "xs_compare_plot_L1", "xs_metrics_plot_L1") else
    c("level_1_report_b", "level_2_report_b", "level_3_report", "estimate_bankfull")
  for (f in required) {
    fg_assert(exists(f, ns, inherits = FALSE) && is.function(get(f, ns)), paste("Backend API missing:", f))
    if (elevation) fg_assert(all(c("vert_units", "vertical_datum") %in% names(formals(get(f, ns)))), paste("Backend API too old:", f))
  }
  list(r_version = as.character(getRversion()), platform = R.version$platform, packages = details)
}
`%||%` <- function(x, y) if (is.null(x)) y else x
fg_files <- function(root) {
  files <- sort(list.files(root, all.files = TRUE, recursive = TRUE, full.names = FALSE, no.. = TRUE))
  files[!dir.exists(file.path(root, files))]
}
fg_payloads <- function(root) {
  files <- fg_files(root)
  setNames(vapply(file.path(root, files), fg_sha, character(1)), files)
}

fg_required_cases <- c("LevelOneReportb", "LongitudinalProfileCompare", "XSComparePlotL1", "XSMetricsPlotL1")
