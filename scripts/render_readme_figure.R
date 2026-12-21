las_file <- "data/las/broadleaf/plot_2048.las"
if (!file.exists(las_file)) {
  stop("Run from the repository root with the original LAS clip at ", las_file, ".",
       call. = FALSE)
}

options(rgl.useNULL = TRUE)
pkgload::load_all(quiet = TRUE, export_all = FALSE)

pointcloud <- lidR::readLAS(las_file, select = "xyzic")
pointcloud <- lidR::segment_trees(pointcloud, lidR::li2012())
pointcloud$treeID[pointcloud$Classification == 2L] <- NA_integer_

panel_px <- 600L
plot_panel <- function(...) {
  plot_lidar(pointcloud, plot_width = 30, render = render_options(resolution = panel_px), ...)
}
save_comparison <- function(panels, file) {
  label_px <- 48L
  ragg::agg_png(file, width = length(panels) * panel_px,
                height = panel_px + label_px, res = 120, background = "white")
  on.exit(grDevices::dev.off())

  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(
    2L, length(panels), heights = grid::unit(c(label_px, panel_px), "null")
  )))
  for (i in seq_along(panels)) {
    grid::pushViewport(grid::viewport(layout.pos.row = 1L, layout.pos.col = i))
    grid::grid.text(names(panels)[i], gp = grid::gpar(fontsize = 20, fontface = "bold"))
    grid::popViewport()
    grid::pushViewport(grid::viewport(layout.pos.row = 2L, layout.pos.col = i))
    grid::grid.draw(panels[[i]])
    grid::popViewport()
  }
  grid::popViewport()
}

height <- plot_panel()
save_comparison(
  list(
    "EDL off" = plot_panel(lighting = eye_dome(strength = 0)),
    "EDL on (default)" = height
  ),
  "docs/plot-cloud-edl.png"
)
message("Saved docs/plot-cloud-edl.png")

save_comparison(
  list(
    "Height above ground" = height,
    "Tree ID" = plot_panel(points = point_style(color_by = "treeID", color_mode = "categorical")),
    "Intensity" = plot_panel(
      points = point_style(color_by = "Intensity",
                           palette = grDevices::grey(seq(0.15, 0.85, length.out = 128)))
    )
  ),
  "docs/plot-cloud-examples.png"
)
message("Saved docs/plot-cloud-examples.png")

save_comparison(
  list(
    "Default axes" = height,
    "Axes without numbers" = plot_panel(
      points = point_style(size_px = 3, palette = viridisLite::magma(128)),
      axes = axis_style(show_tick_labels = FALSE)
    ),
    "No axes" = plot_panel(
      points = point_style(size_px = 7, palette = viridisLite::cividis(128)),
      axes = axis_style(show_axes = FALSE, show_grid = FALSE, show_panes = FALSE)
    )
  ),
  "docs/plot-cloud-height-styles.png"
)
message("Saved docs/plot-cloud-height-styles.png")

save_comparison(
  list(
    "Rotated orthographic" = plot_panel(
      camera = camera_view(azimuth = 120, elevation = 31, projection = "orthographic")
    ),
    "Tilted perspective" = plot_panel(
      camera = camera_view(azimuth = 120, elevation = 42, projection = "perspective")
    ),
    "Wide-angle perspective" = plot_panel(
      camera = camera_view(azimuth = 120, elevation = 42, fov = 55)
    )
  ),
  "docs/plot-cloud-camera-views.png"
)
message("Saved docs/plot-cloud-camera-views.png")
