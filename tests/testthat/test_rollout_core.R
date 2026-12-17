.core_root <- getOption("fg.harness.root", normalizePath(test_path("..", ".."), winslash = "/"))
.core <- new.env(parent = globalenv());sys.source(file.path(.core_root, "tests/harness/core.R"), .core)

test_that("failed and timed-out children do not pass", {
    directory <- withr::local_tempdir()
    result <- .core$fg_step("failure", function() stop("expected child failure"), list(), directory, timeout = 30)
    expect_identical(result$status, "FAIL")
    expect_true(file.exists(file.path(directory, result$log)))
    result <- .core$fg_step("timeout", function() Sys.sleep(10), list(), directory, timeout = 1)
    expect_identical(result$status, "FAIL")
})

test_that("recorded logs redact credentials and personal roots", {
    withr::local_envvar(c(FG_TEST_PAT = "fake-test-token-123"))
    result <- .core$fg_redact(c("fake-test-token-123", "https://example:fakepassword@example.org/path", path.expand("~")))
    expect_false(any(grepl("fake-test-token|fakepassword", result)))
    expect_false(any(result == path.expand("~")))
})

test_that("fixture hashing detects changed inputs", {
    root <- withr::local_tempdir();writeLines("original", file.path(root, "input.txt"))
    before <- .core$fg_payloads(root)
    writeLines("changed", file.path(root, "input.txt"))
    expect_false(identical(before, .core$fg_payloads(root)))
})
