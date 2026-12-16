source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
source("R/depth_shading.R")
source("scripts/helpers/plot_axes.R")
source("R/plot_perspective.R")
source("R/point_disks.R")

args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 1L || (length(args) == 1L &&
    !args %in% c("--palette-grid", "--palette-comparison", "--perspective"))) {
  stop("Usage: Rscript scripts/16_render_eye_dome.R [--palette-grid | --palette-comparison | --perspective]")
}
perspective <- identical(args, "--perspective")

settings <- plot_axis_settings()
settings$azimuth <- read_count("LIDRVIZ_AZIMUTH", 151, 92, 178)
settings$elevation <- read_count("LIDRVIZ_ELEVATION", 31, 5, 80)
settings$point_px <- read_count("LIDRVIZ_POINT_PX", if (perspective) 5 else 8, 1, 8)
n <- read_count("LIDRVIZ_RESOLUTION", 900, 400, 1200)
strength <- read_count("LIDRVIZ_EDL_STRENGTH", 18, 0, 500)

cloud <- load_cloud(settings)
points <- render_points(cloud, settings)
camera <- cloud_camera(settings)
frame <- if (perspective) plot_mild_perspective_frame(settings, camera) else
  plot_orthographic_frame(settings, camera)
radius <- frame$side * settings$point_px / (2 * n)

rasterize_height <- function(palette) {
  plot_settings <- settings
  plot_settings$palette <- palette
  rasterize_point_disks(points, height_colors(cloud$las@data$Z, plot_settings),
                        radius, camera, frame, n, parallel = settings$threads > 1)
}

gray_buffers <- function(buffers) {
  buffers[c("r", "g", "b")] <- rep(list(222 / 255), 3L)
  buffers
}

edl_shade <- function(buffers, strength) {
  depth <- if (perspective) buffers$linear_depth else buffers$depth
  eye_dome_shade(depth, buffers$a > 0, frame$side, strength)
}

draw_panel <- function(layer) {
  draw_plot_panes(settings, frame$project)
  grid::grid.raster(layer, width = 1, height = 1, interpolate = FALSE)
  draw_plot_axes(settings, frame$project)
}

save_figure <- function(file, layers, panels, title = settings$plot_id, palettes = NULL) {
  count <- length(panels)
  header <- round(n * c(0.055, 0.04))
  heights <- c(header, n, if (!is.null(palettes)) round(0.075 * n))
  ragg::agg_png(file, width = count * n, height = sum(heights), res = 120 * n / 900,
                background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(
    length(heights), count, heights = grid::unit(heights, "null")
  )))
  grid::pushViewport(grid::viewport(layout.pos.row = 1, layout.pos.col = c(1, count)))
  grid::grid.text(title, gp = grid::gpar(fontsize = 19, fontface = "bold"))
  grid::popViewport()
  for (i in seq_along(panels)) {
    panel <- panels[i]
    grid::pushViewport(grid::viewport(layout.pos.row = 2, layout.pos.col = i))
    grid::grid.text(names(layers)[panel], gp = grid::gpar(fontsize = 15, col = "#253037"))
    grid::popViewport()
    grid::pushViewport(grid::viewport(layout.pos.row = 3, layout.pos.col = i))
    draw_panel(layers[[panel]])
    grid::popViewport()
    if (!is.null(palettes) && !is.null(palettes[[panel]])) {
      legend_settings <- settings
      legend_settings$palette <- palettes[[panel]]
      grid::pushViewport(grid::viewport(layout.pos.row = 4, layout.pos.col = i))
      draw_height_legend(legend_settings)
      grid::popViewport()
    }
  }
  grid::popViewport()
  message("Saved ", file)
}

