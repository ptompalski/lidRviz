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
#' @param file An optional PNG path in an existing directory. An existing
#'   file at that path is overwritten. When supplied, the figure is saved
#'   at its native size and is not automatically displayed. Each panel fits
#'   the projected frame and axis labels with a small margin, so the PNG
#'   can be landscape or portrait. Facet panels share the same dimensions.
#' @param center The centre of the square plot frame, as an \code{X, Y}
#'   pair in the input coordinate system. Defaults to the midpoint of the
#'   input's XY bounds.
#' @param plot_width The side length of the square plot frame, in metres.
#'   Defaults to the smallest square around \code{center} that encloses
#'   the cloud, padded on each side by 5\% of its width. If all XY
#'   coordinates are at the centre, the default width is 1 m.
#' @param zlim The lower and upper bounds of the vertical frame, in metres.
#'   Defaults to the cloud's height range with 5\% of its span added at
#'   each end. For a constant height, the margin is 5\% of the enclosing
#'   square's unpadded width (using at least 1 m as the reference width).
#' @param height_range An alternative to \code{color_range} for continuous
#'   colouring by \code{Z}. Do not supply both.
#' @param palette Opaque R colours. For continuous colouring, supply at least
#'   two colours ordered from low to high (default: Viridis). For categorical
#'   colouring, the default is a qualitative palette. An unnamed palette
#'   needs at least one colour per observed category, assigned in sorted
#'   order (factor level order for factors). Use names matching category
#'   values to keep colours consistent across clouds.
#' @param azimuth Camera azimuth in degrees clockwise from north (92 to 178).
#' @param elevation Camera elevation in degrees above horizontal (5 to 80).
#' @param point_px Point diameter in pixels at native export size (an integer
#'   from 1 to 8).
#' @param edl_strength Eye-Dome Lighting strength, from 0 (off) to 500.
#' @param resolution Reference side length in pixels for rendering each
#'   panel (an integer from 128 to 1200). Auto-fitting sets the final panel
#'   dimensions without changing the point diameter. Facet labels and the
#'   guide take additional space in the PNG.
#' @param color_by The name of the column used to colour points. Defaults to
#'   \code{"Z"} (height above ground).
#' @param color_mode One of \code{"auto"}, \code{"continuous"}, or
#'   \code{"categorical"}. The default, \code{"auto"}, treats numeric
#'   columns as continuous and factors, character, and logical columns as
#'   categorical. Use \code{"categorical"} for numeric IDs or class codes.
#' @param color_range The lower and upper limits for continuous colouring.
#'   Values outside these limits use the nearest endpoint colour. Defaults
#'   to the finite data range, except for \code{"Z"}, which uses explicit
#'   \code{zlim} or the data range extended to include -0.5 m and 0 m,
#'   with its lower limit raised to zero if the upper limit is positive.
#'   Automatic frame padding does not affect the colour scale. A constant
#'   attribute with a zero-width colour range uses a middle palette colour.
#' @param points,camera,axes,lighting Optional reusable settings from
#'   \code{\link{point_style}()}, \code{\link{camera_view}()},
#'   \code{\link{axis_style}()}, and \code{\link{eye_dome}()}.
#'   Non-NULL settings override their individual argument counterparts.
#' @param guide An optional \code{\link{color_guide}()} for the point colours.
#' @param facets Optional \code{\link{facet_by}()} settings to split the
#'   cloud into panels with a shared frame, camera, and colour scale.
#'   Automatic limits are calculated from the full cloud before splitting.
#' @param view_thinning \code{"auto"} (default) thins panels with more than
#'   500,000 input points. \code{TRUE} always thins and \code{FALSE} never
#'   thins. Each panel keeps the nearest point per screen-space cell, using
#'   a finer grid for smaller points or higher panel resolutions.
#'
#' @return A \pkg{grid} grob containing the rendered point cloud and plot
#'   frame, returned invisibly when \code{file} is supplied. At the console,
#'   an unassigned result is automatically printed to the active graphics
#'   device. Assign the result to keep it without drawing; use
#'   \code{print()} to display it on a new page or \code{grid::grid.draw()}
#'   to draw it on the current page. Resizing for composition scales the
#'   rasterized point layer along with the panel.
#'
#' @details
#' The function does not normalize or clip the cloud. View thinning affects
#' only rendering and is an approximation: points in the same cell may
#' cover slightly different pixels. The frame and colour scale are derived
#' from the full input, even when thinning. To inspect or reuse the selected
#' rows with an explicit grid size, use \code{\link{thin_lidar_view}}.
#' The frame must enclose all supplied points. Explicit \code{plot_width} and
#' \code{zlim} values are used without padding. The horizontal axes show distances
#' within the plot frame rather than absolute coordinates. For comparisons,
#' supply the same \code{center}, \code{plot_width}, \code{zlim}, and
#' \code{color_range} (or a shared named palette for categorical colours),
#' and keep the camera and resolution fixed. Missing values, non-finite
#' numeric values, and empty category labels are coloured grey. The
#' renderer is intended for plot-scale point clouds.
#'
#' For other export formats, pass a saved grob explicitly as the \code{plot}
#' argument to \code{ggplot2::ggsave()}, if installed. In vector formats
#' such as PDF and SVG, the point layer remains rasterized.
#'
#' @examples
#' cloud <- data.frame(
#'   X = c(700001, 700002, 700003, 700004),
#'   Y = c(5200001, 5200002, 5200001, 5200002),
#'   Z = c(0, 3, 6, 8),
#'   tree_id = c(1L, 1L, 2L, 2L)
#' )
#' plot_lidar(data = cloud, resolution = 256)
#' tree_figure <- plot_lidar(cloud, color_by = "tree_id",
#'                           color_mode = "categorical", resolution = 256)
#' comparison <- plot_lidar(
#'   data = cloud, resolution = 256,
#'   points = point_style(size_px = 4),
#'   axes = axis_style(z_label = "Height (m)"),
#'   guide = color_guide(title = "Height (m)"),
#'   facets = facet_by("tree_id", ncol = 2)
#' )
#' @export
plot_lidar <- function(data, file = NULL, center = NULL, plot_width = NULL, zlim = NULL,
                       height_range = NULL, palette = NULL,
                       azimuth = 151, elevation = 31, point_px = 5L, edl_strength = 18,
                       resolution = 900L, color_by = "Z",
                       color_mode = c("auto", "continuous", "categorical"), color_range = NULL,
                       points = NULL, camera = NULL, axes = NULL, lighting = NULL,
                       guide = NULL, facets = NULL, view_thinning = "auto") {
  data <- cloud_data(data)
  bounds <- cloud_coordinate_bounds(data)
  check_cloud_component(points, "point_style", "points")
  check_cloud_component(camera, "camera_view", "camera")
  check_cloud_component(axes, "axis_style", "axes")
  check_cloud_component(lighting, "eye_dome", "lighting")
  check_cloud_component(guide, "color_guide", "guide")
  check_cloud_component(facets, "facet_by", "facets")
  point_options <- merge_cloud_component(
    list(point_px = point_px, color_by = color_by, color_mode = color_mode,
         color_range = color_range, palette = palette), points
  )
  camera_options <- merge_cloud_component(
    list(azimuth = azimuth, elevation = elevation, projection = "perspective"), camera
  )
  light_options <- merge_cloud_component(list(edl_strength = edl_strength), lighting)
  mode <- match.arg(point_options$color_mode, c("auto", "continuous", "categorical"))
  file <- cloud_png_path(file)
  check_cloud_number(camera_options$azimuth, "azimuth", 92, 178)
  check_cloud_number(camera_options$elevation, "elevation", 5, 80)
  check_cloud_number(point_options$point_px, "point_px", 1, 8, whole = TRUE)
  check_cloud_number(light_options$edl_strength, "edl_strength", 0, 500)
  check_cloud_number(resolution, "resolution", 128, 1200, whole = TRUE)
  if (!identical(view_thinning, "auto") && !identical(view_thinning, TRUE) &&
      !identical(view_thinning, FALSE)) {
    stop('`view_thinning` must be "auto", TRUE, or FALSE.', call. = FALSE)
  }

  settings <- cloud_frame_settings(data, center, plot_width, zlim, axes, bounds)
  groups <- cloud_panel_groups(data, facets)
  scale <- cloud_color_scale(data, point_options$color_by, mode, point_options$color_range,
                             height_range, point_options$palette, zlim, bounds$Z)
  legend <- if (!is.null(guide)) cloud_guide_grob(scale, guide)
  geometry <- cloud_camera_frame(settings, camera_options)
  frame <- geometry$frame
  radius <- frame$side * point_options$point_px / (2 * resolution)
  bins <- min(resolution, ceiling(2.5 * resolution / point_options$point_px))
  panes <- plot_panes_grob(settings, frame$project)
  axes <- plot_axes_grob(settings, frame$project)
  dpi <- 120 * resolution / 900
  fit <- cloud_panel_fit(frame$project(plot_box_corners(settings)), axes, resolution, dpi)
  panel <- function(rows) {
    count <- if (is.null(rows)) nrow(data) else length(rows)
    if (isTRUE(view_thinning) || (identical(view_thinning, "auto") && count > 500000L)) {
      rows <- cloud_view_rows(data, settings, geometry, bins, rows)
    }
    positions <- local_cloud_points(data, settings$center, settings$zlim, rows)
    values <- data[[scale$column]]
    colors <- cloud_point_colors(if (is.null(rows)) values else values[rows], scale)
    layer <- render_cloud_layer(positions, colors, radius, geometry$camera, frame,
                                resolution, light_options$edl_strength)
    cloud_panel_grob(layer, panes, axes, fit)
  }
  panels <- lapply(if (is.null(groups)) list(NULL) else groups, panel)
  layout <- cloud_figure_layout(groups, facets, legend)
  figure <- cloud_figure_grob(panels, layout, legend)
  class(figure) <- c("lidRviz_plot", class(figure))
  if (!is.null(file)) {
    save_cloud_png(panels, file, layout, legend, dpi)
    return(invisible(figure))
  }
  figure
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
    stop("`zlim` must contain all Z values; use `color_range` to set only the colour scale.",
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

render_cloud_layer <- function(positions, colors, radius, camera, frame, resolution, edl_strength) {
  buffers <- rasterize_point_disks(
    positions, colors, radius, camera, frame, resolution, parallel = FALSE
  )
  shade <- if (edl_strength == 0) 1 else {
    depth <- if (frame$fov == 0) buffers$depth else buffers$linear_depth
    eye_dome_shade(depth, buffers$a > 0, frame$side, edl_strength)
  }
  cloud_rgba(buffers, shade = shade)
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
