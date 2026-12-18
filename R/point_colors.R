cloud_missing_color <- "#B3B3B3"

cloud_color_scale <- function(data, color_by, color_mode, color_range, height_range, palette,
                              zlim, z_extent) {
  if (!is.character(color_by) || length(color_by) != 1L || is.na(color_by) ||
      !nzchar(color_by)) {
    stop("`color_by` must be a single column name.", call. = FALSE)
  }
  if (sum(names(data) == color_by, na.rm = TRUE) != 1L) {
    stop(sprintf("`color_by` must match one column in `data`; got '%s'.", color_by),
         call. = FALSE)
  }
  values <- data[[color_by]]
  numeric_values <- is.numeric(values) && !is.complex(values)
  if (!is.null(dim(values)) ||
      !(numeric_values || is.factor(values) || is.character(values) || is.logical(values))) {
    stop("The `color_by` column must be a numeric, factor, character, or logical vector.",
         call. = FALSE)
  }
  if (color_mode == "auto") color_mode <- if (numeric_values) "continuous" else "categorical"

  range_name <- "color_range"
  if (!is.null(height_range)) {
    if (color_by != "Z" || color_mode != "continuous") {
      stop("`height_range` is only used for continuous colouring by Z.", call. = FALSE)
    }
    if (!is.null(color_range)) {
      stop("Supply only one of `height_range` and `color_range`.", call. = FALSE)
    }
    color_range <- height_range
    range_name <- "height_range"
  }
  if (color_mode == "categorical") {
    if (!is.null(color_range)) {
      stop("`color_range` is only used for continuous colouring.", call. = FALSE)
    }
    return(categorical_color_scale(values, palette, color_by))
  }
  if (!numeric_values) {
    stop("Continuous colouring requires a numeric `color_by` column.", call. = FALSE)
  }
  if (!is.null(color_range)) {
    check_cloud_limits(color_range, range_name)
  } else if (color_by == "Z") {
    color_range <- cloud_height_color_limits(z_extent, zlim)
  }
  if (is.null(palette)) palette <- viridisLite::viridis(128)
  palette <- opaque_point_palette(palette, minimum = 2L)

  missing <- FALSE
  if (color_by != "Z") {
    valid <- is.finite(values)
    missing <- !all(valid)
    if (is.null(color_range) && any(valid)) {
      if (missing) values <- values[valid]
      color_range <- c(min(values), max(values))
      if (color_range[1] != color_range[2]) check_cloud_limits(color_range, range_name)
    }
  }
  if (!is.null(color_range) && color_range[1] == color_range[2]) {
    palette <- palette[ceiling(length(palette) / 2)]
  }
  list(mode = "continuous", column = color_by, palette = palette,
       limits = color_range, missing = missing)
}

cloud_height_color_limits <- function(z, zlim) {
  if (is.null(zlim)) zlim <- c(min(-0.5, z), max(0, z))
  if (zlim[2] > 0) c(max(0, zlim[1]), zlim[2]) else zlim
}

categorical_color_scale <- function(values, palette, color_by) {
  valid <- cloud_color_valid(values)
  missing <- !all(valid)
  categories <- sort(unique(if (missing) values[valid] else values))
  if (is.null(palette)) {
    palette <- grDevices::hcl.colors(length(categories), "Dark 3")
  } else {
    palette <- opaque_point_palette(palette)
    if (!is.null(names(palette))) {
      if (anyNA(names(palette)) || any(!nzchar(names(palette))) || anyDuplicated(names(palette))) {
        stop("A named `palette` must have unique, non-empty category names.", call. = FALSE)
      }
      indices <- match(as.character(categories), names(palette))
      if (anyNA(indices)) {
        category <- categories[which(is.na(indices))[1L]]
        stop(sprintf("Named `palette` has no colour for category '%s'.", category), call. = FALSE)
      }
      palette <- palette[indices]
    } else if (length(palette) < length(categories)) {
      stop("`palette` needs at least one colour per observed category.", call. = FALSE)
    }
  }
  list(mode = "categorical", column = color_by, categories = categories,
       palette = palette[seq_along(categories)], labels = as.character(categories),
       missing = missing)
}

cloud_color_valid <- function(values) {
  valid <- if (is.numeric(values)) is.finite(values) else !is.na(values)
  if (is.character(values) || is.factor(values)) valid <- valid & values != ""
  valid
}

cloud_point_colors <- function(values, scale) {
  colors <- rep(cloud_missing_color, length(values))
  valid <- cloud_color_valid(values)
  if (scale$mode == "categorical") {
    colors[valid] <- scale$palette[match(values[valid], scale$categories)]
  } else if (!is.null(scale$limits)) {
    colors[valid] <- if (length(scale$palette) == 1L) scale$palette else {
      scale_point_colors(values[valid], scale$limits, scale$palette)
    }
  }
  colors
}

opaque_point_palette <- function(palette, minimum = 1L) {
  if (!is.character(palette) || !is.null(dim(palette)) || length(palette) < minimum ||
      anyNA(palette)) {
    stop(sprintf("`palette` must contain at least %d opaque R colour(s).", minimum),
         call. = FALSE)
  }
  rgba <- grDevices::col2rgb(palette, alpha = TRUE)
  if (any(rgba[4, ] != 255)) stop("`palette` colours must be opaque.", call. = FALSE)
  colors <- grDevices::rgb(t(rgba[1:3, ]), maxColorValue = 255)
  names(colors) <- names(palette)
  colors
}
