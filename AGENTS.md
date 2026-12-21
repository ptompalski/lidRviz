# lidRviz contributor guide

## Project context

`lidRviz` is an R package for creating reproducible, publication-quality figures from forestry LiDAR point clouds. The current scope is static, plot-scale rendering without an interactive viewer. `plot_lidar(data, ...)` accepts a `lidR` LAS object or a data frame with finite `X`, `Y`, and `Z` columns in metres. `Z` must already be height above ground. View thinning can reduce dense panels at render time without modifying the input. The function returns a `grid` grob that can be drawn directly or exported at native resolution with `save_lidar_png()`.

Point style (including colour guides), camera, axes, render options (including Eye-Dome Lighting), facets, and spatial frames have reusable settings. Facets are for comparing subsets of one input: they share the spatial frame, camera, and colour scale. Compose separate grobs when panels need different colour attributes or scales. The current 3D renderer is independent of ggplot2.

## Repository map

- `R/plot_lidar.R` is the public entry point and coordinates rendering; `R/plot_components.R` defines reusable settings.
- `R/cloud_geometry.R`, `R/plot_perspective.R`, and `R/plot_axes.R` handle projection and the metre frame. `R/point_disks.R` rasterizes points with `rayvertex`; `R/depth_shading.R` applies Eye-Dome Lighting to the point layer, not to the axes or background.
- `R/point_colors.R`, `R/color_guide.R`, and `R/cloud_layout.R` handle colour mapping, matching guides, panel layout, and PNG export with `ragg`.
- `tests/testthat/` holds regression tests. `README.md` shows the supported API. `scripts/` and `docs/` record renderer experiments; `instructions.md` is the original exploration brief, not the current package specification.

## Development workflow

From the repository root, use `pkgload::load_all()` (or `devtools::load_all()` if you already use devtools) to work against the checkout. Use `library(lidRviz)` in a fresh R session to verify an installed build.

```r
pkgload::load_all()        # load or reload the checkout
roxygen2::roxygenise()     # regenerate man/*.Rd and NAMESPACE from source
options(rgl.useNULL = TRUE)
testthat::test_local()     # run the package tests without a display
```

- Write public function help in roxygen2 comments beside the implementation; do not edit generated help or exports by hand.
- Preserve the approved default look unless changing it intentionally: original Viridis for height, fixed 5 px point diameter at native export size, Eye-Dome Lighting strength 18, and mild perspective (azimuth 151, elevation 31, field of view about 14.25, all in degrees). Use small synthetic point clouds in tests rather than local LAS files.
- `pak` is optional for installing dependencies into a fresh R library. Use `renv::restore()` to reproduce the checkout's experimental environment.
- For a local checkout, build the source tarball with `R CMD build /path/to/lidRviz` from outside the repository, then use `R CMD INSTALL` or `R CMD check` on that tarball. Do not install directly from the checkout: `.Rbuildignore` excludes local `data/`, `output/`, the experimental environment, and repository-only documentation from the tarball. See `README.md` for installing from GitHub.

## Pre-release checklist

- Regenerate public documentation and exports, then run `testthat::test_local()`.
- Update `NEWS.md` with user-facing changes and set the release version in `DESCRIPTION`.
- Build the source tarball with `R CMD build` and run `R CMD check --no-manual` on that tarball.
- Install the tarball, load it in a fresh R session, and inspect an exported PNG from a representative plot to catch visual regressions.

Coverage, URL, and spelling checks are optional.

## AI work journal

This project uses an Obsidian-based work journal to preserve useful context from AI-assisted work.

### Log location

All AI work logs for this project are stored inside the project repository in:

```text
AI_logs/
```

Create the directory if it does not already exist.

Use one Markdown file for each substantive working session. Name files using:

```text
YYYY-MM-DD-short-description.md
```

For example:

```text
AI_logs/2026-09-21-local-calibration.md
AI_logs/2026-09-22-validation-analysis.md
```

