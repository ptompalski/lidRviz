#' Reusable point, surface, camera, axis, frame, and rendering settings
#'
#' Pass these components to \code{\link{lidRviz}}, \code{\link{add_cloud}},
#' \code{\link{add_surface}}, \code{\link{plot_cloud}}, or
#' \code{\link{plot_surface}} (or the \code{set_*()} verbs) to reuse settings
#' across figures. Omitted point, surface, camera, and frame settings use the
#' plot defaults.
#'
#' @param size_px Point diameter in pixels at native size, a whole number from
#'   1 to 8. Defaults to 5.
#' @param color Optional single opaque R colour for constant colouring of a
#'   point cloud or surface layer. Mutually exclusive with attribute colouring
#'   (\code{color_by}, \code{color_mode}, \code{color_range}, \code{palette},
#'   and \code{guide}).
#' @param alpha Layer opacity in \code{(0, 1]} (default 1, fully opaque). Use
#'   values below 1 for translucent overlays such as a canopy height model
#'   draped over a point cloud.
#' @param azimuth Camera azimuth in degrees clockwise from north (0 to 360).
#'   Defaults to 151.
#' @param elevation Camera elevation in degrees above horizontal (5 to 80).
#'   Defaults to 31.
#' @param edl_strength Eye-Dome Lighting strength, from 0 (off) to 500.
#'   Defaults to 18.
#' @param projection Camera projection: \code{"perspective"} (the default)
#'   or \code{"orthographic"}. NULL leaves the default unchanged.
#' @param fov Perspective field of view in degrees (5 to 60). Larger values
#'   exaggerate perspective. NULL keeps the default mild view (about 14.25
#'   degrees). Do not supply \code{fov} for an orthographic camera.
#' @param color_by For \code{point_style()}, name of the column used to colour
#'   points (default \code{"Z"}). For \code{surface_style()}, \code{"Z"} (the
#'   default) colours by surface elevation/height; otherwise supply a column
#'   name (for data frame inputs), a layer name (for multi-layer
#'   \code{SpatRaster} inputs), or a matching single-layer \code{SpatRaster} or
#'   matrix to drape over the surface.
#' @param color_mode One of \code{"auto"}, \code{"continuous"}, or
#'   \code{"categorical"}. The default, \code{"auto"}, treats numeric
#'   columns as continuous and factors, character, and logical columns as
#'   categorical. Use \code{"categorical"} for numeric IDs or class codes.
#' @param color_range The lower and upper limits for continuous colouring.
#'   Values outside these limits use the nearest endpoint colour. In
#'   \code{\link{plot_cloud}} / \code{\link{add_cloud}}, defaults to the finite
#'   data range, except for \code{"Z"}, which uses explicit \code{zlim} or the
#'   data range extended to include -0.5 m and 0 m, with its lower limit raised
#'   to zero if the upper limit is positive. In \code{\link{plot_surface}} /
#'   \code{\link{add_surface}}, defaults to explicit \code{zlim} (when
#'   colouring by \code{"Z"}) or the finite data range without anchoring to
#'   zero. Automatic frame padding does not affect the colour scale. A constant
#'   attribute with a zero-width colour range uses a middle palette colour.
#' @param palette Opaque R colours. For continuous colouring, supply at least
#'   two colours ordered from low to high (default: Viridis). For categorical
#'   colouring, the default is a qualitative palette. An unnamed palette
#'   needs at least one colour per observed category, assigned in sorted
#'   order (factor level order for factors). Use names matching category
#'   values to keep colours consistent across clouds or surfaces.
#' @param guide An optional \code{\link{color_guide}()} for the point or
#'   surface colours. NULL omits the guide.
#' @param shading Surface shading mode for \code{surface_style()}:
#'   \code{"hillshade"} (default, directional diffuse lighting from surface
#'   normals), \code{"combined"} (directional hillshade plus Eye-Dome
#'   Lighting), \code{"matte"} (soft studio lighting with bright highlights,
#'   shaded undersides, and subtle Eye-Dome Lighting crease depth, suited to
#'   solid light colours and faceted surfaces), \code{"edl"} (Eye-Dome Lighting
#'   only), \code{"rayshader"} (additive sky ambient occlusion and ray-traced
#'   cast shadows via optional package \pkg{rayshader}; regular-grid surfaces
#'   only), or \code{"none"} (unshaded palette colours).
#' @param shading_strength Numeric shading intensity multiplier in
#'   \code{[0, 3]} (default 1). Values below 1 soften shadows and keep colours
#'   brighter; values above 1 deepen shadow contrast; 0 disables shading.
#' @param flat Logical; if \code{TRUE}, use per-triangle (flat) normals so
#'   individual triangular facets appear crisp instead of smoothly blended.
#'   Defaults to \code{FALSE}.
#' @param light_azimuth Illumination azimuth in degrees clockwise from north
#'   (0 to 360) for surface hillshading. Defaults to 225 (southwest, upper-left
#'   relative to the default camera).
#' @param light_elevation Illumination elevation in degrees above horizontal
#'   (0 to 90) for surface hillshading. Defaults to 45.
#' @param sides Logical; if \code{TRUE}, add vertical side walls around the
#'   surface perimeter down to the bottom of the frame (\code{zlim[1]}).
#'   Defaults to \code{FALSE}.
#' @param side_color Single opaque R colour for the side walls when
#'   \code{sides = TRUE}. Defaults to \code{"#E8EBEF"}.
#' @param base_plane Logical; if \code{TRUE}, draw a flat horizontal reference
#'   plane at the bottom of the frame (\code{zlim[1]}) beneath the surface
#'   footprint. Defaults to \code{FALSE}.
#' @param base_color Single opaque R colour for the base plane when
#'   \code{base_plane = TRUE}. Defaults to \code{"#7E828A"}.
#' @param base_shadow Logical; if \code{TRUE} (the default) and
#'   \code{base_plane = TRUE}, shade the base plane with a smooth soft ambient
#'   occlusion shadow cast by the surface above it.
#' @param z_scale Positive vertical exaggeration factor (default 1). Scales
#'   the displayed vertical dimension of all layers and the frame while keeping
#'   Z axis tick labels in true metres. Prefer setting \code{z_scale} in
#'   \code{\link{plot_frame}()} or \code{\link{set_frame}()}; \code{z_scale}
#'   in \code{surface_style()} is kept as a fallback for single-surface plots.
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
#' @param panel_px Reference side length in pixels for rasterizing each panel,
#'   a whole number from 128 to 3000 (default 900). Auto-fitting sets the final
#'   panel dimensions without changing point diameter. Increase \code{panel_px}
#'   when exporting large high-DPI figures with \code{\link{save_plot}()}.
#'   Facet labels and the guide take additional space in exported figures.
#' @param view_thinning \code{"auto"} (default) thins dense point clouds (more
#'   than 500,000 points) or large surface grids (more than 160,000 cells) at
#'   render time. \code{TRUE} always thins/downsamples and \code{FALSE} never
#'   does.
#' @param center The centre of the square plot frame, as an \code{X, Y} pair
#'   in the input coordinate system. Defaults to the midpoint of the input's
#'   XY bounds.
#' @param plot_width The side length of the square plot frame, in metres. By
#'   default, the smallest square around \code{center} that encloses the data
#'   is padded on each side by 5\% of its width. If all XY coordinates are at
#'   the centre, the default width is 1 m.
#' @param zlim The lower and upper bounds of the vertical frame, in metres.
#'   Defaults to the data's Z range with 5\% of its span added at each end.
#'   For a constant height, the margin is 5\% of the enclosing square's
#'   unpadded width (using at least 1 m as the reference width).
#' @return A settings object for the corresponding argument to
#'   \code{\link{lidRviz}}, \code{\link{plot_cloud}}, \code{\link{plot_surface}}
#'   (and \code{\link{thin_cloud_view}} for \code{camera_view} and
#'   \code{plot_frame}).
#'
#' @name plot_components
NULL

