# lidRviz

`lidRviz` is a work in progress that makes it easier to create high-quality, consistent LiDAR figures from R scripts instead of taking screenshots in a LiDAR viewer.

![Earlier renders with points coloured by height: broadleaf, conifer, and treed wetland](docs/plot-cloud-examples.png)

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

Points are coloured by height by default. Use `color_by` to choose another
column, and `color_mode = "categorical"` for numeric tree IDs or class codes:

```r
lidRviz::plot_cloud(cloud, color_by = "Intensity", color_range = c(0, 1000))
# When the LAS contains this tree segmentation attribute:
lidRviz::plot_cloud(cloud, color_by = "PredInstance_SAT", color_mode = "categorical")
```

`plot_cloud()` draws numeric axis ticks but no titles or legend, and exports square PNGs. See `?lidRviz::plot_cloud` for options or the [experiment notes](docs/experiments.md) for earlier renders. The package help is generated from roxygen comments in [`R/plot_cloud.R`](R/plot_cloud.R).
