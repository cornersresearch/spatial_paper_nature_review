# Helper functions for the 07_* and 08_* scripts and paper_figs.R.
#
# Plot styling: the paper's figures were styled with an internal theme
# package (hyperion) that isn't on CRAN. Its two themes used by the paper
# figures are copied below as hype_theme_light() and hype_theme_map(), so the
# figures keep the manuscript's sizing without installing that package. The
# quick diagnostic plots made by the 08_* scripts (plot_cohort_weights(),
# plot_synth_outcomes()) use ggplot2's theme_void() and theme_minimal().

# Plot Themes -------------------------------------------------------------
# Pared-down copies of hyperion's hype_theme_light() and hype_theme_map()
# (hyperion 2.0.0). Sizes, margins, colors and gridlines are unchanged. The
# only change: hyperion's font handling is removed. It checked for the
# center's brand fonts (via systemfonts) and set them on every text element,
# which would error or fall back differently on a reviewer's machine. Fonts
# are instead set by the figure code itself (Times New Roman, as Nature
# requires), and every text element inherits it.

#' Light Theme with Consistent Text Sizing (pared-down hyperion theme)
#'
#' Builds on `ggplot2::theme_light()`, scaling every text element from one
#' `text_size` value: titles 1.5x, axis titles 1x, subtitles, axis text and
#' legend text 0.85x, captions 0.7x. Titles and axis titles are bold, axis
#' and legend text is dark grey, and gridlines are off by default.
#'
#' @param text_size Numeric. Master text size (pts) that all other text sizes
#'   are scaled from. Default `16`, the size the paper's figures use.
#' @param gridlines Logical. If `TRUE`, major and minor gridlines are drawn.
#'   Default `FALSE`.
#'
#' @return A ggplot2 theme object.
#'
#' @examples
#' \dontrun{
#' ggplot(mtcars, aes(mpg, wt)) +
#'   geom_point() +
#'   hype_theme_light() +
#'   theme(text = element_text(family = "Times New Roman"))
#' }
hype_theme_light <- function(text_size = 16, gridlines = FALSE) {

  # Text size hierarchy, all relative to text_size
  title_size      <- text_size * 1.50
  subtitle_size   <- text_size * 0.85
  axis_title_size <- text_size * 1.00
  axis_text_size  <- text_size * 0.85
  legend_size     <- text_size * 0.85
  caption_size    <- text_size * 0.70

  theme_light(
    base_size = text_size,
    base_line_size = text_size / 22,
    base_rect_size = text_size / 22
  ) +
    theme(
      # Titles
      title = element_text(face = "bold"),
      plot.title = element_text(face = "bold", size = title_size),
      plot.subtitle = element_text(face = "italic", size = subtitle_size, lineheight = 1),
      plot.caption = element_text(face = "bold", size = caption_size, color = "grey25"),

      # Axis text and titles
      axis.text.x = element_text(size = axis_text_size, color = "grey25",
                                 margin = margin(t = 10)),
      axis.text.y = element_text(size = axis_text_size, color = "grey25"),
      axis.title.x = element_text(face = "bold", size = axis_title_size,
                                  margin = margin(t = 10)),
      axis.title.y = element_text(face = "bold", size = axis_title_size),
      axis.ticks = element_line(),

      # Legend
      legend.text = element_text(size = legend_size, color = "grey25"),
      legend.title = element_text(face = "bold", size = legend_size),

      # Gridlines
      panel.grid.major = if (gridlines) element_line(colour = "grey25") else element_blank(),
      panel.grid.minor = if (gridlines) element_line(colour = "grey25") else element_blank()
    )
}

#' Map Theme (pared-down hyperion theme)
#'
#' Removes axis titles, axis text, ticks, the panel border and gridlines, for
#' maps. Add it after `hype_theme_light()`, as the paper's map figures do.
#'
#' @return A list holding a ggplot2 theme, which can be added to a plot with `+`.
hype_theme_map <- function() {
  list(
    theme(
      axis.title.x = element_blank(),
      axis.title.y = element_blank(),
      axis.text.x  = element_blank(),
      axis.text.y  = element_blank(),
      axis.ticks   = element_blank(),
      panel.grid   = element_blank(),
      panel.border = element_blank(),
      panel.grid.major = element_blank(),
      panel.grid.minor = element_blank()
    )
  )
}

