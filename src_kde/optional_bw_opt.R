# OPTIONAL — not run by default.
#
# Likelihood cross-validation for the spatial (h) and temporal (lambda)
# bandwidths using sparr::LIK.spattemp(). This was run once on the VR data to get
# a starting point for the bandwidths; the final values in 01_main.R were chosen
# by the analysts, and the paper reports results across several h values.
#
# Run time: 16+ hours on 7 years of VR data.
#
# To run it, uncomment the source() line inside the dataset loop in 01_main.R.
# It uses the objects created by 05_kde_data_prep.R for the current dataset.

tic(glue("{dataset}: LIK.spattemp bandwidth selection"))
bw <- LIK.spattemp(
  outcome_df_ppp_jitter,
  tt          = tt_outcome,
  tlim        = tlim_outcome_df,
  verbose     = TRUE,
  parallelise = 6
)
toc()

message(glue("{dataset}: likelihood-optimal h = {round(bw[1], 2)} meters"))
message(glue("{dataset}: likelihood-optimal lambda = {round(bw[2], 2)} days"))
