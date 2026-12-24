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
hospital_script <- file.path(repo_root, "weekly-summaries", "get_weekly_summary.R")
ed_script <- file.path(repo_root, "weekly-summaries", "get_weekly_summary_ed.R")

run_script <- function(script, args, wd) {
  out <- suppressWarnings(system2(
    "Rscript", c(script, args), stdout = TRUE, stderr = TRUE, env = character()
  ))
  status <- attr(out, "status")
  list(status = if (is.null(status)) 0L else as.integer(status), output = out)
}

make_fixture_hub <- function() {
  root <- tempfile("weekly-hub-")
  dir.create(root)

  file.copy(file.path(repo_root, "hub-config"), root, recursive = TRUE)
  dir.create(file.path(root, "auxiliary-data"))
  file.copy(
    file.path(repo_root, "auxiliary-data", "locations.csv"),
    file.path(root, "auxiliary-data", "locations.csv")
  )
  dir.create(file.path(root, "model-metadata"))
  file.copy(
    file.path(repo_root, "model-metadata", "FluSight-ensemble.yml"),
    file.path(root, "model-metadata", "FluSight-ensemble.yml")
  )
  dir.create(file.path(root, "model-output", "FluSight-ensemble"), recursive = TRUE)
  ensemble_files <- list.files(
    file.path(repo_root, "model-output", "FluSight-ensemble"),
    pattern = "\\.csv$",
    full.names = TRUE
  )
  file.copy(
    ensemble_files,
    file.path(root, "model-output", "FluSight-ensemble", basename(ensemble_files))
  )
  dir.create(file.path(root, "target-data"))
  time_series <- data.frame(
    as_of = c("2026-10-21", "2026-10-28", "2026-10-28", "2026-11-04"),
    target = c(
      "wk inc flu hosp",
      "wk inc flu hosp",
      "wk inc flu prop ed visits",
      "wk inc flu prop ed visits"
    ),
    target_end_date = c("2026-10-17", "2026-10-24", "2026-10-24", "2026-10-31"),
    location = c("02", "02", "02", "02"),
    location_name = c("Alaska", "Alaska", "Alaska", "Alaska"),
    observation = c(9, 10, 0.01, 0.02),
    weekly_rate = c(1.23, 1.36, 1.36, 2.73),
    stringsAsFactors = FALSE
  )
  readr::write_csv(
    time_series,
    file.path(root, "target-data", "time-series.csv")
  )
  file.copy(
    file.path(repo_root, "target-data", "target-hospital-admissions.csv"),
    file.path(root, "hospital-truth.csv")
  )
  writeLines("Model\nFluSight-ensemble", file.path(root, "eligible.csv"))

  root
}

testthat::test_that("--help succeeds without local hub files", {
  res <- run_script(hospital_script, "--help", wd = tempdir())
  testthat::expect_equal(res$status, 0L)
  testthat::expect_true(any(grepl("--reference_date", res$output, fixed = TRUE)))

  res_ed <- run_script(ed_script, "--help", wd = tempdir())
  testthat::expect_equal(res_ed$status, 0L)
  testthat::expect_true(any(grepl("--reference_date", res_ed$output, fixed = TRUE)))
})

testthat::test_that("missing required arguments exit nonzero with usage", {
  res <- run_script(hospital_script, character(), wd = tempdir())
  testthat::expect_gt(res$status, 0L)
  testthat::expect_true(any(grepl("Usage:", res$output, fixed = TRUE)))

  res_ed <- run_script(ed_script, "--reference_date 2026-10-31", wd = tempdir())
  testthat::expect_gt(res_ed$status, 0L)
  testthat::expect_true(any(grepl("Usage:", res_ed$output, fixed = TRUE)))
})

testthat::test_that("both scripts generate their three CSV outputs from a fixture hub", {
  testthat::skip_if_not_installed("hubData")
  testthat::skip_if_not_installed("forecasttools")

  root <- make_fixture_hub()
  reference_date <- "2026-10-31"
  eligible <- file.path(root, "eligible.csv")

  hospital_res <- run_script(
    hospital_script,
    c(
      "--reference_date", reference_date,
      "--base_hub_path", root,
      "--eligible_models_path", eligible,
      "--truth_data_path", file.path(root, "hospital-truth.csv")
    ),
    wd = root
  )
  testthat::expect_equal(
    hospital_res$status, 0L,
    info = paste(hospital_res$output, collapse = "\n")
  )

  hospital_dir <- file.path(root, "weekly-summaries", reference_date)
  testthat::expect_true(file.exists(file.path(
    hospital_dir, paste0(reference_date, "_flu_forecasts_data.csv")
  )))
  testthat::expect_true(file.exists(file.path(
    hospital_dir, paste0(reference_date, "_flu_map_data.csv")
  )))
  testthat::expect_true(file.exists(file.path(
    hospital_dir, paste0(reference_date, "_flu_target_hospital_admissions_data.csv")
  )))

  ed_res <- run_script(
    ed_script,
    c(
      "--reference_date", reference_date,
      "--base_hub_path", root,
      "--eligible_models_path", eligible
    ),
    wd = root
  )
  testthat::expect_equal(
    ed_res$status, 0L,
    info = paste(ed_res$output, collapse = "\n")
  )

  ed_dir <- file.path(root, "weekly-summaries", "ED", reference_date)
  testthat::expect_true(file.exists(file.path(
    ed_dir, paste0(reference_date, "_flu_forecasts_data_ed.csv")
  )))
  testthat::expect_true(file.exists(file.path(
    ed_dir, paste0(reference_date, "_flu_map_data_ed.csv")
  )))
  testthat::expect_true(file.exists(file.path(
    ed_dir, paste0(reference_date, "_flu_target_ed_visit_data.csv")
  )))

  ed_truth <- readr::read_csv(
    file.path(ed_dir, paste0(reference_date, "_flu_target_ed_visit_data.csv")),
    show_col_types = FALSE
  )
  testthat::expect_equal(
    max(as.Date(ed_truth$week_ending_date)),
    as.Date("2026-10-24")
  )
  testthat::expect_false(any(ed_truth$value == 0.02))
})

testthat::test_that("truth rows after the reference date are excluded", {
  testthat::skip_if_not_installed("hubData")
  testthat::skip_if_not_installed("forecasttools")

  root <- make_fixture_hub()
  reference_date <- "2026-10-17"
  eligible <- file.path(root, "eligible.csv")
  truth_path <- file.path(root, "ed-truth-later.csv")
  readr::write_csv(
    data.frame(
      date = c("2026-10-10", "2026-10-24"),
      location = c("02", "02"),
      location_name = c("Alaska", "Alaska"),
      value = c(0.005, 0.02),
      stringsAsFactors = FALSE
    ),
    truth_path
  )

  ed_res <- run_script(
    ed_script,
    c(
      "--reference_date", reference_date,
      "--base_hub_path", root,
      "--eligible_models_path", eligible,
      "--truth_data_path", truth_path
    ),
    wd = root
  )
  testthat::expect_equal(
    ed_res$status, 0L,
    info = paste(ed_res$output, collapse = "\n")
  )

  ed_truth <- readr::read_csv(
    file.path(
      root, "weekly-summaries", "ED", reference_date,
      paste0(reference_date, "_flu_target_ed_visit_data.csv")
    ),
    show_col_types = FALSE
  )
  testthat::expect_true(all(as.Date(ed_truth$week_ending_date) <= as.Date(reference_date)))
  testthat::expect_false(any(ed_truth$value == 0.02))
})
