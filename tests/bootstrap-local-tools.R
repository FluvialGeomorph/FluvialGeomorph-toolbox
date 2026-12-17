# Explicit developer bootstrap, never invoked automatically by a test/profile.
# Rscript --vanilla tests/bootstrap-local-tools.R <NEW tools-library>
args<-commandArgs(trailingOnly=TRUE);stopifnot(length(args)==1L)
library<-normalizePath(args[[1]],winslash="/",mustWork=FALSE)
marker<-file.path(library,".fg-tools-library")
if(dir.exists(library) && !file.exists(marker))stop("Choose a new developer tools library; existing analyst libraries are refused.")
dir.create(library,recursive=TRUE,showWarnings=FALSE);writeLines("FG local developer tools",marker)
needed<-c("renv","jsonlite","digest","callr","testthat","pkgload","withr","xml2")
present<-rownames(utils::installed.packages(lib.loc=library))
missing<-setdiff(needed,present)
if(length(missing))utils::install.packages(missing,lib=library,repos=c(CRAN="https://cloud.r-project.org"),dependencies=NA)
.libPaths(c(library,.Library),include.site=FALSE)
stopifnot(all(vapply(needed,requireNamespace,logical(1),quietly=TRUE)))
renv::snapshot(project=tempdir(),library=c(library,.Library),lockfile=file.path(library,"tools.lock"),
               packages=rownames(utils::installed.packages(lib.loc=library)),prompt=FALSE)
cat("Local tools ready. Set R_LIBS to this library for the selected R runtime.\n")
