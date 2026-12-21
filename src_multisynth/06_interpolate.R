# Census block groups do not line up with the hexagons (or with CVI coverage
# boundaries), so this script uses the areal package to interpolate the block
# group ACS counts to the geo units by area weighting, then converts them to
# the proportions used as model covariates.

# Define a list of the extensive values to be interpolated to the target-area level.
# These are counts and therefore must use areal weighting ("aw") interpolation.
extensive_vars <- c(
  "BelowPov", "Black", "White", "familyHH",
  "fhh", "HHBelowPov", "Latinx",
  "Males15_29", "NoHSD",
  "occhousing", "pai", "paiHH",
  "pop25", "population", "PovertyStatus_pop", "povHH",
  "renterOcc", "snap", "snapHH", "Jobless16Plus", "CivLaborForce16Plus"
)

message("Running areal interpolation for geo_units...")

# Validate interpolation assumptions. This checks:
#   - CRS alignment
#   - Overlap between source and target
#   - Presence of required extensive variables
# The function prints TRUE/FALSE diagnostics.
ar_validate(
  source = geo_chi_acs %>% st_transform(26915),
  target = geo_units %>% st_transform(26915),
  varList = extensive_vars,
  method = "aw",
  verbose = TRUE
)

# Perform areal interpolation from census geography to the geo units.
# Extensive variables are summed proportionally by area weights.
geo_units_covariates <- aw_interpolate(
  geo_units %>% st_transform(26915),
  tid = !!sym(id_col),
  source = geo_chi_acs %>% st_transform(26915),
  sid = GEOID,
  weight = "sum",
  output = "sf",
  extensive = extensive_vars
) %>%
  mutate_at(vars(all_of(extensive_vars)), ~ round(.x, 0)) %>%
  st_transform(4326) %>%
  st_drop_geometry()

# Convert to props and select only the prop vars, population, and the geo id
geo_units_covariates <- geo_units_covariates %>%
  mutate(
    # Unemployment rate: unemployed / civilian labor force (see 05_get_acs.R)
    prop_Jobless16Plus = Jobless16Plus / CivLaborForce16Plus,
    prop_Latinx        = Latinx / population,
    prop_Males15_29    = Males15_29 / population,
    prop_NoHSD         = NoHSD / pop25,
    prop_renterOcc     = renterOcc / occhousing,
    prop_Black         = Black / population,
    prop_fhh           = fhh / familyHH,
    prop_HHBelowPov    = HHBelowPov / povHH,

    disadvantage_score = rowMeans(
      pick(c(prop_Latinx, prop_Black, prop_renterOcc, prop_Jobless16Plus, prop_Males15_29)),
      na.rm = TRUE
    )
  ) %>%
  select(
    all_of(c(id_col, "population", "disadvantage_score")),
    starts_with("prop")
  ) %>%
  # Our model will not allow for any NA covariates
  drop_na()
