#' Facet a point cloud or surface into comparable panels
#'
#' Each observed value of an attribute (or each layer of a multi-layer
#' \code{SpatRaster}) gets a panel. Frame bounds and colour scales are
#' determined from the full input before splitting, so the panels share one
#' spatial scale, camera, and colour mapping. If requested, one colour guide
#' describes all panels.
#'
#' @param by Name of a numeric, character, factor, or logical column, or
#'   \code{"layer"} when faceting a multi-layer \pkg{terra} \code{SpatRaster}
#'   with \code{\link{plot_surface}}. Values must be finite and non-missing;
#'   character and factor labels cannot be empty. Panels follow factor level
#'   order or sorted value order.
#' @param ncol Maximum number of panels per row. NULL chooses a roughly
#'   square arrangement.
#' @return A settings object for the \code{facets} argument of
#'   \code{\link{plot_cloud}} or \code{\link{plot_surface}}.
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

normalize_legend_slots <- function(legend) {
  if (is.null(legend)) return(NULL)
  if (inherits(legend, "grob")) return(list(right = legend))
  legend
}

cloud_figure_layout <- function(groups, facets, legend) {
  n <- length(groups)
  columns <- if (n == 0L) 1L else if (is.null(facets$ncol)) ceiling(sqrt(n)) else min(n, facets$ncol)
  rows <- max(1, ceiling(n / columns))
  slots <- normalize_legend_slots(legend)
  guide_sizes <- if (!is.null(slots)) {
    lapply(names(slots), function(pos) {
      g <- slots[[pos]]
      pad <- if (pos %in% c("right", "left")) c(18, 12) else c(12, 14)
      list(
        width = grid::grobWidth(g) + grid::unit(pad[1L], "points"),
        height = grid::grobHeight(g) + grid::unit(pad[2L], "points")
      )
    })
  }
  if (!is.null(guide_sizes)) names(guide_sizes) <- names(slots)
  list(
    columns = columns, rows = rows, labels = names(groups),
    strip_height = if (n > 0) grid::unit(24, "points") else grid::unit(0, "points"),
    guide_sizes = guide_sizes
  )
}

