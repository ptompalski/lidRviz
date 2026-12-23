small_dem_matrix <- function(offset = 450) {
  xy <- seq(-4, 4, by = 1)
  outer(xy, xy, function(y, x) offset + 3 * exp(-(x^2 + y^2) / 10) + 0.2 * x)
}

small_dem_df <- function(offset = 450) {
  x <- 700000 + seq(-4, 4, by = 2)
  y <- 5200000 + seq(-4, 4, by = 2)
  grid <- expand.grid(X = x, Y = y)
  dx <- grid$X - 700000
  dy <- grid$Y - 5200000
  grid$Z <- offset + 3 * exp(-(dx^2 + dy^2) / 12) + 0.2 * dx
  grid$slope <- sqrt(dx^2 + dy^2)
  grid$zone <- ifelse(dx < 0, "west", "east")
  grid
}

surface_raster_layer <- function(plot) {
  plot$children[["cloud-panel"]]$children[["point-cloud"]]$raster
}

test_that("invalid surface inputs, style options, and framing are rejected", {
  mat <- small_dem_matrix()
  expect_error(plot_surface(1:9), "SpatRaster, numeric matrix, regular-grid data frame")
  expect_error(plot_surface(matrix(1:3, nrow = 1)), "at least 2 rows and 2 columns")
  expect_error(plot_surface(matrix(letters[1:4], 2, 2)), "must be numeric")
  bad_inf <- mat; bad_inf[1, 1] <- Inf
  expect_error(plot_surface(bad_inf), "must not be infinite")
  expect_error(plot_surface(matrix(NA_real_, 3, 3)), "no valid triangles")
  # Checkerboard of NAs has no 2x2 block with >= 3 finite cells
  checker <- matrix(c(1, NA, NA, 1), 2, 2)
  expect_error(plot_surface(checker), "no valid triangles")

  df <- small_dem_df()
  expect_error(plot_surface(df[c("X", "Y")]), "unique X, Y, and Z")
  expect_error(plot_surface(rbind(df, df[1, ])), "duplicate \\(X, Y\\)")
  irregular <- data.frame(X = c(0, 1, 2.37, 0, 1, 2.37), Y = c(0, 0, 0, 1, 1, 1), Z = 1:6)
  expect_error(plot_surface(irregular), "regular X, Y grid")

  expect_error(plot_surface(mat, surface = list(sides = TRUE)), "surface_style")
  expect_error(plot_surface(mat, frame = plot_frame(plot_width = 2)), "exceeds the square plot frame")
  expect_error(plot_surface(mat, frame = plot_frame(zlim = c(451, 455))), "must contain all Z values")

  expect_error(surface_style(shading = "bogus"), "should be one of")
  expect_error(surface_style(shading_strength = -0.1), "from 0 to 3")
  expect_error(surface_style(shading_strength = 3.5), "from 0 to 3")
  expect_error(surface_style(light_azimuth = -1), "from 0 to 360")
  expect_error(surface_style(light_elevation = 95), "from 0 to 90")
  expect_error(surface_style(sides = "yes"), "TRUE or FALSE")
  expect_error(surface_style(side_color = c("#111111", "#222222")), "single colour")
  expect_error(surface_style(flat = "yes"), "TRUE or FALSE")
  expect_error(surface_style(base_plane = 1), "TRUE or FALSE")
  expect_error(surface_style(base_color = "not-a-color"), "invalid color")
  expect_error(surface_style(base_shadow = "yes"), "TRUE or FALSE")
  expect_error(surface_style(z_scale = 0), "z_scale")
  expect_error(surface_style(guide = TRUE), "color_guide")
})