#' Plot Cohort Synthetic Control Weights
#'
#' Creates a spatial plot of synthetic control weights for a given cohort start time.
#' Treated units are highlighted, and control units are shaded according to their
#' synthetic weights. The function joins weight estimates to spatial geometries and
#' visualizes them using `ggplot2` and `sf`.
#'
#' @param cohort_start_time Numeric or integer value indicating the cohort start time
#'   used to filter both treatment and weight data.
#' @param treatment_control_sf An `sf` object containing both treated and control units
#'   with at least `start_time`, `geometry`, and `cohort` columns.
#' @param weights_long_df A long-format data frame of weights containing `start_time`,
#'   an ID column matching `id_col`, and weight values (`w`).
#' @param id_col Character string specifying the ID column used to join weights to
#'   spatial units.
#' @param chi_map An `sf` object representing the base map (e.g., Chicago boundary or
#'   reference geography layer).
#' @param org Optional label (e.g. the geo group) added to the plot title.
#'
#' @return A `ggplot` object showing spatial distribution of synthetic control weights
#'   for the specified cohort.
#'
#' @examples
#' \dontrun{
#' plot_cohort_weights(
#'   cohort_start_time = 36,
#'   treatment_control_sf = treatment_control_sf,
#'   weights_long_df = weights_long_df,
#'   id_col = "h3_address",
#'   chi_map = chi_map
#' )
#' }
plot_cohort_weights <- function(cohort_start_time, treatment_control_sf, weights_long_df, id_col, chi_map, org = NULL){
  # Extract the treatment hex's and set weights to NA
  treatment_sf <- treatment_control_sf %>%
    filter(start_time == cohort_start_time) %>%
    mutate(w = NA)

  # Extract the cohort weights and drop start time col
  cohort_weights <- weights_long_df %>%
    filter(start_time == cohort_start_time) %>%
    select(-start_time)

  # Join the cohort weights to the hex's to get geometries and filter out 0 weights
  control_sf <- treatment_control_sf %>%
    inner_join(cohort_weights, by = id_col) %>%
    filter(w != 0)

  # Extract cohort name so we can use it in the title
  cohort_name <- treatment_sf %>%
    distinct(cohort) %>%
    pull(cohort)

  if(is.null(org)){
    main <- glue(
      "{cohort_name}: Treated vs Synthetic Control Outcomes"
    )
  } else {
    main <- glue(
      "{toupper(org)} {cohort_name}: Treated vs Synthetic Control Outcomes"
    )
  }

  # Plot cohort weights
  ggplot() +
    geom_sf(data=chi_map) +
    geom_sf(data = control_sf, aes(geometry = geometry, fill = w)) +
    scale_fill_gradient(
      low = "white",
      high = "#EF553F",
      name = "Weight",                      # legend title
      breaks = scales::pretty_breaks(n = 6) # more tick marks
    ) +
    geom_sf(data = treatment_sf, aes(geometry = geometry) , fill = "#4E2A84") +
    theme_void() +
    labs(title = main)

}

