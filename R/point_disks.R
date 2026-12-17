rasterize_point_disks <- function(points, colors, radius, camera, frame, resolution, parallel) {
  if (length(colors) == 1L) colors <- rep(colors, nrow(points))
  if (length(colors) != nrow(points)) stop("Expected one color or one color per return.")
  edges <- 12L
  theta <- seq.int(0L, edges - 1L) * 2 * pi / edges
  offsets <- rbind(0, radius * cbind(cos(theta), sin(theta)) %*% frame$basis)
  faces <- cbind(0L, seq_len(edges), c(seq.int(2L, edges), 1L))
  groups <- split(seq_len(nrow(points)), colors)
  # Scale billboards to cancel perspective magnification of the point diameter.
  size_scale <- if (frame$fov > 0) frame$depth(points) / frame$distance
  meshes <- lapply(names(groups), function(color) {
    ids <- groups[[color]]
    count <- length(ids)
    disk_offsets <- offsets[rep(seq_len(edges + 1L), count), ]
    if (!is.null(size_scale)) disk_offsets <- disk_offsets * rep(size_scale[ids], each = edges + 1L)
    vertices <- points[rep(ids, each = edges + 1L), , drop = FALSE] + disk_offsets
    indices <- faces[rep(seq_len(edges), count), ] + rep((seq_len(count) - 1L) * (edges + 1L), each = edges)
    rayvertex::construct_mesh(vertices, indices,
                              material = rayvertex::material_list(type = "color", diffuse = color))
  })

  side <- frame$side
  near <- if (is.null(frame$near_plane)) min(0.1, side / 2) else frame$near_plane
  rayvertex::rasterize_scene(
    rayvertex::scene_from_list(meshes),
    width = 2L * resolution, height = 2L * resolution, fsaa = 1, debug = "all", plot = FALSE,
    transparent_background = TRUE, shadow_map = FALSE, fov = frame$fov,
    lookfrom = camera$view[3, 1:3] * frame$distance, lookat = c(0, 0, 0),
    ortho_dimensions = rep(side, 2), near_plane = near,
    far_plane = frame$distance + 2 * side, parallel = parallel
  )
}
