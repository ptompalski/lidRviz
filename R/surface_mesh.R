surface_data <- function(data, facets, color_by) {
  if (inherits(data, "lidRviz_tin")) {
    return(surface_from_tin(data, facets, color_by))
  }
  if (inherits(data, "SpatRaster")) {
    return(surface_from_raster(data, facets, color_by))
  }
  if (is.matrix(data)) {
    return(surface_from_matrix(data, facets, color_by))
  }
  if (is.data.frame(data)) {
    return(surface_from_dataframe(data, facets, color_by))
  }
  stop("`data` must be a terra SpatRaster, numeric matrix, regular-grid data frame with X, Y, and Z columns, or a `surface_tin()` object.",
       call. = FALSE)
}

surface_from_tin <- function(data, facets, color_by) {
  if (!is.null(facets)) {
    stop("`facets` is not supported for a single TIN surface.", call. = FALSE)
  }
  verts <- data$vertices
  if (is.null(color_by)) color_by <- "Z"
  if (!is.character(color_by) || length(color_by) != 1L || is.na(color_by) || !nzchar(color_by)) {
    stop("`color_by` must be a single column name in the TIN vertices.", call. = FALSE)
  }
  if (!color_by %in% names(verts)) {
    stop(sprintf("Column `%s` was not found in the TIN vertices.", color_by), call. = FALSE)
  }
  color_vals <- verts[[color_by]]
  if (!(is.numeric(color_vals) || is.factor(color_vals) ||
        is.character(color_vals) || is.logical(color_vals))) {
    stop(sprintf("Column `%s` must be numeric, factor, character, or logical.", color_by),
         call. = FALSE)
  }
  bounds <- data$bounds
  if (is.null(bounds)) {
    bounds <- list(X = range(verts$X), Y = range(verts$Y), Z = range(verts$Z))
  }
  panel <- list(
    type = "tin",
    vertices = verts,
    triangles = data$triangles,
    x = bounds$X,
    y = bounds$Y,
    z = verts$Z,
    color = color_vals,
    color_is_z = identical(color_by, "Z")
  )
  list(panels = list(panel), panel_names = NULL, color_name = color_by, bounds = bounds)
}

surface_from_raster <- function(data, facets, color_by) {
  if (!requireNamespace("terra", quietly = TRUE)) {
    stop("Package `terra` is required to plot SpatRaster objects.", call. = FALSE)
  }
  nr <- terra::nrow(data)
  nc <- terra::ncol(data)
  nl <- terra::nlyr(data)
  if (nr < 2L || nc < 2L || nl < 1L) {
    stop("`data` must be a SpatRaster with at least 2 rows, 2 columns, and 1 layer.", call. = FALSE)
  }
  x <- terra::xFromCol(data, seq_len(nc))
  y <- terra::yFromRow(data, seq_len(nr))
  if (!all(is.finite(x)) || !all(is.finite(y))) {
    stop("Raster coordinates must be finite.", call. = FALSE)
  }
  layer_names <- names(data)
  if (is.null(layer_names) || length(layer_names) != nl) {
    layer_names <- paste0("Layer ", seq_len(nl))
  }
  empty_names <- is.na(layer_names) | !nzchar(layer_names)
  if (any(empty_names)) layer_names[empty_names] <- paste0("Layer ", which(empty_names))

  external_color <- is_external_surface_color(color_by)
  if (!is.null(facets)) {
    if (!identical(facets$by, "layer")) {
      stop('For a SpatRaster, use `facet_by("layer")` to facet across raster layers.',
           call. = FALSE)
    }
    ext_colors <- if (external_color) {
      extract_external_color(color_by, nr, nc, n_panels = nl, ref_raster = data)
    } else if (!identical(color_by, "Z")) {
      stop('When faceting a SpatRaster, `color_by` must be "Z" or a matching SpatRaster/matrix.',
           call. = FALSE)
    }
    panels <- lapply(seq_len(nl), function(i) {
      z <- raster_layer_z(data[[i]], nr, nc)
      col <- if (external_color) ext_colors$values[[i]] else as.vector(z)
      list(x = x, y = y, z = z, color = col, color_is_z = !external_color)
    })
    color_name <- if (external_color) ext_colors$name else "Z"
    return(finalize_surface_data(panels, layer_names, color_name))
  }

  if (external_color) {
    if (nl > 1L) {
      stop('Multi-layer SpatRaster requires a single layer, `color_by` naming a layer, or `facets = facet_by("layer")`.',
           call. = FALSE)
    }
    z <- raster_layer_z(data[[1L]], nr, nc)
    ext <- extract_external_color(color_by, nr, nc, n_panels = 1L, ref_raster = data)
    panel <- list(x = x, y = y, z = z, color = ext$values[[1L]], color_is_z = FALSE)
    return(finalize_surface_data(list(panel), NULL, ext$name))
  }

  if (!is.character(color_by) || length(color_by) != 1L || is.na(color_by) || !nzchar(color_by)) {
    stop("`color_by` must be a single name, a matching SpatRaster, or a matching matrix.",
         call. = FALSE)
  }
  if (nl == 1L) {
    if (!identical(color_by, "Z") && !identical(color_by, layer_names[1L])) {
      stop(sprintf("`color_by` must be \"Z\" or match layer '%s'; got '%s'.",
                   layer_names[1L], color_by), call. = FALSE)
    }
    z <- raster_layer_z(data[[1L]], nr, nc)
    panel <- list(x = x, y = y, z = z, color = as.vector(z), color_is_z = TRUE)
    return(finalize_surface_data(list(panel), NULL, color_by))
  }

  matches <- which(layer_names == color_by)
  if (length(matches) != 1L) {
    stop('Multi-layer SpatRaster requires a single layer, `color_by` naming a unique layer, or `facets = facet_by("layer")`.',
         call. = FALSE)
  }
  z_idx <- if ("Z" %in% layer_names && sum(layer_names == "Z") == 1L) {
    which(layer_names == "Z")
  } else {
    1L
  }
  z <- raster_layer_z(data[[z_idx]], nr, nc)
  col_vals <- raster_layer_values(data[[matches]], nr, nc)
  panel <- list(x = x, y = y, z = z, color = col_vals, color_is_z = (z_idx == matches))
  finalize_surface_data(list(panel), NULL, color_by)
}

surface_from_matrix <- function(data, facets, color_by) {
  if (!is.numeric(data) || is.complex(data)) {
    stop("A matrix `data` must be numeric.", call. = FALSE)
  }
  nr <- nrow(data)
  nc <- ncol(data)
  if (nr < 2L || nc < 2L) {
    stop("`data` matrix must have at least 2 rows and 2 columns.", call. = FALSE)
  }
  if (!is.null(facets)) {
    stop("`facets` is not supported for a single matrix; use a multi-layer SpatRaster or data frame.",
         call. = FALSE)
  }
  z <- normalize_surface_z(matrix(as.numeric(data), nrow = nr, ncol = nc))
  x <- seq_len(nc) - 0.5
  y <- rev(seq_len(nr) - 0.5)
  if (is_external_surface_color(color_by)) {
    ext <- extract_external_color(color_by, nr, nc, n_panels = 1L)
    panel <- list(x = x, y = y, z = z, color = ext$values[[1L]], color_is_z = FALSE)
    return(finalize_surface_data(list(panel), NULL, ext$name))
  }
  if (!identical(color_by, "Z")) {
    stop('For a matrix `data`, `color_by` must be "Z" or a matching matrix/SpatRaster.',
         call. = FALSE)
  }
  panel <- list(x = x, y = y, z = z, color = as.vector(z), color_is_z = TRUE)
  finalize_surface_data(list(panel), NULL, "Z")
}

