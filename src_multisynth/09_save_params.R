# Saves a plain-text record of the model run (parameters, git commit, package
# versions) into the run's output folder as params.txt.
#
# Source this from 01_main.R right after the 08_* script, in the same R
# session, since it reads the parameters and full_output_path from memory.

if (!exists("full_output_path") || !dir.exists(full_output_path)) {
  stop("full_output_path not found. Source 09_save_params.R from 01_main.R ",
       "right after 08_*, in the same session.")
}

params_file <- file.path(full_output_path, "params.txt")

# The git commit is only recorded when the code is in a git repository. In a
# copy without one (e.g. an unzipped download), git would print an error and
# the commit line would be blank, so check first. FALSE also covers git not
# being installed.
in_git_repo <- isTRUE(tryCatch(
  suppressWarnings(system("git rev-parse --is-inside-work-tree",
                          intern = TRUE, ignore.stderr = TRUE)) == "true",
  error = function(e) FALSE
))

sink(params_file)

# tryCatch/finally makes sure sink() is always closed, even if something below
# errors; otherwise all later console output would keep going to the file
tryCatch({

  cat("Run saved:          ", format(Sys.time()), "\n")
  cat("Output folder:      ", basename(as.character(full_output_path)), "\n")
  cat("Git commit:         ",
      if (in_git_repo) system("git rev-parse HEAD", intern = TRUE) else "unavailable (not a git repository)",
      "\n")
  cat("Uncommitted changes:",
      if (in_git_repo) length(system("git status --porcelain", intern = TRUE)) > 0 else "unknown",
      "\n\n")

  cat("Parameters\n")
  cat("  kde_dir:         ", kde_dir, "\n")
  cat("  dataset:         ", dataset, "\n")
  cat("  fit_geo_groups:  ", fit_geo_groups, "\n")
  cat("  event_start_date:", event_start_date, "\n")
  cat("  event_end_date:  ", event_end_date, "\n")
  cat("  acs_year:        ", acs_year, "\n")
  cat("  hex_res:         ", if (is.null(hex_res)) "NULL (block groups)" else hex_res, "\n")
  cat("  min_post_months: ", min_post_months, "\n")
  cat("  seed:            ", seed, "\n")
  cat("  n_boot:          ", n_boot, "\n")
  cat("  h_filter:        ", if (is.null(h_filter)) "NULL (all bandwidths)" else h_filter, "\n\n")

  cat("Package versions\n")
  cat("  ", R.version.string, "\n")
  for (p in c("augsynth", "osqp", "sf", "h3jsr", "areal")) {
    cat("  ", p, ": ", as.character(packageVersion(p)), "\n", sep = "")
  }

}, finally = sink())

message("Saved params.txt to ", full_output_path)
