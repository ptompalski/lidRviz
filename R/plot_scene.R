#' Create and compose a 3D LiDAR scene
#'
#' Build a static 3D figure from one or more point clouds and surface models
#' using a pipeable interface. Start with \code{lidRviz()}, add data layers
#' with \code{\link{add_cloud}()} and \code{\link{add_surface}()}, and
#' configure shared scene settings with \code{\link{set_camera}()},
#' \code{\link{set_axes}()}, \code{\link{set_frame}()},
#' \code{\link{set_render}()}, and \code{\link{set_facets}()}.
#'
#' Scenes are rendered lazily when printed, drawn with \code{grid::grid.draw()},
#' exported with \code{\link{save_plot}()}, or materialized explicitly with
#' \code{\link{render_scene}()}. All layers share one spatial frame, vertical
#' exaggeration (\code{z_scale}), and camera, and are composited in 3D using
#' camera-space depth buffers so points and surfaces occlude and blend cleanly.
#'
#' @param camera,axes,frame,render,facets Optional reusable settings from
#'   \code{\link{camera_view}()}, \code{\link{axis_style}()},
#'   \code{\link{plot_frame}()}, \code{\link{render_options}()}, and
#'   \code{\link{facet_by}()}, respectively. NULL uses the defaults.
#' @param scene A scene object created with \code{lidRviz()}, or a rendered
#'   plot returned by \code{\link{plot_cloud}()} or \code{\link{plot_surface}()}.
#' @param data For \code{add_cloud()}, a \pkg{lidR} LAS object or a data frame
#'   with finite numeric \code{X}, \code{Y}, and \code{Z} columns in metres.
#'   For \code{add_surface()}, a \pkg{terra} \code{SpatRaster}, numeric matrix,
#'   regular-grid data frame with \code{X}, \code{Y}, and \code{Z} columns, or
#'   a \code{"lidRviz_tin"} mesh from \code{\link{surface_tin}()}.
#' @param style Optional reusable \code{\link{point_style}()} (for
#'   \code{add_cloud()}) or \code{\link{surface_style}()} (for
#'   \code{add_surface()}). Inline arguments override fields in \code{style}.
#' @inheritParams plot_components
#' @param by For \code{set_facets()}, a column name, \code{"layer"} (for a
#'   multi-layer \code{SpatRaster}), a \code{\link{facet_by}()} object, or
#'   \code{NULL} to clear faceting (when \code{ncol} is also \code{NULL}).
#' @param ncol For \code{set_facets()}, maximum number of panels per row.
#'
#' @return
#' \code{lidRviz()}, \code{add_cloud()}, \code{add_surface()}, and all
#' \code{set_*()} functions return a lazy scene object of class
#' \code{"lidRviz_scene"}. \code{render_scene()} returns a \pkg{grid} grob of
#' class \code{"lidRviz_plot"}.
#'
#' @examples
#' xy <- seq(-6, 6, by = 1)
#' chm <- outer(xy, xy, function(y, x) 8 + 4 * exp(-(x^2 + y^2) / 18))
#' cloud <- data.frame(
#'   X = c(0, 2, -2, 1, -1, 0),
#'   Y = c(0, -1, 2, 1, -2, 0),
#'   Z = c(1, 5, 6, 9, 7, 14)
#' )
#' scene <- lidRviz() |>
#'   add_cloud(cloud, size_px = 5) |>
#'   add_surface(chm, color = "#6BAED6", alpha = 0.45) |>
#'   set_axes(z_label = "Height (m)") |>
#'   set_render(panel_px = 200)
#' scene
#' @name lidRviz_scene
NULL

#' @rdname lidRviz_scene
#' @export
lidRviz <- function(camera = NULL, axes = NULL, frame = NULL,
                    render = NULL, facets = NULL) {
  check_cloud_component(camera, "camera_view", "camera")
  check_cloud_component(axes, "axis_style", "axes")
  check_cloud_component(frame, "plot_frame", "frame")
  check_cloud_component(render, "render_options", "render")
  check_cloud_component(facets, "facet_by", "facets")
  if (!is.null(camera)) cloud_camera_options(camera)
  structure(
    list(layers = list(), camera = camera, axes = axes, frame = frame,
         render = render, facets = facets),
    class = "lidRviz_scene"
  )
}

