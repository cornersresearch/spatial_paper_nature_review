# Install the exact package versions the KDE pipeline was run with,
# including every dependency, as recorded in the renv.lock of the original
# analysis environment (R 4.4.1).
#
# Why every dependency is listed: install.packages() skips a dependency that is
# already installed, even at a different version, and a mix of versions breaks
# packages (e.g. spatstat.explore refusing an older spatstat.geom). Naming all
# 75 packages makes each one install at its recorded version.
#
# Where the versions come from: Posit Public Package Manager keeps a frozen copy
# of CRAN for every business day. Each package is installed from a snapshot date
# on which its recorded version was the current CRAN release. R uses a prebuilt
# binary when one exists for your R version and operating system, and compiles
# from source otherwise.
#
# Packages that ship with R (Matrix, MASS, lattice, nlme, mgcv, rpart, ...) are
# not listed: R 4.4.1 already includes the recorded versions.
#
# Run once, in a fresh R session (Session > Restart R), before 01_main.R.
# Packages are installed into this project's own folder (r_library/), not your
# main R library, so they can't clash with other projects. 01_main.R loads
# packages from the same folder. To start over, delete r_library/ and rerun.

# Use this project's own package folder (r_library/), so its package versions
# can't clash with other projects or with your main R library
lib <- file.path(getwd(), "r_library")
dir.create(lib, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

pinned <- read.csv(strip.white = TRUE, text = "
package,         version,snapshot
glue,              1.8.0,     2025-12-05
tictoc,            1.2.1,     2025-12-05
abind,             1.4-8,     2025-12-05
bit,               4.6.0,     2025-12-05
bit64,             4.6.0-1,   2025-12-05
cli,               3.6.5,     2025-12-05
clipr,             0.8.0,     2025-12-05
cpp11,             0.5.2,     2025-12-05
crayon,            1.5.3,     2025-12-05
curl,              7.0.0,     2025-12-05
DBI,               1.2.3,     2025-12-05
deldir,            2.0-4,     2025-12-05
generics,          0.1.4,     2025-12-05
goftest,           1.2-3,     2025-12-05
iterators,         1.0.14,    2025-12-05
foreach,           1.5.2,     2025-12-05
doParallel,        1.0.17,    2025-12-05
jsonlite,          2.0.0,     2025-12-05
magrittr,          2.0.4,     2025-12-05
pkgconfig,         2.0.3,     2025-12-05
polyclip,          1.10-7,    2025-12-05
prettyunits,       1.2.0,     2025-12-05
proxy,             0.4-27,    2025-12-05
e1071,             1.7-16,    2025-12-05
classInt,          0.4-11,    2025-12-05
R6,                2.6.1,     2025-12-05
rapidjsonr,        1.2.1,     2025-12-05
Rcpp,              1.1.0,     2025-12-05
geometries,        0.2.5,     2025-12-05
jsonify,           1.2.3,     2025-12-05
rlang,             1.1.6,     2025-12-05
lifecycle,         1.0.4,     2025-12-05
sfheaders,         0.4.5,     2025-12-05
geojsonsf,         2.0.5,     2025-12-05
sp,                2.2-0,     2025-12-05
stringi,           1.8.7,     2025-12-05
tensor,            1.5.1,     2025-12-05
timechange,        0.3.0,     2025-12-05
lubridate,         1.9.4,     2025-12-05
tzdb,              0.5.0,     2025-12-05
units,             1.0-0,     2025-12-05
utf8,              1.2.6,     2025-12-05
vctrs,             0.6.5,     2025-12-05
purrr,             1.2.0,     2025-12-05
hms,               1.1.4,     2025-12-05
pillar,            1.11.1,    2025-12-05
progress,          1.2.3,     2025-12-05
stringr,           1.6.0,     2025-12-05
tibble,            3.3.0,     2025-12-05
withr,             3.0.2,     2025-12-05
tidyselect,        1.2.1,     2025-12-05
dplyr,             1.1.4,     2025-12-05
tidyr,             1.3.1,     2025-12-05
vroom,             1.6.7,     2025-12-05
readr,             2.1.6,     2025-12-05
wk,                0.9.4,     2025-12-05
s2,                1.1.9,     2025-12-05
sf,                1.0-23,    2025-12-05
terra,             1.8-93,    2026-03-06
raster,            3.6-32,    2025-12-05
exactextractr,     0.10.1,    2025-12-05
misc3d,            0.9-2,     2026-03-06
spatstat.utils,    3.2-1,     2026-03-06
spatstat.data,     3.1-9,     2025-12-05
spatstat.sparse,   3.1-0,     2025-12-05
spatstat.univar,   3.1-6,     2026-03-06
spatstat.geom,     3.7-0,     2026-03-06
spatstat.random,   3.4-4,     2026-03-06
spatstat.explore,  3.7-0,     2026-03-06
spatstat.model,    3.6-1,     2026-03-06
spatstat.linnet,   3.4-1,     2026-03-06
spatstat,          3.5-1,     2026-03-06
sparr,             2.3-16,    2025-12-05
V8,                8.1.0,     2026-04-15
h3jsr,             1.3.1,     2025-12-05
")

# Installing over a package that is already loaded can fail or leave the old
# version in use, so stop if any of them are loaded
loaded <- intersect(pinned$package, loadedNamespaces())
if (length(loaded) > 0) {
  stop("Restart R with an empty workspace before running this script ",
       "(Session > Clear Workspace, then Session > Restart R). Already loaded: ",
       paste(loaded, collapse = ", "))
}

# One package at a time, in the table's order, each from its own snapshot.
# The table is sorted so every package comes after all the packages it needs.
# That matters when R compiles from source (e.g. on Linux, where there are no
# prebuilt binaries): a package can only be built once its dependencies are
# installed, and some packages from the earlier snapshot need packages from a
# later one (sparr needs the spatstat family, h3jsr needs V8, raster needs
# terra). Dependencies are all listed in the table, so install.packages()
# doesn't need to resolve any itself.
for (i in seq_len(nrow(pinned))) {
  message(sprintf("[%d/%d] %s %s", i, nrow(pinned), pinned$package[i], pinned$version[i]))
  install.packages(
    pinned$package[i],
    lib          = lib,
    repos        = paste0("https://packagemanager.posit.co/cran/", pinned$snapshot[i]),
    dependencies = FALSE,
    quiet        = TRUE
  )
}

# Check that every version installed in r_library/ matches the recorded one
pinned$installed <- vapply(pinned$package, function(p) {
  tryCatch(as.character(packageVersion(p, lib.loc = lib)), error = function(e) NA_character_)
}, character(1))
pinned$match <- !is.na(pinned$installed) &
  package_version(pinned$version) == package_version(ifelse(is.na(pinned$installed), "0.0", pinned$installed))

if (all(pinned$match)) {
  message("All ", nrow(pinned), " packages installed at the recorded versions.")
} else {
  message("These packages are not at the recorded version:")
  print(pinned[!pinned$match, c("package", "version", "installed")], row.names = FALSE)
}
