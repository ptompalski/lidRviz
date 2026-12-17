# lidRviz

`lidRviz` is a work in progress that makes it easier to create high-quality, consistent LiDAR figures from R scripts instead of taking screenshots in a LiDAR viewer.

![The same 30 × 30 m ULS point cloud coloured by height above ground, tree ID, and greyscale intensity](docs/plot-cloud-examples.png)

From a terminal outside the checkout, build and install the package:

```sh
Rscript -e 'install.packages(c("lidR", "ragg", "rayvertex", "viridisLite"), repos = "https://cloud.r-project.org")'
R CMD build /path/to/lidRviz
R CMD INSTALL lidRviz_0.1.0.tar.gz
```

## One plot, three ways to colour it

The example uses a height-normalized 30 × 30 m UAV laser scanning (ULS) clip.
The LAS file is local and not bundled; use the path below or substitute your
own height-normalized 30 × 30 m LAS. This clip does not contain tree IDs, so
the example estimates them with `lidR`. Ground and unassigned points are grey
in the tree ID panel.

Run the code from the checkout root in an `R --vanilla` session so it uses
the installed package rather than the checkout's `renv` library.

```r
cloud <- lidR::readLAS("data/las/broadleaf/plot_2048.las", select = "xyzic")
cloud <- lidR::segment_trees(cloud, lidR::li2012())
cloud$treeID[cloud$Classification == 2L] <- NA_integer_

panel_px <- 600L
intensity_palette <- grDevices::grey(seq(0.15, 0.85, length.out = 128))
panels <- list(
  "Height above ground" = lidRviz::plot_cloud(cloud, plot_width = 30, resolution = panel_px),
  "Tree ID" = lidRviz::plot_cloud(cloud, plot_width = 30, resolution = panel_px,
                                color_by = "treeID", color_mode = "categorical"),
  "Intensity" = lidRviz::plot_cloud(cloud, plot_width = 30, resolution = panel_px,
                                   color_by = "Intensity", palette = intensity_palette)
)

ragg::agg_png("docs/plot-cloud-examples.png", width = length(panels) * panel_px,
              height = panel_px + 48L, res = 120, background = "white")
grid::grid.newpage()
grid::pushViewport(grid::viewport(layout = grid::grid.layout(
  2L, length(panels), heights = grid::unit(c(48L, panel_px), "null")
)))
for (i in seq_along(panels)) {
  grid::pushViewport(grid::viewport(layout.pos.row = 1L, layout.pos.col = i))
  grid::grid.text(names(panels)[i], gp = grid::gpar(fontsize = 20, fontface = "bold"))
  grid::popViewport()
  grid::pushViewport(grid::viewport(layout.pos.row = 2L, layout.pos.col = i))
  grid::grid.draw(panels[[i]])
  grid::popViewport()
}
grid::popViewport()
invisible(grDevices::dev.off())
```

`plot_cloud()` colours by height by default. Use `color_by` to select another
column and `color_mode = "categorical"` for discrete numeric values such as
tree IDs. Intensity uses a continuous greyscale from dark (low) to light (high).
The function returns a `grid` grob for composition and can also export an
individual square PNG via `file`. See
`?lidRviz::plot_cloud` for options or the [experiment notes](docs/experiments.md)
for earlier renders.