#' Plot Treated vs Synthetic Control Outcomes by Cohort
#'
#' Constructs an event-time plot comparing observed treated outcomes
#' against synthetic control outcomes reconstructed from estimated ATT values.
#'
#' The synthetic control trajectory is computed as:
#'
#'   treated outcome - ATT
#'
#' for each event-time period within a treatment cohort.
#'
#' @param cohort_start_time Numeric cohort treatment start time used to
#'   subset ATT estimates and treated units.
#' @param model_df Panel data used in the multisynth model.
#' @param summary_multisynth Output from `summary(multisynth_model)`.
#' @param multisynth_model Fitted `augsynth::multisynth` model object.
#'   Used to retrieve `n_lags`.
#' @param x_col Character name of time column in `model_df`.
#'   Default is `"time"`.
#' @param y_col Character name of outcome column in `model_df`.
#'   Default is `"density"`.
#' @param cohort_col Character name of cohort label column.
#'   Default is `"cohort"`.
#' @param start_time_col Character name of treatment start time column.
#'   Default is `"start_time"`.
#' @param org Optional label (e.g. the geo group) added to the plot title.
#'
#' @return A ggplot object comparing treated and synthetic control outcomes
#'   in event time.
plot_synth_outcomes <- function(
    cohort_start_time,
    model_df,
    summary_multisynth,
    multisynth_model,
    x_col = "time",
    y_col = "density",
    cohort_col = "cohort",
    start_time_col = "start_time",
    org = NULL
) {

  # Convert to symbols
  x_col_sym          <- rlang::sym(x_col)
  y_col_sym          <- rlang::sym(y_col)
  cohort_col_sym     <- rlang::sym(cohort_col)
  start_time_col_sym <- rlang::sym(start_time_col)

  # Construct treated outcome trajectory
  treated_df <- model_df %>%
    filter(!!start_time_col_sym == cohort_start_time) %>%
    mutate(
      event_time = !!x_col_sym - cohort_start_time
    ) %>%
    group_by(event_time) %>%
    summarize(
      outcome = mean(!!y_col_sym, na.rm = TRUE),
      .groups = "drop"
    )

  # Pull ATT estimates for cohort
  att_df <- summary_multisynth$att %>%
    filter(Level == as.character(cohort_start_time)) %>%
    transmute(
      event_time = Time,
      Estimate
    )

  # Reconstruct synthetic control outcome
  plot_df <- att_df %>%
    left_join(treated_df, by = "event_time") %>%
    mutate(
      synthetic_control = outcome - Estimate
    ) %>%
    select(event_time, outcome, synthetic_control) %>%
    tidyr::pivot_longer(
      cols = c("outcome", "synthetic_control"),
      names_to = "Group",
      values_to = "outcome_value"
    ) %>%
    mutate(
      Group = dplyr::case_when(
        Group == "outcome" ~ "Treatment",
        Group == "synthetic_control" ~ "Control"
      )
    ) %>%
    filter(
      event_time >= -multisynth_model$n_lags + 1
    ) %>%
    tidyr::drop_na()

  # Cohort label
  cohort_name <- model_df %>%
    filter(!!start_time_col_sym == cohort_start_time) %>%
    distinct(!!cohort_col_sym) %>%
    pull(!!cohort_col_sym)

  # Dynamic labels
  y_label <- tools::toTitleCase(gsub("_", " ", y_col))

  x_label <- "Time Since Intervention"

  if(is.null(org)){
    main <- glue(
      "{cohort_name}: Treated vs Synthetic Control Outcomes"
    )
  } else {
    main <- glue(
      "{toupper(org)} {cohort_name}: Treated vs Synthetic Control Outcomes"
    )
  }

  # Plot
  ggplot(plot_df) +
    geom_line(
      aes(
        x = event_time,
        y = outcome_value,
        color = Group
      ),
      linewidth = 1
    ) +
    geom_vline(
      xintercept = 0,
      linetype = "dashed"
    ) +
    labs(
      x = x_label,
      y = y_label,
      title = main,
      color = NULL
    ) +
    scale_color_manual(
      values = c(
        "Control" = "#EF553F",
        "Treatment" = "#4E2A84"
      )
    ) +
    theme_minimal()

}

#' Add Reference Event Lines to a Plot
#'
#' Adds one or more dashed vertical reference lines to a ggplot object,
#' with labels placed either inline (rotated text near the top of the
#' panel), below the x-axis (rotated text just under the axis line),
#' in a shared caption below the plot, or omitted entirely.
#'
#' @param p A ggplot object to annotate.
#' @param positions Named numeric vector of x-axis positions, where each
#'   name is used as that line's label (e.g.
#'   `c("COVID-19" = 5, "ARPA" = 20)`).
#' @param color Color of the vertical lines. Default `"red"`.
#' @param label_color Color of the text labels. Default `"black"`.
#' @param size Text label size (used for `"inline"` and `"below_axis"`).
#'   Default `3`.
#' @param label_position Where to place labels: `"inline"`, `"below_axis"`,
#'   `"caption"` or `"none"`. Default `"inline"`.
#' @param family Optional font family name applied to the labels.
#'   Default `NULL` (uses the plot's existing font).
#'
#' @return A ggplot object with reference lines (and labels, depending on
#'   `label_position`) added.
add_event_lines <- function(p,
                            positions,
                            color = "red",
                            label_color = "black",
                            size = 3,
                            label_position = c("inline", "below_axis", "caption", "none"),
                            family = NULL) {

  label_position <- match.arg(label_position)

  # Always draw the vertical lines
  for (label in names(positions)) {
    p <- p +
      geom_vline(
        xintercept = positions[[label]],
        linetype = "dashed",
        color = color
      )
  }

  if (label_position == "inline") {

    for (label in names(positions)) {
      p <- p +
        annotate(
          "text",
          x = positions[[label]],
          y = Inf,
          label = label,
          color = label_color,
          angle = 90,
          hjust = 1.2,
          vjust = -0.5,
          size = size,
          family = family
        )
    }

    p <- p +
      coord_cartesian(clip = "off") +
      theme(plot.margin = margin(t = 20, r = 10, b = 5, l = 5))

  } else if (label_position == "below_axis") {

    for (label in names(positions)) {
      p <- p +
        annotate(
          "text",
          x = positions[[label]],
          y = -Inf,
          label = label,
          color = label_color,
          angle = 90,
          hjust = 1,
          vjust = 1.5,
          size = size,
          family = family
        )
    }

    p <- p +
      coord_cartesian(clip = "off") +
      theme(plot.margin = margin(t = 5, r = 10, b = 25, l = 5))

  } else if (label_position == "caption") {

    caption_text <- glue::glue_collapse(
      glue::glue("{names(positions)}"),
      sep = ", "
    )

    p <- p +
      labs(caption = glue::glue("Dashed lines: {caption_text}"))

    if (!is.null(family)) {
      p <- p +
        theme(plot.caption = element_text(family = family))
    }

  } else if (label_position == "none") {

    p <- p +
      coord_cartesian(clip = "off") +
      theme(plot.margin = margin(t = 5, r = 10, b = 5, l = 5))

  }

  p

}

