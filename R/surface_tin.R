#' Build a triangulated irregular network (TIN) surface from 3D points
#'
#' Create a 2D Delaunay triangulation of \code{(X, Y)} coordinates with
#' elevation or height \code{Z} at each vertex. Pass the returned
#' \code{"lidRviz_tin"} object directly to \code{\link{plot_surface}()} or
#' \code{\link{add_surface}()}.
#'
#' @param data A \pkg{lidR} LAS object or a data frame with finite numeric
#'   columns \code{X}, \code{Y}, and \code{Z} in metres. Additional columns
#'   (such as intensity or tree ID) are preserved on the vertices and can be
#'   used with \code{color_by}.
#' @param res Optional cell size in metres. When supplied, only the highest
#'   point in each \code{res x res} horizontal cell is kept before
#'   triangulation, producing a clean upper-canopy mesh from dense point
#'   clouds. NULL uses all points.
#' @param min_z Optional minimum \code{Z} threshold in metres. Points below
#'   \code{min_z} are excluded before decimation and triangulation (for
#'   example, \code{min_z = 2} drops ground returns when building a floating
#'   canopy surface).
#' @param max_edge Optional maximum horizontal triangle edge length in metres.
#'   Triangles with any edge longer than \code{max_edge} are removed to avoid
#'   long slivers across gaps or concave boundaries. Defaults to
#'   \code{4 * res} when \code{res} is supplied, or \code{Inf} (keep all
#'   triangles) when \code{res} is NULL.
#' @param triangles Optional 3-column integer matrix of 1-based vertex indices
#'   into \code{data} to supply an existing triangulation directly instead of
#'   computing a Delaunay triangulation. Cannot be combined with \code{res},
#'   \code{min_z}, or \code{max_edge}.
#'
#' @return An object of class \code{"lidRviz_tin"} containing \code{vertices}
#'   (data frame), \code{triangles} (3-column 1-based integer matrix), and
#'   \code{bounds} (X, Y, and Z coordinate ranges).
#'
#' @examples
#' set.seed(1)
#' pts <- data.frame(
#'   X = runif(80, -10, 10),
#'   Y = runif(80, -10, 10)
#' )
#' pts$Z <- 6 + 10 * exp(-(pts$X^2 + pts$Y^2) / 40) + runif(80, 0, 2)
#' tin <- surface_tin(pts, res = 2.5)
#' plot_surface(
#'   tin,
#'   surface = surface_style(
#'     color = "#F4F5F7", flat = TRUE, shading = "matte", base_plane = TRUE
#'   ),
#'   render = render_options(panel_px = 200)
#' )
#' @export
surface_tin <- function(data, res = NULL, min_z = NULL, max_edge = NULL,
                        triangles = NULL) {
  df <- cloud_data(data)
  cloud_coordinate_bounds(df)

  if (!is.null(triangles)) {
    if (!is.null(res) || !is.null(min_z) || !is.null(max_edge)) {
      stop("`triangles` cannot be combined with `res`, `min_z`, or `max_edge`.",
           call. = FALSE)
    }
    tris <- check_tin_triangles(triangles, nrow(df))
    return(finalize_tin_mesh(df, tris))
  }

  if (!is.null(min_z)) {
    if (!finite_cloud_vector(min_z, 1L)) {
      stop("`min_z` must be a single finite number or NULL.", call. = FALSE)
    }
    df <- df[df$Z >= min_z, , drop = FALSE]
  }
  if (!is.null(res)) {
    if (!finite_cloud_vector(res, 1L) || res <= 0) {
      stop("`res` must be a positive finite cell size in metres.", call. = FALSE)
    }
  }
  if (!is.null(max_edge)) {
    if (!is.numeric(max_edge) || length(max_edge) != 1L || is.na(max_edge) || max_edge <= 0) {
      stop("`max_edge` must be a positive number, Inf, or NULL.", call. = FALSE)
    }
  } else if (!is.null(res)) {
    max_edge <- 4 * res
  } else {
    max_edge <- Inf
  }

  if (nrow(df) < 3L) {
    stop("At least 3 points are required to build a TIN surface.", call. = FALSE)
  }

  if (!is.null(res)) {
    df <- select_highest_per_cell(df, res)
  }
  df <- deduplicate_xy_highest(df)
  if (nrow(df) < 3L) {
    stop("At least 3 distinct (X, Y) points are required to build a TIN surface.",
         call. = FALSE)
  }

  tris <- .Call(C_delaunay_triangulate, as.numeric(df$X), as.numeric(df$Y))
  if (nrow(tris) == 0L) {
    stop("Points are collinear and do not form any valid triangles.", call. = FALSE)
  }

  if (is.finite(max_edge)) {
    x <- df$X
    y <- df$Y
    d12 <- (x[tris[, 2L]] - x[tris[, 1L]])^2 + (y[tris[, 2L]] - y[tris[, 1L]])^2
    d23 <- (x[tris[, 3L]] - x[tris[, 2L]])^2 + (y[tris[, 3L]] - y[tris[, 2L]])^2
    d31 <- (x[tris[, 1L]] - x[tris[, 3L]])^2 + (y[tris[, 1L]] - y[tris[, 3L]])^2
    keep <- pmax(d12, d23, d31) <= max_edge^2
    tris <- tris[keep, , drop = FALSE]
    if (nrow(tris) == 0L) {
      stop("No triangles remain after applying `max_edge`.", call. = FALSE)
    }
  }

  finalize_tin_mesh(df, tris)
}

