fg_plot_assertions <- function(receipt, fixture, tool, unit, datum) {
  label <- paste(c(if (nzchar(datum)) datum, if (unit == "m") "meters" else "feet"), collapse = " ")
  if (tool == "XSMetricsPlotL1") {
    short <- paste(c(if (nzchar(datum)) datum, unit), collapse = " ")
    expected <- c(paste0("Elevation (",short,")"),paste0("Smoothed Elevation (",short,")"))
    fg_assert(all(expected %in% unlist(receipt$facets)), "Metrics facet elevation labels differ.")
    actual <- lapply(expected, function(n) unlist(receipt$ranges[[n]]))
    want <- lapply(c("raw_metrics","smoothed"), function(n) unlist(fixture$expected[[n]]))
    series <- lapply(expected,function(n)receipt$series[[n]])
    expected_series <- fixture$expected[c("metric_series","smoothed_series")]
  } else {
    fg_assert(identical(receipt$ylabel, paste0("Elevation (",label,")")), "Graph elevation label differs.")
    field <- if (tool == "LongitudinalProfileCompare") "Z" else "DEM_Z"
    actual <- list(unlist(receipt$ranges[[field]]))
    want <- list(unlist(fixture$expected[[if (field == "Z") "flowline" else "sections"]]))
    series <- list(receipt$series[[field]])
    expected_series <- list(fixture$expected[[if(field=="Z")"flowline_series" else "sections_series"]])
  }
  # Tolerance covers JSON double serialization, not a new science tolerance.
  fg_assert(all(vapply(seq_along(want), function(i) isTRUE(all.equal(actual[[i]],want[[i]],tolerance=1e-12)), logical(1))), "Graph native/working elevation range differs.")
  for(i in seq_along(series)) {
    fg_assert(length(series[[i]]) == length(expected_series[[i]]) &&
      sum(vapply(series[[i]],is.null,logical(1))) == sum(vapply(expected_series[[i]],is.null,logical(1))),
      "Graph elevation point/NoData counts differ.")
    fg_assert(isTRUE(all.equal(sort(unlist(series[[i]])),sort(unlist(expected_series[[i]])),tolerance=1e-12)),
              "Graph elevation series differs.")
  }
  TRUE
}
fg_real_case <- function(root, fixture_source, scenario, directory, standard = FALSE) {
  source(file.path(root, "tests/harness/core.R"))
  source(file.path(root, "tests/harness/fixtures.R"))
  source(file.path(root, "tests/harness/real-reports.R"))
  fg_runtime()
  setwd(root)
  previous_receipt <- Sys.getenv("FG_ROLLOUT_RECEIPT", unset = "")
  on.exit(Sys.setenv(FG_ROLLOUT_RECEIPT = previous_receipt), add = TRUE)
  fg_assert(rmarkdown::pandoc_available(), "Pandoc is required for real report qualification.")
  dir.create(directory, recursive=TRUE)
  unit <- if (scenario == "feet") "ft" else "m"
  datum <- switch(scenario, feet="NAVD88", meters="Test project reference", blank="")
  fixtures <- file.path(directory,"fixture project")
  fg_assert(dir.create(fixtures),"Cannot create disposable fixture copy.")
  fg_assert(all(file.copy(list.files(fixture_source,full.names=TRUE,all.files=TRUE,no..=TRUE),
                          fixtures,recursive=TRUE)),"Cannot copy fixtures.")
  f <- fg_json(file.path(fixtures,"fixtures.json"))$units[[unit]]
  tools <- if (standard) "LevelOneReportb" else fg_required_cases
  for (tool in tools) {
    case <- file.path(directory,if (standard) "standard" else tool);dir.create(case)
    writeLines(paste(scenario,tool,sep="/"),file.path(case,".fg-case"))
    receipt <- file.path(case,"runtime.json")
    Sys.setenv(FG_ROLLOUT_RECEIPT=receipt)
    script <- switch(tool, LevelOneReportb=if(standard) "_Level_1_Report.R" else "_Level_1_Report_b.R",
      LongitudinalProfileCompare="_Longitudinal_Profile_Compare.R", XSComparePlotL1="_XS_Compare_Plot_L1.R", XSMetricsPlotL1="_XS_Metrics_Plot_L1.R")
    env <- new.env(parent=globalenv());sys.source(file.path("report",script),env)
    args <- fg_case_inputs(fixtures,tool,unit,datum,case)
    if (standard) args <- args[-c(17,18)] # Standard API omits channel/floodplain.
    # Reports must enter knitr with no pre-opened device. A surrounding null
    # PDF intercepts the b report's composite figures and creates a false failure.
    if(tool != "LevelOneReportb") grDevices::pdf(NULL)
    # Only the interactive device is substituted; dataset/backend/report calls
    # remain real. Bridge tests call the registered tools; opt-in graph capture
    # writes directly to PNG rather than opening an interactive display.
    testthat::with_mocked_bindings(env$tool_exec(args,list()),
       dev.new=function(...)grDevices::pdf(NULL), .package="fluvgeo")
    if (tool == "LevelOneReportb") {
      doc <- file.path(case,paste0("Cole_Creek_R1_level_1_report",if(standard) "" else "_b",".docx"))
      fg_assert(file.exists(doc) && file.info(doc)$size > 1000, "Report output missing.")
      entries <- utils::unzip(doc,list=TRUE)$Name
      expected <- if(standard) 9L else 6L
      body <- xml2::read_xml(unz(doc,"word/document.xml"))
      fg_assert(sum(grepl("^word/media/",entries)) >= expected &&
        length(xml2::xml_find_all(body,"//*[local-name()='drawing']")) >= expected,
        "Report has missing embedded figures.")
    } else fg_plot_assertions(fg_json(receipt),f,tool,unit,datum)
    actual <- fg_json(receipt)
    fg_assert(identical(actual$vert_units,unit) && identical(actual$vertical_datum,datum), "Actual wrapper settings differ.")
  }
  before <- fg_json(file.path(fixtures,"fixtures.json"))$payloads
  for (p in before) fg_assert(identical(fg_sha(file.path(fixtures,p$path)),p$sha256),"A source fixture payload changed.")
  list(scenario=scenario,standard=standard,status="PASS")
}