as_lidRviz_scene <- function(scene) {
  if (inherits(scene, "lidRviz_scene")) return(scene)
  if (inherits(scene, "lidRviz_plot")) {
    spec <- attr(scene, "lidRviz_scene")
    if (inherits(spec, "lidRviz_scene")) return(spec)
  }
  stop("`scene` must be created with `lidRviz()`, `plot_cloud()`, or `plot_surface()`.",
       call. = FALSE)
}

merge_layer_style <- function(defaults, style, inline) {
  base <- if (is.null(style)) list() else unclass(style)
  color_attrs <- c("color_by", "color_mode", "color_range", "palette", "guide")
  if (!is.null(inline[["color"]])) {
    base[color_attrs] <- NULL
  } else if (any(color_attrs %in% names(inline))) {
    base[["color"]] <- NULL
  }
  merged <- merge_cloud_component(defaults, base)
  merge_cloud_component(merged, inline)
}

#' @rdname lidRviz_scene
#' @export
add_cloud <- function(scene, data, style = NULL, size_px = NULL, color = NULL,
                      color_by = NULL, color_mode = NULL, color_range = NULL,
                      palette = NULL, alpha = NULL, guide = NULL) {
  scene <- as_lidRviz_scene(scene)
  data <- cloud_data(data)
  bounds <- cloud_coordinate_bounds(data)
  check_cloud_component(style, "point_style", "style")
  inline <- point_style(
    size_px = size_px, color = color, color_by = color_by,
    color_mode = color_mode, color_range = color_range, palette = palette,
    alpha = alpha, guide = guide
  )
  defaults <- list(
    point_px = 5L, color = NULL, color_by = "Z", color_mode = "auto",
    color_range = NULL, palette = NULL, alpha = 1, guide = NULL
  )
  options <- merge_layer_style(defaults, style, inline)
  options$color_mode <- match.arg(options$color_mode, c("auto", "continuous", "categorical"))
  check_cloud_number(options$point_px, "size_px", 1, 8, whole = TRUE)
  check_cloud_alpha(options$alpha)
  layer <- list(type = "cloud", data = data, bounds = bounds, options = options)
  scene$layers <- c(scene$layers, list(layer))
  scene
}

#' @rdname lidRviz_scene
#' @export
add_surface <- function(scene, data, style = NULL, color = NULL,
                        color_by = NULL, color_mode = NULL, color_range = NULL,
                        palette = NULL, alpha = NULL, guide = NULL,
                        shading = NULL, shading_strength = NULL, flat = NULL,
                        light_azimuth = NULL, light_elevation = NULL,
                        sides = NULL, side_color = NULL, base_plane = NULL,
                        base_color = NULL, base_shadow = NULL) {
  scene <- as_lidRviz_scene(scene)
  check_surface_input(data)
  check_cloud_component(style, "surface_style", "style")
  inline <- surface_style(
    color = color, color_by = color_by, color_mode = color_mode,
    color_range = color_range, palette = palette, alpha = alpha, guide = guide,
    shading = shading, shading_strength = shading_strength, flat = flat,
    light_azimuth = light_azimuth, light_elevation = light_elevation,
    sides = sides, side_color = side_color, base_plane = base_plane,
    base_color = base_color, base_shadow = base_shadow
  )
  defaults <- list(
    color = NULL, color_by = "Z", color_mode = "auto", color_range = NULL,
    palette = NULL, alpha = 1, guide = NULL, shading = "hillshade",
    shading_strength = 1, flat = FALSE, light_azimuth = 225,
    light_elevation = 45, sides = FALSE, side_color = "#E8EBEF",
    base_plane = FALSE, base_color = "#7E828A", base_shadow = TRUE,
    z_scale = NULL
  )
  options <- merge_layer_style(defaults, style, inline)
  if (identical(options$shading, "rayshader")) {
    if (inherits(data, "lidRviz_tin")) {
      stop('`shading = "rayshader"` is only supported for regular-grid surfaces; use "matte", "combined", or "hillshade" for TIN surfaces.',
           call. = FALSE)
    }
    if (!requireNamespace("rayshader", quietly = TRUE)) {
      stop('Package `rayshader` is required for `shading = "rayshader"`.', call. = FALSE)
    }
  }
  options$color_mode <- match.arg(options$color_mode, c("auto", "continuous", "categorical"))
  check_cloud_alpha(options$alpha)
  layer <- list(type = "surface", data = data, options = options)
  scene$layers <- c(scene$layers, list(layer))
  scene
}

