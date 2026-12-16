source("scripts/helpers/visualization_settings.R")
source("scripts/helpers/prepare_points.R")
settings <- experiment_settings()
cloud <- if (settings$is_plot) prepare_las_plot(settings) else prepare_megaplot(settings)
dir.create(settings$data_dir, showWarnings = FALSE, recursive = TRUE)
saveRDS(cloud, point_file(settings))
message(cloud$metadata$n_points, " of ", cloud$metadata$available, " returns saved to ",
        point_file(settings))
