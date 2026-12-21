.bootstrap_root <- getOption("fg.harness.root", normalizePath(test_path("..", ".."), winslash = "/"))
.bootstrap <- function() {
    env <- new.env(parent = globalenv())
    sys.source(file.path(.bootstrap_root, "install/Install_FG_R.R"), env)
    env
}
.fg_utils <- function() {
    env <- new.env(parent = globalenv())
    sys.source(file.path(.bootstrap_root, "install/FG_utils.R"), env)
    env
}
.fg_refs <- function(developer = FALSE) {
    env <- new.env(); sys.source(file.path(.bootstrap_root, "install/package-refs.R"), env)
    if (developer) env$fg_package_refs else env$fg_package_refs[names(env$fg_package_refs) != "fluvgeodata"]
}
.fg_plan <- function(refs, source = TRUE) data.frame(package = names(refs), ref = unname(refs),
    status = "OK", platform = if (source) "source" else "x86_64-w64-mingw32",
    needscompilation = source)

test_that("repository selection replaces inherited mirrors and rejects credential URLs", {
    env <- .bootstrap()
    expect_identical(env$fg_cran_repository(), "https://cran.rstudio.com")
    for (value in c("", "  ")) expect_identical(env$fg_cran_repository(value), "https://cran.rstudio.com")
    expect_identical(env$fg_cran_repository("https://approved.example/cran/latest/"), "https://approved.example/cran/latest")
    for (value in c("https://user:secret@example.org", "http://example.org", "https://example.org?token=secret"))
        expect_error(env$fg_cran_repository(value), "without credentials")
})

test_that("pak automatic Bioconductor lookup is disabled only inside the installer scope", {
    env <- .bootstrap()
    keys <- c("PKG_SYSREQS", "PKG_USE_BIOCONDUCTOR")
    withr::local_options(repos = c(CRAN = "https://inherited.example"),
                        pkg.use_bioconductor = TRUE, pkg.sysreqs = TRUE, Ncpus = 4L)
    for (prior in c(NA_character_, "true", "false")) {
        withr::local_envvar(setNames(rep(prior, length(keys)), keys))
        before <- Sys.getenv(keys, unset = NA_character_)
        check_policy <- function() {
            expect_identical(getOption("repos"), c(CRAN = "https://approved.example"))
            expect_false(getOption("pkg.use_bioconductor"))
            expect_false(getOption("pkg.sysreqs"))
            expect_identical(getOption("Ncpus"), 1L)
            expect_identical(unname(Sys.getenv(keys)), rep("false", length(keys)))
        }
        expect_true(env$fg_with_install_repositories("https://approved.example", {
            check_policy(); TRUE
        }))
        expect_identical(Sys.getenv(keys, unset = NA_character_), before)
        expect_true(getOption("pkg.use_bioconductor"))
        expect_error(env$fg_with_install_repositories("https://approved.example", {
            check_policy(); stop("original pak failure")
        }), "original pak failure")
        expect_identical(Sys.getenv(keys, unset = NA_character_), before)
        expect_true(getOption("pkg.use_bioconductor"))
        expect_true(getOption("pkg.sysreqs"))
        expect_identical(getOption("Ncpus"), 4L)
        expect_identical(getOption("repos"), c(CRAN = "https://inherited.example"))
    }
})

test_that("filesystem error diagnostics retain package and cause without custom recovery", {
    env <- .bootstrap()
    cause <- structure(list(message = "Unable to move package from 'C:/Users/example/AppData/Local/R/win-library/4.5/_cache/tmp/sf' to 'C:/Users/example/AppData/Local/R/win-library/4.5/sf'",
                            package = "sf", call = NULL),
                       class = c("install_filesystem_error", "error", "condition"))
    error <- structure(list(message = "error in pak subprocess", parent = cause, call = NULL),
                       class = c("error", "condition"))
    details <- paste(env$fg_redact_install_text(env$fg_install_error_details(error)), collapse = "\n")
    expect_match(details, "Failed package: sf", fixed = TRUE)
    expect_match(details, "Unable to move package", fixed = TRUE)
    expect_match(details, "/_cache/tmp/sf", fixed = TRUE)
    expect_match(details, "/4.5/sf", fixed = TRUE)
    expect_false(grepl("restart", details, ignore.case = TRUE))
    expect_false(grepl("retry", details, ignore.case = TRUE))
    expect_false(grepl("example", details, fixed = TRUE))
    expect_length(env$fg_install_error_details(simpleError("HTTP 403")), 0L)
    output <- env$fg_redact_install_text("Repository: https://cran.rstudio.com; R 4.5.3")
    expect_identical(output, "Repository: https://cran.rstudio.com; R 4.5.3")
})

