source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
source("scripts/helpers/rgl_scene.R")
settings <- experiment_settings()
cloud <- load_cloud(settings)
camera <- cloud_camera(settings)
points <- render_points(cloud, settings)
if (nrow(points) > 20000L) {
  stop("This rayshader experiment is capped at 20,000 spheres.")
}

render <- function(name, colors) {
  id <- open_rgl_cloud(points, colors, settings, camera)
  on.exit(rgl::close3d(id))
  texture <- tempfile(fileext = ".png")
  on.exit(unlink(texture), add = TRUE)
  add_rayshader_surface(texture, -diff(settings$zlim) / 2)
  file <- output_path(settings, "rayshader", paste0(name, ".png"))
  set.seed(settings$seed)
  # This release rotates the scene 180 degrees about its Y axis before rendering.
  lookfrom <- camera$lookfrom * c(-1, 1, -1)
  rayshader::render_highquality(
    filename = file, width = settings$resolution, height = settings$resolution,
    samples = settings$samples, point_radius = camera$radius / settings$point_px,
    camera_location = lookfrom, camera_lookat = c(0, 0, 0), camera_interpolate = 1,
    light = TRUE, lightdirection = c(315, 135), lightaltitude = c(45, 50),
    lightsize = if (settings$is_plot) 8 else 12,
    lightintensity = if (settings$is_plot) c(75, 35) else c(1500, 400),
    ambient_light = TRUE, backgroundhigh = settings$background, backgroundlow = settings$background,
    aperture = 0, preview = FALSE, bloom = FALSE,
    parallel = settings$threads > 1, progress = FALSE
  )
  check_image(file, settings$resolution)
  message("Saved ", file)
}

render("height", height_colors(cloud$las@data$Z, settings))
if (!settings$is_plot) render("uniform", settings$uniform)
