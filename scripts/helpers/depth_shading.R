depth_edge_shade <- function(depth, occupied, radii, strength = 1.8) {
  nr <- nrow(depth)
  nc <- ncol(depth)
  response <- matrix(0, nr, nc)
  for (r in radii) {
    offsets <- expand.grid(dy = c(-r, 0, r), dx = c(-r, 0, r))
    for (i in which(offsets$dx != 0 | offsets$dy != 0)) {
      dx <- offsets$dx[i]
      dy <- offsets$dy[i]
      rows <- seq.int(1L + max(0, -dy), nr - max(0, dy))
      cols <- seq.int(1L + max(0, -dx), nc - max(0, dx))
      neighbors <- occupied[rows, cols] & occupied[rows + dy, cols + dx]
      # Only a nearer return can darken this pixel; empty space is not geometry.
      delta <- depth[rows, cols] - depth[rows + dy, cols + dx]
      weight <- pmin(pmax((delta - 0.2) / 2.5, 0), 1)
      response[rows, cols] <- response[rows, cols] + ifelse(neighbors, weight, 0)
    }
  }
  pmax(exp(-strength * response / (8 * length(radii))), 0.62)
}

depth_fade <- function(depth, occupied, limits, max_fade = 0.40) {
  fade <- matrix(0, nrow(depth), ncol(depth))
  span <- diff(limits)
  if (span > 0) {
    fraction <- (depth[occupied] - limits[1]) / span
    fade[occupied] <- max_fade * pmin(pmax(fraction, 0), 1)
  }
  fade
}
