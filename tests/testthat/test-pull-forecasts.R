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
baselines_script <- file.path(repo_root, "auxiliary-data", "pull-flusight-baselines.R")
ensembles_script <- file.path(repo_root, "auxiliary-data", "pull-flusight-ensembles.R")
source(baselines_script)

fake_download_ok <- function(url, destfile, method) {
  writeLines("a,b\n1,2", destfile)
  0L
}

fake_download_fail <- function(url, destfile, method) {
  1L
}

testthat::test_that("all-pass run succeeds and records passing results", {
  dir <- tempfile("pull-forecasts-")
  dir.create(dir)
  old_wd <- setwd(dir)
  on.exit(setwd(old_wd), add = TRUE)

  res <- pull_flusight_baselines(
    current_ref_date = as.Date("2025-01-11"),
    download_file = fake_download_ok,
    validate_submission = function(hub_path, file_path) list(status = "pass", message = NULL)
  )

  testthat::expect_true(res$all_passed)
  testthat::expect_true(all(vapply(res$validation_results, function(x) x$status == "pass", logical(1))))
  testthat::expect_true(file.exists(file.path(
    "model-output", "FluSight-baseline", "2025-01-11-FluSight-baseline.csv"
  )))
})

testthat::test_that("failed downloads and validations fail closed", {
  dir <- tempfile("pull-forecasts-")
  dir.create(dir)
  old_wd <- setwd(dir)
  on.exit(setwd(old_wd), add = TRUE)

  download_failure <- pull_flusight_baselines(
    current_ref_date = as.Date("2025-01-11"),
    download_file = fake_download_fail,
    validate_submission = function(hub_path, file_path) list(status = "pass", message = NULL)
  )
  testthat::expect_false(download_failure$all_passed)
  testthat::expect_true(all(
    vapply(download_failure$validation_results, function(x) x$status == "error", logical(1))
  ))
  testthat::expect_length(
    list.files(file.path("model-output", "FluSight-baseline"), pattern = "\\.csv$"),
    0L
  )

  validation_failure <- pull_flusight_baselines(
    current_ref_date = as.Date("2025-01-11"),
    download_file = fake_download_ok,
    validate_submission = function(hub_path, file_path) list(status = "fail", message = "bad")
  )
  testthat::expect_false(validation_failure$all_passed)
  testthat::expect_true(all(
    vapply(validation_failure$validation_results, function(x) x$status == "fail", logical(1))
  ))
})

testthat::test_that("main writes the diagnostic report and exits nonzero on failures", {
  dir <- tempfile("pull-forecasts-")
  dir.create(dir)

  run_main <- function(call) {
    script <- tempfile(fileext = ".R")
    writeLines(c(
      sprintf("source(%s)", deparse(baselines_script)),
      call
    ), script)
    status <- system2("Rscript", script, stdout = FALSE, stderr = FALSE)
    status
  }

  all_pass_status <- withr::with_dir(dir, run_main(
    "main(function() list(messages = c('### Validation Results', 'passed'), all_passed = TRUE))"
  ))
  testthat::expect_equal(as.integer(all_pass_status), 0L)
  testthat::expect_true(file.exists(file.path(dir, "validation_result.md")))

  failure_status <- withr::with_dir(dir, run_main(
    "main(function() list(messages = c('### Validation Results', 'failed'), all_passed = FALSE))"
  ))
  testthat::expect_gt(as.integer(failure_status), 0L)

  unlink(file.path(dir, "validation_result.md"))
  unexpected_status <- withr::with_dir(dir, run_main(
    "main(function() stop('unexpected boom'))"
  ))
  testthat::expect_gt(as.integer(unexpected_status), 0L)
  report <- readLines(file.path(dir, "validation_result.md"), warn = FALSE)
  testthat::expect_true(any(grepl("Script failed unexpectedly", report)))
})

testthat::test_that("ensemble ingestion also fails closed", {
  env <- new.env(parent = globalenv())
  sys.source(ensembles_script, envir = env)

  dir <- tempfile("pull-forecasts-")
  dir.create(dir)
  old_wd <- setwd(dir)
  on.exit(setwd(old_wd), add = TRUE)

  res <- env$pull_flusight_ensembles(
    current_ref_date = as.Date("2025-01-11"),
    download_file = fake_download_ok,
    validate_submission = function(hub_path, file_path) list(status = "pass", message = NULL)
  )
  testthat::expect_true(res$all_passed)

  failed <- env$pull_flusight_ensembles(
    current_ref_date = as.Date("2025-01-11"),
    download_file = fake_download_fail,
    validate_submission = function(hub_path, file_path) list(status = "pass", message = NULL)
  )
  testthat::expect_false(failed$all_passed)
})

testthat::test_that("ensemble pull list includes every documented ensemble type", {
  env <- new.env(parent = globalenv())
  sys.source(ensembles_script, envir = env)

  ensemble_types <- eval(formals(env$pull_flusight_ensembles)$ensemble_types)
  documented <- c(
    "FluSight-ensemble",
    "FluSight-lop_norm",
    "FluSight-trained_mean",
    "FluSight-trained_med",
    "FluSight-baseline_cat",
    "FluSight-equal_cat",
    "FluSight-ens_q_cat"
  )

  testthat::expect_true("FluSight-equal_cat" %in% ensemble_types)
  testthat::expect_setequal(ensemble_types, documented)

  header <- paste(readLines(ensembles_script, warn = FALSE)[1:8], collapse = "\n")
  for (type in documented) {
    testthat::expect_true(grepl(type, header, fixed = TRUE), info = type)
  }
})
