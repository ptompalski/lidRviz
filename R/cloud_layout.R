#' Facet a point cloud into comparable panels
#'
#' Each observed value of an attribute gets a panel. Frame bounds and colour
#' scales are determined from the full cloud before splitting, so the panels
#' share one spatial scale, camera, and colour mapping. If requested, one
#' colour guide describes all panels.
#'
#' @param by Name of a numeric, character, factor, or logical column. Values
#'   must be finite and non-missing; character and factor labels cannot be
#'   empty. Panels follow factor level order or sorted value order.
#' @param ncol Maximum number of panels per row. NULL chooses a roughly
#'   square arrangement.
#' @return A settings object for the \code{facets} argument of
#'   \code{\link{plot_lidar}}.
#' @export
facet_by <- function(by, ncol = NULL) {
  if (!is.character(by) || length(by) != 1L || is.na(by) || !nzchar(by)) {
    stop("`by` must be a single column name.", call. = FALSE)
  }
  if (!is.null(ncol)) check_cloud_number(ncol, "ncol", 1, Inf, whole = TRUE)
  cloud_component("facet_by", by = by, ncol = ncol)
}

cloud_panel_groups <- function(data, facets) {
  if (is.null(facets)) return(NULL)
  by <- facets$by
  if (sum(names(data) == by, na.rm = TRUE) != 1L) {
    stop(sprintf("Facet `by` must match one column in `data`; got '%s'.", by), call. = FALSE)
  }
  x <- data[[by]]
  numeric_x <- is.numeric(x) && !is.complex(x)
  if (!is.null(dim(x)) || !(numeric_x || is.character(x) || is.factor(x) || is.logical(x))) {
    stop("The facet column must be a numeric, character, factor, or logical vector.", call. = FALSE)
  }
  if (anyNA(x) || (numeric_x && any(!is.finite(x))) ||
      ((is.character(x) || is.factor(x)) && any(x == ""))) {
    stop("Facet values must be finite, non-missing, and non-empty.", call. = FALSE)
  }
  values <- sort(unique(x))
  groups <- split(seq_along(x), factor(match(x, values), levels = seq_along(values)))
  names(groups) <- as.character(values)
  groups
}

cloud_panel_fit <- function(corners, axes, resolution, dpi) {
  ragg::agg_capture(width = 1, height = 1, res = dpi)
  on.exit(grDevices::dev.off())
  side <- resolution / dpi
  grid::pushViewport(grid::viewport(width = grid::unit(side, "inches"),
                                  height = grid::unit(side, "inches")))
  bounds <- cbind(
    range(c(corners[, 1L], cloud_axis_coords(axes, "x"))),
    range(c(corners[, 2L], cloud_axis_coords(axes, "y")))
  ) * resolution
  margin <- max(6, ceiling(0.025 * resolution))
  bounds <- rbind(floor(bounds[1L, ]) - margin, ceiling(bounds[2L, ]) + margin)
  size <- bounds[2L, ] - bounds[1L, ]
  list(size = size, span = size / resolution, center = colMeans(bounds) / resolution,
       side = side)
}

cloud_axis_coords <- function(grob, coord) {
  if (inherits(grob, "gTree")) {
    return(unlist(lapply(grob$children, cloud_axis_coords, coord = coord), use.names = FALSE))
  }
  if (inherits(grob, "text") && any(nzchar(grob$label))) {
    edges <- if (coord == "x") {
      grid::unit.c(grid::grobX(grob, "west"), grid::grobX(grob, "east"))
    } else {
      grid::unit.c(grid::grobY(grob, "south"), grid::grobY(grob, "north"))
    }
    convert <- if (coord == "x") grid::convertX else grid::convertY
    bounds <- convert(edges, "npc", valueOnly = TRUE)
    rotated <- grob$rot == 90
    if (length(grob$label) == 1L && (coord == "x") == rotated) {
      # Grid's text box can omit the ink above the cap height or below the baseline.
      ascent <- convert(grid::grobAscent(grob), "npc", valueOnly = TRUE)
      descent <- convert(grid::grobDescent(grob), "npc", valueOnly = TRUE)
      extra <- c(-descent, max(0, ascent - diff(bounds)))
      bounds <- bounds + if (rotated) -rev(extra) else extra
    }
    return(bounds)
  }
  if (inherits(grob, "segments")) {
    return(c(as.numeric(grob[[paste0(coord, "0")]]), as.numeric(grob[[paste0(coord, "1")]])))
  }
  numeric()
}

