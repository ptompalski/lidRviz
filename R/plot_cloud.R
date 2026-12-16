plot_cloud <- function(cloud, file = NULL, center = NULL, plot_width = NULL, zlim = NULL,
                       height_range = NULL, palette = viridisLite::viridis(128),
                       azimuth = 151, elevation = 31, point_px = 5L, edl_strength = 18,
                       resolution = 900L, title = NULL) {
  data <- cloud_coordinates(cloud)
  if (!is.null(file)) {
    if (!is.character(file) || length(file) != 1L || is.na(file) ||
        !grepl("\\.png$", file, ignore.case = TRUE)) {
      stop("`file` must be a single PNG path or NULL.", call. = FALSE)
    }
    file <- path.expand(file)
    if (!dir.exists(dirname(file)) || dir.exists(file)) {
      stop("`file` must name a PNG in an existing directory.", call. = FALSE)
    }
  }
  if (!is.null(title) && (!is.character(title) || length(title) != 1L || is.na(title))) {
    stop("`title` must be a single string or NULL.", call. = FALSE)
  }
  check_cloud_number(azimuth, "azimuth", 92, 178)
  check_cloud_number(elevation, "elevation", 5, 80)
  check_cloud_number(point_px, "point_px", 1, 8, whole = TRUE)
  check_cloud_number(edl_strength, "edl_strength", 0, 500)
  check_cloud_number(resolution, "resolution", 128, 1200, whole = TRUE)
  if (!is.character(palette) || length(palette) < 2L || anyNA(palette)) {
    stop("`palette` must be a vector of at least two opaque R colours.", call. = FALSE)
  }
  rgba <- grDevices::col2rgb(palette, alpha = TRUE)
  if (any(rgba[4, ] != 255)) stop("`palette` colours must be opaque.", call. = FALSE)
  palette <- grDevices::rgb(t(rgba[1:3, ]), maxColorValue = 255)

  if (is.null(center)) center <- c(mean(range(data$X)), mean(range(data$Y)))
  if (!finite_cloud_vector(center, 2L)) {
    stop("`center` must be a finite numeric pair (X, Y).", call. = FALSE)
  }
  enclosing_width <- 2 * max(abs(data$X - center[1]), abs(data$Y - center[2]))
  if (is.null(plot_width)) plot_width <- if (enclosing_width == 0) 1 else enclosing_width
  if (!finite_cloud_vector(plot_width, 1L) || plot_width <= 0) {
    stop("`plot_width` must be a positive finite width in metres.", call. = FALSE)
  }
  if (plot_width < enclosing_width) {
    stop("The cloud exceeds the square plot frame. Adjust `center` or `plot_width`.",
         call. = FALSE)
  }
  if (is.null(zlim)) zlim <- c(min(-0.5, data$Z), max(0, data$Z))
  check_cloud_limits(zlim, "zlim")
  if (min(data$Z) < zlim[1] || max(data$Z) > zlim[2]) {
    stop("`zlim` must contain all Z values; use `height_range` to set only the colour scale.",
         call. = FALSE)
  }
  if (is.null(height_range)) {
    height_range <- if (zlim[2] > 0) c(max(0, zlim[1]), zlim[2]) else zlim
  }
  check_cloud_limits(height_range, "height_range")

  settings <- list(plot_width = plot_width, zlim = zlim, color_zlim = height_range,
                   palette = palette, x_ticks = cloud_ticks(c(0, plot_width)),
                   z_ticks = cloud_ticks(zlim), color_ticks = cloud_ticks(height_range, ends = TRUE))
  camera <- list(view = cloud_view(azimuth, elevation))
  frame <- plot_mild_perspective_frame(settings, camera, fit = TRUE)
  if (!is.finite(frame$distance) || frame$distance <= 0) {
    stop("The requested plot frame cannot be represented at this scale.", call. = FALSE)
  }
  buffers <- rasterize_point_disks(
    local_cloud_points(data, center, zlim), height_colors(data$Z, settings),
    frame$side * point_px / (2 * resolution), camera, frame, resolution, parallel = FALSE
  )
  shade <- if (edl_strength == 0) 1 else
    eye_dome_shade(buffers$linear_depth, buffers$a > 0, frame$side, edl_strength)
  layer <- cloud_rgba(buffers, shade = shade)
  header <- if (!is.null(title)) round(0.055 * resolution)
  heights <- c(header, resolution, round(0.075 * resolution))
  figure <- cloud_figure_grob(layer, settings, frame$project, title, heights)
  if (!is.null(file)) {
    save_cloud_png(figure, file, resolution, sum(heights))
  }
  figure
}

