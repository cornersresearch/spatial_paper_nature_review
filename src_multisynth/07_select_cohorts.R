# Create CVI Cohort SF ----

# Construct treatment cohorts by intervention start date. Cohort geometries
# are dissolved into a single boundary for each treatment wave. This initial
# object is considered "raw" because later cohorts may overlap areas that were
# already treated by earlier cohorts.
cvi_cohorts_raw <- cvi_map %>%
  mutate(
    start_date = as.Date(start_date),
    event_start_date = as.Date(event_start_date)
  ) %>%

  # Boundary-specific cleaning: with the real CVI boundaries, a handful of
  # coverage-area records are dropped here after visual inspection. These are
  # later boundary revisions that add nothing but slivers, clippings along an
  # existing boundary, or a block or two of railroad tracks or highway (the
  # result of boundaries being drawn inconsistently over time), so they are too
  # small to model as their own cohort. These are the same records dropped in
  # 07_select_geo_cohort_2026.R. Those filters name specific organizations and
  # areas, so they are omitted here; the synthetic map has no slivers to remove.

  # Drop cohorts with fewer than min_post_months (set in main) of
  # post-intervention data. Post months are counted inclusive of the start
  # month through the month before event_end_date (the last month kept in
  # the 08_* model data, which filters date < event_end_date). This happens
  # here rather than
  # in cvi_map so that areas from dropped cohorts remain in unified_cvi and
  # stay excluded from the donor pool.
  mutate(
    n_post_months = interval(start_date, floor_date(ymd(event_end_date), "month")) %/%
      months(1)
  ) %>%
  filter(n_post_months >= min_post_months) %>%
  select(-n_post_months) %>%

  # Assign cohort labels after all filtering so labels are contiguous
  mutate(
    rank = dense_rank(start_date),
    cohort = glue("C{rank}")
  ) %>%
  filter(!is.na(cohort)) %>%

  group_by(cohort, start_date) %>%
  summarize(
    geometry = st_union(geometry),
    .groups = "drop"
  ) %>%
  mutate(
    start_time = interval(ymd(event_start_date), start_date) %/% months(1) + 1
  ) %>%
  select(-start_date)

# Apply the remove prior overlap function to each cohort to make sure we are only
# tracking new CVI boundaries.
cvi_cohorts <- remove_prior_overlap(cvi_cohorts_raw)

# Create Donor Pool Map ----

# Identify hexes intersecting a CVI boundary
donor_pool <- geo_units %>%
  st_join(unified_cvi) %>%
  mutate(treated = replace_na(treated, FALSE))

# Extract treated hexes
treated_hexes <- donor_pool %>%
  filter(treated)

# Tag any untreated hex that shares a boundary with a treated hex
donor_pool <- donor_pool %>%
  mutate(
    adjacent_to_treated =
      lengths(st_touches(geometry, treated_hexes)) > 0
  ) %>%
  filter(!treated & !adjacent_to_treated) %>%
  mutate(start_time = NA,
         cohort = NA) %>%
  select(h3_address, start_time, cohort)

# Assign Treatment and Control to geo_units ----

# First create centroids for our geo_units
geo_units_centroid <- geo_units %>%
  st_centroid()

treatment_control_sf <- geo_units_centroid %>%
  # Join in cvi_cohorts to centroids to get which centroids fall within which cohort
  st_join(cvi_cohorts) %>%
  # NA cohorts are the control which will be added later
  drop_na(cohort) %>%
  # Drop geometry so we can rejoin in the full polygons of the geo units
  st_drop_geometry() %>%
  left_join(geo_units) %>%
  # Reassign cohort labels since some cohorts don't make it through the prior overlap
  # function since they are entirely enclosed within prior cvi boundaries. Or they
  # may constitute such a small area that no hexagon centroid falls within its coverage
  mutate(    rank = dense_rank(start_time),
             cohort = glue("C{rank}")) %>%
  select(-rank) %>%
  st_as_sf() %>% # Convert back to sf
  # filter only for treatment (we will bind in controls at the end)
  # Sometimes adjacent cohorts tag the same hexe's so we need to select the earliest
  # cohort for duplicates
  group_by(h3_address) %>%
  arrange(h3_address, start_time) %>%
  slice(1L) %>%
  ungroup() %>%
  rbind(donor_pool)
