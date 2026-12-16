# Plot-level rendering results

## PRF002 orthographic rayshader with depth edges

The [orthographic comparison](experiments.md#prf002-orthographic-rayshader-with-depth-edges) uses the same soft high light as the perspective render and the same camera and axes as the earlier orthographic figures. All 6,427 returns are rendered as 0.22 m spheres, with either Viridis or a uniform gray base color. A separate ray-traced depth pass uses those same spheres and camera. The depth-edge pass darkens a return where a nearby image pixel contains a closer return. It does not change opacity, the grid, or the axes.

The depth edges are easier to see in gray, where they add contrast around overlapping returns. They do not clearly separate individual trees throughout the plot.

## PRF002 with rayshader lighting

The [static perspective comparison](experiments.md#prf002-static-rayshader-perspective) matches the center camera of the motion experiment. `rayshader::render_highquality()` ray traces all 6,427 returns as 0.22 m spheres. The flat baseline uses emissive spheres that are not sampled as lights; the other panels use diffuse spheres, uniform ambient fill, and one broad area light. The rear grid and axes are kept out of the lighting calculation.

The soft high light adds visible relief to the crowns. Lower side lighting makes the shading more directional but also darkens the understory. Neither clearly separates foreground and background trees; much of the visible relief is shading on the point spheres themselves. Use the unshaded panel when matching visible colors to the height legend matters.

## PRF002 with motion parallax

The [perspective experiment](experiments.md#prf002-perspective-and-motion-parallax) keeps all 6,427 returns and the same meter axes and Viridis scale. The elevated camera slides 18 m sideways at fixed focal length while looking at the center of the plot frame. Each disk retains its 0.22 m radius; nearer returns appear larger and move farther across the image than distant ones. The renderer does not fade, shade, or fill in the cloud. This gives a motion cue for depth, not a reconstruction of an eye-level walk or of stems that the sensor did not capture.

## PRF002 with 3D axes

The reference-style figure in `output/plots/PRF002/axis-style/` uses all 6,427 PRF002 returns. It uses a 30 m local frame, a 31° camera elevation, unobtrusive rear grid planes, and Viridis height colors. X and Y are measured from the southwest corner of the local frame. The floor is at −0.5 m so the small negative heights are retained.

The panels use the same rayvertex render of camera-facing point disks. In `depth-fade-comparison.png`, the right panel blends each visible return's height color toward light gray according to camera depth, from no fade at the 10th depth percentile to 40% at the 90th. This preserves point opacity, size and visibility. The contrast between near and far returns is clearest in the lower layer of PRF002. Use the unshaded panel when precise comparison to the height legend matters.

The earlier `comparison.png` applies bounded depth-edge darkening only where a nearby pixel contains a closer return. This is an eye-dome-style effect, not CloudCompare's implementation.

## Earlier three-plot comparison

At the same display size, the 80 m Megaplot crop compressed too much structure into tiny marks. The three-plot figures use all 9,905, 6,427 and 12,932 returns for PRF001, PRF002 and PRF003 respectively, with a tighter common frame, larger points, a subdued ochre-to-green height palette, and a shared height legend and distance scale. The wire box was removed rather than drawn over the vegetation.

Ground-class returns are centered near 0 m, so the existing Z values were used as heights. The LAS files have no declared CRS; no CRS was assumed or assigned. `lidR` reports inconsistent return-number fields in PRF001 and PRF002. Those fields are not used in the figures, and the original files were not edited.

The overviews use rayvertex SSAO. The 16° view separates the vertical layers; a 32° companion view opens up the crown groups in PRF003. The per-plot comparisons put SSAO next to the identical unshaded mesh. Here its darkening is modest: plot framing, viewpoint and the larger marks change readability more than the lighting method. A visible gap in the cloud is not filled by geometry or interpolated as a surface. See the [experiment notes](experiments.md#render-the-three-plot-level-examples) for local figure paths and reproduction commands.

## Initial Megaplot findings

The 80 m ALS crop uses 10,000 returns from `lidR`'s already normalized `Megaplot.laz` (EPSG:26917). All scripted comparison panels use the same returns, azimuth (135°), elevation (22°), orthographic view volume, white background and 700 × 700 resolution. Height coloring uses the same fixed 0–30 m blue scale. At this resolution the nominal 2 px diameter corresponds to a sphere radius of about 0.175 m. Raster points, lit spheres and octahedra need not cover or color the same pixels.

![Six initial Megaplot comparisons rendered from the same returns](megaplot-comparison.png)

| Backend | Result on this run |
|---|---|
| [`rgl` 1.3.36](https://dmurdoch.github.io/rgl/) | Generated interactive WebGL HTML for points, spheres, a perspective view and an orthographic box. A local Chromium render produced static PNGs without native OpenGL. This host's null `rgl` build could not produce a native snapshot under Xvfb; the Chromium process used for these examples was restricted to locally generated HTML and launched without its sandbox because the host blocked unprivileged user namespaces. That setting is not part of the project. |
| [`lidRviewer` 1.0.0](https://github.com/r-lidar/lidRviewer) | Installation stopped at missing SDL2, GLU and OpenGL development libraries. No host packages were changed and there is no EDL image yet. The pinned source exposes the `l` keyboard toggle and `view(las, detach = TRUE)`; the default call blocks, and the R API does not expose a fixed camera, EDL strength, or screenshot export. These are source observations, not local runtime results. |
| [`rayshader` 0.41.2](https://www.rayshader.com/reference/render_highquality.html) | `render_highquality()` rejected a pure `rgl` point scene when it tried to read a missing surface. With a 4 cm white starter surface and the `points3d` tag, it converted the actual returns into analytic spheres and rendered height and uniform panels with two lights. No rasterization of the cloud was involved. A small `plot_3d()` → `render_points()` probe also produced a sphere from an altitude-bearing point. The released renderer builds spheres one at a time; don't extrapolate these results to dense TLS. |
| [`rayrender` 0.42.0](https://www.rayrender.net/reference/render_scene.html) | Vectorized [`create_instances()`](https://www.rayrender.net/reference/create_instances.html) placed analytic spheres without a terrain or `rgl` scene. Raw albedo and distant area-light passes rendered headlessly. [`render_ao()`](https://www.rayrender.net/reference/render_ao.html) failed with `Index out of bounds: [index='auto_exposure']`, even though the same geometry rendered in the other passes. Its AO debug path produced a flat image; neither result is shown as AO. Set `LIDRVIZ_TRY_RAYRENDER_AO=true` to retry the separate AO experiment after an upgrade. |
| [`rayvertex` 0.15.0](https://www.rayvertex.com/reference/rasterize_scene.html) | Rasterized height and flat-color views headlessly using one batched low-poly octahedron per return. No direct point primitive was used. Switching on SSAO (radius 1 m, intensity 3) changed the uniform-color image, primarily near overlapping returns. The geometry scales at eight triangles per return, so this is not evidence that the method is practical for very dense clouds. |

For sparse ALS, keep the unshaded `rgl` image as the reference: it preserves the chosen point colors and does not mistake rendering shadows for differences in height. Direct `rayrender` is the stronger next candidate for static sphere lighting; it avoids the `rayshader` surface requirement and per-return R scene construction. The SSAO comparison is useful, but it does not establish equivalence to Eye-Dome Lighting or CloudCompare.

![Boxed rgl orthographic render of a 30-meter Megaplot crop](megaplot-30m.png)

The 30 m boxed example uses all 1,570 available returns. Megaplot contains intensity, classification and return attributes, but no RGB or `treeID`. These are initial rendering results, not scaling benchmarks or conclusions about segmentation, TLS or ULS.
