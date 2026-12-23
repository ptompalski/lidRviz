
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

`plot_surface()` plots digital elevation models (DEM), digital surface
models (DSM), canopy height models (CHM), and triangulated irregular
networks (TIN) from `terra::SpatRaster` objects, numeric matrices,
regular-grid data frames (`X`, `Y`, `Z`), or `surface_tin()` meshes. It
shares `camera_view()`, `axis_style()`, `plot_frame()`, `color_guide()`,
`render_options()`, `facet_by()`, and `save_plot()` with `plot_cloud()`,
with surface-specific options in `surface_style()`.

All surface examples below use the same 70 × 70 m normalized clip from
`lidR`’s built-in `MixedConifer.laz` dataset, which includes
pre-segmented `treeID` values. The first figure compares a 0.5 m canopy
height model with default hillshading, ray-traced shading with solid
side walls (`sides = TRUE`), and draped individual tree IDs
(`color_by`).

![](docs/plot-surface-examples.png)

``` r
mc <- lidR::readLAS(system.file("extdata", "MixedConifer.laz", package = "lidR")) |>
  lidR::normalize_height(lidR::tin()) |>
  lidR::filter_poi(Z >= 0 & Z <= 35)
cx <- mean(range(mc$X))
cy <- mean(range(mc$Y))
las <- lidR::filter_poi(mc, abs(X - cx) <= 35 & abs(Y - cy) <= 35)

chm <- lidR::rasterize_canopy(
  las,
  res = 0.5,
  algorithm = lidR::p2r(subcircle = 0.2, na.fill = lidR::tin())
)

# Height with default directional hillshading
plot_surface(chm)

# Ray-traced cast shadows, ambient occlusion, and perimeter side walls
plot_surface(
  chm,
  surface = surface_style(shading = "rayshader", sides = TRUE)
)

# Drape a categorical raster (segmented tree IDs) onto the 3D surface
tree_id_raster <- lidR::pixel_metrics(
  lidR::filter_poi(las, !is.na(treeID) & Classification != 2L),
  ~list(treeID = treeID[which.max(Z)]),
  res = chm
)
plot_surface(
  chm,
  surface = surface_style(
    color_by = tree_id_raster,
    color_mode = "categorical",
    shading = "rayshader"
  )
)
```

### Surface shading and TINs

`surface_style(shading = ...)` supports `"none"`, `"hillshade"`
(default), `"edl"`, `"combined"` (hillshade + Eye-Dome Lighting),
`"matte"` (soft studio lighting for faceted or constant-colour
surfaces), and `"rayshader"` (cast shadows and sky ambient occlusion via
the optional `rayshader` package). You can also build a 2D Delaunay
triangulated canopy surface directly from a `lidR` LAS object or data
frame with `surface_tin()`, optionally keeping the highest point per
grid cell (`res`) and dropping low returns (`min_z`) or long boundary
triangles (`max_edge`). Combine `flat = TRUE` (per-triangle faceted
normals), `shading = "matte"`, and `base_plane = TRUE` (a floating-sheet
horizontal reference plane with a soft under-surface shadow) on either a
regular-grid CHM or a `surface_tin()` mesh, adjust illumination and
contrast with `light_azimuth`, `light_elevation`, and
`shading_strength`, and use `plot_frame(z_scale = ...)` for vertical
exaggeration while keeping Z tick labels in true metres.

![](docs/plot-surface-shading.png)

