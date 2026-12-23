#' Add a guide for point or surface colours
#'
#' The guide uses the scale that mapped the colours, before shading. It shows a
#' colour bar for a continuous attribute or a key for each observed category.
#' Constant attributes use a single key. Missing values get a grey key when
#' present.
#'
#' @param title Guide title. NULL uses the name of the colour attribute; an
#'   empty string omits the title.
#' @param breaks Numeric tick positions for a continuous colour bar. NULL
#'   chooses breaks automatically. Breaks outside the scale limits are
#'   omitted; use \code{numeric(0)} for a bar without labels.
#' @param ncol Number of columns for categorical keys. NULL uses enough
#'   columns for at most 12 keys per column.
#' @return A settings object for the \code{guide} argument of
#'   \code{\link{point_style}} or \code{\link{surface_style}}.
#' @export
color_guide <- function(title = NULL, breaks = NULL, ncol = NULL) {
  check_cloud_label(title, "title")
  if (!is.null(breaks) && !finite_cloud_vector(breaks, length(breaks))) {
    stop("`breaks` must be a finite numeric vector or NULL.", call. = FALSE)
  }
  if (!is.null(ncol)) check_cloud_number(ncol, "ncol", 1, Inf, whole = TRUE)
  cloud_component("color_guide", title = title, breaks = breaks, ncol = ncol)
}

cloud_guide_grob <- function(scale, guide) {
  title <- if (is.null(guide$title)) scale$column else guide$title
  legend <- grid::frameGrob(name = "cloud-color-guide")
  if (nzchar(title)) {
    legend <- grid::packGrob(
      legend, grid::textGrob(title, x = 0, just = "left", gp = grid::gpar(fontface = "bold")),
      side = "bottom", border = grid::unit(c(0, 0, 4, 0), "points")
    )
  }

  labels <- scale$labels
  colors <- scale$palette
  if (scale$mode == "categorical") {
    if (!is.null(guide$breaks)) {
      stop("Guide `breaks` are only used for continuous colouring.", call. = FALSE)
    }
  } else if (is.null(scale$limits)) {
    colors <- character()
  } else if (length(colors) == 1L) {
    labels <- format(scale$limits[1], trim = TRUE)
  } else {
    legend <- grid::packGrob(legend, cloud_colorbar_grob(scale, guide$breaks), side = "bottom")
    colors <- character()
  }

  if (scale$missing) {
    labels <- c(labels, "(Missing)")
    colors <- c(colors, cloud_missing_color)
  }
  if (length(labels)) {
    ncol <- if (is.null(guide$ncol)) ceiling(length(labels) / 12) else min(guide$ncol, length(labels))
    keys <- grid::legendGrob(labels, ncol = ncol, pch = 15, gp = grid::gpar(col = colors, fontsize = 11),
                             hgap = grid::unit(6, "points"), vgap = grid::unit(3, "points"))
    legend <- grid::packGrob(legend, keys, side = "bottom",
                             border = grid::unit(c(4, 0, 0, 0), "points"))
  }
  legend
}

cloud_colorbar_grob <- function(scale, breaks) {
  limits <- scale$limits
  span <- diff(limits)
  if (is.null(breaks)) breaks <- c(limits[1], limits[1] + span * c(0.25, 0.5, 0.75), limits[2])
  breaks <- sort(unique(breaks[breaks >= limits[1] & breaks <= limits[2]]))
  positions <- (breaks - limits[1]) / span
  bar <- grid::frameGrob()
  palette <- scale$palette
  bar <- grid::packGrob(bar, grid::gTree(children = grid::gList(
    grid::rasterGrob(matrix(rev(palette[-length(palette)]), ncol = 1L),
                     width = 1, height = 1, interpolate = FALSE, name = "color-bar"),
    # The upper endpoint uses the last colour, but occupies no interval.
    grid::segmentsGrob(0, 1, 1, 1, gp = grid::gpar(col = palette[length(palette)])),
    if (length(breaks)) {
      edge <- grid::unit(1, "npc")
      grid::segmentsGrob(edge, positions, edge + grid::unit(3, "points"), positions)
    }
  )), side = "left", width = grid::unit(12, "points"), height = grid::unit(108, "points"))
  if (length(breaks)) {
    labels <- grid::textGrob(format(breaks, trim = TRUE), x = 0, y = positions, just = "left",
                             name = "color-breaks", gp = grid::gpar(fontsize = 11))
    bar <- grid::packGrob(bar, labels, side = "right", border = grid::unit(c(0, 0, 0, 5), "points"))
  }
  grid::packGrob(grid::frameGrob(), bar, side = "bottom",
                 border = grid::unit(c(8, 0, 8, 0), "points"))
}

stack_guide_grobs <- function(guides) {
  guides <- Filter(Negate(is.null), guides)
  if (!length(guides)) return(NULL)
  if (length(guides) == 1L) return(guides[[1L]])
  stacked <- grid::frameGrob(name = "cloud-color-guides")
  for (i in seq_along(guides)) {
    top_gap <- if (i == 1L) 0 else 10
    stacked <- grid::packGrob(
      stacked, guides[[i]], side = "bottom",
      border = grid::unit(c(top_gap, 0, 0, 0), "points")
    )
  }
  stacked
}
