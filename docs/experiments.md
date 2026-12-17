# Rendering experiments

Run the commands below from the repository root. The scripts use their own `renv` environment and are not installed with the package. See [the initial findings](rendering_methods.md) for the renderer comparisons.

## PRF002: Eye-Dome Lighting

```sh
LIDRVIZ_LAS=data/PRF002.las Rscript scripts/01_prepare_data.R
Rscript scripts/16_render_eye_dome.R
```

Open the [EDL off/on comparison](../output/plots/PRF002/eye-dome/comparison.png) or the [shaded panel](../output/plots/PRF002/eye-dome/shaded.png). Both use the same light-gray point disks and oblique 30 m plot frame. The R implementation applies CloudCompare-inspired shading to the cloud at three screen-space scales without shading the axes or filling gaps. Set `LIDRVIZ_EDL_STRENGTH` to adjust the amount of darkening (default `18`), or `LIDRVIZ_POINT_PX` to change the disk diameter (default `8` px).

The [2 × 3 strength grid](../output/plots/PRF002/eye-dome/strength-grid.png) uses fixed EDL strengths of 6, 18, and 36 from left to right, with gray on top and Viridis height colors below.

Run `Rscript scripts/16_render_eye_dome.R --palette-grid` for the [3 × 3 palette grid](../output/plots/PRF002/eye-dome/palette-grid.png). It compares Canopy, Soft Viridis, and Glacier at EDL strengths of 18, 24, and 36 using the same 0–35 m height scale.

For the uploaded 30 m square plots, the same grid uses all returns and a shared 0–45 m height scale:

```sh
(
  export LIDRVIZ_PLOT_FOOTPRINT=square LIDRVIZ_Z_MAX=45 LIDRVIZ_POINTS=60000
  export LIDRVIZ_DATA_DIR=output/las/prepared
  for las in data/las/*/*.las; do
    export LIDRVIZ_LAS="$las"
    export LIDRVIZ_OUTPUT_DIR="output/las/$(basename "$(dirname "$las")")"
    Rscript scripts/01_prepare_data.R &&
      Rscript scripts/16_render_eye_dome.R --palette-grid || exit 1
  done
)
```

The grids are saved to `output/las/<land-cover>/<plot>/eye-dome/palette-grid.png`. Use `--palette-comparison` in place of `--palette-grid` to compare original Viridis, Soft Viridis, and gray at a single EDL strength (default `18`, set by `LIDRVIZ_EDL_STRENGTH`). This saves a separate `palette-edl-18.png`.

Use `--perspective` in place of `--palette-grid` for `viridis-perspective.png`, a single original-Viridis panel with a mild perspective projection and 5 px points by default. Change `LIDRVIZ_OUTPUT_DIR` to keep these renders in a separate folder.

## PRF002: orthographic rayshader with depth edges

```sh
LIDRVIZ_LAS=data/PRF002.las Rscript scripts/01_prepare_data.R
Rscript scripts/15_render_rayshader_orthographic.R
```

The [2 × 2 comparison](../output/plots/PRF002/rayshader-orthographic/comparison.png) uses the same soft high light for Viridis and uniform gray, each with and without depth-edge shading. Individual PNGs are in the same folder. All four keep the orthographic meter axes; only the Viridis panels have a color legend.

## PRF002: static rayshader perspective

```sh
LIDRVIZ_LAS=data/PRF002.las Rscript scripts/01_prepare_data.R
Rscript scripts/14_render_rayshader_perspective.R
```

Open the [lighting comparison](../output/plots/PRF002/rayshader-perspective/comparison.png) to compare unshaded, soft high light, and low side light. All three PNG panels use the same static camera, meter axes, Viridis base colors, and point radii. Individual PNGs are in the same folder.

## PRF002: perspective and motion parallax

```sh
LIDRVIZ_LAS=data/PRF002.las Rscript scripts/01_prepare_data.R
Rscript scripts/13_render_perspective.R
```

Open [`motion.html`](../output/plots/PRF002/perspective/motion.html) in a browser and press **Play** or drag the camera slider. The file works offline. The camera moves sideways while the labeled meter axes, point geometry, and Viridis height scale stay fixed in the scene. [`center.png`](../output/plots/PRF002/perspective/center.png) shows the middle view.

## PRF002: 3D axes and shading

```sh
LIDRVIZ_LAS=data/PRF002.las Rscript scripts/01_prepare_data.R
Rscript scripts/12_render_axis_comparison.R
```

See `depth-fade-comparison.png` and `depth-faded.png` in `output/plots/PRF002/axis-style/`. The depth fade blends the farthest returns up to 40% toward light gray while keeping points opaque. The camera, axes, height legend and point sizes match the unshaded panel. The earlier eye-dome-style experiment is still available as `comparison.png` and `shaded.png`. No browser is required.

## Render the three plot-level examples

Put `PRF001.las`, `PRF002.las`, and `PRF003.las` in `data/`, then run from the repository root with a working Chromium browser (see below):

```sh
Rscript -e 'renv::restore(prompt = FALSE)'
for las in data/PRF001.las data/PRF002.las data/PRF003.las; do
  for step in 01_prepare_data 02_test_rgl 04_test_rayshader 05_test_rayrender 06_test_rayvertex; do
    LIDRVIZ_LAS="$las" LIDRVIZ_RGL_PNG=true Rscript "scripts/$step.R" || exit 1
  done
done
Rscript scripts/11_compare_plot_examples.R data/PRF001.las data/PRF002.las data/PRF003.las
```