#' @rdname plot_components
#' @export
point_style <- function(size_px = NULL, color = NULL, color_by = NULL,
                        color_mode = NULL, color_range = NULL, palette = NULL,
                        alpha = NULL, guide = NULL) {
  check_cloud_component(guide, "color_guide", "guide")
  if (!is.null(color)) color <- check_constant_color(color)
  check_color_conflicts(color, color_by, color_mode, color_range, palette, guide)
  if (!is.null(alpha)) check_cloud_alpha(alpha)
  cloud_component("point_style", point_px = size_px, color = color, color_by = color_by,
                  color_mode = color_mode, color_range = color_range, palette = palette,
                  alpha = alpha, guide = guide)
}

#' @rdname plot_components
#' @export
surface_style <- function(color = NULL, color_by = NULL, color_mode = NULL,
                          color_range = NULL, palette = NULL, alpha = NULL,
                          guide = NULL, shading = NULL, shading_strength = NULL,
                          flat = NULL, light_azimuth = NULL,
                          light_elevation = NULL, sides = NULL,
                          side_color = NULL, base_plane = NULL,
                          base_color = NULL, base_shadow = NULL, z_scale = NULL) {
  check_cloud_component(guide, "color_guide", "guide")
  if (!is.null(color)) color <- check_constant_color(color)
  check_color_conflicts(color, color_by, color_mode, color_range, palette, guide)
  if (!is.null(alpha)) check_cloud_alpha(alpha)
  if (!is.null(shading)) {
    shading <- match.arg(shading, c("hillshade", "combined", "matte", "edl", "rayshader", "none"))
  }
  if (!is.null(shading_strength)) check_cloud_number(shading_strength, "shading_strength", 0, 3)
  if (!is.null(flat) && !identical(flat, TRUE) && !identical(flat, FALSE)) {
    stop("`flat` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.null(light_azimuth)) check_cloud_number(light_azimuth, "light_azimuth", 0, 360)
  if (!is.null(light_elevation)) check_cloud_number(light_elevation, "light_elevation", 0, 90)
  if (!is.null(sides) && !identical(sides, TRUE) && !identical(sides, FALSE)) {
    stop("`sides` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.null(side_color)) {
    side_color <- opaque_point_palette(side_color)
    if (length(side_color) != 1L) stop("`side_color` must be a single colour.", call. = FALSE)
  }
  if (!is.null(base_plane) && !identical(base_plane, TRUE) && !identical(base_plane, FALSE)) {
    stop("`base_plane` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.null(base_color)) {
    base_color <- opaque_point_palette(base_color)
    if (length(base_color) != 1L) stop("`base_color` must be a single colour.", call. = FALSE)
  }
  if (!is.null(base_shadow) && !identical(base_shadow, TRUE) && !identical(base_shadow, FALSE)) {
    stop("`base_shadow` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.null(z_scale)) check_cloud_number(z_scale, "z_scale", .Machine$double.eps, Inf)
  cloud_component("surface_style", color = color, color_by = color_by,
                  color_mode = color_mode, color_range = color_range, palette = palette,
                  alpha = alpha, guide = guide, shading = shading,
                  shading_strength = shading_strength, flat = flat,
                  light_azimuth = light_azimuth, light_elevation = light_elevation,
                  sides = sides, side_color = side_color, base_plane = base_plane,
                  base_color = base_color, base_shadow = base_shadow, z_scale = z_scale)
}

#' @rdname plot_components
#' @export
camera_view <- function(azimuth = NULL, elevation = NULL, projection = NULL, fov = NULL) {
  if (!is.null(azimuth)) check_cloud_number(azimuth, "azimuth", 0, 360)
  if (!is.null(elevation)) check_cloud_number(elevation, "elevation", 5, 80)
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
render_options <- function(panel_px = 900L, view_thinning = "auto", edl_strength = 18) {
  check_cloud_number(panel_px, "panel_px", 128, 3000, whole = TRUE)
  if (!identical(view_thinning, "auto") && !identical(view_thinning, TRUE) &&
      !identical(view_thinning, FALSE)) {
    stop('`view_thinning` must be "auto", TRUE, or FALSE.', call. = FALSE)
  }
  check_cloud_number(edl_strength, "edl_strength", 0, 500)
  cloud_component("render_options", panel_px = panel_px,
                  view_thinning = view_thinning, edl_strength = edl_strength)
}

#' @rdname plot_components
#' @export
plot_frame <- function(center = NULL, plot_width = NULL, zlim = NULL, z_scale = NULL) {
  if (!is.null(center) && !finite_cloud_vector(center, 2L)) {
    stop("`center` must be a finite numeric pair (X, Y).", call. = FALSE)
  }
  if (!is.null(plot_width) && (!finite_cloud_vector(plot_width, 1L) || plot_width <= 0)) {
    stop("`plot_width` must be a positive finite width in metres.", call. = FALSE)
  }
  if (!is.null(zlim)) check_cloud_limits(zlim, "zlim")
  if (!is.null(z_scale)) check_cloud_number(z_scale, "z_scale", .Machine$double.eps, Inf)
  cloud_component("plot_frame", center = center, plot_width = plot_width,
                  zlim = zlim, z_scale = z_scale)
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
  check_cloud_number(options$azimuth, "azimuth", 0, 360)
  check_cloud_number(options$elevation, "elevation", 5, 80)
  options
}

check_cloud_label <- function(x, name) {
  if (!is.null(x) && (!is.character(x) || length(x) != 1L || is.na(x))) {
    stop(sprintf("`%s` must be a single string or NULL.", name), call. = FALSE)
  }
}

check_cloud_alpha <- function(alpha) {
  if (!finite_cloud_vector(alpha, 1L) || alpha <= 0 || alpha > 1) {
    stop("`alpha` must be a finite number in (0, 1].", call. = FALSE)
  }
}

check_constant_color <- function(color) {
  color <- opaque_point_palette(color)
  if (length(color) != 1L) {
    stop("`color` must be a single opaque R colour.", call. = FALSE)
  }
  unname(color)
}

check_color_conflicts <- function(color, color_by, color_mode, color_range, palette, guide) {
  if (is.null(color)) return(invisible(NULL))
  if (!is.null(guide)) {
    stop("`guide` cannot be used with constant `color`.", call. = FALSE)
  }
  if (!is.null(color_by) || !is.null(color_mode) || !is.null(color_range) || !is.null(palette)) {
    stop("Supply either constant `color` or attribute colouring (`color_by`/`palette`), not both.",
         call. = FALSE)
  }
  invisible(NULL)
}