#' Plot ATT Estimates for a Given Level
#'
#' Creates an event-time ATT plot with confidence intervals
#' from a multisynth summary object. Optionally rescales estimates,
#' optionally overlays dashed reference lines (with labels) for the
#' COVID-19 and ARPA dates, and optionally displays the x-axis as
#' calendar dates instead of months relative to the cohort's start time.
#'
#' @param level Character scalar indicating the ATT level to plot.
#'   Must match a value in `summary_multi$att$Level`. Use `"Average"`
#'   for the average effect; numeric levels represent months and are
#'   required for COVID/ARPA reference lines and for `x_axis = "date"`.
#' @param summary_multi A summary object returned from
#'   `summary(multisynth_model)`.
#' @param org Optional character label. If `NULL`, the level is shown
#'   as a plot title; otherwise it's shown as a subtitle.
#' @param analysis_start_date Date (or string coercible via `ymd()`)
#'   that `level` (in months) is offset from to compute the event's
#'   start date. Required if `show_covid`, `show_arpa`, or
#'   `x_axis = "date"` is used.
#' @param show_covid,show_arpa Logical, add a dashed vertical line (with
#'   label) at the COVID-19 / ARPA reference date. Default `FALSE`.
#' @param covid_date,arpa_date Dates of the reference points.
#' @param text_label_size Size of the COVID/ARPA labels.
#' @param scale_factor Numeric multiplier applied to `Estimate`,
#'   `lower_bound`, and `upper_bound` before plotting. Default `1`.
#' @param label_position Where to place COVID/ARPA labels; see
#'   `add_event_lines()`. Default `"inline"`.
#' @param x_axis `"relative_time"` (months relative to the cohort's start,
#'   the default) or `"date"` (calendar dates; not supported for
#'   `level == "Average"`).
#' @param date_breaks_start,date_breaks_end,date_breaks_by,date_labels_format
#'   Control the date axis when `x_axis = "date"`.
#' @param family Optional font family applied to all plot text.
#'
#' @return A ggplot object.
plot_att_level <- function(level,
                           summary_multi,
                           org = NULL,
                           analysis_start_date = NULL,
                           show_covid = FALSE,
                           show_arpa = FALSE,
                           covid_date = ymd("2020-03-01"),
                           arpa_date = ymd("2022-01-01"),
                           text_label_size = 3,
                           scale_factor = 1,
                           label_position = c("inline", "below_axis", "caption", "none"),
                           x_axis = c("relative_time", "date"),
                           date_breaks_start = NULL,
                           date_breaks_end = NULL,
                           date_breaks_by = "6 months",
                           date_labels_format = "%Y",
                           family = NULL) {

  label_position <- match.arg(label_position)
  x_axis <- match.arg(x_axis)

  # Date axis requires a real start date to anchor to, so it isn't
  # meaningful for the pooled "Average" level
  if (x_axis == "date" && level == "Average") {
    warning("x_axis = 'date' is not supported for level = 'Average'; falling back to 'relative_time'.")
    x_axis <- "relative_time"
  }

  if (x_axis == "date" && is.null(analysis_start_date)) {
    stop("analysis_start_date must be provided when x_axis = 'date'.")
  }

  if (is.null(org)) {
    main <- glue("Start Time: {level}")
  } else {
    sub <- glue(
      glue("Start Time: {level}")
    )
  }

  att_data <- summary_multi$att %>%
    filter(Level == level) %>%
    mutate(
      Estimate = Estimate * scale_factor,
      lower_bound = lower_bound * scale_factor,
      upper_bound = upper_bound * scale_factor
    )

  # Compute cohort start date once, reused for x_axis = "date" and for
  # COVID/ARPA reference line positioning
  start_date <- if (!is.null(analysis_start_date) && level != "Average") {
    ymd(analysis_start_date) + months(as.numeric(as.character(level)) - 1)
  } else {
    NULL
  }

  if (x_axis == "date") {
    att_data <- att_data %>%
      mutate(x_val = start_date + months(round(Time)))
  } else {
    att_data <- att_data %>%
      mutate(x_val = Time)
  }

  # Position of the intervention start line, in whatever units the x-axis is using
  intervention_x <- if (x_axis == "date") start_date else 0

  att_plot <- att_data %>%
    ggplot() +
    geom_hline(yintercept = 0, color = "red") +
    geom_vline(xintercept = intervention_x, linetype = "dashed") +

    geom_line(
      aes(x = x_val, y = Estimate),
      color = "#4E2A84"
    ) +
    geom_ribbon(
      aes(
        x = x_val,
        ymin = lower_bound,
        ymax = upper_bound
      ),
      alpha = 0.2
    ) +
    labs(y = "ATT", x = if (x_axis == "date") "Date" else "Time") +
    hype_theme_light() +
    coord_cartesian(clip = "off") +
    theme(plot.margin = margin(t = 20, r = 10, b = 5, l = 5))

  if (x_axis == "date") {

    breaks_start <- if (!is.null(date_breaks_start)) ymd(date_breaks_start) else min(att_data$x_val, na.rm = TRUE)
    breaks_end <- if (!is.null(date_breaks_end)) ymd(date_breaks_end) else max(att_data$x_val, na.rm = TRUE)
    data_max_date <- max(att_data$x_val, na.rm = TRUE)

    att_plot <- att_plot +
      scale_x_date(
        breaks = seq(breaks_start, breaks_end, by = date_breaks_by),
        labels = function(x) format(x, date_labels_format),
        limits = c(breaks_start, data_max_date)
      )
  }

  if ((show_covid || show_arpa) && level != "Average") {

    if (is.null(analysis_start_date)) {
      stop("analysis_start_date must be provided when show_covid or show_arpa is TRUE.")
    }

    event_positions <- c()

    if (x_axis == "date") {

      if (show_covid) event_positions["COVID-19"] <- covid_date
      if (show_arpa) event_positions["ARPA"] <- arpa_date

    } else {

      if (show_covid) {
        event_positions["COVID-19"] <- time_length(
          interval(start_date, covid_date),
          unit = "months"
        )
      }

      if (show_arpa) {
        event_positions["ARPA"] <- time_length(
          interval(start_date, arpa_date),
          unit = "months"
        )
      }

    }

    att_plot <- add_event_lines(
      att_plot,
      event_positions,
      color = "red",
      label_position = label_position,
      family = family,
      size = text_label_size
    )
  }

  if (is.null(org)) {
    att_plot <- att_plot +
      labs(title = main)
  } else {
    att_plot <- att_plot +
      labs(subtitle = sub)
  }

  if (!is.null(family)) {
    att_plot <- att_plot +
      theme(
        text = element_text(family = family),
        plot.title = element_text(family = family),
        plot.subtitle = element_text(family = family),
        plot.caption = element_text(family = family),
        legend.text = element_text(family = family),
        legend.title = element_text(family = family),
        axis.text.x = element_text(family = family),
        axis.text.y = element_text(family = family)
      )
  }


  att_plot

}