test_that("matrix and data frame surfaces render, support NA masks, and export via save_plot", {
  render <- render_options(panel_px = 128)
  mat <- small_dem_matrix()
  # Mask corners (circular-style boundary with 3-corner quads)
  mat[1, 1] <- NA
  mat[1, ncol(mat)] <- NA
  mat[nrow(mat), 1] <- NA
  mat[nrow(mat), ncol(mat)] <- NA

  p_mat <- plot_surface(mat, surface = surface_style(guide = color_guide(title = "Elev")),
                        render = render)
  expect_s3_class(p_mat, "lidRviz_plot")
  expect_s3_class(p_mat, "grob")
  expect_false(is.null(attr(p_mat, "lidRviz_export")))

  # NA corners outside the surface must not create a spurious "(Missing)" legend key
  guide_grob <- p_mat$children[[3L]]$children[[1L]]
  guide_text <- unlist(lapply(guide_grob$children, function(g) if (inherits(g, "text")) g$label))
  expect_false(any(grepl("Missing", guide_text)))

  # Sparse data frame (dropped NA corner rows) reconstructs the regular grid cleanly
  df <- small_dem_df()
  df_sparse <- df[-1L, ]
  p_df <- plot_surface(df_sparse, render = render)
  expect_s3_class(p_df, "lidRviz_plot")

  out <- tempfile(fileext = ".png")
  on.exit(unlink(out))
  save_plot(p_mat, out)
  img <- png::readPNG(out)
  expect_true(all(dim(img)[1:2] > 0))
})

test_that("elevation colour scales keep natural DEM range and handle constant/custom/categorical attributes", {
  render <- render_options(panel_px = 128)
  df <- small_dem_df(offset = 450)

  # Unshaded 2-colour palette spans red..blue across actual [450..453] range, not clamped to 0
  p_auto <- plot_surface(
    df, render = render,
    surface = surface_style(shading = "none", palette = c("#FF0000", "#0000FF"))
  )
  rgb_auto <- grDevices::col2rgb(as.vector(surface_raster_layer(p_auto)), alpha = TRUE)
  occ <- rgb_auto[4L, ] > 200L
  expect_true(any(rgb_auto[1L, occ] > 200L & rgb_auto[3L, occ] < 50L))
  expect_true(any(rgb_auto[3L, occ] > 200L & rgb_auto[1L, occ] < 50L))

  # Constant surface uses middle palette colour cleanly
  flat <- matrix(450, 4, 4)
  p_flat <- plot_surface(flat, render = render,
                         surface = surface_style(shading = "none",
                                                 palette = c("#FF0000", "#00FF00", "#0000FF")))
  expect_s3_class(p_flat, "lidRviz_plot")

  # Categorical column + missing attribute value on valid cell
  df_cat <- df
  df_cat$zone[5L] <- NA
  p_cat <- plot_surface(
    df_cat, render = render,
    surface = surface_style(
      color_by = "zone", color_mode = "categorical",
      palette = c(west = "#D95F02", east = "#1B9E77"),
      shading = "none", guide = color_guide(title = "Zone")
    )
  )
  expect_s3_class(p_cat, "lidRviz_plot")

  # External matrix colour drape
  mat <- small_dem_matrix()
  drape <- matrix(seq_len(length(mat)), nrow(mat), ncol(mat))
  p_drape <- plot_surface(mat, render = render, surface = surface_style(color_by = drape))
  expect_s3_class(p_drape, "lidRviz_plot")
  expect_error(plot_surface(mat, render = render, surface = surface_style(color_by = matrix(1:4, 2, 2))),
               "same dimensions")
})

