small_cloud <- function() {
  data.frame(X = 700000 + c(-2, 0, 2), Y = 5200000 + c(-1, 1, 0), Z = c(-0.25, 1, 4))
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

test_that("PNG export returns a grob and preserves the caller's graphics devices", {
  file <- tempfile(fileext = ".png")
  on.exit(unlink(file))
  devices <- grDevices::dev.list()
  p <- plot_cloud(small_cloud(), file = file, title = "Forest plot", resolution = 128)
  expect_s3_class(p, "grob")
  expect_identical(grDevices::dev.list(), devices)
  img <- png::readPNG(file)
  expect_equal(dim(img)[1:2], c(145, 128))
  expect_equal(img[1, 1, 1:3], rep(1, 3))
  expect_true(any(img[, , 1] < 0.5))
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
  legend <- function(p) p$children[["height-legend"]]$children[["height-labels"]]$label
  expect_identical(tick_x(a), tick_x(b))
  expect_equal(legend(a), legend(b))
  expect_equal(range(as.numeric(legend(a))), c(0, 2))
  raster <- panel(b)$children[["point-cloud"]]$raster
  expect_true(all(c("#7700FFFF", "#00F0BFFF", "#00000000") %in% raster))
})

test_that("LAS inputs use the same rendering path as XYZ data frames", {
  old <- options(rgl.useNULL = TRUE)
  on.exit(options(old))
  skip_if_not_installed("lidR")
  cloud <- small_cloud()
  las <- suppressMessages(lidR::LAS(cloud))
  devices <- grDevices::dev.list()
  raster <- function(x) {
    p <- plot_cloud(x, resolution = 128)
    p$children[["cloud-panel"]]$children[["point-cloud"]]$raster
  }
  expect_identical(raster(las), raster(cloud))
  expect_identical(grDevices::dev.list(), devices)
})
