#' Archive FluSight target Data 
#' Read recent FluSight Target data and write to archive
#'

get_vintage <- function(dates, dataset_name) {
  if (length(dates) == 0L) {
    stop("Cannot determine archive vintage for ", dataset_name, ": no dates found.")
  }
  dates <- as.Date(dates)
  if (all(is.na(dates))) {
    stop("Cannot determine archive vintage for ", dataset_name, ": all dates are missing.")
  }
  max(dates, na.rm = TRUE)
}

archive_target_data <- function(target_data, ed_target_data,
                                archive_dir = "./auxiliary-data/target-data-archive") {
  # Derive each vintage from its own dataset before writing anything.
  hospital_vintage <- get_vintage(target_data$date, "hospital admissions")
  ed_vintage <- get_vintage(ed_target_data$date, "ED visits")

  dir.create(archive_dir, showWarnings = FALSE, recursive = TRUE)

  archive_data <- sprintf(
    file.path(archive_dir, "target-hospital-admissions_%s.csv"),
    hospital_vintage
  )
  ed_archive_data <- sprintf(
    file.path(archive_dir, "target-ed-visits-prop_%s.csv"),
    ed_vintage
  )

  write.csv(target_data, file = archive_data, row.names = FALSE)
  write.csv(ed_target_data, file = ed_archive_data, row.names = FALSE)

  invisible(list(hospital = archive_data, ed = ed_archive_data))
}

main <- function() {
  target_data <- read.csv(file = "https://raw.githubusercontent.com/cdcepi/FluSight-forecast-hub/main/target-data/target-hospital-admissions.csv")
  ed_target_data <- read.csv(file = "https://raw.githubusercontent.com/cdcepi/FluSight-forecast-hub/main/target-data/target-ed-visits-prop.csv")
  archive_target_data(target_data, ed_target_data)
}

if (sys.nframe() == 0L) {
  main()
}