test_that("shading modes, light azimuth, side walls, and z_scale affect rendering as expected", {
  render <- render_options(panel_px = 128)
  mat <- small_dem_matrix(offset = 0)
  pal <- c("#440154", "#21908C", "#FDE725")

  p_none <- plot_surface(mat, render = render,
                         surface = surface_style(shading = "none", palette = pal))
  p_hill1 <- plot_surface(mat, render = render,
                          surface = surface_style(shading = "hillshade", light_azimuth = 225, palette = pal))
  p_hill2 <- plot_surface(mat, render = render,
                          surface = surface_style(shading = "hillshade", light_azimuth = 45, palette = pal))
  p_edl <- plot_surface(mat, render = render,
                        surface = surface_style(shading = "edl", palette = pal))
  p_comb <- plot_surface(mat, render = render,
                         surface = surface_style(shading = "combined", palette = pal))

  r_none <- as.vector(surface_raster_layer(p_none))
  r_hill1 <- as.vector(surface_raster_layer(p_hill1))
  r_hill2 <- as.vector(surface_raster_layer(p_hill2))
  r_edl <- as.vector(surface_raster_layer(p_edl))
  r_comb <- as.vector(surface_raster_layer(p_comb))

  expect_false(identical(r_none, r_hill1))
  expect_false(identical(r_hill1, r_hill2))
  expect_false(identical(r_none, r_edl))
  expect_false(identical(r_hill1, r_comb))

  # Side walls add additional occupied pixels below the surface
  p_sides <- plot_surface(
    mat, render = render,
    frame = plot_frame(zlim = c(-4, 5)),
    surface = surface_style(sides = TRUE, side_color = "#FF00FF", shading = "none")
  )
  p_nosides <- plot_surface(
    mat, render = render,
    frame = plot_frame(zlim = c(-4, 5)),
    surface = surface_style(sides = FALSE, shading = "none")
  )
  occ_sides <- sum(grDevices::col2rgb(as.vector(surface_raster_layer(p_sides)), alpha = TRUE)[4L, ] > 0L)
  occ_nosides <- sum(grDevices::col2rgb(as.vector(surface_raster_layer(p_nosides)), alpha = TRUE)[4L, ] > 0L)
  expect_gt(occ_sides, occ_nosides)

  # z_scale stretches vertical frame height while keeping Z tick labels in true metres
  p_z1 <- plot_surface(mat, render = render, surface = surface_style(z_scale = 1))
  p_z4 <- plot_surface(mat, render = render, surface = surface_style(z_scale = 4))
  fit1 <- attr(p_z1, "lidRviz_export")$panels[[1L]]$fit$size
  fit4 <- attr(p_z4, "lidRviz_export")$panels[[1L]]$fit$size
  expect_gt(fit4[2L], fit1[2L])
})

test_that("facets and view downsampling work on data frames", {
  render <- render_options(panel_px = 128)
  df1 <- transform(small_dem_df(0), model = "DEM")
  df2 <- transform(small_dem_df(5), model = "DSM")
  stacked <- rbind(df1, df2)

  p_fac <- plot_surface(stacked, facets = facet_by("model", ncol = 2), render = render)
  export <- attr(p_fac, "lidRviz_export")
  expect_equal(length(export$panels), 2L)
  expect_equal(export$layout$labels, c("DEM", "DSM"))

  # Downsampling helper reduces dimensions cleanly and preserves finite bounds
  big <- list(
    x = seq(0, 99, by = 1),
    y = rev(seq(0, 99, by = 1)),
    z = matrix(seq_len(10000), 100, 100),
    color = seq_len(10000),
    color_is_z = TRUE
  )
  ds <- downsample_surface_panel(big, max_dim = 25L)
  expect_lte(nrow(ds$z), 25L)
  expect_lte(ncol(ds$z), 25L)
  expect_gte(min(ds$z), min(big$z))
  expect_lte(max(ds$z), max(big$z))

  p_thin <- plot_surface(small_dem_matrix(), render = render_options(panel_px = 128, view_thinning = TRUE))
  expect_s3_class(p_thin, "lidRviz_plot")
})