surface_from_dataframe <- function(data, facets, color_by) {
  xyz <- c("X", "Y", "Z")
  if (!all(xyz %in% names(data)) || anyDuplicated(names(data)[names(data) %in% xyz])) {
    stop("`data` must have unique X, Y, and Z columns.", call. = FALSE)
  }
  count <- nrow(data)
  if (count == 0L) stop("`data` contains no grid cells.", call. = FALSE)
  if (!finite_cloud_vector(data$X, count) || !finite_cloud_vector(data$Y, count)) {
    stop("X and Y must be finite numeric vectors.", call. = FALSE)
  }
  if (!numeric_cloud_vector(data$Z, count)) {
    stop("Z must be a numeric vector.", call. = FALSE)
  }
  if (any(is.infinite(data$Z))) {
    stop("Z must not contain infinite values; use NA for missing cells.", call. = FALSE)
  }
  grid <- infer_regular_grid(data$X, data$Y)
  nr <- length(grid$y)
  nc <- length(grid$x)
  groups <- cloud_panel_groups(data, facets)
  panel_rows <- if (is.null(groups)) list(seq_len(count)) else groups
  panel_names <- if (is.null(groups)) NULL else names(groups)

  external_color <- is_external_surface_color(color_by)
  if (external_color) {
    ext <- extract_external_color(color_by, nr, nc, n_panels = length(panel_rows))
    color_name <- ext$name
  } else {
    if (!is.character(color_by) || length(color_by) != 1L || is.na(color_by) || !nzchar(color_by)) {
      stop("`color_by` must be a single column name, a matching SpatRaster, or a matching matrix.",
           call. = FALSE)
    }
    if (sum(names(data) == color_by, na.rm = TRUE) != 1L) {
      stop(sprintf("`color_by` must match one column in `data`; got '%s'.", color_by),
           call. = FALSE)
    }
    col_vec <- data[[color_by]]
    numeric_col <- is.numeric(col_vec) && !is.complex(col_vec)
    if (!is.null(dim(col_vec)) ||
        !(numeric_col || is.factor(col_vec) || is.character(col_vec) || is.logical(col_vec))) {
      stop("The `color_by` column must be a numeric, factor, character, or logical vector.",
           call. = FALSE)
    }
    color_name <- color_by
  }

  panels <- lapply(seq_along(panel_rows), function(i) {
    rows <- panel_rows[[i]]
    col_idx <- grid$col[rows]
    row_idx <- grid$row[rows]
    cell <- (col_idx - 1L) * nr + row_idx
    if (anyDuplicated(cell)) {
      stop("`data` contains duplicate (X, Y) coordinates within a surface panel.", call. = FALSE)
    }
    z <- matrix(NA_real_, nrow = nr, ncol = nc)
    z_vals <- as.numeric(data$Z[rows])
    z_vals[is.nan(z_vals)] <- NA_real_
    z[cell] <- z_vals

    if (external_color) {
      col <- ext$values[[i]]
      color_is_z <- FALSE
    } else if (identical(color_by, "Z")) {
      col <- as.vector(z)
      color_is_z <- TRUE
    } else {
      src <- data[[color_by]]
      col <- empty_color_vector(src, nr * nc)
      col[cell] <- src[rows]
      color_is_z <- FALSE
    }
    list(x = grid$x, y = grid$y, z = z, color = col, color_is_z = color_is_z)
  })
  finalize_surface_data(panels, panel_names, color_name)
}

infer_regular_grid <- function(x, y) {
  ux <- sort(unique(x))
  uy <- sort(unique(y), decreasing = TRUE)
  if (length(ux) < 2L || length(uy) < 2L) {
    stop("`data` must have at least 2 distinct X and 2 distinct Y coordinates.", call. = FALSE)
  }
  dx <- min(diff(ux))
  dy <- min(diff(-uy))
  if (!is.finite(dx) || dx <= 0 || !is.finite(dy) || dy <= 0) {
    stop("`data` does not lie on a regular X, Y grid.", call. = FALSE)
  }
  col_pos <- (x - ux[1L]) / dx
  row_pos <- (uy[1L] - y) / dy
  col_int <- round(col_pos)
  row_int <- round(row_pos)
  tol <- 1e-4
  if (any(abs(col_pos - col_int) > tol) || any(abs(row_pos - row_int) > tol)) {
    stop("`data` does not lie on a regular X, Y grid.", call. = FALSE)
  }
  nc <- as.integer(max(col_int)) + 1L
  nr <- as.integer(max(row_int)) + 1L
  if (is.na(nc) || is.na(nr) || as.double(nr) * as.double(nc) > max(1e7, 100 * length(x))) {
    stop("`data` does not lie on a regular X, Y grid.", call. = FALSE)
  }
  list(
    x = ux[1L] + seq.int(0L, nc - 1L) * dx,
    y = uy[1L] - seq.int(0L, nr - 1L) * dy,
    col = as.integer(col_int) + 1L,
    row = as.integer(row_int) + 1L
  )
}

empty_color_vector <- function(template, n) {
  if (is.factor(template)) {
    factor(rep(NA_character_, n), levels = levels(template), ordered = is.ordered(template))
  } else if (is.character(template)) {
    rep(NA_character_, n)
  } else if (is.logical(template)) {
    rep(NA, n)
  } else {
    rep(NA_real_, n)
  }
}

is_external_surface_color <- function(color_by) {
  inherits(color_by, "SpatRaster") || is.matrix(color_by)
}

extract_external_color <- function(color_by, nr, nc, n_panels, ref_raster = NULL) {
  if (inherits(color_by, "SpatRaster")) {
    if (!requireNamespace("terra", quietly = TRUE)) {
      stop("Package `terra` is required for SpatRaster `color_by`.", call. = FALSE)
    }
    if (terra::nrow(color_by) != nr || terra::ncol(color_by) != nc) {
      stop("`color_by` SpatRaster must have the same dimensions as `data`.", call. = FALSE)
    }
    if (!is.null(ref_raster)) {
      ext_diff <- abs(as.vector(terra::ext(color_by)) - as.vector(terra::ext(ref_raster)))
      res_tol <- max(terra::res(ref_raster)) * 1e-3
      if (any(ext_diff > res_tol)) {
        stop("`color_by` SpatRaster must have the same spatial extent as `data`.", call. = FALSE)
      }
    }
    nl <- terra::nlyr(color_by)
    if (nl != 1L && nl != n_panels) {
      stop(sprintf("`color_by` SpatRaster must have 1 or %d layer(s).", n_panels), call. = FALSE)
    }
    vals <- lapply(seq_len(n_panels), function(i) {
      raster_layer_values(color_by[[if (nl == 1L) 1L else i]], nr, nc)
    })
    nm <- names(color_by)[1L]
    if (is.null(nm) || is.na(nm) || !nzchar(nm)) nm <- "Value"
    return(list(values = vals, name = nm))
  }
  if (is.matrix(color_by)) {
    if (nrow(color_by) != nr || ncol(color_by) != nc) {
      stop("`color_by` matrix must have the same dimensions as `data`.", call. = FALSE)
    }
    raw <- as.vector(color_by)
    if (!(is.numeric(raw) && !is.complex(raw)) && !is.character(raw) && !is.logical(raw)) {
      stop("`color_by` matrix must be numeric, character, or logical.", call. = FALSE)
    }
    vals <- rep(list(raw), n_panels)
    return(list(values = vals, name = "Value"))
  }
  stop("Unsupported `color_by` object.", call. = FALSE)
}

raster_layer_z <- function(layer, nr, nc) {
  vals <- as.numeric(terra::values(layer, mat = FALSE))
  normalize_surface_z(matrix(vals, nrow = nr, ncol = nc, byrow = TRUE))
}

raster_layer_values <- function(layer, nr, nc) {
  # Convert row-major raster cells into column-major order aligned with as.vector(z).
  perm <- as.vector(matrix(seq_len(nr * nc), nrow = nr, ncol = nc, byrow = TRUE))
  if (terra::is.factor(layer)) {
    vals <- terra::as.data.frame(layer, na.rm = FALSE)[[1L]]
    return(vals[perm])
  }
  vals <- terra::values(layer, mat = FALSE)
  vals[perm]
}

