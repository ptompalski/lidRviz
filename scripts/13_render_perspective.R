source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
source("scripts/helpers/plot_axes.R")
source("R/plot_perspective.R")
source("scripts/helpers/perspective.R")

settings <- plot_perspective_settings()
cloud <- load_cloud(settings)
frame <- plot_perspective_frame(settings)
n <- settings$resolution
legend_height <- round(n / 12)

points <- render_points(cloud, settings)
colors <- height_colors(cloud$las@data$Z, settings)

render_frame <- function(file, camera) {
  project <- function(x) frame$project(x, camera)
  xy <- project(points)
  depth <- camera$depth(points)
  order <- order(depth, decreasing = TRUE)
  ragg::agg_png(file, width = n, height = n + legend_height, res = 100 * n / 720,
                background = "white")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(
    2, 1, heights = grid::unit(c(n, legend_height), "null")
  )))
  grid::pushViewport(grid::viewport(layout.pos.row = 1))
  draw_plot_panes(settings, project)
  # Camera-facing disks have constant radius in meters, projected at their own depth.
  grid::grid.circle(xy[order, 1], xy[order, 2], r = frame$radius * frame$focal / depth[order],
                    gp = grid::gpar(col = NA, fill = colors[order]))
  draw_plot_axes(settings, project, height_title_gap = 0.09)
  grid::popViewport()
  grid::pushViewport(grid::viewport(layout.pos.row = 2))
  draw_height_legend(settings)
  grid::popViewport(2)
}

save_animation <- function() {
  scratch <- withr::local_tempdir()
  frames <- file.path(scratch, sprintf("frame-%02d.png", seq_along(frame$cameras)))
  for (i in seq_along(frames)) {
    render_frame(frames[i], frame$cameras[[i]])
  }
  middle <- (length(frames) + 1L) %/% 2L
  still <- output_path(settings, "perspective", "center.png")
  if (!file.copy(frames[middle], still, overwrite = TRUE)) stop("Could not save ", still)

  images <- vapply(frames, base64enc::base64encode, character(1))
  title <- htmltools::htmlEscape(settings$plot_id)
  file <- output_path(settings, "perspective", "motion.html")
  writeLines(c(
    '<!doctype html><html lang="en"><head><meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1">',
    sprintf("<title>%s | Perspective motion</title>", title),
    '<style>body{margin:1rem auto;padding:0 1rem;max-width:760px;font:16px system-ui;color:#253037}',
    'h1{font-size:1.35rem;margin:0 0 .45rem}p{margin:.5rem 0}',
    '.controls{display:flex;align-items:center;gap:.7rem;flex-wrap:wrap;margin:.6rem 0}',
    'button,input{font:inherit}input{flex:1;min-width:100px}img{display:block;width:100%;height:auto}</style>',
    '</head><body>',
    sprintf("<h1>%s &middot; Perspective motion</h1>", title),
    "<p>Play or scrub the sideways camera move. Near returns move faster than far ones.</p>",
    '<div class="controls"><button type="button" id="toggle">Play</button>',
    '<label for="position">Camera position</label>',
    sprintf('<input id="position" type="range" min="0" max="%d" value="%d">', length(frames) - 1L, middle - 1L),
    '<output id="count" for="position" aria-live="off"></output></div>',
    sprintf('<img id="frame" width="%d" height="%d" alt="Perspective view of %s with axes in meters and a height color legend.">',
            n, n + legend_height, title),
    '<noscript>This player requires JavaScript. Open center.png for a still.</noscript>',
    '<script>const frames = [',
    paste(sprintf('"data:image/png;base64,%s"', images), collapse = ",\n"),
    r"(];
const image = document.getElementById("frame");
const slider = document.getElementById("position");
const button = document.getElementById("toggle");
const counter = document.getElementById("count");
let index = Number(slider.value), direction = 1, timer = null;
function show() {
  image.src = frames[index];
  slider.value = index;
  counter.value = `${index + 1} / ${frames.length}`;
}
function pause() {
  clearInterval(timer);
  timer = null;
  button.textContent = "Play";
}
slider.addEventListener("input", () => {
  pause();
  index = Number(slider.value);
  show();
});
button.addEventListener("click", () => {
  if (timer !== null) return pause();
  button.textContent = "Pause";
  timer = setInterval(() => {
    if (index === 0) direction = 1;
    if (index === frames.length - 1) direction = -1;
    index += direction;
    show();
  }, 80);
});
show();
</script></body></html>)"
  ), file, useBytes = TRUE)
  message("Saved ", file, " and ", still)
}

save_animation()
