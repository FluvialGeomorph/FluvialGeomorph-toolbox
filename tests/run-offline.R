# Maintainer entry point, from toolbox root: Rscript tests/run-offline.R [backend-source]
args <- commandArgs(trailingOnly = TRUE)
if (length(args)) pkgload::load_all(args[[1L]], quiet = TRUE)
source("tests/check-level-1-elevation.R")
results <- testthat::test_dir("tests/testthat", filter = "^(bootstrap|installer_contract|rollout_core|runtime_capture|report_diagnostics)$",
                              reporter = "summary", stop_on_failure = FALSE)
s <- as.data.frame(results)
if (any(s$failed > 0 | s$error | s$skipped)) quit(status = 1L)
callr::rscript("tests/check-level-1-atbx.R", stdout = "|")
