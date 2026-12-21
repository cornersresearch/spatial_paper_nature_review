# Write one CSV per h x lambda combo for the current dataset to
# kde_output/<dataset>/.
#
# The folder and file names are fixed (no timestamps) so the synthetic control
# code can point at a stable path. That code works out the dataset from whether
# the folder name contains "vr", and the bandwidths from the file names.
# Re-running the pipeline overwrites these files.

dataset_output_path <- glue("{output_path}/{dataset}")

if (!dir.exists(dataset_output_path)) {
  dir.create(dataset_output_path, recursive = TRUE)
}

geo_suffix <- if (!is.null(hex_res)) glue("_hex_res_{hex_res}") else ""

walk2(
  density_list,
  names(density_list),
  ~ write_csv(.x, glue("{dataset_output_path}/kde_{.y}{geo_suffix}.csv"))
)

message(glue("{dataset}: wrote {length(density_list)} file(s) to {dataset_output_path}/"))
