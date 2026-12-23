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
#' @param labels Custom labels for breaks (continuous) or categories
#'   (categorical). NULL formats breaks or category values automatically.
#'   Supply a character vector (matching \code{breaks} for continuous scales,
#'   or named/positional category labels for categorical scales) or a function
#'   taking the breaks or category values and returning a character vector of
#'   the same length.
#' @param ncol Number of columns for categorical keys. NULL uses enough
#'   columns for at most 12 keys per column for side guides, or up to 6 keys
#'   per row for top/bottom guides.
#' @param position Side of the figure where the guide is placed:
#'   \code{"right"} (default), \code{"left"}, \code{"bottom"}, or \code{"top"}.
#' @param direction Orientation of a continuous colour bar: \code{"auto"}
#'   (default; vertical for \code{"right"}/\code{"left"} and horizontal for
#'   \code{"bottom"}/\code{"top"}), \code{"vertical"}, or \code{"horizontal"}.
#' @param bar_width,bar_height Width and height of a continuous colour bar in
#'   points. NULL uses \code{12} by \code{108} pt for vertical bars and
#'   \code{144} by \code{12} pt for horizontal bars.
#' @param text_size Font size of break and key labels in points (default 11).
#' @param title_size Font size of the guide title in points. NULL uses
#'   \code{text_size + 1}.
#' @param text_color Single opaque R colour for the guide title, labels, and
#'   tick marks (default \code{"black"}).
#' @param tick_length Length of tick marks on a continuous colour bar in
#'   points (default 3). Use \code{0} to hide tick marks.
#' @param label_gap Gap between the tick tips (or bar edge when
#'   \code{tick_length = 0}) and break labels in points (default 4).
#' @return A settings object for the \code{guide} argument of
#'   \code{\link{point_style}} or \code{\link{surface_style}}.
#' @export
color_guide <- function(title = NULL, breaks = NULL, labels = NULL, ncol = NULL,
                        position = "right", direction = "auto",
                        bar_width = NULL, bar_height = NULL,
                        text_size = 11, title_size = NULL,
                        text_color = "black", tick_length = 3, label_gap = 4) {
  check_cloud_label(title, "title")
  if (!is.null(breaks) && !finite_cloud_vector(breaks, length(breaks))) {
    stop("`breaks` must be a finite numeric vector or NULL.", call. = FALSE)
  }
  if (!is.null(labels)) {
    if (is.character(labels)) {
      if (anyNA(labels)) stop("`labels` must not contain NA values.", call. = FALSE)
      if (!is.null(breaks) && length(labels) != length(breaks)) {
        stop("Character `labels` must have the same length as `breaks`.", call. = FALSE)
      }
    } else if (!is.function(labels)) {
      stop("`labels` must be a character vector, a function, or NULL.", call. = FALSE)
    }
  }
  if (!is.null(ncol)) check_cloud_number(ncol, "ncol", 1, Inf, whole = TRUE)
  position <- match.arg(position, c("right", "left", "bottom", "top"))
  direction <- match.arg(direction, c("auto", "vertical", "horizontal"))
  if (!is.null(bar_width)) check_cloud_number(bar_width, "bar_width", .Machine$double.eps, Inf)
  if (!is.null(bar_height)) check_cloud_number(bar_height, "bar_height", .Machine$double.eps, Inf)
  check_cloud_number(text_size, "text_size", .Machine$double.eps, Inf)
  if (!is.null(title_size)) check_cloud_number(title_size, "title_size", .Machine$double.eps, Inf)
  text_color <- opaque_point_palette(text_color)
  if (length(text_color) != 1L) stop("`text_color` must be a single colour.", call. = FALSE)
  check_cloud_number(tick_length, "tick_length", 0, Inf)
  check_cloud_number(label_gap, "label_gap", 0, Inf)
  cloud_component(
    "color_guide",
    title = title, breaks = breaks, labels = labels, ncol = ncol,
    position = position, direction = direction,
    bar_width = bar_width, bar_height = bar_height,
    text_size = text_size, title_size = title_size,
    text_color = unname(text_color),
    tick_length = tick_length, label_gap = label_gap
  )
}

