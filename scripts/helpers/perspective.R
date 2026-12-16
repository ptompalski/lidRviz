plot_perspective_settings <- function() {
  settings <- plot_axis_settings()
  settings$azimuth <- 151
  settings$elevation <- 25
  settings$resolution <- read_count("LIDRVIZ_RESOLUTION", 720, 400, 1200)
  settings
}

plot_perspective_frame <- function(settings) {
  view <- cloud_camera(settings)$view[1:3, 1:3]
  corners <- plot_box_corners(settings)
  distance <- 2 * max(sqrt(rowSums(corners^2)))
  offsets <- -0.30 * settings$plot_width * cospi(seq(0, 1, length.out = 33))
  cameras <- lapply(offsets, function(shift) {
    perspective_camera(distance * view[3, ] + shift * view[1, ])
  })
  # Fit the entire move once; the static view uses the same framing as its center frame.
  bounds <- apply(do.call(rbind, lapply(cameras, function(camera) camera$slope(corners))), 2, range)
  focal <- 0.80 / max(bounds[2, ] - bounds[1, ])
  origin <- c(0.47, 0.52) - focal * colMeans(bounds)
  project <- function(x, camera) sweep(focal * camera$slope(x), 2, origin, "+")
  list(cameras = cameras, focal = focal, origin = origin, project = project,
       center = cameras[[(length(cameras) + 1L) %/% 2L]], radius = 0.22)
}
