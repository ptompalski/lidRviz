source("scripts/helpers/visualization_settings.R")
settings <- experiment_settings()
packages <- c("renv", "lidR", "rgl", "lidRviewer", "rayshader", "rayrender", "rayvertex",
              "ggplot2", "png", "chromote", "webshot2")
versions <- vapply(packages, function(p) {
  if (!nzchar(system.file(package = p))) "not installed" else as.character(utils::packageVersion(p))
}, character(1))
lines <- c(R.version.string, capture.output(print(Sys.info()[c("sysname", "release", "machine")])),
           paste("Logical CPUs:", parallel::detectCores()),
           paste("Display:", Sys.getenv("DISPLAY", unset = "(none)")),
           paste("Configured browser:", Sys.getenv("CHROMOTE_CHROME", unset = "(auto-detect)")),
           paste(names(versions), versions, sep = ": "),
           paste("Render threads:", settings$threads), paste("Resolution:", settings$resolution),
           paste("Ray samples:", settings$samples))
writeLines(lines)
writeLines(lines, output_path(settings, "environment", "session.txt"))
