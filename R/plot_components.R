#' Reusable point, camera, lighting, axis, and rendering settings
#'
#' Pass these components to \code{\link{plot_lidar}} to reuse settings across
#' figures. Omitted point, camera, and lighting settings use the plot defaults.
#'
#' @param size_px Point diameter in pixels at native size, a whole number from
#'   1 to 8. Defaults to 5.
#' @param azimuth Camera azimuth in degrees clockwise from north (92 to 178).
#'   Defaults to 151.
#' @param elevation Camera elevation in degrees above horizontal (5 to 80).
#'   Defaults to 31.
#' @param strength Eye-Dome Lighting strength, from 0 (off) to 500.
#'   Defaults to 18.
#' @param projection Camera projection: \code{"perspective"} (the default)
#'   or \code{"orthographic"}. NULL leaves the default unchanged.
#' @param fov Perspective field of view in degrees (5 to 60). Larger values
#'   exaggerate perspective. NULL keeps the default mild view (about 14.25
#'   degrees). Do not supply \code{fov} for an orthographic camera.
#' @param color_by Name of the column used to colour points. Defaults to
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
#' @param palette Opaque R colours. For continuous colouring, supply at least
#'   two colours ordered from low to high (default: Viridis). For categorical
#'   colouring, the default is a qualitative palette. An unnamed palette
#'   needs at least one colour per observed category, assigned in sorted
#'   order (factor level order for factors). Use names matching category
#'   values to keep colours consistent across clouds.
#' @param x_breaks,y_breaks,z_breaks Numeric tick positions in metres. NULL uses
#'   automatic breaks; use \code{numeric(0)} for no ticks. Breaks outside the
#'   frame are omitted. Horizontal positions are distances within the frame.
#' @param x_label,y_label,z_label Axis titles. NULL omits the corresponding title.
#' @param show_axes,show_grid,show_panes Logical; show the projected axes,
#'   grid lines, and background panes, respectively.
#' @param text_size Size of tick labels in points; titles are two points larger.
#' @param text_color Colour of the axes, tick marks, and labels.
#' @param show_tick_labels Logical; show the numeric tick labels. Tick marks
#'   and grid lines are unaffected.
#' @param resolution Reference side length in pixels for rendering each panel,
#'   a whole number from 128 to 1200. Auto-fitting sets the final panel
#'   dimensions without changing the point diameter. Facet labels and the
#'   guide take additional space in the PNG.
#' @param view_thinning \code{"auto"} (default) thins panels with more than
#'   500,000 input points. \code{TRUE} always thins and \code{FALSE} never
#'   thins. Each panel keeps the nearest point per screen-space cell, using
#'   a finer grid for smaller points or higher panel resolutions.
#' @return A settings object for the corresponding argument to
#'   \code{\link{plot_lidar}}.
#'
#' @name plot_components
NULL

#' @rdname plot_components
#' @export
point_style <- function(size_px = NULL, color_by = NULL, color_mode = NULL,
                         color_range = NULL, palette = NULL) {
  cloud_component("point_style", point_px = size_px, color_by = color_by,
                  color_mode = color_mode, color_range = color_range, palette = palette)
}

#' @rdname plot_components
#' @export
camera_view <- function(azimuth = NULL, elevation = NULL, projection = NULL, fov = NULL) {
  if (!is.null(projection)) projection <- match.arg(projection, c("perspective", "orthographic"))
  if (!is.null(fov)) {
    if (identical(projection, "orthographic")) {
      stop("`fov` is only used for perspective projection.", call. = FALSE)
    }
    check_cloud_number(fov, "fov", 5, 60)
  }
  cloud_component("camera_view", azimuth = azimuth, elevation = elevation,
                  projection = projection, fov = fov)
}

#' @rdname plot_components
#' @export
eye_dome <- function(strength = NULL) {
  cloud_component("eye_dome", edl_strength = strength)
}

#' @rdname plot_components
#' @export
render_options <- function(resolution = 900L, view_thinning = "auto") {
  check_cloud_number(resolution, "resolution", 128, 1200, whole = TRUE)
  if (!identical(view_thinning, "auto") && !identical(view_thinning, TRUE) &&
      !identical(view_thinning, FALSE)) {
    stop('`view_thinning` must be "auto", TRUE, or FALSE.', call. = FALSE)
  }
  cloud_component("render_options", resolution = resolution, view_thinning = view_thinning)
}

#' @rdname plot_components
#' @export
axis_style <- function(x_breaks = NULL, y_breaks = NULL, z_breaks = NULL,
                       x_label = NULL, y_label = NULL, z_label = NULL,
                       show_axes = TRUE, show_grid = TRUE, show_panes = TRUE,
                       text_size = 12, text_color = "#253037", show_tick_labels = TRUE) {
  for (name in c("x_breaks", "y_breaks", "z_breaks")) {
    breaks <- get(name)
    if (!is.null(breaks) && !finite_cloud_vector(breaks, length(breaks))) {
      stop(sprintf("`%s` must be a finite numeric vector or NULL.", name), call. = FALSE)
    }
  }
  for (name in c("x_label", "y_label", "z_label")) check_cloud_label(get(name), name)
  for (name in c("show_axes", "show_grid", "show_panes", "show_tick_labels")) {
    value <- get(name)
    if (!identical(value, TRUE) && !identical(value, FALSE)) {
      stop(sprintf("`%s` must be TRUE or FALSE.", name), call. = FALSE)
    }
  }
  check_cloud_number(text_size, "text_size", .Machine$double.eps, Inf)
  text_color <- opaque_point_palette(text_color)
  if (length(text_color) != 1L) stop("`text_color` must be a single colour.", call. = FALSE)
  cloud_component("axis_style", x_breaks = x_breaks, y_breaks = y_breaks, z_breaks = z_breaks,
                  x_label = x_label, y_label = y_label, z_label = z_label,
                  show_axes = show_axes, show_grid = show_grid, show_panes = show_panes,
                  text_size = text_size, text_color = text_color,
                  show_tick_labels = show_tick_labels)
}

cloud_component <- function(class, ...) {
  values <- list(...)
  structure(values[!vapply(values, is.null, logical(1))], class = class)
}

check_cloud_component <- function(x, class, name) {
  if (!is.null(x) && !inherits(x, class)) {
    stop(sprintf("`%s` must be created with `%s()` or be NULL.", name, class), call. = FALSE)
  }
}

merge_cloud_component <- function(values, component) {
  values[names(component)] <- component
  values
}

cloud_camera_options <- function(camera) {
  check_cloud_component(camera, "camera_view", "camera")
  options <- merge_cloud_component(
    list(azimuth = 151, elevation = 31, projection = "perspective"), camera
  )
  check_cloud_number(options$azimuth, "azimuth", 92, 178)
  check_cloud_number(options$elevation, "elevation", 5, 80)
  options
}

check_cloud_label <- function(x, name) {
  if (!is.null(x) && (!is.character(x) || length(x) != 1L || is.na(x))) {
    stop(sprintf("`%s` must be a single string or NULL.", name), call. = FALSE)
  }
}
