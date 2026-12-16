plot_orthographic_frame <- function(settings, camera) {
  corners <- plot_box_corners(settings)
  basis <- camera$view[1:2, 1:3]
  projected <- corners %*% t(basis)
  side <- 1.21 * max(apply(projected, 2, function(x) diff(range(x))))
  project <- function(x) matrix(x, ncol = 3) %*% t(basis) / side + 0.5
  list(basis = basis, side = side, project = project, distance = 2 * side, fov = 0)
}

plot_panes_grob <- function(settings, project) {
  h <- settings$plot_width / 2
  mid <- mean(settings$zlim)
  b <- settings$zlim[1] - mid
  t <- settings$zlim[2] - mid
  pane <- function(xyz, fill) {
    uv <- project(xyz)
    grid::polygonGrob(uv[, 1], uv[, 2], gp = grid::gpar(fill = fill, col = "#e0e3e6"))
  }
  segment <- function(a, b, color) {
    uv <- project(rbind(a, b))
    grid::linesGrob(uv[, 1], uv[, 2], gp = grid::gpar(col = color))
  }
  panes <- list(
    pane(rbind(c(-h, b, -h), c(h, b, -h), c(h, t, -h), c(-h, t, -h)), "#eef0f2"),
    pane(rbind(c(-h, b, -h), c(-h, b, h), c(-h, t, h), c(-h, t, -h)), "#f3f4f5"),
    pane(rbind(c(-h, b, -h), c(h, b, -h), c(h, b, h), c(-h, b, h)), "#f5f6f7")
  )
  vertical <- lapply(settings$z_ticks - mid, function(z) {
    grid::gList(segment(c(-h, z, h), c(-h, z, -h), "#b9bfc4"),
                segment(c(-h, z, -h), c(h, z, -h), "#b9bfc4"))
  })
  inside <- settings$x_ticks[settings$x_ticks > 0 & settings$x_ticks < settings$plot_width]
  horizontal <- lapply(inside - h, function(p) {
    grid::gList(segment(c(p, b, -h), c(p, b, h), "#d8dce0"),
                segment(c(-h, b, -p), c(h, b, -p), "#d8dce0"))
  })
  grid::gTree(name = "plot-panes", children = do.call(grid::gList, c(panes, vertical, horizontal)))
}

plot_axes_grob <- function(settings, project, height_title_gap = 0.06) {
  axis <- function(start, end, values, from, to, delta, title, title_offset, rotation = 0) {
    ink <- "#253037"
    uv <- project(rbind(start, end))
    fraction <- (values - from) / (to - from)
    xy <- project(outer(1 - fraction, start) + outer(fraction, end))
    middle <- drop(project(rbind((start + end) / 2))) + title_offset
    grid::gTree(children = grid::gList(
      grid::linesGrob(uv[, 1], uv[, 2], gp = grid::gpar(col = ink, lwd = 1.4)),
      grid::segmentsGrob(xy[, 1], xy[, 2], xy[, 1] + delta[1], xy[, 2] + delta[2],
                         gp = grid::gpar(col = ink, lwd = 1.2)),
      grid::textGrob(values, xy[, 1] + 2.25 * delta[1], xy[, 2] + 2.25 * delta[2],
                     gp = grid::gpar(col = ink, fontsize = 12)),
      grid::textGrob(title, middle[1], middle[2], rot = rotation,
                     gp = grid::gpar(col = ink, fontsize = 14))
    ))
  }
  h <- settings$plot_width / 2
  b <- settings$zlim[1] - mean(settings$zlim)
  t <- settings$zlim[2] - mean(settings$zlim)
  grid::gTree(name = "plot-axes", children = grid::gList(
    axis(c(-h, b, h), c(h, b, h), settings$x_ticks, 0, 2 * h, c(-0.005, -0.013),
         "X (m)", c(-0.01, -0.059)),
    axis(c(h, b, h), c(h, b, -h), settings$x_ticks, 0, 2 * h, c(0.011, -0.008),
         "Y (m)", c(0.059, -0.036)),
    axis(c(h, b, -h), c(h, t, -h), settings$z_ticks, settings$zlim[1], settings$zlim[2],
         c(0.011, 0), "Height above ground (m)", c(height_title_gap, 0), rotation = 90)
  ))
}

height_legend_grob <- function(settings, vp = NULL) {
  x <- 0.5
  width <- 0.26
  limits <- settings$color_zlim
  values <- settings$color_ticks
  grid::gTree(name = "height-legend", vp = vp, children = grid::gList(
    grid::textGrob("Height color (m)", x, 0.82, gp = grid::gpar(fontsize = 12, col = "#253037")),
    grid::rasterGrob(matrix(settings$palette, nrow = 1), x, 0.48,
                      width = grid::unit(width, "npc"), height = grid::unit(0.18, "npc")),
    grid::textGrob(values, x - width / 2 + width * (values - limits[1]) / diff(limits), 0.18,
                    name = "height-labels", gp = grid::gpar(fontsize = 11, col = "#253037"))
  ))
}