normalize_surface_z <- function(z) {
  if (any(is.infinite(z))) {
    stop("Surface Z values must not be infinite; use NA for missing cells.", call. = FALSE)
  }
  z[is.nan(z)] <- NA_real_
  z
}

finalize_surface_data <- function(panels, panel_names, color_name) {
  xs <- numeric()
  ys <- numeric()
  zs <- numeric()
  for (i in seq_along(panels)) {
    p <- panels[[i]]
    valid <- is.finite(p$z)
    if (!any(valid) || !surface_has_triangle(valid)) {
      stop("Surface contains no valid triangles (needs at least one 2x2 block with 3+ finite cells).",
           call. = FALSE)
    }
    row_any <- rowSums(valid) > 0L
    col_any <- colSums(valid) > 0L
    xs <- range(xs, p$x[col_any])
    ys <- range(ys, p$y[row_any])
    zs <- range(zs, p$z[valid])
  }
  list(
    panels = panels,
    panel_names = panel_names,
    color_name = color_name,
    bounds = list(X = xs, Y = ys, Z = zs)
  )
}

surface_has_triangle <- function(valid) {
  nr <- nrow(valid)
  nc <- ncol(valid)
  if (nr < 2L || nc < 2L) return(FALSE)
  counts <- valid[-nr, -nc, drop = FALSE] + valid[-1L, -nc, drop = FALSE] +
    valid[-nr, -1L, drop = FALSE] + valid[-1L, -1L, drop = FALSE]
  any(counts >= 3L)
}

surface_color_scale <- function(panels, color_name, color_mode, color_range, palette, zlim, z_extent) {
  valid_values <- lapply(panels, function(p) p$color[is.finite(p$z)])
  values <- if (length(valid_values) == 1L) valid_values[[1L]] else do.call(c, valid_values)
  numeric_values <- is.numeric(values) && !is.complex(values)
  if (!(numeric_values || is.factor(values) || is.character(values) || is.logical(values))) {
    stop("`color_by` values must be numeric, factor, character, or logical.", call. = FALSE)
  }
  if (color_mode == "auto") color_mode <- if (numeric_values) "continuous" else "categorical"
  if (color_mode == "categorical") {
    if (!is.null(color_range)) {
      stop("`color_range` is only used for continuous colouring.", call. = FALSE)
    }
    return(categorical_color_scale(values, palette, color_name))
  }
  if (!numeric_values) {
    stop("Continuous colouring requires numeric `color_by` values.", call. = FALSE)
  }
  all_z <- all(vapply(panels, function(p) isTRUE(p$color_is_z), logical(1)))
  if (!is.null(color_range)) {
    check_cloud_limits(color_range, "color_range")
  } else if (all_z) {
    color_range <- if (!is.null(zlim)) zlim else z_extent
  }
  if (is.null(palette)) palette <- viridisLite::viridis(128)
  palette <- opaque_point_palette(palette, minimum = 2L)

  valid <- is.finite(values)
  missing <- !all(valid)
  if (is.null(color_range) && any(valid)) {
    v <- if (missing) values[valid] else values
    color_range <- c(min(v), max(v))
    if (color_range[1L] != color_range[2L]) check_cloud_limits(color_range, "color_range")
  }
  if (!is.null(color_range) && color_range[1L] == color_range[2L]) {
    palette <- palette[ceiling(length(palette) / 2L)]
  }
  list(mode = "continuous", column = color_name, palette = palette,
       limits = color_range, missing = missing)
}

downsample_surface_panel <- function(panel, max_dim) {
  nr <- nrow(panel$z)
  nc <- ncol(panel$z)
  step <- as.integer(ceiling(max(nr, nc) / max_dim))
  if (step <= 1L) return(panel)

  row_grp <- (seq_len(nr) - 1L) %/% step + 1L
  col_grp <- (seq_len(nc) - 1L) %/% step + 1L
  nr_new <- max(row_grp)
  nc_new <- max(col_grp)
  if (nr_new < 2L || nc_new < 2L) return(panel)

  x_new <- as.numeric(tapply(panel$x, col_grp, mean))
  y_new <- as.numeric(tapply(panel$y, row_grp, mean))

  cell_grp <- (rep(col_grp, each = nr) - 1L) * nr_new + rep(row_grp, times = nc)
  z_vec <- as.vector(panel$z)
  valid <- is.finite(z_vec)
  counts <- tabulate(cell_grp[valid], nbins = nr_new * nc_new)
  sums <- numeric(nr_new * nc_new)
  if (any(valid)) {
    grp_valid <- cell_grp[valid]
    z_sums <- rowsum(z_vec[valid], grp_valid, reorder = FALSE)
    sums[as.integer(rownames(z_sums))] <- z_sums[, 1L]
  }
  z_new <- matrix(ifelse(counts > 0L, sums / counts, NA_real_), nrow = nr_new, ncol = nc_new)
  if (!surface_has_triangle(is.finite(z_new))) return(panel)

  if (isTRUE(panel$color_is_z)) {
    col_new <- as.vector(z_new)
  } else if (is.numeric(panel$color) && !is.complex(panel$color)) {
    cv <- panel$color
    cvalid <- valid & is.finite(cv)
    ccounts <- tabulate(cell_grp[cvalid], nbins = nr_new * nc_new)
    csums <- numeric(nr_new * nc_new)
    if (any(cvalid)) {
      cs <- rowsum(cv[cvalid], cell_grp[cvalid], reorder = FALSE)
      csums[as.integer(rownames(cs))] <- cs[, 1L]
    }
    col_new <- ifelse(ccounts > 0L, csums / ccounts, NA_real_)
  } else {
    # Categorical: pick first valid cell in each block.
    col_new <- empty_color_vector(panel$color, nr_new * nc_new)
    cvalid <- which(valid & cloud_color_valid(panel$color))
    if (length(cvalid)) {
      first <- !duplicated(cell_grp[cvalid])
      idx <- cvalid[first]
      col_new[cell_grp[idx]] <- panel$color[idx]
    }
  }
  list(x = x_new, y = y_new, z = z_new, color = col_new, color_is_z = panel$color_is_z)
}

write_surface_texture <- function(colors, valid_z, nr, nc, file) {
  rgb_mat <- grDevices::col2rgb(colors) / 255
  img <- array(0, dim = c(nr, nc, 3L))
  for (ch in 1:3) {
    img[, , ch] <- matrix(rgb_mat[ch, ], nrow = nr, ncol = nc)
  }
  # Fill NA-Z texels from valid neighbours so bilinear sampling never bleeds grey at masks.
  mask <- valid_z
  for (pass in 1:3) {
    missing <- !mask
    if (!any(missing)) break
    acc <- array(0, dim = c(nr, nc, 3L))
    cnt <- matrix(0L, nrow = nr, ncol = nc)
    accumulate_shift <- function(r_to, c_to, r_from, c_from) {
      ok <- mask[r_from, c_from, drop = FALSE]
      if (!any(ok)) return()
      cnt[r_to, c_to] <<- cnt[r_to, c_to] + ok
      for (ch in 1:3) {
        acc[r_to, c_to, ch] <<- acc[r_to, c_to, ch] + img[r_from, c_from, ch] * ok
      }
    }
    if (nr > 1L) {
      accumulate_shift(2:nr, 1:nc, 1:(nr - 1L), 1:nc)
      accumulate_shift(1:(nr - 1L), 1:nc, 2:nr, 1:nc)
    }
    if (nc > 1L) {
      accumulate_shift(1:nr, 2:nc, 1:nr, 1:(nc - 1L))
      accumulate_shift(1:nr, 1:(nc - 1L), 1:nr, 2:nc)
    }
    fill <- missing & cnt > 0L
    if (!any(fill)) break
    for (ch in 1:3) {
      plane <- img[, , ch]
      plane[fill] <- acc[, , ch][fill] / cnt[fill]
      img[, , ch] <- plane
    }
    mask[fill] <- TRUE
  }
  png::writePNG(img, target = file)
  file
}