#' Remove Overlapping Geography Across Sequential Cohorts
#'
#' This function enforces strict spatial exclusivity across time-ordered cohorts
#' by iteratively subtracting all previously processed cohort geometries from
#' each subsequent cohort.
#'
#' The result is a set of geometries where:
#'   - each cohort represents only newly treated (previously uncovered) area
#'   - no spatial overlap exists across cohorts in temporal order
#'
#' -----------------------------------------------------------------------------
#' IMPORTANT DATA ASSUMPTIONS
#' -----------------------------------------------------------------------------
#' 1. Input must be an sf object with:
#'    - a valid geometry column
#'    - a numeric column named `start_time`
#'    - a cohort identifier column named `cohort`
#'
#' 2. Each row is assumed to represent a single treatment rollout period.
#'    Multiple polygons associated with the same cohort should generally be
#'    dissolved prior to calling this function.
#'
#' 3. Geometries are transformed to EPSG:4326 before the spatial operations.
#'
#' -----------------------------------------------------------------------------
#' GEOMETRY BEHAVIOR NOTES (CRITICAL)
#' -----------------------------------------------------------------------------
#' - `st_difference()` may split a cohort into multiple disconnected polygon
#'   fragments. These fragments are retained.
#'
#' - Non-area geometries (LINESTRING, POINT) can appear due to topology and
#'   precision artifacts. These are removed using
#'   `st_collection_extract("POLYGON")`.
#'
#' - Empty geometries produced when a cohort is completely contained within
#'   prior treatment geography are dropped from the output.
#'
#' - The algorithm is order-dependent. Earlier cohorts permanently define
#'   exclusion zones for all later cohorts.
#'
#' -----------------------------------------------------------------------------
#' GEO GROUP BEHAVIOR
#' -----------------------------------------------------------------------------
#' If `geo_groups = TRUE`, the input is assumed to contain a single geographic
#' group (the function is called once per group) and the group's org and area
#' labels are carried through. If `geo_groups = FALSE`, all cohorts are treated
#' as belonging to a single intervention sequence and overlap is removed
#' globally according to `start_time`.
#'
#' @param cohort_sf sf object containing cohort geometries.
#' @param geo_groups Logical. If `TRUE`, requires `group_orgs` and
#'   `group_communities` columns in `cohort_sf`.
#'
#' @return An sf object containing non-overlapping cohort geometries ordered by
#'   treatment timing.
remove_prior_overlap <- function(cohort_sf, geo_groups = FALSE) {

  cohort_sf <- cohort_sf %>%
    st_transform(4326) %>%
    st_make_valid() %>%
    arrange(start_time)

  prior_union <- st_sfc(crs = st_crs(cohort_sf))

  result_list <- vector("list", nrow(cohort_sf))

  for (i in seq_len(nrow(cohort_sf))) {

    current_geom <- st_geometry(cohort_sf[i, ]) %>%
      st_sfc(crs = st_crs(cohort_sf))

    if (i == 1) {

      cleaned_geom <- current_geom

    } else {

      cleaned_geom <- st_difference(
        current_geom,
        st_union(prior_union) %>% st_make_valid()
      ) %>%
        st_make_valid() %>%
        st_collection_extract("POLYGON")
    }

    # Drop empty geometries
    if (length(cleaned_geom) == 0 || all(st_is_empty(cleaned_geom))) {
      next
    }


    if(geo_groups){
      result_list[[i]] <- st_sf(
        cohort = cohort_sf$cohort[i],
        start_time = cohort_sf$start_time[i],
        geometry = cleaned_geom,
        group_orgs = unique(cohort_sf$group_orgs),
        group_comms = unique(cohort_sf$group_communities)
      )
    } else{
      result_list[[i]] <- st_sf(
        cohort = cohort_sf$cohort[i],
        start_time = cohort_sf$start_time[i],
        geometry = cleaned_geom

      )
    }

    prior_union <- c(prior_union, cleaned_geom) %>%
      st_sfc(crs = st_crs(cohort_sf))
  }

  purrr::list_rbind(result_list) %>%
    st_as_sf() %>%
    st_make_valid()
}


