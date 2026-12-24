#' Resolve a target-truth snapshot for a weekly-summary reference date.
#'
#' Preference order:
#'   1. `--truth_data_path` (an explicit snapshot)
#'   2. `target-data/time-series.csv` for the requested target, using the
#'      latest `as_of` release observable on or before `reference_date`
#'   3. the latest matching file in `auxiliary-data/target-data-archive`
#'      whose vintage date is on or before `reference_date`
#'
#' Rows dated after `reference_date` are always dropped so that a regenerated
#' historical summary cannot include observations that were not yet available.
resolve_truth_snapshot <- function(base_hub_path, reference_date, target,
                                   archive_prefix, explicit_path = NULL) {
  reference_date <- as.Date(reference_date)
  selected_from <- NULL

  if (!is.null(explicit_path) && nzchar(explicit_path)) {
    if (!file.exists(explicit_path)) {
      stop("--truth_data_path does not exist: ", explicit_path, call. = FALSE)
    }
    snapshot <- readr::read_csv(explicit_path, show_col_types = FALSE)
    selected_from <- explicit_path
  } else {
    time_series_path <- file.path(base_hub_path, "target-data", "time-series.csv")
    if (file.exists(time_series_path)) {
      time_series <- readr::read_csv(time_series_path, show_col_types = FALSE)
      time_series <- time_series[time_series$target == target, , drop = FALSE]
      if (nrow(time_series) == 0L) {
        stop("No rows for target '", target, "' in ", time_series_path, call. = FALSE)
      }
      available <- unique(as.Date(time_series$as_of))
      available <- available[!is.na(available) & available <= reference_date]
      if (length(available) == 0L) {
        stop(
          "No target-data vintage for '", target, "' is available on or before ",
          format(reference_date), "; supply --truth_data_path explicitly.",
          call. = FALSE
        )
      }
      as_of <- max(available)
      vintage <- time_series[as.Date(time_series$as_of) == as_of, , drop = FALSE]
      snapshot <- data.frame(
        date = as.Date(vintage$target_end_date),
        location = vintage$location,
        location_name = vintage$location_name,
        value = vintage$observation,
        stringsAsFactors = FALSE
      )
      selected_from <- paste0(time_series_path, " (as_of ", format(as_of), ")")
    } else {
      archive_dir <- file.path(base_hub_path, "auxiliary-data", "target-data-archive")
      files <- list.files(
        archive_dir,
        pattern = paste0("^", archive_prefix, "_[0-9]{4}-[0-9]{2}-[0-9]{2}\\.csv$"),
        full.names = TRUE
      )
      if (length(files) == 0L) {
        stop(
          "No archived truth snapshots for '", archive_prefix, "' were found in ",
          archive_dir, "; supply --truth_data_path explicitly.",
          call. = FALSE
        )
      }
      vintage_dates <- as.Date(sub(
        paste0("^", archive_prefix, "_([0-9-]+)\\.csv$"), "\\1", basename(files)
      ))
      keep <- !is.na(vintage_dates) & vintage_dates <= reference_date
      if (!any(keep)) {
        stop(
          "No archived truth snapshot for '", archive_prefix, "' is available on or before ",
          format(reference_date), "; supply --truth_data_path explicitly.",
          call. = FALSE
        )
      }
      chosen <- files[keep][which.max(vintage_dates[keep])]
      snapshot <- readr::read_csv(chosen, show_col_types = FALSE)
      selected_from <- chosen
    }
  }

  if ("date" %in% names(snapshot)) {
    snapshot$date <- as.Date(snapshot$date)
    snapshot <- snapshot[snapshot$date <= reference_date, , drop = FALSE]
  } else if ("weekendingdate" %in% names(snapshot)) {
    snapshot$weekendingdate <- as.Date(snapshot$weekendingdate)
    snapshot <- snapshot[snapshot$weekendingdate <= reference_date, , drop = FALSE]
  } else {
    stop(
      "Truth snapshot is missing a date column: ", selected_from, call. = FALSE
    )
  }

  if (nrow(snapshot) == 0L) {
    stop(
      "Truth snapshot has no rows observable on or before ",
      format(reference_date), ": ", selected_from, call. = FALSE
    )
  }

  snapshot
}