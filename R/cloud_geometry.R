height_colors <- function(z, settings) {
  scale_point_colors(z, settings$color_zlim, settings$palette)
}

scale_point_colors <- function(values, limits, palette) {
  fraction <- (values - limits[1]) / diff(limits)
  index <- floor(pmin(pmax(fraction, 0), 1) * (length(palette) - 1)) + 1L
  palette[index]
}

cloud_coordinate_bounds <- function(data) {
  limits <- function(x) c(min(x), max(x))
  bounds <- lapply(list(X = data$X, Y = data$Y, Z = data$Z), limits)
  if (!all(is.finite(unlist(bounds)))) {
    stop("X, Y, and Z must be finite numeric vectors.", call. = FALSE)
  }
  bounds
}

local_cloud_points <- function(data, center, zlim, rows = NULL, z_scale = 1) {
  coordinates <- function(x) if (is.null(rows)) x else x[rows]
  cbind(x = coordinates(data$X) - center[1], y = (coordinates(data$Z) - mean(zlim)) * z_scale,
        z = center[2] - coordinates(data$Y))
}

cloud_view <- function(azimuth, elevation) {
  az <- azimuth / 180
  el <- elevation / 180
  # Rendering axes are east, up, and south; azimuth is clockwise from north.
  towards <- c(sinpi(az) * cospi(el), sinpi(el), -cospi(az) * cospi(el))
  right <- c(-cospi(az), 0, -sinpi(az))
  up <- c(-sinpi(az) * sinpi(el), cospi(el), cospi(az) * sinpi(el))
  view <- diag(4)
  view[1:3, 1:3] <- rbind(right, up, towards)
  view
}

cloud_camera_frame <- function(settings, options) {
  camera <- list(view = cloud_view(options$azimuth, options$elevation))
  frame <- if (options$projection == "orthographic") {
    plot_orthographic_frame(settings, camera, fit = TRUE)
  } else {
    cloud_perspective_frame(settings, camera, fit = TRUE, fov = options$fov)
  }
  if (!is.finite(frame$distance) || frame$distance <= 0) {
    stop("The requested plot frame cannot be represented at this scale.", call. = FALSE)
  }
  list(camera = camera, frame = frame)
}

frame_z_scale <- function(settings) {
  if (is.null(settings$z_scale)) 1 else settings$z_scale
}

plot_box_corners <- function(settings) {
  half <- settings$plot_width / 2
  z_scale <- frame_z_scale(settings)
  as.matrix(expand.grid(x = c(-half, half),
                        y = (settings$zlim - mean(settings$zlim)) * z_scale,
                        z = c(-half, half)))
}
