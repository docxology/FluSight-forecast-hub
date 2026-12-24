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
source(file.path(
  repo_root,
  "auxiliary-data",
  "target-data-archive",
  "archive_target_data.R"
))

testthat::test_that("each archive filename uses its own dataset's latest date", {
  archive_dir <- tempfile("archive-")
  dir.create(archive_dir)

  hospital <- data.frame(
    date = c("2025-12-20", "2026-01-03"),
    location = c("02", "02"),
    value = c(10, 12)
  )
  ed <- data.frame(
    date = c("2025-12-20", "2026-01-10"),
    location = c("02", "02"),
    value = c(0.01, 0.012)
  )

  paths <- archive_target_data(hospital, ed, archive_dir = archive_dir)

  testthat::expect_true(
    file.exists(file.path(archive_dir, "target-hospital-admissions_2026-01-03.csv"))
  )
  testthat::expect_true(
    file.exists(file.path(archive_dir, "target-ed-visits-prop_2026-01-10.csv"))
  )
  testthat::expect_equal(
    basename(paths$ed),
    "target-ed-visits-prop_2026-01-10.csv"
  )
})

testthat::test_that("missing dates abort without writing output", {
  archive_dir <- tempfile("archive-")
  dir.create(archive_dir)

  hospital <- data.frame(date = as.Date(c(NA, NA)), value = c(1, 2))
  ed <- data.frame(date = as.Date(c("2026-01-10")), value = c(0.01))

  testthat::expect_error(
    archive_target_data(hospital, ed, archive_dir = archive_dir),
    "all dates are missing"
  )
  testthat::expect_length(list.files(archive_dir), 0L)

  empty <- data.frame(date = as.Date(character()), value = numeric())
  testthat::expect_error(
    archive_target_data(empty, ed, archive_dir = archive_dir),
    "no dates found"
  )
  testthat::expect_length(list.files(archive_dir), 0L)
})
