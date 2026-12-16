# Keep the existing exploration library when renv detects package metadata.
if (!nzchar(Sys.getenv("RENV_PATHS_LIBRARY")) && !nzchar(Sys.getenv("RENV_PATHS_LIBRARY_ROOT"))) {
  Sys.setenv(RENV_PATHS_LIBRARY = file.path(getwd(), "renv", "library"))
}
source("renv/activate.R")
