
<!-- README.md is generated from README.Rmd. Edit and render README.Rmd to update the text. -->

# lidRviz

`lidRviz` is an R package for creating high-quality, consistent figures
of lidar point clouds. It’s designed to work with `lidR`. If you’re
tired of taking screenshots in a LiDAR viewer, this package might help.

![The same point cloud coloured by height above ground, tree ID, and
greyscale intensity](docs/plot-cloud-examples.png)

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

Here, `pointcloud` is a 30 × 30 m clip from a UAV laser scan by McGlade
et al., from [3Dtrees dataset 3710](https://3dtrees.earth/datasets/3710)
([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). The
examples colour points by height, tree ID (`treeID`), or return
intensity (`Intensity`).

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

![Height above ground with three point sizes, palettes, and axis
styles](docs/plot-cloud-height-styles.png)

### Camera views

The left panel shows an orthographic view at a 120-degree azimuth and
31-degree elevation. The middle panel raises the elevation to 42 degrees
and uses the default mild perspective. The right panel keeps the middle
camera’s orientation but widens the field of view to 55 degrees with
`camera_view(fov = 55)`. This brings the camera closer, making nearby
parts of the cloud appear larger relative to distant parts.

![Rotated orthographic, mild perspective, and wide-angle perspective
views of the same cloud](docs/plot-cloud-camera-views.png)

### Eye-Dome Lighting (EDL)

Eye-Dome Lighting (EDL) darkens point pixels where nearby points are
closer to the camera. This makes depth boundaries, such as the edges of
overlapping tree crowns, easier to see without shading the axes or
background.

The same height-coloured cloud is shown with EDL off on the left and at
the default strength on the right. The camera, point size, and colour
scale are the same in both panels.

![The same forest point cloud without EDL on the left and with default
EDL on the right, where overlapping crowns are more
distinct](docs/plot-cloud-edl.png)

``` r
without_edl <- plot_lidar(pointcloud, plot_width = 30, resolution = 600, edl_strength = 0)
with_edl <- plot_lidar(pointcloud, plot_width = 30, resolution = 600, edl_strength = 18)
```

### Different point cloud types

Plot any point cloud data, including ALS, TLS, MLS, and UAV point
clouds. The examples below show a full airborne scan and a terrestrial
scan at both plot and individual-tree scales.

The first example shows the full `Megaplot.laz` airborne laser scan
bundled with `lidR`, coloured by height above ground.

![Full Megaplot airborne laser scan coloured by height above
ground](docs/plot-cloud-als-megaplot.png)

``` r
megaplot <- lidR::readLAS(system.file("extdata", "Megaplot.laz", package = "lidR"))
plot_lidar(megaplot, point_px = 3, resolution = 800, color_range = c(0, 30))
```

The second example uses a terrestrial laser scan (TLS) from [3Dtrees
dataset 1389](https://3dtrees.earth/datasets/1389) ([CC BY-NC
4.0](https://creativecommons.org/licenses/by-nc/4.0/)). The left panel
shows the full scan, the right panel a single tree from that scan.

![Terrestrial scan coloured by predicted tree ID, excluding ID 0 (left),
and tree 96 coloured by height (right)](docs/plot-cloud-tls-1389.png)

``` r
tls <- lidR::readLAS("3dtrees_1389_6523_point-cloud-with-predictions.laz")
ids <- tls$PredInstance
tree_palette <- rep(grDevices::hcl.colors(5, "Dark 3"),
                    length.out = length(unique(ids[is.finite(ids)])))
plot_lidar(
  tls, color_by = "PredInstance", color_mode = "categorical",
  palette = tree_palette, point_px = 2, view_thinning = TRUE
)
singletree <- lidR::filter_poi(tls, PredInstance == 96)
tree_view <- plot_lidar(singletree, point_px = 2)
```

### Cross-sections

By setting the camera at a low elevation angle, you can create a
near-side-on view of a forest transect. This 80 × 5 m transect also uses
UAV laser scan data from [3Dtrees dataset
3710](https://3dtrees.earth/datasets/3710).

``` r
plot_lidar(
  transect, 
  color_by = "treeID", color_mode = "categorical",
  point_px = 2,
  camera = camera_view(projection = "orthographic", azimuth = 178, elevation = 5),
  axes = axis_style(show_axes = FALSE, show_grid = FALSE, show_panes = FALSE)
)
```

![Two near-side-on views of the same 80 by 5 m forest transect, coloured
by tree ID on the left and return number on the
right](docs/plot-cloud-transect.png)

## View thinning for faster plotting

Point clouds, especially dense or large datasets, can be slow to plot.
To speed up plotting, `plot_lidar()` can thin the view to reduce the
number of points rendered.

View thinning divides the camera view into small cells and keeps only
the nearest point in each occupied cell. This makes even very dense
scans practical to plot. By default, `plot_lidar()` thins panels with
more than 500,000 points.

![](docs/view-thinning-schematic.png)

For example, loading the 96-million-point TLS scan took ~16 seconds, and
rendering it with thinning took ~29 seconds at the default resolution
with 2 px points. Without thinning, a 2-million-point subset took ~158
seconds. At that rate, rendering the full scan without thinning would
take about two hours.