check_surface_input <- function(data) {
  if (inherits(data, "lidRviz_tin")) {
    if (!is.data.frame(data$vertices) || !is.matrix(data$triangles) ||
        nrow(data$triangles) < 1L || ncol(data$triangles) != 3L) {
      stop("`data` is not a valid `lidRviz_tin` object; create one with `surface_tin()`.",
           call. = FALSE)
    }
    return(invisible(NULL))
  }
  if (inherits(data, "SpatRaster")) {
    if (!requireNamespace("terra", quietly = TRUE)) {
      stop("Package `terra` is required to plot SpatRaster objects.", call. = FALSE)
    }
    if (terra::nrow(data) < 2L || terra::ncol(data) < 2L || terra::nlyr(data) < 1L) {
      stop("`data` must be a SpatRaster with at least 2 rows, 2 columns, and 1 layer.",
           call. = FALSE)
    }
    return(invisible(NULL))
  }
  if (is.matrix(data)) {
    if (!is.numeric(data) || is.complex(data)) {
      stop("A matrix `data` must be numeric.", call. = FALSE)
    }
    if (nrow(data) < 2L || ncol(data) < 2L) {
      stop("`data` matrix must have at least 2 rows and 2 columns.", call. = FALSE)
    }
    return(invisible(NULL))
  }
  if (is.data.frame(data)) {
    xyz <- c("X", "Y", "Z")
    if (!all(xyz %in% names(data)) || anyDuplicated(names(data)[names(data) %in% xyz])) {
      stop("`data` must have unique X, Y, and Z columns.", call. = FALSE)
    }
    if (nrow(data) == 0L) stop("`data` contains no grid cells.", call. = FALSE)
    return(invisible(NULL))
  }
  stop("`data` must be a terra SpatRaster, numeric matrix, regular-grid data frame with X, Y, and Z columns, or a `surface_tin()` object.",
       call. = FALSE)
}

#' @rdname lidRviz_scene
#' @export
set_camera <- function(scene, camera = NULL, azimuth = NULL, elevation = NULL,
                       projection = NULL, fov = NULL) {
  scene <- as_lidRviz_scene(scene)
  check_cloud_component(camera, "camera_view", "camera")
  inline <- camera_view(azimuth = azimuth, elevation = elevation,
                        projection = projection, fov = fov)
  base <- if (is.null(scene$camera)) list() else unclass(scene$camera)
  if (!is.null(camera)) base <- merge_cloud_component(base, camera)
  if (identical(inline$projection, "orthographic") && is.null(fov)) {
    base$fov <- NULL
  } else if (identical(camera$projection, "orthographic") && is.null(camera$fov) && is.null(fov)) {
    base$fov <- NULL
  }
  base <- merge_cloud_component(base, inline)
  merged <- do.call(camera_view, base)
  cloud_camera_options(merged)
  scene$camera <- merged
  scene
}

#' @rdname lidRviz_scene
#' @export
set_axes <- function(scene, axes = NULL, x_breaks = NULL, y_breaks = NULL,
                     z_breaks = NULL, x_label = NULL, y_label = NULL,
                     z_label = NULL, show_axes = NULL, show_grid = NULL,
                     show_panes = NULL, text_size = NULL, text_color = NULL,
                     show_tick_labels = NULL) {
  scene <- as_lidRviz_scene(scene)
  check_cloud_component(axes, "axis_style", "axes")
  base <- if (is.null(scene$axes)) list() else unclass(scene$axes)
  if (!is.null(axes)) base <- merge_cloud_component(base, axes)
  inline <- list(
    x_breaks = x_breaks, y_breaks = y_breaks, z_breaks = z_breaks,
    x_label = x_label, y_label = y_label, z_label = z_label,
    show_axes = show_axes, show_grid = show_grid, show_panes = show_panes,
    text_size = text_size, text_color = text_color,
    show_tick_labels = show_tick_labels
  )
  inline <- inline[!vapply(inline, is.null, logical(1))]
  base <- merge_cloud_component(base, inline)
  scene$axes <- do.call(axis_style, base)
  scene
}

