# =============================================================================
# paper_figs.R — Figures and tables for the paper
# =============================================================================
#
# Builds every figure and table from saved model results. Run it after the
# model pipeline (01_main.R) has been run four times, so that results exist for
# both outcomes and both model types:
#
#   kde_dir                    fit_geo_groups   h_filter
#   ...kde_vr_2026-06-04_01-33      TRUE          NULL   (all bandwidths; Fig. 5)
#   ...kde_crimes_2026-07-01        TRUE          NULL
#   ...kde_vr_2026-06-04_01-33      FALSE         300
#   ...kde_crimes_2026-07-01        FALSE         300
#
# The run folders used are set under "Model run folders" below. Outputs are
# written to figs/paper_figs/:
# 6 PNG figures and 2 Word tables. Run time is about 20 seconds.
#
# NOTE: this package ships a SYNTHETIC CVI map (the real boundaries cannot be
# shared), so the figures and tables reproduce the paper's layout and methods
# but not its estimates.
# =============================================================================

# Use this project's own package folder (r_library/); see install_packages.R
lib <- file.path(getwd(), "r_library")
dir.create(lib, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

library(tidyverse)
library(glue)
library(flextable)
library(officer)
library(sf)
library(ggspatial)
library(ggtext)
library(patchwork)
library(ggpattern)
library(lubridate)
library(augsynth)  

# Custom helper functions used below (build_trend_plot(), build_att_heat_map(),
# build_forest_plot(), build_demo_flextable(), format_demo_table(),
# plot_att_level(), add_event_lines()) live here. The predict()-based helpers
# and the covariate balance helper are defined in this script, under
# "Model-derived quantities" below.
source("02_functions.R")

# Folder all figures and tables are saved to
figs_path <- "figs/paper_figs"
dir.create(figs_path, recursive = TRUE, showWarnings = FALSE)

# Start date for the analysis; used to convert "months since start" into
# actual calendar dates throughout the script
analysis_start_date <- "2010-01-01"

# Multiplier applied to model outputs for display. The 08_* scripts fit the
# models on the rescaled outcome (density * 1e6 / population * 1e10), so no
# further rescaling is needed. check_display_scale() stops the script if the
# model outputs aren't on the expected scale.
display_scale <- 1

# Model run folders ------------------------------------------------------------
# Each 08_* run writes a timestamped folder to results/model_results/:
#   model_output_<dataset>_<YYYY-MM-DD_HH-MM>_geo_group   (geo-group models)
#   model_output_<dataset>_<YYYY-MM-DD_HH-MM>             (time-cohort models)
# These are the four runs the figures and tables are built from. After
# re-running 01_main.R, change these folder names to the new runs.

# Time-cohort model directories. Most figures use the geo-group data below,
# but we still need the time-cohort models for the KDE trend plot and the
# cohort-level ATT time series plots
vr_time_cohort_dir_path <- "results/model_results/model_output_vr_2026-12-21_11-15"
crimes_time_cohort_dir_path <- "results/model_results/model_output_crimes_2026-12-21_12-13"

# Named list of dir paths -> dataset label, so we can iterate over both datasets
time_cohort_dir_paths <- c(
  "Homicides and NFS" = vr_time_cohort_dir_path,
  "Violent Crimes" = crimes_time_cohort_dir_path
)

# Geo-group model directories for each dataset. These contain our main results
vr_geo_group_dir_path <- "results/model_results/model_output_vr_2026-12-21_11-46_geo_group"
crimes_geo_group_dir_path <- "results/model_results/model_output_crimes_2026-12-21_12-31_geo_group"

# Named list of dir paths -> dataset label, so we can iterate over both datasets
geo_group_dir_paths <- c(
  "Homicides and NFS" = vr_geo_group_dir_path,
  "Violent Crimes" = crimes_geo_group_dir_path
)

message("Using model runs:\n  ", paste(c(time_cohort_dir_paths, geo_group_dir_paths), collapse = "\n  "))

# Model-derived quantities -----------------------------------------------------
# Treated means, synthetic control and ATT are taken straight from each saved
# multisynth model with augsynth's predict(), the same function summary()
# uses for its estimates (see augsynth:::predict.multisynth). Every number in
# the figures and tables is therefore averaged exactly the way the package
# averages the ATT:
#   - at each month since start: a hex-weighted average over the cohorts
#     observed in that month
#   - for the post-period (the Time = NA rows): each cohort's mean over its
#     own post-period months, then a hex-weighted average across cohorts

# Hex-weighted average across cohorts for each row of a (months x cohorts)
# matrix, using only the cohorts with a value in that row. This is the rule
# predict() uses to build its "Average" column.
weighted_cohort_average <- function(mat, n_hexes) {
  apply(mat, 1, function(row) {
    keep <- !is.na(row)
    if (!any(keep)) return(NA_real_)
    sum(n_hexes[keep] * row[keep]) / sum(n_hexes[keep])
  })
}

# Stop if display_scale doesn't match how the model was fit. Outcomes from
# runs fit before rescaling are ~1e-10 (need display_scale = 1e10); rescaled
# runs are roughly 1-100 (need display_scale = 1). Either mismatch puts the
# displayed values ~10 orders of magnitude outside the expected range.
check_display_scale <- function(model_obj, scale = display_scale) {
  typical <- median(abs(model_obj$data$X), na.rm = TRUE) * scale
  if (!is.finite(typical) || typical < 1e-3 || typical > 1e5) {
    stop("display_scale (", scale, ") doesn't match these model outputs ",
         "(typical displayed value ", signif(typical, 3), "). Use 1e10 for runs ",
         "fit before the outcome was rescaled and 1 for rescaled runs.")
  }
  invisible(TRUE)
}

# One tidy table per model: for each cohort and for "Average", at every month
# since start (Time), the observed treated mean, the synthetic control, the
# ATT and the unweighted control-pool mean, plus the number of treated hexes.
# The Time = NA row holds each column's post-period average, the same
# convention summary()$att uses, so the two join on Time and Level.
build_model_trajectories <- function(model_obj, scale = display_scale) {
  
  check_display_scale(model_obj, scale)
  
  tau <- predict(model_obj, att = TRUE)   # ATT; column 1 = Average, then each cohort
  y0  <- predict(model_obj, att = FALSE)  # synthetic control, same layout
  
  grps       <- model_obj$grps                            # pre-period months per cohort
  n_hexes    <- sapply(grps, function(g) sum(model_obj$data$trt == g))
  d          <- ncol(model_obj$data$X)                    # pre-period months in the model
  n_rows     <- nrow(tau)                                 # months since start + post-average row
  month_rows <- seq_len(n_rows - 1)
  levels     <- c("Average", as.character(model_obj$data$time[grps + 1]))
  times      <- c(month_rows - d - 1, NA)                 # same Time labels as summary()
  
  # Unweighted control pool: mean of the never-treated hexes in each calendar
  # month, placed on each cohort's months-since-start axis over the same
  # months predict() reports for that cohort
  outcomes <- cbind(model_obj$data$X, model_obj$data$y)   # hexes x calendar months
  control_by_month <- colMeans(outcomes[!is.finite(model_obj$data$trt), , drop = FALSE],
                               na.rm = TRUE)
  
  control <- vapply(seq_along(grps), function(j) {
    cal  <- grps[j] + 1 + times[month_rows]               # calendar month of each row
    vals <- rep(NA_real_, n_rows - 1)
    ok   <- !is.na(tau[month_rows, j + 1]) & cal >= 1 & cal <= length(control_by_month)
    vals[ok] <- control_by_month[cal[ok]]
    c(vals, mean(vals[times[month_rows] >= 0], na.rm = TRUE))   # last row: post-period mean
  }, numeric(n_rows))
  control <- cbind(weighted_cohort_average(control, n_hexes), control)
  
  tibble(
    Level       = rep(levels, each = n_rows),
    Time        = rep(times, times = length(levels)),
    att         = as.vector(tau) * scale,
    treated     = as.vector(tau + y0) * scale,
    synthetic   = as.vector(y0) * scale,
    control_raw = as.vector(control) * scale,
    n_hexes     = rep(c(sum(n_hexes), n_hexes), each = n_rows)
  )
}

# Post-period (Time = NA) treated and synthetic means: the percent-change
# inputs. Keeps whatever identifying columns the trajectories carry
# (dataset, geo_group, h).
post_period_means <- function(trajectories) {
  trajectories %>%
    filter(is.na(Time)) %>%
    select(-Time, -att, -control_raw, -n_hexes) %>%
    rename(treated_post = treated, synthetic_post = synthetic)
}

# Percent change = post-period average ATT / post-period average synthetic
# control. Both come from predict(), so they are averaged the same way. The CI
# bounds use the same formula with each bound plugged in for the ATT,
# pct(a) = a / (treated - a). That increases with a, so the ATT's bounds map
# directly onto percent-change bounds (holding the observed treated mean fixed,
# as the bootstrap does).
add_pct_change <- function(df) {
  df %>%
    mutate(
      pct_change = 100 * Estimate / synthetic_post,
      pct_lower  = 100 * lower_bound / (treated_post - lower_bound),
      pct_upper  = 100 * upper_bound / (treated_post - upper_bound)
    )
}

# "Pre-Period Mean KDE" balance-table row: averages of the pooled ("Average")
# treated, synthetic and control-pool series over the months before start.
# ... = grouping columns (e.g. geo_group, dataset)
summarize_pre_period <- function(trajectories, ...) {
  trajectories %>%
    filter(Level == "Average", Time < 0) %>%
    group_by(...) %>%
    summarize(
      Treated                        = mean(treated, na.rm = TRUE),
      `Synthetic Control (Weighted)` = mean(synthetic, na.rm = TRUE),
      `Control Pool (Unweighted)`    = mean(control_raw, na.rm = TRUE),
      .groups = "drop"
    ) %>%
    mutate(Covariate = "Pre-Period Mean KDE", .before = Treated) %>%
    mutate(across(where(is.numeric), ~ round(.x, 1)))
}

# Covariate balance for one model, computed directly from the synthetic-
# control weights (not from augsynth's stored imbalance, which is defined as
# treated minus synthetic):
#   tx1     Treated: mean of the treated hexes
#   tx0_aug Synthetic Control (Weighted): each cohort's donor-weighted mean,
#           then hex-weighted across cohorts (the same averaging as the ATT)
#   tx0_raw Control Pool (Unweighted): plain mean of the never-treated hexes
# Values are percentages; column names are what format_demo_table() expects.
build_covariate_balance <- function(model_obj) {
  Z   <- model_obj$data$Z                         # hexes x covariates (proportions)
  trt <- model_obj$data$trt                       # Inf = never treated
  w   <- model_obj$weights                        # hexes x cohorts; each column sums to 1
  n1  <- sapply(model_obj$grps, function(g) sum(trt == g))   # hexes per cohort
  
  treated   <- colMeans(Z[is.finite(trt), , drop = FALSE], na.rm = TRUE)
  synthetic <- colSums(n1 * (t(w) %*% Z)) / sum(n1)
  pool      <- colMeans(Z[!is.finite(trt), , drop = FALSE], na.rm = TRUE)
  
  tibble(
    covariate = colnames(Z),
    tx1       = 100 * treated,
    tx0_aug   = 100 * synthetic,
    tx0_raw   = 100 * pool
  )
}

# Covariate balance rows (build_covariate_balance()) plus the pre-period KDE
# row, for one dataset
build_balance_table <- function(demo_df, pre_density_df, dataset_label) {
  demo_df %>%
    filter(dataset == dataset_label) %>%
    select(-dataset) %>%
    format_demo_table() %>%
    bind_rows(
      pre_density_df %>%
        filter(dataset == dataset_label) %>%
        select(-dataset)
    )
}

# Build ATT df -----------------------------------------------------------------
# This section builds three datasets from the geo-group model outputs:
#   (1) geo_group_att_sf: ATT estimates and bootstrap bounds for each time
#       point, geo-group and cohort (plus each group's pooled "Average"), with
#       h/lambda/group specs parsed from the summary RDS file names, joined to
#       the geo-group boundaries;
#   (2) geo_group_demo_df: a covariate balance table (treated vs. raw and
#       synthetic-weighted control means) for each geo-group;
#   (3) geo_group_trajectories: treated mean, synthetic control, ATT and
#       unweighted control-pool mean by month since start, from predict()
#       (see build_model_trajectories() above). Used for the percent changes
#       and the pre-period balance rows. Computed for h = 300, lambda = 80.
#
# All three come from the same map2() loop, so each model object is read once.
# Each iteration returns a list, unpacked into top-level objects below.

geo_group_results <- map2(geo_group_dir_paths, names(geo_group_dir_paths), ~{
  
  dir_path <- .x
  dataset_label <- .y
  
  # Get every .rds file for this dataset's geo-group directory
  rds_files <- list.files(path = dir_path, pattern = "\\.rds$", full.names = TRUE)
  
  # Match on file names only (basename()), since dir_path itself contains
  # words like "model" that would otherwise cause false matches
  rds_summary_files <- rds_files[str_detect(basename(rds_files), "^summary")]
  
  # Restrict to model objects for our primary spec: h = 300, lambda = 80
  rds_model_files <- rds_files[
    str_detect(basename(rds_files), "^model") &
      str_detect(basename(rds_files), "h_300") &
      str_detect(basename(rds_files), "lambda_80")
  ]
  
  # Read all summary RDS files into a named list, keyed by file name
  rds_summary_list <- lapply(rds_summary_files, readRDS)
  names(rds_summary_list) <- tools::file_path_sans_ext(basename(rds_summary_files))
  
  # Read all model RDS files into a named list, keyed by geo-group letter
  rds_model_list <- lapply(rds_model_files, readRDS)
  names(rds_model_list) <- str_extract(basename(rds_model_files), "(?<=Group_)[A-Z]+") %>%
    {glue("Group {.}")}
  
  # Read in the geo-group boundaries and dissolve each group's hexes into
  # a single polygon per group
  geo_group_sf_raw <- read_sf(glue("{dir_path}/geo_group.geojson"))
  
  geo_group_sf <- geo_group_sf_raw %>%
    group_by(geo_group) %>%
    summarize(geometry = st_union(geometry), .groups = "drop")
  
  # Stack every summary's $att data frame into one, parsing h/lambda/geo_group
  # from the file name and rescaling estimates for readability
  att_df <- map2_dfr(rds_summary_list, names(rds_summary_list),
                     ~.x$att %>%
                       mutate(param_spec = .y)
  ) %>%
    mutate(
      h = str_extract(param_spec, "(?<=h_)\\d+") %>% as.numeric(),
      lambda = str_extract(param_spec, "(?<=lambda_)\\d+") %>% as.numeric(),
      geo_group = str_extract(param_spec, "(?<=Group_)[A-Z]+"),
      geo_group = glue("Group {geo_group}")
    ) %>%
    mutate(
      # Rescale the estimates for display (see display_scale above)
      Estimate = Estimate * display_scale,
      lower_bound = lower_bound * display_scale,
      upper_bound = upper_bound * display_scale,
      
      # Order geo-groups alphabetically (A at top, D at bottom on plots)
      geo_group = factor(geo_group, levels = rev(sort(unique(geo_group)))),
      
      # Flag statistically significant effects (CI doesn't cross zero)
      sig_effect = ifelse(sign(lower_bound) == sign(upper_bound), TRUE, FALSE),
      
      dataset = dataset_label
    )
  
  # Treated / synthetic / ATT / control-pool trajectories for each
  # geo-group's h = 300 model
  geo_group_trajectories <- map2_dfr(rds_model_list, names(rds_model_list), ~{
    build_model_trajectories(.x) %>%
      mutate(geo_group = as.character(.y))
  }) %>%
    mutate(dataset = dataset_label, h = 300)
  
  # Attach the geo-group geometries to the ATT estimates
  geo_group_att_sf_piece <- left_join(geo_group_sf, att_df, by = "geo_group")
  
  # Build a covariate balance table for each geo-group's model object
  geo_group_demo_df <- map2_dfr(rds_model_list, names(rds_model_list), ~{
    build_covariate_balance(.x) %>%
      mutate(geo_group = as.character(.y))
  }) %>%
    mutate(dataset = dataset_label)
  
  list(sf = geo_group_att_sf_piece, demo = geo_group_demo_df, traj = geo_group_trajectories)
  
})


# Unpack the three pieces from the combined results
geo_group_att_sf <- map_dfr(geo_group_results, "sf")
geo_group_demo_df <- map_dfr(geo_group_results, "demo")
geo_group_trajectories <- map_dfr(geo_group_results, "traj")

# Read spatial data ------------------------------------------------------------

# Chicago outline, used as the outer boundary line on every map (the union of
# the 2010 census block groups)
chi_boundary <- read_sf("data/census_block_group.geojson") %>%
  st_transform(4326) %>%
  st_union() %>%
  st_as_sf()

# Hex geo-group map (figure 1) --------------------------------------------------
# This section creates a hex map with geo-groups colored and labeled. The H&NFS
# and violent crime models share the same geo-group hexes, so we only need to
# read the hex geometry once (from the VR directory).

geo_group_hex_sf <- read_sf(glue("{vr_geo_group_dir_path}/geo_group_hex.geojson")) %>%
  mutate(geo_group = replace_na(geo_group, "Control Pool"))

# Manual extra label positions for the disjointed Control Pool areas.
# Since the control pool splits into multiple unconnected clusters, a single
# auto-placed label isn't enough — these coordinates were picked by eye for
# the paper's map, roughly centered on each disjoint chunk
control_pool_extra_labels <- tibble(
  geo_group = c("Control Pool", "Control Pool"),
  lon = c(-87.64, -87.77),
  lat = c(41.92, 41.792)
) %>%
  st_as_sf(coords = c("lon", "lat"), crs = st_crs(geo_group_hex_sf))

# Auto-generated labels for every group except Control Pool
geo_group_labels_sf <- geo_group_hex_sf %>%
  filter(geo_group != "Control Pool") %>%
  group_by(geo_group) %>%
  summarize(geometry = st_union(geometry), .groups = "drop")

# Combine auto labels + manual Control Pool labels
all_labels_sf <- bind_rows(
  geo_group_labels_sf,
  control_pool_extra_labels
)

# Fill colors for each geo-group, shared by both hex map versions
geo_group_palette <- c(
  "Group A" = "#684C96",  # grape (dark)
  "Group B" = "#48C09B",  # teal-green (light)
  "Group C" = "#5D6FA5",  # blue-purple (dark)
  "Group D" = "#DABD44",  # yellow (light)
  "Control Pool" = "grey100"
)

# Hex map WITHOUT group labels (cleaner alternate version, e.g. for slides)
hex_map_alternate <- ggplot() +
  geom_sf(data = chi_boundary) +
  geom_sf(data = geo_group_hex_sf, aes(fill = geo_group)) +
  annotation_scale(
    location = "bl", width_hint = 0.3,
    unit_category = "metric", style = "ticks"
  ) +
  annotation_north_arrow(
    location = "tr", which_north = "true",
    style = north_arrow_fancy_orienteering()
  ) +
  hype_theme_light() +
  hype_theme_map() +
  scale_fill_manual(values = geo_group_palette, name = "Geo-Group") +
  labs(title = "Treatment Areas", x = "", y = "") +
  theme(
    legend.position = "none",
    text = element_text(family = "Times New Roman"),
    legend.text = element_text(family = "Times New Roman"),
    plot.title = element_text(family = "Times New Roman", face = "bold", size = 18),
    plot.subtitle = element_text(family = "Times New Roman")
  )

# Hex map WITH group labels (main version for the paper): the same map with
# the labels layered on top
hex_map <- hex_map_alternate +
  geom_label(
    data = all_labels_sf,
    aes(label = geo_group, geometry = geometry),
    stat = "sf_coordinates",
    size = 1.5,
    color = "black",
    fill = "white",
    fontface = "bold",
    family = "Times New Roman"
  )

ggsave(glue("{figs_path}/hex_map.png"), hex_map)
ggsave(glue("{figs_path}/hex_map_alternate.png"), hex_map_alternate)

# Trend plots (figure 2) ---------------------------------------------------------
# This section plots the raw KDE trend of the control pool vs. treatment group,
# for both datasets combined, faceted by dataset (built as two separate plots
# stacked with patchwork so we can use labs(tag = ...) for panel labels — see
# build_trend_plot() in 02_functions.R).

# Read in the main time-cohort model object for each dataset
# (h = 300, lambda = 80 — our primary spatial/temporal bandwidth spec)
time_cohort_models <- map(time_cohort_dir_paths, ~{
  readRDS(file.path(.x, "model_kde_h_300_lambda_80_hex_res_9.rds"))
})
names(time_cohort_models) <- names(time_cohort_dir_paths)

# Check the display scale before any figures are built from these models
walk(time_cohort_models, check_display_scale)

# Build the combined trend data: mean density by time, split by whether a
# hex was ever treated ("Treatment") or never treated ("Control Pool")
time_cohort_trend_df <- map2_dfr(time_cohort_models, names(time_cohort_models), ~{
  
  model_obj <- .x
  dataset_label <- str_replace(.y, "and", "&")
  
  model_obj$long_df %>%
    group_by(h3_address) %>%
    mutate(tx = ifelse(any(tx == 1), 1, 0)) %>%
    group_by(tx, time) %>%
    summarize(tx_density = mean(density, na.rm = TRUE), .groups = "drop") %>%
    mutate(
      tx_density = tx_density * display_scale,
      tx_label = factor(tx, levels = c(0, 1), labels = c("Control Pool", "Treatment")),
      dataset = dataset_label,
      # Convert months-since-start into an actual calendar date
      date = ymd(analysis_start_date) + months(time - 1)
    )
  
})

# Reference dates for external events shown as dashed lines on the trend plot
covid_date <- ymd("2020-03-01")
arpa_date <- ymd("2022-01-01")

# Use the same y-axis range on both trend panels? Serious victimizations are
# far rarer than violent crimes, so a shared range can flatten the top panel.
# Off by default; set to TRUE to share.
share_trend_density_scale <- FALSE

# Label overrides applied on top of build_trend_plot() (02_functions.R):
# "Control Pool" shown as "Control", no legend title, renamed axes
trend_plot_labels <- list(
  scale_color_manual(
    values = c("Control Pool" = "#EF553F", "Treatment" = "#4E2A84"),
    labels = c("Control Pool" = "Control", "Treatment" = "Treatment"),
    name = NULL
  ),
  labs(x = "Year", y = "Violence Density")
)

# Build each dataset's trend plot, both with COVID-19 and ARPA labels, tagging
# each with labs(tag = ...) for panel labeling
vics_trend_plot <- build_trend_plot("Homicides & NFS", show_event_labels = TRUE) +
  trend_plot_labels +
  labs(subtitle = "Serious Victimizations", tag = "A")

crimes_trend_plot <- build_trend_plot("Violent Crimes", show_event_labels = TRUE) +
  trend_plot_labels +
  labs(tag = "B")

if (share_trend_density_scale) {
  shared_trend_y <- scale_y_continuous(
    limits = c(0, max(time_cohort_trend_df$tx_density, na.rm = TRUE)),
    labels = scales::label_number(accuracy = 1)
  )
  vics_trend_plot <- vics_trend_plot + shared_trend_y
  crimes_trend_plot <- crimes_trend_plot + shared_trend_y
}

# Stack the two panels, sharing one legend at the bottom.
# NOTE: use `&` (not `+`) here — `+` only themes the outermost plot object,
# while `&` recursively applies the theme to every sub-plot in the composition
time_cohort_trend_plot <- wrap_plots(vics_trend_plot, crimes_trend_plot, ncol = 1, axes = "collect") &
  theme(
    plot.tag = element_text(size = 16, family = "Times New Roman"),
    plot.tag.position = "left"
  )

ggsave(glue("{figs_path}/time_cohort_trend_plot.png"), time_cohort_trend_plot, height = 10, width = 12)

# ATT Time Plots (figure 3) -------------------------------------------------------
# This section builds the 2x2 panel of ATT-over-time plots: average effect
# across all cohorts (top row) and cohort-1-specific effect (bottom row),
# for each dataset (columns).

# Read in the main time-cohort summary object for each dataset
# (h = 300, lambda = 80 — our primary spatial/temporal bandwidth spec)
time_cohort_summaries <- map(time_cohort_dir_paths, ~{
  
  rds_files <- list.files(path = .x, pattern = "\\.rds$", full.names = TRUE)
  
  # Restrict to the summary file for h = 300, lambda = 80
  summary_file <- rds_files[
    str_detect(basename(rds_files), "^summary") &
      str_detect(basename(rds_files), "h_300") &
      str_detect(basename(rds_files), "lambda_80")
  ]
  
  readRDS(summary_file)
  
})
names(time_cohort_summaries) <- names(time_cohort_dir_paths)

# Cohort 1's Level label (its 1-indexed start month), derived from each
# summary rather than hard-coded, so it stays correct when the time
# indexing or cohorts change
first_cohort_level <- function(summ) {
  summ$att %>%
    filter(Level != "Average") %>%
    pull(Level) %>%
    as.character() %>%
    as.numeric() %>%
    min() %>%
    as.character()
}

vr_c1_level <- first_cohort_level(time_cohort_summaries$`Homicides and NFS`)
crimes_c1_level <- first_cohort_level(time_cohort_summaries$`Violent Crimes`)

# Calendar month that cohort 1's event time 0 corresponds to (time 1 = Jan 2010)
crimes_c1_start_date <- ymd(analysis_start_date) + months(as.numeric(crimes_c1_level) - 1)

# Panel title for cohort 1, e.g. "2017 Cohort", from its first treated month
c1_title <- glue("{year(ymd(analysis_start_date) + months(as.numeric(vr_c1_level) - 1))} Cohort")

# Average ATT time series, H&NFS (carries the row's overall title)
vr_avg_plot <- plot_att_level(level = "Average",
                              time_cohort_summaries$`Homicides and NFS`,
                              scale_factor = display_scale,
                              family = "Times New Roman") +
  scale_x_continuous(n.breaks = 12) +
  labs(subtitle = "Serious Victimizations",
       title = "All Cohorts",
       x = "Months Following Intervention",
       tag = "A")

# Average ATT time series, Violent Crimes
crimes_avg_plot <- plot_att_level(level = "Average",
                                  time_cohort_summaries$`Violent Crimes`,
                                  scale_factor = display_scale,
                                  family = "Times New Roman") +
  scale_x_continuous(n.breaks = 12) +
  labs(subtitle = "Violent Crimes",
       title = NULL,
       x = "Months Following Intervention",
       tag = "B")

# Stack the two average-ATT plots
avg_wrap_att_plot <- wrap_plots(vr_avg_plot, crimes_avg_plot, ncol = 1,
                                axes = "collect") &
  theme(plot.tag.position = "left")

# Cohort 1 ATT time series, H&NFS (date x-axis, COVID/ARPA lines, no in-panel labels)
vr_c1_plot <- plot_att_level(
  level = vr_c1_level,
  summary_multi = time_cohort_summaries$`Homicides and NFS`,
  analysis_start_date = analysis_start_date,
  show_covid = TRUE,
  show_arpa = TRUE,
  label_position = "none",
  x_axis = "date",
  date_breaks_by = "24 months",
  date_breaks_start = "2010-01-01",
  date_breaks_end = "2026-03-01",
  scale_factor = display_scale,
  family = "Times New Roman"
) +
  labs(title = c1_title,
       subtitle = "Serious Victimizations",
       x = "Year",
       tag = "C")

# Cohort 1 ATT time series, Violent Crimes — includes a manual "Intervention
# Start" label, since this is the panel where COVID/ARPA labels ARE shown
crimes_c1_plot <- plot_att_level(
  level = crimes_c1_level,
  summary_multi = time_cohort_summaries$`Violent Crimes`,
  analysis_start_date = analysis_start_date,
  show_covid = TRUE,
  show_arpa = TRUE,
  x_axis = "date",
  date_breaks_by = "24 months",
  date_breaks_start = "2010-01-01",
  date_breaks_end = "2026-03-01",
  scale_factor = display_scale,
  family = "Times New Roman",
  text_label_size = 4
) +
  geom_text(
    aes(x = crimes_c1_start_date, y = -Inf, label = "Intervention Start"),
    inherit.aes = FALSE,
    color = "black",
    angle = 90,
    size = 4,
    hjust = -1,
    vjust = -.7,
    family = "Times New Roman"
  ) +
  labs(subtitle = "Violent Crimes",
       title = NULL,
       x = "Year",
       tag = "D")

# Stack the two cohort-1 plots; y-axis moved to the right side since this
# column sits next to the average-ATT column
c1_wrap_att_plot <- wrap_plots(vr_c1_plot, crimes_c1_plot, ncol = 1,
                               axes = "collect") &
  scale_y_continuous(position = "right") &
  theme(plot.tag.position = "right")

# Combine into the final 2x2 grid and apply shared styling to every panel
att_wrapped_plots <- wrap_plots(avg_wrap_att_plot, c1_wrap_att_plot) &
  theme(
    plot.subtitle = ggtext::element_textbox_simple(
      face = "bold",
      color = "black",
      size = 14,
      family = "Times New Roman",
      fill = "grey85",
      padding = margin(4, 4, 4, 4),
      margin = margin(b = 0),
      halign = 0.5,
      width = grid::unit(1, "npc")
    ),
    axis.title.x = element_text(size = 18, family = "Times New Roman"),
    axis.title.y = element_text(size = 18, family = "Times New Roman"),
    axis.text.x = element_text(angle = 45, hjust = 1, family = "Times New Roman"),
    plot.tag = element_text(face = "plain", size = 16, family = "Times New Roman")
  )

ggsave(filename = glue("{figs_path}/att_time.png"), att_wrapped_plots,
       height = 10, width = 14)

# ATT Heat Maps (figure 4) --------------------------------------------------------
# This section builds choropleth heat maps of the average ATT for each
# geo-group, one per dataset, combined side by side with a single shared
# legend (see build_att_heat_map() in 02_functions.R).

# Shared fill limits across both datasets so the two maps' legends collapse
# into one when combined via patchwork
estimate_limits <- geo_group_att_sf %>%
  # Only the pooled average ATT (Time is NA for the average term)
  filter(Level == "Average" & is.na(Time) & h == 300) %>%
  st_drop_geometry() %>%
  summarize(min = min(Estimate, na.rm = TRUE), max = max(Estimate, na.rm = TRUE))

shared_limits <- c(estimate_limits$min, estimate_limits$max)

# Heat map 1: Serious Victimizations (data label "Homicides and NFS")
att_heat_map_vr <- build_att_heat_map(
  geo_group_att_sf = geo_group_att_sf %>%
    filter(Level == "Average" & is.na(Time) & h == 300),
  dataset_label = "Homicides and NFS",
  fill_limits = shared_limits
) + labs(subtitle = "Serious Victimizations", tag = "A")

# Heat map 2: Violent Crimes (with its own north arrow)
att_heat_map_crimes <- build_att_heat_map(
  geo_group_att_sf = geo_group_att_sf %>%
    filter(Level == "Average" & is.na(Time) & h == 300),
  dataset_label = "Violent Crimes",
  fill_limits = shared_limits
) + labs(tag = "B")

# Combine side by side, sharing one legend
att_heat_map_combined <- wrap_plots(att_heat_map_vr, att_heat_map_crimes, ncol = 2) +
  plot_layout(guides = "collect") &
  theme(plot.tag.position = "bottomleft")


ggsave(filename = glue("{figs_path}/att_maps.png"),
       plot = att_heat_map_combined, width = 10, height = 6, dpi = 800)

# Forest plots (figure 5) ----------------------------------------------------------
# This section creates forest plots for the spatial-bandwidth sensitivity
# test, for each geo-group, across both datasets (see build_forest_plot()
# in 02_functions.R). Shows every bandwidth found in the geo-group runs, so
# those runs should use h_filter <- NULL.

# Drop geometry since we don't need spatial info for this plot
att_df_forrest <- geo_group_att_sf %>%
  # Keep only rows where Time is NA (average effects) and Level == "Average"
  # (average across cohorts)
  filter(is.na(Time) & Level == "Average") %>%
  st_drop_geometry()

# Forest plot 1: Serious Victimizations, bandwidth labels on top, panel tag
# centered above the plot
forest_plot_vr <- build_forest_plot(att_df_forrest = att_df_forrest, "Homicides and NFS", label_position = "top") +
  labs(subtitle = "Serious Victimizations",
       x = "Meters",
       tag = "A") +
  theme(plot.tag.position = "top")

# Forest plot 2: Violent Crimes, bandwidth labels on bottom (since this
# panel sits below the first, avoiding label collision in the middle)
forest_plot_crimes <- build_forest_plot(att_df_forrest = att_df_forrest, "Violent Crimes", label_position = "bottom") +
  labs(x = "Meters",
       tag = "B") +
  theme(plot.tag.position = "bottom")

# Stack the two plots
forest_plot_combined <- wrap_plots(forest_plot_vr, forest_plot_crimes, ncol = 1) +
  plot_layout(axes = "collect")

ggsave(filename = glue("{figs_path}/stacked_geo_group_forrest.png"), plot = forest_plot_combined, width = 14, height = 8)

# ATT Table (table 1) -----------------------------------------------------------
# The geo-group average ATT and percent change table for the main manuscript.
# All other ATT/demo/sub-cohort tables are supplemental (see "Tables and Figs
# (Supplemental)" below).

# Small helper so every heading in this doc renders in Times New Roman,
# since officer's named paragraph styles (e.g. "heading 1") pull their
# font from the underlying Word template, not from any argument we can
# pass to body_add_par()
heading <- function(text, level = 1) {
  size <- if (level == 1) 16 else 13
  fpar(ftext(text, fp_text(font.family = "Times New Roman", bold = TRUE, font.size = size)))
}

# Post-period treated and synthetic means from predict(): the percent-change
# inputs (see add_pct_change() under "Model-derived quantities")
geo_group_post_means <- post_period_means(geo_group_trajectories)

# Full ATT summary table with percent changes attached
att_summary_geo_group_table <- att_df_forrest %>%
  filter(is.na(Time) & h == 300) %>%
  select(-Time) %>%
  left_join(geo_group_post_means, by = c("dataset", "geo_group", "Level", "h")) %>%
  add_pct_change() %>%
  select(dataset, geo_group, Level, Estimate, lower_bound, upper_bound,
         sig_effect, pct_change, pct_lower, pct_upper)

# Subset to just the average effects, formatted for the paper: one column
# per dataset for ATT and one for percent change, pivoted wide
att_export_geo_group_table <- att_summary_geo_group_table %>%
  filter(Level == "Average") %>%
  mutate(
    ATT = glue("{round(Estimate, 2)} ({round(lower_bound, 2)}, {round(upper_bound, 2)})"),
    `Percent Change` = glue("{round(pct_change, 1)}% ({round(pct_lower, 1)}%, {round(pct_upper, 1)}%)")
  ) %>%
  select(dataset, geo_group, ATT, `Percent Change`) %>%
  pivot_wider(
    names_from = dataset,
    values_from = c(ATT, `Percent Change`),
    names_glue = "{dataset}_{.value}"
  ) %>%
  rename(
    "Geo-Group" = geo_group,
    "Homicides & NFS: ATT" = `Homicides and NFS_ATT`,
    "Homicides & NFS: % Change" = `Homicides and NFS_Percent Change`,
    "Violent Crimes: ATT" = `Violent Crimes_ATT`,
    "Violent Crimes: % Change" = `Violent Crimes_Percent Change`
  ) %>%
  select(
    `Geo-Group`,
    `Homicides & NFS: ATT`, `Homicides & NFS: % Change`,
    `Violent Crimes: ATT`, `Violent Crimes: % Change`
  )

geo_group_att_ft <- build_demo_flextable(att_export_geo_group_table,
                                         total_width = 7.5)

## Save main ATT table to Word -----

doc_main <- read_docx() %>%
  body_add_fpar(heading("Geo-Group ATT and Percent Change", 1)) %>%
  body_add_flextable(geo_group_att_ft)

print(doc_main, target = glue("{figs_path}/att_table_main.docx"))

# Tables and Figs (Supplemental) ---------------------------------------------
# Everything in this section is supplemental — sub-cohort breakdowns,
# demographic balance tables, and pre-period density detail.

## Supplemental Tables -----
# Each sub-subsection below builds one table; all of them are combined
# and saved into a single supplemental_tables.docx at the end of this
# section.

### Geo-Group ATT Sub-Cohorts -----
# Same ATT/percent-change data as the main table, but broken out by each
# geo-group's individual sub-cohort, plus the pooled Average row. Built
# from geo_group_att_sf directly (NOT att_df_forrest, which is
# pre-filtered to Level == "Average" only).

# Treated hexes per geo-group and cohort (and each group's total, on the
# "Average" row), counted from the fitted models, so hexes dropped before
# fitting (e.g. zero population) aren't counted. Both datasets use the same
# hexes; stop if they don't, since the table shows one count per row.
geo_group_hex_counts <- geo_group_trajectories %>%
  filter(is.na(Time)) %>%
  distinct(geo_group, Level, n = n_hexes)

if (anyDuplicated(geo_group_hex_counts[c("geo_group", "Level")])) {
  stop("Treated hex counts differ between the two datasets' geo-group models.")
}

att_export_geo_group_cohort_table <- geo_group_att_sf %>%
  st_drop_geometry() %>%
  filter(is.na(Time) & h == 300) %>%
  left_join(geo_group_post_means, by = c("dataset", "geo_group", "Level", "h")) %>%
  add_pct_change() %>%
  mutate(
    ATT = glue("{round(Estimate, 2)} ({round(lower_bound, 2)}, {round(upper_bound, 2)})"),
    `Percent Change` = glue("{round(pct_change, 1)}% ({round(pct_lower, 1)}%, {round(pct_upper, 1)}%)")
  ) %>%
  select(dataset, geo_group, Level, ATT, `Percent Change`) %>%
  pivot_wider(
    names_from = dataset,
    values_from = c(ATT, `Percent Change`),
    names_glue = "{dataset}_{.value}"
  ) %>%
  left_join(geo_group_hex_counts, by = c("geo_group", "Level")) %>%
  mutate(
    Level = case_when(
      Level == "Average" ~ "Average",
      TRUE ~ format(ymd(analysis_start_date) + months(as.numeric(as.character(Level)) - 1), "%b %Y")
    )
  ) %>%
  rename(
    "Geo-Group" = geo_group,
    "Start Date" = Level,
    "Treated Hexes" = n,
    "Homicides & NFS: ATT" = `Homicides and NFS_ATT`,
    "Homicides & NFS: % Change" = `Homicides and NFS_Percent Change`,
    "Violent Crimes: ATT" = `Violent Crimes_ATT`,
    "Violent Crimes: % Change" = `Violent Crimes_Percent Change`
  ) %>%
  mutate(
    `Start Date` = factor(`Start Date`, levels = c("Average", sort(unique(`Start Date`)[unique(`Start Date`) != "Average"])))
  ) %>%
  arrange(`Geo-Group`, `Start Date`) %>%
  select(
    `Geo-Group`, `Start Date`, `Treated Hexes`,
    `Homicides & NFS: ATT`, `Homicides & NFS: % Change`,
    `Violent Crimes: ATT`, `Violent Crimes: % Change`
  )

geo_group_cohort_att_ft <- build_demo_flextable(att_export_geo_group_cohort_table,
                                                total_width = 7.5)

### Time Cohort ATT -----
# Same ATT/percent-change layout for the citywide time-cohort models.

# Trajectories from predict() for each dataset's time-cohort model
time_cohort_trajectories <- map2_dfr(time_cohort_models, names(time_cohort_models), ~{
  build_model_trajectories(.x) %>%
    mutate(dataset = .y)
})

# ATT estimates and bootstrap bounds from the summaries, on the display scale
time_cohort_att_df <- map2_dfr(time_cohort_summaries, names(time_cohort_summaries), ~{
  .x$att %>%
    mutate(dataset = .y)
}) %>%
  mutate(across(c(Estimate, lower_bound, upper_bound), ~ .x * display_scale))

att_summary_table <- time_cohort_att_df %>%
  filter(is.na(Time)) %>%
  select(-Time) %>%
  left_join(post_period_means(time_cohort_trajectories), by = c("dataset", "Level")) %>%
  add_pct_change() %>%
  select(dataset, Level, Estimate, lower_bound, upper_bound, pct_change,
         pct_lower, pct_upper)

att_export_table <- att_summary_table %>%
  mutate(
    ATT = glue("{round(Estimate, 2)} ({round(lower_bound, 2)}, {round(upper_bound, 2)})"),
    `Percent Change` = glue("{round(pct_change, 1)}% ({round(pct_lower, 1)}%, {round(pct_upper, 1)}%)")
  ) %>%
  select(dataset, Level, ATT, `Percent Change`) %>%
  pivot_wider(
    names_from = dataset,
    values_from = c(ATT, `Percent Change`),
    names_glue = "{dataset}_{.value}"
  ) %>%
  mutate(
    Level = factor(
      Level,
      levels = c(
        "Average",
        as.character(sort(as.numeric(unique(Level)[unique(Level) != "Average"])))
      )
    )
  ) %>%
  arrange(Level) %>%
  rename(
    "Time Cohorts" = Level,
    "Homicides & NFS: ATT" = `Homicides and NFS_ATT`,
    "Homicides & NFS: % Change" = `Homicides and NFS_Percent Change`,
    "Violent Crimes: ATT" = `Violent Crimes_ATT`,
    "Violent Crimes: % Change" = `Violent Crimes_Percent Change`
  ) %>%
  select(
    `Time Cohorts`,
    `Homicides & NFS: ATT`, `Homicides & NFS: % Change`,
    `Violent Crimes: ATT`, `Violent Crimes: % Change`
  ) %>%
  mutate(
    `Time Cohorts` = case_when(
      `Time Cohorts` == "Average" ~ "Average",
      TRUE ~ format(ymd(analysis_start_date) + months(as.numeric(as.character(`Time Cohorts`)) - 1), "%b %Y")
    )
  )

time_cohort_att_ft <- build_demo_flextable(att_export_table, total_width = 7.5)

### Geo-Group Demographic Balance -----

# Pre-period KDE row from the predict() trajectories (pooled "Average" series)
geo_group_pre_density <- summarize_pre_period(geo_group_trajectories, geo_group, dataset)

geo_group_crimes_ft <- build_balance_table(geo_group_demo_df, geo_group_pre_density, "Violent Crimes") %>%
  arrange(geo_group) %>%
  rename(`Geo-Group` = geo_group) %>%
  build_demo_flextable(total_width = 6.5)

geo_group_vics_ft <- build_balance_table(geo_group_demo_df, geo_group_pre_density, "Homicides and NFS") %>%
  arrange(geo_group) %>%
  rename(`Geo-Group` = geo_group) %>%
  build_demo_flextable(total_width = 6.5)

### Time Cohort Demographic Balance -----

time_cohort_pre_density <- summarize_pre_period(time_cohort_trajectories, dataset)

time_cohort_demo_df <- map2_dfr(time_cohort_models, names(time_cohort_models), ~{
  build_covariate_balance(.x) %>%
    mutate(dataset = .y)
})

time_cohort_crimes_ft <- build_balance_table(time_cohort_demo_df, time_cohort_pre_density, "Violent Crimes") %>%
  build_demo_flextable(total_width = 6.5)

time_cohort_vics_ft <- build_balance_table(time_cohort_demo_df, time_cohort_pre_density, "Homicides and NFS") %>%
  build_demo_flextable(total_width = 6.5)

### Save Supplemental Tables to Word -----
# All four tables above, combined into a single Word doc with headings
# separating each subsection.

doc_supplemental <- read_docx() %>%
  body_add_fpar(heading("Geo-Group Sub-Cohort ATT and Percent Change", 1)) %>%
  body_add_flextable(geo_group_cohort_att_ft) %>%
  body_add_par("") %>%
  body_add_fpar(heading("Time Cohort ATT and Percent Change", 1)) %>%
  body_add_flextable(time_cohort_att_ft) %>%
  body_add_par("") %>%
  body_add_fpar(heading("Geo-Group Demographic Balance", 1)) %>%
  body_add_fpar(heading("Violent Crimes", 2)) %>%
  body_add_flextable(geo_group_crimes_ft) %>%
  body_add_par("") %>%
  body_add_fpar(heading("Homicides and NFS", 2)) %>%
  body_add_flextable(geo_group_vics_ft) %>%
  body_add_par("") %>%
  body_add_fpar(heading("Time Cohort Demographic Balance", 1)) %>%
  body_add_fpar(heading("Violent Crimes", 2)) %>%
  body_add_flextable(time_cohort_crimes_ft) %>%
  body_add_par("") %>%
  body_add_fpar(heading("Homicides and NFS", 2)) %>%
  body_add_flextable(time_cohort_vics_ft)

print(doc_supplemental, target = glue("{figs_path}/supplemental_tables.docx"))

message("Saved all figures and tables to ", figs_path, "/")