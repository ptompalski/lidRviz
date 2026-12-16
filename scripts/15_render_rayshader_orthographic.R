source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
source("scripts/helpers/rgl_scene.R")
source("scripts/helpers/rayshader_cloud.R")
source("scripts/helpers/plot_axes.R")
source("R/depth_shading.R")
source("scripts/helpers/depth_shading.R")

settings <- plot_axis_settings()
settings$azimuth <- read_count("LIDRVIZ_AZIMUTH", 151, 92, 178)
settings$elevation <- read_count("LIDRVIZ_ELEVATION", 31, 5, 80)
settings$resolution <- read_count("LIDRVIZ_RESOLUTION", 720, 400, 1200)
cloud <- load_cloud(settings)
points <- render_points(cloud, settings)
if (nrow(points) > 20000L) {
  stop("This rayshader experiment is capped at 20,000 spheres.")
}

camera <- cloud_camera(settings)
frame <- plot_orthographic_frame(settings, camera)
camera$ortho <- rep(frame$side, 2)
distance <- 2 * frame$side
eye <- distance * camera$view[3, 1:3]
radius <- 0.22
n <- settings$resolution
samples <- read_count("LIDRVIZ_SAMPLES", 64, 1, 128)
args <- c(rayshader_cloud_args(settings, radius, eye, samples), rayshader_soft_high_light())
palettes <- list(Viridis = height_colors(cloud$las@data$Z, settings), Gray = "#929292")

render_color <- function(name, colors) {
  id <- open_rgl_cloud(points, colors, settings, camera)
  on.exit(rgl::close3d(id))
  scratch <- withr::local_tempdir()
  add_rayshader_surface(file.path(scratch, "surface.png"), -3 * distance)
  message("Rendering ", name, " (", samples, " samples per pixel)")
  lit <- render_rayshader_rgba(args, settings$seed, name)
  depth <- if (name == "Viridis") {
    message("Rendering matching sphere depth")
    withr::with_seed(settings$seed, do.call(
      rayshader::render_highquality, c(args, list(debug_channel = "depth"))
    ))
  }
  list(lit = lit, depth = depth)
}

rendered <- lapply(names(palettes), function(name) render_color(name, palettes[[name]]))
names(rendered) <- names(palettes)

depth <- rendered$Viridis$depth
if (!identical(dim(depth), c(n, n))) stop("Unexpected dimensions for the sphere depth pass.")
# The ray tracer reports finite distances for its environment as well as for the spheres.
limits <- range(distance - drop(points %*% camera$view[3, 1:3])) + c(-radius, radius)
occupied <- is.finite(depth) & depth >= limits[1] & depth <= limits[2]
covered <- rendered$Viridis$lit[, , 4] > 0
if (!any(occupied) || mean(covered[occupied]) < 0.99) {
  stop("The depth pass does not align with the color pass.")
}
occupied <- occupied & covered
depth[!occupied] <- 0
radii <- unique(pmax(1L, round(n / frame$side * radius * c(0.9, 2.2))))
shade <- depth_edge_shade(depth, occupied, radii)

layers <- lapply(rendered, function(pass) {
  shaded <- pass$lit
  shaded[, , 1:3] <- shaded[, , 1:3] * as.vector(shade)
  list(pass$lit, shaded)
})

save_figure <- function(file, colors, variants) {
  title_height <- round(n / 16)
  legend_height <- round(n / 12)
  heights <- unlist(lapply(colors, function(name) {
    c(title_height, n, if (name == "Viridis") legend_height)
  }))
  ragg::agg_png(file, width = length(variants) * n, height = sum(heights), res = 100 * n / 720,
                background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(
    length(heights), length(variants), heights = grid::unit(heights, "null")
  )))
  row <- 1L
  labels <- c("Soft high light", "Soft high light + depth edges")
  for (name in colors) {
    for (col in seq_along(variants)) {
      variant <- variants[col]
      grid::pushViewport(grid::viewport(layout.pos.row = row, layout.pos.col = col))
      grid::grid.text(paste(name, "/", labels[variant]), gp = grid::gpar(fontsize = 15, col = "#253037"))
      grid::popViewport()
      grid::pushViewport(grid::viewport(layout.pos.row = row + 1L, layout.pos.col = col))
      draw_plot_panes(settings, frame$project)
      grid::grid.raster(layers[[name]][[variant]], width = 1, height = 1, interpolate = FALSE)
      draw_plot_axes(settings, frame$project)
      grid::popViewport()
    }
    row <- row + 2L
    if (name == "Viridis") {
      grid::pushViewport(grid::viewport(layout.pos.row = row, layout.pos.col = seq_along(variants)))
      draw_height_legend(settings)
      grid::popViewport()
      row <- row + 1L
    }
  }
  grid::popViewport()
  message("Saved ", file)
}

for (name in names(palettes)) {
  files <- paste0(tolower(name), c("-soft-high-light.png", "-depth-edges.png"))
  for (variant in seq_along(files)) {
    save_figure(output_path(settings, "rayshader-orthographic", files[variant]), name, variant)
  }
}
save_figure(output_path(settings, "rayshader-orthographic", "comparison.png"), names(palettes), 1:2)