#' @rdname lidRviz_scene
#' @export
set_frame <- function(scene, frame = NULL, center = NULL, plot_width = NULL,
                      zlim = NULL, z_scale = NULL) {
  scene <- as_lidRviz_scene(scene)
  check_cloud_component(frame, "plot_frame", "frame")
  inline <- plot_frame(center = center, plot_width = plot_width,
                       zlim = zlim, z_scale = z_scale)
  base <- if (is.null(scene$frame)) list() else unclass(scene$frame)
  if (!is.null(frame)) base <- merge_cloud_component(base, frame)
  base <- merge_cloud_component(base, inline)
  scene$frame <- do.call(plot_frame, base)
  scene
}

#' @rdname lidRviz_scene
#' @export
set_render <- function(scene, render = NULL, panel_px = NULL,
                       view_thinning = NULL, edl_strength = NULL) {
  scene <- as_lidRviz_scene(scene)
  check_cloud_component(render, "render_options", "render")
  base <- if (is.null(scene$render)) list() else unclass(scene$render)
  if (!is.null(render)) base <- merge_cloud_component(base, render)
  inline <- list(panel_px = panel_px, view_thinning = view_thinning,
                 edl_strength = edl_strength)
  inline <- inline[!vapply(inline, is.null, logical(1))]
  base <- merge_cloud_component(base, inline)
  scene$render <- do.call(render_options, base)
  scene
}

#' @rdname lidRviz_scene
#' @export
set_facets <- function(scene, by = NULL, ncol = NULL) {
  scene <- as_lidRviz_scene(scene)
  if (inherits(by, "facet_by")) {
    base <- unclass(by)
    if (!is.null(ncol)) base$ncol <- ncol
    scene$facets <- do.call(facet_by, base)
  } else if (!is.null(by)) {
    new_ncol <- if (!is.null(ncol)) ncol else if (!is.null(scene$facets)) scene$facets$ncol
    scene$facets <- facet_by(by = by, ncol = new_ncol)
  } else if (!is.null(ncol)) {
    if (is.null(scene$facets)) {
      stop("Supply `by` to configure facets.", call. = FALSE)
    }
    scene$facets <- facet_by(by = scene$facets$by, ncol = ncol)
  } else {
    scene$facets <- NULL
  }
  scene
}

