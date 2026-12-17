.core_root <- getOption("fg.harness.root",normalizePath(test_path("..",".."),winslash="/"))
.core <- new.env(parent=globalenv());sys.source(file.path(.core_root,"tests/harness/core.R"),.core)
.fake_release <- function() {
  root<-tempfile("fg-gate-");dir.create(root);withr::defer(unlink(root,recursive=TRUE),envir=parent.frame())
  bundle<-file.path(root,"bundle");dir.create(bundle)
  writeLines("{}",file.path(bundle,"renv.lock"));writeLines("payload",file.path(bundle,"runtime.txt"))
  hashes<-.core$fg_payloads(bundle)
  m<-list(schema_version=1L,identity=list(toolbox_sha=strrep("b",40),tree_sha256="tree",dirty=FALSE,archive_sha256="archive"),
    config=list(packages=list(fluvgeo=list(sha=strrep("a",40))),arcgis_binding=list(version="1.0")),
    lock_sha256=.core$fg_sha(file.path(bundle,"renv.lock")),r_version="4.6.0",platform="test",pandoc_version="3.8.3",
    payloads=lapply(names(hashes),function(p)list(path=p,sha256=hashes[[p]])))
  m$bundle_id<-.core$fg_bundle_id(m);.core$fg_write_json(m,file.path(bundle,"bundle.json"))
  artifact<-file.path(root,"proof.txt");writeLines("unit-test-only evidence",artifact)
  artifacts<-list(list(path="proof.txt",sha256=.core$fg_sha(artifact)))
  evidence<-character()
  for(profile in c("offline","candidate-install","arcgis-pro")){
    x<-list(profile=profile,status="PASS",identity=m$identity,bundle_id=m$bundle_id,lock_sha256=m$lock_sha256,
            backend_sha=m$config$packages$fluvgeo$sha,artifacts=artifacts)
    if(profile=="offline")x$results<-lapply(c("offline","python-unit"),function(id)list(id=id,status="PASS"))
    if(profile=="candidate-install")x$results<-lapply(c("environment","real-feet","real-feet-standard","real-meters","real-meters-standard","real-blank","real-blank-standard"),function(id)list(id=id,status="PASS",value=list(restored_from_lock=TRUE)))
    if(profile=="arcgis-pro") {
      x$cases<-lapply(.core$fg_required_arcgis,function(id)list(id=id,status="PASS",runtime_verified=TRUE))
      x$fixture_payloads_unchanged<-TRUE
      for(id in .core$fg_required_arcgis){
        receipt<-paste0("licensed/cases/",id,"/runtime.json");path<-file.path(root,receipt)
        .core$fg_write_json(list(case_id=id,bundle_id=m$bundle_id,backend_sha=m$config$packages$fluvgeo$sha,
          lock_sha256=m$lock_sha256,r_version=m$r_version,platform=m$platform,pandoc_version=m$pandoc_version,library_verified=TRUE,
          arcgis_binding_loaded=TRUE,arcgis_binding_version="1.0"),path)
        x$artifacts<-c(x$artifacts,list(list(path=receipt,sha256=.core$fg_sha(path))))
      }
    }
    p<-file.path(root,paste0(profile,".json"));.core$fg_write_json(x,p);evidence<-c(evidence,p)
  }
  review<-file.path(root,"review.json");backend<-file.path(root,"backend.json")
  .core$fg_write_json(list(bundle_id=m$bundle_id,approved=TRUE,delta_reviewed=TRUE,rollback_verified=TRUE,
    report_figures_reviewed=TRUE,warnings_reviewed=TRUE,redistribution_reviewed=TRUE,launcher_ui_verified=TRUE,
    approved_runtime_verified=TRUE,reviewer_role="unit-test",artifacts=artifacts),review)
  .core$fg_write_json(list(bundle_id=m$bundle_id,status="PASS",backend_sha=m$config$packages$fluvgeo$sha,
    failures=0L,errors=0L,tests_run=TRUE,package_check_completed=TRUE,check_exit_status=0L,artifacts=artifacts),backend)
  live<-file.path(root,"live.json");live_artifacts<-artifacts
  for(id in c("live/InstallFGRpackages","feet/LevelOneReportb")) {
    receipt<-paste0("licensed/cases/",id,"/runtime.json");path<-file.path(root,receipt)
    .core$fg_write_json(list(case_id=id,bundle_id=m$bundle_id,backend_sha=m$config$packages$fluvgeo$sha,
      lock_sha256=m$lock_sha256,r_version=m$r_version,platform=m$platform,pandoc_version=m$pandoc_version,
      library_verified=TRUE,arcgis_binding_loaded=TRUE,arcgis_binding_version="1.0"),path)
    live_artifacts<-c(live_artifacts,list(list(path=receipt,sha256=.core$fg_sha(path))))
  }
  .core$fg_write_json(list(profile="live-install",status="PASS",bundle_id=m$bundle_id,lock_sha256=m$lock_sha256,
    backend_sha=m$config$packages$fluvgeo$sha,stable_release_verified=TRUE,stable_tag="v2025.04.12",fixture_payloads_unchanged=TRUE,
    cases=lapply(c("live/InstallFGRpackages","feet/LevelOneReportb"),function(id)list(id=id,status="PASS",runtime_verified=TRUE)),
    artifacts=live_artifacts),live)
  list(root=root,bundle=bundle,m=m,evidence=evidence,review=review,backend=backend,live=live)
}
test_that("candidate configuration accepts immutable refs only",{
  x<-.core$fg_config(file.path(.core_root,"tests/rollout.example.json"));expect_true(.core$fg_full_sha(x$packages$fluvgeo$sha))
  p<-withr::local_tempfile(fileext=".json")
  for(bad in c("main","HEAD","v1.0","*release",strrep("a",39))){
    x$packages$fluvgeo$sha<-bad;.core$fg_write_json(x,p);expect_error(.core$fg_config(p),"full 40-character")
  }
})

