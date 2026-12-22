plot_orthographic_frame <- function(settings, camera, fit = FALSE) {
  corners <- plot_box_corners(settings)
  basis <- camera$view[1:2, 1:3]
  projected <- corners %*% t(basis)
  side <- 1.21 * max(apply(projected, 2, function(x) diff(range(x))))
  if (fit) {
    # Keep the box between the clip planes, even when it is nearly end-on.
    side <- max(side, abs(corners %*% camera$view[3, 1:3]) / 1.4)
  }
  project <- function(x) matrix(x, ncol = 3) %*% t(basis) / side + 0.5
  list(basis = basis, side = side, project = project, distance = 2 * side, fov = 0)
}

plot_panes_grob <- function(settings, project) {
  axes <- settings$axes
  show_grid <- !identical(axes$show_grid, FALSE)
  show_panes <- !identical(axes$show_panes, FALSE)
  if (!show_grid && !show_panes) return(grid::nullGrob(name = "plot-panes"))
  h <- settings$plot_width / 2
  mid <- mean(settings$zlim)
  z_scale <- frame_z_scale(settings)
  b <- (settings$zlim[1] - mid) * z_scale
  t <- (settings$zlim[2] - mid) * z_scale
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
  vertical <- if (show_grid) lapply((settings$z_ticks - mid) * z_scale, function(z) {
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
  show_tick_labels <- !identical(axes$show_tick_labels, FALSE)
  label_gap <- 0.01375
  axis <- function(start, end, values, from, to, delta, title, title_offset,
                   rotation = 0, labels_to_right = TRUE) {
    uv <- project(rbind(start, end))
    tick_labels <- NULL
    ticks <- if (length(values)) {
      fraction <- (values - from) / (to - from)
      xy <- project(outer(1 - fraction, start) + outer(fraction, end))
      tip_x <- xy[, 1] + delta[1]
      tip_y <- xy[, 2] + delta[2]
      if (show_tick_labels) {
        gap_scale <- label_gap / if (labels_to_right) delta[1] else -delta[2]
        tick_labels <- grid::textGrob(
          values, tip_x + gap_scale * delta[1], tip_y + gap_scale * delta[2],
          hjust = if (labels_to_right) 0 else 0.5,
          vjust = if (labels_to_right) 0.5 else 1,
          gp = grid::gpar(col = ink, fontsize = text_size)
        )
      }
      grid::gList(
        grid::segmentsGrob(xy[, 1], xy[, 2], tip_x, tip_y,
                           gp = grid::gpar(col = ink, lwd = 1.2)),
        tick_labels
      )
    }
    title_grob <- if (!is.null(title)) {
      middle <- drop(project(rbind((start + end) / 2))) + title_offset
      label <- grid::textGrob(title, middle[1], middle[2], rot = rotation,
                              gp = grid::gpar(col = ink, fontsize = text_size + 2))
      if (!is.null(tick_labels)) {
        if (rotation == 90) {
          label$x <- grid::unit.pmax(
            label$x,
            grid::grobX(tick_labels, "east") + grid::unit(2 / (text_size + 2), "char") +
              grid::grobWidth(label) / 2
          )
        } else {
          # Measure the largest tick label without its position along the axis.
          label_size <- grid::textGrob(values, gp = tick_labels$gp)
          if (labels_to_right) {
            label$x <- label$x + grid::grobWidth(label_size) / 2
          } else {
            label$y <- label$y - grid::grobHeight(label_size) / 2
          }
        }
      }
      label
    }
    grid::gTree(children = grid::gList(
      grid::linesGrob(uv[, 1], uv[, 2], gp = grid::gpar(col = ink, lwd = 1.4)),
      ticks,
      title_grob
    ))
  }
  h <- settings$plot_width / 2
  z_scale <- frame_z_scale(settings)
  b <- (settings$zlim[1] - mean(settings$zlim)) * z_scale
  t <- (settings$zlim[2] - mean(settings$zlim)) * z_scale
  y_ticks <- if (is.null(settings$y_ticks)) settings$x_ticks else settings$y_ticks
  x_label <- if (show_titles) "X (m)" else axes$x_label
  y_label <- if (show_titles) "Y (m)" else axes$y_label
  z_label <- if (show_titles) "Height above ground (m)" else axes$z_label
  grid::gTree(name = "plot-axes", children = grid::gList(
    axis(c(-h, b, h), c(h, b, h), settings$x_ticks, 0, 2 * h, c(-0.005, -0.013),
         x_label, c(-0.01, -0.059), labels_to_right = FALSE),
    axis(c(h, b, h), c(h, b, -h), y_ticks, 0, 2 * h, c(0.011, -0.008),
         y_label, c(0.059, -0.036)),
    axis(c(h, b, -h), c(h, t, -h), settings$z_ticks, settings$zlim[1], settings$zlim[2],
         c(0.011, 0), z_label, c(height_title_gap, 0), rotation = 90)
  ))
}