#' @rdname lidRviz_scene
#' @export
render_scene <- function(scene) {
  if (inherits(scene, "lidRviz_plot")) return(scene)
  if (!inherits(scene, "lidRviz_scene")) {
    stop("`scene` must be created with `lidRviz()`, `plot_cloud()`, or `plot_surface()`.",
         call. = FALSE)
  }
  if (!length(scene$layers)) {
    stop("Scene has no layers. Add data with `add_cloud()` or `add_surface()`.",
         call. = FALSE)
  }

  camera_options <- cloud_camera_options(scene$camera)
  render <- if (is.null(scene$render)) render_options() else scene$render
  panel_px <- render$panel_px
  view_thinning <- render$view_thinning
  edl_strength <- render$edl_strength
  frame <- scene$frame
  axes <- scene$axes
  facets <- scene$facets

  prepared <- prepare_scene_layers(scene$layers, facets)
  layers <- prepared$layers
  panel_names <- prepared$panel_names
  n_panels <- if (is.null(panel_names)) 1L else length(panel_names)

  bounds <- combine_layer_bounds(layers)
  z_scale <- resolve_scene_z_scale(frame, layers)
  settings <- cloud_frame_settings(NULL, frame$center, frame$plot_width, frame$zlim,
                                   axes, bounds)
  settings$z_scale <- z_scale

  scales <- lapply(layers, build_layer_scale, zlim = frame$zlim)
  guides <- Map(function(layer, scale) {
    if (!is.null(scale) && !is.null(layer$options$guide)) {
      list(
        grob = cloud_guide_grob(scale, layer$options$guide),
        position = guide_effective_position(layer$options$guide)
      )
    }
  }, layers, scales)
  legend <- assemble_guide_grobs(guides)

  geometry <- cloud_camera_frame(settings, camera_options)
  frame_geom <- geometry$frame
  panes <- plot_panes_grob(settings, frame_geom$project, azimuth = camera_options$azimuth)
  axes_grob <- plot_axes_grob(settings, frame_geom$project, azimuth = camera_options$azimuth)
  dpi <- 120 * panel_px / 900
  fit <- cloud_panel_fit(frame_geom$project(plot_box_corners(settings)), axes_grob, panel_px, dpi)

  render_panel <- function(p_idx) {
    pname <- if (is.null(panel_names)) NULL else panel_names[p_idx]
    buffers_list <- list()
    for (i in seq_along(layers)) {
      layer <- layers[[i]]
      scale <- scales[[i]]
      bufs <- render_layer_for_panel(
        layer, scale, pname, settings, geometry, frame_geom,
        panel_px, view_thinning, edl_strength
      )
      if (!is.null(bufs)) buffers_list <- c(buffers_list, bufs)
    }
    rgba <- if (length(buffers_list) == 1L) {
      cloud_rgba(buffers_list[[1L]], shade = 1)
    } else {
      composite_scene_layers(buffers_list)
    }
    cloud_panel_grob(rgba, panes, axes_grob, fit)
  }

  panels <- lapply(seq_len(n_panels), render_panel)
  groups <- if (is.null(panel_names)) NULL else {
    g <- as.list(seq_along(panel_names))
    names(g) <- panel_names
    g
  }
  layout <- cloud_figure_layout(groups, facets, legend)
  figure <- cloud_figure_grob(panels, layout, legend)
  attr(figure, "lidRviz_export") <- list(panels = panels, layout = layout,
                                         legend = legend, dpi = dpi,
                                         panel_px = panel_px)
  attr(figure, "lidRviz_scene") <- scene
  class(figure) <- c("lidRviz_plot", class(figure))
  figure
}

#' @export
print.lidRviz_scene <- function(x, ...) {
  print(render_scene(x), ...)
  invisible(x)
}

#' @exportS3Method grid::grid.draw
grid.draw.lidRviz_scene <- function(x, recording = TRUE) {
  grid::grid.draw(render_scene(x), recording = recording)
}

prepare_scene_layers <- function(layers, facets) {
  n_layers <- length(layers)
  if (is.null(facets)) {
    prepared <- lapply(layers, prepare_single_layer, facets = NULL)
    return(list(layers = prepared, panel_names = NULL))
  }
  if (n_layers == 1L) {
    one <- prepare_single_layer(layers[[1L]], facets = facets)
    return(list(layers = list(one), panel_names = one$panel_names))
  }
  prepared <- lapply(layers, function(layer) {
    layer_facets <- if (layer_supports_facets(layer, facets)) facets else NULL
    prepare_single_layer(layer, facets = layer_facets)
  })
  faceted_names <- lapply(prepared, function(l) if (l$faceted) l$panel_names)
  faceted_names <- Filter(Negate(is.null), faceted_names)
  if (!length(faceted_names)) {
    stop(sprintf("Facet `by` ('%s') did not match any layer in the scene.", facets$by),
         call. = FALSE)
  }
  panel_names <- unique(unlist(faceted_names, use.names = FALSE))
  list(layers = prepared, panel_names = panel_names)
}

layer_supports_facets <- function(layer, facets) {
  if (layer$type == "cloud") {
    return(facets$by %in% names(layer$data))
  }
  if (inherits(layer$data, "SpatRaster")) {
    return(identical(facets$by, "layer"))
  }
  if (is.data.frame(layer$data)) {
    return(facets$by %in% names(layer$data))
  }
  FALSE
}

prepare_single_layer <- function(layer, facets) {
  if (layer$type == "cloud") {
    groups <- cloud_panel_groups(layer$data, facets)
    layer$groups <- groups
    layer$panel_names <- if (is.null(groups)) NULL else names(groups)
    layer$faceted <- !is.null(groups)
    return(layer)
  }
  eff_color_by <- if (!is.null(layer$options$color)) "Z" else layer$options$color_by
  parsed <- surface_data(layer$data, facets, eff_color_by)
  layer$parsed <- parsed
  layer$bounds <- parsed$bounds
  layer$panel_names <- parsed$panel_names
  layer$faceted <- !is.null(parsed$panel_names)
  layer
}