test_that("failed repository probe retains original warning and stops before installation", {
    env <- .bootstrap()
    local_mocked_bindings(available.packages = function(...) {
        warning("original PACKAGES.rds download timed out after 60 seconds")
        matrix(character(), nrow = 0, ncol = 0)
    }, .package = "utils")
    expect_warning(expect_error(env$fg_repository_preflight("https://approved.example"),
        "original PACKAGES.rds download timed out"), "original PACKAGES.rds")
    local_mocked_bindings(available.packages = function(...) stop("TLS certificate failure"), .package = "utils")
    expect_error(env$fg_repository_preflight("https://approved.example"), "TLS certificate failure")
})

test_that("pak bootstrap uses only a compatible released binary and keeps download errors", {
    env <- .bootstrap(); present <- FALSE; calls <- list()
    env$requireNamespace <- function(...) present
    local_mocked_bindings(available.packages = function(...) matrix("0.11", dimnames = list("pak", "Version")),
        install.packages = function(...) {calls[[1L]] <<- list(...); present <<- TRUE}, .package = "utils")
    env$fg_bootstrap_pak(tempdir())
    expect_identical(calls[[1L]]$type, "win.binary")
    env$fg_bootstrap_pak(tempdir()); expect_length(calls, 1L)
    present <- FALSE
    local_mocked_bindings(available.packages = function(...) matrix(character(), 0, 0), .package = "utils")
    expect_error(env$fg_bootstrap_pak(tempdir()), "No compatible released pak Windows binary")
    local_mocked_bindings(available.packages = function(...) matrix("0.11", dimnames = list("pak", "Version")),
        install.packages = function(...) stop("original ZIP download failure"), .package = "utils")
    expect_error(env$fg_bootstrap_pak(tempdir()), "original ZIP download failure")
})

test_that("tool preserves inputs/outputs, scopes repository and logs original failure", {
    env <- .bootstrap(); flags <- list(); repos <- character()
    withr::local_options(repos = c(CRAN = "https://stale.example", Esri = "https://do-not-use.example"))
    withr::local_libpaths(.libPaths())
    withr::local_envvar(R_LIBS_USER = file.path(withr::local_tempdir(), "new-user-library"))
    original <- getOption("repos"); timeout <- getOption("timeout")
    env$fg_bridge_preflight <- function() TRUE
    env$fg_repository_preflight <- function(repository) {repos <<- c(repos, repository); TRUE}
    env$fg_bootstrap_pak <- function(...) {
        expect_false(getOption("pkg.use_bioconductor"))
        expect_identical(Sys.getenv("PKG_USE_BIOCONDUCTOR"), "false")
        TRUE
    }
    env$source <- function(...) NULL
    env$install_fluvgeo_packages <- function(force, developer_tests) flags[[length(flags)+1L]] <<- c(force, developer_tests)
    env$requireNamespace <- function(package, ...) if (package == "here") FALSE else base::requireNamespace(package, ...)
    helper_calls <- 0L
    local_mocked_bindings(install.packages = function(pkgs, lib, type, ...) {
        expect_identical(pkgs, "here")
        expect_identical(type, "win.binary")
        expect_identical(lib, .libPaths()[[1L]])
        helper_calls <<- helper_calls + 1L
        TRUE
    }, .package = "utils")
    local_mocked_bindings(i_am = function(...) NULL, .package = "here")
    outputs <- list(sentinel = "unchanged")
    for (inputs in list(list(FALSE), list(TRUE), list(FALSE, TRUE), list(FALSE, FALSE, "https://approved.example"))) {
        expect_identical(env$tool_exec(inputs, outputs), outputs)
        expect_identical(getOption("repos"), original)
    }
    expect_identical(flags, list(c(FALSE,FALSE),c(TRUE,FALSE),c(FALSE,TRUE),c(FALSE,FALSE)))
    expect_identical(helper_calls, 4L)
    expect_identical(repos, c(rep("https://cran.rstudio.com", 3), "https://approved.example"))
    expect_identical(getOption("timeout"), timeout)
    expect_identical(.libPaths()[[1L]], normalizePath(Sys.getenv("R_LIBS_USER"), winslash = "/"))
    env$fg_repository_preflight <- function(...) {warning("original proxy download failure"); stop("repository failed")}
    err <- NULL
    expect_warning(tryCatch(env$tool_exec(list(), outputs), error = function(e) err <<- e), "original proxy")
    path <- sub(".*Installer log: ", "", conditionMessage(err))
    log <- paste(readLines(path), collapse = "\n")
    expect_match(log, "original proxy download failure")
    expect_match(log, "Stage: repository preflight")
    expect_match(log, "R platform:", fixed = TRUE)
    expect_match(log, "Package pak:", fixed = TRUE)
    expect_match(log, "repository failed")
    expect_true(file.exists(path))
    expect_identical(getOption("repos"), original)
    expect_identical(sink.number(), 0L)
})

