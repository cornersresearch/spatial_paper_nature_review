

# Check whether crimes or vr data is being used for the kde estimates so we can
# add vr or crimes to the model output dir
if(str_detect(kde_dir, "vr")){
  dataset <- "vr"
} else{
  dataset <- "crimes"
}


# Create a unique directory name using the current system time
sys_time <- format(Sys.time(), "%Y-%m-%d_%H-%M")
output_dir_name <- glue("model_output_{dataset}_{sys_time}_geo_group") %>%
  str_replace(" ", "")

# Glue together output path
full_output_path <- glue("{output_path}/{output_dir_name}")

# Check if the output directory exists, and create it if it doesn't
if (!dir.exists(full_output_path)) {
  dir.create(full_output_path, recursive = TRUE)
}

# Save the geo_groups sf object to the model dir
write_sf(bind_rows(cvi_cohorts_list), glue("{full_output_path}/geo_group.geojson"))
write_sf(treatment_control_sf_combined, glue("{full_output_path}/geo_group_hex.geojson"))


# Get a list of all .csv files
kde_files <- list.files(path = kde_dir, pattern = "\\.csv$", full.names = TRUE)

# Read all .csv files into a list
kde_list <- lapply(kde_files, read_csv)

# Name kde_files
names(kde_list) <- basename(kde_files)

# We aren't testing for temporal sensitivity for the by org models so we filter
# for lambda == 80 by indexing the file names
kde_list_filtered <- kde_list[str_detect(names(kde_list), "lambda_80")]

# Optionally restrict to the spatial bandwidths in h_filter (set in 01_main.R;
# NULL keeps every bandwidth). h is read from the file name as a number, so
# h_filter = 300 can't accidentally match a file like kde_h_3000.
if (!is.null(h_filter)) {
  kde_h <- as.numeric(str_extract(basename(names(kde_list_filtered)), "(?<=kde_h_)\\d+"))
  kde_list_filtered <- kde_list_filtered[kde_h %in% h_filter]

  if (length(kde_list_filtered) == 0) {
    stop("No KDE files in kde_dir match h_filter = ", paste(h_filter, collapse = ", "))
  }
}

# We need to dynamically calculate the number of months between the event end date
# and the earliest start date to set how many post periods get ATT estimates. This is
# set through the n_leads term in the multisynth function
earliest_start_date <- cvi_map %>%
  filter(start_date == min(cvi_map$start_date)) %>%
  distinct(start_date) %>%
  pull(start_date)

# Calculate the number of months since the first start date began (then add 1)
months_since_first_start <- interval(
  earliest_start_date,
  ymd(event_end_date)
) %/% months(1) + 1


