#' Thin a point cloud for one camera view
#'
#' Project point centres into a square grid and keep the nearest point in each
#' occupied cell. Use this standalone step to inspect or reuse the selection,
#' or configure \code{view_thinning} in \code{\link{render_options}} to thin
#' while plotting with \code{\link{plot_cloud}}.
#'
#' @param data A lidR LAS or a data frame with finite \code{X}, \code{Y}, and
#'   \code{Z} coordinates in metres.
#' @param camera Camera settings from \code{\link{camera_view}}. NULL uses the
#'   default \code{plot_cloud()} camera.
#' @param panel_px Panel raster size in pixels for the resulting plot, as in
#'   \code{\link{render_options}}.
#' @param bins Number of thinning cells per image dimension (1 to 3000).
#'   Defaults to one cell per output pixel. Use a smaller value for coarser
#'   thinning at the same \code{panel_px}.
#' @param frame Optional \code{\link{plot_frame}()} settings (\code{center},
#'   \code{plot_width}, and \code{zlim}) as in \code{\link{plot_cloud}}.
#'   Omitted settings are calculated from the full input, before thinning.
#'
#' @return A named list of arguments for \code{\link{plot_cloud}}, including
#'   \code{data} (the selected rows, in input order, with all point attributes)
#'   and the camera, \code{frame}, and default height colour range from the full
#'   input. LAS input remains a LAS. The \code{points} component carries the
#'   colour range, and the \code{render} component disables further thinning.
#'
#' @details
#' Points at equal depth in the same cell are resolved in input order. This is
#' an approximation: disks with nearby centres can cover different pixels.
#' Thin again for a different camera or for each subset shown separately; points
#' from one subset can otherwise hide points from another. The input is not
#' normalized or modified. For continuous colouring by another attribute,
#' replace \code{points} in the list with \code{\link{point_style}()} settings,
#' using the new attribute's full colour range for continuous colouring or
#' a shared named palette for comparable categorical colours.
#'
#' @examplesIf requireNamespace("lidR", quietly = TRUE)
#' las_file <- system.file("extdata", "MixedConifer.laz", package = "lidR")
#' cloud <- lidR::clip_circle(lidR::readLAS(las_file), 481305, 3812966, 10)
#' preview <- thin_cloud_view(cloud, panel_px = 128)
#' do.call(plot_cloud, preview)
#' @useDynLib lidRviz, .registration = TRUE
#' @export
thin_cloud_view <- function(data, camera = NULL, panel_px = 900L, bins = panel_px,
                            frame = NULL) {
  xyz <- cloud_data(data)
  options <- cloud_camera_options(camera)
  render <- render_options(panel_px = panel_px, view_thinning = FALSE)
  check_cloud_number(bins, "bins", 1, 3000, whole = TRUE)
  check_cloud_component(frame, "plot_frame", "frame")

  bounds <- cloud_coordinate_bounds(xyz)
  settings <- cloud_frame_settings(xyz, frame$center, frame$plot_width, frame$zlim,
                                   axes = NULL, bounds = bounds)
  settings$z_scale <- if (is.null(frame$z_scale)) 1 else frame$z_scale
  geometry <- cloud_camera_frame(settings, options)
  rows <- cloud_view_rows(xyz, settings, geometry, bins)
  points <- if (inherits(data, "LAS")) data[rows] else data[rows, , drop = FALSE]
  list(data = points,
       frame = plot_frame(center = settings$center, plot_width = settings$plot_width,
                          zlim = settings$zlim, z_scale = frame$z_scale),
       camera = camera, render = render,
       points = point_style(color_range = cloud_height_color_limits(bounds$Z, frame$zlim)))
}

cloud_view_rows <- function(data, settings, geometry, bins, candidates = NULL) {
  frame <- geometry$frame
  rows <- .Call(
    C_view_bin_rows, data$X, data$Y, data$Z, c(settings$center, mean(settings$zlim)),
    geometry$camera$view[1:3, 1:3], frame$side, frame$distance, frame$fov > 0,
    as.integer(bins), candidates, as.double(frame_z_scale(settings))
  )
  sort.int(rows, method = "radix")
}
