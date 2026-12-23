small_cloud <- function() {
  data.frame(X = 700000 + c(-2, 0, 2), Y = 5200000 + c(-1, 1, 0), Z = c(-0.25, 1, 4))
}

cloud_raster <- function(plot) {
  plot$children[["cloud-panel"]]$children[["point-cloud"]]$raster
}

raster_colors <- function(raster) {
  unique(substr(as.vector(raster), 1L, 7L))
}

force_cloud_grob <- function(plot) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grid::grid.force(plot)
}

test_that("invalid data and inconsistent framing are rejected before rendering", {
  cloud <- small_cloud()
  expect_error(plot_cloud(data = cloud["Z"]), "`data`.*X, Y, and Z")
  expect_error(plot_cloud(data = cloud[FALSE, ]), "`data` contains no points")
  expect_error(plot_cloud(transform(cloud, Z = Inf)), "finite numeric")
  expect_error(plot_cloud(cloud, frame = plot_frame(plot_width = 2)), "exceeds the square plot frame")
  expect_error(plot_cloud(cloud, frame = plot_frame(zlim = c(0, 4))), "must contain all Z values")
  expect_error(plot_cloud(cloud, points = point_style(color_range = c(4, 4))),
               "increasing finite numeric pair")
  expect_error(plot_cloud(cloud, frame = list(plot_width = 6)), "plot_frame")
})

test_that("component constructors validate frame, guide, and EDL settings", {
  expect_error(plot_frame(center = 1), "finite numeric pair")
  expect_error(plot_frame(plot_width = 0), "positive finite width")
  expect_error(plot_frame(zlim = c(5, 5)), "increasing finite numeric pair")
  expect_error(point_style(guide = TRUE), "color_guide")
  expect_error(render_options(edl_strength = -1), "from 0 to 500")
  expect_error(render_options(edl_strength = 501), "from 0 to 500")
})

test_that("automatic frame limits pad the cloud while explicit bounds are used as supplied", {
  cloud <- transform(small_cloud(), Z = c(50, 60, 70))
  frame <- cloud_frame_settings(cloud, NULL, NULL, NULL, NULL)
  expect_equal(frame$center, c(700000, 5200000))
  expect_equal(frame$plot_width, 4.4)
  expect_equal(frame$zlim, c(49, 71))

  center <- c(700001, 5200000)
  fixed <- cloud_frame_settings(cloud, center, 6, c(50, 70), NULL)
  expect_identical(fixed$center, center)
  expect_identical(fixed$plot_width, 6)
  expect_identical(fixed$zlim, c(50, 70))
  expect_equal(cloud_frame_settings(cloud, center, NULL, NULL, NULL)$plot_width, 6.6)
})

test_that("constant heights and single points still have room in the automatic frame", {
  cloud <- transform(small_cloud(), Z = 50)
  frame <- cloud_frame_settings(cloud, NULL, NULL, NULL, NULL)
  expect_equal(frame$zlim, c(49.8, 50.2))
  single <- cloud_frame_settings(cloud[1, ], NULL, NULL, NULL, NULL)
  expect_equal(single$plot_width, 1)
  expect_equal(single$zlim, c(49.95, 50.05))
})

test_that("automatic frame padding does not change the height colour range", {
  draw <- function(frame = NULL) {
    cloud_raster(plot_cloud(small_cloud(), frame = frame,
                            render = render_options(panel_px = 128, edl_strength = 0),
                            points = point_style(palette = c("#FF0000", "#0000FF"))))
  }
  expect_setequal(raster_colors(draw()), c("#000000", "#FF0000", "#0000FF"))
  expect_setequal(raster_colors(draw(plot_frame(zlim = c(-1, 6)))), c("#000000", "#FF0000"))
})

test_that("a bare plot call draws on a new page but assignment does not", {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grid::grid.rect(name = "previous-plot")
  render <- render_options(panel_px = 128)

  expect_output(withAutoprint(p <- plot_cloud(small_cloud(), render = render), echo = FALSE), NA)
  expect_s3_class(p, "grob")
  expect_null(grid::grid.get("lidRviz-cloud"))
  expect_s3_class(grid::grid.get("previous-plot"), "rect")

  expect_output(withAutoprint(plot_cloud(small_cloud(), render = render), echo = FALSE), NA)
  expect_s3_class(grid::grid.get("lidRviz-cloud"), "grob")
  expect_null(grid::grid.get("previous-plot"))
})

