
# Chicago 2010 census block groups in WGS84 (EPSG 4326)
census_block_group <- census_block_group_raw %>%
  st_transform(4326)

# Create map of Chicago for plotting purposes
chi_map <- census_block_group %>%
  st_union() %>%
  st_as_sf()

# clean CVI Map
# start_date is our best estimate as to when outreach work started for the
# given CVI coverage area. With the real data, this step also joins in the
# start dates and drops a few programs from the analysis (e.g. one that does
# not do street outreach).
cvi_map <- cvi_map_raw %>%
  st_transform(4326) %>%
  mutate(start_date = ymd(start_date)) %>%
  # Filter for CVI that has been active during the analysis period
  filter(start_date <= ymd(event_end_date)) %>%
  select(org, community, start_date, program_type, geo_group) %>%
  mutate(community = str_to_title(community),
         # convert start dates to the start of the year they start in, since
         # the reported start dates arrive with a long, unreliable lag
         start_date = floor_date(start_date, unit = "year")
         )

# Create a map of all CVI in the analysis period to limit the donor pool
# to untreated areas
unified_cvi <- cvi_map %>%
  st_union() %>%
  st_as_sf() %>%
  st_make_valid() %>%
  mutate(treated = TRUE)

# Calculate hex tessellations if a hex tessellation resolution is specified in main
if(!is.null(hex_res)){
  chi_hex_sf <- census_block_group %>%
    st_union() %>%
    st_as_sf() %>%
    polygon_to_cells(res = hex_res) %>%        # returns H3 indexes
    cell_to_polygon(simple = FALSE) %>%  # convert to hex geometries
    st_as_sf()

  # Set geo_units to hex tessellations if a resolution is specified
  geo_units <- chi_hex_sf

  # ID column for the geo units, used throughout the 06-08 scripts
  id_col <- "h3_address"

} else{

  # If hex tessellation is set to NULL, set the block groups as the geo_units
  geo_units <- census_block_group

  # ID column for the geo units, used throughout the 06-08 scripts
  id_col <- "GEOID"
}
