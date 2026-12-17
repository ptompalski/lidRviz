small_cloud <- function() {
  data.frame(X = 700000 + c(-2, 0, 2), Y = 5200000 + c(-1, 1, 0), Z = c(-0.25, 1, 4))
}

cloud_raster <- function(plot) {
  plot$children[["cloud-panel"]]$children[["point-cloud"]]$raster
}

raster_colors <- function(raster) {
  unique(substr(as.vector(raster), 1L, 7L))
}

test_that("invalid data and inconsistent framing are rejected before rendering", {
  cloud <- small_cloud()
  expect_error(plot_cloud(cloud["Z"]), "X, Y, and Z")
  expect_error(plot_cloud(cloud[FALSE, ]), "no points")
  expect_error(plot_cloud(transform(cloud, Z = Inf)), "finite numeric")
  expect_error(plot_cloud(cloud, plot_width = 2), "exceeds the square plot frame")
  expect_error(plot_cloud(cloud, zlim = c(0, 4)), "must contain all Z values")
  expect_error(plot_cloud(cloud, height_range = c(4, 4)), "increasing finite numeric pair")
  expect_error(plot_cloud(cloud, file = tempfile(fileext = ".jpg")), "PNG path")
})

test_that("PNG export is square and preserves the caller's graphics devices", {
  file <- tempfile(fileext = ".png")
  on.exit(unlink(file))
  devices <- grDevices::dev.list()
  p <- plot_cloud(small_cloud(), file = file, resolution = 128)
  expect_s3_class(p, "grob")
  expect_identical(grDevices::dev.list(), devices)
  img <- png::readPNG(file)
  expect_equal(dim(img)[1:2], c(128, 128))
  expect_equal(img[1, 1, 1:3], rep(1, 3))
  expect_true(any(img[, , 1] < 0.5))
})

test_that("numeric axis ticks are the only text in the plot", {
  labels <- function(grob) {
    if (inherits(grob, "text")) return(as.character(grob$label))
    unlist(lapply(grob$children, labels), use.names = FALSE)
  }
  p <- plot_cloud(small_cloud(), resolution = 128)
  expect_gt(length(labels(p)), 0L)
  expect_match(labels(p), "^-?[0-9]+(\\.[0-9]+)?$", all = TRUE)
  expect_false("height-legend" %in% grid::grid.ls(p, print = FALSE)$name)
})

test_that("shared frame and colour limits apply across different clouds", {
  draw <- function(cloud) {
    plot_cloud(cloud, center = c(700000, 5200000), plot_width = 10,
               zlim = c(-0.5, 6), height_range = c(0, 2),
               palette = c("#7700FF", "#00F0BF"), resolution = 128, edl_strength = 0)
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
    cloud_raster(plot_cloud(cloud, ..., palette = palette, resolution = 128, edl_strength = 0))
  }
  attribute <- raster(color_by = "Intensity", color_range = c(10, 70))
  height <- raster()
  expect_identical(attribute == "#00000000", height == "#00000000")
  expect_setequal(raster_colors(attribute), c("#FF0000", "#0000FF", "#B3B3B3", "#000000"))
  expect_identical(raster(height_range = c(0, 2)), raster(color_range = c(0, 2)))
  expect_identical(
    raster(),
    cloud_raster(plot_cloud(cloud, palette = palette, color_by = "Z",
                            color_mode = "continuous", resolution = 128, edl_strength = 0))
  )

  cloud$Intensity <- rep(5, nrow(cloud))
  expect_setequal(raster_colors(raster(color_by = "Intensity")), c("#00FF00", "#000000"))
})

test_that("named palettes keep category colours stable across subsets", {
  cloud <- transform(small_cloud(), tree = c(100L, 2L, NA_integer_))
  palette <- c("100" = "#FF0000", "2" = "#0000FF")
  raster <- function(data, ...) {
    cloud_raster(plot_cloud(data, ..., color_by = "tree", palette = palette,
                            center = c(700000, 5200000), plot_width = 10, zlim = c(-0.5, 6),
                            resolution = 128, edl_strength = 0))
  }
  full <- raster(cloud, color_mode = "categorical")
  expect_setequal(raster_colors(full), c("#FF0000", "#0000FF", "#B3B3B3", "#000000"))
  second_tree <- raster(cloud[2, ], color_mode = "categorical")
  expect_true(any(second_tree == "#0000FFFF"))
  expect_identical(second_tree == "#0000FFFF", full == "#0000FFFF")
  expect_identical(raster(transform(cloud, tree = factor(tree))), full)

  grey <- cloud_raster(plot_cloud(transform(cloud, tree = rep(NA_character_, nrow(cloud))),
                                  color_by = "tree", resolution = 128, edl_strength = 0))
  expect_setequal(raster_colors(grey), c("#000000", "#B3B3B3"))
})

test_that("invalid attribute colour mappings fail before rendering", {
  cloud <- transform(small_cloud(), tree = c("oak", "pine", "oak"))
  expect_error(plot_cloud(cloud, color_by = "absent"), "must match one column")
  expect_error(plot_cloud(cloud, color_by = "tree", color_mode = "continuous"), "requires a numeric")
  expect_error(plot_cloud(cloud, color_by = "tree", color_range = c(0, 1)), "only used for continuous")
  expect_error(plot_cloud(cloud, color_by = "tree", height_range = c(0, 1)), "only used.*by Z")
  expect_error(plot_cloud(cloud, height_range = c(0, 1), color_range = c(0, 1)), "only one")
  expect_error(plot_cloud(cloud, color_by = "tree", palette = c(oak = "red")), "category 'pine'")
  expect_error(plot_cloud(cloud, color_by = "tree", palette = "red"), "per observed category")
  expect_error(plot_cloud(cloud, color_by = "tree", palette = c("red", "#0000FF80")), "must be opaque")
})

test_that("LAS inputs use the same rendering path as data frames with attributes", {
  old <- options(rgl.useNULL = TRUE)
  on.exit(options(old))
  skip_if_not_installed("lidR")
  cloud <- small_cloud()
  las <- suppressMessages(lidR::LAS(cloud))
  devices <- grDevices::dev.list()
  raster <- function(x, ...) {
    cloud_raster(plot_cloud(x, ..., resolution = 128))
  }
  expect_identical(raster(las), raster(cloud))
  cloud$tree_id <- c(5L, 1L, 1L)
  las <- lidR::add_lasattribute(las, cloud$tree_id, "tree_id", "Tree ID")
  tree_raster <- function(x) raster(x, color_by = "tree_id", color_mode = "categorical")
  expect_identical(tree_raster(las), tree_raster(cloud))
  expect_identical(grDevices::dev.list(), devices)
})
