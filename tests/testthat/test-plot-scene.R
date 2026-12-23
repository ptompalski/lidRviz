flat_surface_df <- function(z_val = 5, half = 4) {
  xy <- seq(-half, half, by = 1)
  grid <- expand.grid(X = xy, Y = xy)
  grid$Z <- z_val
  grid
}

scene_raster <- function(plot) {
  plot$children[["cloud-panel"]]$children[["point-cloud"]]$raster
}

extract_text_labels <- function(grob) {
  if (inherits(grob, "text")) return(as.character(grob$label))
  if (inherits(grob, "gTree")) {
    return(unlist(lapply(grob$children, extract_text_labels), use.names = FALSE))
  }
  character()
}

test_that("lidRviz scene construction, validation, and set_* merging work as expected", {
  expect_error(render_scene(lidRviz()), "no layers")
  expect_error(render_scene(list()), "created with `lidRviz\\(\\)`")
  expect_error(add_cloud(list(), data.frame(X = 0, Y = 0, Z = 0)), "created with `lidRviz\\(\\)`")
  expect_error(point_style(alpha = 0), "in \\(0, 1\\]")
  expect_error(point_style(alpha = 1.5), "in \\(0, 1\\]")
  expect_error(surface_style(alpha = -0.2), "in \\(0, 1\\]")
  expect_error(point_style(color = c("red", "blue")), "single opaque")
  expect_error(point_style(color = "red", color_by = "Z"), "not both")
  expect_error(point_style(color = "red", guide = color_guide()), "cannot be used with constant `color`")
  expect_error(surface_style(color = "blue", palette = c("red", "blue")), "not both")
  expect_error(plot_frame(z_scale = 0), "z_scale")

  # set_* verbs merge incrementally and validate combinations
  s <- lidRviz() |>
    set_camera(azimuth = 130, fov = 35) |>
    set_camera(elevation = 40)
  expect_equal(s$camera$azimuth, 130)
  expect_equal(s$camera$elevation, 40)
  expect_equal(s$camera$fov, 35)

  # Switching to orthographic drops prior fov cleanly; setting fov on ortho errors
  s_ortho <- s |> set_camera(projection = "orthographic")
  expect_identical(s_ortho$camera$projection, "orthographic")
  expect_null(s_ortho$camera$fov)
  expect_error(s_ortho |> set_camera(fov = 30), "only used for perspective")

  s_axes <- lidRviz() |>
    set_axes(z_label = "Height (m)", show_grid = FALSE) |>
    set_axes(x_label = "X (m)")
  expect_identical(s_axes$axes$z_label, "Height (m)")
  expect_identical(s_axes$axes$x_label, "X (m)")
  expect_false(s_axes$axes$show_grid)

  s_render <- lidRviz() |>
    set_render(panel_px = 200) |>
    set_render(edl_strength = 0)
  expect_equal(s_render$render$panel_px, 200)
  expect_equal(s_render$render$edl_strength, 0)

  s_frame <- lidRviz() |>
    set_frame(zlim = c(0, 20)) |>
    set_frame(z_scale = 1.5)
  expect_equal(s_frame$frame$zlim, c(0, 20))
  expect_equal(s_frame$frame$z_scale, 1.5)

  s_fac <- lidRviz() |>
    set_facets("grp", ncol = 2) |>
    set_facets(ncol = 3)
  expect_identical(s_fac$facets$by, "grp")
  expect_equal(s_fac$facets$ncol, 3)
  expect_null((s_fac |> set_facets())$facets)
  expect_error(lidRviz() |> set_facets(ncol = 2), "Supply `by`")

  # Inline style args override reusable style cleanly (including color <-> color_by)
  pts <- data.frame(X = c(-1, 1), Y = c(-1, 1), Z = c(1, 5), Intensity = c(10, 50))
  base_style <- point_style(size_px = 3, color_by = "Intensity", guide = color_guide("Int"))
  s_const <- lidRviz() |> add_cloud(pts, style = base_style, color = "#FF0000")
  expect_equal(s_const$layers[[1L]]$options$point_px, 3)
  expect_identical(s_const$layers[[1L]]$options$color, "#FF0000")
  expect_null(s_const$layers[[1L]]$options$guide)

  const_style <- point_style(color = "#FF0000", alpha = 0.7)
  s_attr <- lidRviz() |> add_cloud(pts, style = const_style, color_by = "Intensity")
  expect_null(s_attr$layers[[1L]]$options$color)
  expect_identical(s_attr$layers[[1L]]$options$color_by, "Intensity")
  expect_equal(s_attr$layers[[1L]]$options$alpha, 0.7)
})