``` r
# Top row: shading modes on a 0.5 m CHM
plot_surface(chm, surface = surface_style(shading = "none"))
plot_surface(chm, surface = surface_style(shading = "combined"))
plot_surface(chm, surface = surface_style(shading = "rayshader"))

# Bottom row: faceted matte CHM and TIN surfaces with a shadowed base plane
chm_2m <- lidR::rasterize_canopy(
  las,
  res = 2.0,
  algorithm = lidR::pitfree(thresholds = c(0, 5, 10, 15, 20), max_edge = c(0, 3))
)
tin <- surface_tin(las, res = 2.2, min_z = 2)
no_axes <- axis_style(show_axes = FALSE, show_grid = FALSE, show_panes = FALSE)

plot_surface(
  chm_2m,
  surface = surface_style(
    color = "#F4F5F7",
    flat = TRUE,
    shading = "matte",
    base_plane = TRUE
  ),
  axes = no_axes,
  render = render_options(edl_strength = 6)
)

plot_surface(
  tin,
  surface = surface_style(
    color = "#F4F5F7",
    flat = TRUE,
    shading = "matte",
    base_plane = TRUE,
    base_color = "#7E828A"
  ),
  axes = no_axes,
  render = render_options(edl_strength = 6)
)

plot_surface(
  tin,
  surface = surface_style(
    color_by = "Z",
    flat = TRUE,
    shading = "matte",
    base_plane = TRUE
  ),
  render = render_options(edl_strength = 6)
)
```

### Faceting multi-layer rasters

Pass a multi-layer `terra::SpatRaster` with `facets = facet_by("layer")`
to compare surfaces in a shared spatial frame, camera view, and colour
scale.

![](docs/plot-surface-facets.png)

``` r
chm_100 <- lidR::rasterize_canopy(
  las, res = 1.0, algorithm = lidR::p2r(subcircle = 0.2, na.fill = lidR::tin())
) |> terra::resample(chm, method = "bilinear")
chm_200 <- lidR::rasterize_canopy(
  las, res = 2.0, algorithm = lidR::p2r(subcircle = 0.2, na.fill = lidR::tin())
) |> terra::resample(chm, method = "bilinear")

chm_stack <- c(chm, chm_100, chm_200)
names(chm_stack) <- c("0.5 m CHM", "1.0 m CHM", "2.0 m CHM")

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

Use the pipeable `lidRviz()` scene builder to combine multiple point
clouds and surfaces in a single 3D figure with true depth occlusion and
per-layer transparency (`alpha`). Shared settings are configured with
`set_camera()`, `set_axes()`, `set_frame()`, `set_render()`, and
`set_facets()`.

![](docs/plot-scene-cloud-chm.png)

``` r
las_50 <- lidR::filter_poi(mc, abs(X - cx) <= 25 & abs(Y - cy) <= 25)
chm_15m <- lidR::rasterize_canopy(
  las_50,
  res = 1.5,
  algorithm = lidR::p2r(subcircle = 0.25, na.fill = lidR::tin())
)
chm_50 <- lidR::rasterize_canopy(
  las_50,
  res = 0.5,
  algorithm = lidR::p2r(subcircle = 0.25, na.fill = lidR::tin())
) |>
  terra::focal(w = 3, fun = mean, na.rm = TRUE)

# Left: semi-transparent teal points under a faceted matte CHM
lidRviz() |>
  add_cloud(las_50, size_px = 4, color = "#1B6E66", alpha = 0.55) |>
  add_surface(
    chm_15m,
    color = "#F3F0EA",
    shading = "matte",
    flat = TRUE,
    alpha = 0.82,
    light_azimuth = 305,
    light_elevation = 38
  ) |>
  set_axes(z_label = "Height (m)") |>
  set_camera(azimuth = 225, elevation = 24) |>
  set_render(panel_px = 900L, edl_strength = 12)

# Right: low-angle view with charcoal points and a smooth matte CHM
lidRviz() |>
  add_cloud(las_50, size_px = 4, color = "#2B2F36", alpha = 0.48) |>
  add_surface(
    chm_50,
    color = "#F5F3EE",
    shading = "matte",
    alpha = 0.88,
    light_azimuth = 260,
    light_elevation = 38
  ) |>
  set_axes(z_label = "Height (m)") |>
  set_camera(azimuth = 300, elevation = 15) |>
  set_render(panel_px = 900L, edl_strength = 12)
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
