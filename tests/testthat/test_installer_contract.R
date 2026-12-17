.installer_root <- getOption("fg.harness.root", normalizePath(test_path("..", ".."), winslash = "/"))
.installer_utils <- function() {
    env <- new.env(parent = globalenv())
    sys.source(file.path(.installer_root, "install/FG_utils.R"), env)
    env
}

test_that("installer selects FG refs, resolves dependencies and does not broadly upgrade", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.installer_root, ...), .package = "here")
    env <- .installer_utils()
    installed <- list(); calls <- list()
    env$install_needed_packages <- function(x) {installed[[length(installed) + 1L]] <<- x; invisible(TRUE)}
    env$load_packages <- function(x) expect_setequal(x, names(targets))
    refs <- new.env();sys.source(file.path(.installer_root, "install/package-refs.R"), refs)
    local_mocked_bindings(install_github = function(...) {calls[[length(calls) + 1L]] <<- list(...)}, .package = "remotes")
    local_mocked_bindings(packageDescription = function(package, ...) list(Version = "1.0", RemoteSha = sub(".*@", "", refs$fg_package_refs[[package]])),
        update.packages = function(...) stop("Unexpected global upgrade"), .package = "utils")
    for (developer in c(FALSE, TRUE)) for (force in c(FALSE, TRUE)) {
        targets <- if (developer) refs$fg_package_refs else refs$fg_package_refs[names(refs$fg_package_refs) != "fluvgeodata"]
        count <- length(targets)
        calls <- list()
        expect_message(expect_true(env$install_fluvgeo_packages(force, developer_tests = developer)), "Installation completed")
        expect_length(calls, count * 2L)
        expect_identical(vapply(calls[seq_len(count)], `[[`, character(1), "repo"), unname(targets))
        expect_identical(any(grepl("fluvgeodata", vapply(calls, `[[`, character(1), "repo"))), developer)
        for (i in seq_along(calls)) {
            expect_identical(calls[[i]]$upgrade, "always")
            expect_identical(calls[[i]]$dependencies, if (i <= count) NA else FALSE)
            expect_identical(calls[[i]]$force, force && i <= count)
        }
    }
    expect_true(all(c("rmarkdown", "maptiles") %in% installed[[2L]]))
})

test_that("download failures and wrong installed revisions cannot report success", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.installer_root, ...), .package = "here")
    env <- .installer_utils()
    env$install_needed_packages <- function(...) invisible(TRUE)
    env$load_packages <- function(...) stop("Unexpected success path")
    local_mocked_bindings(install_github = function(...) stop("Download failed"), .package = "remotes")
    expect_error(env$install_fluvgeo_packages(), "Download failed")
    local_mocked_bindings(install_github = function(...) invisible(NULL), .package = "remotes")
    local_mocked_bindings(packageDescription = function(...) list(Version = "1.0", RemoteSha = "wrong"), .package = "utils")
    expect_error(env$install_fluvgeo_packages(), "requested RegionalCurve revision")
})

test_that("missing dependencies are installed and failures remain failures", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.installer_root, ...), .package = "here")
    env <- .installer_utils();present <- "existing";calls <- list()
    env$loadNamespace <- function(p, ...) {if (!p %in% present) stop("native package load failure");invisible(NULL)}
    local_mocked_bindings(installed.packages = function(...) matrix("1.0", nrow = length(present), dimnames = list(present, "Version")), .package = "utils")
    updates <- list()
    local_mocked_bindings(update.packages = function(oldPkgs, ...) {updates[[length(updates)+1L]] <<- oldPkgs}, .package = "utils")
    local_mocked_bindings(install.packages = function(pkgs, ...) {calls[[length(calls)+1L]] <<- pkgs;present <<- c(present, pkgs)}, .package = "utils")
    expect_true(env$install_needed_packages(c("existing", "missing")))
    expect_identical(calls, list("missing"))
    expect_identical(updates, list("existing"))
    expect_true(env$install_needed_packages(c("existing", "missing")))
    expect_length(calls, 1L)
    env$loadNamespace <- function(...) stop("native package load failure")
    expect_error(env$install_needed_packages("unavailable"), "native package load failure")
})

test_that("installer keeps output and existing reinstall semantics", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.installer_root, ...), .package = "here")
    withr::local_libpaths(.libPaths());withr::local_options(repos = c(CRAN = "https://cloud.r-project.org"))
    withr::local_envvar(c(R_LIBS_USER = file.path(withr::local_tempdir(), "user-library")))
    env <- new.env(parent = globalenv());sys.source(file.path(.installer_root, "install/Install_FG_R.R"), env)
    flags <- list();env$source <- function(...) NULL
    env$install_fluvgeo_packages <- function(force, developer_tests) {flags[[length(flags)+1L]] <<- c(force, developer_tests)}
    outputs <- list(sentinel = "unchanged")
    expect_identical(env$tool_exec(list(FALSE), outputs), outputs)
    expect_identical(env$tool_exec(list(TRUE), outputs), outputs)
    expect_identical(env$tool_exec(list(FALSE, TRUE), outputs), outputs)
    expect_identical(flags, list(c(FALSE, FALSE), c(TRUE, FALSE), c(FALSE, TRUE)))
})

test_that("installer delegates library selection to R and preserves configured repositories", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.installer_root, ...), .package = "here")
    withr::local_options(repos = c(CRAN = "https://approved.example.org"))
    withr::local_libpaths(.libPaths())
    user <- file.path(withr::local_tempdir(), "default-user-library")
    withr::local_envvar(c(R_LIBS_USER = user))
    env <- new.env(parent = globalenv());sys.source(file.path(.installer_root, "install/Install_FG_R.R"), env)
    libs <- .libPaths()
    env$source <- function(...) NULL
    env$install_fluvgeo_packages <- function(...) invisible(TRUE)
    expect_identical(env$tool_exec(list(FALSE), list()), list())
    expect_identical(.libPaths()[[1L]], normalizePath(user, winslash = "/"))
    expect_true(all(libs %in% .libPaths()))
    expect_identical(getOption("repos")[["CRAN"]], "https://approved.example.org")
    expect_identical(getOption("repos"), c(CRAN = "https://approved.example.org"))
})

test_that("vanilla R uses CRAN while explicitly configured repositories are retained", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.installer_root, ...), .package = "here")
    withr::local_options(repos = c(CRAN = "@CRAN@"))
    withr::local_libpaths(.libPaths())
    withr::local_envvar(c(R_LIBS_USER = file.path(withr::local_tempdir(), "default-user-library")))
    env <- new.env(parent = globalenv());sys.source(file.path(.installer_root, "install/Install_FG_R.R"), env)
    env$source <- function(...) NULL
    env$install_fluvgeo_packages <- function(...) invisible(TRUE)
    env$tool_exec(list(FALSE), list())
    expect_identical(getOption("repos"), c(CRAN = "https://cloud.r-project.org"))
    configured <- c(CRAN = "https://approved.example.org", Esri = "https://r-arcgis.r-universe.dev")
    options(repos = configured)
    env$tool_exec(list(FALSE), list())
    expect_identical(getOption("repos"), configured)
})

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