Open `output/plots/overview.png` for the shared-scale figure, and `output/plots/<plot>/comparisons/plot.png` for the six renderings of each plot. Interactive WebGL versions are under `output/plots/<plot>/rgl/`. These batch outputs stay local under the ignored `output/` directory.

For the steeper companion view (`output/plots-oblique/overview.png`), use `LIDRVIZ_ELEVATION=32` and `LIDRVIZ_OUTPUT_DIR=output/plots-oblique` for both rendering and composition. Only `06_test_rayvertex.R` is needed for each prepared plot, then pass `--overview-only` and the three paths to `11_compare_plot_examples.R`.

`LIDRVIZ_LAS` selects the plot preset instead of the Megaplot crop. It uses a 30 m circular framing envelope, a shared 0–35 m height legend, 960 × 960 panels, a nominal 4 px point diameter and 32 ray samples by default. It expects already normalized heights in `[-0.5, 35]` m; it does not renormalize, clip, or rescale the input. All three PRF clouds fit this preset and use every return. Other plot width and resolution settings can be overridden with the variables below. When using `LIDRVIZ_OUTPUT_DIR`, it is the parent of the individual plot directories.

## Reproduce the README figure

From the repository root, load the local height-normalized ULS clip and estimate
tree IDs (`lidR` and the LAS file are not bundled with `lidRviz`):

```r
library(lidRviz)
pointcloud <- lidR::readLAS("data/las/broadleaf/plot_2048.las", select = "xyzic")
pointcloud <- lidR::segment_trees(pointcloud, lidR::li2012())
pointcloud$treeID[pointcloud$Classification == 2L] <- NA_integer_
```

Run the [three individual README examples](../README.md#examples) with
`resolution = 600` in each `plot_lidar()` call. Then arrange the three plots side
by side:

```r
panels <- list("Height above ground" = height, "Tree ID" = trees, "Intensity" = intensity)
panel_px <- 600L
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

## Reproduce the Megaplot run

From the repository root, run:

```sh
Rscript -e 'renv::restore(prompt = FALSE)'
Rscript scripts/00_check_environment.R
Rscript scripts/01_prepare_data.R
Rscript scripts/02_test_rgl.R
Rscript scripts/04_test_rayshader.R
Rscript scripts/05_test_rayrender.R
Rscript scripts/06_test_rayvertex.R
Rscript scripts/10_compare_results.R
```

`renv.lock` was captured on R 4.6.1. No dataset download is needed beyond the R packages: the scripts read the already height-normalized `lidR/extdata/Megaplot.laz`. The default sample is 10,000 of the 11,294 returns in an 80 m square. A 30 m square at the same center contains 1,570 returns; use that extent for a plot-scale close-up:

```sh
LIDRVIZ_PLOT_WIDTH=30 Rscript scripts/01_prepare_data.R
LIDRVIZ_PLOT_WIDTH=30 LIDRVIZ_OUTPUT_DIR=output/30m Rscript scripts/02_test_rgl.R
```

Open `output/rgl/height.html` (keep its `lib/` directory alongside it) for the interactive baseline. To include `rgl` in the PNG comparison, run `LIDRVIZ_RGL_PNG=true Rscript scripts/02_test_rgl.R` with a working Chromium browser on `PATH` or set `CHROMOTE_CHROME`. The scripts do not change browser sandbox settings. Without PNG capture, the comparison includes only the backends that produced PNGs and reports the missing panels.

| Environment variable | Default | Purpose |
|---|---:|---|
| `LIDRVIZ_DATA_DIR` / `LIDRVIZ_OUTPUT_DIR` | `data` / `output` | Prepared data and render locations. Use a separate output directory per experiment. |
| `LIDRVIZ_PLOT_WIDTH` / `LIDRVIZ_POINTS` | `80` / `10000` | Crop width in meters and maximum sampled returns. `rayshader` and `rayvertex` are capped at 20,000 returns. |
| `LIDRVIZ_RESOLUTION` / `LIDRVIZ_POINT_PX` | `700` / `2` | Image side in pixels and target diameter. Sphere and mesh radii are derived in meters. |
| `LIDRVIZ_AZIMUTH` / `LIDRVIZ_ELEVATION` | `135` / `22` | Camera angles in degrees. The plot-level preset uses 16° elevation. |
| `LIDRVIZ_THREADS` / `LIDRVIZ_SAMPLES` | `1` / `16` | Renderer thread limit (up to 4) and ray samples per pixel (up to 128). |

Use the same preparation settings for every script in a comparison. The prepared RDS retains the projected LAS and records the source checksum, CRS, original bounds, crop bounds, origin and seed. Generated data and batch output are kept out of Git.

## Optional lidRviewer

`lidRviewer` is not part of the portable lockfile: building it on Ubuntu requires SDL2, GLU and OpenGL development libraries (typically `libsdl2-dev`, `libglu1-mesa-dev`, `libgl-dev`), and the viewer needs a graphical session. Once those prerequisites are available, install the pinned revision into the project library and run the test:

```sh
Rscript -e 'renv::install("r-lidar/lidRviewer@a0de1758e7ac738881b60015789bb24dc0ed131b")'
Rscript scripts/03_test_lidRviewer.R
```

Use `l` to toggle Eye-Dome Lighting and `p` / `m` to change point size. Close the window to return to R.