test_that("save_plot auto-fits silently, validates inputs, and preserves graphics devices", {
  file <- tempfile(fileext = ".png")
  on.exit(unlink(file))
  devices <- grDevices::dev.list()
  p <- plot_cloud(small_cloud(), render = render_options(panel_px = 128))
  expect_error(save_plot(grid::nullGrob(), file), "returned by `plot_cloud\\(\\)`")
  expect_error(save_plot(p, NULL), "single file path")
  expect_error(save_plot(p, tempfile(fileext = ".bmp")), "Unsupported file extension")
  expect_error(save_plot(p, file, width = 0), "positive finite number")
  expect_error(save_plot(p, file, dpi = -10), "positive finite number")
  expect_error(save_plot(p, tempfile(fileext = ".jpg"), bg = "transparent"), "opaque")

  result <- withVisible(save_plot(p, file))
  expect_identical(result$value, path.expand(file))
  expect_false(result$visible)
  expect_identical(grDevices::dev.list(), devices)
  img <- png::readPNG(file)
  expect_lt(nrow(img), 128)
  expect_lt(ncol(img), 128)
  expect_equal(img[1, 1, 1:3], rep(1, 3))
  expect_true(any(img[, , 1] < 0.5))
})

test_that("save_plot supports multiple formats, transparent bg, aspect sizing, and upscale warnings", {
  p <- plot_cloud(small_cloud(), render = render_options(panel_px = 128))
  files <- tempfile(c("native-", "trans-", "scaled-", "jpg-", "tif-", "pdf-", "svg-"),
                    fileext = c(".png", ".png", ".png", ".jpg", ".tiff", ".pdf", ".svg"))
  on.exit(unlink(files))

  save_plot(p, files[1])
  native <- png::readPNG(files[1])

  save_plot(p, files[2], bg = "transparent")
  trans <- png::readPNG(files[2])
  expect_equal(dim(trans)[3], 4)
  expect_equal(trans[1, 1, 4], 0)

  # Single dimension preserves native aspect ratio and warns when upscaling
  expect_warning(
    save_plot(p, files[3], width = 4, units = "in", dpi = 100),
    "Point layer upscaled from 128 px.*render_options\\(panel_px = "
  )
  scaled <- png::readPNG(files[3])
  expect_equal(ncol(scaled), 400)
  expect_equal(ncol(scaled) / nrow(scaled), ncol(native) / nrow(native), tolerance = 0.02)

  # Downscaling or small export does not warn
  expect_no_warning(save_plot(p, files[3], width = 1, units = "in", dpi = 100))

  save_plot(p, files[4], quality = 85)
  save_plot(p, files[5], compression = "lzw")
  save_plot(p, files[6])
  expect_gt(file.info(files[4])$size, 0)
  expect_gt(file.info(files[5])$size, 0)
  expect_gt(file.info(files[6])$size, 0)
  if (isTRUE(capabilities("cairo"))) {
    save_plot(p, files[7])
    expect_gt(file.info(files[7])$size, 0)
  }
})

test_that("PNG panels fit wide and tall frames without changing point diameter", {
  file <- tempfile(fileext = ".png")
  on.exit(unlink(file))
  draw <- function(zlim) {
    p <- plot_cloud(
      data.frame(X = 0, Y = 0, Z = 0),
      frame = plot_frame(plot_width = 5, zlim = zlim),
      render = render_options(panel_px = 128, edl_strength = 0),
      points = point_style(size_px = 7),
      camera = camera_view(elevation = 10, projection = "orthographic"),
      axes = axis_style(show_axes = FALSE, show_panes = FALSE, show_grid = FALSE)
    )
    save_plot(p, file)
    png::readPNG(file)
  }
  wide <- draw(c(-0.1, 0.1))
  tall <- draw(c(-25, 25))
  expect_gt(ncol(wide), 2 * nrow(wide))
  expect_gt(nrow(tall), 2 * ncol(tall))
  point_size <- function(img) {
    pixels <- which(img[, , 1] < 0.9, arr.ind = TRUE)
    apply(pixels, 2, function(x) diff(range(x)) + 1)
  }
  expect_equal(unname(point_size(wide)), c(7, 7))
  expect_equal(point_size(tall), point_size(wide))
})

test_that("auto-fit leaves room for large axis titles in exports and on other devices", {
  files <- tempfile(c("plain-", "titled-", "composed-"), fileext = ".png")
  on.exit(unlink(files))
  draw <- function(file, axes) {
    p <- plot_cloud(
      data.frame(X = 0, Y = 0, Z = 0),
      frame = plot_frame(plot_width = 5, zlim = c(-0.1, 0.1)),
      render = render_options(panel_px = 256),
      camera = camera_view(elevation = 10, projection = "orthographic"),
      axes = axes
    )
    save_plot(p, file)
    p
  }
  draw(files[1], axis_style(text_size = 60))
  titled <- draw(files[2], axis_style(text_size = 60, x_label = "A long horizontal title",
                                      z_label = "A long rotated title with descenders"))
  plain_img <- png::readPNG(files[1])
  titled_img <- png::readPNG(files[2])
  expect_gt(nrow(titled_img), nrow(plain_img))
  expect_gt(ncol(titled_img), ncol(plain_img))
  check_margin <- function(img) {
    ink <- which(img[, , 1] < 0.99, arr.ind = TRUE)
    expect_gt(nrow(ink), 0)
    expect_true(all(ink[, 1] > 1 & ink[, 1] < nrow(img)))
    expect_true(all(ink[, 2] > 1 & ink[, 2] < ncol(img)))
  }
  check_margin(titled_img)

  ragg::agg_png(files[3], width = 300, height = 180, res = 120, background = "white")
  tryCatch(grid::grid.draw(titled), finally = grDevices::dev.off())
  check_margin(png::readPNG(files[3]))
})