test_that("prerequisite and build failures stop the real tool before FG installation", {
    env <- .bootstrap()
    withr::local_envvar(R_LIBS_USER = file.path(withr::local_tempdir(), "new-user-library"))
    withr::local_libpaths(.libPaths())
    env$fg_bridge_preflight <- function() stop("Bridge prerequisite failure")
    env$fg_repository_preflight <- function(...) stop("unexpected repository access")
    expect_error(env$tool_exec(list(), list()), "Bridge prerequisite failure.*")
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.bootstrap_root, ...), .package = "here")
    fg <- .fg_utils()
    fg$fg_check_build_tools <- function() stop("missing approved compiler")
    local_mocked_bindings(pkg_deps = function(...) .fg_plan(.fg_refs()),
        pkg_install = function(...) stop("unexpected FG installation"), .package = "pak")
    expect_error(fg$install_fluvgeo_packages(), "missing approved compiler")
})

test_that("joint pak plan retains FG pins, binary preference and bounded reinstall/retry", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.bootstrap_root, ...), .package = "here")
    env <- .fg_utils(); calls <- list(); checks <- 0L
    env$fg_check_build_tools <- function() checks <<- checks + 1L
    env$load_packages <- function(...) TRUE
    for (developer in c(FALSE, TRUE)) for (force in c(FALSE, TRUE)) {
        refs <- .fg_refs(developer)
        local_mocked_bindings(pkg_deps = function(pkg, ...) .fg_plan(refs),
            pkg_install = function(...) {calls[[length(calls)+1L]] <<- list(...); TRUE}, .package = "pak")
        local_mocked_bindings(packageDescription = function(package, ...) list(Version = "1", RemoteUsername = "FluvialGeomorph",
            RemoteRepo = package, RemoteSha = sub(".*@", "", refs[[package]])), .package = "utils")
        expect_true(env$install_fluvgeo_packages(force, developer))
        call <- tail(calls, 1)[[1L]]
        expect_identical(call[[1L]][seq_along(refs)], if (force) paste0(unname(refs), "?reinstall") else unname(refs))
        expect_true(all(c("pander", "rmarkdown", "maptiles", "kableExtra") %in% call[[1L]]))
        expect_false(call$upgrade); expect_false(call$ask); expect_identical(call$dependencies, NA)
        expect_identical(call$lib, .libPaths()[[1L]])
    }
    expect_identical(checks, 4L)
    refs <- .fg_refs()
    attempt <- 0L
    local_mocked_bindings(pkg_deps = function(...) .fg_plan(refs, source = FALSE), pkg_install = function(...) {
        attempt <<- attempt + 1L
        if (attempt == 1L) stop("original incomplete download")
        TRUE
    }, .package = "pak")
    local_mocked_bindings(packageDescription = function(package, ...) list(Version = "1", RemoteUsername = "FluvialGeomorph",
        RemoteRepo = package, RemoteSha = sub(".*@", "", refs[[package]])), .package = "utils")
    expect_error(env$install_fluvgeo_packages(), "original incomplete download")
    expect_true(env$install_fluvgeo_packages())
    expect_identical(checks, 4L) # all-binary plan never requests a compiler
    retained <- .fg_plan(refs); retained$lib_status <- "current"
    local_mocked_bindings(pkg_deps = function(...) retained, .package = "pak")
    expect_true(env$install_fluvgeo_packages())
    expect_identical(checks, 4L) # retained sources need no compilation
    pure_r <- .fg_plan(refs); pure_r$needscompilation <- FALSE
    local_mocked_bindings(pkg_deps = function(...) pure_r, .package = "pak")
    expect_true(env$install_fluvgeo_packages())
    expect_identical(checks, 4L) # known pure-R sources need no compiler
    local_mocked_bindings(packageDescription = function(...) list(Version = "1", RemoteSha = "wrong"), .package = "utils")
    expect_error(env$install_fluvgeo_packages(), "requested RegionalCurve revision")
    bad <- .fg_plan(refs); bad$ref[1L] <- "FluvialGeomorph/RegionalCurve"
    expect_error(env$fg_check_plan(bad, refs), "preserve the requested RegionalCurve pin")
    bad$status[1L] <- "FAILED"
    expect_error(env$fg_check_plan(bad, refs), "unavailable/incompatible")
})

