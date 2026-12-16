source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
settings <- experiment_settings()
cloud <- load_cloud(settings)
camera <- cloud_camera(settings)
points <- render_points(cloud, settings)
if (nrow(points) > 20000L) {
  stop("This rayvertex experiment is capped at 20,000 point proxies.")
}

point_mesh <- function(colors) {
  offsets <- rbind(diag(3), -diag(3))
  faces <- matrix(c(0, 1, 2, 0, 5, 1, 0, 2, 4, 0, 4, 5,
                    3, 2, 1, 3, 1, 5, 3, 4, 2, 3, 5, 4), ncol = 3, byrow = TRUE)
  groups <- split(seq_len(nrow(points)), rep_len(colors, nrow(points)))
  meshes <- lapply(names(groups), function(color) {
    ids <- groups[[color]]
    n <- length(ids)
    # One low-poly octahedron per return, with zero-based mesh indices.
    vertices <- points[rep(ids, each = 6), , drop = FALSE] +
      camera$radius * offsets[rep(seq_len(6), n), ]
    indices <- faces[rep(seq_len(8), n), ] + rep(6L * (seq_len(n) - 1L), each = 8L)
    rayvertex::construct_mesh(vertices, indices,
                              material = rayvertex::material_list(type = "color", diffuse = color))
  })
  rayvertex::scene_from_list(meshes)
}

render <- function(name, mesh, ssao = FALSE) {
  file <- output_path(settings, "rayvertex", paste0(name, ".png"))
  n <- settings$resolution
  set.seed(settings$seed)
  rayvertex::rasterize_scene(
    mesh, filename = file, width = n, height = n, fov = 0,
    fsaa = if (settings$is_plot && n <= 1200L) 2 else 1, plot = FALSE,
    lookfrom = camera$lookfrom, lookat = c(0, 0, 0), ortho_dimensions = camera$ortho,
    far_plane = 4 * max(camera$ortho), background = settings$background,
    shadow_map = FALSE, ssao = ssao, ssao_intensity = 3, ssao_radius = 1,
    parallel = settings$threads > 1
  )
  check_image(file, n)
  message("Saved ", file)
}

height <- point_mesh(height_colors(cloud$las@data$Z, settings))
uniform <- point_mesh(settings$uniform)
render("height", height)
render("uniform", uniform)
render("uniform-ssao", uniform, ssao = TRUE)
if (settings$is_plot) render("height-ssao", height, ssao = TRUE)
