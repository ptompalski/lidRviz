height_colors <- function(z, settings) {
  scale_point_colors(z, settings$color_zlim, settings$palette)
}

scale_point_colors <- function(values, limits, palette) {
  fraction <- (values - limits[1]) / diff(limits)
  index <- floor(pmin(pmax(fraction, 0), 1) * (length(palette) - 1)) + 1L
  palette[index]
}

local_cloud_points <- function(data, center, zlim) {
  cbind(x = data$X - center[1], y = data$Z - mean(zlim), z = center[2] - data$Y)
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

plot_box_corners <- function(settings) {
  half <- settings$plot_width / 2
  as.matrix(expand.grid(x = c(-half, half), y = settings$zlim - mean(settings$zlim),
                        z = c(-half, half)))
}
