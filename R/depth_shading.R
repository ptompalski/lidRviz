eye_dome_shade <- function(depth, occupied, depth_span, strength) {
  nr <- nrow(depth)
  nc <- ncol(depth)
  pixels <- which(occupied)
  z <- depth[pixels] / depth_span
  if (!length(z) || !all(is.finite(z))) stop("Expected finite depth for visible point pixels.")
  lookup <- integer(length(depth))
  lookup[pixels] <- seq_along(pixels)
  row <- (pixels - 1L) %% nr + 1L
  col <- (pixels - 1L) %/% nr + 1L
  directions <- cbind(cospi((0:7) / 4), sinpi((0:7) / 4))

  neighbors <- function(evaluate, distance) {
    offsets <- unique(round(distance * directions))
    for (i in seq_len(nrow(offsets))) {
      dr <- offsets[i, 1]
      dc <- offsets[i, 2]
      from <- which(row + dr >= 1L & row + dr <= nr & col + dc >= 1L & col + dc <= nc)
      to <- lookup[pixels[from] + dr + dc * nr]
      visible <- to > 0L
      evaluate(from[visible], to[visible], dr^2 + dc^2)
    }
  }

  combined <- numeric(length(z))
  scales <- c(1L, 2L, 4L)
  # Favor the two smoother passes so individual disks don't acquire black outlines.
  blend <- c(0.25, 0.375, 0.375)
  for (i in seq_along(scales)) {
    scale <- scales[i]
    # Sample wider rings on the original z-buffer so coarse shading cannot fill gaps.
    response <- numeric(length(z))
    neighbors(function(from, to, distance2) {
      response[from] <<- response[from] + pmax(z[from] - z[to], 0)
    }, 4L * scale)
    shade <- exp(-strength * response / scale)

    if (scale > 1L) {
      # Smooth the wide passes within a depth layer, not across overlapping crowns.
      smoothed <- shade
      weights <- rep(1, length(z))
      neighbors(function(from, to, distance2) {
        weight <- exp(-0.5 * (distance2 / scale^2 + ((z[from] - z[to]) / 0.02)^2))
        smoothed[from] <<- smoothed[from] + weight * shade[to]
        weights[from] <<- weights[from] + weight
      }, scale)
      shade <- smoothed / weights
    }
    combined <- combined + blend[i] * shade
  }

  out <- matrix(1, nr, nc)
  # Keep the strongest occlusion gray rather than black.
  out[pixels] <- 0.24 + 0.76 * combined
  out
}

cloud_rgba <- function(buffers, shade = 1, fade = 0) {
  orient <- function(x) t(x[, ncol(x):1L, drop = FALSE])
  average2 <- function(x) {
    rows <- seq.int(1L, nrow(x), 2L)
    cols <- seq.int(1L, ncol(x), 2L)
    (x[rows, cols, drop = FALSE] + x[rows, cols + 1L, drop = FALSE] +
       x[rows + 1L, cols, drop = FALSE] + x[rows + 1L, cols + 1L, drop = FALSE]) / 4
  }
  alpha <- average2(orient(buffers$a))
  denom <- pmax(alpha, .Machine$double.eps)
  rgb <- lapply(buffers[c("r", "g", "b")], function(channel) {
    color <- channel * shade * (1 - fade) + 0.9 * fade
    average2(orient(color * buffers$a)) / denom
  })
  array(c(unlist(rgb, use.names = FALSE), alpha), dim = c(dim(alpha), 4L))
}

cloud_premult_rgba <- function(buffers) {
  orient <- function(x) t(x[, ncol(x):1L, drop = FALSE])
  average2 <- function(x) {
    rows <- seq.int(1L, nrow(x), 2L)
    cols <- seq.int(1L, ncol(x), 2L)
    (x[rows, cols, drop = FALSE] + x[rows, cols + 1L, drop = FALSE] +
       x[rows + 1L, cols, drop = FALSE] + x[rows + 1L, cols + 1L, drop = FALSE]) / 4
  }
  alpha <- average2(orient(buffers$a))
  denom <- pmax(alpha, .Machine$double.eps)
  rgb <- lapply(buffers[c("r", "g", "b")], function(channel) {
    average2(orient(channel)) / denom
  })
  array(c(unlist(rgb, use.names = FALSE), alpha), dim = c(dim(alpha), 4L))
}

composite_scene_layers <- function(layers) {
  composited <- .Call(
    C_composite_layers,
    lapply(layers, `[[`, "r"),
    lapply(layers, `[[`, "g"),
    lapply(layers, `[[`, "b"),
    lapply(layers, `[[`, "a"),
    lapply(layers, `[[`, "positionz")
  )
  cloud_premult_rgba(composited)
}
