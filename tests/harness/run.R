args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args) %% 2L == 0L)
opts <- list();for(i in seq(1,length(args),by=2)) opts[[sub("^--","",args[[i]])]] <- c(opts[[sub("^--","",args[[i]])]],args[[i+1]])
root <- normalizePath(opts$root,mustWork=TRUE)
for(p in c("jsonlite","digest","callr")) if(!requireNamespace(p,quietly=TRUE)) stop("Missing developer prerequisite: ",p)
source(file.path(root,"tests/harness/core.R"));source(file.path(root,"tests/harness/environment.R"))
fg_assert(!fg_inside(opts$output,root) && !identical(normalizePath(opts$output,winslash="/",mustWork=FALSE),root),"Run output must be outside the repository.")
output <- fg_owned_directory(opts$output,create=TRUE)
profile <- opts$profile;timeout <- as.numeric(opts$timeout %||% "1800")
verified_bundle <- if(is.null(opts$bundle)) NULL else fg_validate_payloads(opts$bundle)
identity <- if(is.null(verified_bundle)) fg_identity(root) else verified_bundle$identity
record <- list(schema_version=1L,profile=profile,started_utc=fg_time(),identity=identity,results=list())
add <- function(step) {record$results[[length(record$results)+1L]] <<- step;cat(step$id,step$status,"\n");step}
artifacts <- function(folder) {
  files <- list.files(folder,recursive=TRUE,all.files=TRUE,no..=TRUE,full.names=FALSE)
  files <- files[!dir.exists(file.path(folder,files)) & files != "result.json"]
  files <- files[!grepl("^(bundle|resolved-library|renv-project|source-toolbox)/|/fixture project/",files)]
  lapply(files,function(p)list(path=p,sha256=fg_sha(file.path(folder,p))))
}
failure <- tryCatch({
  if(profile == "offline") {
    libs <- .libPaths(); testroot <- root
    if(!is.null(opts$bundle)) {
      fg_assert(is.null(opts$`backend-source`),"A bundled test cannot load another backend source.")
      testroot <- file.path(opts$bundle,"toolbox");libs <- c(file.path(opts$bundle,"library"),.Library)
      m <- verified_bundle
      record$bundle_id <- m$bundle_id;record$lock_sha256<-m$lock_sha256;record$backend_sha<-m$config$packages$fluvgeo$sha
    }
    test <- add(fg_step("offline",function(root,backend,bundle){
      Sys.setenv(FG_ROLLOUT_BUNDLE=if(is.null(bundle))"" else bundle,FG_ROLLOUT_RECEIPT="")
      if(!is.null(backend)) pkgload::load_all(backend,quiet=TRUE)
      setwd(root);source("tests/check-level-1-elevation.R")
      env<-new.env(parent=globalenv());sys.source("tests/harness/core.R",env)
      options(fg.harness.root=root)
      r<-testthat::test_dir("tests/testthat",filter="^(installer_contract|rollout_core)$",reporter="summary",stop_on_failure=FALSE)
      s<-as.data.frame(r);stopifnot(!any(s$failed>0|s$error|s$skipped))
      # Read-only checker uses quit(), so it runs in a separate standard R child.
      callr::rscript("tests/check-level-1-atbx.R",stdout="|")
      list(passed=sum(s$passed),failed=sum(s$failed),skipped=sum(s$skipped))
    },list(root=testroot,backend=opts$`backend-source`,bundle=opts$bundle),output,timeout,libpath=libs))
    if(is.null(opts$python) || !file.exists(opts$python)) {
      add(list(id="python-unit",status="UNAVAILABLE",reason="Select a Python interpreter with pytest using -Python."))
    } else {
      shell <- processx::run(Sys.getenv("FG_TEST_PWSH"),c("-NoProfile","-Command","$PSVersionTable.PSVersion.ToString()"),
                            timeout=30,windows_hide_window=TRUE)
      record$software <- list(analyst_powershell_version=trimws(shell$stdout))
      py <- tryCatch(processx::run(opts$python,c("-m","pytest","-p","no:cacheprovider",file.path(testroot,"tests/unit_python"),"-q",
                 paste0("--junitxml=",file.path(output,"python-junit.xml"))),timeout=timeout,error_on_status=FALSE,
                 windows_hide_window=TRUE,cleanup_tree=TRUE,
                 env=c("current",PYTEST_DISABLE_PLUGIN_AUTOLOAD="1",PYTEST_ADDOPTS="",PYTHONDONTWRITEBYTECODE="1")),error=base::identity)
      if(inherits(py,"error"))stop(py)
      writeLines(fg_redact(c(py$stdout,py$stderr),c(output,root)),file.path(output,"python-unit.log"))
      ok <- py$status==0L && file.exists(file.path(output,"python-junit.xml"))
      if(ok){j<-xml2::read_xml(file.path(output,"python-junit.xml"));suites<-xml2::xml_find_all(j,"//testsuite")
        ok<-sum(as.numeric(xml2::xml_attr(suites,"tests")))>0 &&
          sum(as.numeric(xml2::xml_attr(suites,"failures")))==0 &&
          sum(as.numeric(xml2::xml_attr(suites,"errors")))==0 && sum(as.numeric(xml2::xml_attr(suites,"skipped")))==0}
      add(list(id="python-unit",status=if(ok)"PASS" else "FAIL"))
    }
  } else if(profile == "candidate-install") {
    config<-fg_config(opts$config);fg_assert(is.null(opts$`backend-source`),"Candidate installation never loads a source checkout.")
    frozen <- file.path(output,"source-toolbox");fg_snapshot_toolbox(root,frozen,identity)
    env<-add(fg_step("environment",function(root,output,config,lock,identity,seed){
      source(file.path(root,"tests/harness/core.R"));source(file.path(root,"tests/harness/environment.R"))
      fg_prepare_environment(root,output,config,lock,seed_installed=seed)
      source(file.path(root,"tests/harness/fixtures.R"))
      fg_prepare_fixtures(file.path(output,"bundle/fixtures"),config)
      m <- fg_package_bundle(root,output,config,identity)
      list(bundle_id=m$bundle_id,restored_from_lock=TRUE)
    },list(root=frozen,output=output,config=config,lock=opts$lock,identity=identity,
           seed=identical(opts$`seed-installed`,"true")),output,timeout))
    fg_assert(identical(env$status,"PASS"),"Candidate environment preparation failed; active libraries were not modified.")
    bundle<-file.path(output,"bundle");m<-fg_json(file.path(bundle,"bundle.json"))
    fg_assert(identical(m$bundle_id,env$value$bundle_id) && identical(m$bundle_id,fg_bundle_id(m)),"Prepared bundle identity differs.")
    record$bundle_id<-m$bundle_id;record$lock_sha256<-m$lock_sha256;record$backend_sha<-config$packages$fluvgeo$sha
    for(scenario in c("feet","meters","blank")) for(standard in c(FALSE,TRUE)) {
      id<-paste0("real-",scenario,if(standard)"-standard" else "")
      add(fg_step(id,function(bundle,scenario,directory,standard){
        .libPaths(c(file.path(bundle,"library"),.Library),include.site=FALSE)
        source(file.path(bundle,"toolbox/tests/harness/real-reports.R"))
        fg_real_case(bundle,scenario,directory,standard)
      },list(bundle=bundle,scenario=scenario,directory=file.path(output,id),standard=standard),output,timeout,
      libpath=c(file.path(bundle,"library"),.Library)))
    }
    # Library integrity is rechecked after real execution; no loaded package
    # is allowed to mutate the distributable payload.
    fg_validate_payloads(bundle)
  } else if(profile %in% c("arcgis-pro","live-install")) {
    m<-verified_bundle
    record$identity<-m$identity;record$bundle_id<-m$bundle_id;record$lock_sha256<-m$lock_sha256
    record$backend_sha<-m$config$packages$fluvgeo$sha
    if(is.null(opts$python) || !file.exists(opts$python)) {
      record$status<-"UNAVAILABLE";record$reason<-"Explicit licensed ArcGIS Pro Python executable is required."
    } else {
      pyout<-file.path(output,"licensed");dir.create(pyout)
      if(profile=="live-install") {
        tag<-opts$`release-tag`
        fg_assert(is.character(tag) && length(tag)==1L && nzchar(tag),"Specify -ReleaseTag for the exact published stable backend; latest is never selected implicitly.")
        encoded<-utils::URLencode(tag,reserved=TRUE)
        release<-jsonlite::fromJSON(paste0("https://api.github.com/repos/FluvialGeomorph/fluvgeo/releases/tags/",encoded))
        commit<-jsonlite::fromJSON(paste0("https://api.github.com/repos/FluvialGeomorph/fluvgeo/commits/",encoded))
        published<-fg_stable_release(release,commit$sha,m$config$packages$fluvgeo$sha,tag)
        record$stable_tag<-published$tag
      }
      script<-file.path(opts$bundle,"toolbox/tests/arcgis_pro/run.py")
      pyargs<-c(script,"--bundle",opts$bundle,"--output",pyout,if(profile=="live-install")"--live")
      x<-tryCatch(processx::run(opts$python,pyargs,timeout=timeout,error_on_status=FALSE,
                               windows_hide_window=TRUE,cleanup_tree=TRUE,
                               env=c("current",PYTHONDONTWRITEBYTECODE="1")),error=base::identity)
      if(inherits(x,"error")) stop(x)
      writeLines(fg_redact(c(x$stdout,x$stderr),c(opts$bundle,output)),file.path(output,"licensed.log"))
      result<-fg_json(file.path(pyout,"licensed.json"))
      fg_assert(x$status == 0L || !identical(result$status,"PASS"),"Licensed process failed despite a passing summary.")
      record$status<-result$status;record$cases<-result$cases;record$software<-result$software
      record$fixture_payloads_unchanged<-result$fixture_payloads_unchanged
      record$stable_release_verified<-identical(profile,"live-install") && identical(result$status,"PASS")
    }
  } else if(profile=="release") {
    x<-fg_release_gate(opts$bundle,opts$evidence,opts$review,opts$`backend-check`,
                       distribution=identical(opts$distribution,"true"),live=opts$live)
    record$status<-x$status;record$gate<-x
  } else stop("Unknown profile.")
  # Tests must not add bytecode, pytest caches or other files to a delivered
  # toolbox/library. A profile cannot pass after mutating its input bundle.
  if(!is.null(opts$bundle)) fg_validate_payloads(opts$bundle)
  if(profile=="release" && identical(record$status,"PASS")) {
    record$gate$manifest_sha256<-fg_sha(file.path(opts$bundle,"bundle.json"))
    fg_write_json(record$gate,file.path(output,"qualification.json"))
  }
  NULL
},error=base::identity)
if(inherits(failure,"error")) {
  record$status<-"FAIL";record$reason<-fg_redact(conditionMessage(failure),c(root,output))
}
if(is.null(record$status)) {
  statuses<-vapply(record$results,`[[`,character(1),"status")
  record$status<-if(!length(statuses)||any(statuses=="FAIL"))"FAIL" else if(any(statuses!="PASS"))"UNAVAILABLE" else "PASS"
}
record$finished_utc<-fg_time()
# The candidate bundle has its own complete manifest; avoid duplicating the
# entire dependency library in the profile's small result artifact inventory.
all<-artifacts(output);record$artifacts<-Filter(function(x)!grepl("^(bundle|resolved-library|renv-project|source-toolbox)/|/fixture project/",x$path),all)
fg_write_json(record,file.path(output,"result.json"))
cat("Profile:",profile,"Status:",record$status,"\n")
if(!is.null(record$reason))cat(record$reason,"\n")
quit(status=if(identical(record$status,"PASS"))0L else if(identical(record$status,"UNAVAILABLE"))2L else 1L)
