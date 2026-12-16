# lidRviz

`lidRviz` is a work in progress that makes it easier to create high-quality, consistent LiDAR figures from R scripts instead of taking screenshots in a LiDAR viewer.

![Three LiDAR plots rendered with plot_cloud(), with points coloured by height: broadleaf, conifer, and treed wetland](docs/plot-cloud-examples.png)

From a terminal outside the checkout, build and install the package:

```sh
Rscript -e 'install.packages(c("lidR", "ragg", "rayvertex", "viridisLite"), repos = "https://cloud.r-project.org")'
R CMD build /path/to/lidRviz
R CMD INSTALL lidRviz_0.1.0.tar.gz
```

```r
cloud <- lidR::readLAS("height-normalized-plot.laz")
lidRviz::plot_cloud(cloud, file = "forest-plot.png")
```

See `?lidRviz::plot_cloud` for options or the [experiment notes](docs/experiments.md) for earlier renders.
