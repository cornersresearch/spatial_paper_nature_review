# Community Violence Intervention as Public Safety Infrastructure


This repository has two R projects:

- `src_kde/` estimates monthly spatiotemporal kernel densities (KDEs) of violence on an H3 hexagon grid (resolution 9) for two outcomes: serious victimizations (homicides and non-fatal shootings; "vr" in file names) and violent crimes ("crimes").
- `src_multisynth/` fits staggered-adoption synthetic control models (`augsynth::multisynth`) to those densities, comparing hexagons inside CVI coverage areas with never-treated hexagons, and builds the paper's figures and tables (`paper_figs.R`).

Each project is self-contained. Open its `.Rproj` file so the working directory is that folder; every path in the code is relative to it.

## What is and isn't included

The real CVI coverage boundaries and start dates can't be shared. `src_multisynth/data/synthetic_cvi_map.geojson` replaces them with 10 made-up coverage areas in four geographic groups (A–D), with made-up start dates. The code runs the same analysis as the paper, but the estimates will not match the published results. Two steps that depend on the real boundaries are left out and marked with comments in the `07_*` scripts: assigning areas to geographic groups (the synthetic map already has a `geo_group` column), and dropping a few boundary revisions that only add slivers.

Database queries are replaced by the files below. The Census API code in `05_get_acs.R` is kept but commented out, and its output ships as `cook_acs.csv`. Two plot themes from an internal package are copied into `src_multisynth/02_functions.R`.

All other inputs are public.

```
src_kde/raw_data/
  vr_data_raw.csv               victimizations, Apr–May 2026
  crimes_raw.csv                violent crimes, Apr–May 2026
  census_block_group.geojson    2010 Chicago census block groups
src_multisynth/data/
  synthetic_cvi_map.geojson     synthetic CVI coverage areas
  census_block_group.geojson    2010 Chicago census block groups
  cook_acs.csv                  ACS 2014–2018 5-year estimates by block group
  kde_results_through_2026/
    kde_vr_2026-06-04_01-33/    the paper's monthly KDEs, Jan 2010–May 2026,
    kde_crimes_2026-07-01/      h = 100, 200, 300, 400 m, lambda = 80 days
src_multisynth/results/model_results/
                                the four model runs the figures are built from
                                (fit with the synthetic map)
```

## System requirements

Tested on macOS (Apple silicon; macOS 26.6) with R 4.4.1. The code also ran on Ubuntu 24.04 with R 4.3.3, using older package versions than those pinned below.

Package versions used:

- augsynth 0.2.0 (GitHub, ebenmichael/augsynth, commit 7e70072)
- sparr 2.3-16
- h3jsr 1.3.1
- areal 0.1.8
- tidycensus 1.7.5 (only needed to rebuild `cook_acs.csv`; not installed by default)

Each project's `install_packages.R` lists every package it uses, dependencies included, with its exact version (75 for `src_kde`, 147 for `src_multisynth`).

Also needed:

- On Linux, packages are compiled from source, which needs a compiler and the system libraries for sf and terra (GDAL, GEOS, PROJ, udunits).
- Times New Roman, for `paper_figs.R`.

No special hardware is needed.

## Installation

Do this once per project, in `src_kde/` and in `src_multisynth/`:

1. Open the project's `.Rproj` file in RStudio (`src_kde/r-project.Rproj` or `src_multisynth/src_multisynth.Rproj`).
2. Start from a clean session: Session > Clear Workspace, then Session > Restart R.
3. Run `source("install_packages.R")`.

The script installs the recorded version of every package into the project's own `r_library/` folder, separate from your main R library. CRAN packages come from dated snapshots on Posit Package Manager and augsynth from GitHub. At the end it checks every installed version against the recorded one and lists any that don't match. If RStudio asks partway through whether to restart R, choose No. `01_main.R` loads packages from `r_library/`, so nothing else needs setting up.

Typical install time on a Mac with prebuilt binaries: TODO minutes for `src_kde`, TODO minutes for `src_multisynth`. On Linux it takes longer, because everything is compiled from source.

