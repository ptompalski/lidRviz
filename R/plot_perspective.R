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

cloud_perspective_frame <- function(settings, camera, fit = FALSE, fov = NULL) {
  frame <- plot_orthographic_frame(settings, camera)
  focal <- if (is.null(fov)) 4 else 0.5 / tanpi(fov / 360)
  if (fit) {
    corners <- plot_box_corners(settings) %*% t(camera$view[1:3, 1:3])
    # Leave room both on screen and in front of the camera.
    front <- max(corners[, 3])
    corner_radius <- pmax(abs(corners[, 1]), abs(corners[, 2]))
    frame$side <- max(frame$side, (corners[, 3] + focal * corner_radius / 0.43) / focal,
                      front / (0.9 * focal), abs(corners[, 3]) / 1.9)
  }
  # Match the nominal plot scale at the frame centre.
  distance <- focal * frame$side
  if (fit) frame$near_plane <- min(0.1, frame$side / 2, (distance - front) / 2)
  view <- perspective_camera(distance * camera$view[3, 1:3])
  focal <- distance / frame$side
  frame$distance <- distance
  frame$fov <- if (is.null(fov)) 2 * atan(0.5 / focal) * 180 / pi else fov
  frame$depth <- view$depth
  frame$project <- function(x) focal * view$slope(matrix(x, ncol = 3)) + 0.5
  frame
}