finite_cloud_vector <- function(x, size) {
  is.numeric(x) && !is.complex(x) && is.null(dim(x)) && length(x) == size && all(is.finite(x))
}

cloud_coordinates <- function(cloud) {
  if (inherits(cloud, "LAS")) cloud <- cloud@data
  xyz <- c("X", "Y", "Z")
  if (!is.data.frame(cloud) || !all(xyz %in% names(cloud)) ||
      anyDuplicated(names(cloud)[names(cloud) %in% xyz])) {
    stop("`cloud` must be a lidR LAS or a data frame with unique X, Y, and Z columns.",
         call. = FALSE)
  }
  count <- nrow(cloud)
  if (count == 0L) stop("`cloud` contains no points.", call. = FALSE)
  data <- list(X = cloud[["X"]], Y = cloud[["Y"]], Z = cloud[["Z"]])
  if (!all(vapply(data, finite_cloud_vector, logical(1), size = count))) {
    stop("X, Y, and Z must be finite numeric vectors.", call. = FALSE)
  }
  data
}

check_cloud_number <- function(x, name, lower, upper, whole = FALSE) {
  if (!finite_cloud_vector(x, 1L) || x < lower || x > upper || (whole && x != floor(x))) {
    stop(sprintf("`%s` must be %s from %g to %g.", name,
                 if (whole) "a whole number" else "a number", lower, upper), call. = FALSE)
  }
}

check_cloud_limits <- function(x, name) {
  if (!finite_cloud_vector(x, 2L) || x[1] >= x[2] || !is.finite(diff(x))) {
    stop(sprintf("`%s` must be an increasing finite numeric pair.", name), call. = FALSE)
  }
}

cloud_ticks <- function(limits, ends = FALSE) {
  lower <- ceiling(limits[1] / 10)
  upper <- floor(limits[2] / 10)
  ticks <- if (upper - lower >= 1 && upper - lower <= 5) {
    10 * seq(lower, upper)
  } else {
    pretty(limits, n = 4)
  }
  ticks <- ticks[ticks >= limits[1] & ticks <= limits[2]]
  if (ends || length(ticks) < 2L) ticks <- sort(unique(c(limits, ticks)))
  ticks
}

cloud_figure_grob <- function(layer, settings, project, title, heights) {
  panel_row <- if (is.null(title)) 1L else 2L
  row <- function(i) grid::viewport(layout.pos.row = i)
  header <- if (!is.null(title)) {
    grid::textGrob(title, vp = row(1L), gp = grid::gpar(fontsize = 19, fontface = "bold"))
  }
  panel <- grid::gTree(
    name = "cloud-panel",
    vp = grid::vpStack(row(panel_row), grid::viewport(
      width = grid::unit(1, "snpc"), height = grid::unit(1, "snpc")
    )),
    children = grid::gList(
      plot_panes_grob(settings, project),
      grid::rasterGrob(layer, width = 1, height = 1, interpolate = FALSE, name = "point-cloud"),
      plot_axes_grob(settings, project)
    )
  )
  grid::gTree(
    name = "lidRviz-cloud",
    vp = grid::viewport(layout = grid::grid.layout(
      length(heights), 1L, heights = grid::unit(heights, "null")
    )),
    children = grid::gList(
      grid::rectGrob(gp = grid::gpar(fill = "white", col = NA)),
      header,
      panel,
      height_legend_grob(settings, vp = row(panel_row + 1L))
    )
  )
}

save_cloud_png <- function(figure, file, width, height) {
  ragg::agg_png(file, width = width, height = height, res = 120 * width / 900, background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.draw(figure)
}
