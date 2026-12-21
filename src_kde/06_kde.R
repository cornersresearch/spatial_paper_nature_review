# Fit the KDEs for the current dataset: one sparr::spattemp.density() fit for
# every combination of h (spatial bandwidth) and lambda (temporal bandwidth)
# set in 01_main.R. For each fit, the density surface is averaged over each
# geographic unit at the middle of every month.

h_lambda_grid <- crossing(
  h      = h_grid,
  lambda = lambda_grid
)

density_list <- vector("list", nrow(h_lambda_grid))

tic(glue("{dataset}: all h/lambda fits"))

for (i in seq_len(nrow(h_lambda_grid))) {

  h_i      <- h_lambda_grid$h[i]
  lambda_i <- h_lambda_grid$lambda[i]

  message(glue("{dataset}: fitting {i}/{nrow(h_lambda_grid)} (h = {h_i}, lambda = {lambda_i})"))

  # Fit the STKDE with edge correction on both the spatial and temporal margins.
  # This can take several hours on many years of data.
  tic(glue("  [h = {h_i}, lambda = {lambda_i}] spattemp.density"))
  stkde_fit_data <- spattemp.density(
    pp      = outcome_df_ppp_jitter,
    h       = h_i,
    lambda  = lambda_i,
    tt      = tt_outcome,
    tlim    = tlim_outcome_df,
    sedge   = "uniform",
    tedge   = "uniform",
    sres    = sres,
    verbose = FALSE
  )
  toc()

  tic(glue("  [h = {h_i}, lambda = {lambda_i}] mid-month extraction"))

  # The fit has a density surface for every day; only the middle day of each
  # month is kept for the monthly panel. Times are days since t_origin
  # (see 05_kde_data_prep.R).
  mid_month_time_points <- tibble(time = stkde_fit_data$tgrid) %>%
    mutate(
      date        = t_origin + days(time),
      month_start = floor_date(date, "month"),
      month_mid   = month_start + days(floor(days_in_month(date) / 2))
    ) %>%
    filter(date == month_mid) %>%
    pull(time)

  # Mean density per geographic unit at each mid-month time point
  density_list[[i]] <- map_dfr(
    mid_month_time_points,
    ~ extract_mean_kde(
      stkde_fit  = stkde_fit_data,
      geo_units  = geo_units,
      geo_id_col = geo_id_col,
      t          = .x
    )
  )
  toc()

  # The fit holds one surface per day, so free it before the next combo
  rm(stkde_fit_data)
  gc()
}

toc()

# These names become the file names in 07_save_results.R. The synthetic control
# code parses "kde_h_<h>" and "lambda_<lambda>" from them, so keep this format.
names(density_list) <- glue("h_{h_lambda_grid$h}_lambda_{h_lambda_grid$lambda}")
