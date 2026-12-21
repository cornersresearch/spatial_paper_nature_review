#' Extract mean spatiotemporal kernel density by geographic unit
#'
#' Computes the mean value of a spatiotemporal kernel density estimate (STKDE)
#' within each polygon in a supplied set of geographic units for a given time point.
#' The function converts the density surface from a spatstat pixel image (im)
#' to a terra SpatRaster and then performs zonal extraction using exactextractr,
#' which accounts for partial pixel coverage at polygon boundaries.
#'
#' This is a function (rather than inline code) because it is called once per
#' mid-month time point for every h x lambda fit (see 06_kde.R).
#'
#' @param stkde_fit A fitted spatiotemporal kernel density object produced by
#'   sparr::spattemp.density. Must contain a list of pixel images in $z
#'   indexed by time.
#' @param geo_units An sf object containing polygon geometries (e.g., H3
#'   hexagons or census block groups) over which mean densities will be calculated.
#' @param geo_id_col A character string specifying the column name in
#'   geo_units that uniquely identifies each geographic unit.
#' @param t A numeric value indicating the time index to extract from
#'   stkde_fit$z. Must match one of the available time keys.
#' @param crs The projected CRS the KDE was fit in. Defaults to 26971
#'   (NAD83 / Illinois East, meters), which is what 05_kde_data_prep.R uses.
#'
#' @details
#' The density surface at time t is extracted as a spatstat im object and converted
#' to a raster using an xyz representation to preserve the correct spatial orientation
#' (converting the im matrix directly transposes it). Input geometries are
#' transformed to the same CRS as the raster.
#'
#' Mean density values are computed using exactextractr::exact_extract, which performs
#' area-weighted extraction and correctly handles partial cell overlaps along polygon
#' boundaries. Pixels outside the observation window are NA and are ignored.
#'
#' @return A tibble with one row per geographic unit containing the geographic unit
#'   identifier, the time index, and the mean kernel density value.
#'
#' @examples
#' \dontrun{
#' extract_mean_kde(
#'   stkde_fit  = stkde_fit_data,
#'   geo_units  = geo_units,
#'   geo_id_col = "h3_address",
#'   t          = 15
#' )
#' }
extract_mean_kde <- function(stkde_fit, geo_units, geo_id_col, t, crs = 26971) {

  # Extract the im object for the given time point
  im_t <- stkde_fit$z[[as.character(t)]]

  # Convert im to an xyz data frame (avoids matrix transposition issues),
  # then to a terra SpatRaster with the CRS the KDE was fit in
  r <- terra::rast(
    as.data.frame(im_t),
    type = "xyz",
    crs  = st_crs(crs)$wkt
  )

  # Project geo units to match the raster
  geo_units <- st_transform(geo_units, crs)

  # Area-weighted mean density per geographic unit, ignoring NA pixels
  # (NAs are outside the observation window, not missing data)
  vals <- exactextractr::exact_extract(
    r,
    geo_units,
    fun      = "mean",
    progress = FALSE
  )

  # Return a tidy data frame with the geo id, time, and density
  tibble(
    "{geo_id_col}" := geo_units[[geo_id_col]],
    time            = t,
    density         = vals
  )
}