for (i in seq_len(length(kde_list_filtered))){

  for (j in seq_len(length(treatment_control_sf_list)) ){

    # Extract model name based on kde file name
    model_spec <- str_replace(names(kde_list_filtered)[[i]], ".csv", "")

    # Extract the current geo_group name
    cur_group <- treatment_control_sf_list[[j]] %>%
      distinct(geo_group) %>%
      drop_na() %>%
      pull(geo_group)

    model_name <- glue("{model_spec}_{str_replace_all(cur_group, ' ', '_')}")

    print(glue("Fitting model on {model_name}"))

    # Build model data frame
    model_df <- kde_list_filtered[[i]] %>%
      inner_join(st_drop_geometry(treatment_control_sf_list[[j]])) %>%
      st_drop_geometry() %>%
      left_join(geo_units_covariates) %>%
      # Drop any hexegons with 0 population
      filter(population != 0) %>%
      arrange(time) %>%
      group_by(!!sym(id_col)) %>%
      mutate(time = row_number(),
             # time 1 is the month of event_start_date, so shift by 1
             date = ymd(event_start_date) %m+% months(time - 1),
             tx = ifelse(time < start_time, 0, 1),
             # Normalize kde by population and convert to square km
             density = density * 10^6 / population * 1e10
      ) %>%
      mutate(tx = replace_na(tx, 0)) %>%
      # Keep only months before the event end date
      filter(date < ymd(event_end_date)) %>%
      ungroup()



    multisynth_kde <- augsynth::multisynth(
      # density ~ tx | disadvantage_score,
      density ~ tx | prop_Jobless16Plus +
        prop_Latinx +
        prop_Males15_29 +
        prop_NoHSD +
        prop_renterOcc +
        prop_Black +
        prop_fhh +
        prop_HHBelowPov ,

      unit = h3_address,
      data = model_df,
      n_leads = months_since_first_start,
      # n_lags = 36,
      time = time,
      verbose = FALSE,
      time_cohort = TRUE,
      nu = 0,
      scm = TRUE,
      fixedeff = TRUE
    )

    print("Saving rds of model object.")

    # Save model output
    saveRDS(object = multisynth_kde,
            file = glue("{full_output_path}/model_{model_name}.rds")
    )

    print("Building model summary.")


    set.seed(seed)

    # Build model summary
    summary_multi <- summary(multisynth_kde, n_boot = n_boot)

    print("Saving model summary.")

    # Save model summary
    saveRDS(object = summary_multi,
            file = glue("{full_output_path}/summary_{model_name}.rds")
    )

    print("Generating model plots.")

    # Extract cohort start times
    cohort_start_dates <- model_df %>%
      distinct(start_time) %>%
      drop_na() %>%
      arrange(start_time) %>%
      pull(start_time)

    # Convert weights to tibble for weight plots
    weights_df <- multisynth_kde$weights %>%
      as_tibble()

    # Rename column names based on the groups for the treated units
    # The grps attribute signals the time just before treatment so we add 1 to it so
    # it matches up with start date in the model_df
    colnames(weights_df) <- as.character(multisynth_kde$grps + 1)

    # Add the h3_address to the weights
    weights_df <- weights_df %>%
      mutate(!!sym(id_col) := row.names(multisynth_kde$weights))

    # Extract the names of the group cols
    group_cols <- weights_df %>%
      names() %>%
      setdiff(id_col)

    # Pivot the group cols longer by start time
    weights_long_df <- weights_df %>%
      pivot_longer(cols = all_of(group_cols), names_to = "start_time", values_to = "w") %>%
      mutate(start_time = as.numeric(start_time))


    # Plot all cohort weight maps
    weight_plots <- map(cohort_start_dates,
                        ~plot_cohort_weights(
                          cohort_start_time = .,
                          treatment_control_sf = treatment_control_sf_list[[j]],
                          weights_long_df = weights_long_df,
                          id_col = id_col,
                          chi_map = chi_map,
                          org = cur_group
                        )
                        )

    # Name weight plots based on cohort
    names(weight_plots) <- glue("weight_map_{cohort_start_dates}")

    # We need to add what orgs and community areas are present in each sub-cohort
    # along with the total number of hexes
    caption_df <- treatment_control_sf_list[[j]]%>%
      st_centroid() %>%
      st_join(cvi_map) %>%
      filter(!is.na(cohort)) %>%
      st_drop_geometry() %>%
      group_by(start_time) %>%
      summarize(
        orgs = str_c(sort(unique(org)), collapse = ", "),
        comms = str_c(sort(unique(community)), collapse = ", "),
        n_hexes = n_distinct(h3_address),
        .groups = "drop"
      )

    # Plot all cohort kde vs synth controls
    kde_plots <- map(cohort_start_dates,
                     ~plot_synth_outcomes(
                       cohort_start_time = .x,
                       model_df = model_df,
                       summary_multisynth = summary_multi,
                       multisynth_model = multisynth_kde,
                       org = cur_group) +
                       labs(caption = glue(
                         "Org(s): {str_wrap(filter(caption_df, start_time == .x) %>% pull(orgs), width = 60)}\n",
                         "Areas(s): {str_wrap(filter(caption_df, start_time == .x) %>% pull(comms), width = 60)}\n",
                         "Start Date: {ymd(event_start_date) + months(.x - 1)}\n",
                         "N hexes: {filter(caption_df, start_time == .x) %>% pull(n_hexes)}"
                       )
                       ) +
                       theme(
                         plot.caption = element_text(hjust = 0, size = 16)
                       )

        )

    # Name weight plots based on cohort
    names(kde_plots) <- glue("kde_plot_{cohort_start_dates}")

    # Create figs sub directory for current model
    dir.create(glue("{full_output_path}/figs/{model_name}"), recursive = TRUE)

    # Save kde plots as png's to a figs sub folder for quick reference
    imap(
      kde_plots,
      ~ggsave(
        filename = glue("{full_output_path}/figs/{model_name}/{.y}.png"),
        plot = .x,
        width = 10, height = 4
      )
    )

    # Save plots as png's to a figs sub folder for quick reference
    imap(
      weight_plots,
      ~ggsave(
        filename = glue("{full_output_path}/figs/{model_name}/{.y}.png"),
        plot = .x,
        width = 6, height = 4
      )
    )

    # Extract levels (start time) from sumamry
    levels <- summary_multi$att %>%
      mutate(numeric_level = as.numeric(Level)) %>%
      arrange(numeric_level) %>%
      distinct(Level) %>%
      pull(Level)

    # If there are only two Levels, that means the particulr org only has one start
    # date. If that is the case we can remove the second level (the average) since
    # it is redundant. We can set levels equal to cohort start dates
    if(length(levels) <= 2){
      levels <- cohort_start_dates
    }

    # Plot ATT's
    att_plot_list <- map(levels,
                         ~ plot_att_level(.x, summary_multi = summary_multi,
                                                  org = cur_group) +
                           theme(axis.text.x = element_text(size = 10),
                                 axis.text.y = element_text(size = 10))
                         )
    # Name ATT plots based on cohort
    names(att_plot_list) <- glue("att_plot_{levels}")

    # Create an ATT plot grid
    att_grid <- wrap_plots(att_plot_list,ncol = 2) +
      plot_layout(axes = "collect") +
      plot_annotation(
        title = cur_group,
        theme = theme(
          plot.title = element_text(
            face = "bold",
            size = 18
          )
        )
      )

    # Add att plot grid to the list
    att_plot_list$att_grid <- att_grid


    # Save plots as png's to a figs sub folder for quick reference
    imap(
      att_plot_list,
      ~ggsave(
        filename = glue("{full_output_path}/figs/{model_name}/{.y}.png"),
        plot = .x,
        width = 6, height = 4
      )
    )

  }
}