test_that("numeric axis ticks are the only text in the plot", {
  labels <- function(grob) {
    if (inherits(grob, "text")) return(as.character(grob$label))
    unlist(lapply(grob$children, labels), use.names = FALSE)
  }
  p <- plot_cloud(small_cloud(), render = render_options(panel_px = 128))
  expect_gt(length(labels(p)), 0L)
  expect_match(labels(p), "^-?[0-9]+(\\.[0-9]+)?$", all = TRUE)
  expect_false("height-legend" %in% grid::grid.ls(p, print = FALSE)$name)
})

test_that("shared frame and colour limits apply across different clouds", {
  draw <- function(cloud) {
    plot_cloud(cloud,
               frame = plot_frame(center = c(700000, 5200000), plot_width = 10, zlim = c(-0.5, 6)),
               points = point_style(color_range = c(0, 2), palette = c("#7700FF", "#00F0BF")),
               render = render_options(panel_px = 128, edl_strength = 0))
  }
  a <- draw(small_cloud())
  b <- draw(small_cloud()[c(1, 3), ])
  panel <- function(p) p$children[["cloud-panel"]]
  axes <- function(p) panel(p)$children[["plot-axes"]]
  tick_x <- function(p) axes(p)$children[[1]]$children[[3]]$x
  expect_identical(tick_x(a), tick_x(b))
  raster <- cloud_raster(b)
  expect_true(all(c("#7700FFFF", "#00F0BFFF", "#00000000") %in% raster))
})

test_that("a continuous attribute controls colours independently of the geometry", {
  cloud <- transform(small_cloud(), Intensity = c(5, NA, 90))
  palette <- c("#FF0000", "#00FF00", "#0000FF")
  raster <- function(...) {
    cloud_raster(plot_cloud(cloud, points = point_style(palette = palette, ...),
                            render = render_options(panel_px = 128, edl_strength = 0)))
  }
  attribute <- raster(color_by = "Intensity", color_range = c(10, 70))
  height <- raster()
  expect_identical(attribute == "#00000000", height == "#00000000")
  expect_setequal(raster_colors(attribute), c("#FF0000", "#0000FF", "#B3B3B3", "#000000"))
  expect_identical(height, raster(color_by = "Z", color_mode = "continuous"))

  cloud$Intensity <- rep(5, nrow(cloud))
  expect_setequal(raster_colors(raster(color_by = "Intensity")), c("#00FF00", "#000000"))
})

test_that("named palettes keep category colours stable across subsets", {
  cloud <- transform(small_cloud(), tree = c(100L, 2L, NA_integer_))
  palette <- c("100" = "#FF0000", "2" = "#0000FF")
  shared_frame <- plot_frame(center = c(700000, 5200000), plot_width = 10, zlim = c(-0.5, 6))
  raster <- function(data, ...) {
    cloud_raster(plot_cloud(data, points = point_style(color_by = "tree", palette = palette, ...),
                            frame = shared_frame,
                            render = render_options(panel_px = 128, edl_strength = 0)))
  }
  full <- raster(cloud, color_mode = "categorical")
  expect_setequal(raster_colors(full), c("#FF0000", "#0000FF", "#B3B3B3", "#000000"))
  second_tree <- raster(cloud[2, ], color_mode = "categorical")
  expect_true(any(second_tree == "#0000FFFF"))
  expect_identical(second_tree == "#0000FFFF", full == "#0000FFFF")
  expect_identical(raster(transform(cloud, tree = factor(tree))), full)

  grey <- cloud_raster(plot_cloud(transform(cloud, tree = rep(NA_character_, nrow(cloud))),
                                  points = point_style(color_by = "tree"),
                                  render = render_options(panel_px = 128, edl_strength = 0)))
  expect_setequal(raster_colors(grey), c("#000000", "#B3B3B3"))
})

