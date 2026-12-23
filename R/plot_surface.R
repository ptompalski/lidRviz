#' Render a 3D surface model (DEM, DSM, CHM, or TIN)
#'
#' Render a static triangulated surface model with numeric axis ticks in metres
#' and the same camera, framing, colour guide, and export pipeline as
#' \code{\link{plot_cloud}()}. Accepts a \pkg{terra} \code{SpatRaster}, a
#' numeric matrix, a regular-grid data frame with \code{X}, \code{Y}, and
#' \code{Z} columns, or a triangulated irregular network created with
#' \code{\link{surface_tin}()}. By default, surfaces are shaded with
#' directional hillshading from smooth surface normals; use
#' \code{surface_style(flat = TRUE, shading = "matte", base_plane = TRUE)} for a
#' crisp faceted matte surface floating above a softly shadowed base plane.
#'
#' @param data A \pkg{terra} \code{SpatRaster} (single-layer, or multi-layer
#'   when colouring by a second layer or faceting with
#'   \code{facet_by("layer")}), a numeric matrix (rows north-to-south, columns
#'   west-to-east, 1 m cells), a regular-grid data frame with numeric
#'   \code{X}, \code{Y}, and \code{Z} columns in metres, or a
#'   \code{"lidRviz_tin"} object created by \code{\link{surface_tin}()}.
#'   Missing cells (\code{NA}) on regular grids are omitted cleanly.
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
  scene <- lidRviz(camera = camera, axes = axes, frame = frame,
                   render = render, facets = facets)
  scene <- add_surface(scene, data = data, style = surface)
  render_scene(scene)
}
