#' Render a height-normalized LiDAR point cloud
#'
#' Render a static point cloud with numeric axis ticks in metres and a mild
#' perspective camera by default. Choose orthographic projection or adjust the
#' field of view with \code{\link{camera_view}()}. By default there are no axis
#' titles or legend. Multiscale Eye-Dome
#' Lighting uses camera-linear depth to shade the point layer without shading
#' the axes or background.
#'
#' @param data A \pkg{lidR} LAS object or a data frame with finite numeric
#'   columns \code{X}, \code{Y}, and \code{Z}. Coordinates must be in metres
#'   and \code{Z} must already be height above ground. Other columns can be
#'   used to colour points without changing their positions.
#' @param points,camera,axes,render,frame Optional reusable settings from
#'   \code{\link{point_style}()}, \code{\link{camera_view}()},
#'   \code{\link{axis_style}()}, \code{\link{render_options}()}, and
#'   \code{\link{plot_frame}()}, respectively. NULL uses the defaults.
#' @param facets Optional \code{\link{facet_by}()} settings to split the
#'   cloud into panels with a shared frame, camera, and colour scale.
#'   Automatic limits are calculated from the full cloud before splitting.
#'
#' @return A \pkg{grid} grob of class \code{"lidRviz_plot"} containing the
#'   rendered point cloud and plot frame. At the console, an unassigned result
#'   is automatically printed to the active graphics device. Assign the result
#'   to keep it without drawing; use \code{print()} to display it on a new page,
#'   \code{grid::grid.draw()} to draw it on the current page, or
#'   \code{\link{save_plot}()} to export it to PNG, JPEG, TIFF, PDF, or SVG.
#'   Resizing for composition scales the rasterized point layer along with the
#'   panel.
#'
#' @details
#' The function does not normalize or clip the cloud. View thinning affects
#' only rendering and is an approximation: points in the same cell may
#' cover slightly different pixels. The frame and colour scale are derived
#' from the full input, even when thinning. To inspect or reuse the selected
#' rows with an explicit grid size, use \code{\link{thin_cloud_view}}.
#' The frame must enclose all supplied points. Explicit \code{plot_width} and
#' \code{zlim} values in \code{\link{plot_frame}()} are used without padding.
#' The horizontal axes show distances within the plot frame rather than
#' absolute coordinates. For comparisons, supply the same
#' \code{plot_frame(center = ..., plot_width = ..., zlim = ...)} and
#' \code{point_style(color_range = ...)} (or a shared named palette for
#' categorical colours), and keep the camera and render options fixed.
#' Missing values, non-finite numeric values, and empty category labels are
#' coloured grey. The renderer is intended for plot-scale point clouds.
#'
#' Use \code{\link{save_plot}()} to export figures at their native pixel size
#' or at explicit physical dimensions and DPI. You can also pass a saved grob
#' as the \code{plot} argument to \code{ggplot2::ggsave()}, if installed. In
#' vector formats such as PDF and SVG, the point layer remains rasterized.
#'
#' @examplesIf requireNamespace("lidR", quietly = TRUE)
#' las_file <- system.file("extdata", "MixedConifer.laz", package = "lidR")
#' cloud <- lidR::clip_circle(lidR::readLAS(las_file), 481305, 3812966, 10)
#' preview_render <- render_options(panel_px = 200)
#' plot_cloud(data = cloud, render = preview_render)
#' tree_figure <- plot_cloud(
#'   cloud,
#'   points = point_style(color_by = "treeID", color_mode = "categorical"),
#'   render = preview_render
#' )
#' comparison <- plot_cloud(
#'   data = cloud, render = preview_render,
#'   points = point_style(size_px = 4, guide = color_guide(title = "Height (m)")),
#'   axes = axis_style(z_label = "Height (m)"),
#'   facets = facet_by("Classification", ncol = 2)
#' )
#' @export
plot_cloud <- function(data, points = NULL, camera = NULL, axes = NULL,
                       render = NULL, facets = NULL, frame = NULL) {
  check_cloud_component(points, "point_style", "points")
  scene <- lidRviz(camera = camera, axes = axes, frame = frame,
                   render = render, facets = facets)
  scene <- add_cloud(scene, data = data, style = points)
  render_scene(scene)
}

#' @export
print.lidRviz_plot <- function(x, ...) {
  grid::grid.newpage()
  grid::grid.draw(x)
  invisible(x)
}