test_that("invalid attribute colour mappings fail before rendering", {
  cloud <- transform(small_cloud(), tree = c("oak", "pine", "oak"))
  draw <- function(...) plot_cloud(cloud, points = point_style(...))
  expect_error(draw(color_by = "absent"), "must match one column")
  expect_error(draw(color_by = "tree", color_mode = "continuous"), "requires a numeric")
  expect_error(draw(color_by = "tree", color_range = c(0, 1)), "only used for continuous")
  expect_error(draw(color_by = "tree", palette = c(oak = "red")), "category 'pine'")
  expect_error(draw(color_by = "tree", palette = "red"), "per observed category")
  expect_error(draw(color_by = "tree", palette = c("red", "#0000FF80")), "must be opaque")
})

test_that("LAS inputs use the same rendering path as data frames with attributes", {
  old <- options(rgl.useNULL = TRUE)
  on.exit(options(old))
  skip_if_not_installed("lidR")
  cloud <- small_cloud()
  las <- suppressMessages(lidR::LAS(cloud))
  devices <- grDevices::dev.list()
  raster <- function(x, ...) {
    cloud_raster(plot_cloud(data = x, points = point_style(...),
                            render = render_options(panel_px = 128)))
  }
  expect_identical(raster(las), raster(cloud))
  cloud$tree_id <- c(5L, 1L, 1L)
  las <- lidR::add_lasattribute(las, cloud$tree_id, "tree_id", "Tree ID")
  tree_raster <- function(x) raster(x, color_by = "tree_id", color_mode = "categorical")
  expect_identical(tree_raster(las), tree_raster(cloud))
  expect_identical(grDevices::dev.list(), devices)
})

test_that("render options control the point raster panel size", {
  cloud <- small_cloud()
  draw <- function(panel_px) {
    cloud_raster(plot_cloud(cloud, render = render_options(panel_px = panel_px)))
  }
  expect_equal(dim(draw(128)), c(128, 128))
  expect_equal(dim(draw(256)), c(256, 256))
  expect_identical(render_options(panel_px = 3000)$panel_px, 3000)
  expect_error(render_options(panel_px = 127), "from 128 to 3000")
  expect_error(render_options(panel_px = 3001), "from 128 to 3000")
  expect_error(plot_cloud(cloud, render = list(panel_px = 128)), "render_options")
})

test_that("camera projection and field of view change how vertical frame edges converge", {
  draw <- function(projection = NULL, fov = NULL) {
    plot_cloud(small_cloud(), render = render_options(panel_px = 128),
               camera = camera_view(azimuth = 120, elevation = 42, projection = projection,
                                    fov = fov))
  }
  ortho <- draw("orthographic")
  perspective <- draw("perspective")
  wide <- draw(fov = 55)
  z_axis_slant <- function(plot) {
    edge <- grid::getGrob(plot, "plot-axes")$children[[3]]$children[[1]]
    abs(diff(as.numeric(edge$x)))
  }
  expect_equal(z_axis_slant(ortho), 0)
  expect_gt(z_axis_slant(perspective), 0)
  expect_gt(z_axis_slant(wide), z_axis_slant(perspective))
  expect_true(any(cloud_raster(ortho) != "#00000000"))
  expect_true(any(cloud_raster(wide) != "#00000000"))
  expect_false(identical(cloud_raster(ortho), cloud_raster(perspective)))
  expect_false(identical(cloud_raster(wide), cloud_raster(perspective)))
  expect_identical(cloud_raster(perspective), cloud_raster(draw()))
  expect_error(camera_view(projection = "fisheye"), "orthographic")
  expect_error(plot_cloud(small_cloud(), camera = list(azimuth = 120)), "camera_view")
  expect_error(camera_view(fov = 0), "from 5 to 60")
  expect_error(camera_view(projection = "orthographic", fov = 55), "only used for perspective")
})

