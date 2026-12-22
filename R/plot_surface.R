#' Render a 3D surface model (DEM, DSM, or CHM)
#'
#' Render a static triangulated surface model with numeric axis ticks in metres
#' and the same camera, framing, colour guide, and export pipeline as
#' \code{\link{plot_cloud}()}. Accepts a \pkg{terra} \code{SpatRaster}, a
#' numeric matrix, or a regular-grid data frame with \code{X}, \code{Y}, and
#' \code{Z} columns. By default, surfaces are shaded with directional
#' hillshading from smooth surface normals.
#'
#' @param data A \pkg{terra} \code{SpatRaster} (single-layer, or multi-layer
#'   when colouring by a second layer or faceting with
#'   \code{facet_by("layer")}), a numeric matrix (rows north-to-south, columns
#'   west-to-east, 1 m cells), or a regular-grid data frame with numeric
#'   \code{X}, \code{Y}, and \code{Z} columns in metres. Missing cells
#'   (\code{NA}) are omitted cleanly.
#' @param surface,camera,axes,render,frame Optional reusable settings from
#'   \code{\link{surface_style}()}, \code{\link{camera_view}()},
#'   \code{\link{axis_style}()}, \code{\link{render_options}()}, and
#'   \code{\link{plot_frame}()}, respectively. NULL uses the defaults.
#' @param facets Optional \code{\link{facet_by}()} settings to compare surfaces
#'   with a shared frame, camera, and colour scale. Use \code{facet_by("layer")}
#'   for a multi-layer \code{SpatRaster}, or a column name for a data frame.
#'
#' @return A \pkg{grid} grob of class \code{"lidRviz_plot"} containing the
#'   rendered surface and plot frame. Works with \code{print()},
#'   \code{grid::grid.draw()}, and \code{\link{save_plot}()}.
#'
#' @details
#' Unlike \code{\link{plot_cloud}()}, \code{plot_surface()} does not require
#' \code{Z} to be height above ground, so digital elevation models (DEMs) and
#' digital surface models (DSMs) in metres above sea level keep their natural
#' elevation range for colouring and Z axis ticks. For direct comparison with a
#' point cloud, pass the same \code{\link{plot_frame}()} and
#' \code{\link{camera_view}()} to both \code{\link{plot_cloud}()} and
#' \code{plot_surface()}.
#'
#' Large grids are automatically block-aggregated at render time when
#' \code{render_options(view_thinning = "auto")} (the default, above 160,000
#' cells) or \code{view_thinning = TRUE}; frame limits and colour scales are
#' always computed from the full input first.
#'
#' @examples
#' grid_xy <- seq(-10, 10, by = 1)
#' dem <- outer(grid_xy, grid_xy, function(y, x) {
#'   450 + 4 * exp(-(x^2 + y^2) / 50) + 0.15 * x
#' })
#' preview <- render_options(panel_px = 200)
#' plot_surface(dem, render = preview)
#' plot_surface(
#'   dem,
#'   surface = surface_style(sides = TRUE, guide = color_guide(title = "Elevation (m)")),
#'   axes = axis_style(z_label = "Elevation (m)"),
#'   render = preview
#' )
#' @export
plot_surface <- function(data, surface = NULL, camera = NULL, axes = NULL,
                         render = NULL, facets = NULL, frame = NULL) {
  check_cloud_component(surface, "surface_style", "surface")
  check_cloud_component(axes, "axis_style", "axes")
  check_cloud_component(render, "render_options", "render")
  check_cloud_component(facets, "facet_by", "facets")
  check_cloud_component(frame, "plot_frame", "frame")
  surface_options <- merge_cloud_component(
    list(color_by = "Z", color_mode = "auto", color_range = NULL, palette = NULL,
         guide = NULL, shading = "hillshade", light_azimuth = 225,
         light_elevation = 45, sides = FALSE, side_color = "#E8EBEF", z_scale = 1),
    surface
  )
  if (identical(surface_options$shading, "rayshader") &&
      !requireNamespace("rayshader", quietly = TRUE)) {
    stop('Package `rayshader` is required for `shading = "rayshader"`.', call. = FALSE)
  }
  camera_options <- cloud_camera_options(camera)
  if (is.null(render)) render <- render_options()
  panel_px <- render$panel_px
  view_thinning <- render$view_thinning
  edl_strength <- render$edl_strength
  mode <- match.arg(surface_options$color_mode, c("auto", "continuous", "categorical"))

  parsed <- surface_data(data, facets, surface_options$color_by)
  bounds <- parsed$bounds
  settings <- cloud_frame_settings(NULL, frame$center, frame$plot_width, frame$zlim,
                                   axes, bounds)
  settings$z_scale <- surface_options$z_scale

  scale <- surface_color_scale(parsed$panels, parsed$color_name, mode,
                               surface_options$color_range, surface_options$palette,
                               frame$zlim, bounds$Z)
  legend <- if (!is.null(surface_options$guide)) cloud_guide_grob(scale, surface_options$guide)
  geometry <- cloud_camera_frame(settings, camera_options)
  frame_geom <- geometry$frame
  panes <- plot_panes_grob(settings, frame_geom$project)
  axes_grob <- plot_axes_grob(settings, frame_geom$project)
  dpi <- 120 * panel_px / 900
  fit <- cloud_panel_fit(frame_geom$project(plot_box_corners(settings)), axes_grob, panel_px, dpi)

  render_panel <- function(panel) {
    cells <- nrow(panel$z) * ncol(panel$z)
    if (isTRUE(view_thinning)) {
      max_dim <- min(400L, max(64L, as.integer(ceiling(panel_px / 2))))
      panel <- downsample_surface_panel(panel, max_dim)
    } else if (identical(view_thinning, "auto") && cells > 160000L) {
      panel <- downsample_surface_panel(panel, 400L)
    }
    colors <- cloud_point_colors(panel$color, scale)
    layer <- render_surface_layer(
      panel, colors, settings, geometry$camera, frame_geom,
      panel_px, surface_options, edl_strength
    )
    cloud_panel_grob(layer, panes, axes_grob, fit)
  }

  panels <- lapply(parsed$panels, render_panel)
  groups <- if (is.null(parsed$panel_names)) NULL else {
    g <- as.list(seq_along(parsed$panel_names))
    names(g) <- parsed$panel_names
    g
  }
  layout <- cloud_figure_layout(groups, facets, legend)
  figure <- cloud_figure_grob(panels, layout, legend)
  attr(figure, "lidRviz_export") <- list(panels = panels, layout = layout,
                                         legend = legend, dpi = dpi,
                                         panel_px = panel_px)
  class(figure) <- c("lidRviz_plot", class(figure))
  figure
}
