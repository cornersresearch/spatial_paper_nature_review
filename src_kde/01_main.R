# =============================================================================
# 01_main.R — Spatiotemporal kernel density estimation (STKDE) pipeline
# =============================================================================
#
# What this pipeline does:
#   For each outcome dataset (VR = homicides + non-fatal shootings, crimes =
#   violent crimes), it fits a spatiotemporal kernel density estimate with
#   sparr::spattemp.density() for every h/lambda combination below, then averages
#   the density surface over H3 hexagons (resolution 9) at the middle of every
#   month. One CSV per dataset x h x lambda is written to kde_output/<dataset>/.
#   Those CSVs are the outcome input for the synthetic control code.
#
# How to run:
#   1. Open the .Rproj file, so the working directory is this folder. All
#      scripts, raw_data/ and kde_output/ sit next to it, and every path in the
#      code is relative to it.
#   2. First time only: restart R and source install_packages.R to install the
#      package versions the pipeline was run with.
#   3. Source this file.
#
# Inputs (raw_data/):
#   vr_data_raw.csv             - VR victimizations (one row per victim)
#   crimes_raw.csv              - violent crime incidents (already filtered to
#                                 the violent primary types used in the paper)
#   census_block_group.geojson  - 2010 Chicago census block groups; their union
#                                 defines the study area that the hexes cover
#
# Outputs (kde_output/):
#   kde_output/vr/kde_h_<h>_lambda_<lambda>_hex_res_<res>.csv
#   kde_output/crimes/kde_h_<h>_lambda_<lambda>_hex_res_<res>.csv
#   Columns: h3_address, time (days since the first of the month of the
#   earliest event), density (events per square meter, as returned by sparr)
#
# Run time:
#   Each spattemp.density() fit can take hours on many years of data, and the
#   number of fits is length(datasets) x length(h_grid) x length(lambda_grid).
# =============================================================================

lib <- file.path(getwd(), "r_library")
dir.create(lib, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

# Uncomment and install packages if you haven't done so already
# source("install_packages.R")

library(dplyr)
library(tidyr)
library(readr)
library(purrr)
library(lubridate)
library(glue)
library(sf)
library(spatstat.geom)
library(sparr)
library(terra)
library(exactextractr)
library(h3jsr)
library(tictoc)

# Loading terra (also loaded by exactextractr) switches on PROJ network access,
# so the WGS84 -> Illinois State Plane transform tries to download NOAA datum
# grids from cdn.proj.org. Offline or behind a firewall, the download fails and
# the affected points silently become NA and drop out of the KDE. Turning network
# access off makes the transform the same on every machine, online or not.
# (The grid shifts are centimeter-scale, far below the 1 m jitter and 200+ m
# bandwidths.) invisible() stops it printing its return value (character(0)).
invisible(sf_proj_network(FALSE))


# ---- Parameters --------------------------------------------------------------

# Outcome datasets to run. Both are run back to back in the loop below.
datasets <- c("vr", "crimes")

# Spatial bandwidth h (meters). The pipeline fits one KDE per h x lambda combo.
# The paper's spatial bandwidth sensitivity test (Fig. 5) varies h with lambda
# held at 80.
h_grid <- c(200, 300, 400)

# Temporal bandwidth lambda (days). 80 is the value used for all paper models;
# the synthetic control code filters KDE files on "lambda_80".
lambda_grid <- c(80)

# H3 hexagon resolution the densities are averaged to (resolution 9 was used
# for the paper). Set to NULL to average to census block groups instead.
hex_res <- 9

# Spatial resolution of the KDE grid (sres x sres pixels over the study area).
sres <- 150

# Seed for the 1-meter jitter applied to events that share exact coordinates
# (see 05_kde_data_prep.R). Setting it makes the densities reproducible run to run.
seed <- 20260401

# Output folder; one subfolder per dataset is created inside it.
output_path <- "kde_output"


# ---- Run pipeline ------------------------------------------------------------

source("02_functions.R")

# Read and clean both datasets, the block groups, and build the hex grid once
source("03_import.R")
source("04_cleaning.R")

# Optional: likelihood cross-validation for h and lambda (sparr::LIK.spattemp).
# Not run by default -- it took 16+ hours on 7 years of VR data. It was used once
# to get a starting point for the bandwidths, not to pick the final values. To
# run it, uncomment the line inside the loop below.

tic("Full KDE pipeline")

for (dataset in datasets) {

  message(glue("\n==== Dataset: {dataset} ===="))

  # The prep and KDE scripts work on whichever dataset is in `outcome_df`
  outcome_df <- outcome_list[[dataset]]

  # Project to meters, build the spatstat point pattern, jitter, compute event times
  source("05_kde_data_prep.R")

  # source("optional_bw_opt.R")

  # Fit one KDE per h x lambda combo and average to hexes at mid-month
  source("06_kde.R")

  # Write one CSV per h x lambda combo to kde_output/<dataset>/
  source("07_save_results.R")
}

toc()