test_that("camera azimuth supports full 360 degrees across quadrants and cardinal views", {
  expect_error(camera_view(azimuth = -1), "from 0 to 360")
  expect_error(camera_view(azimuth = 361), "from 0 to 360")

  cloud <- data.frame(X = c(-4, 4, 0), Y = c(-4, 4, 0), Z = c(0, 2, 6))
  frame <- plot_frame(center = c(0, 0), plot_width = 10, zlim = c(0, 8))
  axes <- axis_style(x_label = "X (m)", y_label = "Y (m)", z_label = "Z (m)", show_grid = FALSE)
  render <- render_options(panel_px = 128, edl_strength = 0)

  p0 <- plot_cloud(cloud, frame = frame, axes = axes, render = render,
                   camera = camera_view(azimuth = 0))
  p360 <- plot_cloud(cloud, frame = frame, axes = axes, render = render,
                     camera = camera_view(azimuth = 360))
  expect_identical(cloud_raster(p0), cloud_raster(p360))
  expect_identical(grid::getGrob(p0, "plot-axes")$children[[1]]$children[[1]]$x,
                   grid::getGrob(p360, "plot-axes")$children[[1]]$children[[1]]$x)

  file <- tempfile(fileext = ".png")
  on.exit(unlink(file))
  for (proj in c("perspective", "orthographic")) {
    for (az in c(0, 45, 90, 151, 180, 225, 270, 315)) {
      p <- plot_cloud(cloud, frame = frame, axes = axes, render = render,
                      camera = camera_view(azimuth = az, projection = proj))
      panes <- grid::getGrob(p, "plot-panes")$children
      expect_length(panes, if (az %% 90 == 0) 2L else 3L)
      z_line <- grid::getGrob(p, "plot-axes")$children[[3]]$children[[1]]
      expect_true(all(as.numeric(z_line$x) > 0.5))
      expect_true(any(cloud_raster(p) != "#00000000"))
      if (proj == "perspective" && az %in% c(0, 90, 180, 225, 270, 315)) {
        save_plot(p, file)
        img <- png::readPNG(file)
        ink <- which(img[, , 1] < 0.99, arr.ind = TRUE)
        expect_true(all(ink[, 1] > 1 & ink[, 1] < nrow(img)))
        expect_true(all(ink[, 2] > 1 & ink[, 2] < ncol(img)))
      }
    }
  }

  # East-side point shifts from right half (az = 180, looking north) to left half (az = 0, looking south)
  east_pt <- data.frame(X = 4, Y = 0, Z = 4)
  mean_col <- function(az) {
    r <- cloud_raster(plot_cloud(east_pt, frame = frame, render = render,
                                 camera = camera_view(azimuth = az, projection = "orthographic")))
    mean(which(r != "#00000000", arr.ind = TRUE)[, 2])
  }
  expect_gt(mean_col(180), 64)
  expect_lt(mean_col(0), 64)
})

test_that("a steep orthographic camera keeps the ends of a tall cloud visible", {
  cloud <- data.frame(X = 0, Y = 0, Z = c(0, 100))
  plot <- plot_cloud(cloud, render = render_options(panel_px = 128, edl_strength = 0),
                     points = point_style(palette = c("#FF0000", "#0000FF")),
                     camera = camera_view(elevation = 80, projection = "orthographic"))
  expect_setequal(raster_colors(cloud_raster(plot)), c("#000000", "#FF0000", "#0000FF"))
})

test_that("axes can use separate breaks, titles, and grid visibility", {
  plot <- plot_cloud(
    small_cloud(), render = render_options(panel_px = 128),
    axes = axis_style(x_breaks = c(-1, 2, 6), y_breaks = numeric(0),
                      z_breaks = c(0, 3), z_label = "Height (m)", show_grid = FALSE)
  )
  axes <- grid::getGrob(plot, "plot-axes")
  labels <- function(axis) {
    unlist(lapply(Filter(function(x) inherits(x, "text"), axis$children), `[[`, "label"),
           use.names = FALSE)
  }
  expect_identical(labels(axes$children[[1]]), "2")
  expect_null(labels(axes$children[[2]]))
  expect_equal(labels(axes$children[[3]]), c("0", "3", "Height (m)"))
  expect_length(grid::getGrob(plot, "plot-panes")$children, 3)
})

test_that("all tick labels share the same clearance without crowding the Z title", {
  plot <- plot_cloud(
    small_cloud(), render = render_options(panel_px = 128),
    axes = axis_style(x_label = "X (m)", y_label = "Y (m)",
                      z_breaks = c(-0.25, 1, 4), z_label = "Height (m)")
  )
  axes <- grid::getGrob(plot, "plot-axes")$children
  x <- axes[[1]]$children
  y <- axes[[2]]$children
  z <- axes[[3]]$children
  expect_identical(x[[3]]$vjust, 1)
  expect_identical(y[[3]]$hjust, 0)
  expect_identical(z[[3]]$hjust, 0)
  expect_true(all(as.numeric(y[[3]]$y) < as.numeric(y[[2]]$y1)))
  gaps <- c(as.numeric(x[[2]]$y1) - as.numeric(x[[3]]$y),
            as.numeric(y[[3]]$x) - as.numeric(y[[2]]$x1),
            as.numeric(z[[3]]$x) - as.numeric(z[[2]]$x1))
  expect_gt(gaps[1], 0)
  expect_equal(gaps, rep(gaps[1], length(gaps)))

  grDevices::pdf(NULL, width = 5, height = 5)
  on.exit(grDevices::dev.off())
  grid::grid.draw(plot)
  edge <- function(grob, side) {
    grid::convertX(grid::grobX(grob, side), "npc", valueOnly = TRUE)
  }
  expect_gt(edge(z[[4]], "west"), edge(z[[3]], "east"))
})

