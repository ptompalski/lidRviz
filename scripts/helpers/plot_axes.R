source("R/plot_axes.R")

draw_plot_panes <- function(settings, project) {
  settings$x_ticks <- seq(10, settings$plot_width - 1, by = 10)
  settings$z_ticks <- seq(0, settings$zlim[2], by = 10)
  grid::grid.draw(plot_panes_grob(settings, project))
}

draw_plot_axes <- function(settings, project, height_title_gap = 0.06) {
  settings$x_ticks <- seq(0, settings$plot_width, by = 10)
  settings$z_ticks <- seq(0, settings$zlim[2], by = 10)
  grid::grid.draw(plot_axes_grob(settings, project, height_title_gap))
}

draw_height_legend <- function(settings) {
  limits <- settings$color_zlim
  settings$color_ticks <- unique(c(seq(limits[1], limits[2], by = 10), limits[2]))
  grid::grid.draw(height_legend_grob(settings))
}