test_that("terra SpatRaster single-layer, multi-layer, categorical, and faceted plots work", {
  skip_if_not_installed("terra")
  render <- render_options(panel_px = 128)

  mat <- small_dem_matrix(offset = 100)
  r_dem <- terra::rast(mat, extent = terra::ext(500000, 500009, 5400000, 5400009))
  names(r_dem) <- "DEM"
  p_r <- plot_surface(r_dem, render = render)
  expect_s3_class(p_r, "lidRviz_plot")

  # Multi-layer SpatRaster: reject ambiguous call, allow color_by layer, allow facet_by("layer")
  r_dsm <- r_dem + 8
  names(r_dsm) <- "DSM"
  r_stack <- c(r_dem, r_dsm)
  expect_error(plot_surface(r_stack, render = render), "Multi-layer SpatRaster")
  expect_error(plot_surface(r_stack, facets = facet_by("other"), render = render),
               'facet_by\\("layer"\\)')

  p_col <- plot_surface(r_stack, surface = surface_style(color_by = "DSM"), render = render)
  expect_s3_class(p_col, "lidRviz_plot")

  p_fac <- plot_surface(r_stack, facets = facet_by("layer", ncol = 2), render = render)
  export <- attr(p_fac, "lidRviz_export")
  expect_equal(length(export$panels), 2L)
  expect_equal(export$layout$labels, c("DEM", "DSM"))

  # Categorical factor SpatRaster draped on DEM
  r_cls <- terra::rast(matrix(rep(c(1L, 2L), length.out = length(mat)), nrow(mat), ncol(mat)),
                       extent = terra::ext(r_dem))
  levels(r_cls) <- data.frame(value = c(1L, 2L), class = c("Conifer", "Broadleaf"))
  p_cls <- plot_surface(
    r_dem, render = render,
    surface = surface_style(color_by = r_cls, guide = color_guide(title = "Cover"))
  )
  expect_s3_class(p_cls, "lidRviz_plot")
})

test_that("rayshader shading adds cast shadows and ambient occlusion when installed", {
  skip_if_not_installed("rayshader")
  render <- render_options(panel_px = 128)
  mat <- small_dem_matrix(offset = 0)
  mat[4:6, 4:6] <- mat[4:6, 4:6] + 6 # steep peak to cast a clear shadow

  p_hill <- plot_surface(mat, render = render,
                         surface = surface_style(shading = "hillshade", light_elevation = 30))
  p_rs1 <- plot_surface(mat, render = render,
                        surface = surface_style(shading = "rayshader", light_azimuth = 225,
                                                light_elevation = 30))
  p_rs2 <- plot_surface(mat, render = render,
                        surface = surface_style(shading = "rayshader", light_azimuth = 45,
                                                light_elevation = 30))

  r_hill <- as.vector(surface_raster_layer(p_hill))
  r_rs1 <- as.vector(surface_raster_layer(p_rs1))
  r_rs2 <- as.vector(surface_raster_layer(p_rs2))
  expect_false(identical(r_hill, r_rs1))
  expect_false(identical(r_rs1, r_rs2))

  # Rayshader works cleanly with side walls, constant colour, and NA corners
  mat_na <- mat
  mat_na[1, 1] <- NA
  p_rs_sides <- plot_surface(
    mat_na, render = render, frame = plot_frame(zlim = c(-2, 12)),
    surface = surface_style(color = "#D8DCE2", shading = "rayshader",
                            sides = TRUE, light_elevation = 30)
  )
  expect_s3_class(p_rs_sides, "lidRviz_plot")

  # shading_strength controls rayshader shadow depth cleanly
  mean_lum <- function(plot) {
    rgba <- grDevices::col2rgb(as.vector(surface_raster_layer(plot)), alpha = TRUE)
    occ <- rgba[4L, ] > 0L
    mean((0.2126 * rgba[1L, occ] + 0.7152 * rgba[2L, occ] + 0.0722 * rgba[3L, occ]) / 255)
  }
  p_rs_soft <- plot_surface(mat, render = render,
                            surface = surface_style(shading = "rayshader",
                                                    shading_strength = 0.5,
                                                    light_elevation = 30))
  p_rs_deep <- plot_surface(mat, render = render,
                            surface = surface_style(shading = "rayshader",
                                                    shading_strength = 2,
                                                    light_elevation = 30))
  expect_gt(mean_lum(p_rs_soft), mean_lum(p_rs1))
  expect_gt(mean_lum(p_rs1), mean_lum(p_rs_deep))
})

