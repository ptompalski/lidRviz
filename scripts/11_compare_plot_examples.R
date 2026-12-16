source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")

paths <- commandArgs(trailingOnly = TRUE)
overview_only <- "--overview-only" %in% paths
paths <- paths[paths != "--overview-only"]
if (!length(paths)) {
  stop("Pass the LAS paths in panel order, e.g. Rscript scripts/11_compare_plot_examples.R data/PRF001.las.")
}
settings <- lapply(paths, function(path) {
  withr::with_envvar(c(LIDRVIZ_LAS = path), experiment_settings())
})
ids <- vapply(settings, `[[`, character(1), "plot_id")
if (anyDuplicated(ids)) stop("Plot filenames must have distinct stems.")

clouds <- lapply(settings, load_cloud)
vertical_pixels <- Map(function(cloud, s) {
  camera <- cloud_camera(s)
  up <- drop(render_points(cloud, s) %*% camera$view[2, 1:3])
  s$resolution * (0.5 - range(up) / camera$ortho[2])
}, clouds, settings)
n <- settings[[1L]]$resolution
padding <- max(32L, 3L * settings[[1L]]$point_px)
limits <- range(unlist(vertical_pixels)) + c(-padding, padding)
image_rows <- seq.int(max(1L, floor(limits[1])), min(n, ceiling(limits[2])))

save_plate <- function(file, settings, title, subtitle, panel_files, labels, cols) {
  n <- settings$resolution
  missing <- panel_files[!file.exists(panel_files)]
  if (length(missing)) stop("Render these inputs before composing the figure: ", paste(missing, collapse = ", "))
  ortho_width <- cloud_camera(settings)$ortho[1]
  margin <- max(0, floor((n - n * 1.08 * settings$plot_width / ortho_width) / 2 - settings$point_px))
  columns <- seq.int(margin + 1L, n - margin)
  panel_width <- length(columns)
  panel_height <- length(image_rows)
  images <- lapply(panel_files, function(file) {
    check_image(file, n)[image_rows, columns, , drop = FALSE]
  })
  rows <- ceiling(length(images) / cols)
  header <- 120L
  footer <- 105L
  label <- 46L
  ink <- "#172d28"
  secondary <- "#465a52"
  left <- grid::unit(32, "bigpts")

  draw <- function() {
    grid::grid.newpage()
    grid::pushViewport(grid::viewport(layout = grid::grid.layout(
      rows + 2L, cols, heights = grid::unit(c(header, rep(panel_height + label, rows), footer), "null")
    )))
    grid::pushViewport(grid::viewport(layout.pos.row = 1, layout.pos.col = c(1, cols)))
    grid::grid.text(title, x = left, y = 0.67, just = "left",
                    gp = grid::gpar(col = ink, fontsize = 30, fontface = "bold"))
    grid::grid.text(subtitle, x = left, y = 0.27, just = "left",
                    gp = grid::gpar(col = secondary, fontsize = 16))
    grid::popViewport()

    for (i in seq_along(images)) {
      grid::pushViewport(grid::viewport(layout.pos.row = 2L + (i - 1L) %/% cols,
                                       layout.pos.col = 1L + (i - 1L) %% cols))
      grid::grid.text(labels[i], x = left, y = 1 - (label / 2) / (panel_height + label), just = "left",
                      gp = grid::gpar(col = ink, fontsize = 17, fontface = "bold"))
      grid::grid.raster(images[[i]], y = 0, just = "bottom", width = grid::unit(1, "npc"),
                        height = grid::unit(panel_height / (panel_height + label), "npc"), interpolate = FALSE)
      grid::popViewport()
    }

    grid::pushViewport(grid::viewport(layout.pos.row = rows + 2L, layout.pos.col = c(1, cols)))
    length_bar <- grid::unit(0.35, "npc")
    grid::grid.text("Height above ground (m)", x = left, y = 0.81, just = "left",
                    gp = grid::gpar(col = ink, fontsize = 15))
    grid::grid.raster(matrix(settings$palette, nrow = 1), x = left, y = 0.52, just = "left",
                      width = length_bar, height = grid::unit(13, "bigpts"), interpolate = FALSE)
    ticks <- seq(settings$color_zlim[1], settings$color_zlim[2], by = 5)
    positions <- (ticks - settings$color_zlim[1]) / diff(settings$color_zlim)
    grid::grid.text(ticks, x = left + length_bar * positions, y = 0.22,
                    gp = grid::gpar(col = secondary, fontsize = 13))

    scale_width <- 10 / ortho_width * n / (cols * panel_width)
    scale_x <- c(0.67, 0.67 + scale_width)
    grid::grid.lines(x = scale_x, y = c(0.52, 0.52), gp = grid::gpar(col = ink, lwd = 2))
    grid::grid.segments(x0 = scale_x, x1 = scale_x, y0 = 0.46, y1 = 0.58,
                        gp = grid::gpar(col = ink, lwd = 2))
    grid::grid.text("10 m", x = mean(scale_x), y = 0.22, gp = grid::gpar(col = secondary, fontsize = 13))
    grid::popViewport(2)
  }

  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  figure <- grid::grid.grabExpr(draw())
  ggplot2::ggsave(file, plot = figure, width = cols * panel_width,
                  height = header + rows * (panel_height + label) + footer, units = "px", dpi = 96,
                  bg = settings$background)
  message("Saved ", file)
}

panels <- c("rgl/height.png", "rayvertex/height.png", "rayvertex/height-ssao.png",
            "rayrender/height-albedo.png", "rayrender/height-lit.png", "rayshader/height.png")
labels <- c("rgl  /  points", "rayvertex  /  unshaded", "rayvertex  /  SSAO",
            "rayrender  /  albedo", "rayrender  /  area light", "rayshader  /  two lights")
counts <- vapply(clouds, function(cloud) as.integer(cloud$metadata$n_points), integer(1))
counts <- format(counts, big.mark = ",", trim = TRUE)
if (!overview_only) {
  for (i in seq_along(settings)) {
    s <- settings[[i]]
    save_plate(output_path(s, "comparisons", "plot.png"), s, ids[i],
               paste0(counts[i], " returns | Matched camera and input height palette"),
               file.path(s$output_dir, panels), labels, 3L)
  }
}

s <- settings[[1L]]
overview <- file.path(dirname(s$output_dir), "overview.png")
save_plate(overview, s, "Forest structure at plot scale",
           paste0("Height-colored returns | Orthographic view at ", s$elevation,
                  " degrees | Screen-space ambient occlusion"),
           vapply(settings, function(s) file.path(s$output_dir, "rayvertex", "height-ssao.png"), character(1)),
           paste0(ids, "  /  ", counts, " returns"), min(3L, length(settings)))