# Paper Figures Functions -------------------------------------------------
# The functions below (format_demo_table(), build_trend_plot(),
# build_att_heat_map(), build_forest_plot(), build_demo_flextable()) are
# figure/table assembly helpers for paper_figs.R, not general-purpose plotting
# utilities. Each one is written for the specific shape of data built in
# paper_figs.R:
#   - build_trend_plot() reaches directly into the global time_cohort_trend_df,
#     covid_date, and arpa_date objects instead of taking them as arguments
#   - build_att_heat_map() hardcodes h == 300 and expects columns
#     (sig_effect, Estimate, etc.) that only exist because of exactly how
#     geo_group_att_sf is constructed, and draws the global chi_boundary
#   - build_forest_plot() assumes a geo_group faceting variable and an
#     Estimate/lower_bound/upper_bound structure unique to this ATT pipeline
#   - build_demo_flextable() assumes its input has already been run through
#     format_demo_table(), with a first "covariate name" column that should
#     be wider than the rest
# They exist to avoid repeating near-identical VR/Crimes (or per-geo-group)
# plots and tables throughout the figures script.

#' Apply Publication-Ready Covariate Labels and Rounding
#'
#' Recodes covariate names to readable labels, renames columns, and
#' rounds numeric values to one decimal place.
#'
#' @param demo_df A covariate balance table with columns `covariate`, `tx1`,
#'   `tx0_aug`, `tx0_raw` (see build_covariate_balance() in paper_figs.R).
#'
#' @return A formatted tibble ready for export/viewing.
format_demo_table <- function(demo_df) {
  demo_df %>%
    mutate(
      covariate = recode(
        covariate,
        "prop_Jobless16Plus" = "% Unemployed (16+)",
        "prop_Latinx"        = "% Latinx",
        "prop_Males15_29"    = "% Male, Ages 15\u201329",
        "prop_NoHSD"         = "% Without High School Diploma",
        "prop_renterOcc"     = "% Renter-Occupied Housing",
        "prop_Black"         = "% Black",
        "prop_fhh"           = "% Female-Headed Households",
        "prop_HHBelowPov"    = "% Households Below Poverty"
      )
    ) %>%
    rename(
      "Covariate" = covariate,
      "Treated" = tx1,
      "Synthetic Control (Weighted)" = tx0_aug,
      "Control Pool (Unweighted)" = tx0_raw
    ) %>%
    mutate(across(where(is.numeric), ~ round(.x, 1)))
}