test_that("post-publication verification targets an explicit stable tag, including older baselines",{
  release<-list(tag_name="v2025.04.12",draft=FALSE,prerelease=FALSE);sha<-strrep("a",40)
  expect_identical(.core$fg_stable_release(release,sha,sha,release$tag_name)$sha,sha)
  for(field in c("draft","prerelease")){
    altered<-release;altered[[field]]<-TRUE
    expect_error(.core$fg_stable_release(altered,sha,sha,release$tag_name),"stable release")
  }
  expect_error(.core$fg_stable_release(release,strrep("b",40),sha,release$tag_name),"candidate backend")
  expect_error(.core$fg_stable_release(release,sha,sha,"latest"),"explicit published")
  expect_error(.core$fg_stable_release(release,sha,sha,"v2026.12.17"),"selected stable")
})
test_that("bundle verifier detects tampering, traversal and unexpected files",{
  f<-.fake_release();expect_identical(.core$fg_validate_payloads(f$bundle)$bundle_id,f$m$bundle_id)
  writeLines("changed",file.path(f$bundle,"runtime.txt"));expect_error(.core$fg_validate_payloads(f$bundle),"payload missing or changed")
  writeLines("payload",file.path(f$bundle,"runtime.txt"));writeLines("extra",file.path(f$bundle,"extra.txt"))
  expect_error(.core$fg_validate_payloads(f$bundle),"inventory changed")
  expect_false(.core$fg_inside(file.path(f$bundle,"../outside"),f$bundle))
})
test_that("release gate fails closed for incomplete, mismatched and stale evidence",{
  f<-.fake_release();gate<-function(...).core$fg_release_gate(f$bundle,f$evidence,f$review,f$backend,...)
  expect_identical(gate()$status,"PASS")
  expect_identical(gate(distribution=TRUE,live=f$live)$status,"PASS")
  for(mutation in list(list(status="UNAVAILABLE"),list(bundle_id="different"),list(lock_sha256="different"),list(backend_sha="different"))){
    p<-f$evidence[[2]];original<-.core$fg_json(p);.core$fg_write_json(utils::modifyList(original,mutation),p)
    expect_identical(gate()$status,"FAIL");.core$fg_write_json(original,p)
  }
  p<-f$evidence[[3]];original<-.core$fg_json(p)
  altered<-original;altered$cases<-altered$cases[-1];.core$fg_write_json(altered,p)
  expect_identical(gate()$status,"FAIL")
  altered<-original;altered$cases[[1]]$runtime_verified<-FALSE;.core$fg_write_json(altered,p)
  expect_identical(gate()$status,"FAIL");.core$fg_write_json(original,p)
  p<-f$evidence[[1]];original<-.core$fg_json(p)
  altered<-original;altered$results<-list();.core$fg_write_json(altered,p)
  expect_identical(gate()$status,"FAIL");.core$fg_write_json(original,p)
  p<-f$evidence[[2]];original<-.core$fg_json(p)
  altered<-original;altered$results<-altered$results[-1];.core$fg_write_json(altered,p)
  expect_identical(gate()$status,"FAIL");.core$fg_write_json(original,p)
  receipt<-file.path(f$root,"licensed/cases",.core$fg_required_arcgis[[1]],"runtime.json")
  actual<-.core$fg_json(receipt);altered<-actual;altered$arcgis_binding_loaded<-FALSE;.core$fg_write_json(altered,receipt)
  expect_identical(gate()$status,"FAIL");.core$fg_write_json(actual,receipt)
  b<-.core$fg_json(f$backend);b$failures<-6L;.core$fg_write_json(b,f$backend)
  expect_identical(gate()$status,"FAIL");b$failures<-0L;.core$fg_write_json(b,f$backend)
  expect_identical(gate(distribution=TRUE)$status,"FAIL")
  r<-.core$fg_json(f$review)
  for(field in c("approved_runtime_verified","launcher_ui_verified","warnings_reviewed","redistribution_reviewed","rollback_verified")){
    altered<-r;altered[[field]]<-FALSE;.core$fg_write_json(altered,f$review)
    expect_identical(gate()$status,"FAIL")
  }
  .core$fg_write_json(r,f$review)
  b<-.core$fg_json(f$backend)
  for(mutation in list(list(tests_run=FALSE),list(package_check_completed=FALSE),list(check_exit_status=1L),list(errors=1L))){
    .core$fg_write_json(utils::modifyList(b,mutation),f$backend);expect_identical(gate()$status,"FAIL")
  }
  .core$fg_write_json(b,f$backend)
  writeLines("changed",file.path(f$root,"proof.txt"));expect_identical(gate()$status,"FAIL")
})
test_that("output ownership, redaction and subprocess failures are explicit",{
  root<-withr::local_tempdir();owned<-file.path(root,"owned")
  expect_error(.core$fg_owned_directory(root),"owned rollout")
  expect_true(dir.exists(.core$fg_owned_directory(owned,create=TRUE)))
  expect_error(.core$fg_owned_directory(owned,create=TRUE),"already exists")
  withr::local_envvar(c(FG_TEST_SECRET="not-a-real-credential-123",FG_TEST_PAT="fake-pat-only-456"))
  expect_false(grepl("not-a-real",.core$fg_redact("FG_TEST_SECRET=not-a-real-credential-123")))
  expect_false(grepl("fake-pat",.core$fg_redact("fake-pat-only-456")))
  bad<-.core$fg_step("bad",function()stop("expected failure"),list(),root,timeout=10)
  expect_identical(bad$status,"FAIL");expect_true(file.exists(file.path(root,"bad.log")))
  slow<-.core$fg_step("slow",function()Sys.sleep(3),list(),root,timeout=0.1)
  expect_identical(slow$status,"FAIL")
})
