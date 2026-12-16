rayshader_soft_high_light <- function() {
  list(light = TRUE, ambient_light = TRUE, lightdirection = 115,
       lightaltitude = 50, lightsize = 35, lightintensity = 38)
}

rayshader_cloud_args <- function(settings, radius, eye, samples) {
  list(
    width = settings$resolution, height = settings$resolution, samples = samples, min_variance = 0,
    point_radius = radius / settings$point_px,
    # rayshader rotates the world 180 degrees about the vertical axis.
    camera_location = eye * c(-1, 1, -1), camera_lookat = c(0, 0, 0),
    backgroundhigh = "#c5c5c5", backgroundlow = "#c5c5c5",
    aperture = 0, preview = FALSE, plot = FALSE, bloom = FALSE, denoise = FALSE,
    transparent_background = TRUE, parallel = settings$threads > 1, progress = FALSE
  )
}

render_rayshader_rgba <- function(args, seed, name) {
  layer <- withr::with_seed(seed, do.call(rayshader::render_highquality, args))
  if (!identical(dim(layer), c(args$height, args$width, 4L)) || !all(is.finite(layer)) ||
      min(layer[, , 4]) != 0 || max(layer[, , 4]) != 1) {
    stop("Expected an RGBA cloud with opaque returns and a transparent background: ", name)
  }
  # The raw render can contain HDR highlights; bound RGB for PNG without altering alpha.
  layer[, , 1:3] <- pmin(pmax(layer[, , 1:3], 0), 1)
  layer
}