test_that("shading_strength scales surface shading intensity monotonically", {
  render <- render_options(panel_px = 128)
  mat <- small_dem_matrix(offset = 0)
  mean_lum <- function(plot) {
    rgba <- grDevices::col2rgb(as.vector(surface_raster_layer(plot)), alpha = TRUE)
    occ <- rgba[4L, ] > 0L
    mean((0.2126 * rgba[1L, occ] + 0.7152 * rgba[2L, occ] + 0.0722 * rgba[3L, occ]) / 255)
  }

  p_none <- plot_surface(mat, render = render, surface = surface_style(shading = "none"))
  p_zero <- plot_surface(mat, render = render,
                         surface = surface_style(shading = "combined", shading_strength = 0))
  expect_identical(as.vector(surface_raster_layer(p_none)),
                   as.vector(surface_raster_layer(p_zero)))

  for (mode in c("hillshade", "combined", "matte")) {
    p_soft <- plot_surface(mat, render = render,
                           surface = surface_style(shading = mode, shading_strength = 0.5))
    p_def <- plot_surface(mat, render = render,
                          surface = surface_style(shading = mode, shading_strength = 1))
    p_deep <- plot_surface(mat, render = render,
                           surface = surface_style(shading = mode, shading_strength = 2))
    expect_gt(mean_lum(p_soft), mean_lum(p_def))
    expect_gt(mean_lum(p_def), mean_lum(p_deep))
  }

  p_scene <- lidRviz(render = render) |>
    add_surface(mat, shading = "hillshade", shading_strength = 0) |>
    render_scene()
  expect_identical(as.vector(surface_raster_layer(p_none)),
                   as.vector(surface_raster_layer(p_scene)))
})

test_that("surface_tin builds valid TINs with decimation, filtering, and custom triangles", {
  # Regular grid with co-circular quads tests Bowyer-Watson tie-breaking
  df <- small_dem_df(offset = 10)
  tin_grid <- surface_tin(df)
  expect_s3_class(tin_grid, "lidRviz_tin")
  expect_equal(nrow(tin_grid$vertices), nrow(df))
  expect_equal(nrow(tin_grid$triangles), 2L * 4L * 4L)
  expect_output(print(tin_grid), "lidRviz_tin")

  # All triangles are CCW in (X, Y)
  v <- tin_grid$vertices
  tr <- tin_grid$triangles
  area2 <- (v$X[tr[, 2L]] - v$X[tr[, 1L]]) * (v$Y[tr[, 3L]] - v$Y[tr[, 1L]]) -
    (v$Y[tr[, 2L]] - v$Y[tr[, 1L]]) * (v$X[tr[, 3L]] - v$X[tr[, 1L]])
  expect_true(all(area2 > 0))

  # Duplicate (X, Y) keeps highest Z
  dup <- rbind(df, transform(df[1L, ], Z = df$Z[1L] + 5))
  tin_dup <- surface_tin(dup)
  expect_equal(nrow(tin_dup$vertices), nrow(df))
  expect_equal(max(tin_dup$vertices$Z), max(dup$Z))

  # Decimation (res), min_z, and max_edge filtering
  pts <- data.frame(
    X = c(0, 1, 2, 0.2, 4, 4, 2, 8, 8),
    Y = c(0, 0.5, 0, 2, 0, 4, 4, 0, 4),
    Z = c(1, 5, 6, 8, 7, 9, 10, 4, 6)
  )
  tin_dec <- surface_tin(pts, res = 3, min_z = 2)
  expect_true(all(tin_dec$vertices$Z >= 2))
  expect_lt(nrow(tin_dec$vertices), nrow(pts))

  tin_full <- surface_tin(pts)
  tin_trim <- surface_tin(pts, max_edge = 4.5)
  expect_lt(nrow(tin_trim$triangles), nrow(tin_full$triangles))

  # Explicit triangles (CW input gets reoriented to CCW)
  tri_pts <- data.frame(X = c(0, 1, 0), Y = c(0, 0, 1), Z = c(2, 3, 4))
  tin_cw <- surface_tin(tri_pts, triangles = matrix(c(1L, 3L, 2L), nrow = 1L))
  expect_equal(tin_cw$triangles, matrix(c(1L, 2L, 3L), nrow = 1L))

  # Validation errors
  expect_error(surface_tin(tri_pts[1:2, ]), "At least 3")
  collinear <- data.frame(X = c(0, 1, 2), Y = c(0, 0, 0), Z = c(1, 2, 3))
  expect_error(surface_tin(collinear), "collinear")
  expect_error(surface_tin(pts, res = 0), "positive finite")
  expect_error(surface_tin(pts, max_edge = 0.01), "No triangles")
  expect_error(surface_tin(tri_pts, triangles = matrix(c(1L, 2L, 9L), nrow = 1L)),
               "vertex indices outside")
})