test_that("numeric axis labels can be hidden without removing marks, grid, or titles", {
  draw <- function(show_tick_labels) {
    plot_cloud(small_cloud(), render = render_options(panel_px = 128),
               axes = axis_style(z_label = "Height (m)", show_tick_labels = show_tick_labels))
  }
  full <- draw(TRUE)
  hidden <- draw(FALSE)
  marks <- function(plot) {
    axes <- grid::getGrob(plot, "plot-axes")$children
    lapply(unname(axes), function(axis) axis$children[[2]][c("x0", "x1", "y0", "y1")])
  }
  expect_identical(marks(hidden), marks(full))
  axes <- grid::getGrob(hidden, "plot-axes")$children
  expect_equal(lengths(lapply(axes, `[[`, "children")), c(2L, 2L, 3L), ignore_attr = TRUE)
  expect_identical(axes[[3]]$children[[3]]$label, "Height (m)")
  expect_identical(length(grid::getGrob(hidden, "plot-panes")$children),
                   length(grid::getGrob(full, "plot-panes")$children))
})

test_that("a plot with no axes, grid, or panes still renders its point cloud", {
  plot <- plot_cloud(
    small_cloud(), render = render_options(panel_px = 128),
    axes = axis_style(show_axes = FALSE, show_grid = FALSE, show_panes = FALSE)
  )
  expect_s3_class(grid::getGrob(plot, "plot-axes"), "null")
  expect_s3_class(grid::getGrob(plot, "plot-panes"), "null")
  expect_true(any(cloud_raster(plot) != "#00000000"))
})

test_that("facets share the full frame and continuous scale and export one guide", {
  cloud <- transform(small_cloud(), value = c(0, 10, 20),
                     year = factor(c("A", "B", "A"), levels = c("B", "A", "C")))
  colors <- c("#FF0000", "#00FF00", "#0000FF")
  files <- tempfile(c("facets-", "single-"), fileext = ".png")
  on.exit(unlink(files))
  devices <- grDevices::dev.list()
  render <- render_options(panel_px = 128)
  facet <- plot_cloud(
    cloud, render = render_options(panel_px = 128, edl_strength = 0),
    points = point_style(color_by = "value", palette = colors,
                         guide = color_guide(breaks = c(-5, 0, 10, 20))),
    facets = facet_by("year", ncol = 2)
  )
  save_plot(facet, files[1])
  expect_identical(grDevices::dev.list(), devices)
  expect_identical(grid::getGrob(facet, "facet-label-1")$label, "B")
  expect_identical(grid::getGrob(facet, "facet-label-2")$label, "A")
  expect_null(grid::getGrob(facet, "facet-label-3"))
  panel <- function(i) grid::getGrob(facet, paste0("facet-panel-", i))
  expect_setequal(raster_colors(cloud_raster(panel(1))), c("#000000", "#00FF00"))
  expect_setequal(raster_colors(cloud_raster(panel(2))), c("#000000", "#FF0000", "#0000FF"))
  expect_identical(grid::getGrob(panel(1), "plot-axes"), grid::getGrob(panel(2), "plot-axes"))
  axis_lines <- function(plot) {
    lapply(unname(grid::getGrob(plot, "plot-axes")$children), function(axis) {
      axis$children[[1]][c("x", "y")]
    })
  }
  expect_identical(axis_lines(panel(1)), axis_lines(plot_cloud(cloud, render = render)))
  expect_equal(sum(grid::grid.ls(facet, print = FALSE)$name == "cloud-color-guide"), 1)
  key <- grid::getGrob(force_cloud_grob(facet), "color-breaks")
  expect_identical(as.numeric(key$label), c(0, 10, 20))

  save_plot(plot_cloud(cloud, render = render), files[2])
  single <- png::readPNG(files[2])
  image <- png::readPNG(files[1])
  expect_gt(nrow(image), nrow(single))
  expect_gt(ncol(image), 2 * ncol(single))
  guide_pixels <- image[, (2 * ncol(single) + 1):ncol(image), 1:3]
  expect_true(any(guide_pixels[, , 2] > 0.9 & guide_pixels[, , 1] < 0.1))
})

test_that("a categorical guide uses the shared mapping and shows missing values", {
  cloud <- transform(small_cloud(), tree = c("pine", NA, "oak"), group = c(2, 2, 1))
  points <- point_style(color_by = "tree", palette = c("#C80019", "#003DD0"),
                        guide = color_guide())
  p <- plot_cloud(cloud, render = render_options(panel_px = 128, edl_strength = 0),
                  points = points,
                  facets = facet_by("group"))
  guide <- grid::getGrob(force_cloud_grob(p), "cloud-color-guide")
  expect_true(inherits(guide, "grob"))
  labels <- grid::grid.ls(guide, print = FALSE)$name
  key_grobs <- lapply(labels[grepl("^GRID.points", labels)], function(name) grid::getGrob(guide, name))
  expect_setequal(vapply(key_grobs, function(x) x$gp$col, ""), c("#C80019", "#003DD0", "#B3B3B3"))
  expect_setequal(raster_colors(cloud_raster(grid::getGrob(p, "facet-panel-2"))),
                  c("#000000", "#003DD0", "#B3B3B3"))
  expect_error(plot_cloud(transform(cloud, group = NA_integer_), facets = facet_by("group")),
               "non-missing")
})

