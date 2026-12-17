plot_orthographic_frame <- function(settings, camera) {
  corners <- plot_box_corners(settings)
  basis <- camera$view[1:2, 1:3]
  projected <- corners %*% t(basis)
  side <- 1.21 * max(apply(projected, 2, function(x) diff(range(x))))
  project <- function(x) matrix(x, ncol = 3) %*% t(basis) / side + 0.5
  list(basis = basis, side = side, project = project, distance = 2 * side, fov = 0)
}

plot_panes_grob <- function(settings, project) {
  axes <- settings$axes
  show_grid <- !identical(axes$show_grid, FALSE)
  show_panes <- !identical(axes$show_panes, FALSE)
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
  panes <- if (show_panes) list(
    pane(rbind(c(-h, b, -h), c(h, b, -h), c(h, t, -h), c(-h, t, -h)), "#eef0f2"),
    pane(rbind(c(-h, b, -h), c(-h, b, h), c(-h, t, h), c(-h, t, -h)), "#f3f4f5"),
    pane(rbind(c(-h, b, -h), c(h, b, -h), c(h, b, h), c(-h, b, h)), "#f5f6f7")
  )
  vertical <- if (show_grid) lapply(settings$z_ticks - mid, function(z) {
    grid::gList(segment(c(-h, z, h), c(-h, z, -h), "#b9bfc4"),
                segment(c(-h, z, -h), c(h, z, -h), "#b9bfc4"))
  })
  horizontal <- if (show_grid) {
    inside <- function(ticks) ticks[ticks > 0 & ticks < settings$plot_width] - h
    xt <- inside(settings$x_ticks)
    yt <- if (is.null(settings$y_ticks)) xt else inside(settings$y_ticks)
    lapply(seq_len(max(length(xt), length(yt))), function(i) {
      p <- xt[i]
      q <- yt[i]
      grid::gList(
        if (!is.na(p)) segment(c(p, b, -h), c(p, b, h), "#d8dce0"),
        if (!is.na(q)) segment(c(-h, b, -q), c(h, b, -q), "#d8dce0")
      )
    })
  }
  grid::gTree(name = "plot-panes", children = do.call(grid::gList, c(panes, vertical, horizontal)))
}

plot_axes_grob <- function(settings, project, show_titles = FALSE, height_title_gap = 0.06) {
  axes <- settings$axes
  if (identical(axes$show_axes, FALSE)) return(grid::nullGrob(name = "plot-axes"))
  ink <- if (is.null(axes$text_color)) "#253037" else axes$text_color
  text_size <- if (is.null(axes$text_size)) 12 else axes$text_size
  axis <- function(start, end, values, from, to, delta, title, title_offset, rotation = 0) {
    uv <- project(rbind(start, end))
    ticks <- if (length(values)) {
      fraction <- (values - from) / (to - from)
      xy <- project(outer(1 - fraction, start) + outer(fraction, end))
      grid::gList(
        grid::segmentsGrob(xy[, 1], xy[, 2], xy[, 1] + delta[1], xy[, 2] + delta[2],
                           gp = grid::gpar(col = ink, lwd = 1.2)),
        grid::textGrob(values, xy[, 1] + 2.25 * delta[1], xy[, 2] + 2.25 * delta[2],
                       gp = grid::gpar(col = ink, fontsize = text_size))
      )
    }
    title_grob <- if (!is.null(title)) {
      middle <- drop(project(rbind((start + end) / 2))) + title_offset
      grid::textGrob(title, middle[1], middle[2], rot = rotation,
                     gp = grid::gpar(col = ink, fontsize = text_size + 2))
    }
    grid::gTree(children = grid::gList(
      grid::linesGrob(uv[, 1], uv[, 2], gp = grid::gpar(col = ink, lwd = 1.4)),
      ticks,
      title_grob
    ))
  }
  h <- settings$plot_width / 2
  b <- settings$zlim[1] - mean(settings$zlim)
  t <- settings$zlim[2] - mean(settings$zlim)
  y_ticks <- if (is.null(settings$y_ticks)) settings$x_ticks else settings$y_ticks
  x_label <- if (show_titles) "X (m)" else axes$x_label
  y_label <- if (show_titles) "Y (m)" else axes$y_label
  z_label <- if (show_titles) "Height above ground (m)" else axes$z_label
  grid::gTree(name = "plot-axes", children = grid::gList(
    axis(c(-h, b, h), c(h, b, h), settings$x_ticks, 0, 2 * h, c(-0.005, -0.013),
         x_label, c(-0.01, -0.059)),
    axis(c(h, b, h), c(h, b, -h), y_ticks, 0, 2 * h, c(0.011, -0.008),
         y_label, c(0.059, -0.036)),
    axis(c(h, b, -h), c(h, t, -h), settings$z_ticks, settings$zlim[1], settings$zlim[2],
         c(0.011, 0), z_label, c(height_title_gap, 0), rotation = 90)
  ))
}
