# =============================================================================
# 01_main.R — Synthetic control models of CVI coverage on violence density
# =============================================================================
#
# What this pipeline does:
#   Fits staggered-adoption synthetic control models (augsynth::multisynth) of
#   monthly kernel density estimates (KDE) of violence, comparing H3 hexagons
#   inside CVI coverage areas with never-treated hexagons elsewhere in Chicago.
#   Two model types share the same pipeline:
#     - geo-group models (main text): one model per geographic group of
#       coverage areas, with cohorts by start date within each group
#     - time-cohort models (supplement): one citywide model with cohorts by
#       start date
#
# How to run:
#   1. Open the .Rproj file, so the working directory is this folder. Every
#      path in the code is relative to it.
#   2. First time only: restart R and source install_packages.R to install the
#      package versions the pipeline was run with (into r_library/).
#   3. Source this file.
#
# Inputs (data/):
#   synthetic_cvi_map.geojson    SYNTHETIC CVI coverage areas (see note below)
#   census_block_group.geojson   2010 Chicago census block groups
#   cook_acs.csv                 2014-2018 ACS 5-year block group estimates
#   kde_results_through_2026/    monthly hexagon KDEs, one folder per outcome
#
# Outputs (results/model_results/<run folder>/):
#   model_*.rds and summary_*.rds (multisynth fit and summary per model),
#   figs/ (PNG plots per model), params.txt (run parameters and versions)
#
# NOTE ON THE CVI MAP: the real CVI coverage boundaries cannot be shared, so
# this package ships a synthetic map with made-up areas, groups and start dates.
# The code runs the same pipeline as the paper, but the estimates will not
# match the published results.
# =============================================================================

# Use this project's own package folder (r_library/), so its package versions
# can't clash with other projects or with your main R library
lib <- file.path(getwd(), "r_library")
dir.create(lib, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

# Uncomment and install packages if you haven't done so already
# source("install_packages.R")

library(augsynth)
library(tidyverse)
library(sf)
library(h3jsr)
library(areal)
library(glue)
library(patchwork)

# The defaults below (serious victimizations, citywide model, h = 300) are the
# quick demo run described in the README, about 5 minutes. The paper's four
# runs are listed in the README.

# Folder of KDE files to model. The folder name tells the 08_* scripts which
# outcome it is (folder names containing "vr" are treated as homicides and
# non-fatal shootings).
kde_dir <- "data/kde_results_through_2026/kde_vr_2026-06-04_01-33"
# kde_dir <- "data/kde_results_through_2026/kde_crimes_2026-07-01"

# Folder where all model results are saved
output_path <- "results/model_results"

# Study period
event_start_date <- "2010-01-01"
event_end_date <- "2026-03-01"

# ACS year the covariates in data/cook_acs.csv were pulled for (only used by
# the commented-out Census API code in 05_get_acs.R and recorded in params.txt)
acs_year <- 2018

# Define hex resolution if you want to use hex tessellations (set to NULL if you
# are generating kernel densities for block groups)
hex_res <- 9

# Set this to TRUE to fit models by geo groups with sub time cohorts (main
# text); FALSE fits the citywide time-cohort model (supplement)
fit_geo_groups <- FALSE

# Set number minimum number of post intervention months available to be included
# in the study
min_post_months <- 6

# Set seed for reproducibility
seed <- 235

# Set the number of bootstraps to be performed in the CI estimation
n_boot <- 1000

# h_filter limits which KDE spatial bandwidths (h, in meters) the 08_* scripts
# fit models for. KDE files are named like kde_h_300_lambda_80_hex_res_9.csv,
# and only files whose h is listed here are fit.
#   h_filter <- 300           fit only the main specification (fast, for testing)
#   h_filter <- c(100, 300)   fit a subset of bandwidths
#   h_filter <- NULL          fit every bandwidth available in kde_dir
h_filter <- 300

source("02_functions.R")

source("03_import.R")

source("04_cleaning.R")

source("05_get_acs.R")

source("06_interpolate.R")

# If analysis by geogroups are selected, select treatment by group
if(fit_geo_groups){
  source("07_select_geo_cohort_2026.R")
} else{
  source("07_select_cohorts.R")
}

if(fit_geo_groups){
  source("08_multi_synth_geo_group.R")
} else{
  source("08_multi_synth.R")
}

source("09_save_params.R")