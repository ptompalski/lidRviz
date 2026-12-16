source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
source("R/depth_shading.R")
source("scripts/helpers/depth_shading.R")
source("scripts/helpers/plot_axes.R")
source("R/point_disks.R")

settings <- plot_axis_settings()
cloud <- load_cloud(settings)
settings$azimuth <- read_count("LIDRVIZ_AZIMUTH", 151, 92, 178)
settings$elevation <- read_count("LIDRVIZ_ELEVATION", 31, 5, 80)
n <- read_count("LIDRVIZ_RESOLUTION", 900, 400, 1200)

points <- render_points(cloud, settings)
camera <- cloud_camera(settings)
frame <- plot_orthographic_frame(settings, camera)
side <- frame$side

radius <- 0.22
buffers <- rasterize_point_disks(points, height_colors(cloud$las@data$Z, settings),
                                radius, camera, frame, n, parallel = settings$threads > 1)
# In rayvertex's orthographic pass, depth is camera distance and alpha identifies the returns.
occupied <- buffers$a > 0
radii <- unique(pmax(1L, round(2 * n / side * radius * c(0.9, 2.2))))
shade <- depth_edge_shade(buffers$depth, occupied, radii)
point_depth <- 2 * side - drop(points %*% camera$view[3, 1:3])
fade_limits <- stats::quantile(point_depth, c(0.10, 0.90), names = FALSE)
fade <- depth_fade(buffers$depth, occupied, fade_limits)
layers <- list("Unshaded" = cloud_rgba(buffers),
               "Depth-edge shading" = cloud_rgba(buffers, shade = shade),
               "Depth fade (up to 40%)" = cloud_rgba(buffers, fade = fade))

save_figure <- function(file, indices) {
  count <- length(indices)
  ragg::agg_png(file, width = count * n, height = n + 134L, res = 120, background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(
    4, count, heights = grid::unit(c(43, 35, n, 56), "null")
  )))
  grid::pushViewport(grid::viewport(layout.pos.row = 1, layout.pos.col = c(1, count)))
  grid::grid.text(settings$plot_id, gp = grid::gpar(fontsize = 19, fontface = "bold"))
  grid::popViewport()
  for (i in seq_along(indices)) {
    panel <- indices[i]
    grid::pushViewport(grid::viewport(layout.pos.row = 2, layout.pos.col = i))
    grid::grid.text(names(layers)[panel], gp = grid::gpar(fontsize = 15, col = "#253037"))
    grid::popViewport()
    grid::pushViewport(grid::viewport(layout.pos.row = 3, layout.pos.col = i))
    draw_plot_panes(settings, frame$project)
    grid::grid.raster(layers[[panel]], width = grid::unit(1, "npc"), height = grid::unit(1, "npc"),
                      interpolate = FALSE)
    draw_plot_axes(settings, frame$project)
    grid::popViewport()
  }
  grid::pushViewport(grid::viewport(layout.pos.row = 4, layout.pos.col = c(1, count)))
  draw_height_legend(settings)
  grid::popViewport(2)
  message("Saved ", file)
}

save_figure(output_path(settings, "axis-style", "comparison.png"), 1:2)
save_figure(output_path(settings, "axis-style", "unshaded.png"), 1L)
save_figure(output_path(settings, "axis-style", "shaded.png"), 2L)
save_figure(output_path(settings, "axis-style", "depth-fade-comparison.png"), c(1L, 3L))
save_figure(output_path(settings, "axis-style", "depth-faded.png"), 3L)
