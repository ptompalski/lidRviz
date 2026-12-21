test_that("view thinning matches the nearest projected centres for both cameras", {
  cloud <- expand.grid(X = 700000L + -4:4, Y = 5200000L + -3:3, Z = c(-0.2, 1.7, 9.4))
  cloud$id <- seq_len(nrow(cloud))
  cloud <- rbind(cloud[c(1, 150), ], cloud)
  bins <- 13L

  for (projection in c("perspective", "orthographic")) {
    camera <- camera_view(azimuth = 125, elevation = 43, projection = projection,
                          fov = if (projection == "perspective") 35)
    result <- thin_lidar_view(cloud, camera = camera, bins = bins)
    settings <- cloud_frame_settings(cloud, NULL, NULL, NULL, NULL)
    geometry <- cloud_camera_frame(settings, camera)
    position <- local_cloud_points(cloud, settings$center, settings$zlim)
    uv <- geometry$frame$project(position)
    cells <- floor(uv[, 1] * bins) + bins * floor(uv[, 2] * bins)
    depth <- geometry$frame$distance - drop(position %*% geometry$camera$view[3, 1:3])
    front_first <- order(depth)
    expected <- sort(front_first[!duplicated(cells[front_first])])

    expect_identical(result$data, cloud[expected, ])
    expect_lt(nrow(result$data), nrow(cloud))
    expect_identical(result$camera, camera)
  }
})

test_that("thinned plot arguments preserve the original frame and default height colours", {
  cloud <- data.frame(X = c(-5, 5, 5), Y = c(3, 3, 3), Z = c(0, 20, 20),
                      id = c("back", "front", "later tie"))
  preview <- thin_lidar_view(cloud, resolution = 128, bins = 1)

  expect_identical(preview$data, cloud[2, ])
  expect_s3_class(preview$frame, "plot_frame")
  expect_equal(preview$frame$center, c(0, 3))
  expect_equal(preview$frame$plot_width, 11)
  expect_equal(preview$frame$zlim, c(-1, 21))
  shifted <- thin_lidar_view(cloud, frame = plot_frame(center = c(1, 3)),
                             resolution = 128, bins = 1)
  expect_equal(shifted$frame$center, c(1, 3))
  expect_equal(shifted$frame$plot_width, 13.2)
  full <- plot_lidar(cloud[c(1, 2), ], render = render_options(resolution = 128),
                     points = point_style(guide = color_guide()))
  preview$points <- point_style(color_range = preview$points$color_range,
                                guide = color_guide())
  thinned <- do.call(plot_lidar, preview)
  expect_s3_class(thinned, "lidRviz_plot")
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  breaks <- function(plot) grid::getGrob(grid::grid.force(plot), "color-breaks")$label
  expect_length(breaks(thinned), 5L)
  expect_identical(breaks(thinned), breaks(full))
})

test_that("view thinning keeps LAS attributes and updates the point count", {
  old <- options(rgl.useNULL = TRUE)
  on.exit(options(old))
  skip_if_not_installed("lidR")
  cloud <- data.frame(X = c(-5, 5), Y = c(3, 3), Z = c(0, 20),
                      Intensity = c(11L, 27L))
  las <- suppressMessages(lidR::LAS(cloud))
  preview <- thin_lidar_view(las, bins = 1)

  expect_s4_class(preview$data, "LAS")
  expect_equal(lidR::npoints(preview$data), 1)
  expect_equal(preview$data@data$Intensity, 27L)
  expect_equal(lidR::npoints(las), 2)
})

test_that("invalid inputs do not reach the native thinning pass", {
  cloud <- data.frame(X = c(-5, 5), Y = c(3L, 3L), Z = c(0, 20))
  expect_error(thin_lidar_view(cloud[-3]), "unique X, Y, and Z")
  expect_error(thin_lidar_view(transform(cloud, Y = c(3L, NA_integer_))), "finite numeric")
  expect_error(thin_lidar_view(transform(cloud, Z = c(0, Inf))), "finite numeric")
  expect_error(thin_lidar_view(cloud, bins = 1.5), "`bins` must be a whole number")
  expect_error(thin_lidar_view(cloud, frame = plot_frame(plot_width = 1)),
               "exceeds the square plot frame")
  expect_error(thin_lidar_view(cloud, frame = list(plot_width = 20)), "plot_frame")
})
