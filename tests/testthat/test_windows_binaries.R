.binary_root <- getOption("fg.harness.root", normalizePath(test_path("..", ".."), winslash = "/"))

test_that("manual release URLs use the existing joint pak installer with no source fallback", {
    local_mocked_bindings(i_am = function(...) NULL,
        here = function(...) file.path(.binary_root, ...), .package = "here")
    env <- new.env(parent = globalenv())
    sys.source(file.path(.binary_root, "install/FG_utils.R"), env)
    urls <- c(RegionalCurve = "https://github.com/FluvialGeomorph/RegionalCurve/releases/download/v1/RegionalCurve_1.0.zip",
              fluvgeo = "https://github.com/FluvialGeomorph/fluvgeo/releases/download/v1/fluvgeo_1.0.zip",
              fluvgeodata = "https://github.com/FluvialGeomorph/fluvgeodata/releases/download/v1/fluvgeodata_1.0.zip")
    configured <- list("4.5" = urls)
    env$sys.source <- function(file, envir) {
        envir$fg_install_distribution <- "windows-binary"
        envir$fg_package_refs <- setNames(paste0("FluvialGeomorph/", names(urls), "@v1"), names(urls))
        envir$fg_windows_binaries <- configured
    }
    env$getRversion <- function() numeric_version("4.5.3")
    env$fg_check_build_tools <- function() stop("unexpected compiler probe")
    env$load_packages <- function(...) TRUE
    withr::local_options(pkg.platforms = "source")
    withr::local_envvar(PKG_PLATFORMS = "source")
    status <- "OK"; platform <- R.version$platform; installed_version <- "1.0"
    fail_install <- FALSE; installed <- 0L
    local_mocked_bindings(pkg_deps = function(pkg, dependencies, upgrade) {
        expect_identical(getOption("pkg.platforms"), R.version$platform)
        expect_identical(Sys.getenv("PKG_PLATFORMS"), R.version$platform)
        expect_false(upgrade); expect_identical(dependencies, NA)
        requested <- pkg[grepl("=url::", pkg, fixed = TRUE)]
        data.frame(package = sub("=.*", "", requested), ref = sub("[?]reinstall$", "", requested),
            version = "1.0", status = status, platform = platform, needscompilation = TRUE)
    }, pkg_install = function(pkg, lib, dependencies, upgrade, ask) {
        expect_identical(Sys.getenv("PKG_PLATFORMS"), R.version$platform)
        expect_identical(lib, .libPaths()[[1L]])
        expect_false(upgrade); expect_false(ask); expect_identical(dependencies, NA)
        expect_true(all(c("pander", "rmarkdown", "maptiles") %in% pkg))
        selected <- pkg[grepl("=url::", pkg, fixed = TRUE)]
        expect_identical(sub("[?]reinstall$", "", selected),
            paste0(names(urls)[seq_along(selected)], "=url::", unname(urls[seq_along(selected)])))
        expect_true(all(grepl("?reinstall", selected, fixed = TRUE) == force))
        installed <<- installed + 1L
        if (fail_install) stop("original pak download failure")
        TRUE
    }, .package = "pak")
    local_mocked_bindings(packageDescription = function(package, ...)
        list(Package = package, Version = installed_version), .package = "utils")
    for (developer in c(FALSE, TRUE)) for (force in c(FALSE, TRUE)) {
        expect_true(env$install_fluvgeo_packages(force, developer))
        expect_identical(Sys.getenv("PKG_PLATFORMS"), "source")
        expect_identical(getOption("pkg.platforms"), "source")
    }
    expect_identical(installed, 4L)
    force <- FALSE
    configured <- list()
    expect_error(env$install_fluvgeo_packages(), "Missing FG Windows binary URLs for R 4.5")
    expect_identical(installed, 4L)
    configured <- list("4.5" = urls[names(urls) != "fluvgeodata"])
    expect_error(env$install_fluvgeo_packages(developer_tests = TRUE), "Missing FG Windows binary URLs")
    expect_identical(installed, 4L)
    configured <- list("4.5" = urls); platform <- "source"
    expect_error(env$install_fluvgeo_packages(), "no source build was attempted")
    expect_identical(installed, 4L)
    platform <- R.version$platform; status <- "FAILED"
    expect_error(env$install_fluvgeo_packages(), "unavailable/incompatible")
    expect_identical(installed, 4L)
    status <- "OK"; fail_install <- TRUE
    withr::local_envvar(c(PKG_PLATFORMS = NA_character_))
    expect_error(env$install_fluvgeo_packages(), "original pak download failure")
    expect_identical(Sys.getenv("PKG_PLATFORMS", unset = NA_character_), NA_character_)
    expect_identical(getOption("pkg.platforms"), "source")
    fail_install <- FALSE; installed_version <- "wrong"
    expect_error(env$install_fluvgeo_packages(), "does not match the planned binary version")
})
