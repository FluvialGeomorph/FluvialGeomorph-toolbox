.capture_root <- normalizePath(test_path("..", ".."), winslash = "/")

test_that("test graphs render to PNG without using the interactive device", {
    env <- new.env(parent = globalenv())
    sys.source(file.path(.capture_root, "install/runtime-info.R"), env)
    directory <- withr::local_tempdir()
    receipt <- file.path(directory, "runtime.json")
    writeLines("blank/LongitudinalProfileCompare", file.path(directory, ".fg-case"))
    withr::local_envvar(c(FG_ROLLOUT_RECEIPT = receipt))
    withr::local_options(list(device = function(...) stop("Interactive device opened")))
    env$fg_session_info <- function() list(case_id = "blank/LongitudinalProfileCompare")
    env$fg_record_settings("m", "")
    before <- grDevices::dev.cur()
    plot <- ggplot2::ggplot(data.frame(x = 1:3, Z = c(1.1, 2.2, 3.3)),
        ggplot2::aes(x, Z)) + ggplot2::geom_line() +
        ggplot2::labs(y = "Elevation (meters)")
    env$fg_print_plot(plot)
    actual <- jsonlite::fromJSON(receipt)
    expect_identical(actual$vertical_datum, "")
    expect_identical(actual$vert_units, "m")
    expect_identical(actual$ylabel, "Elevation (meters)")
    expect_equal(actual$series$Z, c(1.1, 2.2, 3.3))
    expect_gt(file.info(file.path(directory, "plot.png"))$size, 1000)
    expect_identical(grDevices::dev.cur(), before)
    expect_identical(actual$image_sha256,
        digest::digest(file = file.path(directory, "plot.png"), algo = "sha256", serialize = FALSE))
})

test_that("ordinary graph execution still prints normally", {
    env <- new.env(parent = globalenv())
    sys.source(file.path(.capture_root, "install/runtime-info.R"), env)
    withr::local_envvar(c(FG_ROLLOUT_RECEIPT = ""))
    printed <- NULL
    env$print <- function(x) printed <<- x
    env$fg_print_plot("ordinary plot sentinel")
    expect_identical(printed, "ordinary plot sentinel")
})
