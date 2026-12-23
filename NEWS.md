# lidRviz 0.2.0

## New features

* Added `plot_surface()` and `surface_style()` for rendering static 3D surface models (DEMs, DSMs, CHMs) from `terra::SpatRaster`, numeric matrices, and regular-grid data frames, with support for draped colour rasters, vertical exaggeration (`z_scale`), perimeter side walls (`sides`), and multi-layer faceting (`facet_by("layer")`).
* Added `surface_tin()` for triangulated irregular network (TIN) surfaces built with a dependency-free C++ 2D Delaunay triangulator, including optional cell decimation (`res`), height filtering (`min_z`), edge-length trimming (`max_edge`), flat per-triangle shading (`flat = TRUE`), and shadowed base planes (`base_plane`).
* Added the pipeable multi-layer scene API (`lidRviz()`, `add_cloud()`, `add_surface()`, `set_camera()`, `set_axes()`, `set_frame()`, `set_render()`, `set_facets()`, and `render_scene()`) to combine point clouds and surfaces with true depth-buffer compositing, per-layer `alpha` transparency, constant colours, and stacked colour guides.
* Expanded `camera_view()` azimuth support to a full 0--360 degrees, automatically orienting back panes, vertical grid walls, and axis labels across all quadrants.
* Added layout and typography options to `color_guide()` (`labels`, `position`, `direction`, `bar_width`, `bar_height`, `text_size`, `title_size`, `text_color`, `tick_length`, and `label_gap`).

## Improvements and bug fixes

* Applied linear-light surface shading with a configurable `shading_strength` parameter and additive screen-space ambient and direct lighting for `shading = "rayshader"` and `"matte"`.
* Fixed `grid::packGrob()` border ordering in `color_guide()` so vertical colour-bar labels, titles, categorical keys, and stacked guides receive proper padding without colliding with tick marks.

# lidRviz 0.1.0

* Initial release with `plot_cloud()`, reusable styling components (`point_style()`, `camera_view()`, `axis_style()`, `plot_frame()`, `render_options()`, `facet_by()`, `color_guide()`), Eye-Dome Lighting, view thinning (`thin_cloud_view()`), and multi-format export (`save_plot()`).
