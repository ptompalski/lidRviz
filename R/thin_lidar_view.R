#' Thin a point cloud for one camera view
#'
#' Project point centres into a square grid and keep the nearest point in each
#' occupied cell. Use this standalone step to inspect or reuse the selection,
#' or use \code{view_thinning} in \code{\link{plot_lidar}} to thin while plotting.
#'
#' @param data A lidR LAS or a data frame with finite \code{X}, \code{Y}, and
#'   \code{Z} coordinates in metres.
#' @param center,plot_width,zlim Frame settings as in \code{\link{plot_lidar}}.
#'   Omitted settings are calculated from the full input, before thinning.
#' @param camera Camera settings from \code{\link{camera_view}}. NULL uses the
#'   default \code{plot_lidar()} camera.
#' @param resolution Output resolution as in \code{\link{plot_lidar}}.
#' @param bins Number of thinning cells per image dimension (1 to 1200).
#'   Defaults to one cell per output pixel. Use a smaller value for coarser
#'   thinning at the same output resolution.
#'
#' @return A named list of arguments for \code{\link{plot_lidar}}, including
#'   \code{data} (the selected rows, in input order, with all point attributes)
#'   and the camera, frame, and default height colour range from the full
#'   input. LAS input remains a LAS. The list disables further thinning.
#'
#' @details
#' Points at equal depth in the same cell are resolved in input order. This is
#' an approximation: disks with nearby centres can cover different pixels.
#' Thin again for a different camera or for each subset shown separately; points
#' from one subset can otherwise hide points from another. The input is not
#' normalized or modified. For continuous colouring by another attribute,
#' replace \code{color_range} in the list with that attribute's full range.
#' For categorical colouring, remove \code{color_range} and use a named
#' palette if colours need to match across views.
#'
#' @examples
#' cloud <- data.frame(X = c(0, 0, 1), Y = c(0, 0, 1), Z = c(2, 2, 5))
#' preview <- thin_lidar_view(cloud, resolution = 128)
#' do.call(plot_lidar, preview)
#' @useDynLib lidRviz, .registration = TRUE
#' @export
thin_lidar_view <- function(data, center = NULL, plot_width = NULL, zlim = NULL,
                            camera = NULL, resolution = 900L, bins = resolution) {
  xyz <- cloud_data(data)
  check_cloud_component(camera, "camera_view", "camera")
  options <- merge_cloud_component(
    list(azimuth = 151, elevation = 31, projection = "perspective"), camera
  )
  check_cloud_number(options$azimuth, "azimuth", 92, 178)
  check_cloud_number(options$elevation, "elevation", 5, 80)
  check_cloud_number(resolution, "resolution", 128, 1200, whole = TRUE)
  check_cloud_number(bins, "bins", 1, 1200, whole = TRUE)

  bounds <- cloud_coordinate_bounds(xyz)
  settings <- cloud_frame_settings(xyz, center, plot_width, zlim, axes = NULL, bounds = bounds)
  geometry <- cloud_camera_frame(settings, options)
  rows <- cloud_view_rows(xyz, settings, geometry, bins)
  points <- if (inherits(data, "LAS")) data[rows] else data[rows, , drop = FALSE]
  list(data = points, center = settings$center, plot_width = settings$plot_width,
       zlim = settings$zlim, camera = camera, resolution = resolution,
       color_range = cloud_height_color_limits(bounds$Z, zlim), view_thinning = FALSE)
}

cloud_view_rows <- function(data, settings, geometry, bins, candidates = NULL) {
  frame <- geometry$frame
  rows <- .Call(
    C_view_bin_rows, data$X, data$Y, data$Z, c(settings$center, mean(settings$zlim)),
    geometry$camera$view[1:3, 1:3], frame$side, frame$distance, frame$fov > 0,
    as.integer(bins), candidates
  )
  sort.int(rows, method = "radix")
}
