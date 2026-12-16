source("R/cloud_geometry.R")

read_count <- function(name, default, min, max) {
  value <- Sys.getenv(name, default)
  number <- suppressWarnings(as.integer(value))
  if (!grepl("^[0-9]+$", value) || is.na(number) || number < min || number > max) {
    stop(sprintf("%s must be an integer from %d to %d.", name, min, max))
  }
  number
}

experiment_settings <- function() {
  las_file <- Sys.getenv("LIDRVIZ_LAS")
  is_plot <- nzchar(las_file)
  plot_id <- if (is_plot) tools::file_path_sans_ext(basename(las_file)) else "megaplot"
  output_dir <- Sys.getenv("LIDRVIZ_OUTPUT_DIR", if (is_plot) file.path("output", "plots") else "output")
  footprint <- Sys.getenv("LIDRVIZ_PLOT_FOOTPRINT", "circle")
  if (!footprint %in% c("circle", "square")) {
    stop("LIDRVIZ_PLOT_FOOTPRINT must be circle or square.")
  }
  height_max <- if (is_plot) read_count("LIDRVIZ_Z_MAX", 35, 1, 200) else 30L
  threads <- read_count("LIDRVIZ_THREADS", 1, 1, 4)
  options(cores = threads, Ncpus = threads, rgl.useNULL = TRUE)
  list(
    las_file = las_file,
    is_plot = is_plot,
    plot_id = plot_id,
    data_dir = Sys.getenv("LIDRVIZ_DATA_DIR", "data"),
    output_dir = if (is_plot) file.path(output_dir, plot_id) else output_dir,
    plot_center = c(X = 684880, Y = 5017890),
    plot_width = read_count("LIDRVIZ_PLOT_WIDTH", if (is_plot) 30 else 80, 20, 200),
    plot_footprint = footprint,
    n_points = read_count("LIDRVIZ_POINTS", if (is_plot) 20000 else 10000, 1, 81590),
    seed = 2026L,
    zlim = c(if (is_plot) -0.5 else 0, height_max),
    color_zlim = c(0, height_max),
    azimuth = read_count("LIDRVIZ_AZIMUTH", 135, 0, 359),
    elevation = read_count("LIDRVIZ_ELEVATION", if (is_plot) 16 else 22, 0, 89),
    resolution = read_count("LIDRVIZ_RESOLUTION", if (is_plot) 960 else 700, 160, 2400),
    samples = read_count("LIDRVIZ_SAMPLES", if (is_plot) 32 else 16, 1, 128),
    threads = threads,
    point_px = read_count("LIDRVIZ_POINT_PX", if (is_plot) 4 else 2, 1, 8),
    background = "white",
    palette = if (is_plot) {
      grDevices::colorRampPalette(c("#b79260", "#8b8d48", "#407747", "#195744", "#10372f"))(48)
    } else {
      grDevices::colorRampPalette(c("#b5d4ec", "#4393c3", "#08306b"))(32)
    },
    uniform = if (is_plot) "#648375" else "#6491ac"
  )
}

cloud_camera <- function(settings) {
  view <- cloud_view(settings$azimuth, settings$elevation)
  right <- view[1, 1:3]
  up <- view[2, 1:3]
  towards <- view[3, 1:3]
  projected_width <- if (settings$is_plot && settings$plot_footprint == "circle") {
    settings$plot_width * c(1, abs(sinpi(settings$elevation / 180)))
  } else {
    settings$plot_width * c(sum(abs(right[c(1, 3)])), sum(abs(up[c(1, 3)])))
  }
  side <- 1.08 * max(projected_width[1], projected_width[2] + diff(settings$zlim) * up[2])
  list(lookfrom = towards * (2 * side), ortho = rep(side, 2), view = view,
       radius = side * settings$point_px / (2 * settings$resolution))
}

plot_axis_settings <- function() {
  path <- Sys.getenv("LIDRVIZ_LAS", file.path("data", "PRF002.las"))
  settings <- withr::with_envvar(c(LIDRVIZ_LAS = path), experiment_settings())
  settings$zlim[2] <- max(40, settings$zlim[2])
  settings$palette <- viridisLite::viridis(128)
  settings
}

output_path <- function(settings, engine, file) {
  path <- file.path(settings$output_dir, engine)
  dir.create(path, showWarnings = FALSE, recursive = TRUE)
  file.path(path, file)
}

check_image <- function(file, resolution) {
  image <- png::readPNG(file)
  if (!all(dim(image)[1:2] == resolution) || length(dim(image)) != 3L ||
      dim(image)[3] < 3L || diff(range(image[, , 1:3])) < 0.02) {
    stop("Expected a non-uniform ", resolution, " px RGB image: ", file)
  }
  invisible(image)
}