build_surface_triangles <- function(valid) {
  nr <- nrow(valid)
  nc <- ncol(valid)
  r_idx <- rep(seq_len(nr - 1L), times = nc - 1L)
  c_idx <- rep(seq_len(nc - 1L), each = nr - 1L)
  v00 <- (c_idx - 1L) * nr + r_idx
  v10 <- v00 + 1L
  v01 <- v00 + nr
  v11 <- v01 + 1L

  ok00 <- valid[v00]
  ok10 <- valid[v10]
  ok01 <- valid[v01]
  ok11 <- valid[v11]
  cnt <- ok00 + ok10 + ok01 + ok11

  q4 <- which(cnt == 4L)
  q_no11 <- which(cnt == 3L & !ok11)
  q_no00 <- which(cnt == 3L & !ok00)
  q_no01 <- which(cnt == 3L & !ok01)
  q_no10 <- which(cnt == 3L & !ok10)

  t1 <- c(q4, q_no11)
  t2 <- c(q4, q_no00)
  rbind(
    if (length(t1)) cbind(v00[t1], v10[t1], v01[t1]),
    if (length(t2)) cbind(v01[t2], v10[t2], v11[t2]),
    if (length(q_no01)) cbind(v00[q_no01], v10[q_no01], v11[q_no01]),
    if (length(q_no10)) cbind(v00[q_no10], v11[q_no10], v01[q_no10])
  )
}

compute_vertex_normals <- function(vertices, tris_1based) {
  v1 <- vertices[tris_1based[, 1L], , drop = FALSE]
  v2 <- vertices[tris_1based[, 2L], , drop = FALSE]
  v3 <- vertices[tris_1based[, 3L], , drop = FALSE]
  e1 <- v2 - v1
  e2 <- v3 - v1
  fn <- cbind(
    e1[, 2L] * e2[, 3L] - e1[, 3L] * e2[, 2L],
    e1[, 3L] * e2[, 1L] - e1[, 1L] * e2[, 3L],
    e1[, 1L] * e2[, 2L] - e1[, 2L] * e2[, 1L]
  )
  nv <- nrow(vertices)
  ids <- as.vector(tris_1based)
  fn_rep <- rbind(fn, fn, fn)
  sums <- rowsum(fn_rep, ids, reorder = FALSE)
  normals <- matrix(0, nrow = nv, ncol = 3L)
  normals[as.integer(rownames(sums)), ] <- sums
  len <- sqrt(rowSums(normals^2))
  zero <- len <= .Machine$double.eps
  normals[!zero, ] <- normals[!zero, ] / len[!zero]
  normals[zero, 2L] <- 1
  normals
}

build_surface_sides <- function(vertices, tris_1based, y_base, side_color,
                                sentinel_uv = FALSE) {
  nv <- nrow(vertices)
  # Directed half-edges from consistently CCW upward triangles.
  u <- c(tris_1based[, 1L], tris_1based[, 2L], tris_1based[, 3L])
  v <- c(tris_1based[, 2L], tris_1based[, 3L], tris_1based[, 1L])
  key_fwd <- (as.double(u) - 1) * nv + as.double(v)
  key_rev <- (as.double(v) - 1) * nv + as.double(u)
  boundary <- !(key_fwd %in% key_rev)
  if (!any(boundary)) return(NULL)
  bu <- u[boundary]
  bv <- v[boundary]
  pu <- vertices[bu, , drop = FALSE]
  pv <- vertices[bv, , drop = FALSE]
  keep <- (pu[, 2L] > y_base + 1e-9) | (pv[, 2L] > y_base + 1e-9)
  if (!any(keep)) return(NULL)
  pu <- pu[keep, , drop = FALSE]
  pv <- pv[keep, , drop = FALSE]
  m <- nrow(pu)

  pu_bot <- pu; pu_bot[, 2L] <- y_base
  pv_bot <- pv; pv_bot[, 2L] <- y_base
  # 4 vertices per boundary edge so each wall quad gets a crisp outward horizontal normal.
  s_verts <- rbind(pu, pu_bot, pv, pv_bot)
  i0 <- seq_len(m) - 1L
  s_idx <- rbind(
    cbind(i0, i0 + m, i0 + 2L * m),
    cbind(i0 + 2L * m, i0 + m, i0 + 3L * m)
  )
  dx <- pv[, 1L] - pu[, 1L]
  dz <- pv[, 3L] - pu[, 3L]
  elen <- sqrt(dx^2 + dz^2)
  elen[elen <= .Machine$double.eps] <- 1
  # Blend outward wall normal with upward sky bounce so shaded side walls stay
  # light while preserving subtle two-tone contrast between adjacent faces.
  n_quad <- cbind(-0.42 * dz / elen, 0.9075, 0.42 * dx / elen)
  s_norms <- rbind(n_quad, n_quad, n_quad, n_quad)
  if (isTRUE(sentinel_uv)) {
    # Sentinel (0, 0) UVs distinguish side walls from top-surface UVs in [eps, 1 - eps].
    s_uv <- matrix(0, nrow = nrow(s_verts), ncol = 2L)
    return(rayvertex::construct_mesh(
      vertices = s_verts, indices = s_idx,
      normals = s_norms, norm_indices = s_idx,
      texcoords = s_uv, tex_indices = s_idx,
      material = rayvertex::material_list(type = "color", diffuse = side_color, culling = "none")
    ))
  }
  rayvertex::construct_mesh(
    vertices = s_verts, indices = s_idx,
    normals = s_norms, norm_indices = s_idx,
    material = rayvertex::material_list(type = "color", diffuse = side_color, culling = "none")
  )
}

expand_flat_triangles <- function(vertices, tris_1based, uv = NULL) {
  v1 <- vertices[tris_1based[, 1L], , drop = FALSE]
  v2 <- vertices[tris_1based[, 2L], , drop = FALSE]
  v3 <- vertices[tris_1based[, 3L], , drop = FALSE]
  e1 <- v2 - v1
  e2 <- v3 - v1
  fn <- cbind(
    e1[, 2L] * e2[, 3L] - e1[, 3L] * e2[, 2L],
    e1[, 3L] * e2[, 1L] - e1[, 1L] * e2[, 3L],
    e1[, 1L] * e2[, 2L] - e1[, 2L] * e2[, 1L]
  )
  flip <- fn[, 2L] < 0
  if (any(flip)) {
    tmp <- v2[flip, , drop = FALSE]
    v2[flip, ] <- v3[flip, , drop = FALSE]
    v3[flip, ] <- tmp
    fn[flip, ] <- -fn[flip, , drop = FALSE]
    if (!is.null(uv)) {
      t_tmp <- tris_1based[flip, 2L]
      tris_1based[flip, 2L] <- tris_1based[flip, 3L]
      tris_1based[flip, 3L] <- t_tmp
    }
  }
  len <- sqrt(rowSums(fn^2))
  ok <- len > .Machine$double.eps
  if (any(ok)) fn[ok, ] <- fn[ok, , drop = FALSE] / len[ok]
  if (any(!ok)) {
    fn[!ok, ] <- matrix(c(0, 1, 0), nrow = sum(!ok), ncol = 3L, byrow = TRUE)
  }

  ntri <- nrow(tris_1based)
  verts_flat <- matrix(0, nrow = 3L * ntri, ncol = 3L)
  verts_flat[seq.int(1L, 3L * ntri, by = 3L), ] <- v1
  verts_flat[seq.int(2L, 3L * ntri, by = 3L), ] <- v2
  verts_flat[seq.int(3L, 3L * ntri, by = 3L), ] <- v3

  norms_flat <- fn[rep(seq_len(ntri), each = 3L), , drop = FALSE]
  idx0 <- matrix(seq.int(0L, 3L * ntri - 1L), ncol = 3L, byrow = TRUE)

  uv_flat <- if (!is.null(uv)) {
    out_uv <- matrix(0, nrow = 3L * ntri, ncol = 2L)
    out_uv[seq.int(1L, 3L * ntri, by = 3L), ] <- uv[tris_1based[, 1L], , drop = FALSE]
    out_uv[seq.int(2L, 3L * ntri, by = 3L), ] <- uv[tris_1based[, 2L], , drop = FALSE]
    out_uv[seq.int(3L, 3L * ntri, by = 3L), ] <- uv[tris_1based[, 3L], , drop = FALSE]
    out_uv
  }

  list(vertices = verts_flat, normals = norms_flat, indices = idx0, uv = uv_flat)
}

