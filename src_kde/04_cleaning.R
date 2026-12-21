# Clean both outcome datasets into sf point objects with a common structure
# (unique_id, date, geometry) and build the geographic units the densities are
# averaged to. Both datasets are stored in `outcome_list` so the loop in
# 01_main.R can run the same KDE scripts on each one.

census_block_group <- census_block_group_raw %>%
  st_transform(4326)

outcome_list <- list()

# ---- VR victimizations ----
outcome_list$vr <- vr_raw %>%
  mutate(date = as.Date(mdy_hms(date))) %>%
  # one row per victim; drop exact duplicate records
  distinct(unique_id, .keep_all = TRUE) %>%
  # st_as_sf() fails on missing coordinates, so drop (and report) any
  filter(!is.na(latitude), !is.na(longitude)) %>%
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326)

message(glue(
  "VR: {nrow(outcome_list$vr)} of {nrow(vr_raw)} records kept ",
  "(duplicates and missing coordinates dropped)"
))

# ---- Violent crimes ----
outcome_list$crimes <- crimes_raw %>%
  mutate(date = as.Date(ymd_hms(date))) %>%
  # deduplicate on both the row key and the case number
  distinct(unique_key, .keep_all = TRUE) %>%
  distinct(case_number, .keep_all = TRUE) %>%
  filter(!is.na(latitude), !is.na(longitude)) %>%
  rename(unique_id = unique_key) %>%
  select(-case_number) %>%
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326)

message(glue(
  "Crimes: {nrow(outcome_list$crimes)} of {nrow(crimes_raw)} records kept ",
  "(duplicates and missing coordinates dropped)"
))

# ---- Geographic units ----
if (!is.null(hex_res)) {

  # H3 hexagons covering the city. polygon_to_cells() keeps every hex whose
  # center falls inside the union of the block groups.
  geo_units <- census_block_group %>%
    st_union() %>%
    st_as_sf() %>%
    polygon_to_cells(res = hex_res) %>%
    cell_to_polygon(simple = FALSE) %>%
    st_as_sf()

  # ID column passed to extract_mean_kde() in 06_kde.R
  geo_id_col <- "h3_address"

} else {

  # Block groups instead of hexes
  geo_units <- census_block_group
  geo_id_col <- "GEOID"
}

message(glue("Geographic units: {nrow(geo_units)} ({geo_id_col})"))