combine_layer_bounds <- function(layers) {
  xs <- unlist(lapply(layers, function(l) l$bounds$X), use.names = FALSE)
  ys <- unlist(lapply(layers, function(l) l$bounds$Y), use.names = FALSE)
  zs <- unlist(lapply(layers, function(l) l$bounds$Z), use.names = FALSE)
  list(X = range(xs), Y = range(ys), Z = range(zs))
}

resolve_scene_z_scale <- function(frame, layers) {
  if (!is.null(frame$z_scale)) return(frame$z_scale)
  scales <- unlist(lapply(layers, function(l) l$options$z_scale), use.names = FALSE)
  if (!length(scales)) return(1)
  if (any(abs(scales - scales[1L]) > 1e-12)) {
    stop("Conflicting `z_scale` values across layers; set a shared `z_scale` with `set_frame(z_scale = ...)`.",
         call. = FALSE)
  }
  scales[1L]
}

build_layer_scale <- function(layer, zlim) {
  opts <- layer$options
  if (!is.null(opts$color)) return(NULL)
  if (layer$type == "cloud") {
    cloud_color_scale(
      layer$data, opts$color_by, opts$color_mode, opts$color_range,
      opts$palette, zlim, layer$bounds$Z
    )
  } else {
    surface_color_scale(
      layer$parsed$panels, layer$parsed$color_name, opts$color_mode,
      opts$color_range, opts$palette, zlim, layer$bounds$Z
    )
  }
}

render_layer_for_panel <- function(layer, scale, pname, settings, geometry,
                                   frame_geom, panel_px, view_thinning,
                                   edl_strength) {
  opts <- layer$options
  if (layer$type == "cloud") {
    rows <- NULL
    if (layer$faceted) {
      idx <- match(pname, layer$panel_names)
      if (is.na(idx)) return(NULL)
      rows <- layer$groups[[idx]]
      if (!length(rows)) return(NULL)
    }
    radius <- frame_geom$side * opts$point_px / (2 * panel_px)
    bins <- min(panel_px, ceiling(2.5 * panel_px / opts$point_px))
    count <- if (is.null(rows)) nrow(layer$data) else length(rows)
    if (isTRUE(view_thinning) || (identical(view_thinning, "auto") && count > 500000L)) {
      rows <- cloud_view_rows(layer$data, settings, geometry, bins, rows)
    }
    positions <- local_cloud_points(
      layer$data, settings$center, settings$zlim, rows,
      z_scale = frame_z_scale(settings)
    )
    colors <- if (!is.null(opts$color)) {
      opts$color
    } else {
      values <- layer$data[[scale$column]]
      cloud_point_colors(if (is.null(rows)) values else values[rows], scale)
    }
    return(list(render_cloud_buffers(
      positions, colors, radius, geometry$camera, frame_geom,
      panel_px, edl_strength, alpha = opts$alpha
    )))
  }

  panel <- if (layer$faceted) {
    idx <- match(pname, layer$panel_names)
    if (is.na(idx)) return(NULL)
    layer$parsed$panels[[idx]]
  } else {
    layer$parsed$panels[[1L]]
  }
  if (identical(panel$type, "tin")) {
    colors <- if (!is.null(opts$color)) {
      opts$color
    } else {
      cloud_point_colors(panel$color, scale)
    }
    return(render_surface_buffers(
      panel, colors, settings, geometry$camera, frame_geom,
      panel_px, opts, edl_strength, scale = scale
    ))
  }
  cells <- nrow(panel$z) * ncol(panel$z)
  if (isTRUE(view_thinning)) {
    max_dim <- min(400L, max(64L, as.integer(ceiling(panel_px / 2))))
    panel <- downsample_surface_panel(panel, max_dim)
  } else if (identical(view_thinning, "auto") && cells > 160000L) {
    panel <- downsample_surface_panel(panel, 400L)
  }
  colors <- if (!is.null(opts$color)) {
    rep(opts$color, length(panel$z))
  } else {
    cloud_point_colors(panel$color, scale)
  }
  render_surface_buffers(
    panel, colors, settings, geometry$camera, frame_geom,
    panel_px, opts, edl_strength, scale = scale
  )
}