cloud_panel_grob <- function(layer, panes, axes, fit) {
  grid::gTree(
    name = "cloud-panel", cl = "lidRviz_panel", fit = fit, native = FALSE,
    children = grid::gList(
      panes,
      grid::rasterGrob(layer, width = 1, height = 1, interpolate = FALSE, name = "point-cloud"),
      axes
    )
  )
}

#' @exportS3Method grid::makeContext
makeContext.lidRviz_panel <- function(x) {
  fit <- x$fit
  side <- fit$side
  if (!x$native) {
    available <- c(grid::convertWidth(grid::unit(1, "npc"), "inches", valueOnly = TRUE),
                   grid::convertHeight(grid::unit(1, "npc"), "inches", valueOnly = TRUE))
    side <- min(available / fit$span)
  }
  scale <- side / fit$side
  side <- grid::unit(side, "inches")
  x$vp <- grid::viewport(
    x = grid::unit(0.5, "npc") + (0.5 - fit$center[1L]) * side,
    y = grid::unit(0.5, "npc") + (0.5 - fit$center[2L]) * side,
    width = side, height = side, gp = grid::gpar(cex = scale, lex = scale)
  )
  x
}

cloud_figure_layout <- function(groups, facets, legend) {
  n <- length(groups)
  columns <- if (n == 0L) 1L else if (is.null(facets$ncol)) ceiling(sqrt(n)) else min(n, facets$ncol)
  rows <- max(1, ceiling(n / columns))
  list(
    columns = columns, rows = rows, labels = names(groups),
    strip_height = if (n > 0) grid::unit(24, "points") else grid::unit(0, "points"),
    guide_width = if (!is.null(legend)) grid::grobWidth(legend) + grid::unit(18, "points"),
    guide_height = if (!is.null(legend)) grid::grobHeight(legend) + grid::unit(12, "points")
  )
}

cloud_figure_grob <- function(panels, layout, legend) {
  panel <- if (is.null(layout$labels)) panels[[1L]] else cloud_facet_grob(panels, layout)
  background <- grid::rectGrob(gp = grid::gpar(fill = "white", col = NA))
  if (is.null(legend)) {
    return(grid::gTree(name = "lidRviz-cloud", children = grid::gList(background, panel)))
  }
  in_column <- function(grob, column) {
    grid::gTree(vp = grid::viewport(layout.pos.col = column), children = grid::gList(grob))
  }
  grid::gTree(
    name = "lidRviz-cloud",
    vp = grid::viewport(layout = grid::grid.layout(
      1L, 2L, widths = grid::unit.c(grid::unit(1, "null"), layout$guide_width)
    )),
    children = grid::gList(background, in_column(panel, 1L), in_column(legend, 2L))
  )
}

cloud_facet_grob <- function(panels, layout) {
  heights <- rep(grid::unit.c(layout$strip_height, grid::unit(1, "null")), layout$rows)
  cells <- lapply(seq_along(panels), function(i) {
    row <- 2L * ((i - 1L) %/% layout$columns) + 1L
    col <- (i - 1L) %% layout$columns + 1L
    grid::gList(
      grid::textGrob(layout$labels[i], name = paste0("facet-label-", i),
                     vp = grid::viewport(layout.pos.row = row, layout.pos.col = col),
                     gp = grid::gpar(fontface = "bold")),
      grid::gTree(name = paste0("facet-panel-", i),
                  vp = grid::viewport(layout.pos.row = row + 1L, layout.pos.col = col),
                  children = grid::gList(panels[[i]]))
    )
  })
  grid::gTree(
    name = "cloud-facets",
    vp = grid::viewport(layout = grid::grid.layout(2L * layout$rows, layout$columns, heights = heights)),
    children = do.call(grid::gList, cells)
  )
}