rasterize_scene_buffers <- function(meshes, camera, frame, resolution) {
  side <- frame$side
  near <- if (is.null(frame$near_plane)) min(0.1, side / 2) else frame$near_plane
  rayvertex::rasterize_scene(
    rayvertex::scene_from_list(meshes),
    width = 2L * resolution, height = 2L * resolution, fsaa = 1, debug = "all", plot = FALSE,
    transparent_background = TRUE, shadow_map = FALSE, fov = frame$fov,
    lookfrom = camera$view[3, 1:3] * frame$distance, lookat = c(0, 0, 0),
    ortho_dimensions = rep(side, 2), near_plane = near,
    far_plane = frame$distance + 2 * side, parallel = FALSE
  )
}

rasterize_surface_mesh <- function(panel, colors, settings, camera, frame, resolution,
                                   sides, side_color, need_uv = FALSE, flat = FALSE,
                                   constant_color = NULL) {
  nr <- nrow(panel$z)
  nc <- ncol(panel$z)
  valid <- is.finite(panel$z)
  tris_grid <- build_surface_triangles(valid)
  used <- sort(unique(as.vector(tris_grid)))
  remap <- integer(nr * nc)
  remap[used] <- seq_along(used)
  tris_compact <- matrix(remap[tris_grid], ncol = 3L)

  z_scale <- frame_z_scale(settings)
  mid_z <- mean(settings$zlim)
  x_full <- rep(panel$x - settings$center[1L], each = nr)
  y_full <- (as.vector(panel$z) - mid_z) * z_scale
  z_full <- rep(settings$center[2L] - panel$y, times = nc)
  vertices <- cbind(x = x_full[used], y = y_full[used], z = z_full[used])

  use_solid <- !is.null(constant_color)
  attach_uv <- !use_solid || isTRUE(need_uv)
  uv <- NULL
  if (attach_uv) {
    # Clamp UVs slightly inside (0, 1) to avoid fmod(1, 1) == 0 wrap-around in rayvertex.
    eps <- 1e-5
    u_full <- rep(seq(eps, 1 - eps, length.out = nc), each = nr)
    v_full <- rep(seq(1 - eps, eps, length.out = nr), times = nc)
    uv <- cbind(u_full[used], v_full[used])
  }

  if (use_solid) {
    mat <- rayvertex::material_list(type = "color", diffuse = constant_color, culling = "none")
  } else {
    tex_file <- tempfile(fileext = ".png")
    on.exit(unlink(tex_file), add = TRUE)
    write_surface_texture(colors, valid, nr, nc, tex_file)
    mat <- rayvertex::material_list(type = "color", texture_location = tex_file, culling = "none")
  }

  if (isTRUE(flat)) {
    exp_mesh <- expand_flat_triangles(vertices, tris_compact, uv = uv)
    top_mesh <- if (attach_uv) {
      rayvertex::construct_mesh(
        vertices = exp_mesh$vertices, indices = exp_mesh$indices,
        normals = exp_mesh$normals, norm_indices = exp_mesh$indices,
        texcoords = exp_mesh$uv, tex_indices = exp_mesh$indices,
        material = mat
      )
    } else {
      rayvertex::construct_mesh(
        vertices = exp_mesh$vertices, indices = exp_mesh$indices,
        normals = exp_mesh$normals, norm_indices = exp_mesh$indices,
        material = mat
      )
    }
  } else {
    normals <- compute_vertex_normals(vertices, tris_compact)
    idx0 <- tris_compact - 1L
    top_mesh <- if (attach_uv) {
      rayvertex::construct_mesh(
        vertices = vertices, indices = idx0,
        normals = normals, norm_indices = idx0,
        texcoords = uv, tex_indices = idx0,
        material = mat
      )
    } else {
      rayvertex::construct_mesh(
        vertices = vertices, indices = idx0,
        normals = normals, norm_indices = idx0,
        material = mat
      )
    }
  }

  meshes <- list(top_mesh)
  if (isTRUE(sides)) {
    y_base <- (settings$zlim[1L] - mid_z) * z_scale
    side_mesh <- build_surface_sides(
      vertices, tris_compact, y_base, side_color, sentinel_uv = attach_uv
    )
    if (!is.null(side_mesh)) meshes <- c(meshes, list(side_mesh))
  }

  rasterize_scene_buffers(meshes, camera, frame, resolution)
}

write_palette_texture <- function(palette, file) {
  n <- length(palette)
  rgb_mat <- grDevices::col2rgb(palette) / 255
  img <- array(0, dim = c(2L, n, 3L))
  for (ch in 1:3) {
    img[1L, , ch] <- rgb_mat[ch, ]
    img[2L, , ch] <- rgb_mat[ch, ]
  }
  png::writePNG(img, target = file)
  file
}

build_grouped_tin_meshes <- function(vertices, tris_1based, tri_colors, flat,
                                     smooth_normals = NULL) {
  groups <- split(seq_len(nrow(tris_1based)), tri_colors)
  lapply(names(groups), function(col) {
    sub_tris <- tris_1based[groups[[col]], , drop = FALSE]
    if (isTRUE(flat)) {
      exp_mesh <- expand_flat_triangles(vertices, sub_tris)
      rayvertex::construct_mesh(
        vertices = exp_mesh$vertices, indices = exp_mesh$indices,
        normals = exp_mesh$normals, norm_indices = exp_mesh$indices,
        material = rayvertex::material_list(
          type = "color", diffuse = col, culling = "none"
        )
      )
    } else {
      used <- sort(unique(as.vector(sub_tris)))
      remap <- integer(nrow(vertices))
      remap[used] <- seq_along(used)
      idx0 <- matrix(remap[sub_tris], ncol = 3L) - 1L
      rayvertex::construct_mesh(
        vertices = vertices[used, , drop = FALSE], indices = idx0,
        normals = smooth_normals[used, , drop = FALSE], norm_indices = idx0,
        material = rayvertex::material_list(
          type = "color", diffuse = col, culling = "none"
        )
      )
    }
  })
}

