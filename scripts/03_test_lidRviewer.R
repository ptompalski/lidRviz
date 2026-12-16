source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
settings <- experiment_settings()
cloud <- load_cloud(settings)

if (!requireNamespace("lidRviewer", quietly = TRUE)) {
  stop("lidRviewer is unavailable. See README.md for the optional SDL2/OpenGL setup.")
}
message("Press l to switch eye-dome lighting on/off, and p/m to adjust point size. ",
        "Close the viewer to return to R.")
lidRviewer::view(cloud$las)
