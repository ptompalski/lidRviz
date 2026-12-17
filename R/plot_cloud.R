#' Render a height-normalized LiDAR point cloud
#'
#' Render a static mild-perspective point cloud with numeric axis ticks in
#' metres, without a plot title, axis titles, or legend. Multiscale Eye-Dome
#' Lighting uses camera-linear depth to shade the point layer without shading
#' the axes or background.
#'
#' @param cloud A \pkg{lidR} LAS object or a data frame with finite numeric
#'   columns \code{X}, \code{Y}, and \code{Z}. Coordinates must be in metres
#'   and \code{Z} must already be height above ground. Other columns can be
#'   used to colour points without changing their positions.
#' @param file An optional PNG path in an existing directory. An existing
#'   file at that path is overwritten.
#' @param center The centre of the square plot frame, as an \code{X, Y}
#'   pair in the input coordinate system. Defaults to the midpoint of the
#'   input's XY bounds.
#' @param plot_width The side length of the square plot frame, in metres.
#'   Defaults to the smallest width that contains all points around
#'   \code{center}, or 1 m if all XY coordinates are at the centre.
#' @param zlim The lower and upper bounds of the vertical frame, in metres.
#'   The default includes all heights as well as -0.5 m and 0 m.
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
#' @param resolution Side length of the square plot and PNG in pixels (an
#'   integer from 128 to 1200).
#' @param color_by The name of the column used to colour points. Defaults to
#'   \code{"Z"} (height above ground).
#' @param color_mode One of \code{"auto"}, \code{"continuous"}, or
#'   \code{"categorical"}. The default, \code{"auto"}, treats numeric
#'   columns as continuous and factors, character, and logical columns as
#'   categorical. Use \code{"categorical"} for numeric IDs or class codes.
#' @param color_range The lower and upper limits for continuous colouring.
#'   Values outside these limits use the nearest endpoint colour. Defaults
#'   to the finite data range, except for \code{"Z"}, which uses \code{zlim}
#'   with its lower limit raised to zero if the frame spans positive
#'   heights. A constant attribute without explicit limits uses a middle
#'   palette colour.
#'
#' @return A \pkg{grid} grob containing the rendered point cloud and plot
#'   frame. Draw it with \code{grid::grid.draw()}. The grob is not drawn to
#'   the current device. Resizing it for composition scales the rasterized
#'   point layer along with the panel.
#'
#' @details
#' The function does not normalize, clip, or subsample the cloud. The frame
#' must enclose all supplied points. The horizontal axes show distances
#' within the plot frame rather than absolute coordinates. For comparisons,
#' supply the same \code{center}, \code{plot_width}, \code{zlim}, and
#' \code{color_range} (or a shared named palette for categorical colours),
#' and keep the camera and resolution fixed. Missing values, non-finite
#' numeric values, and empty category labels are coloured grey. The
#' renderer is intended for plot-scale point clouds.
#'
#' @examples
#' cloud <- data.frame(
#'   X = c(700001, 700002, 700003, 700004),
#'   Y = c(5200001, 5200002, 5200001, 5200002),
#'   Z = c(0, 3, 6, 8),
#'   tree_id = c(1L, 1L, 2L, 2L)
#' )
#' figure <- plot_cloud(cloud, resolution = 256)
#' grid::grid.newpage()
#' grid::grid.draw(figure)
#' tree_figure <- plot_cloud(cloud, color_by = "tree_id",
#'                           color_mode = "categorical", resolution = 256)
#' @export
plot_cloud <- function(cloud, file = NULL, center = NULL, plot_width = NULL, zlim = NULL,
                       height_range = NULL, palette = NULL,
                       azimuth = 151, elevation = 31, point_px = 5L, edl_strength = 18,
                       resolution = 900L, color_by = "Z",
                       color_mode = c("auto", "continuous", "categorical"), color_range = NULL) {
  data <- cloud_data(cloud)
  color_mode <- match.arg(color_mode)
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
  check_cloud_number(azimuth, "azimuth", 92, 178)
  check_cloud_number(elevation, "elevation", 5, 80)
  check_cloud_number(point_px, "point_px", 1, 8, whole = TRUE)
  check_cloud_number(edl_strength, "edl_strength", 0, 500)
  check_cloud_number(resolution, "resolution", 128, 1200, whole = TRUE)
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
    stop("`zlim` must contain all Z values; use `color_range` to set only the colour scale.",
         call. = FALSE)
  }
  colors <- cloud_point_colors(data, color_by, color_mode, color_range, height_range, palette, zlim)

  settings <- list(plot_width = plot_width, zlim = zlim, x_ticks = cloud_ticks(c(0, plot_width)),
                   z_ticks = cloud_ticks(zlim))
  camera <- list(view = cloud_view(azimuth, elevation))
  frame <- plot_mild_perspective_frame(settings, camera, fit = TRUE)
  if (!is.finite(frame$distance) || frame$distance <= 0) {
    stop("The requested plot frame cannot be represented at this scale.", call. = FALSE)
  }
  buffers <- rasterize_point_disks(
    local_cloud_points(data, center, zlim), colors,
    frame$side * point_px / (2 * resolution), camera, frame, resolution, parallel = FALSE
  )
  shade <- if (edl_strength == 0) 1 else
    eye_dome_shade(buffers$linear_depth, buffers$a > 0, frame$side, edl_strength)
  layer <- cloud_rgba(buffers, shade = shade)
  figure <- cloud_figure_grob(layer, settings, frame$project)
  if (!is.null(file)) {
    save_cloud_png(figure, file, resolution)
  }
  figure
}

finite_cloud_vector <- function(x, size) {
  is.numeric(x) && !is.complex(x) && is.null(dim(x)) && length(x) == size && all(is.finite(x))
}

cloud_data <- function(cloud) {
  if (inherits(cloud, "LAS")) cloud <- cloud@data
  xyz <- c("X", "Y", "Z")
  if (!is.data.frame(cloud) || !all(xyz %in% names(cloud)) ||
      anyDuplicated(names(cloud)[names(cloud) %in% xyz])) {
    stop("`cloud` must be a lidR LAS or a data frame with unique X, Y, and Z columns.",
         call. = FALSE)
  }
  count <- nrow(cloud)
  if (count == 0L) stop("`cloud` contains no points.", call. = FALSE)
  if (!all(vapply(xyz, function(name) finite_cloud_vector(cloud[[name]], count), logical(1)))) {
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

cloud_figure_grob <- function(layer, settings, project) {
  panel <- grid::gTree(
    name = "cloud-panel",
    vp = grid::viewport(width = grid::unit(1, "snpc"), height = grid::unit(1, "snpc")),
    children = grid::gList(
      plot_panes_grob(settings, project),
      grid::rasterGrob(layer, width = 1, height = 1, interpolate = FALSE, name = "point-cloud"),
      plot_axes_grob(settings, project)
    )
  )
  grid::gTree(
    name = "lidRviz-cloud",
    children = grid::gList(
      grid::rectGrob(gp = grid::gpar(fill = "white", col = NA)),
      panel
    )
  )
}

save_cloud_png <- function(figure, file, resolution) {
  ragg::agg_png(file, width = resolution, height = resolution, res = 120 * resolution / 900,
                background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.draw(figure)
}