## Demo

Three steps, about 10 minutes in total.

### 1. KDE

`src_kde/raw_data/` holds two months of public incident data. In `src_kde/`, run `source("01_main.R")`. Run time: about 1–2 minutes.

Output: `kde_output/vr/` and `kde_output/crimes/`, one CSV per bandwidth (h = 200, 300, 400 m; lambda = 80 days). Each has 11,220 rows (5,610 hexagons × 2 months) and the columns `h3_address`, `time` (days since the first day of the first month) and `density`.

The densities are sparr's joint space-time densities, which integrate to 1 over the study area and the whole period. Their scale depends on how long the period is: two months gives values on the order of 100 times larger than the 16-year files used in the paper.

These two months come after every start date in the synthetic map, so this output can't be used in the models. See "From KDE output to the models" for the window that can.

### 2. Synthetic control model

`src_multisynth/01_main.R` is set up for a quick run: serious victimizations, the citywide time-cohort model, and the main bandwidth (h = 300 m), using the shipped KDE files and the synthetic map. In `src_multisynth/`, run `source("01_main.R")`. Run time: about 5 minutes.

Output goes to `results/model_results/model_output_vr_<date>_<time>/`:

- `model_kde_h_300_lambda_80_hex_res_9.rds` and `summary_kde_h_300_lambda_80_hex_res_9.rds`: the fitted model and its summary, with bootstrap confidence intervals (1,000 draws)
- `figs/kde_h_300_lambda_80_hex_res_9/`: for each cohort, a map of donor weights, treated vs. synthetic control outcomes, and the ATT over time (`att_plot_Average.png` averages over cohorts)
- `params.txt`: the run's settings and package versions

Warnings from sf about centroids and geometry types are expected and don't affect the results.

### 3. Paper figures

`results/model_results/` already holds the four model runs the figures are built from (see "Reproducing the paper's analysis"), so the figures don't depend on step 2. In `src_multisynth/`, run `source("paper_figs.R")`. Run time: under a minute. It writes to `figs/paper_figs/`:

```
hex_map.png                      Fig. 1 (hex_map_alternate.png: same map, no labels)
time_cohort_trend_plot.png       Fig. 2
att_time.png                     Fig. 3
att_maps.png                     Fig. 4
stacked_geo_group_forrest.png    Fig. 5
att_table_main.docx              Table 1
supplemental_tables.docx         supplementary tables
```

## Reproducing the paper's analysis

Fitting the KDEs for the full period takes several hours per bandwidth and outcome, so the paper's KDE outputs are shipped in `src_multisynth/data/kde_results_through_2026/`. To rebuild them, download the full datasets (see "Running on new data") and run `src_kde`. The shipped files cover h = 100–400 m. `h_grid` in `src_kde/01_main.R` lists 200, 300 and 400, so add 100 to rebuild all four.

The runs in `results/model_results/` used these settings in `src_multisynth/01_main.R`. Times are on a Mac with Apple silicon.

| Outcome        | `kde_dir`                                               | `fit_geo_groups` | `h_filter` | Time    |
|----------------|---------------------------------------------------------|------------------|------------|---------|
| Victimizations | `data/kde_results_through_2026/kde_vr_2026-06-04_01-33` | `TRUE`           | `NULL`     | ~25 min |
| Violent crimes | `data/kde_results_through_2026/kde_crimes_2026-07-01`   | `TRUE`           | `NULL`     | ~25 min |
| Victimizations | `data/kde_results_through_2026/kde_vr_2026-06-04_01-33` | `FALSE`          | `300`      | ~5 min  |
| Violent crimes | `data/kde_results_through_2026/kde_crimes_2026-07-01`   | `FALSE`          | `300`      | ~5 min  |

The geographic-group runs (main text) use every bandwidth (`h_filter <- NULL`) for the bandwidth sensitivity figure. The citywide runs are the time-cohort models in the supplement. To redo a run, enter its new output folder name under "Model run folders" in `paper_figs.R`. `analysis_start_date` in `paper_figs.R` must equal `event_start_date` in `01_main.R` (both are 2010-01-01).

