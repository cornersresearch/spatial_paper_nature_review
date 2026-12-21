# Prepare the current dataset (`outcome_df`, set in the loop in 01_main.R) for
# sparr::spattemp.density():
#   1. project to a planar CRS in meters, so h is in meters
#   2. build the observation window from the geographic units
#   3. compute each event's time in days since the time origin
#   4. build a spatstat point pattern (ppp) and jitter duplicate locations
#
# Notes:
#   - Density units are events per square meter (spatstat default).
#   - Events outside the window (e.g. near the city edge, outside the hex
#     coverage) are dropped by ppp() and reported below.

# ---- Project to Illinois East State Plane (EPSG 26971, meters) ----
outcome_df_proj <- st_transform(outcome_df, 26971)
geo_units_proj  <- st_transform(geo_units, 26971)

# Observation window = union of the geographic units (the hexes when hex_res is
# set). The union is taken first so spatstat gets one outline instead of
# thousands of adjacent polygons; the area covered is the same.
window <- as.owin(st_union(st_geometry(geo_units_proj)))
unitname(window) <- c("meter", "meters")

# ---- Event times ----
# Time origin is the first day of the month of the earliest event, so time 0 is
# the start of the first study month. The synthetic control code assumes the
# KDE series starts at the first month of its own study period, so the input
# data should start on the first month you want in the panel.
t_origin <- floor_date(min(outcome_df_proj$date), "month")

outcome_df_proj <- outcome_df_proj %>%
  mutate(tt = as.numeric(date - t_origin))

message(glue(
  "{dataset}: events from {min(outcome_df_proj$date)} to {max(outcome_df_proj$date)}; ",
  "time origin {t_origin}"
))

# ---- Point pattern ----
outcome_df_coords <- st_coordinates(outcome_df_proj)

# Event ID and time are carried as marks so they stay aligned with the points
# through the window check and the jitter
outcome_df_ppp <- ppp(
  x      = outcome_df_coords[, 1],
  y      = outcome_df_coords[, 2],
  window = window,
  marks  = data.frame(
    unique_id = outcome_df_proj$unique_id,
    tt        = outcome_df_proj$tt
  ),
  check  = TRUE
)

n_rejected <- if (is.null(attr(outcome_df_ppp, "rejects"))) 0 else npoints(attr(outcome_df_ppp, "rejects"))
message(glue("{dataset}: {npoints(outcome_df_ppp)} events inside the window, {n_rejected} outside (dropped)"))

# Several events share exact coordinates (e.g. multiple victims in one shooting,
# or block-level geocoding). Jitter them by up to 1 meter so the KDE treats them
# as separate events. The seed makes the jitter, and so the densities, reproducible.
set.seed(seed)
outcome_df_ppp_jitter <- rjitter(outcome_df_ppp, radius = 1, retry = TRUE, nsim = 1, drop = TRUE)

n_duplicated <- sum(multiplicity(outcome_df_ppp_jitter) > 1)
if (n_duplicated > 0) {
  warning(glue("{dataset}: {n_duplicated} points still share coordinates after jittering"))
}

# Event times and time range for spattemp.density()
tt_outcome      <- marks(outcome_df_ppp_jitter)$tt
tlim_outcome_df <- range(tt_outcome)
