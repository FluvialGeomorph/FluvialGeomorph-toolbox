# Run from the toolbox root. Optional argument selects the fluvgeo checkout;
# without it, test the fluvgeo installed in the current R library.
# Rscript --vanilla tests/check-level-1-elevation.R [../fluvgeo]
args <- commandArgs(trailingOnly = TRUE)
if (length(args)) pkgload::load_all(args[[1]], quiet = TRUE)
required <- c("testthat", "here", "tibble", "dplyr", "purrr", "fluvgeo")
missing <- required[!vapply(required, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) stop("Missing test packages: ", paste(missing, collapse = ", "))
targets <- c("level_1_report", "level_1_report_b", "compare_long_profile",
             "xs_compare_plot_L1", "xs_metrics_plot_L1")
for (name in targets)
    if (!all(c("vert_units", "vertical_datum") %in%
             names(formals(getExportedValue("fluvgeo", name)))))
        stop("Install the elevation-report fix in fluvgeo before updating toolbox wrappers: ", name)
results <- testthat::test_dir("tests/testthat", filter = "^level_1_elevation_wrappers$",
                              reporter = "summary", stop_on_failure = FALSE)
summary <- as.data.frame(results)
cat("Toolbox elevation qualification:", sum(summary$passed), "passed assertions;",
    sum(summary$failed), "failures;", sum(summary$error), "errors;",
    sum(summary$skipped), "skips.\n")
if (any(summary$failed > 0 | summary$error | summary$skipped)) quit(status = 1L)