#' Build a Time-Cohort Trend Plot for a Single Dataset
#'
#' Creates a line plot of mean KDE density over time, comparing the
#' control pool against the treatment group, for one dataset. Draws
#' fixed COVID-19 and ARPA reference lines on every panel, and
#' optionally adds text labels for those reference lines.
#'
#' @param dataset_label Character string matching a value in the
#'   `dataset` column of `time_cohort_trend_df`.
#' @param show_event_labels Logical, whether to draw the "COVID-19"/
#'   "ARPA" text labels on this panel, in addition to the vertical
#'   reference lines (which are always drawn). Default `FALSE`.
#'
#' @return A ggplot object.
build_trend_plot <- function(dataset_label, show_event_labels = FALSE) {
  
  p <- time_cohort_trend_df %>%
    filter(dataset == dataset_label) %>%
    ggplot() +
    geom_line(aes(x = date, y = tx_density, color = tx_label), linewidth = 1) +
    geom_vline(xintercept = covid_date, linetype = "dashed", color = "black") +
    geom_vline(xintercept = arpa_date, linetype = "dashed", color = "black") +
    scale_color_manual(
      values = c("Control Pool" = "#EF553F", "Treatment" = "#4E2A84"),
      name = "Group"
    ) +
    labs(x = "Date", y = "Mean Density", subtitle = dataset_label) +
    hype_theme_light() +
    coord_cartesian(clip = "off") +
    theme(
      legend.position = "bottom",
      plot.margin = margin(t = 20, r = 10, b = 25, l = 5),
      text = element_text(family = "Times New Roman"),
      legend.text = element_text(family = "Times New Roman"),
      legend.title = element_text(family = "Times New Roman", size = 18),
      plot.subtitle = ggtext::element_textbox_simple(
        face = "bold",
        color = "black",
        size = 14,
        family = "Times New Roman",
        fill = "grey85",
        padding = margin(4, 4, 4, 4),
        margin = margin(b = 8),
        halign = 0.5,
        width = grid::unit(1, "npc")
      )
    ) +
    scale_y_continuous(labels = scales::label_number(accuracy = 1)) +
    scale_x_date(
      breaks = seq(ymd("2010-01-01"), ymd("2026-07-01"), by = "1 year"),
      date_labels = "%Y",
      limits = c(ymd("2010-01-01"), ymd("2026-07-01"))
    )
  
  if (show_event_labels) {
    event_label_df <- tibble(
      date = c(covid_date, arpa_date),
      label = c("COVID-19", "ARPA")
    )
    
    p <- p +
      geom_text(
        data = event_label_df,
        aes(x = date, y = Inf, label = label),
        inherit.aes = FALSE,
        color = "black",
        angle = 90,
        hjust = 1.2,
        vjust = 1.5,
        size = 4,
        family = "Times New Roman"
      )
  }
  
  p
  
}

#' Build an ATT Choropleth Heat Map for a Single Dataset
#'
#' Creates a choropleth map of ATT estimates by geo-group for one dataset,
#' with hatched patterning to indicate statistically significant effects.
#' Many params are hard coded and make rigid assumptions about the input
#' dataset that only work with the way it is built in paper_figs.R.
#'
#' @param dataset_label Character string matching a value in the `dataset`
#'   column of `geo_group_att_sf` (e.g. "Homicides and NFS", "Violent Crimes").
#' @param geo_group_att_sf An `sf` object of ATT estimates by geo-group,
#'   already filtered to the desired `Level`/`Time`/`h` combination.
#' @param plot_title Optional character string for the plot title.
#' @param fill_limits Numeric vector of length 2 giving shared min/max
#'   limits for the fill scale, so multiple maps can share one legend.
#' @param show_north_arrow,show_scale_bar Logical, whether to include the
#'   north arrow / scale bar annotations. Default `TRUE`.
#'
#' @return A ggplot object.
build_att_heat_map <- function(dataset_label,
                               geo_group_att_sf,
                               plot_title = NULL,
                               fill_limits,
                               show_north_arrow = TRUE,
                               show_scale_bar = TRUE) {
  
  p <- geo_group_att_sf %>%
    filter(h == 300 & dataset == dataset_label) %>%
    ggplot() +
    geom_sf(data = chi_boundary) +
    geom_sf_pattern(
      aes(
        geometry = geometry,
        fill = Estimate,
        pattern = sig_effect
      ),
      pattern_fill = "white",
      pattern_color = "black",
      pattern_size = 0.35,
      pattern_density = 0.35,
      pattern_spacing = 0.03,
      pattern_angle = 45,
      color = "grey30"
    ) +
    scale_fill_gradient2(
      low = "#4E2A84",
      mid = "#FFFFFF",
      high = "#EF553F",
      midpoint = 0,
      limits = fill_limits,
      name = "ATT"
    ) +
    scale_pattern_manual(
      values = c("TRUE" = "stripe", "FALSE" = "none"),
      name = "Significant",
      labels = c("TRUE" = "Yes", "FALSE" = "No")
    ) +
    hype_theme_light() +
    hype_theme_map() +
    labs(subtitle = dataset_label) +
    theme(
      text = element_text(family = "Times New Roman"),
      legend.text = element_text(family = "Times New Roman"),
      legend.title = element_text(family = "Times New Roman"),
      plot.subtitle = element_text(family = "Times New Roman")
    )
  
  if (show_scale_bar) {
    p <- p +
      annotation_scale(
        location = "bl", width_hint = 0.3,
        unit_category = "metric", style = "ticks"
      )
  }
  
  if (show_north_arrow) {
    p <- p +
      annotation_north_arrow(
        location = "tr", which_north = "true",
        style = north_arrow_fancy_orienteering()
      )
  }
  
  if (!is.null(plot_title)) {
    p <- p +
      labs(title = plot_title) +
      theme(plot.title = element_text(family = "Times New Roman", face = "bold", size = 18))
  }
  
  p
  
}

