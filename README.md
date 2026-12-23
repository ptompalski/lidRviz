
<!-- README.md is generated from README.Rmd. Edit and render README.Rmd to update the text. -->

# lidRviz

`lidRviz` makes reproducible, publication-ready figures of lidar point
clouds and surface models with `lidR`.

I built it because I got tired of taking screenshots in CloudCompare or
fighting the limitations of `ggplot2` and `rgl`, only to have Reviewer 2
ask for a different colour scale. It’s a work in progress, far from
perfect, and I’m sure there are bugs.

## Installation

``` r
install.packages("pak") # If not already installed
pak::pak("ptompalski/lidRviz")
library(lidRviz)
```

## Examples

![](docs/plot-cloud-examples.png)

Start with a LAS object loaded with `lidR::readLAS()`. Install `lidR` if
needed (`install.packages("lidR")`). Here, `pointcloud` is a 30 × 30 m
clip from a UAV laser scan from [3Dtrees dataset
3710](https://3dtrees.earth/datasets/3710) ([CC BY
4.0](https://creativecommons.org/licenses/by/4.0/)). The examples colour
points by height, tree ID (`treeID`), or return intensity (`Intensity`).

``` r
# Height above ground (default)
height <- plot_cloud(pointcloud)

# Tree ID
trees <- plot_cloud(
  pointcloud, points = point_style(color_by = "treeID", color_mode = "categorical")
)

# Intensity
intensity <- plot_cloud(
  pointcloud,
  points = point_style(color_by = "Intensity",
                       palette = grDevices::grey(seq(0.15, 0.85, length.out = 128)))
)
```

Use `point_style()` for point size, colours, and colour guides,
`camera_view()` for the view, `axis_style()` for axes, `plot_frame()`
for explicit spatial bounds, and `render_options()` for view thinning
and Eye-Dome Lighting. Use `save_plot()` to export figures to PNG, JPEG,
TIFF, PDF, or SVG.

### Custom styling

All three panels below colour the same cloud by height above ground.
From left to right: default axes with Viridis and 5 px points; axes
without numbers with Magma and 3 px points; and no axes, grid, or panes
with Cividis and 7 px points.

![](docs/plot-cloud-height-styles.png)

### Camera views

The left panel shows an orthographic view at a 120-degree azimuth and
31-degree elevation. The middle panel raises the elevation to 42 degrees
and uses the default mild perspective. The right panel keeps the middle
camera’s orientation but widens the field of view to 55 degrees with
`camera_view(fov = 55)`.

![Rotated orthographic, mild perspective, and wide-angle perspective
views of the same cloud](docs/plot-cloud-camera-views.png)

### Eye-Dome Lighting (EDL)

Eye-Dome Lighting (EDL) darkens point pixels where nearby points are
closer to the camera. This makes depth boundaries, such as the edges of
overlapping tree crowns, easier to see.

![](docs/plot-cloud-edl.png)

``` r
without_edl <- plot_cloud(pointcloud, render = render_options(edl_strength = 0))
with_edl <- plot_cloud(pointcloud, render = render_options(edl_strength = 18))
```

### Different point cloud types

Plot any point cloud data, including ALS, TLS, MLS, and UAV point
clouds. The examples below show a full airborne scan and a terrestrial
scan at both plot and individual-tree scales.

The first example shows the full `Megaplot.laz` airborne laser scan
bundled with `lidR`, coloured by height above ground.

![](docs/plot-cloud-als-megaplot.png)

``` r
megaplot <- lidR::readLAS(system.file("extdata", "Megaplot.laz", package = "lidR"))
plot_cloud(
  megaplot,
  points = point_style(size_px = 3, color_range = c(0, 30)),
  render = render_options(panel_px = 800)
)
```

The second example uses a terrestrial laser scan (TLS) from [3Dtrees
dataset 1389](https://3dtrees.earth/datasets/1389) ([CC BY-NC
4.0](https://creativecommons.org/licenses/by-nc/4.0/)). The left panel
shows the full scan, the right panel a single tree from that scan.

![](docs/plot-cloud-tls-1389.png)

``` r
tls <- lidR::readLAS("3dtrees_1389_6523_point-cloud-with-predictions.laz")
ids <- tls$PredInstance
tree_palette <- rep(grDevices::hcl.colors(5, "Dark 3"),
                    length.out = length(unique(ids[is.finite(ids)])))
plot_cloud(
  tls,
  points = point_style(size_px = 2, color_by = "PredInstance",
                       color_mode = "categorical", palette = tree_palette),
  render = render_options(view_thinning = TRUE)
)
singletree <- lidR::filter_poi(tls, PredInstance == 96)
tree_view <- plot_cloud(singletree, points = point_style(size_px = 2))
```

### Cross-sections

By setting the camera at a low elevation angle, you can create a
near-side-on view of a forest transect. This 80 × 5 m transect also uses
UAV laser scan data from [3Dtrees dataset
3710](https://3dtrees.earth/datasets/3710). Each tree ID gets a randomly
assigned colour; points without a tree ID stay grey.

``` r
plot_cloud(
  transect,
  points = point_style(
    size_px = 2, color_by = "treeID", color_mode = "categorical",
    palette = sample(grDevices::hcl.colors(
      length(unique(stats::na.omit(transect$treeID))), "Dark 3"
    ))
  ),
  camera = camera_view(projection = "orthographic", azimuth = 178, elevation = 5),
  axes = axis_style(show_axes = FALSE, show_grid = FALSE, show_panes = FALSE)
)
```

![](docs/plot-cloud-transect.png)

## Surface models

`plot_surface()` renders DEMs, DSMs, canopy height models (CHMs), and
triangulated surfaces (`surface_tin()`) using the same camera, axis,
colour guide, and export options as `plot_cloud()`. The examples below
use a 70 × 70 m clip from `lidR`’s built-in `MixedConifer.laz` dataset,
showing regular-grid CHMs (top row) alongside faceted matte surfaces and
TINs with a shadowed base plane (bottom row).

![](docs/plot-surface-examples.png)

``` r
# Default hillshading
plot_surface(chm)

# Ray-traced shadows, ambient occlusion, and perimeter side walls
plot_surface(chm, surface = surface_style(shading = "rayshader", sides = TRUE))

# Drape a categorical raster (e.g., segmented tree IDs) onto the surface
plot_surface(
  chm,
  surface = surface_style(color_by = tree_id_raster, color_mode = "categorical",
                          shading = "rayshader")
)

# Faceted matte TIN floating above a shadowed base plane
tin <- surface_tin(las, res = 1, min_z = 2)
plot_surface(
  tin,
  surface = surface_style(color = "#F4F5F7", flat = TRUE,
                          shading = "matte", base_plane = TRUE),
  axes = axis_style(show_axes = FALSE, show_grid = FALSE, show_panes = FALSE)
)
```

Use `surface_style()` to choose a shading mode (`"hillshade"`,
`"combined"`, `"rayshader"`, `"matte"`, `"edl"`, or `"none"`) and tune
contrast with `shading_strength`, lighting angles, side walls, or a base
plane; see `?surface_style` for all options.

### Multi-layer surfaces

Pass a multi-layer `terra::SpatRaster` with `facet_by("layer")` to
compare surfaces on a shared spatial frame, camera view, and colour
scale.

![](docs/plot-surface-facets.png)

``` r
plot_surface(
  chm_stack,
  surface = surface_style(
    shading = "rayshader",
    sides = TRUE,
    color_range = c(0, 30),
    guide = color_guide(title = "Height (m)", breaks = seq(0, 30, 10))
  ),
  facets = facet_by("layer", ncol = 3)
)
```

## Combining point clouds and surfaces

Use the pipeable `lidRviz()` scene builder to combine point clouds and
surfaces in one 3D figure with true depth occlusion and per-layer
transparency (`alpha`).

![](docs/plot-scene-cloud-chm.png)

``` r
# Left: semi-transparent teal points under a faceted matte CHM
lidRviz() |>
  add_cloud(las_50, size_px = 4, color = "#1B6E66", alpha = 0.55) |>
  add_surface(chm_15m, color = "#F3F0EA", shading = "matte", flat = TRUE, alpha = 0.82) |>
  set_axes(z_label = "Height (m)") |>
  set_camera(azimuth = 225, elevation = 24)

# Right: low-angle view with charcoal points and a smooth matte CHM
lidRviz() |>
  add_cloud(las_50, size_px = 4, color = "#2B2F36", alpha = 0.48) |>
  add_surface(chm_50, color = "#F5F3EE", shading = "matte", alpha = 0.88) |>
  set_axes(z_label = "Height (m)") |>
  set_camera(azimuth = 300, elevation = 15)
```

`plot_cloud()` and `plot_surface()` remain single-layer shortcuts and
can also be piped into `add_surface()` or `add_cloud()`.

## View thinning for faster plotting

Point clouds, especially dense or large datasets, can be slow to plot.
To speed up plotting, `plot_cloud()` can thin the view to reduce the
number of points rendered.

View thinning divides the camera view into small cells and keeps only
the nearest point in each occupied cell. This makes even very dense
scans practical to plot. By default, `plot_cloud()` thins data with more
than 500,000 points.

![](docs/view-thinning-schematic.png)

For example, loading the 96-million-point TLS scan from the example
above took ~16 seconds, and rendering it with thinning took ~29 seconds
at the default resolution with 2 px points. Without thinning, a
2-million-point subset took ~158 seconds. At that rate, rendering the
full scan without thinning would take about two hours.

## License

`lidRviz` is released under the GNU General Public License v3.0 (GPL-3).
See [LICENSE](LICENSE) for details.

Copyright (c) His Majesty the King in Right of Canada, as represented by
the Minister of Natural Resources, 2026.