save_strength_grid <- function(file, strengths, palettes, reference) {
  count <- length(strengths)
  legends <- lengths(palettes) > 0L
  reference_row <- which(legends)[1]
  heights <- round(n * c(0.055, 0.045, unlist(lapply(legends, function(legend) {
    c(0.04, 1, if (legend) 0.075)
  }))))
  ragg::agg_png(file, width = count * n, height = sum(heights), res = 120 * n / 900,
                background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(
    length(heights), count, heights = grid::unit(heights, "null")
  )))

  label <- function(text, row, cols = c(1, count), size = 15, face = "plain") {
    grid::pushViewport(grid::viewport(layout.pos.row = row, layout.pos.col = cols))
    grid::grid.text(text, gp = grid::gpar(fontsize = size, fontface = face, col = "#253037"))
    grid::popViewport()
  }
  label(settings$plot_id, 1, size = 19, face = "bold")
  for (i in seq_along(strengths)) {
    label(paste("EDL strength", strengths[i]), 2, i)
  }
  # Apply the same depth shading to every palette in a column.
  shades <- lapply(strengths, function(strength) edl_shade(reference, strength))
  row <- 3L
  for (i in seq_along(palettes)) {
    palette <- palettes[[i]]
    buffers <- if (i == reference_row) reference else if (is.null(palette)) {
      gray_buffers(reference)
    } else {
      rasterize_height(palette)
    }

    label(names(palettes)[i], row, face = "bold")
    for (j in seq_along(shades)) {
      grid::pushViewport(grid::viewport(layout.pos.row = row + 1L, layout.pos.col = j))
      draw_panel(cloud_rgba(buffers, shade = shades[[j]]))
      grid::popViewport()
    }
    row <- row + 2L
    if (legends[i]) {
      legend_settings <- settings
      legend_settings$palette <- palette
      grid::pushViewport(grid::viewport(layout.pos.row = row, layout.pos.col = c(1, count)))
      draw_height_legend(legend_settings)
      grid::popViewport()
      row <- row + 1L
    }
  }
  grid::popViewport()
  message("Saved ", file)
}

lab_palette <- function(colors) {
  grDevices::colorRampPalette(colors, space = "Lab")(length(settings$palette))
}
soft_viridis <- c("#A196C5", "#77C5BA", "#ECE389")

if (perspective) {
  viridis <- rasterize_height(settings$palette)
  layers <- list("Viridis | Mild perspective" = cloud_rgba(viridis, shade = edl_shade(viridis, strength)))
  save_figure(output_path(settings, "eye-dome", "viridis-perspective.png"), layers, 1L,
              title = sprintf("%s | EDL %d", settings$plot_id, strength), palettes = list(settings$palette))
} else if (identical(args, "--palette-grid")) {
  anchors <- list(
    Canopy = c("#79A8C2", "#9BC7A9", "#F3DB9B"),
    "Soft Viridis" = soft_viridis,
    Glacier = c("#729FBB", "#9ABDD3", "#CDE3ED")
  )
  palettes <- lapply(anchors, lab_palette)
  save_strength_grid(output_path(settings, "eye-dome", "palette-grid.png"),
                     c(18, 24, 36), palettes, rasterize_height(palettes[[1]]))
} else if (identical(args, "--palette-comparison")) {
  viridis <- rasterize_height(settings$palette)
  shade <- edl_shade(viridis, strength)
  soft_palette <- lab_palette(soft_viridis)
  layers <- list(
    "Original Viridis" = cloud_rgba(viridis, shade = shade),
    "Soft Viridis" = cloud_rgba(rasterize_height(soft_palette), shade = shade),
    Gray = cloud_rgba(gray_buffers(viridis), shade = shade)
  )
  file <- output_path(settings, "eye-dome", sprintf("palette-edl-%d.png", strength))
  save_figure(file, layers, seq_along(layers), title = sprintf("%s | EDL %d", settings$plot_id, strength),
              palettes = list(settings$palette, soft_palette, NULL))
} else {
  viridis <- rasterize_height(settings$palette)
  gray <- gray_buffers(viridis)
  layers <- list("EDL off" = cloud_rgba(gray),
                 "EDL on" = cloud_rgba(gray, shade = edl_shade(gray, strength)))
  save_figure(output_path(settings, "eye-dome", "comparison.png"), layers, 1:2)
  save_figure(output_path(settings, "eye-dome", "unshaded.png"), layers, 1L)
  save_figure(output_path(settings, "eye-dome", "shaded.png"), layers, 2L)
  save_strength_grid(output_path(settings, "eye-dome", "strength-grid.png"),
                     c(6, 18, 36), list(Gray = NULL, Viridis = settings$palette), viridis)
}