test_that("3D depth compositing gives exact occlusion in perspective and orthographic views", {
  surf <- flat_surface_df(z_val = 5, half = 10)
  below <- data.frame(X = 0, Y = 0, Z = 1)
  above <- data.frame(X = 0, Y = 0, Z = 9)
  frame <- plot_frame(center = c(0, 0), plot_width = 22, zlim = c(0, 10))

  for (proj in c("perspective", "orthographic")) {
    p_below <- lidRviz() |>
      add_surface(surf, color = "#0000FF", shading = "none") |>
      add_cloud(below, color = "#FF0000", size_px = 8) |>
      set_camera(projection = proj) |>
      set_frame(frame) |>
      set_render(panel_px = 128, edl_strength = 0) |>
      render_scene()

    rgba_below <- grDevices::col2rgb(as.vector(scene_raster(p_below)), alpha = TRUE)
    # Point at Z = 1 sits behind the opaque blue surface at Z = 5 -> no strong red pixels
    expect_false(any(rgba_below[1L, ] > 100L & rgba_below[4L, ] > 50L))
    expect_true(any(rgba_below[3L, ] > 200L & rgba_below[4L, ] > 200L))

    p_above <- lidRviz() |>
      add_surface(surf, color = "#0000FF", shading = "none") |>
      add_cloud(above, color = "#FF0000", size_px = 8) |>
      set_camera(projection = proj) |>
      set_frame(frame) |>
      set_render(panel_px = 128, edl_strength = 0) |>
      render_scene()

    rgba_above <- grDevices::col2rgb(as.vector(scene_raster(p_above)), alpha = TRUE)
    # Point at Z = 9 is in front of the blue surface -> pure red disk pixels visible
    expect_true(any(rgba_above[1L, ] > 220L & rgba_above[3L, ] < 30L & rgba_above[4L, ] > 200L))
  }
})

test_that("translucent surfaces blend over points behind them and are occluded by points in front", {
  surf <- flat_surface_df(z_val = 5, half = 10)
  pts <- data.frame(
    X = c(0, 0),
    Y = c(0, 0),
    Z = c(1, 9),
    cls = c("under", "over")
  )
  frame <- plot_frame(center = c(0, 0), plot_width = 22, zlim = c(0, 10))

  p <- lidRviz() |>
    add_cloud(pts, color_by = "cls", color_mode = "categorical",
              palette = c(under = "#FF0000", over = "#00FF00"), size_px = 8) |>
    add_surface(surf, color = "#0000FF", shading = "none", alpha = 0.5) |>
    set_frame(frame) |>
    set_render(panel_px = 128, edl_strength = 0) |>
    render_scene()

  rgba <- grDevices::col2rgb(as.vector(scene_raster(p)), alpha = TRUE)
  # Translucent blue (0.5) over opaque red -> blended purple (~128, 0, ~128, 255)
  blended <- rgba[1L, ] > 90L & rgba[1L, ] < 170L &
    rgba[3L, ] > 90L & rgba[3L, ] < 170L &
    rgba[2L, ] < 20L & rgba[4L, ] > 230L
  expect_true(any(blended))

  # Opaque green point in front of translucent blue -> pure green (0, ~255, 0, 255)
  front_green <- rgba[2L, ] > 220L & rgba[1L, ] < 20L & rgba[3L, ] < 20L & rgba[4L, ] > 230L
  expect_true(any(front_green))

  # Translucent blue alone over empty background has ~50% alpha
  surface_only <- rgba[3L, ] > 220L & rgba[1L, ] < 20L & rgba[2L, ] < 20L &
    rgba[4L, ] > 100L & rgba[4L, ] < 155L
  expect_true(any(surface_only))

  # Single-layer translucent surface also keeps ~50% alpha
  p_single <- lidRviz() |>
    add_surface(surf, color = "#0000FF", shading = "none", alpha = 0.5) |>
    set_frame(frame) |>
    set_render(panel_px = 128, edl_strength = 0) |>
    render_scene()
  rgba_s <- grDevices::col2rgb(as.vector(scene_raster(p_single)), alpha = TRUE)
  expect_true(any(rgba_s[3L, ] > 220L & rgba_s[4L, ] > 100L & rgba_s[4L, ] < 155L))
})

