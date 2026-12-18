# Read-only validation of the Level 1 parameter definitions and external links.
# Run from the toolbox root: Rscript --vanilla tests/check-level-1-atbx.R
main <- function() {
    if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Install jsonlite first.")
    archive <- normalizePath("FluvialGeomorph.atbx", mustWork = TRUE)
    entries <- utils::unzip(archive, list = TRUE)$Name
    destination <- tempfile("level1-atbx-read-")
    dir.create(destination)
    on.exit(unlink(destination, recursive = TRUE), add = TRUE)
    surveys <- c(paste0("flowline_points_", 1:4), paste0("xs_points_", 1:4),
                 paste0("survey_name_", 1:4))
    tools <- list(
        LevelOneReportb = list(script = "_Level_1_Report_b.R",
            prefix = c("stream", "flowline_fc", "xs_dimensions_fc", surveys,
                "features_fc", "channel_fc", "floodplain_fc", "dem", "show_xs_map",
                "profile_units", "aerial", "elevation", "xs_label_freq",
                "exaggeration", "extent_factor", "output_dir", "output_format")),
        LongitudinalProfileCompare = list(script = "_Longitudinal_Profile_Compare.R",
            prefix = c("stream", paste0("flowline_points_", 1:4),
                paste0("survey_name_", 1:4), "features_fc", "profile_units")),
        XSComparePlotL1 = list(script = "_XS_Compare_Plot_L1.R",
            prefix = c("stream", "xs_number", paste0("xs_points_", 1:4),
                paste0("survey_name_", 1:4), "extent")),
        XSMetricsPlotL1 = list(script = "_XS_Metrics_Plot_L1.R",
            prefix = c("xs_dimensions_fc", "features_fc", "label_xs", "xs_label_freq",
                "profile_units")))
    problems <- character()
    for (name in names(tools)) {
        spec <- tools[[name]]
        paths <- paste0(name, ".tool/", c("tool.content", "tool.script.execute.link",
                                          "tool.script.execute.R"))
        utils::unzip(archive, files = intersect(paths, entries), exdir = destination)
        content <- jsonlite::fromJSON(file.path(destination, paths[[1]]), simplifyVector = FALSE)
        expected <- c(spec$prefix, "vert_units", "vertical_datum")
        if (!identical(names(content$params), expected)) {
            problems <- c(problems, paste0(name, ": preserve the ", length(spec$prefix),
                " existing inputs and append vert_units, vertical_datum in that order."))
        } else {
            for (parameter in c("vert_units", "vertical_datum")) {
                p <- content$params[[parameter]]
                if (!identical(p$type, "optional") || !identical(p$datatype$type, "GPString") ||
                    (!is.null(p$direction) && !identical(tolower(p$direction), "input")))
                    problems <- c(problems, paste(name, parameter, "must be Optional / Input / single String."))
            }
            units <- content$params$vert_units
            datum <- content$params$vertical_datum
            choices <- vapply(units$domain$items, function(x) x$value, character(1))
            if (!identical(units$value, "ft") || !setequal(choices, c("ft", "m")))
                problems <- c(problems, paste(name, "must default to ft with the ft/m value list."))
            if (!identical(datum$value, "NAVD88") || !is.null(datum$domain))
                problems <- c(problems, paste(name, "datum must default to NAVD88 with no filter."))
        }
        if (paths[[2]] %in% entries) {
            link <- gsub("\\", "/", trimws(paste(readLines(file.path(destination, paths[[2]]),
                                                         warn = FALSE), collapse = "")), fixed = TRUE)
            if (!identical(link, paste0("../../report/", spec$script)))
                problems <- c(problems, paste(name, "must link to the matching relative report script."))
        } else problems <- c(problems, paste(name, "requires an external script link."))
        if (paths[[3]] %in% entries)
            problems <- c(problems, paste(name, "must not contain an embedded R execution script."))
        resource_path <- paste0(name, ".tool/tool.content.rc")
        utils::unzip(archive, files = resource_path, exdir = destination)
        resources <- jsonlite::fromJSON(file.path(destination, resource_path), simplifyVector = FALSE)
        for (parameter in c("vert_units", "vertical_datum")) {
            for (field in c("displayname", "description")) {
                key <- sub("^\\$rc:", "", content$params[[parameter]][[field]])
                if (length(key) != 1L || !key %in% names(resources$map) || !nzchar(resources$map[[key]]))
                    problems <- c(problems, paste(name, parameter, "has unresolved help text."))
            }
        }
    }
    for(name in c("InstallFGRpackages","RInstallInfo")) {
        script <- if(name=="InstallFGRpackages")"Install_FG_R.R" else "Install_R_info.R"
        link <- paste0(name,".tool/tool.script.execute.link")
        if(!link %in% entries) {problems<-c(problems,paste(name,"requires an external script link."));next}
        utils::unzip(archive,files=link,exdir=destination)
        target<-gsub("\\","/",trimws(readLines(file.path(destination,link),warn=FALSE)),fixed=TRUE)
        if(!identical(target,paste0("../../install/",script)) || !file.exists(file.path("install",script)))
            problems<-c(problems,paste(name,"has an invalid external install script."))
        if(paste0(name,".tool/tool.script.execute.R") %in% entries)
            problems<-c(problems,paste(name,"must not contain a stale embedded R script."))
        if(name=="InstallFGRpackages") {
            content_path<-paste0(name,".tool/tool.content")
            utils::unzip(archive,files=content_path,exdir=destination)
            definition<-jsonlite::fromJSON(file.path(destination,content_path),simplifyVector=FALSE)
            if(!identical(names(definition$params),c("reinstall", "developer_tests", "cran_repository")) ||
               !identical(definition$params$reinstall$datatype$type,"GPBoolean") ||
               !identical(definition$params$reinstall$value,"false"))
                problems<-c(problems,"Installer must preserve reinstall first with its false default.")
            developer <- definition$params$developer_tests
            if (!identical(developer$type, "optional") || !identical(developer$datatype$type, "GPBoolean") || !identical(developer$value, "false"))
                problems <- c(problems, "Developer test data must be optional and default false.")
            repository <- definition$params$cran_repository
            if (!identical(repository$type, "optional") || !identical(repository$direction, "in") ||
                !identical(repository$datatype$type, "GPString") ||
                !identical(repository$value, "https://cran.rstudio.com"))
                problems <- c(problems, "CRAN repository must be appended Optional / Input / String with Posit default.")
            rc_path <- paste0(name, ".tool/tool.content.rc")
            utils::unzip(archive, files = rc_path, exdir = destination)
            rc <- jsonlite::fromJSON(file.path(destination, rc_path), simplifyVector = FALSE)
            for (field in c("displayname", "description")) {
                key <- sub("^\\$rc:", "", repository[[field]])
                if (length(key) != 1L || !key %in% names(rc$map) || !nzchar(rc$map[[key]]))
                    problems <- c(problems, "CRAN repository help must resolve.")
            }
        }
    }
    for (name in c("RInstallInfo", "TestElevationReports")) {
        path <- paste0(name, ".tool/tool.content")
        utils::unzip(archive, files = path, exdir = destination)
        definition <- jsonlite::fromJSON(file.path(destination, path), simplifyVector = FALSE)
        output <- if (name == "RInstallInfo") "runtime_info" else "test_results"
        if (!identical(definition$params[[output]]$type, "derived") ||
            !identical(definition$params[[output]]$direction, "out"))
            problems <- c(problems, paste(name, "requires its derived output."))
    }
    path <- "TestElevationReports.tool/tool.script.execute.link"
    utils::unzip(archive, files = path, exdir = destination)
    if (!identical(trimws(readLines(file.path(destination, path), warn = FALSE)),
                   "../../install/Test_Elevation_Reports.py"))
        problems <- c(problems, "Test Elevation Reports must link to its external Python script.")
    if (length(problems)) {
        cat(paste(problems, collapse = "\n"), "\n")
        cat("Toolbox definition validation failed. Archive was not modified.\n")
        return(1L)
    }
    cat("All four Level 1 definitions and installation/test tool links and outputs pass.\n")
    cat("Confirm active execution code and smoke-test in licensed ArcGIS Pro separately.\n")
    0L
}
quit(status = main())
