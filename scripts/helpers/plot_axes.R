source("R/plot_axes.R")

draw_plot_panes <- function(settings, project) {
  settings$x_ticks <- seq(10, settings$plot_width - 1, by = 10)
  settings$z_ticks <- seq(0, settings$zlim[2], by = 10)
  grid::grid.draw(plot_panes_grob(settings, project))
}

draw_plot_axes <- function(settings, project, height_title_gap = 0.06) {
  settings$x_ticks <- seq(0, settings$plot_width, by = 10)
  settings$z_ticks <- seq(0, settings$zlim[2], by = 10)
  grid::grid.draw(plot_axes_grob(settings, project, show_titles = TRUE,
                                 height_title_gap = height_title_gap))
}

draw_height_legend <- function(settings) {
  limits <- settings$color_zlim
  values <- unique(c(seq(limits[1], limits[2], by = 10), limits[2]))
  x <- 0.5
  width <- 0.26
  grid::grid.draw(grid::gTree(name = "height-legend", children = grid::gList(
    grid::textGrob("Height color (m)", x, 0.82, gp = grid::gpar(fontsize = 12, col = "#253037")),
    grid::rasterGrob(matrix(settings$palette, nrow = 1), x, 0.48,
                     width = grid::unit(width, "npc"), height = grid::unit(0.18, "npc")),
    grid::textGrob(values, x - width / 2 + width * (values - limits[1]) / diff(limits), 0.18,
                   name = "height-labels", gp = grid::gpar(fontsize = 11, col = "#253037"))
  )))
}
