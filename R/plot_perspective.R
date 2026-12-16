perspective_camera <- function(eye) {
  distance <- sqrt(sum(eye^2))
  towards <- eye / distance
  right <- c(towards[3], 0, -towards[1])
  right <- right / sqrt(sum(right^2))
  up <- c(towards[2] * right[3], towards[3] * right[1] - towards[1] * right[3],
          -towards[2] * right[1])
  depth <- function(x) distance - drop(x %*% towards)
  slope <- function(x) (x %*% cbind(right, up)) / depth(x)
  list(slope = slope, depth = depth, eye = eye)
}

plot_mild_perspective_frame <- function(settings, camera, fit = FALSE) {
  frame <- plot_orthographic_frame(settings, camera)
  if (fit) {
    corners <- plot_box_corners(settings) %*% t(camera$view[1:3, 1:3])
    # Widen only when perspective or the far plane would crowd the plot box.
    corner_radius <- pmax(abs(corners[, 1]), abs(corners[, 2]))
    frame$side <- max(frame$side, (corners[, 3] + 4 * corner_radius / 0.43) / 4,
                      abs(corners[, 3]) / 1.9)
  }
  # Match the orthographic scale at the plot center, from a distant camera.
  distance <- 4 * frame$side
  view <- perspective_camera(distance * camera$view[3, 1:3])
  focal <- distance / frame$side
  frame$distance <- distance
  frame$fov <- 2 * atan(0.5 / focal) * 180 / pi
  frame$depth <- view$depth
  frame$project <- function(x) focal * view$slope(matrix(x, ncol = 3)) + 0.5
  frame
}
