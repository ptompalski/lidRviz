prepare_megaplot <- function(settings) {
  path <- system.file("extdata", "Megaplot.laz", package = "lidR", mustWork = TRUE)
  las <- lidR::readLAS(path)
  half <- settings$plot_width / 2
  center <- settings$plot_center
  bounds <- c(xmin = center[["X"]] - half, ymin = center[["Y"]] - half,
              xmax = center[["X"]] + half, ymax = center[["Y"]] + half)
  crop <- lidR::clip_rectangle(las, bounds[1], bounds[2], bounds[3], bounds[4])
  available <- lidR::npoints(crop)
  if (available == 0L) stop("The selected Megaplot extent contains no returns.")
  if (available < settings$n_points) {
    message("Megaplot crop has ", available, " returns; using all of them.")
  }
  # A single permutation makes smaller runs subsets of larger runs.
  index <- withr::with_seed(settings$seed, sample.int(available))
  sample <- crop[index[seq_len(min(settings$n_points, available))], ]
  list(
    las = sample,
    metadata = list(
      source = "lidR/extdata/Megaplot.laz",
      source_md5 = unname(tools::md5sum(path)),
      original_crs = sf::st_crs(las),
      source_bbox = sf::st_bbox(las),
      plot_bbox = bounds,
      xyz_origin = c(center, Z = 0),
      available = available,
      n_points = lidR::npoints(sample),
      requested_points = settings$n_points,
      seed = settings$seed,
      height_normalized = TRUE
    )
  )
}

prepare_las_plot <- function(settings) {
  path <- normalizePath(settings$las_file, mustWork = TRUE)
  las <- lidR::readLAS(path)
  available <- lidR::npoints(las)
  if (!available) stop("The input plot contains no returns: ", path)

  data <- las@data
  if (!all(is.finite(data$X) & is.finite(data$Y) & is.finite(data$Z))) {
    stop("The input plot contains non-finite coordinates: ", path)
  }
  bounds <- sf::st_bbox(las)
  center <- c(X = mean(bounds[c("xmin", "xmax")]), Y = mean(bounds[c("ymin", "ymax")]))
  dx <- data$X - center[["X"]]
  dy <- data$Y - center[["Y"]]
  if (settings$plot_footprint == "square") {
    if (max(abs(dx), abs(dy)) > settings$plot_width / 2) {
      stop("The input plot exceeds the square frame; increase LIDRVIZ_PLOT_WIDTH: ", path)
    }
  } else if (max(sqrt(dx^2 + dy^2)) > settings$plot_width / 2) {
    stop("The input plot exceeds the circular frame; use LIDRVIZ_PLOT_FOOTPRINT=square for ",
         "square plots or increase LIDRVIZ_PLOT_WIDTH: ", path)
  }
  if (min(data$Z) < settings$zlim[1] || max(data$Z) > settings$zlim[2]) {
    stop(sprintf("Expected height-normalized Z values within [%g, %g] m (LIDRVIZ_Z_MAX): %s",
                 settings$zlim[1], settings$zlim[2], path))
  }

  sample <- las
  if (available > settings$n_points) {
    index <- withr::with_seed(settings$seed, sample.int(available))
    sample <- las[index[seq_len(settings$n_points)], ]
  }
  list(
    las = sample,
    metadata = list(
      source = path,
      source_md5 = unname(tools::md5sum(path)),
      original_crs = sf::st_crs(las),
      source_bbox = bounds,
      plot_bbox = bounds,
      xyz_origin = c(center, Z = 0),
      available = available,
      n_points = lidR::npoints(sample),
      requested_points = settings$n_points,
      seed = settings$seed,
      height_normalized = TRUE
    )
  )
}

point_file <- function(settings) {
  file.path(settings$data_dir, sprintf("%s-%dm-%d-seed%d.rds", settings$plot_id,
                                     settings$plot_width, settings$n_points, settings$seed))
}

load_cloud <- function(settings) {
  path <- point_file(settings)
  if (!file.exists(path)) stop("Missing prepared data: ", path, ". Run scripts/01_prepare_data.R.")
  cloud <- readRDS(path)
  if (settings$is_plot && !identical(cloud$metadata$source_md5, unname(tools::md5sum(settings$las_file)))) {
    stop("The plot input has changed since preparation. Re-run scripts/01_prepare_data.R.")
  }
  cloud
}

render_points <- function(cloud, settings) {
  data <- cloud$las@data
  origin <- cloud$metadata$xyz_origin
  local_cloud_points(data, origin[c("X", "Y")], settings$zlim)
}
