.installer_root <- getOption("fg.harness.root", normalizePath(test_path("..", ".."), winslash = "/"))
test_that("runtime diagnostics do not enforce R versions, change paths or expose secrets", {
    env <- new.env(parent = globalenv());sys.source(file.path(.installer_root, "install/runtime-info.R"), env)
    withr::local_envvar(c(FG_ROLLOUT_RECEIPT = "", FG_TEST_SECRET = "diagnostic-must-not-print-this"))
    libs <- .libPaths()
    for (version in c("4.3.3", "4.5.0", "4.5.2")) {
        env$getRversion <- function() version
        expect_null(env$record_test_runtime())
        expect_identical(env$fg_session_info()$r_version, version)
    }
    expect_identical(.libPaths(), libs)
    output <- capture.output(print(env$fg_session_info()))
    expect_false(any(grepl("diagnostic-must-not-print-this|FG_TEST_SECRET", output)))
})

test_that("session info preserves calls and adds a machine-readable derived output", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.installer_root, ...), .package = "here")
    env <- new.env(parent = globalenv());sys.source(file.path(.installer_root, "install/Install_R_info.R"), env)
    original <- list(sentinel = "unchanged")
    capture.output(result <- env$tool_exec(list(), original))
    expect_identical(result, original)
    capture.output(result <- env$tool_exec(list(), list(runtime_info = "")))
    info <- jsonlite::fromJSON(result$runtime_info)
    expect_identical(info$r_version, as.character(getRversion()))
    expect_identical(info$r_home, normalizePath(R.home(), winslash = "/"))
    expect_true(all(c("fluvgeo", "arcgisbinding") %in% names(info$packages)))
})