guide_effective_position <- function(guide) {
  if (is.null(guide$position)) "right" else guide$position
}

guide_effective_direction <- function(guide) {
  dir <- if (is.null(guide$direction)) "auto" else guide$direction
  if (identical(dir, "auto")) {
    if (guide_effective_position(guide) %in% c("bottom", "top")) "horizontal" else "vertical"
  } else {
    dir
  }
}

format_guide_labels <- function(values, spec, context) {
  if (is.null(spec)) return(format(values, trim = TRUE))
  if (is.function(spec)) {
    if (!length(values)) return(character())
    out <- spec(values)
    if (!is.character(out) || length(out) != length(values) || anyNA(out)) {
      stop(sprintf("Guide `labels` function must return a non-NA character vector of length %d.",
                   length(values)), call. = FALSE)
    }
    return(out)
  }
  stop(sprintf("Invalid `labels` for %s guide.", context), call. = FALSE)
}

resolve_categorical_labels <- function(labels, spec) {
  if (is.null(spec) || !length(labels)) return(labels)
  if (is.function(spec)) return(format_guide_labels(labels, spec, "categorical"))
  if (!is.null(names(spec))) {
    if (anyNA(names(spec)) || any(!nzchar(names(spec)))) {
      stop("Named `labels` must have non-empty names.", call. = FALSE)
    }
    idx <- match(labels, names(spec))
    labels[!is.na(idx)] <- unname(spec[idx[!is.na(idx)]])
    return(labels)
  }
  if (length(spec) != length(labels)) {
    stop(sprintf("Unnamed categorical `labels` must match the %d observed categories.",
                 length(labels)), call. = FALSE)
  }
  spec
}

set_grob_text_color <- function(grob, color) {
  if (inherits(grob, "text")) {
    grob$gp$col <- color
    return(grob)
  }
  if (!is.null(grob$children)) {
    grob$children <- do.call(grid::gList, lapply(grob$children, set_grob_text_color, color = color))
  }
  grob
}

cloud_guide_grob <- function(scale, guide) {
  title <- if (is.null(guide$title)) scale$column else guide$title
  position <- guide_effective_position(guide)
  direction <- guide_effective_direction(guide)
  text_size <- if (is.null(guide$text_size)) 11 else guide$text_size
  title_size <- if (is.null(guide$title_size)) text_size + 1 else guide$title_size
  text_color <- if (is.null(guide$text_color)) "black" else guide$text_color

  legend <- grid::frameGrob(name = "cloud-color-guide")
  has_bar <- FALSE
  if (nzchar(title)) {
    title_x <- if (direction == "horizontal" && scale$mode != "categorical") 0.5 else 0
    title_just <- if (title_x == 0.5) "centre" else "left"
    legend <- grid::packGrob(
      legend,
      grid::textGrob(
        title, x = title_x, just = title_just,
        gp = grid::gpar(fontface = "bold", fontsize = title_size, col = text_color)
      ),
      side = "bottom",
      # grid::packGrob border order is (bottom, left, top, right).
      border = grid::unit(c(4, 0, 0, 0), "points")
    )
  }

  labels <- scale$labels
  colors <- scale$palette
  if (scale$mode == "categorical") {
    if (!is.null(guide$breaks)) {
      stop("Guide `breaks` are only used for continuous colouring.", call. = FALSE)
    }
    labels <- resolve_categorical_labels(labels, guide$labels)
  } else if (is.null(scale$limits)) {
    colors <- character()
  } else if (length(colors) == 1L) {
    labels <- if (is.character(guide$labels) && length(guide$labels) == 1L) {
      guide$labels
    } else {
      format_guide_labels(scale$limits[1], guide$labels, "continuous")
    }
  } else {
    legend <- grid::packGrob(legend, cloud_colorbar_grob(scale, guide), side = "bottom")
    has_bar <- TRUE
    colors <- character()
  }

  if (scale$missing) {
    labels <- c(labels, "(Missing)")
    colors <- c(colors, cloud_missing_color)
  }
  if (length(labels)) {
    default_ncol <- if (position %in% c("bottom", "top")) {
      min(length(labels), 6L)
    } else {
      ceiling(length(labels) / 12)
    }
    ncol <- if (is.null(guide$ncol)) default_ncol else min(guide$ncol, length(labels))
    keys <- grid::legendGrob(
      labels, ncol = ncol, pch = 15,
      gp = grid::gpar(col = colors, fontsize = text_size),
      hgap = grid::unit(6, "points"), vgap = grid::unit(3, "points")
    )
    if (!identical(text_color, "black")) {
      keys <- set_grob_text_color(keys, text_color)
    }
    top_border <- if (has_bar) 4 else 0
    legend <- grid::packGrob(
      legend, keys, side = "bottom",
      border = grid::unit(c(0, 0, top_border, 0), "points")
    )
  }
  legend
}

