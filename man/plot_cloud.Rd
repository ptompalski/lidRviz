\name{plot_cloud}
\alias{plot_cloud}
\title{Render a height-normalized LiDAR point cloud}
\usage{
plot_cloud(
  cloud, file = NULL, center = NULL, plot_width = NULL, zlim = NULL,
  height_range = NULL, palette = viridisLite::viridis(128),
  azimuth = 151, elevation = 31, point_px = 5L, edl_strength = 18,
  resolution = 900L, title = NULL
)
}
\arguments{
  \item{cloud}{A \code{lidR} LAS object or a data frame with finite numeric
    columns \code{X}, \code{Y}, and \code{Z}. Coordinates must be in metres
    and \code{Z} must already be height above ground.}
  \item{file}{An optional PNG path in an existing directory. An existing
    file at that path is overwritten.}
  \item{center}{The centre of the square plot frame, as an \code{X, Y}
    pair in the input coordinate system. Defaults to the midpoint of the
    input's XY bounds.}
  \item{plot_width}{The side length of the square plot frame, in metres.
    Defaults to the smallest width that contains all points around
    \code{center}, or 1 m if all XY coordinates are at the centre.}
  \item{zlim}{The lower and upper bounds of the vertical frame, in metres.
    The default includes all heights as well as -0.5 m and 0 m.}
  \item{height_range}{The lower and upper colour limits, in metres. Defaults
    to \code{zlim}, with its lower limit raised to zero if the frame spans
    positive heights. Returns outside these limits use the nearest endpoint colour.}
  \item{palette}{At least two opaque R colours, ordered from low to high.}
  \item{azimuth}{Camera azimuth in degrees clockwise from north (92 to 178).}
  \item{elevation}{Camera elevation in degrees above horizontal (5 to 80).}
  \item{point_px}{Point diameter in pixels at native export size (an integer
    from 1 to 8).}
  \item{edl_strength}{Eye-Dome Lighting strength, from 0 (off) to 500.}
  \item{resolution}{Side length of the square plot panel in pixels (an
    integer from 128 to 1200). A PNG has this width and includes extra
    space in its height for the legend and optional title.}
  \item{title}{An optional title above the plot.}
}
\value{
  A \pkg{grid} grob containing the rendered point cloud, plot frame, and
  height legend. Draw it with \code{grid::grid.draw()}. The grob is not
  drawn to the current device. Resizing it for composition scales the
  rasterized point layer along with the panel.
}
\description{
  Render a static mild-perspective point cloud with metre axes and a height
  legend. Multiscale Eye-Dome Lighting uses camera-linear depth to shade
  the point layer without shading the axes or background.
}
\details{
  The function does not normalize, clip, or subsample the cloud. The frame
  must enclose all supplied points. The horizontal axes show distances
  within the plot frame rather than absolute coordinates. For comparisons,
  supply the same \code{center}, \code{plot_width}, \code{zlim}, and
  \code{height_range} and keep the camera and resolution fixed. The renderer
  is intended for plot-scale point clouds.
}
\examples{
cloud <- data.frame(
  X = c(700001, 700002, 700003, 700004),
  Y = c(5200001, 5200002, 5200001, 5200002),
  Z = c(0, 3, 6, 8)
)
figure <- plot_cloud(cloud, resolution = 256)
grid::grid.newpage()
grid::grid.draw(figure)
}
