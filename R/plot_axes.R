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

cloud_box_orientation <- function(azimuth = 151) {
  az <- azimuth %% 360
  rad <- az / 180
  vx <- sinpi(rad)
  vz <- -cospi(rad)
  eps <- 1e-6
  cardinal_x <- abs(vx) <= eps
  cardinal_z <- abs(vz) <= eps
  sx <- if (cardinal_x) 0 else if (vx > 0) 1 else -1
  sz <- if (cardinal_z) 0 else if (vz > 0) 1 else -1
  list(
    vx = vx, vz = vz, sx = sx, sz = sz,
    cardinal_x = cardinal_x, cardinal_z = cardinal_z
  )
}

plot_panes_grob <- function(settings, project, azimuth = 151) {
  axes <- settings$axes
  show_grid <- !identical(axes$show_grid, FALSE)
  show_panes <- !identical(axes$show_panes, FALSE)
  if (!show_grid && !show_panes) return(grid::nullGrob(name = "plot-panes"))
  ori <- cloud_box_orientation(azimuth)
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
  x_wall <- function(x_pos, fill) {
    pane(rbind(c(x_pos, b, -h), c(x_pos, b, h), c(x_pos, t, h), c(x_pos, t, -h)), fill)
  }
  z_wall <- function(z_pos, fill) {
    pane(rbind(c(-h, b, z_pos), c(h, b, z_pos), c(h, t, z_pos), c(-h, t, z_pos)), fill)
  }
  floor_pane <- pane(rbind(c(-h, b, -h), c(h, b, -h), c(h, b, h), c(-h, b, h)), "#f5f6f7")

  panes <- if (show_panes) {
    if (ori$cardinal_x) {
      list(z_wall(-ori$sz * h, "#eef0f2"), floor_pane)
    } else if (ori$cardinal_z) {
      list(x_wall(-ori$sx * h, "#eef0f2"), floor_pane)
    } else if (ori$sx * ori$sz > 0) {
      list(z_wall(-ori$sz * h, "#eef0f2"), x_wall(-ori$sx * h, "#f3f4f5"), floor_pane)
    } else {
      list(x_wall(-ori$sx * h, "#eef0f2"), z_wall(-ori$sz * h, "#f3f4f5"), floor_pane)
    }
  }
  vertical <- if (show_grid) lapply((settings$z_ticks - mid) * z_scale, function(z) {
    lines <- list()
    if (!ori$cardinal_x) {
      xb <- -ori$sx * h
      lines[[length(lines) + 1L]] <- segment(c(xb, z, h), c(xb, z, -h), "#b9bfc4")
    }
    if (!ori$cardinal_z) {
      zb <- -ori$sz * h
      lines[[length(lines) + 1L]] <- segment(c(-h, z, zb), c(h, z, zb), "#b9bfc4")
    }
    do.call(grid::gList, lines)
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

plot_axes_grob <- function(settings, project, show_titles = FALSE, height_title_gap = 0.06,
                           azimuth = 151) {
  axes <- settings$axes
  if (identical(axes$show_axes, FALSE)) return(grid::nullGrob(name = "plot-axes"))
  ori <- cloud_box_orientation(azimuth)
  ink <- if (is.null(axes$text_color)) "#253037" else axes$text_color
  text_size <- if (is.null(axes$text_size)) 12 else axes$text_size
  show_tick_labels <- !identical(axes$show_tick_labels, FALSE)
  label_gap <- 0.01375
  axis <- function(start, end, values, from, to, delta, title, title_offset,
                   rotation = 0, label_side = "right") {
    uv <- project(rbind(start, end))
    tick_labels <- NULL
    ticks <- if (length(values)) {
      fraction <- (values - from) / (to - from)
      xy <- project(outer(1 - fraction, start) + outer(fraction, end))
      tip_x <- xy[, 1] + delta[1]
      tip_y <- xy[, 2] + delta[2]
      if (show_tick_labels) {
        gap_denom <- switch(label_side, right = delta[1], left = -delta[1], bottom = -delta[2])
        gap_scale <- label_gap / gap_denom
        hjust <- switch(label_side, right = 0, left = 1, bottom = 0.5)
        vjust <- switch(label_side, right = 0.5, left = 0.5, bottom = 1)
        tick_labels <- grid::textGrob(
          values, tip_x + gap_scale * delta[1], tip_y + gap_scale * delta[2],
          hjust = hjust, vjust = vjust,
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
      mid_uv <- drop(project(rbind((start + end) / 2)))
      middle <- mid_uv + title_offset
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
          pad <- grid::unit(0.6, "char")
          if (label_side == "right") {
            min_x <- grid::unit(mid_uv[1] + delta[1] + label_gap, "npc") +
              grid::grobWidth(label_size) + pad + grid::grobWidth(label) / 2
            label$x <- grid::unit.pmax(label$x + grid::grobWidth(label_size) / 2, min_x)
          } else if (label_side == "left") {
            max_x <- grid::unit(mid_uv[1] + delta[1] - label_gap, "npc") -
              grid::grobWidth(label_size) - pad - grid::grobWidth(label) / 2
            label$x <- grid::unit.pmin(label$x - grid::grobWidth(label_size) / 2, max_x)
          } else {
            max_y <- grid::unit(mid_uv[2] + delta[2] - label_gap, "npc") -
              grid::grobHeight(label_size) - pad - grid::grobHeight(label) / 2
            label$y <- grid::unit.pmin(label$y - grid::grobHeight(label_size) / 2, max_y)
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

  if (ori$cardinal_x) {
    x_start <- c(-h, b, ori$sz * h)
    x_end <- c(h, b, ori$sz * h)
    x_style <- list(delta = c(0, -0.014), title_offset = c(0, -0.059), label_side = "bottom")
    y_start <- c(-ori$sz * h, b, h)
    y_end <- c(-ori$sz * h, b, -h)
    y_style <- list(delta = c(-0.011, 0), title_offset = c(-0.059, 0), label_side = "left")
    z_corner <- c(ori$sz * h, -ori$sz * h)
  } else if (ori$cardinal_z) {
    x_start <- c(-h, b, ori$sx * h)
    x_end <- c(h, b, ori$sx * h)
    x_style <- list(delta = c(-0.011, 0), title_offset = c(-0.059, 0), label_side = "left")
    y_start <- c(ori$sx * h, b, h)
    y_end <- c(ori$sx * h, b, -h)
    y_style <- list(delta = c(0, -0.014), title_offset = c(0, -0.059), label_side = "bottom")
    z_corner <- c(-ori$sx * h, -ori$sx * h)
  } else {
    x_start <- c(-h, b, ori$sz * h)
    x_end <- c(h, b, ori$sz * h)
    y_start <- c(ori$sx * h, b, h)
    y_end <- c(ori$sx * h, b, -h)
    x_is_left <- ori$sx * ori$sz > 0
    left_wider <- if (x_is_left) abs(ori$vz) >= abs(ori$vx) else abs(ori$vx) >= abs(ori$vz)
    if (left_wider) {
      left_style <- list(delta = c(-0.005, -0.013), title_offset = c(-0.01, -0.059), label_side = "bottom")
      right_style <- list(delta = c(0.011, -0.008), title_offset = c(0.059, -0.036), label_side = "right")
    } else {
      left_style <- list(delta = c(-0.011, -0.008), title_offset = c(-0.059, -0.036), label_side = "left")
      right_style <- list(delta = c(0.005, -0.013), title_offset = c(0.01, -0.059), label_side = "bottom")
    }
    x_style <- if (x_is_left) left_style else right_style
    y_style <- if (x_is_left) right_style else left_style
    z_corner <- if (x_is_left) c(ori$sx * h, -ori$sz * h) else c(-ori$sx * h, ori$sz * h)
  }

  grid::gTree(name = "plot-axes", children = grid::gList(
    axis(x_start, x_end, settings$x_ticks, 0, 2 * h, x_style$delta,
         x_label, x_style$title_offset, label_side = x_style$label_side),
    axis(y_start, y_end, y_ticks, 0, 2 * h, y_style$delta,
         y_label, y_style$title_offset, label_side = y_style$label_side),
    axis(c(z_corner[1], b, z_corner[2]), c(z_corner[1], t, z_corner[2]),
         settings$z_ticks, settings$zlim[1], settings$zlim[2],
         c(0.011, 0), z_label, c(height_title_gap, 0), rotation = 90, label_side = "right")
  ))
}