#' @export
print.lidRviz_tin <- function(x, ...) {
  cat(sprintf("<lidRviz_tin> %d vertices, %d triangles\n",
              nrow(x$vertices), nrow(x$triangles)))
  cat(sprintf("  X: [%.2f, %.2f]  Y: [%.2f, %.2f]  Z: [%.2f, %.2f]\n",
              x$bounds$X[1L], x$bounds$X[2L],
              x$bounds$Y[1L], x$bounds$Y[2L],
              x$bounds$Z[1L], x$bounds$Z[2L]))
  invisible(x)
}

select_highest_per_cell <- function(df, res) {
  cx <- floor((df$X - min(df$X)) / res)
  cy <- floor((df$Y - min(df$Y)) / res)
  ord <- order(cx, cy, -df$Z)
  cx_ord <- cx[ord]
  cy_ord <- cy[ord]
  first <- c(TRUE, cx_ord[-1L] != cx_ord[-length(cx_ord)] |
                   cy_ord[-1L] != cy_ord[-length(cy_ord)])
  df[ord[first], , drop = FALSE]
}

deduplicate_xy_highest <- function(df) {
  ord <- order(df$X, df$Y, -df$Z)
  x_ord <- df$X[ord]
  y_ord <- df$Y[ord]
  first <- c(TRUE, x_ord[-1L] != x_ord[-length(x_ord)] |
                   y_ord[-1L] != y_ord[-length(y_ord)])
  df[ord[first], , drop = FALSE]
}

check_tin_triangles <- function(triangles, n_verts) {
  if (!is.matrix(triangles) || !is.numeric(triangles) || is.complex(triangles) ||
      ncol(triangles) != 3L || nrow(triangles) < 1L) {
    stop("`triangles` must be a 3-column numeric/integer matrix with at least 1 row.",
         call. = FALSE)
  }
  if (any(!is.finite(triangles)) || any(triangles != floor(triangles))) {
    stop("`triangles` must contain finite whole-number 1-based vertex indices.",
         call. = FALSE)
  }
  tris <- matrix(as.integer(triangles), ncol = 3L)
  if (any(tris < 1L | tris > n_verts)) {
    stop("`triangles` contains vertex indices outside 1..nrow(data).", call. = FALSE)
  }
  if (any(tris[, 1L] == tris[, 2L] | tris[, 2L] == tris[, 3L] | tris[, 1L] == tris[, 3L])) {
    stop("`triangles` contains degenerate triangles with repeated vertices.", call. = FALSE)
  }
  tris
}

finalize_tin_mesh <- function(df, tris) {
  used <- sort(unique(as.vector(tris)))
  remap <- integer(nrow(df))
  remap[used] <- seq_along(used)
  verts <- df[used, , drop = FALSE]
  rownames(verts) <- NULL
  tris_compact <- matrix(remap[tris], ncol = 3L)

  # Ensure consistent counter-clockwise orientation in (X, Y) so normals point upward
  x <- verts$X
  y <- verts$Y
  area2 <- (x[tris_compact[, 2L]] - x[tris_compact[, 1L]]) *
           (y[tris_compact[, 3L]] - y[tris_compact[, 1L]]) -
           (y[tris_compact[, 2L]] - y[tris_compact[, 1L]]) *
           (x[tris_compact[, 3L]] - x[tris_compact[, 1L]])
  flip <- area2 < 0
  if (any(flip)) {
    tmp <- tris_compact[flip, 2L]
    tris_compact[flip, 2L] <- tris_compact[flip, 3L]
    tris_compact[flip, 3L] <- tmp
  }

  bounds <- cloud_coordinate_bounds(verts)
  structure(
    list(vertices = verts, triangles = tris_compact, bounds = bounds),
    class = "lidRviz_tin"
  )
}