cloud_frame_settings <- function(data, center, plot_width, zlim, axes,
                                 bounds = cloud_coordinate_bounds(data)) {
  if (is.null(center)) center <- c(mean(bounds$X), mean(bounds$Y))
  if (!finite_cloud_vector(center, 2L)) {
    stop("`center` must be a finite numeric pair (X, Y).", call. = FALSE)
  }
  enclosing_width <- 2 * max(abs(bounds$X - center[1]), abs(bounds$Y - center[2]))
  margin <- 0.05
  if (is.null(plot_width)) {
    plot_width <- if (enclosing_width == 0) 1 else enclosing_width * (1 + 2 * margin)
  }
  if (!finite_cloud_vector(plot_width, 1L) || plot_width <= 0) {
    stop("`plot_width` must be a positive finite width in metres.", call. = FALSE)
  }
  if (plot_width < enclosing_width) {
    stop("The cloud exceeds the square plot frame. Adjust `center` or `plot_width`.",
         call. = FALSE)
  }
  z_extent <- bounds$Z
  if (is.null(zlim)) {
    z_span <- diff(z_extent)
    if (z_span == 0) z_span <- max(1, enclosing_width)
    zlim <- z_extent + c(-1, 1) * margin * z_span
  }
  check_cloud_limits(zlim, "zlim")
  if (z_extent[1] < zlim[1] || z_extent[2] > zlim[2]) {
    stop("`zlim` must contain all Z values; use `point_style(color_range = ...)` for the colour scale.",
         call. = FALSE)
  }
  axis_breaks <- function(breaks, limits) {
    if (is.null(breaks)) return(cloud_ticks(limits))
    sort(unique(breaks[breaks >= limits[1] & breaks <= limits[2]]))
  }
  list(center = center, plot_width = plot_width, zlim = zlim, axes = axes,
       x_ticks = axis_breaks(axes$x_breaks, c(0, plot_width)),
       y_ticks = axis_breaks(axes$y_breaks, c(0, plot_width)),
       z_ticks = axis_breaks(axes$z_breaks, zlim))
}

render_cloud_buffers <- function(positions, colors, radius, camera, frame, resolution,
                                 edl_strength, alpha = 1) {
  buffers <- rasterize_point_disks(
    positions, colors, radius, camera, frame, resolution, parallel = FALSE
  )
  shade <- if (edl_strength == 0) 1 else {
    depth <- if (frame$fov == 0) buffers$depth else buffers$linear_depth
    eye_dome_shade(depth, buffers$a > 0, frame$side, edl_strength)
  }
  list(
    r = buffers$r * shade,
    g = buffers$g * shade,
    b = buffers$b * shade,
    a = buffers$a * alpha,
    positionz = buffers$positionz
  )
}

render_cloud_layer <- function(positions, colors, radius, camera, frame, resolution,
                               edl_strength, alpha = 1) {
  buffers <- render_cloud_buffers(
    positions, colors, radius, camera, frame, resolution, edl_strength, alpha = alpha
  )
  cloud_rgba(buffers, shade = 1)
}

finite_cloud_vector <- function(x, size) {
  numeric_cloud_vector(x, size) && all(is.finite(x))
}

numeric_cloud_vector <- function(x, size) {
  is.numeric(x) && !is.complex(x) && is.null(dim(x)) && length(x) == size
}

cloud_data <- function(cloud) {
  if (inherits(cloud, "LAS")) cloud <- cloud@data
  xyz <- c("X", "Y", "Z")
  if (!is.data.frame(cloud) || !all(xyz %in% names(cloud)) ||
      anyDuplicated(names(cloud)[names(cloud) %in% xyz])) {
    stop("`data` must be a lidR LAS or a data frame with unique X, Y, and Z columns.",
         call. = FALSE)
  }
  count <- nrow(cloud)
  if (count == 0L) stop("`data` contains no points.", call. = FALSE)
  if (!all(vapply(xyz, function(name) numeric_cloud_vector(cloud[[name]], count), logical(1)))) {
    stop("X, Y, and Z must be finite numeric vectors.", call. = FALSE)
  }
  cloud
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

cloud_ticks <- function(limits) {
  lower <- ceiling(limits[1] / 10)
  upper <- floor(limits[2] / 10)
  ticks <- if (upper - lower >= 1 && upper - lower <= 5) {
    10 * seq(lower, upper)
  } else {
    pretty(limits, n = 4)
  }
  ticks <- ticks[ticks >= limits[1] & ticks <= limits[2]]
  if (length(ticks) < 2L) ticks <- sort(unique(c(limits, ticks)))
  ticks
}