rasterize_tin_mesh <- function(panel, colors, settings, camera, frame, resolution,
                               sides, side_color, flat = FALSE,
                               constant_color = NULL, scale = NULL) {
  z_scale <- frame_z_scale(settings)
  mid_z <- mean(settings$zlim)
  verts_df <- panel$vertices
  vertices <- cbind(
    x = verts_df$X - settings$center[1L],
    y = (verts_df$Z - mid_z) * z_scale,
    z = settings$center[2L] - verts_df$Y
  )
  tris <- panel$triangles
  smooth_normals <- if (!isTRUE(flat)) compute_vertex_normals(vertices, tris) else NULL

  if (!is.null(constant_color)) {
    if (isTRUE(flat)) {
      exp_mesh <- expand_flat_triangles(vertices, tris)
      meshes <- list(rayvertex::construct_mesh(
        vertices = exp_mesh$vertices, indices = exp_mesh$indices,
        normals = exp_mesh$normals, norm_indices = exp_mesh$indices,
        material = rayvertex::material_list(
          type = "color", diffuse = constant_color, culling = "none"
        )
      ))
    } else {
      idx0 <- tris - 1L
      meshes <- list(rayvertex::construct_mesh(
        vertices = vertices, indices = idx0,
        normals = smooth_normals, norm_indices = idx0,
        material = rayvertex::material_list(
          type = "color", diffuse = constant_color, culling = "none"
        )
      ))
    }
  } else if (!isTRUE(flat) && !is.null(scale) && identical(scale$mode, "continuous")) {
    vals <- as.numeric(panel$color)
    ok_v <- is.finite(vals)
    tri_ok <- ok_v[tris[, 1L]] & ok_v[tris[, 2L]] & ok_v[tris[, 3L]]
    meshes <- list()
    if (any(tri_ok)) {
      tex_file <- tempfile(fileext = ".png")
      on.exit(unlink(tex_file), add = TRUE)
      write_palette_texture(scale$palette, tex_file)
      span <- diff(scale$limits)
      eps <- 1 / (2 * max(length(scale$palette), 2L))
      t_norm <- if (span == 0) rep(0.5, length(vals)) else (vals - scale$limits[1L]) / span
      t_norm[!ok_v] <- 0.5
      u <- eps + pmin(pmax(t_norm, 0), 1) * (1 - 2 * eps)
      uv <- cbind(u, rep(0.5, length(u)))
      sub_tris <- tris[tri_ok, , drop = FALSE]
      idx0 <- sub_tris - 1L
      meshes[[length(meshes) + 1L]] <- rayvertex::construct_mesh(
        vertices = vertices, indices = idx0,
        normals = smooth_normals, norm_indices = idx0,
        texcoords = uv, tex_indices = idx0,
        material = rayvertex::material_list(
          type = "color", texture_location = tex_file, culling = "none"
        )
      )
    }
    if (any(!tri_ok)) {
      sub_tris <- tris[!tri_ok, , drop = FALSE]
      idx0 <- sub_tris - 1L
      meshes[[length(meshes) + 1L]] <- rayvertex::construct_mesh(
        vertices = vertices, indices = idx0,
        normals = smooth_normals, norm_indices = idx0,
        material = rayvertex::material_list(
          type = "color", diffuse = scale$na_color, culling = "none"
        )
      )
    }
  } else {
    if (!is.null(scale) && identical(scale$mode, "continuous")) {
      vals <- as.numeric(panel$color)
      v1 <- vals[tris[, 1L]]
      v2 <- vals[tris[, 2L]]
      v3 <- vals[tris[, 3L]]
      f1 <- is.finite(v1); f2 <- is.finite(v2); f3 <- is.finite(v3)
      cnt <- f1 + f2 + f3
      tri_vals <- rep(NA_real_, nrow(tris))
      has_val <- cnt > 0L
      tri_vals[has_val] <- (ifelse(f1[has_val], v1[has_val], 0) +
                            ifelse(f2[has_val], v2[has_val], 0) +
                            ifelse(f3[has_val], v3[has_val], 0)) / cnt[has_val]
      tri_colors <- cloud_point_colors(tri_vals, scale)
    } else {
      tri_colors <- colors[tris[, 1L]]
      if (!is.null(scale$na_color)) {
        miss <- tri_colors == scale$na_color
        if (any(miss)) {
          c2 <- colors[tris[miss, 2L]]
          c3 <- colors[tris[miss, 3L]]
          tri_colors[miss] <- ifelse(c2 != scale$na_color, c2, c3)
        }
      }
    }
    meshes <- build_grouped_tin_meshes(
      vertices, tris, tri_colors, flat = flat, smooth_normals = smooth_normals
    )
  }

  if (isTRUE(sides)) {
    y_base <- (settings$zlim[1L] - mid_z) * z_scale
    side_mesh <- build_surface_sides(vertices, tris, y_base, side_color)
    if (!is.null(side_mesh)) meshes <- c(meshes, list(side_mesh))
  }

  rasterize_scene_buffers(meshes, camera, frame, resolution)
}

resample_grid_heights <- function(panel, x_rng, y_rng, nr_s, nc_s) {
  z <- panel$z
  nr <- nrow(z)
  nc <- ncol(z)
  dx_s <- diff(x_rng) / nc_s
  dy_s <- diff(y_rng) / nr_s
  xs <- x_rng[1L] + (seq_len(nc_s) - 0.5) * dx_s
  ys <- y_rng[2L] - (seq_len(nr_s) - 0.5) * dy_s

  x_span <- panel$x[nc] - panel$x[1L]
  y_span <- panel$y[1L] - panel$y[nr]
  c_pos <- if (x_span > 0) 1 + (xs - panel$x[1L]) / x_span * (nc - 1L) else rep(1, nc_s)
  r_pos <- if (y_span > 0) 1 + (panel$y[1L] - ys) / y_span * (nr - 1L) else rep(1, nr_s)
  c_pos <- pmin(pmax(c_pos, 1), nc)
  r_pos <- pmin(pmax(r_pos, 1), nr)

  c0 <- pmin(as.integer(floor(c_pos)), nc - 1L)
  r0 <- pmin(as.integer(floor(r_pos)), nr - 1L)
  c1 <- c0 + 1L
  r1 <- r0 + 1L
  fc <- rep(c_pos - c0, each = nr_s)
  fr <- rep(r_pos - r0, times = nc_s)

  r0_v <- rep(r0, times = nc_s); r1_v <- rep(r1, times = nc_s)
  c0_v <- rep(c0, each = nr_s);  c1_v <- rep(c1, each = nr_s)
  z00 <- z[r0_v + (c0_v - 1L) * nr]
  z10 <- z[r1_v + (c0_v - 1L) * nr]
  z01 <- z[r0_v + (c1_v - 1L) * nr]
  z11 <- z[r1_v + (c1_v - 1L) * nr]

  w00 <- (1 - fr) * (1 - fc) * is.finite(z00)
  w10 <- fr * (1 - fc) * is.finite(z10)
  w01 <- (1 - fr) * fc * is.finite(z01)
  w11 <- fr * fc * is.finite(z11)
  w_sum <- w00 + w10 + w01 + w11

  out <- rep(NA_real_, nr_s * nc_s)
  ok <- w_sum > 0
  if (any(ok)) {
    num <- ifelse(is.finite(z00[ok]), z00[ok], 0) * w00[ok] +
           ifelse(is.finite(z10[ok]), z10[ok], 0) * w10[ok] +
           ifelse(is.finite(z01[ok]), z01[ok], 0) * w01[ok] +
           ifelse(is.finite(z11[ok]), z11[ok], 0) * w11[ok]
    out[ok] <- num / w_sum[ok]
  }
  matrix(out, nrow = nr_s, ncol = nc_s)
}