cloud_colorbar_grob <- function(scale, guide) {
  limits <- scale$limits
  span <- diff(limits)
  direction <- guide_effective_direction(guide)
  text_size <- if (is.null(guide$text_size)) 11 else guide$text_size
  text_color <- if (is.null(guide$text_color)) "black" else guide$text_color
  tick_length <- if (is.null(guide$tick_length)) 3 else guide$tick_length
  label_gap <- if (is.null(guide$label_gap)) 4 else guide$label_gap
  bar_width <- if (is.null(guide$bar_width)) {
    if (direction == "horizontal") 144 else 12
  } else {
    guide$bar_width
  }
  bar_height <- if (is.null(guide$bar_height)) {
    if (direction == "horizontal") 12 else 108
  } else {
    guide$bar_height
  }

  breaks <- guide$breaks
  label_spec <- guide$labels
  if (is.null(breaks)) {
    if (is.character(label_spec)) {
      stop("Character `labels` for a continuous colour guide require explicit `breaks` of the same length, or supply a formatting function.",
           call. = FALSE)
    }
    breaks <- c(limits[1], limits[1] + span * c(0.25, 0.5, 0.75), limits[2])
    breaks <- sort(unique(breaks[breaks >= limits[1] & breaks <= limits[2]]))
    break_labels <- format_guide_labels(breaks, label_spec, "continuous")
  } else if (is.character(label_spec)) {
    if (length(label_spec) != length(breaks)) {
      stop("Character `labels` must have the same length as `breaks`.", call. = FALSE)
    }
    keep <- breaks >= limits[1] & breaks <= limits[2]
    breaks <- breaks[keep]
    break_labels <- label_spec[keep]
    ord <- order(breaks)
    breaks <- breaks[ord]
    break_labels <- break_labels[ord]
    uniq <- !duplicated(breaks)
    breaks <- breaks[uniq]
    break_labels <- break_labels[uniq]
  } else {
    breaks <- sort(unique(breaks[breaks >= limits[1] & breaks <= limits[2]]))
    break_labels <- format_guide_labels(breaks, label_spec, "continuous")
  }

  positions <- (breaks - limits[1]) / span
  palette <- scale$palette
  bar <- grid::frameGrob()
  label_offset <- tick_length + label_gap

  if (direction == "vertical") {
    bar <- grid::packGrob(
      bar,
      grid::gTree(children = grid::gList(
        grid::rasterGrob(matrix(rev(palette[-length(palette)]), ncol = 1L),
                         width = 1, height = 1, interpolate = FALSE, name = "color-bar"),
        # The upper endpoint uses the last colour, but occupies no interval.
        grid::segmentsGrob(0, 1, 1, 1, gp = grid::gpar(col = palette[length(palette)])),
        if (length(breaks) && tick_length > 0) {
          edge <- grid::unit(1, "npc")
          grid::segmentsGrob(edge, positions, edge + grid::unit(tick_length, "points"), positions,
                             gp = grid::gpar(col = text_color))
        }
      )),
      side = "left",
      width = grid::unit(bar_width, "points"),
      height = grid::unit(bar_height, "points")
    )
    if (length(breaks)) {
      labels_grob <- grid::textGrob(
        break_labels, x = 0, y = positions, just = "left",
        name = "color-breaks", gp = grid::gpar(fontsize = text_size, col = text_color)
      )
      bar <- grid::packGrob(
        bar, labels_grob, side = "right",
        height = grid::unit(bar_height, "points"),
        border = grid::unit(c(0, label_offset, 0, 0), "points")
      )
    }
    vpad <- max(4, ceiling(0.55 * text_size))
    return(grid::packGrob(
      grid::frameGrob(), bar, side = "bottom",
      border = grid::unit(c(vpad, 0, vpad, 0), "points")
    ))
  }

  bar <- grid::packGrob(
    bar,
    grid::gTree(children = grid::gList(
      grid::rasterGrob(matrix(palette[-length(palette)], nrow = 1L),
                       width = 1, height = 1, interpolate = FALSE, name = "color-bar"),
      grid::segmentsGrob(1, 0, 1, 1, gp = grid::gpar(col = palette[length(palette)])),
      if (length(breaks) && tick_length > 0) {
        edge <- grid::unit(0, "npc")
        grid::segmentsGrob(positions, edge, positions, edge - grid::unit(tick_length, "points"),
                           gp = grid::gpar(col = text_color))
      }
    )),
    side = "bottom",
    width = grid::unit(bar_width, "points"),
    height = grid::unit(bar_height, "points")
  )
  hpad <- grid::unit(0, "points")
  if (length(breaks)) {
    labels_grob <- grid::textGrob(
      break_labels, x = positions, y = 1, just = "top",
      name = "color-breaks", gp = grid::gpar(fontsize = text_size, col = text_color)
    )
    bar <- grid::packGrob(
      bar, labels_grob, side = "bottom",
      width = grid::unit(bar_width, "points"),
      border = grid::unit(c(0, 0, label_offset, 0), "points")
    )
    hpad <- 0.5 * grid::grobWidth(labels_grob)
  }
  grid::packGrob(
    grid::frameGrob(), bar, side = "bottom",
    border = grid::unit.c(grid::unit(2, "points"), hpad, grid::unit(2, "points"), hpad)
  )
}

