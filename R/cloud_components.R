#' Reusable point, camera, lighting, and axis settings
#'
#' Pass these components to \code{\link{plot_cloud}} to reuse settings across
#' figures. Non-NULL point, camera, and lighting settings override the
#' corresponding individual arguments to \code{plot_cloud()}.
#'
#' @param size_px,azimuth,elevation,edl_strength See the \code{point_px},
#'   \code{azimuth}, \code{elevation}, and \code{edl_strength} arguments to
#'   \code{\link{plot_cloud}}, respectively.
#' @param color_by,color_mode,color_range,palette See \code{\link{plot_cloud}}.
#' @param x_breaks,y_breaks,z_breaks Numeric tick positions in metres. NULL uses
#'   automatic breaks; use \code{numeric(0)} for no ticks. Breaks outside the
#'   frame are omitted. Horizontal positions are distances within the frame.
#' @param x_label,y_label,z_label Axis titles. NULL omits the corresponding title.
#' @param show_axes,show_grid,show_panes Logical; show the projected axes,
#'   grid lines, and background panes, respectively.
#' @param text_size Size of tick labels in points; titles are two points larger.
#' @param text_color Colour of the axes, tick marks, and labels.
#' @return A settings object for the corresponding argument to
#'   \code{\link{plot_cloud}}.
#'
#' @name cloud_components
NULL

#' @rdname cloud_components
#' @export
cloud_points <- function(size_px = NULL, color_by = NULL, color_mode = NULL,
                         color_range = NULL, palette = NULL) {
  cloud_component("cloud_points", point_px = size_px, color_by = color_by,
                  color_mode = color_mode, color_range = color_range, palette = palette)
}

#' @rdname cloud_components
#' @export
cloud_camera <- function(azimuth = NULL, elevation = NULL) {
  cloud_component("cloud_camera", azimuth = azimuth, elevation = elevation)
}

#' @rdname cloud_components
#' @export
cloud_lighting <- function(edl_strength = NULL) {
  cloud_component("cloud_lighting", edl_strength = edl_strength)
}

#' @rdname cloud_components
#' @export
cloud_axes <- function(x_breaks = NULL, y_breaks = NULL, z_breaks = NULL,
                       x_label = NULL, y_label = NULL, z_label = NULL,
                       show_axes = TRUE, show_grid = TRUE, show_panes = TRUE,
                       text_size = 12, text_color = "#253037") {
  for (name in c("x_breaks", "y_breaks", "z_breaks")) {
    breaks <- get(name)
    if (!is.null(breaks) && !finite_cloud_vector(breaks, length(breaks))) {
      stop(sprintf("`%s` must be a finite numeric vector or NULL.", name), call. = FALSE)
    }
  }
  for (name in c("x_label", "y_label", "z_label")) check_cloud_label(get(name), name)
  for (name in c("show_axes", "show_grid", "show_panes")) {
    value <- get(name)
    if (!identical(value, TRUE) && !identical(value, FALSE)) {
      stop(sprintf("`%s` must be TRUE or FALSE.", name), call. = FALSE)
    }
  }
  check_cloud_number(text_size, "text_size", .Machine$double.eps, Inf)
  text_color <- opaque_point_palette(text_color)
  if (length(text_color) != 1L) stop("`text_color` must be a single colour.", call. = FALSE)
  cloud_component("cloud_axes", x_breaks = x_breaks, y_breaks = y_breaks, z_breaks = z_breaks,
                  x_label = x_label, y_label = y_label, z_label = z_label,
                  show_axes = show_axes, show_grid = show_grid, show_panes = show_panes,
                  text_size = text_size, text_color = text_color)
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

check_cloud_label <- function(x, name) {
  if (!is.null(x) && (!is.character(x) || length(x) != 1L || is.na(x))) {
    stop(sprintf("`%s` must be a single string or NULL.", name), call. = FALSE)
  }
}
