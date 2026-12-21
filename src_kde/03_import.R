# Read the raw inputs from raw_data/. Paths are relative to the project root
# (the folder containing the .Rproj file).
#
# Only the columns the KDE needs are read (an ID, the event date, and the
# coordinates). Everything is read as character first and parsed explicitly in
# 04_cleaning.R so the date formats don't depend on readr's type guessing.

# VR victimizations (homicides and non-fatal shootings), one row per victim.
# Dates look like "04/15/2026 03:22:00 PM".
vr_raw <- read_csv(
  "raw_data/vr_data_raw.csv",
  col_types = cols_only(
    unique_id = col_character(),
    date      = col_character(),
    latitude  = col_double(),
    longitude = col_double()
  )
)

# Violent crime incidents. This file is already filtered to the violent primary
# types used in the paper (homicide, robbery, battery, assault excluding simple
# and minor-injury protected-employee assaults, criminal sexual assault).
# Dates look like "2026-05-08T19:17:00Z".
crimes_raw <- read_csv(
  "raw_data/crimes_raw.csv",
  col_types = cols_only(
    unique_key  = col_character(),
    case_number = col_character(),
    date        = col_character(),
    latitude    = col_double(),
    longitude   = col_double()
  )
)

# 2010 Chicago census block groups. Only their outline is used: the union of the
# block groups is the study area that the H3 hexagons are generated over.
census_block_group_raw <- st_read("raw_data/census_block_group.geojson", quiet = TRUE)
