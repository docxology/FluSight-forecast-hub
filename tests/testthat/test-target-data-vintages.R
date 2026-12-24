find_repo_root <- function(start = getwd()) {
  path <- normalizePath(start, mustWork = TRUE)
  repeat {
    if (file.exists(file.path(path, ".git"))) {
      return(path)
    }
    parent <- dirname(path)
    if (identical(parent, path)) {
      stop("Could not find repository root")
    }
    path <- parent
  }
}

repo_root <- find_repo_root()
source(file.path(repo_root, "target-data", "get_target_data_hubverse.R"))

location_data <- data.frame(
  abbreviation = "AK",
  location = "02",
  location_name = "Alaska",
  population = 733000,
  stringsAsFactors = FALSE
)

write_target_fixture <- function(dir, latest_saturday) {
  dates <- seq(latest_saturday - 14, latest_saturday, by = "week")
  hospital <- data.frame(
    date = dates,
    location = "02",
    location_name = "Alaska",
    value = c(10, 12, 14),
    weekly_rate = c(1, 1.2, 1.4),
    stringsAsFactors = FALSE
  )
  ed <- data.frame(
    date = dates,
    location = "02",
    location_name = "Alaska",
    value = c(0.01, 0.012, 0.014),
    weekly_rate = c(1, 1.2, 1.4),
    stringsAsFactors = FALSE
  )
  readr::write_csv(hospital, file.path(dir, "target-hospital-admissions.csv"))
  readr::write_csv(ed, file.path(dir, "target-ed-visits-prop.csv"))
}

testthat::test_that("as_of adjustment preserves pre-cutoff dates", {
  testthat::expect_equal(
    adjust_as_of_for_release(as.Date("2025-07-05")),
    as.Date("2025-07-05")
  )
  testthat::expect_equal(
    adjust_as_of_for_release(as.Date("2024-11-23")),
    as.Date("2024-11-23")
  )
  testthat::expect_equal(
    adjust_as_of_for_release(as.Date("2025-07-12")),
    as.Date("2025-07-16")
  )
})

testthat::test_that("post-cutoff reruns are idempotent and duplicate-free", {
  dir <- tempfile("target-data-")
  dir.create(dir)
  write_target_fixture(dir, as.Date("2026-05-16"))

  create_target_data(
    as_of = NULL,
    oracle_include_after = "2024-11-01",
    target_data_path = dir,
    location_data = location_data
  )
  first_bytes <- readBin(
    file.path(dir, "time-series.csv"),
    "raw",
    n = file.info(file.path(dir, "time-series.csv"))$size
  )
  first <- readr::read_csv(file.path(dir, "time-series.csv"), show_col_types = FALSE)

  create_target_data(
    as_of = NULL,
    oracle_include_after = "2024-11-01",
    target_data_path = dir,
    location_data = location_data
  )
  second_bytes <- readBin(
    file.path(dir, "time-series.csv"),
    "raw",
    n = file.info(file.path(dir, "time-series.csv"))$size
  )

  testthat::expect_identical(first_bytes, second_bytes)
  testthat::expect_equal(as.character(unique(first$as_of)), "2026-05-20")
  keys <- paste(first$as_of, first$target, first$target_end_date, first$location)
  testthat::expect_equal(anyDuplicated(keys), 0L)
})

testthat::test_that("pre-cutoff fixtures retain reference-date as_of values", {
  dir <- tempfile("target-data-")
  dir.create(dir)
  write_target_fixture(dir, as.Date("2025-01-11"))

  create_target_data(
    as_of = NULL,
    oracle_include_after = "2024-11-01",
    target_data_path = dir,
    location_data = location_data
  )
  time_series <- readr::read_csv(file.path(dir, "time-series.csv"), show_col_types = FALSE)

  testthat::expect_true(all(as.character(time_series$as_of) == "2025-01-11"))
})