## Running on new data

### KDE inputs (`src_kde/raw_data/`)

- `vr_data_raw.csv`: `unique_id`, `date` (e.g. `04/15/2026 03:22:00 PM`), `latitude`, `longitude`. Source: Chicago Data Portal, [Violence Reduction - Victims of Homicides and Non-Fatal Shootings](https://data.cityofchicago.org/d/gumc-mgzr). Other columns are ignored.
- `crimes_raw.csv`: `unique_key`, `case_number`, `date` (ISO 8601, e.g. `2026-05-08T19:17:00Z`), `latitude`, `longitude`. Source: Chicago Data Portal, [Crimes - 2001 to Present](https://data.cityofchicago.org/d/ijzp-q8t2), where the first two columns are named `ID` and `Case Number`. Filter to the paper's violent crime types first: HOMICIDE, ROBBERY, BATTERY, CRIMINAL SEXUAL ASSAULT (also coded CRIM SEXUAL ASSAULT), and ASSAULT except the descriptions SIMPLE, PRO EMP HANDS NO/MIN INJURY, and PROTECTED EMPLOYEE - HANDS, FISTS, FEET, NO / MINOR INJURY.
- `census_block_group.geojson`: its outline defines the study area.

The month of the earliest event becomes month 1 of the KDE series, so start the data on the first month of the study period. Outcomes, bandwidths, hexagon resolution and grid resolution are set in `src_kde/01_main.R`.

### Model inputs (`src_multisynth/data/`)

- KDE files: copy `kde_output/<outcome>/` into `data/` and set `kde_dir` to that folder. The folder name must contain "vr" for victimizations and must not for crimes; that is how the code tells the outcomes apart. File names must keep the form `kde_h_<h>_lambda_<lambda>_hex_res_9.csv`, and only `lambda_80` files are used.
- CVI map: one polygon per coverage area, with the columns `org`, `community`, `program_type`, `start_date` (YYYY-MM-DD) and `geo_group`. All five must be present; `geo_group` is only used when `fit_geo_groups <- TRUE`. `04_cleaning.R` rounds start dates down to January 1 of their year. Replace `data/synthetic_cvi_map.geojson`, or change the path in `03_import.R`.
- `census_block_group.geojson` and `cook_acs.csv` can be reused for Chicago. To rebuild the ACS table, follow the instructions at the top of `05_get_acs.R` (this needs a free Census API key and tidycensus).

`paper_figs.R` has colors for Groups A–D; add entries to `geo_group_palette` for more groups.

### From KDE output to the models

The KDE has to cover months before and after at least one start date in the CVI map. The synthetic map's start dates are all January 1: 2016 (Group C), 2017 (A), 2018 (B), 2019 (C), 2020 (A), 2021 (B and D), 2022 (A), 2023 (B) and 2024 (C).

- `event_start_date` in `src_multisynth/01_main.R` must be month 1 of the KDE series and come before the start dates you want to model.
- An area is modeled only if `event_end_date` is at least `min_post_months` (6) months after its start date. Areas that fall short are still kept out of the donor pool. Areas that start after `event_end_date` are dropped entirely, so their hexagons can be donors.

The smallest window we tested in the models is January 2015 to June 2016:

1. Download victimizations from January 1, 2015 through June 30, 2016 into `src_kde/raw_data/vr_data_raw.csv`.
2. In `src_kde/01_main.R`, set `datasets <- "vr"` and `h_grid <- 300`, then run it (about 1–2 minutes for 18 months of victimizations).
3. Copy `src_kde/kde_output/vr/` to `src_multisynth/data/kde_vr_2015_2016/`.
4. In `src_multisynth/01_main.R`, set `kde_dir <- "data/kde_vr_2015_2016"`, `event_start_date <- "2015-01-01"` and `event_end_date <- "2016-07-01"`, then run it.

This models Group C's 2016 area, with 12 months before and 6 after. Both model types ran in about a minute. Extending the window to June 2017 adds Group A's 2017 area, which gives a second cohort.
