source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
source("scripts/helpers/rgl_scene.R")
source("scripts/helpers/rayshader_cloud.R")
source("scripts/helpers/plot_axes.R")
source("R/plot_perspective.R")
source("scripts/helpers/perspective.R")

settings <- plot_perspective_settings()
cloud <- load_cloud(settings)
points <- render_points(cloud, settings)
if (nrow(points) > 20000L) {
  stop("This rayshader experiment is capped at 20,000 spheres.")
}
frame <- plot_perspective_frame(settings)
camera <- cloud_camera(settings)
colors <- height_colors(cloud$las@data$Z, settings)
n <- settings$resolution
samples <- read_count("LIDRVIZ_SAMPLES", 64, 1, 128)

treatments <- list(
  "Unshaded" = list(light = FALSE, ambient_light = FALSE, point_material = rayrender::light,
                    point_material_args = list(intensity = 1, importance_sample = FALSE)),
  "Soft high light" = rayshader_soft_high_light(),
  "Low side light" = list(light = TRUE, ambient_light = TRUE, lightdirection = 65,
                         lightaltitude = 28, lightsize = 22, lightintensity = 95)
)

render_layers <- function() {
  fov <- 2 * atan(0.5 / frame$focal) * 180 / pi
  id <- open_rgl_cloud(points, colors, settings, camera, fov = fov)
  on.exit(rgl::close3d(id))
  scratch <- withr::local_tempdir()
  # Keep the required surface out of the picture and away from the returns.
  add_rayshader_surface(file.path(scratch, "surface.png"), -3 * sqrt(sum(frame$center$eye^2)))
  args <- rayshader_cloud_args(settings, frame$radius, frame$center$eye, samples)
  lapply(names(treatments), function(name) {
    message("Rendering ", name, " (", samples, " samples per pixel)")
    render_rayshader_rgba(c(args, treatments[[name]]), settings$seed, name)
  })
}

save_figure <- function(file, indices, layers) {
  count <- length(indices)
  heights <- c(round(n / 16), n, round(n / 12))
  ragg::agg_png(file, width = count * n, height = sum(heights), res = 100 * n / 720,
                background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(
    3, count, heights = grid::unit(heights, "null")
  )))
  project <- function(x) frame$project(x, frame$center)
  for (i in seq_along(indices)) {
    index <- indices[i]
    grid::pushViewport(grid::viewport(layout.pos.row = 1, layout.pos.col = i))
    grid::grid.text(names(treatments)[index], gp = grid::gpar(fontsize = 15, col = "#253037"))
    grid::popViewport()
    grid::pushViewport(grid::viewport(layout.pos.row = 2, layout.pos.col = i))
    draw_plot_panes(settings, project)
    # The ray-traced layer has its optical axis at the center of the raster.
    grid::grid.raster(layers[[index]], x = frame$origin[1], y = frame$origin[2],
                      width = 1, height = 1, interpolate = FALSE)
    draw_plot_axes(settings, project, height_title_gap = 0.09)
    grid::popViewport()
  }
  grid::pushViewport(grid::viewport(layout.pos.row = 3, layout.pos.col = seq_len(count)))
  draw_height_legend(settings)
  grid::popViewport(2)
  message("Saved ", file)
}

layers <- render_layers()
files <- c("unshaded.png", "soft-high-light.png", "low-side-light.png")
for (i in seq_along(files)) {
  save_figure(output_path(settings, "rayshader-perspective", files[i]), i, layers)
}
save_figure(output_path(settings, "rayshader-perspective", "comparison.png"), seq_along(files), layers)
