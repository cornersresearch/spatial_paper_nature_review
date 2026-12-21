# Read the input data from data/. Paths are relative to the project folder.
#
# The KDE outcome files are read in the 08_* scripts, which filter them by
# bandwidth before fitting.

# CVI coverage map. This is a SYNTHETIC map (made-up areas, groups and start
# dates) standing in for the real CVI boundaries, which cannot be shared. It
# has one row per coverage area with the program start date already attached;
# in the real data the boundaries and start dates are two tables joined on a
# polygon id.
cvi_map_raw <- read_sf("data/synthetic_cvi_map.geojson")

# 2010 Chicago census block groups
census_block_group_raw <- read_sf("data/census_block_group.geojson")