test_that("forced view thinning uses the effective camera and point diameter", {
  cloud <- expand.grid(X = seq(-2, 2, length.out = 26), Y = seq(-2, 2, length.out = 26),
                       Z = c(0, 3, 5))
  view <- camera_view(azimuth = 125, elevation = 43, projection = "orthographic")
  preview <- thin_cloud_view(cloud, panel_px = 128, camera = view, bins = 40)
  draw <- function(view_thinning = "auto") {
    cloud_raster(plot_cloud(cloud, camera = view, points = point_style(size_px = 8),
                            render = render_options(panel_px = 128, view_thinning = view_thinning)))
  }
  preview$points <- point_style(size_px = 8, color_range = preview$points$color_range)
  expected <- cloud_raster(do.call(plot_cloud, preview))

  expect_lt(nrow(preview$data), nrow(cloud))
  expect_identical(draw(view_thinning = TRUE), expected)
  expect_identical(draw(), draw(view_thinning = FALSE))
  expect_false(identical(draw(), expected))
  expect_error(draw(view_thinning = "TRUE"), "`view_thinning` must be")
})

test_that("view thinning is independent per facet and keeps the full palette mapping", {
  cloud <- data.frame(X = c(0, 0, 0, 2, 2), Y = 0, Z = c(3, 3, 3, 5, 5),
                      tree = c("b", "a", "c", "b", "c"), group = c(1, 1, 2, 1, 2))
  result <- plot_cloud(cloud,
                       render = render_options(panel_px = 128, view_thinning = TRUE, edl_strength = 0),
                       points = point_style(color_by = "tree", palette = c("red", "green", "blue")),
                       facets = facet_by("group"))
  first <- grid::getGrob(result, "facet-panel-1")
  second <- grid::getGrob(result, "facet-panel-2")

  expect_setequal(raster_colors(cloud_raster(first)), c("#000000", "#00FF00"))
  expect_setequal(raster_colors(cloud_raster(second)), c("#000000", "#0000FF"))
})

test_that("color_guide separates break labels from ticks and supports custom styling and labels", {
  cloud <- transform(small_cloud(), value = c(0, 10, 20), tree = c("pine", "oak", "pine"))
  colors <- c("#FF0000", "#00FF00", "#0000FF")
  render <- render_options(panel_px = 128, edl_strength = 0)

  # Default vertical colorbar places tick_length + label_gap on the LEFT border (index 2), not right (index 4)
  p_def <- plot_cloud(
    cloud, render = render,
    points = point_style(color_by = "value", palette = colors,
                         guide = color_guide(title = "Value", breaks = c(0, 10, 20)))
  )
  guide_def <- grid::getGrob(force_cloud_grob(p_def), "cloud-color-guide")
  # Title cell has bottom padding (border[1]) and 0 top padding (border[3])
  title_cell <- guide_def$children[[1L]]
  expect_equal(as.numeric(title_cell$border), c(4, 0, 0, 0))

  # Inner bar frame's second child is the break-labels cell with left border = tick_length + label_gap = 7 pt
  bar_wrapper <- guide_def$children[[2L]]$children[[1L]]
  inner_bar <- bar_wrapper$children[[1L]]$children[[1L]]
  labels_cell <- inner_bar$children[[2L]]
  expect_equal(as.numeric(labels_cell$border), c(0, 7, 0, 0))

  # Custom bar dimensions, typography, tick_length = 0, label_gap, and paired character labels (filtered to limits)
  p_custom <- plot_cloud(
    cloud, render = render,
    points = point_style(
      color_by = "value", palette = colors,
      guide = color_guide(
        title = "Custom", breaks = c(-5, 0, 20, 30),
        labels = c("below", "Low", "High", "above"),
        bar_width = 18, bar_height = 140,
        text_size = 14, title_size = 16, text_color = "#123456",
        tick_length = 0, label_gap = 6
      )
    )
  )
  g_custom <- grid::getGrob(force_cloud_grob(p_custom), "cloud-color-guide")
  breaks_grob <- grid::getGrob(g_custom, "color-breaks")
  expect_identical(breaks_grob$label, c("Low", "High"))
  expect_identical(breaks_grob$gp$fontsize, 14)
  expect_identical(breaks_grob$gp$col, "#123456")
  expect_identical(g_custom$children[[1L]]$children[[1L]]$gp$fontsize, 16)
  expect_identical(g_custom$children[[1L]]$children[[1L]]$gp$col, "#123456")
  custom_bar <- g_custom$children[[2L]]$children[[1L]]$children[[1L]]$children[[1L]]
  expect_equal(as.numeric(custom_bar$children[[2L]]$border), c(0, 6, 0, 0))
  # tick_length = 0 leaves only raster + upper endpoint segment (2 children in bar gTree)
  expect_length(custom_bar$children[[1L]]$children[[1L]]$children, 2L)

  # Function formatter for continuous labels
  p_fn <- plot_cloud(
    cloud, render = render,
    points = point_style(
      color_by = "value", palette = colors,
      guide = color_guide(breaks = c(0, 20), labels = function(x) paste0(x, " m"))
    )
  )
  expect_identical(grid::getGrob(force_cloud_grob(p_fn), "color-breaks")$label, c("0 m", "20 m"))

  # Categorical named labels and custom text_color on key text
  p_cat <- plot_cloud(
    cloud, render = render,
    points = point_style(
      color_by = "tree", palette = c("#C80019", "#003DD0"),
      guide = color_guide(title = "Tree", labels = c(pine = "Pine"), text_color = "#224466")
    )
  )
  g_cat <- grid::getGrob(force_cloud_grob(p_cat), "cloud-color-guide")
  collect_texts <- function(g) {
    if (inherits(g, "text")) return(list(g))
    unlist(lapply(g$children, collect_texts), recursive = FALSE)
  }
  cat_texts <- collect_texts(g_cat)
  expect_true(all(c("Tree", "oak", "Pine") %in% vapply(cat_texts, `[[`, "", "label")))
  expect_true(all(vapply(cat_texts, function(t) identical(t$gp$col, "#224466"), logical(1))))

  # Validation checks
  expect_error(color_guide(position = "center"), "should be one of")
  expect_error(color_guide(direction = "diagonal"), "should be one of")
  expect_error(color_guide(breaks = c(0, 10), labels = "only one"), "same length")
  expect_error(color_guide(labels = 123), "character vector, a function, or NULL")
  expect_error(color_guide(tick_length = -1), "tick_length")
  expect_error(color_guide(label_gap = -1), "label_gap")
  expect_error(
    plot_cloud(cloud, render = render,
               points = point_style(color_by = "value", guide = color_guide(labels = c("a", "b")))),
    "require explicit `breaks`"
  )
})