If more than one unrelated substantive session occurs on the same day, add a short distinguishing description. Avoid creating multiple files for small tasks that are part of the same continuous session.

The AI log is part of the project's working documentation and should remain understandable independently of the original AI conversation.

## General principle

Keep a concise record of substantive work performed with the AI assistant. The journal is intended to capture information that will be useful later, especially:

* what was being worked on;
* what was changed or implemented;
* important technical or scientific decisions;
* important results or conclusions;
* files that were substantially modified;
* unresolved questions and next steps.

Do **not** attempt to record every command, debugging step, or conversational exchange.

### What counts as substantive work

Create or update the work log when one or more of the following occurs:

* code, analysis, documentation, or manuscript text is substantially changed;
* an implementation or analysis approach is selected or changed;
* an important bug is identified or resolved;
* a meaningful result is produced or interpreted;
* a decision is made that is likely to matter in a future session;
* several related files are modified as part of a task;
* a substantial investigation, literature search, or technical discussion is completed.

Routine actions such as formatting, small typo fixes, package installation, file inspection, or unsuccessful exploratory commands generally do not need to be logged unless they affect an important decision.

## Log content

Each log file should begin with YAML metadata:

```yaml
---
type: ai-work-log
date: YYYY-MM-DD
project: PROJECT_NAME
source: codex (or claude, with version)
summary: "One sentence describing the work accomplished."
---
```

Set `source` to the assistant used for the session, for example:

* `codex`
* `posit-assistant`
* `chatgpt`

The `summary` must be a concise sentence that can also be displayed in the project's Obsidian Daily Note.

Use the following structure for the body:

```markdown
# Short descriptive title

## Objective

Briefly describe what we were trying to accomplish.

## Work completed

- Summarize substantive work performed.
- Focus on outcomes rather than individual commands.
- Mention important implementation details where useful.

## Decisions

- Record decisions that should persist into future work.
- Include important methodological or design choices.

Omit this section if no meaningful decisions were made.

## Files changed

- `path/to/file`
- `path/to/another/file`

Include only files that were substantively changed.

## Results

Record important numerical results, validation outcomes, findings, or conclusions.

Omit this section when there are no meaningful results to record.

## Open items

- Record unresolved questions.
- Record important follow-up tasks.
- Record known limitations that should be revisited.

Omit this section if there are no open items.
```

## Logging behaviour

When a substantive task reaches a natural stopping point:

1. Review the work completed during the current session.
2. Determine whether an existing log in `AI_logs/` represents the current working session.
3. If so, update that log.
4. Otherwise, create a new log using the naming convention above.
5. Update the YAML `summary` so it accurately describes the work completed so far.
6. Keep the log concise and focused on information useful in a future work session.

Do not create a separate journal entry for every small request within the same continuous work session. Prefer one evolving entry describing the meaningful work completed during that session.

The user can explicitly request logging using phrases such as:

* `log this`
* `update the work log`
* `write the session log`

When explicitly requested, update the log even if the work would normally fall below the threshold for automatic logging.

## Writing style

Logs should be:

* concise;
* factual;
* useful several months later;
* understandable without rereading the complete AI conversation;
* specific about decisions and results;
* written in Markdown.

Prefer:

`Changed local calibration to estimate a segment-specific pixel effect while retaining the age-dependent shape of the assigned RSYC.`

rather than:

`We discussed different approaches and eventually decided to make some changes to calibration.`

## Information that must not be logged

Never place the following in the work journal:

* passwords;
* authentication tokens;
* API keys;
* private credentials;
* environment secrets;
* confidential information unrelated to the scientific or technical work being documented.

Do not copy large blocks of source code or entire AI conversations into the journal unless the user explicitly requests this.

## Relationship to git

The work journal complements git history; it does not duplicate it.

Git records **what changed** in the repository.

The AI journal should emphasize **why it changed, what was decided, what was learned, and what remains to be done**.
