source("scripts/helpers/visualization_settings.R")
settings <- experiment_settings()
n <- settings$resolution
panels <- c("rgl/height.png", "rayshader/height.png", "rayrender/height-lit.png",
            "rgl/uniform.png", "rayvertex/uniform.png", "rayvertex/uniform-ssao.png")
titles <- c("rgl: height", "rayshader: height + lighting", "rayrender: height + lighting",
            "rgl: uniform", "rayvertex: uniform", "rayvertex: uniform + SSAO")
files <- file.path(settings$output_dir, panels)
available <- file.exists(files)
if (!any(available)) stop("No comparison inputs found. Run the rendering scripts first.")
if (!all(available)) message("Leaving out missing panels: ", paste(panels[!available], collapse = ", "))
images <- lapply(files[available], check_image, resolution = n)
file <- output_path(settings, "comparisons", "megaplot.png")

cols <- min(length(images), 3L)
rows <- ceiling(length(images) / cols)

draw_comparison <- function() {
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(rows, cols)))
  for (i in seq_along(images)) {
    grid::pushViewport(grid::viewport(layout.pos.row = (i - 1L) %/% cols + 1L,
                                     layout.pos.col = (i - 1L) %% cols + 1L))
    grid::grid.text(titles[available][i], y = grid::unit(1, "npc") - grid::unit(18, "bigpts"),
                    gp = grid::gpar(fontface = "bold", fontsize = 13))
    grid::grid.raster(images[[i]], y = 0, just = "bottom", width = grid::unit(1, "npc"),
                      height = grid::unit(n / (n + 36L), "npc"), interpolate = FALSE)
    grid::popViewport()
  }
}

save_comparison <- function() {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  figure <- grid::grid.grabExpr(draw_comparison())
  ggplot2::ggsave(file, plot = figure, width = cols * n, height = rows * (n + 36L),
                  units = "px", dpi = 96, bg = settings$background)
}

save_comparison()
message("Saved ", file)