test_that("three-layer scenes, chaining from plot_cloud/plot_surface, and stacked guides work", {
  dem <- flat_surface_df(z_val = 0, half = 4)
  chm <- flat_surface_df(z_val = 12, half = 4)
  chm$Z <- 12 + 0.1 * chm$X
  cloud <- data.frame(
    X = c(-2, 0, 2, -1, 1),
    Y = c(-2, 0, 2, 1, -1),
    Z = c(2, 6, 9, 4, 15)
  )

  scene <- lidRviz() |>
    add_surface(dem, color = "#C2B280", sides = TRUE) |>
    add_cloud(cloud, size_px = 5, guide = color_guide(title = "Point Z")) |>
    add_surface(chm, alpha = 0.4, guide = color_guide(title = "CHM Z")) |>
    set_render(panel_px = 128)

  fig <- render_scene(scene)
  expect_s3_class(fig, "lidRviz_plot")
  expect_s3_class(fig, "grob")
  expect_identical(render_scene(fig), fig)

  # Both guide titles appear in the stacked legend
  labels <- extract_text_labels(fig)
  expect_true("Point Z" %in% labels)
  expect_true("CHM Z" %in% labels)

  # Chaining from plot_cloud() works seamlessly
  chained <- plot_cloud(cloud, render = render_options(panel_px = 128)) |>
    add_surface(chm, color = "#6BAED6", alpha = 0.4)
  expect_s3_class(chained, "lidRviz_scene")
  expect_length(chained$layers, 2L)
  expect_s3_class(render_scene(chained), "lidRviz_plot")

  # Auto-export works directly on a lazy lidRviz_scene
  out <- tempfile(fileext = ".png")
  on.exit(unlink(out))
  save_plot(scene, out)
  img <- png::readPNG(out)
  expect_true(all(dim(img)[1:2] > 0))
})

test_that("shared z_scale scales both clouds and surfaces and handles legacy fallback", {
  surf <- flat_surface_df(z_val = 2, half = 4)
  cloud <- data.frame(X = c(-2, 0, 2), Y = c(-2, 0, 2), Z = c(0, 5, 10))

  p1 <- lidRviz() |>
    add_surface(surf, color = "#888888", shading = "none") |>
    add_cloud(cloud, color = "#FF0000", size_px = 5) |>
    set_frame(z_scale = 1) |>
    set_render(panel_px = 128, view_thinning = TRUE, edl_strength = 0) |>
    render_scene()

  p2 <- lidRviz() |>
    add_surface(surf, color = "#888888", shading = "none") |>
    add_cloud(cloud, color = "#FF0000", size_px = 5) |>
    set_frame(z_scale = 2.5) |>
    set_render(panel_px = 128, view_thinning = TRUE, edl_strength = 0) |>
    render_scene()

  expect_false(identical(dim(scene_raster(p1)), dim(scene_raster(p2))) &&
                 identical(as.vector(scene_raster(p1)), as.vector(scene_raster(p2))))

  # Conflicting legacy surface_style(z_scale = ...) errors unless frame z_scale is set
  conflict <- lidRviz() |>
    add_surface(surf, style = surface_style(z_scale = 1.5)) |>
    add_surface(surf, style = surface_style(z_scale = 2.0)) |>
    set_render(panel_px = 128)
  expect_error(render_scene(conflict), "Conflicting `z_scale`")
  expect_s3_class(render_scene(conflict |> set_frame(z_scale = 1.5)), "lidRviz_plot")
})

test_that("mixed-layer faceting repeats non-faceted surfaces across panels", {
  cloud <- data.frame(
    X = c(-2, 0, 2, -2, 0, 2),
    Y = c(-2, 0, 2, 2, 0, -2),
    Z = c(2, 4, 6, 3, 5, 7),
    grp = c("A", "A", "A", "B", "B", "B")
  )
  dem <- matrix(0, nrow = 5, ncol = 5)

  fig <- lidRviz() |>
    add_surface(dem, color = "#CCCCCC", shading = "none") |>
    add_cloud(cloud, size_px = 5) |>
    set_facets("grp", ncol = 2) |>
    set_render(panel_px = 128, edl_strength = 0) |>
    render_scene()

  labels <- extract_text_labels(fig)
  expect_true(all(c("A", "B") %in% labels))

  # Faceting by an attribute absent from all layers errors
  bad <- lidRviz() |>
    add_surface(dem) |>
    add_cloud(cloud) |>
    set_facets("nonexistent") |>
    set_render(panel_px = 128)
  expect_error(render_scene(bad), "did not match any layer")
})

