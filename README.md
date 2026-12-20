
<!-- README.md is generated from README.Rmd. Edit and render README.Rmd to update the text. -->

# lidRviz

`lidRviz` is an R package for creating high-quality, consistent figures
of lidar point clouds. It’s designed to work with `lidR`. If you’re
tired of taking screenshots in a LiDAR viewer, this package might help.

<figure>
<img src="docs/plot-cloud-examples.png"
alt="The same point cloud coloured by height above ground, tree ID, and greyscale intensity" />
<figcaption aria-hidden="true">The same point cloud coloured by height
above ground, tree ID, and greyscale intensity</figcaption>
</figure>

## Installation

``` r
install.packages("pak") # If not already installed
pak::pak("ptompalski/lidRviz")
library(lidRviz)
```

## Examples

Start with a height-normalized point cloud, for example a LAS object
loaded with `lidR::readLAS()`. Install `lidR` if needed
(`install.packages("lidR")`). By default, `plot_lidar()` fits the plot
frame to the supplied points.

Here, `pointcloud` is a 30 × 30 m airborne laser scanning (ALS) clip of
a broadleaf stand along the Prophet River in northern British Columbia,
Canada ([Bater et al. (2026), Figure
6](https://essd.copernicus.org/articles/18/2075/2026/essd-18-2075-2026.html#F6)).
The scan supplies `Intensity`; `treeID` was estimated with
`lidR::segment_trees()` using `lidR::li2012()`.

``` r
# Height above ground (default)
height <- plot_lidar(pointcloud)

# Tree ID
trees <- plot_lidar(pointcloud, color_by = "treeID", color_mode = "categorical")

# Intensity
intensity <- plot_lidar(pointcloud, color_by = "Intensity",
                        palette = grDevices::grey(seq(0.15, 0.85, length.out = 128)))
```

### Custom styling

All three panels below colour the same cloud by height above ground.
From left to right: default axes with Viridis and 5 px points; axes
without numbers with Magma and 3 px points; and no axes, grid, or panes
with Cividis and 7 px points.

<figure>
<img src="docs/plot-cloud-height-styles.png"
alt="Height above ground with three point sizes, palettes, and axis styles" />
<figcaption aria-hidden="true">Height above ground with three point
sizes, palettes, and axis styles</figcaption>
</figure>

### Camera views

The left panel shows an orthographic view at a 120-degree azimuth and
31-degree elevation. The middle panel raises the elevation to 42 degrees
and uses the default mild perspective. The right panel keeps the middle
camera’s orientation but widens the field of view to 55 degrees with
`camera_view(fov = 55)`. This brings the camera closer, making nearby
parts of the cloud appear larger relative to distant parts.

<figure>
<img src="docs/plot-cloud-camera-views.png"
alt="Rotated orthographic, mild perspective, and wide-angle perspective views of the same cloud" />
<figcaption aria-hidden="true">Rotated orthographic, mild perspective,
and wide-angle perspective views of the same cloud</figcaption>
</figure>

### Different point cloud types

Plot any point cloud data, including ALS, TLS, MLS, and UAV point
clouds. The examples below show height above ground for scans with
different spatial extents.

The first example shows the full `Megaplot.laz` airborne laser scan
bundled with `lidR`.

<figure>
<img src="docs/plot-cloud-als-megaplot.png"
alt="Full Megaplot airborne laser scan coloured by height above ground" />
<figcaption aria-hidden="true">Full Megaplot airborne laser scan
coloured by height above ground</figcaption>
</figure>

``` r
megaplot <- lidR::readLAS(system.file("extdata", "Megaplot.laz", package = "lidR"))
plot_lidar(megaplot, point_px = 3, resolution = 800, color_range = c(0, 30))
```

The second example shows a dense, ground-based mobile laser scan (Woods,
Penner, and Vandendaele (2026), [3Dtrees dataset
3229](https://3dtrees.earth/datasets/3229), [CC BY
4.0](https://creativecommons.org/licenses/by/4.0/).) The example starts
with height-normalized point data in `prf036` and shows only returns
from 0 to 25 m above ground.

<figure>
<img src="docs/plot-cloud-mls-prf036.png"
alt="View-thinned Petawawa PRF036 mobile laser scan coloured by height above ground" />
<figcaption aria-hidden="true">View-thinned Petawawa PRF036 mobile laser
scan coloured by height above ground</figcaption>
</figure>

``` r
prf036_0_25 <- subset(prf036, Z >= 0 & Z <= 25)
plot_lidar(
  prf036_0_25, view_thinning = TRUE, resolution = 800,
  point_px = 2, palette = viridisLite::magma(256), zlim = c(0, 25),
  axes = axis_style(z_breaks = seq(0, 25, 5))
)
```

### Cross-sections

By setting the camera at a low elevation angle, you can create a
near-side-on view of a forest transect. This 80 × 5 m transect uses a
separate UAV laser scan by McGlade et al., from [3Dtrees dataset
3710](https://3dtrees.earth/datasets/3710) ([CC BY
4.0](https://creativecommons.org/licenses/by/4.0/)).

``` r
plot_lidar(
  transect, 
  color_by = "treeID", color_mode = "categorical",
  point_px = 2,
  camera = camera_view(projection = "orthographic", azimuth = 178, elevation = 5),
  axes = axis_style(show_axes = FALSE, show_grid = FALSE, show_panes = FALSE)
)
```

<figure>
<img src="docs/plot-cloud-transect.png"
alt="Two near-side-on views of the same 80 by 5 m forest transect, coloured by tree ID on the left and return number on the right" />
<figcaption aria-hidden="true">Two near-side-on views of the same 80 by
5 m forest transect, coloured by tree ID on the left and return number
on the right</figcaption>
</figure>