rasterize_base_plane <- function(panel, settings, camera, frame, resolution,
                                 base_color, base_shadow) {
  if (identical(panel$type, "tin")) {
    x_rng <- panel$x
    y_rng <- panel$y
  } else {
    valid <- is.finite(panel$z)
    x_rng <- range(panel$x[colSums(valid) > 0L])
    y_rng <- range(panel$y[rowSums(valid) > 0L])
  }
  z_scale <- frame_z_scale(settings)
  mid_z <- mean(settings$zlim)
  y_base <- (settings$zlim[1L] - mid_z) * z_scale
  cx <- settings$center[1L]
  cy <- settings$center[2L]

  bv <- rbind(
    c(x_rng[1L] - cx, y_base, cy - y_rng[1L]),
    c(x_rng[2L] - cx, y_base, cy - y_rng[1L]),
    c(x_rng[2L] - cx, y_base, cy - y_rng[2L]),
    c(x_rng[1L] - cx, y_base, cy - y_rng[2L])
  )
  bi <- rbind(c(0L, 1L, 2L), c(0L, 2L, 3L))
  bn <- matrix(c(0, 1, 0), nrow = 4L, ncol = 3L, byrow = TRUE)

  dx_span <- diff(x_rng)
  dy_span <- diff(y_rng)
  if (isTRUE(base_shadow) && dx_span > 0 && dy_span > 0) {
    nr_s <- 160L
    nc_s <- 160L
    if (identical(panel$type, "tin")) {
      verts <- panel$vertices
      z_above <- pmax((verts$Z - settings$zlim[1L]) * z_scale, 0)
      h_mat <- .Call(
        C_rasterize_tin_heights,
        as.double(verts$X), as.double(verts$Y), as.double(z_above),
        panel$triangles,
        as.double(x_rng[1L]), as.double(x_rng[2L]),
        as.double(y_rng[1L]), as.double(y_rng[2L]),
        nr_s, nc_s
      )
    } else {
      z_grid <- resample_grid_heights(panel, x_rng, y_rng, nr_s, nc_s)
      h_mat <- pmax((z_grid - settings$zlim[1L]) * z_scale, 0)
    }
    shadow <- .Call(
      C_base_plane_shadow,
      h_mat,
      as.double(dx_span / nc_s),
      as.double(dy_span / nr_s)
    )
    base_rgb <- as.numeric(grDevices::col2rgb(base_color)) / 255
    img <- array(0, dim = c(nr_s, nc_s, 3L))
    for (ch in 1:3) img[, , ch] <- base_rgb[ch] * shadow
    tex_file <- tempfile(fileext = ".png")
    on.exit(unlink(tex_file), add = TRUE)
    png::writePNG(img, target = tex_file)
    eps <- 1e-4
    buv <- rbind(
      c(eps, eps),
      c(1 - eps, eps),
      c(1 - eps, 1 - eps),
      c(eps, 1 - eps)
    )
    mesh <- rayvertex::construct_mesh(
      vertices = bv, indices = bi,
      normals = bn, norm_indices = bi,
      texcoords = buv, tex_indices = bi,
      material = rayvertex::material_list(
        type = "color", texture_location = tex_file, culling = "none"
      )
    )
  } else {
    mesh <- rayvertex::construct_mesh(
      vertices = bv, indices = bi,
      normals = bn, norm_indices = bi,
      material = rayvertex::material_list(
        type = "color", diffuse = base_color, culling = "none"
      )
    )
  }

  buffers <- rasterize_scene_buffers(list(mesh), camera, frame, resolution)
  list(
    r = buffers$r,
    g = buffers$g,
    b = buffers$b,
    a = buffers$a,
    positionz = buffers$positionz
  )
}

surface_normal_terms <- function(buffers, camera, light_azimuth, light_elevation) {
  pixels <- which(buffers$a > 0)
  if (!length(pixels)) {
    return(list(pixels = integer(), ndotl = numeric(), nup = numeric(), underside = logical()))
  }

  az <- light_azimuth / 180
  el <- light_elevation / 180
  light_world <- c(sinpi(az) * cospi(el), sinpi(el), -cospi(az) * cospi(el))
  light_cam <- drop(camera$view[1:3, 1:3] %*% light_world)
  up_cam <- camera$view[1:3, 2L]

  nx <- buffers$normalx[pixels]
  ny <- buffers$normaly[pixels]
  nz <- buffers$normalz[pixels]
  len <- sqrt(nx^2 + ny^2 + nz^2)
  ok <- is.finite(len) & len > .Machine$double.eps
  nx[ok] <- nx[ok] / len[ok]
  ny[ok] <- ny[ok] / len[ok]
  nz[ok] <- nz[ok] / len[ok]
  nx[!ok] <- 0; ny[!ok] <- 0; nz[!ok] <- 1

  # Flip normals when viewing the underside of a floating surface.
  underside <- nz < 0
  flip <- ifelse(underside, -1, 1)
  nx <- nx * flip; ny <- ny * flip; nz <- nz * flip

  ndotl <- pmax(nx * light_cam[1L] + ny * light_cam[2L] + nz * light_cam[3L], 0)
  nup <- pmax(nx * up_cam[1L] + ny * up_cam[2L] + nz * up_cam[3L], 0)
  list(pixels = pixels, ndotl = ndotl, nup = nup, underside = underside)
}

# Shading sRGB channels in linear light simplifies to multiplying by shade^(1 / 2.2).
apply_surface_shade <- function(shade, strength = 1) {
  if (strength <= 0) return(1)
  pmin(pmax(shade, 0), 1)^(strength / 2.2)
}

surface_hillshade <- function(buffers, camera, light_azimuth, light_elevation,
                              shade_underside = FALSE) {
  out <- matrix(1, nrow = nrow(buffers$a), ncol = ncol(buffers$a))
  terms <- surface_normal_terms(buffers, camera, light_azimuth, light_elevation)
  if (!length(terms$pixels)) return(out)

  val <- pmin(pmax(0.42 + 0.13 * terms$nup + 0.45 * terms$ndotl, 0), 1)
  if (isTRUE(shade_underside) && any(terms$underside)) {
    val[terms$underside] <- val[terms$underside] * 0.68
  }
  out[terms$pixels] <- val
  out
}

surface_matte_shade <- function(buffers, camera, light_azimuth, light_elevation) {
  occupied <- buffers$a > 0
  out <- matrix(1, nrow = nrow(occupied), ncol = ncol(occupied))
  pixels <- which(occupied)
  if (!length(pixels)) return(out)

  to_cam <- function(az_deg, el_deg) {
    az <- az_deg / 180
    el <- el_deg / 180
    w <- c(sinpi(az) * cospi(el), sinpi(el), -cospi(az) * cospi(el))
    drop(camera$view[1:3, 1:3] %*% w)
  }
  l1 <- to_cam(light_azimuth, light_elevation)
  l2 <- to_cam((light_azimuth + 120) %% 360, max(35, light_elevation - 5))
  up_cam <- camera$view[1:3, 2L]

  nx <- buffers$normalx[pixels]
  ny <- buffers$normaly[pixels]
  nz <- buffers$normalz[pixels]
  len <- sqrt(nx^2 + ny^2 + nz^2)
  ok <- is.finite(len) & len > .Machine$double.eps
  nx[ok] <- nx[ok] / len[ok]
  ny[ok] <- ny[ok] / len[ok]
  nz[ok] <- nz[ok] / len[ok]
  nx[!ok] <- 0; ny[!ok] <- 0; nz[!ok] <- 1

  underside <- nz < 0
  flip <- ifelse(underside, -1, 1)
  nx <- nx * flip; ny <- ny * flip; nz <- nz * flip

  ndotl1 <- pmax(nx * l1[1L] + ny * l1[2L] + nz * l1[3L], 0)
  ndotl2 <- pmax(nx * l2[1L] + ny * l2[2L] + nz * l2[3L], 0)
  nup <- pmax(nx * up_cam[1L] + ny * up_cam[2L] + nz * up_cam[3L], 0)

  val <- 0.50 + 0.18 * nup + 0.38 * ndotl1 + 0.10 * ndotl2
  if (any(underside)) val[underside] <- val[underside] * 0.62
  out[pixels] <- pmin(pmax(val, 0), 1)
  out
}

fill_surface_map_na <- function(mat, fallback = 1) {
  mask <- is.finite(mat)
  if (all(mask)) return(mat)
  nr <- nrow(mat)
  nc <- ncol(mat)
  mat[!mask] <- 0
  for (pass in 1:3) {
    missing <- !mask
    if (!any(missing)) break
    acc <- matrix(0, nrow = nr, ncol = nc)
    cnt <- matrix(0L, nrow = nr, ncol = nc)
    add_shift <- function(r_to, c_to, r_from, c_from) {
      ok <- mask[r_from, c_from, drop = FALSE]
      if (!any(ok)) return()
      cnt[r_to, c_to] <<- cnt[r_to, c_to] + ok
      acc[r_to, c_to] <<- acc[r_to, c_to] + mat[r_from, c_from, drop = FALSE] * ok
    }
    if (nr > 1L) {
      add_shift(2:nr, 1:nc, 1:(nr - 1L), 1:nc)
      add_shift(1:(nr - 1L), 1:nc, 2:nr, 1:nc)
    }
    if (nc > 1L) {
      add_shift(1:nr, 2:nc, 1:nr, 1:(nc - 1L))
      add_shift(1:nr, 1:(nc - 1L), 1:nr, 2:nc)
    }
    fill <- missing & cnt > 0L
    if (!any(fill)) break
    mat[fill] <- acc[fill] / cnt[fill]
    mask[fill] <- TRUE
  }
  if (any(!mask)) mat[!mask] <- fallback
  mat
}