stack_guide_grobs <- function(guides, horizontal = FALSE) {
  guides <- Filter(Negate(is.null), guides)
  if (!length(guides)) return(NULL)
  if (length(guides) == 1L) return(guides[[1L]])
  stacked <- grid::frameGrob(name = "cloud-color-guides")
  for (i in seq_along(guides)) {
    gap <- if (i == 1L) 0 else if (horizontal) 18 else 10
    border <- if (horizontal) {
      grid::unit(c(0, gap, 0, 0), "points")
    } else {
      grid::unit(c(0, 0, gap, 0), "points")
    }
    stacked <- grid::packGrob(
      stacked, guides[[i]], side = if (horizontal) "right" else "bottom",
      border = border
    )
  }
  stacked
}

assemble_guide_grobs <- function(entries) {
  entries <- Filter(Negate(is.null), entries)
  if (!length(entries)) return(NULL)
  order <- c("right", "left", "bottom", "top")
  positions <- vapply(entries, `[[`, character(1L), "position")
  active <- order[order %in% positions]
  out <- stats::setNames(vector("list", length(active)), active)
  for (pos in active) {
    grobs <- lapply(entries[positions == pos], `[[`, "grob")
    out[[pos]] <- stack_guide_grobs(grobs, horizontal = pos %in% c("bottom", "top"))
  }
  out
}
