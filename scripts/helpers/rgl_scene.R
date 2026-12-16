open_rgl_cloud <- function(points, colors, settings, camera, box = FALSE,
                           size = settings$point_px, radius = NULL, fov = 0) {
  n <- settings$resolution
  id <- rgl::open3d(windowRect = c(0, 0, n, n), antialias = 0, useFreeType = FALSE)
  rgl::bg3d(color = settings$background)
  half <- settings$plot_width / 2
  corners <- as.matrix(expand.grid(x = c(-half, half), y = settings$zlim - mean(settings$zlim),
                                   z = c(-half, half)))
  edges <- c(1, 2, 1, 3, 1, 5, 2, 4, 2, 6, 3, 4, 3, 7, 4, 8, 5, 6, 5, 7, 6, 8, 7, 8)
  # Invisible box edges still fix the center and bounds for every sample.
  rgl::segments3d(corners[edges, ], col = "#526171", alpha = as.integer(box), lwd = 1)
  rgl::par3d(ignoreExtent = TRUE)
  if (is.null(radius)) {
    rgl::points3d(points, col = colors, size = size, lit = FALSE,
                  point_antialias = settings$is_plot, tag = "points3d")
  } else {
    rgl::spheres3d(points, color = colors, radius = radius)
  }
  rgl::view3d(userMatrix = camera$view, fov = fov, zoom = 1, scale = c(1, 1, 1))
  if (fov == 0) {
    zoom <- rgl::par3d("projMatrix")[1, 1] * camera$ortho[1] / 2
    rgl::par3d(zoom = zoom)
  }
  id
}

add_rayshader_surface <- function(texture, y) {
  # rayshader 0.41.2 expects a tagged surface even when all data are points.
  png::writePNG(array(1, c(2, 2, 3)), texture)
  rgl::surface3d(x = c(-0.02, 0.02), y = matrix(y, 2, 2), z = c(-0.02, 0.02),
                 tag = "surface", texture = texture, col = "white", lit = FALSE)
}