sample_surface_uv <- function(mat, uvx, uvy, pixels) {
  nr <- nrow(mat)
  nc <- ncol(mat)
  eps <- 1e-5
  span <- 1 - 2 * eps
  u <- pmin(pmax((uvx[pixels] - eps) / span, 0), 1)
  v <- pmin(pmax((1 - eps - uvy[pixels]) / span, 0), 1)
  c_pos <- 1 + u * (nc - 1L)
  r_pos <- 1 + v * (nr - 1L)
  c0 <- pmin(pmax(as.integer(floor(c_pos)), 1L), nc - 1L)
  r0 <- pmin(pmax(as.integer(floor(r_pos)), 1L), nr - 1L)
  fc <- c_pos - c0
  fr <- r_pos - r0
  v00 <- mat[r0 + (c0 - 1L) * nr]
  v10 <- mat[(r0 + 1L) + (c0 - 1L) * nr]
  v01 <- mat[r0 + c0 * nr]
  v11 <- mat[(r0 + 1L) + c0 * nr]
  (1 - fr) * (1 - fc) * v00 + fr * (1 - fc) * v10 +
    (1 - fr) * fc * v01 + fr * fc * v11
}

surface_rayshader_maps <- function(panel, light_azimuth, light_elevation, z_scale) {
  if (!requireNamespace("rayshader", quietly = TRUE)) {
    stop('Package `rayshader` is required for `shading = "rayshader"`.', call. = FALSE)
  }
  cell_res <- mean(c(abs(mean(diff(panel$x))), abs(mean(diff(panel$y)))))
  ray_zscale <- cell_res / z_scale
  rmat <- t(panel$z)
  cast <- rayshader::ray_shade(
    rmat, sunaltitude = light_elevation, sunangle = light_azimuth,
    zscale = ray_zscale, lambert = FALSE, multicore = FALSE
  )
  amb <- rayshader::ambient_shade(rmat, zscale = ray_zscale, multicore = FALSE)
  list(
    cast = pmin(pmax(fill_surface_map_na(cast, fallback = 1), 0), 1),
    amb = pmin(pmax(fill_surface_map_na(amb, fallback = 1), 0), 1)
  )
}

surface_rayshader_shade <- function(buffers, camera, light_azimuth, light_elevation,
                                    maps, shade_underside = FALSE) {
  out <- matrix(1, nrow = nrow(buffers$a), ncol = ncol(buffers$a))
  terms <- surface_normal_terms(buffers, camera, light_azimuth, light_elevation)
  if (!length(terms$pixels)) return(out)

  val <- pmin(pmax(0.42 + 0.13 * terms$nup + 0.45 * terms$ndotl, 0), 1)
  uvx <- buffers$uvx[terms$pixels]
  uvy <- buffers$uvy[terms$pixels]
  is_top <- is.finite(uvx) & is.finite(uvy) & uvx > 0 & uvy > 0
  if (any(is_top)) {
    top_px <- terms$pixels[is_top]
    cast <- sample_surface_uv(maps$cast, buffers$uvx, buffers$uvy, top_px)
    amb <- sample_surface_uv(maps$amb, buffers$uvx, buffers$uvy, top_px)
    ambient <- (0.36 + 0.14 * terms$nup[is_top]) * (0.45 + 0.55 * amb)
    direct <- 0.62 * terms$ndotl[is_top] * (0.10 + 0.90 * cast)
    val[is_top] <- pmin(pmax(ambient + direct, 0), 1)
  }
  if (isTRUE(shade_underside) && any(terms$underside)) {
    val[terms$underside] <- val[terms$underside] * 0.68
  }
  out[terms$pixels] <- val
  out
}

render_surface_buffers <- function(panel, colors, settings, camera, frame, resolution,
                                   surface_options, edl_strength, scale = NULL) {
  shading <- surface_options$shading
  shading_strength <- if (is.null(surface_options$shading_strength)) 1 else surface_options$shading_strength
  flat <- isTRUE(surface_options$flat)
  is_tin <- identical(panel$type, "tin")
  ray_maps <- NULL
  if (is_tin) {
    if (identical(shading, "rayshader")) {
      stop('`shading = "rayshader"` is only supported for regular-grid surfaces; use "matte", "combined", or "hillshade" for TIN surfaces.',
           call. = FALSE)
    }
    buffers <- rasterize_tin_mesh(
      panel, colors, settings, camera, frame, resolution,
      sides = surface_options$sides, side_color = surface_options$side_color,
      flat = flat, constant_color = surface_options$color, scale = scale
    )
  } else {
    need_ray <- identical(shading, "rayshader") && shading_strength > 0
    if (need_ray) {
      ray_maps <- surface_rayshader_maps(
        panel, surface_options$light_azimuth, surface_options$light_elevation,
        frame_z_scale(settings)
      )
    }
    buffers <- rasterize_surface_mesh(
      panel, colors, settings, camera, frame, resolution,
      sides = surface_options$sides, side_color = surface_options$side_color,
      need_uv = need_ray, flat = flat, constant_color = surface_options$color
    )
  }

  shade <- 1
  if (identical(shading, "matte")) {
    if (shading_strength > 0) {
      shade <- surface_matte_shade(
        buffers, camera, surface_options$light_azimuth, surface_options$light_elevation
      )
      if (edl_strength > 0) {
        depth <- if (frame$fov == 0) buffers$depth else buffers$linear_depth
        edl <- eye_dome_shade(depth, buffers$a > 0, frame$side, min(edl_strength, 8))
        shade <- pmin(shade * (0.64 + 0.36 * edl) * 1.08, 1)
      }
      if (shading_strength != 1) {
        shade <- pmin(pmax(shade, 0), 1)^shading_strength
      }
    }
  } else if (identical(shading, "rayshader")) {
    if (shading_strength > 0) {
      shade <- surface_rayshader_shade(
        buffers, camera, surface_options$light_azimuth, surface_options$light_elevation,
        ray_maps, shade_underside = flat
      )
      shade <- apply_surface_shade(shade, shading_strength)
    }
  } else if (!identical(shading, "none") && shading_strength > 0) {
    if (shading %in% c("hillshade", "combined")) {
      shade <- surface_hillshade(
        buffers, camera, surface_options$light_azimuth, surface_options$light_elevation,
        shade_underside = flat
      )
    }
    if (shading %in% c("edl", "combined") && edl_strength > 0) {
      depth <- if (frame$fov == 0) buffers$depth else buffers$linear_depth
      edl <- eye_dome_shade(depth, buffers$a > 0, frame$side, edl_strength)
      shade <- shade * edl
    }
    shade <- apply_surface_shade(shade, shading_strength)
  }

  alpha <- if (is.null(surface_options$alpha)) 1 else surface_options$alpha
  surface_buf <- list(
    r = buffers$r * shade,
    g = buffers$g * shade,
    b = buffers$b * shade,
    a = buffers$a * alpha,
    positionz = buffers$positionz
  )
  if (isTRUE(surface_options$base_plane)) {
    base_buf <- rasterize_base_plane(
      panel, settings, camera, frame, resolution,
      base_color = surface_options$base_color,
      base_shadow = surface_options$base_shadow
    )
    return(list(base_buf, surface_buf))
  }
  list(surface_buf)
}

render_surface_layer <- function(panel, colors, settings, camera, frame, resolution,
                                 surface_options, edl_strength, scale = NULL) {
  bufs <- render_surface_buffers(
    panel, colors, settings, camera, frame, resolution,
    surface_options, edl_strength, scale = scale
  )
  if (length(bufs) == 1L) cloud_rgba(bufs[[1L]], shade = 1) else composite_scene_layers(bufs)
}
