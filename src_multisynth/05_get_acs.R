# This script builds the block group demographic covariates from the American
# Community Survey (ACS 5-year, 2014-2018; acs_year in 01_main.R).
#
# FOR REVIEWERS: querying the Census API needs a (free) Census API key, so this
# package ships the finished table as data/cook_acs.csv and reads it in at the
# bottom of this script. The commented-out code below is exactly how that table
# was built. To rebuild it yourself:
#   1. get a key at https://api.census.gov/data/key_signup.html and run
#      tidycensus::census_api_key("YOUR_KEY", install = TRUE)
#   2. install tidycensus and add library(tidycensus) to 01_main.R
#   3. uncomment the code below and delete the read_csv() line at the bottom
#
# Each category of queries is done separately which is a legacy of the CP4P
# synthetic control method (SCM) repo. Given how uninformative the ACS variable
# names are (such as B01001.009 being all males 15-17), this keeps those
# variables straight as they are renamed in each step.
#### Note: Demographic variables will be normalized by population, but the population
#### for each variable is different. For example, population below poverty is the
#### count of people below the poverty line for a particular census tract and has
#### the census variable B17021_002. It may seem confusing to then see a variable
#### called total poverty status population denoted as B17021_001. The variable ending
#### in 001 though is just the total number of people asked about that question.
#### Each variable has a corresponding normalzing variable that typically ends in
#### 001.

# ---- Census API code (commented out; see note above) ------------------------

# Vector for variabels for men 15-29. This query is one of the more involved since
# it involves summarizing multiple different variables.
# males15_29_vars <- c(
#   "B01001_006", # Males 15-17
#   "B01001_007", # Males 18-19
#   "B01001_008", # Males 20
#   "B01001_009", # Males 21
#   "B01001_010", # Males 22-24
#   "B01001_011" # Males 25-29
# )

# Read in males 15-29.
# geo_males15_29 <- get_acs(
#   geography = "block group", state = "IL", county = "031", year = acs_year,
#   variables = males15_29_vars,
#   survey = "acs5") %>%
#   group_by(GEOID, NAME) %>%
#   summarize(Males15_29 = sum(estimate))


# Unemployment rate, 16 and up ------------------------------------------------
# The covariate prop_Jobless16Plus (built in 06_interpolate.R) is the standard
# unemployment rate:

#   prop_Jobless16Plus = Jobless16Plus / CivLaborForce16Plus
#                      = unemployed / civilian labor force       (B23025_005 / B23025_003)

# Table B23025 (Employment Status for the Population 16 Years and Over):
#   _001 Total, 16 and over
#   _002   In labor force
#   _003     Civilian labor force   <- denominator
#   _004       Employed
#   _005       Unemployed           <- numerator
#   _006     Armed Forces
#   _007   Not in labor force

# The denominator is the civilian labor force (_003), not everyone 16 and over
# (_001). Dividing by _001 would put retirees, students and caregivers, who are
# not looking for work, into the denominator, so areas with older or student
# populations would look less unemployed even with the same job market.

# The variable name "Jobless16Plus" is kept so the covariate name
# (prop_Jobless16Plus) stays the same downstream, but it now counts the
# unemployed, not people out of the labor force. Employment status is only
# queried in total (not by gender), since that is what is available at the
# block group level.

# Numerator: unemployed people 16 and up (in the civilian labor force and
# actively looking for work)
# df_jobless16_plus <- get_acs(
#   geography = "block group",
#   state = "IL",
#   county = "031",
#   year = acs_year,
#   variables = c(
#     "B23025_005" # Unemployed, civilian labor force 16+
#   ),
#   survey = "acs5"
# ) %>%
#   group_by(GEOID, NAME) %>%
#   summarize(Jobless16Plus = sum(estimate))

# Denominator: civilian labor force 16 and up (employed + unemployed).
# df_civ_labor_force16_plus <- get_acs(
#   geography = "block group",
#   state = "IL",
#   county = "031",
#   year = acs_year,
#   variables = c(
#     "B23025_003" # Civilian labor force 16+
#   ),
#   survey = "acs5"
# ) %>%
#   group_by(GEOID, NAME) %>%
#   summarize(CivLaborForce16Plus = sum(estimate))

# Vector for education variables. These variables indicate the highest educational
# attainment of an individual. The `estimate` returned from get_acs is the total
# population of each attainment level. These are only applied to individuals 25
# years and older.
# edu_vars <- c(
#   "B15003_002", # No School
#   "B15003_003", # Nursery School
#   "B15003_004", # Kindergarten
#   "B15003_005", # Grade 1
#   "B15003_006", # Grade 2
#   "B15003_007", # Grade 3
#   "B15003_008", # Grade 4
#   "B15003_009", # Grade 5
#   "B15003_010", # Grade 6
#   "B15003_011", # Grade 7
#   "B15003_012", # Grade 8
#   "B15003_013", # Grade 9
#   "B15003_014", # Grade 10
#   "B15003_015", # Grade 11
#   "B15003_016" # Grade 12 (but no diploma)
# )

# This query brings in the education variables and summarizes all that have less
# than a high school diploma that are 25 or older.
# df_noHSD <- get_acs(
#   geography = "block group", state = "IL", county = "031", year = acs_year,
#   variables = edu_vars,
#   survey = "acs5"
# ) %>%
#   group_by(GEOID, NAME) %>%
#   summarize(NoHSD = sum(estimate))

# These variables  do not need to be summarized so they are all read in on the
# same query. This vector also assigns the new names for each vector that are changed
# with the query.
# census_vars <- c(
#   population = "B01003_001", # Population total
#   fhh = "B11005_007", # Female-Headed Households
#   familyHH = "B11005_003", # Family Households total
#   pop25 = "B15003_001", # Population 25 and over total
#   Latinx = "B03003_003", # Latinx population
#   PovertyStatus_pop = "B17021_001", # Population asked about poverty status (denom)
#   BelowPov = "B17021_002", # Below Poverty
#   povHH = "B17017_001", # Households asked about poverty status (denom)
#   HHBelowPov = "B17017_002", # Households Below Poverty
#   snapHH = "B22010_001", # Households asked about snap (denom)
#   snap = "B22010_002", # Households receiving SNAP
#   paiHH = "B19057_001", # Households asked about PAI (denom)
#   pai = "B19057_002", # Public Assistance Income Households
#   occhousing = "B25003_001", # Occupied Housing total (denom)
#   renterOcc = "B25003_003", # Renter-Occupied Housing
#   Black = "B02009_001", # Black Population
#   White = "B02001_002" # White population
# )

# Read in the remaining variables.
# df_vars <- get_acs(
#   geography = "block group", variables = census_vars,
#   state = "IL", county = "031", year = acs_year,
#   survey = "acs5"
# ) %>%
#   select(-moe) %>%
#   spread(variable, estimate)

# Combine all ACS variables into one block group table
# cook_acs <- geo_males15_29 %>%
#   left_join(df_vars) %>%
#   left_join(df_noHSD) %>%
#   left_join(df_jobless16_plus) %>%
#   left_join(df_civ_labor_force16_plus)

# Save the table that ships with this package
# write_csv(cook_acs, "data/cook_acs.csv")

# ---- Read the pre-built ACS table --------------------------------------------
# GEOID is read as text so it matches the block group GEOIDs (read as a number,
# the 12-digit IDs would not join).
cook_acs <- read_csv("data/cook_acs.csv", col_types = cols(GEOID = col_character()))

# Add ACS data to Chicago block groups
geo_chi_acs <- census_block_group %>%
  left_join(cook_acs, by = "GEOID")
