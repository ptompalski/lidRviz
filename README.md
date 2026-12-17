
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
(`install.packages("lidR")`). Here, `pointcloud` is a 30 × 30 m clip,
with `treeID` and `Intensity` attributes for the second and third
examples.

``` r
# Height above ground (default)
height <- plot_lidar(pointcloud, plot_width = 30)

# Tree ID
trees <- plot_lidar(pointcloud, plot_width = 30,
                    color_by = "treeID", color_mode = "categorical")

# Intensity
intensity <- plot_lidar(pointcloud, plot_width = 30, color_by = "Intensity",
                        palette = grDevices::grey(seq(0.15, 0.85, length.out = 128)))
```

### Height styles

All three panels colour the same cloud by height above ground. From left
to right: default axes with Viridis and 5 px points; axes without
numbers with Magma and 3 px points; and no axes, grid, or panes with
Cividis and 7 px points.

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

## The plan

At some point, I’d like `lidRviz` to support:

- isometric-style views of point clouds (in progress)
- visualizations of point cloud metrics
- transects
- animations (am I crazy?)

The idea is to make figure elements customizable, with opinionated
defaults so you don’t have to tweak everything.
