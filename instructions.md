# Forest point cloud visualization in R — exploratory development

This is the original exploration brief. The initial `lidRviz` package implements only the approved static plot renderer; the remaining methods are exploratory.

## 1. Project background

I am considering developing a new R package (working name `lidRviz`) dedicated to the visualization of LiDAR point cloud data, with a particular focus on forestry applications.

I am the developer of `lidRmetrics` and regularly work with airborne laser scanning (ALS), UAV-based laser scanning (ULS), and terrestrial laser scanning (TLS) data. Most of my point cloud processing is done in R using `lidR`, although I am also interested in increasingly using `lasR`.

The motivation for developing this package is that, while there are several tools available for visualizing point clouds, producing attractive, publication-quality, reproducible figures still requires considerable manual work.

In the past, I have also used CloudCompare to visualize point clouds, particularly its shaders, which make it much easier to distinguish individual trees, crowns, stems, and other structural elements.

The goal is not necessarily to develop another general-purpose point cloud viewer, but rather a package that makes it easy to generate high-quality scientific visualizations directly from R.

## 2. Long-term package objectives

The package could eventually include functionality for:

- Publication-quality 3D visualizations of plot- and pixel-level point clouds.
- Vertical cross-sections of point clouds.
- Visualization of individual tree detection and segmentation results.
- Side-by-side comparisons of multitemporal point clouds.
- Comparisons of point clouds acquired using different sensors or acquisition settings.
- Vertical return distributions and foliage profiles.
- Voxel-based visualizations.
- Plan-view visualizations.
- Composite scientific figures combining several visualization types.
- Animations of point clouds and multitemporal changes.
- Advanced shading to improve the perception of three-dimensional forest structure.

The package should make it easy to control and reuse visualization settings, including camera position, projection, point size, colour palettes, spatial extent, lighting, and shading.

A particularly important application will be the automated generation of comparable visualizations of multitemporal point clouds.

### Default look for static plot figures

Use the approved mild-perspective render as the visual baseline when building the package:

- **Colour:** Original Viridis for height above ground, with a matching legend. Allow palette and height-range overrides, and use one range across plots being compared. The reference plots use 0–45 m; this is not a universal limit.
- **Points:** Opaque, camera-facing disks with a fixed **5 px diameter** in the exported image, regardless of camera depth.
- **Projection:** Mild perspective rather than orthographic, starting at **151° azimuth** and **31° elevation**. The prototype uses a field of view of about **14.25°** and matches orthographic scale at the plot centre.
- **Shading:** Multiscale Eye-Dome Lighting (**EDL strength 18**) on the cloud only, using camera-linear depth. Keep the white background, subtle rear grid, and labelled metre axes unshaded.