test_that("color_guide position and direction lay out and export cleanly on all four sides", {
  cloud <- transform(small_cloud(), value = c(0, 10, 20))
  colors <- c("#FF0000", "#00FF00", "#0000FF")
  render <- render_options(panel_px = 128, edl_strength = 0)
  files <- tempfile(c("plain-", "left-", "bottom-", "top-"), fileext = ".png")
  on.exit(unlink(files))

  plain <- plot_cloud(cloud, render = render, points = point_style(color_by = "value", palette = colors))
  save_plot(plain, files[1])
  img_plain <- png::readPNG(files[1])

  make_pos <- function(pos, file, direction = "auto") {
    p <- plot_cloud(
      cloud, render = render,
      points = point_style(
        color_by = "value", palette = colors,
        guide = color_guide(title = "Val", breaks = c(0, 10, 20),
                            position = pos, direction = direction)
      )
    )
    save_plot(p, file)
    list(plot = p, img = png::readPNG(file))
  }

  left <- make_pos("left", files[2])
  bottom <- make_pos("bottom", files[3])
  top <- make_pos("top", files[4])

  # Left increases width; bottom and top increase height
  expect_gt(ncol(left$img), ncol(img_plain))
  expect_gt(nrow(bottom$img), nrow(img_plain))
  expect_gt(nrow(top$img), nrow(img_plain))

  # Direction auto: vertical for left (ncol == 1), horizontal for bottom/top (nrow == 1)
  bar_dim <- function(p) dim(grid::getGrob(force_cloud_grob(p), "color-bar")$raster)
  expect_equal(bar_dim(left$plot)[2L], 1L)
  expect_equal(bar_dim(bottom$plot)[1L], 1L)
  expect_equal(bar_dim(top$plot)[1L], 1L)

  # Green middle of the colour bar appears in the expected margin region
  has_green <- function(slice) any(slice[, , 2] > 0.9 & slice[, , 1] < 0.1 & slice[, , 3] < 0.1)
  left_margin <- ncol(left$img) - ncol(img_plain)
  bottom_margin <- nrow(bottom$img) - nrow(img_plain)
  top_margin <- nrow(top$img) - nrow(img_plain)
  expect_true(has_green(left$img[, seq_len(left_margin), 1:3]))
  expect_true(has_green(bottom$img[(nrow(img_plain) + 1L):nrow(bottom$img), , 1:3]))
  expect_true(has_green(top$img[seq_len(top_margin), , 1:3]))
})
