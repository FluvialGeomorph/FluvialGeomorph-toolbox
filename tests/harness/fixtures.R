fg_select_report_sections <- function(data, sections) {
  for (name in c("xs_50", "xs_50_dims_L1", "xs_50_dims_L2", "xs_50_dims_L3")) {
    x <- data[[name]]
    fg_assert(!is.null(x) && "Seq" %in% names(x), paste("Required Reports sections missing:", name))
    data[[name]] <- x[x$Seq %in% sections, ]
    fg_assert(identical(sort(as.numeric(data[[name]]$Seq)), sections), paste("Missing Reports sections:", name))
  }
  data
}

fg_prepare_fixtures <- function(directory, source_info, units = c("ft", "m"), reports = FALSE) {
  fg_assert(length(units) > 0L && all(units %in% c("ft", "m")) && !anyDuplicated(units), "Choose supported fixture units.")
  fg_assert(!reports || identical(units, "ft"), "Reports baseline uses native feet only.")
  fg_assert(!dir.exists(directory), "Fixture destination already exists.")
  fg_assert(isTRUE(sf::st_drivers()$write[match("OpenFileGDB", sf::st_drivers()$name)]), "GDAL OpenFileGDB write capability is required for disposable fixtures.")
  dir.create(directory, recursive = TRUE)
  years <- c("2016", "2010", "2006")
  source <- setNames(lapply(years, function(y) {
    p <- system.file("extdata", paste0("y", y, "_R1.gdb"), package = "fluvgeodata")
    fg_assert(nzchar(p) && dir.exists(p), "Complete fluvgeodata GDB fixtures are required.")
    p
  }), years)
  layers <- c("flowline", "flowline_points", "xs_50_points")
  data <- lapply(source, function(p) setNames(lapply(layers, function(n) sf::st_read(p, n, quiet = TRUE)), layers))
  for (n in c("xs_50_dims_L1", "features", "channel_103", "floodplain_112"))
    data[[1]][[n]] <- sf::st_read(source[[1]], n, quiet = TRUE)
  if (reports) {
    for (n in c("xs_50", "xs_50_dims_L2", "xs_50_dims_L3"))
      data[[1]][[n]] <- sf::st_read(source[[1]], n, quiet = TRUE)
    required <- c("xs_50", "xs_50_dims_L2", "xs_50_dims_L3", "banklines",
                  "riffle_channel_dims_L2", "riffle_channel_points", "riffle_floodplain_points")
    fg_assert(all(required %in% sf::st_layers(source[[1]])$name), "Required legacy Reports layers are missing.")
    for (p in source[-1]) fg_assert(all(c("riffle_channel_points", "riffle_floodplain_points") %in%
      sf::st_layers(p)$name), "Required historical riffle points are missing.")
  }
  fg_assert(all(vapply(data, function(x) nrow(x$flowline_points) == 2205L && nrow(x$xs_50_points) == 21248L, logical(1))), "Legacy survey fixture counts changed; review provenance.")
  fg_assert(nrow(data[[1]]$xs_50_dims_L1) == 128L, "Expected 128 legacy cross sections.")
  # The backend dimensions validator requires a contiguous Seq interval.
  # Preserve original identifiers instead of renumbering separated sections.
  sections <- c(63, 64, 65)
  dem <- fluvgeo::gdb_raster2SpatRast(file.path(source[[1]], "dem_2016_hydro_50"))
  # Original packages are read-only. Each unit case is a new test-only project;
  # only native vertical fields change, never stationing or feet working fields.
  result <- list()
  for (unit in units) {
    folder <- file.path(directory, if (unit == "ft") "feet" else "meters")
    dir.create(folder)
    multiplier <- if (unit == "m") 0.3048 else 1
    paths <- list(); expected <- list(flowline = numeric(), sections = numeric())
    for (y in years) {
      d <- data[[y]]
      d$flowline_points$Z <- d$flowline_points$Z * multiplier
      d$xs_50_points$DEM_Z <- d$xs_50_points$DEM_Z * multiplier
      if ("Z" %in% names(d$xs_50_points)) d$xs_50_points$Z <- d$xs_50_points$Z * multiplier
      d$xs_50_points <- d$xs_50_points[d$xs_50_points$Seq %in% sections, ]
      if (y == years[[1]]) {
        d$xs_50_dims_L1$Z <- d$xs_50_dims_L1$Z * multiplier
        # Keep the legacy working fields: they are already feet.
        # This is a reporting fixture, not a new scientific dimensions producer.
        d$xs_50_dims_L1 <- d$xs_50_dims_L1[d$xs_50_dims_L1$Seq %in% sections, ]
        if (reports) d <- fg_select_report_sections(d, sections)
      }
      gdb <- file.path(folder, paste0("survey-", y, ".gdb"))
      dir.create(gdb)
      original_files <- list.files(source[[y]], full.names = TRUE, all.files = TRUE, no.. = TRUE)
      original_files <- original_files[!grepl("[.]lock$", original_files)]
      fg_assert(all(file.copy(original_files, gdb, recursive = TRUE)), "Cannot copy source GDB into disposable project.")
      # Keep untouched annotation/terrain layers byte-for-byte. In particular,
      # their undefined M ordinates need no lossy round-trip through GDAL.
      for (n in intersect(names(d), c("flowline_points", "xs_50_points", "xs_50", "xs_50_dims_L1", "xs_50_dims_L2", "xs_50_dims_L3"))) {
        sf::st_write(d[[n]], gdb, layer = n, driver = "OpenFileGDB",
                     layer_options = c("FEATURE_DATASET=feature_dataset",
                       paste0("GEOMETRY_NAME=", attr(d[[n]], "sf_column"))),
                     delete_layer = TRUE, quiet = TRUE)
        reread <- sf::st_read(gdb, n, quiet = TRUE)
        fg_assert(identical(names(d[[n]]), names(reread)), paste("Fixture field names changed:", n))
        if (reports) {
          before <- sf::st_drop_geometry(d[[n]])
          after <- sf::st_drop_geometry(reread)
          fg_assert(isTRUE(all.equal(before, after, check.attributes = FALSE, tolerance = 0)), paste("Fixture values changed:", n))
          fg_assert(identical(lapply(before, typeof), lapply(after, typeof)), paste("Fixture field types changed:", n))
        }
      }
      paths[[y]] <- gdb
      expected$flowline <- c(expected$flowline, d$flowline_points$Z)
      expected$sections <- c(expected$sections, d$xs_50_points$DEM_Z[d$xs_50_points$Seq == 64])
      if (y == years[[1]]) {
        expected$raw_metrics <- range(d$xs_50_dims_L1$Z)
        expected$smoothed <- range(d$xs_50_dims_L1$Z_smooth * multiplier)
        expected$metric_series <- as.list(d$xs_50_dims_L1$Z)
        expected$smoothed_series <- as.list(d$xs_50_dims_L1$Z_smooth * multiplier)
      }
    }
    expected$flowline_series <- as.list(expected$flowline)
    expected$sections_series <- as.list(expected$sections)
    expected$flowline <- range(expected$flowline); expected$sections <- range(expected$sections)
    raster <- file.path(folder, "native-dem.tif")
    terra::writeRaster(dem * multiplier, raster, overwrite = FALSE, datatype = "FLT8S")
    result[[unit]] <- list(gdbs = lapply(paths, function(p) paste0(if (unit == "ft") "feet/" else "meters/", basename(p))),
                           dem = paste0(if (unit == "ft") "feet/" else "meters/", basename(raster)), expected = expected)
  }
  hashes <- fg_payloads(directory)
  m <- list(schema_version = 1L, source = source_info, sections = sections,
            source_rows = list(flowline = 2205L, station_points = 21248L, dimensions = 128L),
            vertical_reference = "Test declaration; source datum is not inferred or transformed",
            profile = if (reports) "Reports native feet baseline" else "Level 1 elevation scenarios",
            units = result, payloads = lapply(names(hashes), function(p) list(path = p, sha256 = hashes[[p]])))
  fg_write_json(m, file.path(directory, "fixtures.json"))
  m
}
fg_case_inputs <- function(fixtures, tool, unit, datum, output) {
  m <- fg_json(file.path(fixtures, "fixtures.json")); f <- m$units[[unit]]
  fc <- function(y, layer) file.path(fixtures, f$gdbs[[y]], "feature_dataset", layer)
  if (tool == "XSMetricsPlotL1") args <- list(fc("2016", "xs_50_dims_L1"), fc("2016", "features"), TRUE, 1, "feet")
  if (tool == "XSComparePlotL1") args <- c(list("Cole Creek R1", 64), lapply(c("2016","2010","2006"), function(y) fc(y,"xs_50_points")), list(NULL,"2016","2010","2006",NULL,"all"))
  if (tool == "LongitudinalProfileCompare") args <- c(list("Cole Creek R1"), lapply(c("2016","2010","2006"), function(y) fc(y,"flowline_points")), list(NULL,"2016","2010","2006",NULL,fc("2016","features"),"feet"))
  if (tool == "LevelOneReportb") args <- c(list("Cole Creek R1",fc("2016","flowline"),fc("2016","xs_50_dims_L1")),
    lapply(c("2016","2010","2006"), function(y) fc(y,"flowline_points")), list(NULL),
    lapply(c("2016","2010","2006"), function(y) fc(y,"xs_50_points")), list(NULL,"2016","2010","2006",NULL,
    fc("2016","features"),fc("2016","channel_103"),fc("2016","floodplain_112"),file.path(fixtures,f$dem),
    TRUE,"feet",FALSE,FALSE,1,10,1.2,output,"word_document"))
  if (!(unit == "ft" && identical(datum,"NAVD88"))) args <- c(args, list(unit,datum))
  args
}
