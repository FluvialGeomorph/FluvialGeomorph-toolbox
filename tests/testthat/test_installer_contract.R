.installer_root <- getOption("fg.harness.root", normalizePath(test_path("..",".."),winslash="/"))
.installer_utils <- function() {
  env <- new.env(parent=globalenv())
  sys.source(file.path(.installer_root,"install/FG_utils.R"),env)
  env
}
test_that("legacy installer never upgrades or installs into an active library", {
  local_mocked_bindings(i_am=function(...)NULL,here=function(...)file.path(.installer_root,...),.package="here")
  local_mocked_bindings(install.packages=function(...)stop("Unexpected download"),
                       update.packages=function(...)stop("Unexpected upgrade"),.package="utils")
  env <- .installer_utils();calls <- 0L
  env$fg_qualified_runtime <- function(required=FALSE){expect_true(required);calls<<-calls+1L;invisible(list())}
  expect_message(expect_true(env$install_fluvgeo_packages(FALSE)),"Qualified runtime")
  expect_equal(calls,1L)
  expect_error(env$install_fluvgeo_packages(TRUE),"NEW directory")
  expect_equal(calls,1L)
  env$load_packages<-function(x)expect_identical(x,c("sf","terra"))
  expect_no_error(env$install_needed_packages(c("sf","terra")))
})
test_that("ArcGIS installer preserves output list and forwards reinstall", {
  local_mocked_bindings(i_am=function(...)NULL,here=function(...)file.path(.installer_root,...),.package="here")
  env<-new.env(parent=globalenv());sys.source(file.path(.installer_root,"install/Install_FG_R.R"),env)
  flags<-list()
  env$source<-function(...)NULL
  env$install_fluvgeo_packages<-function(force){flags[[length(flags)+1L]]<<-force}
  outputs<-list(sentinel="unchanged")
  expect_identical(env$tool_exec(list(FALSE),outputs),outputs)
  expect_identical(env$tool_exec(list(TRUE),outputs),outputs)
  expect_identical(flags,list(FALSE,TRUE))
})
test_that("qualified runtime rejects missing, incompatible and changed deployments", {
  withr::local_libpaths(.libPaths())
  requireNamespace("jsonlite");requireNamespace("digest")
  env<-new.env(parent=globalenv());sys.source(file.path(.installer_root,"install/qualified-library.R"),env)
  withr::local_envvar(c(FG_ROLLOUT_BUNDLE="",FG_ROLLOUT_RECEIPT=""))
  expect_null(env$fg_qualified_runtime(FALSE))
  expect_error(env$fg_qualified_runtime(TRUE),"qualified bundle")
  root<-withr::local_tempdir();dir.create(file.path(root,"library"))
  packages<-c("fluvgeo","RegionalCurve","fluvgeodata")
  for(p in packages)dir.create(file.path(root,"library",p))
  writeLines("{}",file.path(root,"renv.lock"))
  manifest<-list(schema_version=1L,bundle_id="test-bundle",r_version=as.character(getRversion()),platform=R.version$platform,
    lock_sha256=digest::digest(file=file.path(root,"renv.lock"),algo="sha256"),
    config=list(packages=setNames(lapply(packages,function(p)list(sha=strrep("a",40))),packages)))
  save<-function()jsonlite::write_json(manifest,file.path(root,"bundle.json"),auto_unbox=TRUE)
  save();Sys.setenv(FG_ROLLOUT_BUNDLE=root)
  env$find.package<-function(p)file.path(root,"library",p)
  # Unit fixture has no real namespaces; real installed cases verify these.
  env$loadedNamespaces<-function()character()
  local_mocked_bindings(packageDescription=function(p,...)list(Package=p,Version="1.0",RemoteSha=strrep("a",40)),.package="utils")
  expect_identical(env$fg_qualified_runtime(TRUE)$bundle_id,"test-bundle")
  env$loadedNamespaces<-function()"base"
  expect_no_error(env$fg_qualified_runtime(TRUE))
  env$loadedNamespaces<-function()"testthat"
  expect_error(env$fg_qualified_runtime(TRUE),"outside the qualified runtime")
  env$loadedNamespaces<-function()character()
  manifest$r_version<-"0.0";save();expect_error(env$fg_qualified_runtime(TRUE),"R version/platform")
  manifest$r_version<-as.character(getRversion());save()
  env$find.package<-function(p)root
  expect_error(env$fg_qualified_runtime(TRUE),"different fluvgeo")
  env$find.package<-function(p)file.path(root,"library",p)
  writeLines("tampered",file.path(root,"renv.lock"))
  expect_error(env$fg_qualified_runtime(TRUE),"lock changed")
})

test_that("installation diagnostics do not expose environment secrets", {
  env<-new.env(parent=globalenv());sys.source(file.path(.installer_root,"install/Install_R_info.R"),env)
  withr::local_envvar(c(FG_TEST_SECRET="diagnostic-must-not-print-this"))
  output<-capture.output(expect_identical(env$tool_exec(list(),list(sentinel=1)),list(sentinel=1)))
  expect_false(any(grepl("diagnostic-must-not-print-this|FG_TEST_SECRET",output)))
  expect_true(any(grepl("platform",output)))
})

test_that("qualified sessions reject source from a different toolbox copy", {
  root<-withr::local_tempdir();dir.create(file.path(root,"toolbox"))
  withr::local_envvar(c(FG_ROLLOUT_BUNDLE=root))
  local_mocked_bindings(i_am=function(...)NULL,here=function(...)file.path(.installer_root,...),.package="here")
  expect_error(.installer_utils(),"Toolbox source is outside")
})

test_that("a delivered bundle cannot silently fall back when launcher settings disappear", {
  root<-withr::local_tempdir();toolbox<-file.path(root,"toolbox");dir.create(toolbox)
  writeLines("{}",file.path(root,"bundle.json"))
  withr::local_envvar(c(FG_ROLLOUT_BUNDLE=""))
  local_mocked_bindings(i_am=function(...)NULL,here=function(...)file.path(toolbox,...),.package="here")
  expect_error(.installer_utils(),"bundled toolbox requires Start-FGArcGISPro")
})
