source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
source("scripts/helpers/rgl_scene.R")
settings <- experiment_settings()
cloud <- load_cloud(settings)
camera <- cloud_camera(settings)
points <- render_points(cloud, settings)

save_rgl <- function(name, colors, box = FALSE, size = settings$point_px, radius = NULL, fov = 0) {
  id <- open_rgl_cloud(points, colors, settings, camera, box, size, radius, fov)
  on.exit(rgl::close3d(id))
  if (fov == 0) {
    # rglwidget pads the bounding sphere by 10% when it builds its WebGL frustum.
    bbox <- matrix(rgl::par3d("bbox"), nrow = 2)
    bounding_radius <- 1.1 * sqrt(sum((diff(bbox) / 2)^2))
    distance <- rgl::par3d("observer")[3]
    near <- max(distance - bounding_radius, (distance + bounding_radius) / 100)
    rgl::par3d(zoom = camera$ortho[1] / (2 * near))
  }
  html <- output_path(settings, "rgl", paste0(name, ".html"))
  n <- settings$resolution
  widget <- rgl::rglwidget(width = n, height = n, elementId = "cloud", webgl = TRUE)
  htmlwidgets::saveWidget(widget, html, selfcontained = FALSE, libdir = "lib",
                          background = settings$background)
  message("Saved ", html)
  invisible(html)
}

height <- height_colors(cloud$las@data$Z, settings)
html <- c(save_rgl("height", height), save_rgl("uniform", settings$uniform))
if (!settings$is_plot) {
  html <- c(html, save_rgl("plot-box", height, box = TRUE),
            save_rgl("perspective", height, fov = 30),
            save_rgl("spheres", height, radius = camera$radius))
}

if (identical(Sys.getenv("LIDRVIZ_RGL_PNG"), "true")) {
  n <- settings$resolution
  for (file in head(html, 3L)) {
    image <- sub("\\.html$", ".png", file)
    webshot2::webshot(file, image, vwidth = n + 80L, vheight = n + 100L,
                      selector = "#cloud canvas", delay = 1, max_concurrent = 1)
    check_image(image, n)
  }
}
