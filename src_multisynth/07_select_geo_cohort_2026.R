# Create Geo Groups Sf ----
# We are grouping coverage areas with common orgs, close proximity, and similar
# demographics into geo groups. We will fit a separate model for each of these
# some of which having staggered adoption

# Create geo_group sf object
geo_groups <- cvi_map %>%

  # Geo group assignment: with the real CVI boundaries, each coverage area is
  # assigned to a geo group here based on the community areas it covers. The
  # synthetic map in this package comes with geo_group already assigned, so
  # that step is not needed.

  group_by(geo_group) %>%
  mutate(
    group_orgs = glue::glue_collapse(sort(unique(org)), sep = ", "),
    group_communities = glue::glue_collapse(sort(unique(community)), sep = ", ")
  ) %>%
  ungroup() %>%

  # Boundary-specific cleaning: with the real CVI boundaries, a handful of
  # coverage-area records are dropped here after visual inspection. These are
  # later boundary revisions that add nothing but slivers, clippings along an
  # existing boundary, or a block or two of railroad tracks or highway (the
  # result of boundaries being drawn inconsistently over time), so they are too
  # small to model as their own cohort. Those filters name specific
  # organizations and areas, so they are omitted here; the synthetic map has
  # no slivers to remove.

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

  # assign within geo_group cohort labels based on start_date
  group_by(geo_group) %>%
  mutate(
    cohort = glue("C{dense_rank(start_date)}")
  ) %>%
  ungroup() %>%
  group_by(geo_group, cohort, start_date, group_orgs, group_communities) %>%
  summarize(
    # dissolve geometries within each cohort
    geometry = st_union(geometry),
    .groups = "drop"
  ) %>%
  # Convert start date to time since intervention in months
  mutate(
    start_time = interval(ymd(event_start_date), start_date) %/% months(1) + 1
  ) %>%
  select(-start_date)

# Extract group names
group_names <- unique(geo_groups$geo_group)

# Apply the remove prior overlap function to each cohort to make sure we are only
# tracking new CVI boundaries.
cvi_cohorts_list <- map(group_names,
                        ~remove_prior_overlap(geo_groups %>%
                                                filter(geo_group == .x),
                                              geo_groups = TRUE
                        ) %>%
                          mutate(geo_group = .x)

)

# Create Donor Pool Map ----
# We will end up creating separate treatment/control dfs for each geo_group but
# we need to make sure we exclude donors based on the unified CVI map for the anlysis
# period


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
  filter(!treated & !adjacent_to_treated)


# Create treatment control sf list ----
# Now that we have the geo_groups and the donor pool, we can build within group
# cohorts and the final treatment control sf

# First create centroids for our geo_units
geo_units_centroid <- geo_units %>%
  st_centroid()

# Create treatment/control dataset for each geographic group
treatment_control_sf_list <- map(
  cvi_cohorts_list,
  ~ geo_units_centroid %>%
    # Join in cvi_cohorts to centroids to get which centroids fall within which cohort
    st_join(.x) %>%
    # NA cohorts are the control which will be added later
    drop_na(cohort) %>%
    # Drop geometry so we can rejoin in the full polygons of the geo units
    st_drop_geometry() %>%
    left_join(geo_units) %>%
    group_by(geo_group) %>%
    # Reassign cohort labels since some cohorts don't make it through the prior overlap
    # function since they are entirely enclosed within prior cvi boundaries. Or they
    # may constitute such a small area that no hexagon centroid falls within its coverage
    mutate(    rank = dense_rank(start_time),
               cohort = glue("C{rank}")) %>%
    select(-rank) %>%
    ungroup() %>%
    st_as_sf() %>%
    # Sometimes adjacent cohorts tag the same hexe's so we need to select the earliest
    # cohort for duplicates
    group_by(h3_address) %>%
    arrange(h3_address, start_time) %>%
    slice(1L) %>%
    ungroup() %>%
    bind_rows(donor_pool)
)

# Combine geo_group list so it can be saved to the directory later
treatment_control_sf_combined <- bind_rows(treatment_control_sf_list) %>%
  # Controls would be duplicated so we filter out any duplicate hexes
  distinct(h3_address, .keep_all = TRUE)