Use the local [plot_2048 render](output/las-perspective/broadleaf/plot_2048/eye-dome/viridis-perspective.png) as a visual reference. The reproducible R prototype is `scripts/16_render_eye_dome.R --perspective`; see the [experiment notes](docs/experiments.md#prf002-eye-dome-lighting) for the batch settings. This records the starting package defaults, not a change to the experimental scripts.

## 3. Current task

**Do not start developing the actual R package yet.**

The first stage of this project should focus on exploring and testing existing R packages and rendering engines.

The objectives are to:

1. Determine what can already be achieved using existing R packages.
2. Investigate whether CloudCompare-like shading can be achieved entirely within R.
3. Compare the visual quality of different rendering methods.
4. Assess their computational performance and scalability.
5. Identify limitations and functionality that would need to be implemented specifically for the new package.
6. Recommend the most suitable rendering engine or combination of rendering engines.

Whenever possible, use existing functionality rather than developing new rendering algorithms.

## 4. Existing packages and tools to investigate

### Primary packages

- `lidR`: https://github.com/r-lidar/lidR
- `lidRviewer`: https://github.com/r-lidar/lidRviewer
- `rgl`: https://dmurdoch.github.io/rgl/
- `rayshader`: https://www.rayshader.com/
- `rayrender`: https://www.rayrender.net/
- `rayvertex`: https://www.rayvertex.com/
- `ggplot2`: https://ggplot2.tidyverse.org/

### Secondary tools

- PyVista: https://pyvista.org/
- Potree: https://github.com/potree/potree
- CloudCompare: https://www.cloudcompare.org/
- `plotly`
- `ggrastr`

The preference is to keep the proposed package entirely within the R ecosystem. However, Python- or JavaScript-based rendering engines should not be ruled out if they offer significant advantages.

Pay particular attention to the rendering ecosystem developed by Tyler Morgan-Wall (`rayshader`, `rayrender`, and `rayvertex`).

Before implementing the tests, review the current documentation and, where necessary, the source code of these packages. Verify that the proposed functionality is actually supported in the installed versions.

## 5. Rendering methods to investigate

### Test 1 — Standard rgl rendering

Use `rgl` to create a conventional three-dimensional visualization of a point cloud.

Investigate:

- Rendering individual points.
- Rendering points as spheres.
- Point size and transparency.
- Colouring by height, intensity, classification, RGB, and treeID.
- Orthographic versus perspective projection.
- Programmatic camera control.
- Bounding boxes and axes.
- Background colours.
- High-resolution image export.
- Off-screen and headless rendering.
- Exporting interactive scenes to HTML.

This will serve as the baseline for all subsequent tests.

### Test 2 — lidRviewer with Eye-Dome Lighting

Investigate `lidRviewer`, particularly its implementation of Eye-Dome Lighting (EDL).

EDL is of particular interest because it enhances depth discontinuities without requiring the estimation of surface normals. It should therefore be useful for both sparse ALS and dense ULS/TLS point clouds.

Investigate:

- Visual appearance with and without EDL.
- Available EDL parameters.
- Point size and colour settings.
- Rendering performance with large point clouds.
- Programmatic camera control.
- Screenshot and image export capabilities.
- Whether visualization settings can be controlled entirely through R code.
- Whether the viewer blocks execution of other R code.
- Whether the existing rendering engine could be reused or extended in another package.

If some functionality is not exposed through the R API, inspect the source code to determine how difficult it would be to add it.

### Test 3 — rayshader ray-traced rendering

Investigate whether `rayshader` can be used to generate high-quality visualizations of actual point clouds, without converting them to raster surfaces.

Functions of particular interest include:

- `render_points()`
- `render_snapshot()`
- `render_highquality()`
- `render_depth()`

Previous investigation suggests that `render_highquality()` can convert point objects in an rgl scene into small three-dimensional spheres, which can then interact with light and cast shadows. Verify this behaviour.

Investigate two possible approaches:

1. Creating a rayshader scene and adding the point cloud using `render_points()`.
2. Creating a point cloud scene directly in rgl and passing it to `render_highquality()`.

Determine whether a terrain surface is required to initialize the scene or whether a standalone point cloud can be rendered.

Experiment with:

- Point or sphere radius.
- Lighting direction.
- Multiple light sources.
- Ambient lighting.
- Shadows.
- Materials.
- Background colour.
- Camera settings.
- Orthographic projection.
- Antialiasing.
- Image resolution.
- Number of ray-tracing samples.

The goal is to determine whether rayshader can produce visually appealing point cloud figures and whether this approach is computationally practical.

### Test 4 — rayrender and ambient occlusion

Investigate `rayrender` independently of `rayshader`.

Functions of particular interest include:

- `render_scene()`
- `render_ao()`
- `sphere()`

Determine whether it is possible to efficiently construct a scene in which individual LiDAR returns are represented by small spheres or other suitable primitives.

Investigate ambient occlusion (AO) as a way of improving the perception of forest structure.

Compare:

- Rendering without shading.
- Directional lighting.
- Ambient occlusion.
- A combination of lighting and ambient occlusion, where supported.

Pay particular attention to the influence of point radius and point density on the resulting shading.

Investigate whether the geometry can be constructed efficiently using vectorized operations or instancing, rather than repeatedly creating individual scene objects in an R loop.

### Test 5 — rayvertex and screen-space ambient occlusion

Investigate the functionality of `rayvertex`, particularly its software rasterization capabilities and support for screen-space ambient occlusion (SSAO).

Determine:

- Whether point clouds can be rendered directly.
- Whether points must be converted to spheres, meshes, or other geometric primitives.
- Whether lightweight point representations or instanced geometry are supported.
- Whether SSAO can be applied to these representations.
- Which SSAO parameters can be controlled.
- Whether the resulting visualizations are comparable to those produced by CloudCompare.
- Whether this approach is faster than ray tracing.
- Whether rendering can be performed without an active OpenGL window.

If point clouds cannot be rendered efficiently using the existing functionality, document the limitation rather than forcing an inefficient implementation.

## 6. Additional rendering approaches

The following approaches should be investigated after the five primary tests, if the results suggest they are worth pursuing.

### Eye-Dome Lighting using rgl depth buffers

Investigate whether an EDL-style algorithm could be implemented as a post-processing operation applied to an image rendered using rgl.

The proposed workflow is:

1. Render the point cloud using rgl.
2. Extract the RGB image.
3. Extract the depth buffer using `rgl::rgl.pixels()`.
4. Convert depth values to an appropriate camera-space representation.
5. Calculate shading based on depth differences between neighbouring pixels.
6. Apply the shading to the original RGB image.

This would primarily be intended for static scientific figures, rather than real-time interactive visualization.

Investigate existing open-source implementations of EDL before developing anything new.

Important considerations include:

- Perspective and orthographic depth transformations.
- Background masking.
- Sparse point clouds and gaps between points.
- Shading radius and strength.
- Sensitivity to image resolution.
- Edge artefacts.
- Computational performance.

Initially, implement a simple proof of concept in R if feasible. Consider Rcpp only if profiling indicates that performance is insufficient.

### PyVista

Investigate PyVista as an optional rendering backend accessible through `reticulate`.

PyVista already supports Eye-Dome Lighting, camera control, off-screen rendering, and high-resolution image export.

Relevant example:

https://docs.pyvista.org/examples/02-plot/edl.html

PyVista could also serve as a reference implementation against which R-based EDL rendering can be compared.

Do not introduce Python as a mandatory dependency at this stage.

### CloudCompare

If CloudCompare is available, generate reference visualizations using the same test point clouds.

Investigate:

- Eye-Dome Lighting (qEDL).
- Screen-space ambient occlusion (qSSAO).
- ShadeVis / PCV (qPCV).

Note that these are different shading algorithms. In particular, PCV can calculate point-level illumination values, whereas EDL is a screen-space rendering technique.

The objective is not necessarily to reproduce CloudCompare's implementation exactly, but to achieve similarly useful visualizations of forest structure.

### Potree

Briefly investigate whether Potree could eventually be used as the basis for an R htmlwidget, allowing large interactive point clouds to be displayed in Quarto documents, Shiny applications, and package documentation websites.

This is a potential long-term extension, not a priority for the current development stage.

## 7. Test datasets

Use real forest point clouds whenever possible.

Ideally, include the following:

| Dataset | Purpose |
|---|---|
| Low-density ALS point cloud | Typical forest inventory applications |
| High-density ALS or ULS point cloud | Individual crown visualization |
| TLS point cloud | Detailed stem and branch visualization |
| Segmented point cloud | Visualization of individual trees |
| Multitemporal point clouds | Consistency of visualization settings |

Use available local datasets or publicly available example datasets. Start with datasets included in `lidR` if no other data are readily available.

Do not download very large datasets without prior approval.

For the initial experiments, use a height-normalized point cloud representing a single forest plot or a 20 × 20 m or 30 × 30 m pixel.

Where possible, use datasets containing:

- X, Y, Z coordinates.
- Intensity.
- Classification.
- Return number.
- RGB.
- Individual tree IDs.

Not all attributes need to be present in every dataset.

Shift coordinates to a local coordinate system before rendering to avoid potential numerical precision issues associated with large geographic coordinates.

Retain the original coordinate information as metadata.

## 8. Standardized visualization settings

The tests should be designed in such a way that visual differences between rendering engines can be compared fairly.

Use consistent:

- Input points.
- Spatial extent.
- Camera azimuth and elevation.
- Camera target and framing.
- Orthographic projection.
- Height range.
- Colour palettes and colour mapping.
- Background colour.
- Output image dimensions.
- Sampling methods and random seeds.

Use the same base point colours for all rendering engines, where possible.

Start with the following colour schemes:

- Height-based blue colour gradient.
- Height-based green colour gradient.
- Grayscale.
- Uniform colour, to emphasize shading effects.
- Individual tree IDs using categorical colours.
- RGB, where available.

For initial tests, use a white background and an orthographic projection suitable for scientific publications.

Note that point size may be defined differently by different rendering engines. Some use screen-space pixels, whereas others use spheres with radii defined in world coordinates.

Document these differences and attempt to match their apparent sizes in the rendered images. Do not assume that identical numerical point-size parameters are equivalent.

Include additional renderings with different point sizes, particularly when investigating ambient occlusion and ray tracing.

## 9. Desired publication-quality visualization

One of the main types of figures I want to create is a three-dimensional visualization of a point cloud representing a forest plot or raster pixel.

The desired appearance is:

- A relatively small, spatially defined point cloud.
- Orthographic projection.
- Slightly elevated viewing angle.
- White or transparent background.
- Thin bounding box defining the plot extent.
- Small points with a continuous colour gradient based on height.
- Optional height scale and colour legend.
- Minimal axes and other visual clutter.
- Consistent dimensions and camera angles when comparing multiple plots.

Generate several examples of this type of visualization.

The objective is to make figures that could be included directly in scientific manuscripts without having to manually edit screenshots from CloudCompare.

Also investigate how titles, panel labels, legends, and other annotations could be added programmatically, either within the rendering engine or during figure composition in R.

## 10. Performance benchmarking

Compare the rendering engines using point clouds of increasing size:

- 10,000 points.
- 100,000 points.
- 1,000,000 points.
- Optionally, 5,000,000 points if performance is acceptable.

Use reproducible sampling and ensure that all rendering engines receive the same points for each benchmark.

Where possible, use spatially representative or nested samples.

Measure the following separately:

- Input data preparation time.
- Scene construction time.
- Rendering time.
- Image export time.
- Total execution time.
- Peak RAM utilization.
- GPU utilization and GPU memory, where relevant.
- Output file size.

Run benchmarks multiple times and report both typical performance and variability.

Where practical, run each benchmark in a separate R process to avoid interference from retained scene objects, memory allocation, and previous rendering operations.

Record:

- Operating system.
- CPU.
- Available RAM.
- GPU.
- R version.
- Package versions.
- Rendering parameters.
- Output resolution.
- Number of rendering threads, where applicable.

Distinguish between interactive rendering performance and static image generation performance. Frame rate and time required to produce a high-quality ray-traced image are not directly comparable.

Start with smaller datasets and gradually increase their size. Do not attempt extremely memory-intensive operations without first assessing their likely resource requirements.

In particular, be careful when converting millions of points into individual spheres or meshes.

The benchmarks should not interfere unnecessarily with other users of the workstation.

Use configurable limits for the number of points, rendering threads, image resolution, and ray-tracing samples. Record tests that fail or exceed reasonable resource limits.

## 11. Evaluation criteria

Evaluate each rendering engine based on:

- Visual quality.
- Perception of depth.
- Ability to distinguish individual trees.
- Visibility of overlapping crowns.
- Visibility of understory vegetation.
- Visibility of stems and branches.
- Suitability for sparse ALS data.
- Suitability for dense ULS and TLS data.
- Rendering speed.
- Memory requirements.
- Scalability.
- Ease of implementation.
- Programmatic control.
- Reproducibility.
- Interactive visualization capabilities.
- Headless rendering capabilities.
- High-resolution image export.
- Support for annotations and legends.
- Installation complexity.
- External dependencies.
- Cross-platform compatibility.
- Software licensing and suitability for integration into an R package.

Pay particular attention to compatibility with Windows and Ubuntu Linux.

Do not automatically assume that ray tracing will produce better scientific visualizations. More realistic lighting can sometimes obscure details or create misleading visual differences.

Document cases in which shading makes the point cloud easier or more difficult to interpret.

## 12. Cross-section visualization

I already developed a simple R function for visualizing point cloud cross-sections:

https://gist.github.com/ptompalski/1aea3e7764b73703a24437adc3c1ed0e

The existing implementation is relatively old and could be improved.

Review this function and the current functionality of `lidR::clip_transect()`.

The eventual cross-section visualization functionality should support:

- Transect definition using two coordinates.
- Transect definition using an sf line.
- Transect definition using a centre coordinate and azimuth.
- Configurable transect width.
- Distance along the transect starting at zero.
- Correct projection of points onto the transect.
- Configurable point size and transparency.
- Continuous and categorical colour attributes.
- RGB colouring.
- Equal aspect ratio or vertical exaggeration.
- Multiple point clouds displayed together or in separate panels.
- Consistent coordinate and colour scales.
- Terrain and ground profiles.
- Individual tree locations and IDs.
- Optional overview map showing the location of the transect.
- Rasterized rendering of dense point clouds using packages such as `ggrastr`.

The function should return a ggplot object so that it can easily be modified and combined with other figures.

Review the existing code and prepare recommendations for improvement. A small proof of concept is welcome, but prioritize the 3D rendering experiments.

## 13. Potential package architecture

The eventual package should separate the following components:

### Data preparation

- Input validation.
- Clipping.
- Coordinate transformation.
- Sampling.
- Attribute extraction.
- Colour mapping.
- Spatial extent definition.

The package should support `lidR::LAS` objects, but should not be limited to them.

Where possible, also support `data.frame`, `data.table`, matrices, and point cloud data originating from `lasR`.

### Scene definition

Define a common representation of:

- Points and point attributes.
- Colours.
- Camera settings.
- Bounding boxes.
- Projection.
- Spatial extent.
- Lighting.
- Shading.
- Annotations.
- Output resolution.

This would make it possible to use different rendering engines without changing the user-facing interface.

### Rendering backends

Potential backends include:

- `ggplot2` for 2D visualization.
- `rgl` for conventional 3D visualization.
- `lidRviewer` for interactive EDL visualization.
- `rayshader` / `rayrender` for ray tracing and ambient occlusion.
- `rayvertex` for software rasterization and SSAO.
- PyVista as an optional advanced rendering backend.

The actual choice of rendering backends should be informed by the results of the experiments.

### Figure composition and export

Investigate compatibility with:

- `patchwork`
- `cowplot`
- `ggplot2`
- `grid`
- Quarto
- High-resolution PNG and TIFF export.
- PDF and SVG export where supported.
- Interactive HTML export.

Three-dimensional point cloud panels may need to be rasterized even when the rest of a composite scientific figure is exported in vector format.

## 14. Potential future user interface

The following examples illustrate the intended simplicity of the eventual package interface.

These functions do not exist yet and should not be implemented as a complete API during the exploratory stage.

```r
plot_cloud(
  las,
  color = Z,
  palette = "Blues",
  projection = "orthographic",
  azimuth = 45,
  elevation = 15,
  point_size = 1.5,
  box = TRUE,
  background = "white",
  shading = "none"
)
```

Different shading methods could potentially be exposed through a common argument:

```r
plot_cloud(las, shading = "none")
plot_cloud(las, shading = "edl")
plot_cloud(las, shading = "ao")
plot_cloud(las, shading = "ssao")
plot_cloud(las, shading = "raytrace")
```

Visualization settings should ideally be reusable:

```r
style <- cloud_style(
  palette = "Blues",
  background = "white",
  zlim = c(0, 35),
  azimuth = 45,
  elevation = 20,
  projection = "orthographic",
  box = TRUE
)

p1 <- plot_cloud(las_2022, style = style)
p2 <- plot_cloud(las_2025, style = style)
```

Another important application is multitemporal comparison:

```r
plot_cross_section(
  list(
    "2022" = las_2022,
    "2023" = las_2023,
    "2024" = las_2024,
    "2025" = las_2025
  ),
  p1 = c(x1, y1),
  p2 = c(x2, y2),
  width = 5,
  color = Z,
  point_size = 0.2,
  facet = TRUE,
  zlim = c(0, 40)
)
```

When comparing multiple point clouds, the spatial extent, camera target, camera angle, zoom, and colour range should all be consistent. Independently centring or scaling individual point clouds could obscure actual differences between acquisitions.

## 15. Repository organization

Use the following initial repository structure:

```text
lidRviz/
├── AGENTS.md
├── README.md
├── PLAN.md
├── .gitignore
├── R/
│   ├── prepare_points.R
│   ├── visualization_settings.R
│   └── benchmark_helpers.R
├── scripts/
│   ├── 00_check_environment.R
│   ├── 01_prepare_data.R
│   ├── 02_test_rgl.R
│   ├── 03_test_lidRviewer.R
│   ├── 04_test_rayshader.R
│   ├── 05_test_rayrender.R
│   ├── 06_test_rayvertex.R
│   ├── 07_test_edl_postprocessing.R
│   ├── 08_test_pyvista.R
│   ├── 09_benchmark.R
│   └── 10_compare_results.R
├── data/
├── output/
│   ├── rgl/
│   ├── lidRviewer/
│   ├── rayshader/
│   ├── rayrender/
│   ├── rayvertex/
│   ├── edl/
│   └── comparisons/
├── benchmarks/
└── docs/
    ├── package_review.md
    ├── rendering_methods.md
    ├── cross_section_review.md
    ├── benchmark_results.md
    └── recommendations.md
```

This structure is provisional and can be modified if a better organization is identified.

Do not commit large point cloud datasets, intermediate rendering files, or other unnecessarily large files to Git.

Retain a selected set of representative example visualizations and benchmark results.

Do not initialize a formal R package until the exploratory work is sufficiently advanced.

## 16. Development guidelines

- Prefer simple, readable, modular R code.
- Reuse existing package functionality whenever possible.
- Avoid unnecessary dependencies.
- Avoid premature optimization.
- Use reproducible random seeds.
- Make all paths configurable.
- Avoid hard-coded machine-specific settings.
- Make scripts runnable independently where practical.
- Share common data preparation and visualization settings across experiments.
- Record package versions and relevant system information.
- Verify function arguments against current documentation.
- Distinguish between tested functionality and theoretical possibilities.
- Document failed experiments and limitations.
- Do not silently change rendering parameters to make one method look better than another.
- Profile code before implementing computationally intensive functions in C++.
- Do not modify the source code of installed third-party packages.
- Review software licenses before copying or adapting rendering algorithms.
- Do not install system-level dependencies or make administrative changes without approval.

The code should be suitable for development using Positron and Codex.

## 17. Expected deliverables

At the end of the exploratory phase, the repository should contain:

### Reproducible R scripts

Individual scripts demonstrating each rendering engine using common test datasets and visualization settings.

### Example visualizations

For each rendering engine, generate:

- Standard height-coloured point cloud.
- Uniform-coloured point cloud.
- Point cloud with advanced shading, where supported.
- Individual tree segmentation visualization.
- At least one publication-style figure.
- Examples using different point densities and point sizes.

### Comparison figures

Generate side-by-side figures showing the same point cloud rendered using different engines.

Where possible, include:

- Unshaded versus shaded visualizations.
- EDL versus ambient occlusion versus ray tracing.
- Effects of varying point size.
- Effects of varying point density.
- Effects of varying shading strength.
- Comparisons across ALS, ULS, and TLS data.

### Performance results

Save raw benchmark results in CSV format and generate summary tables and plots.

Include rendering time and peak memory utilization as functions of point count.

### Technical documentation

Document how each rendering approach works, which features are supported, and any limitations encountered.

Include links to relevant documentation, source code, and scientific publications describing the rendering algorithms.

### Final recommendations

Prepare a report addressing:

1. Which rendering engine produces the most useful scientific visualizations?
2. Which engine provides the best performance?
3. Which engine is most suitable for sparse ALS data?
4. Which engine is most suitable for dense ULS and TLS data?
5. Can CloudCompare-like shading be achieved entirely within R?
6. Is rayshader suitable as a primary rendering backend?
7. Would direct use of rayrender or rayvertex be more appropriate?
8. Is it worth developing a custom EDL implementation?
9. Is PyVista necessary?
10. Should the package support multiple rendering backends?
11. What functionality would need to be developed from scratch?
12. What should be included in the first version of the package?
13. What are the main technical risks and limitations?

Provide a recommended package architecture and a proposed development roadmap based on actual test results.

## 18. Order of work

Proceed in the following order:

**Phase 1 — Preparation**

- Review the available packages and documentation.
- Check the local R and system environment.
- Create the repository structure.
- Identify suitable test datasets.
- Implement common data preparation and visualization settings.

**Phase 2 — Initial rendering experiments**

- Standard rgl.
- lidRviewer with and without EDL.
- rayshader.
- rayrender.
- rayvertex.

Initially use approximately 10,000 points and moderate output resolution.

**Phase 3 — Visual comparison**

- Generate standardized comparison figures.
- Experiment with lighting, shading, and point size.
- Identify promising rendering approaches.
- Identify limitations.

**Phase 4 — Performance benchmarks**

- Increase point counts.
- Measure rendering times and memory requirements.
- Evaluate scalability.

**Phase 5 — Additional experiments**

- Investigate EDL post-processing using rgl depth buffers.
- Investigate PyVista if justified by the previous results.
- Compare against CloudCompare where possible.
- Review and improve the cross-section visualization function.

**Phase 6 — Recommendations**

- Summarize the findings.
- Recommend the rendering architecture.
- Propose the scope of the first package release.
- Prepare a detailed implementation plan.

The primary objective of this exploratory stage is to make informed decisions about the future package based on actual experiments, rather than assumptions about the capabilities of existing rendering libraries.