cloud_figure_grob <- function(panels, layout, legend, bg = "white") {
  panel <- if (is.null(layout$labels)) panels[[1L]] else cloud_facet_grob(panels, layout)
  transparent <- is.na(bg) || grDevices::col2rgb(bg, alpha = TRUE)[4L, 1L] == 0L
  background <- if (transparent) {
    grid::nullGrob(name = "cloud-background")
  } else {
    grid::rectGrob(gp = grid::gpar(fill = bg, col = NA), name = "cloud-background")
  }
  slots <- normalize_legend_slots(legend)
  if (is.null(slots)) {
    return(grid::gTree(name = "lidRviz-cloud", children = grid::gList(background, panel)))
  }
  sizes <- layout$guide_sizes
  has_left <- !is.null(slots$left)
  has_right <- !is.null(slots$right)
  has_top <- !is.null(slots$top)
  has_bottom <- !is.null(slots$bottom)

  widths <- grid::unit(1, "null")
  if (has_left) widths <- grid::unit.c(sizes$left$width, widths)
  if (has_right) widths <- grid::unit.c(widths, sizes$right$width)

  heights <- grid::unit(1, "null")
  if (has_top) heights <- grid::unit.c(sizes$top$height, heights)
  if (has_bottom) heights <- grid::unit.c(heights, sizes$bottom$height)

  panel_col <- if (has_left) 2L else 1L
  panel_row <- if (has_top) 2L else 1L
  in_cell <- function(grob, row, col) {
    grid::gTree(
      vp = grid::viewport(layout.pos.row = row, layout.pos.col = col),
      children = grid::gList(grob)
    )
  }
  children <- list(background, in_cell(panel, panel_row, panel_col))
  for (pos in names(slots)) {
    cell_row <- switch(pos, top = 1L, bottom = panel_row + 1L, panel_row)
    cell_col <- switch(pos, left = 1L, right = panel_col + 1L, panel_col)
    children[[length(children) + 1L]] <- in_cell(slots[[pos]], cell_row, cell_col)
  }
  grid::gTree(
    name = "lidRviz-cloud",
    vp = grid::viewport(layout = grid::grid.layout(
      length(heights), length(widths), widths = widths, heights = heights
    )),
    children = do.call(grid::gList, children)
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

#' Save a rendered LiDAR plot to a file
#'
#' Export a \code{\link{lidRviz}()}, \code{\link{plot_cloud}()}, or
#' \code{\link{plot_surface}()} figure to PNG, JPEG, TIFF, PDF, or SVG.
#' With no explicit dimensions or \code{dpi}, raster files are written at their
#' exact 1:1 native pixel size and vector files use the matching auto-fitted
#' physical size in inches.
#'
#' @param plot A scene or plot object returned by \code{\link{lidRviz}()},
#'   \code{\link{plot_cloud}()}, or \code{\link{plot_surface}()}.
#' @param file Output path in an existing directory. The format is inferred
#'   from the file extension (\code{.png}, \code{.jpg}, \code{.jpeg},
#'   \code{.tif}, \code{.tiff}, \code{.pdf}, or \code{.svg}). An existing file
#'   at that path is overwritten.
#' @param width,height Optional output dimensions in \code{units}. When both
#'   are NULL, the plot's auto-fitted native dimensions are used. Supplying
#'   only one computes the other from the plot's auto-fitted aspect ratio.
#' @param units Units for \code{width} and \code{height}: \code{"in"}
#'   (default), \code{"cm"}, \code{"mm"}, or \code{"px"}.
#' @param dpi Output resolution in dots per inch for raster formats (and for
#'   converting \code{units = "px"} to inches in vector formats). When NULL,
#'   defaults to the plot's native DPI if \code{width} and \code{height} are
#'   omitted, proportional DPI for \code{units = "px"}, or \code{300} when
#'   physical \code{width} or \code{height} is supplied.
#' @param bg Background colour (default \code{"white"}). Use
#'   \code{"transparent"} for a transparent background in formats that support
#'   alpha (PNG, TIFF, PDF, SVG).
#' @param ... Additional arguments passed to the underlying graphics device
#'   (for example \code{quality} for JPEG or \code{compression} for TIFF).
#'
#' @return The expanded output file path, invisibly.
#'
#' @details
#' Each panel fits the projected frame and axis labels with a small margin, so
#' auto-fitted exports can be landscape or portrait. Facet panels share the
#' same dimensions.
#'
#' Because the point cloud is rasterized during \code{\link{plot_cloud}()} at
#' \code{render_options(panel_px = ...)}, exporting a raster image larger than
#' the rendered \code{panel_px} upscales the point layer while keeping axes,
#' text, and guides sharp at the requested \code{dpi}. When noticeable
#' upscaling occurs (more than 10\% above \code{panel_px}), \code{save_plot()}
#' warns with the \code{panel_px} value needed for 1:1 point sharpness. In PDF
#' and SVG exports, axes, grid lines, labels, and guides are vector graphics
#' while the point layer remains an embedded raster.
#'
#' @examplesIf requireNamespace("lidR", quietly = TRUE)
#' las_file <- system.file("extdata", "MixedConifer.laz", package = "lidR")
#' cloud <- lidR::clip_circle(lidR::readLAS(las_file), 481305, 3812966, 10)
#' p <- plot_cloud(cloud, render = render_options(panel_px = 128))
#' out <- tempfile(fileext = ".png")
#' save_plot(p, out)
#' unlink(out)
#' @export
save_plot <- function(plot, file, width = NULL, height = NULL,
                      units = c("in", "cm", "mm", "px"), dpi = NULL,
                      bg = "white", ...) {
  if (inherits(plot, "lidRviz_scene")) plot <- render_scene(plot)
  export <- if (inherits(plot, "lidRviz_plot")) attr(plot, "lidRviz_export")
  if (is.null(export)) {
    stop("`plot` must be a plot object returned by `plot_cloud()`, `plot_surface()`, or `lidRviz()`.",
         call. = FALSE)
  }
  target <- cloud_export_path(file)
  units <- match.arg(units)
  bg <- check_cloud_bg(bg, target$format)
  if (!is.null(width) && (!finite_cloud_vector(width, 1L) || width <= 0)) {
    stop("`width` must be a positive finite number or NULL.", call. = FALSE)
  }
  if (!is.null(height) && (!finite_cloud_vector(height, 1L) || height <= 0)) {
    stop("`height` must be a positive finite number or NULL.", call. = FALSE)
  }
  if (!is.null(dpi) && (!finite_cloud_vector(dpi, 1L) || dpi <= 0)) {
    stop("`dpi` must be a positive finite number or NULL.", call. = FALSE)
  }

  native_px <- cloud_png_size(export$layout, export$panels[[1L]]$fit$size, export$dpi)
  native_dpi <- export$dpi
  native_in <- native_px / native_dpi
  aspect <- native_px[1L] / native_px[2L]
  is_raster <- target$format %in% c("png", "jpg", "jpeg", "tif", "tiff")

  if (is.null(width) && is.null(height)) {
    size_in <- native_in
    export_dpi <- if (is.null(dpi)) native_dpi else dpi
    size_px <- if (is.null(dpi)) native_px else pmax(1L, as.integer(round(size_in * export_dpi)))
    use_native <- is_raster && is.null(dpi)
  } else {
    if (is.null(height)) height <- width / aspect
    if (is.null(width)) width <- height * aspect
    if (units == "px") {
      size_px <- pmax(1L, as.integer(round(c(width, height))))
      export_dpi <- if (!is.null(dpi)) {
        dpi
      } else if (is_raster) {
        native_dpi * min(size_px / native_px)
      } else {
        300
      }
      size_in <- size_px / export_dpi
    } else {
      scale_to_in <- switch(units, "in" = 1, cm = 1 / 2.54, mm = 1 / 25.4)
      size_in <- c(width, height) * scale_to_in
      export_dpi <- if (is.null(dpi)) 300 else dpi
      size_px <- pmax(1L, as.integer(round(size_in * export_dpi)))
    }
    use_native <- FALSE
  }

  if (is_raster && !use_native) {
    target_panel_px <- cloud_target_panel_px(export, size_in, export_dpi)
    if (target_panel_px > 1.1 * export$panel_px) {
      needed <- ceiling(target_panel_px)
      advice <- if (needed <= 3000) {
        sprintf("For 1:1 point sharpness, re-render with `render_options(panel_px = %d)`.", needed)
      } else {
        "For sharper points, re-render with a higher `render_options(panel_px = ...)` (up to 3000)."
      }
      warning(sprintf("Point layer upscaled from %d px to ~%d px per panel. %s",
                      export$panel_px, needed, advice), call. = FALSE)
    }
  }

  open_cloud_device(target$format, target$file, size_px, size_in, export_dpi, bg, ...)
  on.exit(grDevices::dev.off())
  panels <- lapply(export$panels, function(panel) {
    panel$native <- use_native
    panel
  })
  grid::grid.draw(cloud_figure_grob(panels, export$layout, export$legend, bg = bg))
  invisible(target$file)
}

cloud_export_path <- function(file) {
  supported <- c("png", "jpg", "jpeg", "tif", "tiff", "pdf", "svg")
  if (!is.character(file) || length(file) != 1L || is.na(file) || !nzchar(file)) {
    stop("`file` must be a single file path.", call. = FALSE)
  }
  ext <- tolower(sub("^.*\\.([^.]+)$", "\\1", basename(file)))
  if (identical(ext, tolower(basename(file))) || !ext %in% supported) {
    stop(sprintf("Unsupported file extension in `file`. Supported formats: %s.",
                 paste(supported, collapse = ", ")), call. = FALSE)
  }
  file <- path.expand(file)
  if (!dir.exists(dirname(file)) || dir.exists(file)) {
    stop("`file` must name a file in an existing directory.", call. = FALSE)
  }
  list(file = file, format = ext)
}

check_cloud_bg <- function(bg, format) {
  if (!is.character(bg) || length(bg) != 1L || is.na(bg) || !nzchar(bg)) {
    stop("`bg` must be a single colour name, hex string, or \"transparent\".", call. = FALSE)
  }
  rgba <- tryCatch(grDevices::col2rgb(bg, alpha = TRUE), error = function(e) NULL)
  if (is.null(rgba)) {
    stop(sprintf("Invalid `bg` colour: '%s'.", bg), call. = FALSE)
  }
  if (format %in% c("jpg", "jpeg") && rgba[4L, 1L] != 255L) {
    stop("JPEG export requires an opaque `bg` colour.", call. = FALSE)
  }
  bg
}

open_cloud_device <- function(format, file, size_px, size_in, dpi, bg, ...) {
  if (format == "png") {
    ragg::agg_png(file, width = size_px[1L], height = size_px[2L], res = dpi,
                  background = bg, ...)
  } else if (format %in% c("jpg", "jpeg")) {
    ragg::agg_jpeg(file, width = size_px[1L], height = size_px[2L], res = dpi,
                   background = bg, ...)
  } else if (format %in% c("tif", "tiff")) {
    ragg::agg_tiff(file, width = size_px[1L], height = size_px[2L], res = dpi,
                   background = bg, ...)
  } else if (format == "pdf") {
    grDevices::pdf(file, width = size_in[1L], height = size_in[2L], bg = bg, ...)
  } else if (format == "svg") {
    if (!isTRUE(capabilities("cairo"))) {
      stop("SVG export requires Cairo support in R.", call. = FALSE)
    }
    grDevices::svg(file, width = size_in[1L], height = size_in[2L], bg = bg, ...)
  }
}

cloud_target_panel_px <- function(export, size_in, dpi) {
  layout <- export$layout
  avail_in <- size_in
  sizes <- layout$guide_sizes
  if (!is.null(layout$labels) || !is.null(sizes)) {
    ragg::agg_capture(width = 1, height = 1, res = dpi)
    on.exit(grDevices::dev.off())
    to_in_w <- function(u) grid::convertWidth(u, "inches", valueOnly = TRUE)
    to_in_h <- function(u) grid::convertHeight(u, "inches", valueOnly = TRUE)
    if (!is.null(sizes$left)) avail_in[1L] <- max(0, avail_in[1L] - to_in_w(sizes$left$width))
    if (!is.null(sizes$right)) avail_in[1L] <- max(0, avail_in[1L] - to_in_w(sizes$right$width))
    if (!is.null(sizes$top)) avail_in[2L] <- max(0, avail_in[2L] - to_in_h(sizes$top$height))
    if (!is.null(sizes$bottom)) avail_in[2L] <- max(0, avail_in[2L] - to_in_h(sizes$bottom$height))
    if (!is.null(layout$labels)) {
      strip_h <- to_in_h(layout$strip_height)
      avail_in[2L] <- max(0, avail_in[2L] - strip_h * layout$rows)
    }
  }
  panel_in <- avail_in / c(layout$columns, layout$rows)
  side_in <- min(panel_in / export$panels[[1L]]$fit$span)
  side_in * dpi
}

cloud_png_size <- function(layout, panel_size, dpi) {
  size <- c(layout$columns, layout$rows) * panel_size
  sizes <- layout$guide_sizes
  if (is.null(layout$labels) && is.null(sizes)) return(size)
  ragg::agg_capture(width = 1, height = 1, res = dpi)
  on.exit(grDevices::dev.off())
  to_px_w <- function(u) ceiling(grid::convertWidth(u, "inches", valueOnly = TRUE) * dpi)
  to_px_h <- function(u) ceiling(grid::convertHeight(u, "inches", valueOnly = TRUE) * dpi)
  strip <- grid::convertHeight(layout$strip_height, "inches", valueOnly = TRUE) * dpi
  if (!is.null(layout$labels)) {
    labels <- grid::textGrob(layout$labels, gp = grid::gpar(fontface = "bold"))
    label_width <- grid::grobWidth(labels) + grid::unit(12, "points")
    label_px <- to_px_w(label_width)
    size[1L] <- max(panel_size[1L], label_px) * layout$columns
  }
  size[2L] <- size[2L] + ceiling(strip * layout$rows)
  if (!is.null(sizes)) {
    left_w <- if (!is.null(sizes$left)) to_px_w(sizes$left$width) else 0
    right_w <- if (!is.null(sizes$right)) to_px_w(sizes$right$width) else 0
    left_h <- if (!is.null(sizes$left)) to_px_h(sizes$left$height) else 0
    right_h <- if (!is.null(sizes$right)) to_px_h(sizes$right$height) else 0
    top_w <- if (!is.null(sizes$top)) to_px_w(sizes$top$width) else 0
    bottom_w <- if (!is.null(sizes$bottom)) to_px_w(sizes$bottom$width) else 0
    top_h <- if (!is.null(sizes$top)) to_px_h(sizes$top$height) else 0
    bottom_h <- if (!is.null(sizes$bottom)) to_px_h(sizes$bottom$height) else 0

    size[1L] <- left_w + max(size[1L], top_w, bottom_w) + right_w
    size[2L] <- top_h + max(size[2L], left_h, right_h) + bottom_h
  }
  size
}