test_that("TIN surfaces and shadowed base planes compose with point clouds in scenes", {
  pts <- expand.grid(X = seq(-4, 4, by = 2), Y = seq(-4, 4, by = 2))
  pts$Z <- 8 + 4 * exp(-(pts$X^2 + pts$Y^2) / 10)
  tin <- surface_tin(pts)
  cloud <- data.frame(
    X = c(-3, -1, 0, 1, 3),
    Y = c(-2, 1, 0, -1, 2),
    Z = c(1, 5, 13, 4, 2)
  )
  frame <- plot_frame(zlim = c(0, 15))

  p_no_base <- lidRviz(frame = frame, render = render_options(panel_px = 128, edl_strength = 6)) |>
    add_cloud(cloud, size_px = 5) |>
    add_surface(tin, color = "#F4F5F7", flat = TRUE, shading = "matte", alpha = 0.7) |>
    render_scene()

  p_with_base <- lidRviz(frame = frame, render = render_options(panel_px = 128, edl_strength = 6)) |>
    add_cloud(cloud, size_px = 5) |>
    add_surface(tin, color = "#F4F5F7", flat = TRUE, shading = "matte",
                alpha = 0.7, base_plane = TRUE) |>
    render_scene()

  expect_s3_class(p_no_base, "lidRviz_plot")
  expect_s3_class(p_with_base, "lidRviz_plot")
  a_no <- grDevices::col2rgb(as.vector(scene_raster(p_no_base)), alpha = TRUE)[4L, ]
  a_with <- grDevices::col2rgb(as.vector(scene_raster(p_with_base)), alpha = TRUE)[4L, ]
  expect_gt(sum(a_with > 0L), sum(a_no > 0L))
})

test_that("pipe order is flexible for multi-layer SpatRaster faceting", {
  skip_if_not_installed("terra")
  r1 <- terra::rast(matrix(1:9, 3, 3), extent = c(-2, 2, -2, 2))
  r2 <- terra::rast(matrix(10:18, 3, 3), extent = c(-2, 2, -2, 2))
  stack <- c(r1, r2)
  names(stack) <- c("Before", "After")
  pts <- data.frame(X = c(-1, 0, 1), Y = c(-1, 0, 1), Z = c(5, 10, 15))

  # set_facets("layer") called AFTER add_surface(stack) works
  fig <- lidRviz() |>
    add_surface(stack, alpha = 0.6) |>
    add_cloud(pts, color = "#FF0000") |>
    set_facets("layer", ncol = 2) |>
    set_render(panel_px = 128) |>
    render_scene()

  labels <- extract_text_labels(fig)
  expect_true(all(c("Before", "After") %in% labels))
})

test_that("lidRviz_scene prints lazily and works with grid::grid.draw", {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grid::grid.rect(name = "existing-rect")

  scene <- lidRviz() |>
    add_cloud(data.frame(X = c(-1, 0, 1), Y = c(-1, 0, 1), Z = c(0, 2, 4))) |>
    set_render(panel_px = 128)

  expect_s3_class(scene, "lidRviz_scene")
  expect_s3_class(grid::grid.get("existing-rect"), "rect")

  # grid.draw draws in current viewport without clearing
  grid::grid.draw(scene)
  expect_s3_class(grid::grid.get("lidRviz-cloud"), "grob")
  expect_s3_class(grid::grid.get("existing-rect"), "rect")

  # print draws on a fresh page
  print(scene)
  expect_s3_class(grid::grid.get("lidRviz-cloud"), "grob")
  expect_null(grid::grid.get("existing-rect"))
})

test_that("multi-layer scenes support guides on multiple sides and horizontal bottom stacking", {
  surf <- flat_surface_df(z_val = 2, half = 4)
  surf$Z <- surf$X + 5
  cloud <- data.frame(X = c(-2, 0, 2), Y = c(-2, 0, 2), Z = c(0, 5, 10))
  files <- tempfile(c("split-", "both-bottom-"), fileext = ".png")
  on.exit(unlink(files))

  p_split <- lidRviz() |>
    add_cloud(cloud, size_px = 5, guide = color_guide(title = "Point Z", position = "right")) |>
    add_surface(surf, alpha = 0.5, guide = color_guide(title = "Surf Z", position = "bottom")) |>
    set_render(panel_px = 128, edl_strength = 0) |>
    render_scene()

  labels_split <- extract_text_labels(p_split)
  expect_true(all(c("Point Z", "Surf Z") %in% labels_split))
  save_plot(p_split, files[1])
  expect_true(all(dim(png::readPNG(files[1]))[1:2] > 0))

  p_bottom <- lidRviz() |>
    add_cloud(cloud, size_px = 5, guide = color_guide(title = "Point Z", position = "bottom")) |>
    add_surface(surf, alpha = 0.5, guide = color_guide(title = "Surf Z", position = "bottom")) |>
    set_render(panel_px = 128, edl_strength = 0) |>
    render_scene()

  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  stacked_bottom <- grid::getGrob(grid::grid.force(p_bottom), "cloud-color-guides")
  expect_true(inherits(stacked_bottom, "grob"))
  # Horizontal stacking gives left padding (border[2]) to the second guide
  expect_equal(as.numeric(stacked_bottom$children[[2L]]$border), c(0, 18, 0, 0))
  save_plot(p_bottom, files[2])
  expect_true(all(dim(png::readPNG(files[2]))[1:2] > 0))
})