test_that("missing build tools fails a real compile check before FG installation", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.bootstrap_root, ...), .package = "here")
    env <- .fg_utils(); env$install_needed_packages <- function(...) TRUE
    local_mocked_bindings(has_build_tools = function(debug) {expect_true(debug); FALSE}, .package = "pkgbuild")
    expect_error(env$fg_check_build_tools(), "organization-approved Rtools")
    env$requireNamespace <- function(...) FALSE
    expect_error(.bootstrap()$fg_cran_repository(NA_character_), "single HTTPS")
    bridge <- .bootstrap(); bridge$requireNamespace <- function(...) FALSE
    expect_error(bridge$fg_bridge_preflight(), "install-from-file")
})

test_that("helper installation passes one user target with multiple R search libraries", {
    local_mocked_bindings(i_am = function(...) NULL, here = function(...) file.path(.bootstrap_root, ...), .package = "here")
    target <- withr::local_tempdir()
    withr::local_libpaths(c(target, .libPaths()))
    expect_gt(length(.libPaths()), 1L)
    env <- .fg_utils()
    env$loadNamespace <- function(...) TRUE
    local_mocked_bindings(pkg_install = function(pkg, lib, ...) {
        expect_identical(pkg, "pkgbuild")
        expect_identical(lib, normalizePath(target, winslash = "/"))
        # Model pak versions that assign lib directly into a seven-row plan.
        plan <- data.frame(package = letters[1:7])
        plan$library <- lib
        expect_true(all(plan$library == lib))
        TRUE
    }, .package = "pak")
    expect_true(env$install_needed_packages("pkgbuild"))
    local_mocked_bindings(pkg_install = function(...) stop("original helper installation failure"), .package = "pak")
    expect_error(env$install_needed_packages("pkgbuild"), "original helper installation failure")
})

test_that("installer diagnostics include runtime/library details without identity or environment dumps", {
    env <- .bootstrap()
    withr::local_envvar(FG_TEST_SECRET = "do-not-print-environment-secret")
    env$Sys.info <- function() c(sysname = "Windows", release = "do-not-print-os-release", version = "do-not-print-os-build",
                                machine = "test-machine", nodename = "do-not-print-host",
                                user = "do-not-print-user")
    messages <- character()
    withCallingHandlers(env$fg_install_session_info(), message = function(m) {
        messages <<- c(messages, conditionMessage(m))
        invokeRestart("muffleMessage")
    })
    output <- paste(messages, collapse = "\n")
    for (field in c("R version:", "R platform:", "architecture:",
                    "OS family:", "Native libcurl available:", "R library search count:",
                    "writable:", "Package pak:", "namespace loaded:"))
        expect_match(output, field, fixed = TRUE)
    expect_false(grepl("do-not-print", output, fixed = TRUE))
    env$find.package <- function(...) character()
    expect_message(env$fg_install_package_info("missing-helper"), "not installed")
    env$find.package <- function(...) tempdir()
    env$read.dcf <- function(...) stop("corrupt metadata")
    expect_message(env$fg_install_package_info("corrupt-helper"), "metadata unreadable")
})

test_that("shareable logs filter native stdout and conditions before writing to disk", {
    env <- .bootstrap()
    withr::local_envvar(c(USERNAME = "share-user", COMPUTERNAME = "share-host", USERDOMAIN = "share-domain"))
    err <- suppressWarnings(tryCatch(env$fg_install_log({
        cat("compiler -IC:/Users/share-user/include/foo.h failed\n")
        cat("command 'C:\\Program Files\\Private Tools\\tool.exe'\n")
        cat("network \\\\share-host\\private\\foo and /home/share-user/private/foo\n")
        message("here() starts at C:/Users/share-user/Private Workspace/Restricted Project")
        message("connection to 10.11.12.13 failed")
        message("share-user on share-host in share-domain")
        message("Authorization: Bearer private-credential")
        warning("download https://user:private-password@cran.rstudio.com/src/contrib/file?token=private-token failed with HTTP 403")
        message("mirror https://mirror.internal.example/private?secret=private-secret unavailable")
        stop("compile failed in 'C:/Users/share-user/Private Workspace/foo.c'")
    }), error = identity))
    path <- sub(".*Installer log: ", "", conditionMessage(err))
    log <- paste(readLines(path), collapse = "\n")
    for (private in c("share-user", "share-host", "share-domain", "private-credential",
                       "private-password", "private-token", "private-secret", "mirror.internal.example",
                       "10.11.12.13"))
        expect_false(grepl(private, log, fixed = TRUE), info = private)
    expect_false(grepl(path, log, fixed = TRUE))
    expect_match(log, "https://cran.rstudio.com/src/contrib/file", fixed = TRUE)
    expect_match(log, "HTTP 403", fixed = TRUE)
    expect_match(log, "compile failed", fixed = TRUE)
    expect_match(log, "C:/Users/[user]/Private Workspace/foo.c", fixed = TRUE)
    expect_match(log, "Private Tools", fixed = TRUE)
    expect_identical(sink.number(), 0L)
})