test_that("flat shading, matte shading, and shadowed base_plane work on grids and TINs", {
  render <- render_options(panel_px = 128, edl_strength = 6)
  df <- small_dem_df(offset = 10)
  frame <- plot_frame(zlim = c(0, 18))

  # Regular grid: flat vs smooth, matte shading, base_plane with and without shadow
  p_smooth <- plot_surface(
    df, frame = frame, render = render,
    surface = surface_style(color = "#F4F5F7", flat = FALSE, shading = "matte")
  )
  p_flat <- plot_surface(
    df, frame = frame, render = render,
    surface = surface_style(color = "#F4F5F7", flat = TRUE, shading = "matte")
  )
  expect_false(identical(
    as.vector(surface_raster_layer(p_smooth)),
    as.vector(surface_raster_layer(p_flat))
  ))

  p_base_plain <- plot_surface(
    df, frame = frame, render = render,
    surface = surface_style(color = "#F4F5F7", flat = TRUE, shading = "matte",
                            base_plane = TRUE, base_shadow = FALSE)
  )
  p_base_shadow <- plot_surface(
    df, frame = frame, render = render,
    surface = surface_style(color = "#F4F5F7", flat = TRUE, shading = "matte",
                            base_plane = TRUE, base_shadow = TRUE)
  )
  r_no_base <- grDevices::col2rgb(as.vector(surface_raster_layer(p_flat)), alpha = TRUE)
  r_plain <- grDevices::col2rgb(as.vector(surface_raster_layer(p_base_plain)), alpha = TRUE)
  r_shadow <- grDevices::col2rgb(as.vector(surface_raster_layer(p_base_shadow)), alpha = TRUE)
  expect_gt(sum(r_plain[4L, ] > 0L), sum(r_no_base[4L, ] > 0L))
  # Shadowed base plane is strictly darker on average over the base pixels
  base_only <- (r_plain[4L, ] > 0L) & (r_no_base[4L, ] == 0L)
  expect_true(any(base_only))
  expect_lt(mean(r_shadow[1L, base_only]), mean(r_plain[1L, base_only]))

  # TIN: matte constant colour, flat/smooth continuous Z, categorical column, and sides
  tin <- surface_tin(df)
  p_tin_matte <- plot_surface(
    tin, frame = frame, render = render,
    surface = surface_style(color = "#F4F5F7", flat = TRUE, shading = "matte",
                            base_plane = TRUE)
  )
  p_tin_smooth <- plot_surface(
    tin, frame = frame, render = render,
    surface = surface_style(color_by = "Z", flat = FALSE, shading = "hillshade")
  )
  p_tin_flat_z <- plot_surface(
    tin, frame = frame, render = render,
    surface = surface_style(color_by = "Z", flat = TRUE, shading = "matte", sides = TRUE)
  )
  p_tin_cat <- plot_surface(
    tin, frame = frame, render = render,
    surface = surface_style(color_by = "zone", color_mode = "categorical", flat = TRUE)
  )
  expect_s3_class(p_tin_matte, "lidRviz_plot")
  expect_s3_class(p_tin_smooth, "lidRviz_plot")
  expect_s3_class(p_tin_flat_z, "lidRviz_plot")
  expect_s3_class(p_tin_cat, "lidRviz_plot")
  expect_false(identical(
    as.vector(surface_raster_layer(p_tin_smooth)),
    as.vector(surface_raster_layer(p_tin_flat_z))
  ))

  # Unsupported options on single TIN
  expect_error(
    plot_surface(tin, surface = surface_style(shading = "rayshader"), render = render),
    "regular-grid surfaces"
  )
  expect_error(
    plot_surface(tin, facets = facet_by("zone"), render = render),
    "not supported for a single TIN"
  )
})
