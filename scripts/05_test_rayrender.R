source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
settings <- experiment_settings()
cloud <- load_cloud(settings)
camera <- cloud_camera(settings)
points <- render_points(cloud, settings)

spheres <- function(colors) {
  groups <- split(seq_len(nrow(points)), rep_len(colors, nrow(points)))
  parts <- lapply(names(groups), function(color) {
    p <- points[groups[[color]], , drop = FALSE]
    sphere <- rayrender::sphere(radius = camera$radius, material = rayrender::diffuse(color))
    rayrender::create_instances(sphere, x = p[, 1], y = p[, 2], z = p[, 3])
  })
  do.call(rbind, parts)
}

render <- function(name, scene, light = FALSE, ao = FALSE) {
  file <- output_path(settings, "rayrender", paste0(name, ".png"))
  n <- settings$resolution
  args <- list(scene = scene, filename = file, width = n, height = n, fov = 0,
               lookfrom = camera$lookfrom, lookat = c(0, 0, 0), ortho_dimensions = camera$ortho,
               samples = settings$samples, aperture = 0, parallel = settings$threads > 1,
               progress = FALSE)
  set.seed(settings$seed)
  if (ao) {
    do.call(rayrender::render_ao, c(args, list(sample_dist = 2, keep_colors = TRUE,
                                              background_color = settings$background)))
  } else {
    if (light) {
      # A distant area light approximates directional illumination.
      sun <- rayrender::sphere(-150, 200, -150, radius = 30,
                               material = rayrender::light(intensity = if (settings$is_plot) 35 else 80))
      args$scene <- rayrender::add_object(scene, sun)
    }
    do.call(rayrender::render_scene, c(args, list(
      debug_channel = if (light) "none" else "color", preview = FALSE, plot_scene = FALSE,
      backgroundhigh = settings$background, backgroundlow = settings$background,
      ambient_light = TRUE, bloom = FALSE
    )))
  }
  check_image(file, n)
  message("Saved ", file)
}

height <- spheres(height_colors(cloud$las@data$Z, settings))
uniform <- spheres(settings$uniform)
render("height-albedo", height)
render("uniform-albedo", uniform)
render("height-lit", height, light = TRUE)
if (identical(Sys.getenv("LIDRVIZ_TRY_RAYRENDER_AO"), "true")) {
  render("uniform-ao", uniform, ao = TRUE)
}