#' Build a Forest Plot of ATT by Spatial Bandwidth, Faceted by Geo-Group
#'
#' Creates a forest plot with spatial bandwidth (h) on the x-axis and ATT
#' estimate on the y-axis, faceted by geo-group.
#'
#' @param att_df_forrest Data frame of ATT estimates (geometry already dropped).
#' @param dataset_label Character string matching a value in the `dataset`
#'   column of `att_df_forrest` (e.g. "Homicides and NFS", "Violent Crimes").
#' @param max_h Numeric, only include spatial bandwidths below this value.
#'   Default `Inf` (all bandwidths included).
#' @param label_position Where to place the bandwidth axis labels:
#'   `"top"` or `"bottom"`. Default `"top"`.
#'
#' @return A ggplot object.
build_forest_plot <- function(att_df_forrest, dataset_label, max_h = Inf, label_position = c("top", "bottom")) {
  
  label_position <- match.arg(label_position)
  
  hjust_val <- if (label_position == "top") 0 else 1
  
  att_df_forrest %>%
    filter(dataset == dataset_label & h < max_h) %>%
    ggplot(aes(x = factor(h), y = Estimate)) +
    geom_hline(yintercept = 0, linetype = "dashed") +
    geom_errorbar(
      aes(ymin = lower_bound,
          ymax = upper_bound),
      width = 0.4
    ) +
    geom_point(size = 1.5, color = "#4E2A84") +
    labs(x = NULL, y = "ATT", subtitle = dataset_label) +
    facet_wrap(~ geo_group, nrow = 1) +
    scale_y_continuous(breaks = scales::pretty_breaks(n = 3)) +
    scale_x_discrete(position = label_position) +
    hype_theme_light() +
    theme(
      strip.background = element_rect(fill = "grey85", color = NA),
      strip.text = element_text(color = "black", face = "bold", size = 12),
      axis.text.x = element_text(size = 12, angle = 90, vjust = 0.5, hjust = hjust_val),
      axis.text.y = element_text(size = 12),
      text = element_text(family = "Times New Roman"),
      legend.text = element_text(family = "Times New Roman"),
      legend.title = element_text(family = "Times New Roman"),
      plot.title = element_text(family = "Times New Roman"),
      plot.subtitle = element_text(family = "Times New Roman")
    )
  
}

#' Build a Styled Flextable from a Demo/Balance Table
#'
#' Converts a covariate balance table (as produced by `format_demo_table()`)
#' into a `flextable` sized to a target total width, with the first column
#' (covariate names) given more space than the remaining numeric columns.
#'
#' @param demo_df A formatted demo table (e.g. output of `format_demo_table()`).
#' @param total_width Numeric, total table width in inches. Default `6.5`
#'   (standard usable width on a Letter page with 1" margins).
#'
#' @return A `flextable` object.
build_demo_flextable <- function(demo_df, total_width = 6.5) {
  
  n_cols <- ncol(demo_df)
  
  demo_df %>%
    flextable() %>%
    theme_vanilla() %>%
    font(fontname = "Times New Roman", part = "all") %>%
    fontsize(size = 12, part = "all") %>%
    width(j = 1, width = total_width * 0.35) %>%
    width(j = 2:n_cols, width = (total_width * 0.65) / (n_cols - 1))
  
}
