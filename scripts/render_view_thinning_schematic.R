# Run from the repository root: Rscript scripts/render_view_thinning_schematic.R
render_view_thinning_schematic <- function(file) {
  path <- system.file("extdata", "MixedConifer.laz", package = "lidR", mustWork = TRUE)
  las <- lidR::readLAS(path, select = "xyz")
  # Keep the same 44 x 40 m crop, independent of the camera used to draw it.
  crop_axes <- lidRviz:::cloud_view(145, 0)[c(1, 3), 1:3]
  xy <- lidRviz:::local_cloud_points(las@data, c(481305, 3812966), c(0, 0)) %*% t(crop_axes)
  cloud <- las@data[abs(xy[, 1L]) <= 22 & abs(xy[, 2L]) <= 20, ]

  settings <- lidRviz:::cloud_frame_settings(cloud, NULL, NULL, NULL, NULL)
  camera <- as.list(formals(lidRviz::plot_lidar))[c("azimuth", "elevation")]
  camera$projection <- "perspective"
  geometry <- lidRviz:::cloud_camera_frame(settings, camera)
  local <- lidRviz:::local_cloud_points(cloud, settings$center, settings$zlim)
  uv <- geometry$frame$project(local)
  depth <- geometry$frame$depth(local)
  height <- drop(local %*% geometry$camera$view[2L, 1:3])

  bins <- 15L
  breaks <- seq(0, 1, length.out = bins + 1L)
  columns <- findInterval(uv[, 1L], breaks, rightmost.closed = TRUE)
  rows <- findInterval(uv[, 2L], breaks, rightmost.closed = TRUE)
  grid_extent <- function(cells) {
    breaks[seq.int(max(1L, min(cells) - 1L), min(bins + 1L, max(cells) + 2L))]
  }
  x_grid <- grid_extent(columns)
  y_grid <- grid_extent(rows)
  column <- ceiling(bins / 2)
  slice <- which(columns == column)
  kept <- intersect(slice, lidRviz:::cloud_view_rows(cloud, settings, geometry, bins))
  skipped <- setdiff(slice, kept)

  ink <- "#202C38"
  muted <- "#506174"
  accent <- "#0072B2"
  grid_col <- "#AEBCC7"
  background_points <- "#8897A2"
  skipped_points <- "#A1ACB5"
  ragg::agg_png(file, width = 1400, height = 575, res = 144, background = "white")
  on.exit(grDevices::dev.off())
  par(mfrow = c(1, 2), mar = c(3.5, 0.8, 2.4, 0.8), oma = c(0, 0.6, 0, 0.6),
      family = "sans", xaxs = "i", yaxs = "i")

  heading <- function(title) {
    mtext(title, side = 3, line = 0.7, adj = 0, cex = 1.10, font = 2, col = ink)
  }
  draw_kept <- function(x, y) {
    points(x, y, pch = 21, bg = accent, col = "white", cex = 1.32, lwd = 1.2)
  }

  plot.new()
  plot.window(range(x_grid), range(y_grid), asp = 1)
  heading("A  Camera view")
  x_slice <- breaks[column + 0:1]
  rect(x_slice[1L], min(y_grid), x_slice[2L], max(y_grid), col = "#E4F2FA", border = NA)
  segments(x_grid, min(y_grid), x_grid, max(y_grid), col = grid_col)
  segments(min(x_grid), y_grid, max(x_grid), y_grid, col = grid_col)
  points(uv, pch = 16, col = grDevices::adjustcolor(background_points, 0.55), cex = 0.27)
  rect(x_slice[1L], min(y_grid), x_slice[2L], max(y_grid), border = accent, lwd = 1.8, xpd = NA)
  draw_kept(uv[kept, 1L], uv[kept, 2L])
  mtext("Highlighted column shown at right", side = 1, line = 1.05, cex = 0.82, col = muted)

  plot.new()
  slopes <- (y_grid - 0.5) * geometry$frame$side / geometry$frame$distance
  far <- max(depth[slice]) + 5
  detail_start <- min(depth[slice]) - 5
  camera_end <- 16
  gap <- 11
  omitted <- detail_start - camera_end - gap
  elevation <- camera$elevation * pi / 180
  # Shorten the empty sightline, then draw in level ground coordinates.
  camera_z <- mean(settings$zlim) + (geometry$frame$distance - omitted) * sin(elevation)
  side_xy <- function(depth, up = 0) {
    cbind(x = depth * cos(elevation) + up * sin(elevation),
          z = camera_z - depth * sin(elevation) + up * cos(elevation))
  }
  near_edge <- side_xy(detail_start - omitted, detail_start * range(slopes))
  far_edge <- side_xy(far - omitted, far * range(slopes))
  limits <- rbind(side_xy(0), near_edge, far_edge)
  plot.window(range(limits[, "x"]) + c(-8, 3), range(limits[, "z"]) + c(-3, 2), asp = 1)
  heading("B  Side view")
  draw_fan <- function(start, end, offset = 0) {
    for (row in seq_len(length(slopes) - 1L)) {
      limits <- slopes[row + 0:1]
      corners <- side_xy(c(start, end, end, start) - offset,
                         c(start * limits[1L], end * limits, start * limits[2L]))
      polygon(corners,
              col = if (row %% 2L == 1L) "#F0F6FA" else "white", border = NA)
    }
    from <- side_xy(start - offset, start * slopes)
    to <- side_xy(end - offset, end * slopes)
    segments(from[, "x"], from[, "z"], to[, "x"], to[, "z"], col = grid_col, lwd = 1.15)
  }
  draw_fan(0, camera_end)
  draw_fan(detail_start, far, omitted)
  lines(far_edge, col = grid_col)
  text(side_xy(camera_end + gap / 2), labels = "//", col = muted, cex = 0.9, font = 2,
       srt = -camera$elevation)
  side_points <- side_xy(depth - omitted, height)
  points(side_points[skipped, , drop = FALSE], pch = 16,
         col = grDevices::adjustcolor(skipped_points, 0.65), cex = 0.40)
  draw_kept(side_points[kept, "x"], side_points[kept, "z"])
  points(0, camera_z, pch = 16, col = ink, cex = 0.9)
  text(0, camera_z - 3, "Camera", adj = c(0.5, 1), col = ink, cex = 0.84)
  legend("bottom", inset = c(0, -0.18), xpd = NA, horiz = TRUE, bty = "n",
         legend = c("Nearest point kept", "Other points not drawn"),
         pch = 16, col = c(accent, skipped_points), text.col = ink,
         pt.cex = c(1.12, 0.78), cex = 0.84)

  invisible(file)
}

options(rgl.useNULL = TRUE)
pkgload::load_all(quiet = TRUE, export_all = FALSE)
render_view_thinning_schematic("docs/view-thinning-schematic.png")
