# Install the exact package versions the spatial synthetic control pipeline was
# run with, including every dependency, as recorded from the working analysis
# environment (R 4.4.1).
#
# Packages are installed into this project's own folder (r_library/), not your
# main R library, so they can't clash with other projects (the KDE pipeline uses
# different versions of some of the same packages). 01_main.R loads packages from
# the same folder. To start over, delete r_library/ and rerun this script.
#
# Why every dependency is listed: install.packages() skips a dependency that is
# already installed, even at a different version, and a mix of versions breaks
# packages. Naming all of them makes each one install at its recorded version.
#
# Where the versions come from: Posit Public Package Manager keeps a frozen copy
# of CRAN for every business day. Each package is installed from a snapshot date
# on which its recorded version was the current CRAN release. R uses a prebuilt
# binary when one exists for your R version and operating system, and compiles
# from source otherwise. The table is in dependency order (each package comes
# after the packages it needs), so source installs also work.
#
# Packages that ship with R (Matrix, MASS, lattice, class, KernSmooth) are not
# listed: R 4.4.1 already includes the recorded versions. augsynth is not on
# CRAN; it is installed from GitHub at the exact commit used, at the end.
#
# Run once, in a fresh R session (Session > Restart R), before 01_main.R.

# Use this project's own package folder (r_library/), so its package versions
# can't clash with other projects or with your main R library
lib <- file.path(getwd(), "r_library")
dir.create(lib, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

pinned <- read.csv(strip.white = TRUE, text = "
package,          version, snapshot
DBI,              1.4.0,   2026-12-17
FNN,              1.1.4.1, 2026-02-12
Formula,          1.2-5,   2026-02-12
R6,               2.6.1,   2026-02-12
RColorBrewer,     1.1-3,   2026-02-12
Rcpp,             1.1.1,   2026-02-12
S7,               0.2.1,   2026-02-12
abind,            1.4-8,   2026-02-12
backports,        1.5.0,   2026-02-12
base64enc,        0.1-6,   2026-02-12
bit,              4.6.0,   2026-02-12
cli,              3.6.6,   2026-05-29
clipr,            0.8.1,   2026-05-29
commonmark,       2.0.0,   2026-02-12
cpp11,            0.5.5,   2026-05-29
crayon,           1.5.3,   2026-02-12
curl,             8.3.0,   2026-12-17
data.table,       1.18.2.1,2026-02-12
digest,           0.6.39,  2026-02-12
evaluate,         1.0.5,   2026-02-12
farver,           2.1.2,   2026-02-12
fastmap,          1.2.0,   2026-02-12
fontBitstreamVera,0.1.1,   2026-02-12
fontLiberation,   0.1.0,   2026-02-12
fs,               2.1.0,   2026-05-29
generics,         0.1.4,   2026-02-12
glue,             1.8.1,   2026-05-29
jpeg,             0.1-11,  2026-02-12
jsonlite,         2.0.0,   2026-02-12
labeling,         0.4.3,   2026-02-12
magrittr,         2.0.5,   2026-05-29
mime,             0.13,    2026-02-12
nanonext,         1.10.4,  2026-12-17
pkgconfig,        2.0.3,   2026-02-12
png,              0.1-9,   2026-03-20
prettyunits,      1.2.0,   2026-02-12
proxy,            0.4-29,  2026-02-12
ps,               1.9.1,   2026-02-12
rapidjsonr,       1.2.1,   2026-02-12
rappdirs,         0.3.4,   2026-02-12
rematch,          2.0.0,   2026-02-12
remotes,          2.5.0,   2026-02-12
rlang,            1.3.0,   2026-12-17
rstudioapi,       0.19.0,  2026-12-17
stringi,          1.8.7,   2026-02-12
sys,              3.4.3,   2026-02-12
utf8,             1.2.6,   2026-02-12
uuid,             1.2-2,   2026-02-12
viridisLite,      0.4.3,   2026-02-12
withr,            3.0.3,   2026-12-17
wk,               0.9.5,   2026-02-12
xfun,             0.57,    2026-05-29
yaml,             2.3.12,  2026-02-12
V8,               8.0.1,   2026-02-12
askpass,          1.2.1,   2026-02-12
bit64,            4.8.6,   2026-12-17
cachem,           1.1.0,   2026-02-12
e1071,            1.7-17,  2026-02-12
fontquiver,       0.2.1,   2026-02-12
geometries,       0.2.5,   2026-02-12
highr,            0.12,    2026-03-20
htmltools,        0.5.9,   2026-02-12
isoband,          0.3.0,   2026-02-12
jsonify,          1.2.3,   2026-02-12
lifecycle,        1.0.5,   2026-02-12
litedown,         0.9,     2026-02-12
lobstr,           1.2.2,   2026-12-17
mirai,            2.7.4,   2026-12-17
osqp,             1.0.0,   2026-03-20
processx,         3.8.6,   2026-02-12
s2,               1.1.9,   2026-02-12
timechange,       0.4.0,   2026-02-12
tinytex,          0.58,    2026-02-12
tzdb,             0.5.0,   2026-02-12
units,            1.0-1,   2026-03-20
xml2,             1.5.2,   2026-02-12
zip,              3.0.2,   2026-12-17
callr,            3.7.6,   2026-02-12
carrier,          0.4.0,   2026-12-17
classInt,         0.4-11,  2026-02-12
fontawesome,      0.5.3,   2026-02-12
gtable,           0.3.6,   2026-02-12
jquerylib,        0.1.4,   2026-02-12
knitr,            1.51,    2026-02-12
lubridate,        1.9.5,   2026-02-12
markdown,         2.0,     2026-02-12
memoise,          2.0.1,   2026-02-12
openssl,          3.0.0,   2026-12-17
sass,             0.4.10,  2026-02-12
scales,           1.4.0,   2026-02-12
sfheaders,        0.4.5,   2026-02-12
systemfonts,      1.3.2,   2026-03-20
vctrs,            0.7.4,   2026-12-17
blob,             1.3.0,   2026-02-12
bslib,            0.10.0,  2026-02-12
conflicted,       1.2.0,   2026-02-12
gdtools,          0.5.0,   2026-03-20
geojsonsf,        2.0.5,   2026-02-12
ggplot2,          4.0.2,   2026-02-12
hms,              1.1.4,   2026-02-12
httr,             1.4.9,   2026-12-17
ids,              1.0.1,   2026-02-12
pillar,           1.11.1,  2026-02-12
purrr,            1.3.0,   2026-12-17
sf,               1.1-0,   2026-03-20
stringr,          1.6.0,   2026-02-12
textshaping,      1.0.5,   2026-03-20
tidyselect,       1.2.1,   2026-02-12
gargle,           1.7.0,   2026-12-17
ggrepel,          0.9.8,   2026-03-20
gridpattern,      1.3.1,   2026-02-12
gridtext,         0.1.6,   2026-03-20
patchwork,        1.3.2,   2026-02-12
progress,         1.2.3,   2026-02-12
ragg,             1.5.1,   2026-03-20
rmarkdown,        2.30,    2026-02-12
selectr,          0.5-1,   2026-02-12
tibble,           3.3.1,   2026-02-12
cellranger,       1.1.0,   2026-02-12
dplyr,            1.2.1,   2026-05-29
forcats,          1.0.1,   2026-02-12
ggpattern,        1.3.1,   2026-03-20
ggtext,           0.1.2,   2026-02-12
googledrive,      2.1.2,   2026-02-12
rematch2,         2.1.2,   2026-02-12
reprex,           2.1.1,   2026-02-12
rosm,             0.3.1,   2026-02-12
rvest,            1.0.5,   2026-02-12
vroom,            1.7.0,   2026-02-12
areal,            0.1.8,   2026-02-12
dtplyr,           1.3.3,   2026-02-12
googlesheets4,    1.1.2,   2026-02-12
readr,            2.2.0,   2026-03-20
readxl,           1.4.5,   2026-02-12
tidyr,            1.3.2,   2026-02-12
tigris,           2.2.1,   2026-02-12
broom,            1.0.12,  2026-02-12
dbplyr,           2.5.1,   2026-02-12
ggspatial,        1.1.10,  2026-02-12
h3jsr,            1.3.1,   2026-02-12
haven,            2.5.5,   2026-02-12
officer,          0.7.3,   2026-02-12
tidycensus,       1.7.5,   2026-02-12
flextable,        0.9.11,  2026-03-20
modelr,           0.1.11,  2026-02-12
tidyverse,        2.0.0,   2026-02-12
")

# augsynth (GitHub) at the commit used for the paper
augsynth_commit <- "7e70072232fe75057aa8b5d7af08c7e1aef53ae8"

# Installing over a package that is already loaded can fail or leave the old
# version in use, so stop if any of them are loaded. rstudioapi is skipped:
# RStudio loads it in every session, so it can't be unloaded, and the pipeline
# doesn't use it (it's only a tidyverse dependency), so installing it while
# loaded is harmless.
loaded <- setdiff(intersect(c(pinned$package, "augsynth"), loadedNamespaces()), "rstudioapi")
if (length(loaded) > 0) {
  stop("Restart R with an empty workspace before running this script ",
       "(Session > Clear Workspace, then Session > Restart R). Already loaded: ",
       paste(loaded, collapse = ", "))
}

# Install one package at a time, in table order, each from its own snapshot.
# Exception: Package Manager has no macOS binaries for gdtools and flextable
# (used only by the figures/tables script). On a Mac they come from CRAN's
# macOS binaries for R 4.4, which are frozen at exactly the recorded versions.
on_mac <- Sys.info()[["sysname"]] == "Darwin"

for (i in seq_len(nrow(pinned))) {
  pkg  <- pinned$package[i]
  repo <- if (on_mac && pkg %in% c("gdtools", "flextable")) {
    "https://cloud.r-project.org"
  } else {
    paste0("https://packagemanager.posit.co/cran/", pinned$snapshot[i])
  }
  message(sprintf("[%d/%d] %s %s", i, nrow(pinned), pkg, pinned$version[i]))
  install.packages(pkg, lib = lib, repos = repo, dependencies = FALSE, quiet = TRUE)
}

# augsynth from GitHub. Its dependencies are all in the table above, so
# nothing else is installed or upgraded.
remotes::install_github(
  paste0("ebenmichael/augsynth@", augsynth_commit),
  lib = lib, dependencies = FALSE, upgrade = "never"
)

# Check that every version installed in r_library/ matches the recorded one
pinned <- rbind(pinned, data.frame(package = "augsynth", version = "0.2.0", snapshot = "GitHub"))
pinned$installed <- vapply(pinned$package, function(p) {
  tryCatch(as.character(packageVersion(p, lib.loc = lib)), error = function(e) NA_character_)
}, character(1))
pinned$match <- !is.na(pinned$installed) &
  package_version(pinned$version) == package_version(ifelse(is.na(pinned$installed), "0.0", pinned$installed))

# augsynth's version number hasn't changed across commits, so also check the commit
augsynth_sha <- tryCatch(suppressWarnings(packageDescription("augsynth", lib.loc = lib)$RemoteSha),
                         error = function(e) NA)
pinned$match[pinned$package == "augsynth"] <- pinned$match[pinned$package == "augsynth"] &&
  identical(augsynth_sha, augsynth_commit)

if (all(pinned$match)) {
  message("All ", nrow(pinned), " packages installed at the recorded versions (augsynth at commit ",
          substr(augsynth_commit, 1, 7), ").")
} else {
  message("These packages are not at the recorded version:")
  print(pinned[!pinned$match, c("package", "version", "installed")], row.names = FALSE)
}