#' Save a rendered LiDAR plot as a native-size PNG
#'
#' Write a \code{\link{plot_lidar}()} figure to a PNG file at its native pixel
#' resolution, fitting the projected frame, axis labels, facet strips, and
#' colour guide with a small margin. Because the point raster is written at 1:1
#' pixels without rescaling, point diameters stay exact.
#'
#' @param plot A plot object returned by \code{\link{plot_lidar}()}.
#' @param file A PNG path in an existing directory. An existing file at that
#'   path is overwritten.
#'
#' @return The expanded output file path, invisibly.
#'
#' @details
#' Each panel fits the projected frame and axis labels with a small margin, so
#' the exported PNG can be landscape or portrait. Facet panels share the same
#' dimensions.
#'
#' For custom dimensions or other export formats, pass the plot explicitly as
#' the \code{plot} argument to \code{ggplot2::ggsave()}, if installed, or draw
#' it on a graphics device with \code{grid::grid.draw()}.
#'
#' @examples
#' cloud <- data.frame(X = c(0, 1, 2), Y = c(0, 1, 0), Z = c(0, 3, 6))
#' p <- plot_lidar(cloud, render = render_options(resolution = 128))
#' out <- tempfile(fileext = ".png")
#' save_lidar_png(p, out)
#' unlink(out)
#' @export
save_lidar_png <- function(plot, file) {
  export <- if (inherits(plot, "lidRviz_plot")) attr(plot, "lidRviz_export")
  if (is.null(export)) {
    stop("`plot` must be a plot object returned by `plot_lidar()`.", call. = FALSE)
  }
  file <- cloud_png_path(file)
  save_cloud_png(export$panels, file, export$layout, export$legend, export$dpi)
  invisible(file)
}

cloud_png_path <- function(file) {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !grepl("\\.png$", file, ignore.case = TRUE)) {
    stop("`file` must be a single PNG path.", call. = FALSE)
  }
  file <- path.expand(file)
  if (!dir.exists(dirname(file)) || dir.exists(file)) {
    stop("`file` must name a PNG in an existing directory.", call. = FALSE)
  }
  file
}

cloud_png_size <- function(layout, panel_size, dpi) {
  size <- c(layout$columns, layout$rows) * panel_size
  if (is.null(layout$labels) && is.null(layout$guide_width)) return(size)
  ragg::agg_capture(width = 1, height = 1, res = dpi)
  on.exit(grDevices::dev.off())
  strip <- grid::convertHeight(layout$strip_height, "inches", valueOnly = TRUE) * dpi
  if (!is.null(layout$labels)) {
    labels <- grid::textGrob(layout$labels, gp = grid::gpar(fontface = "bold"))
    label_width <- grid::grobWidth(labels) + grid::unit(12, "points")
    label_px <- ceiling(grid::convertWidth(label_width, "inches", valueOnly = TRUE) * dpi)
    size[1L] <- max(panel_size[1L], label_px) * layout$columns
  }
  size[2] <- size[2] + ceiling(strip * layout$rows)
  if (!is.null(layout$guide_width)) {
    size[1] <- size[1] + ceiling(grid::convertWidth(layout$guide_width, "inches", valueOnly = TRUE) * dpi)
    size[2] <- max(size[2], ceiling(grid::convertHeight(layout$guide_height, "inches", valueOnly = TRUE) * dpi))
  }
  size
}

save_cloud_png <- function(panels, file, layout, legend, dpi) {
  size <- cloud_png_size(layout, panels[[1L]]$fit$size, dpi)
  ragg::agg_png(file, width = size[1], height = size[2], res = dpi, background = "white")
  on.exit(grDevices::dev.off())
  panels <- lapply(panels, function(panel) {
    panel$native <- TRUE
    panel
  })
  grid::grid.draw(cloud_figure_grob(panels, layout, legend))
}
