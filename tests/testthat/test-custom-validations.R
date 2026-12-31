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
source(file.path(repo_root, "src", "validations", "R", "cstm_check_tbl_value_max.R"))

validations_lines <- readLines(file.path(repo_root, "hub-config", "validations.yml"))
popn_frac_line <- grep("^[[:space:]]*popn_frac:", validations_lines, value = TRUE)
popn_frac <- as.numeric(sub(".*popn_frac:[[:space:]]*", "", popn_frac_line[1]))

testthat::test_that("plausibility documentation matches the configured fraction", {
  readme <- paste(
    readLines(file.path(repo_root, "model-output", "README.md"), warn = FALSE),
    collapse = "\n"
  )
  expected_pct <- paste0(as.character(popn_frac * 100), "%")
  testthat::expect_true(grepl(expected_pct, readme, fixed = TRUE))
  testthat::expect_false(grepl("30% of the population", readme, fixed = TRUE))
})

testthat::test_that("limit comparison is inclusive", {
  tbl <- data.frame(value = c(99, 100, 101), limit = c(100, 100, 100))
  invalid <- cstm_invalid_rows(tbl)
  testthat::expect_equal(nrow(invalid), 1L)
  testthat::expect_equal(invalid$value, 101)
})

testthat::test_that("hospital bound is inclusive and location-specific", {
  skip_if_not_installed("hubValidations")
  skip_if_not_installed("checkmate")

  locations <- read.csv(file.path(repo_root, "auxiliary-data", "locations.csv"))
  row <- locations[locations$location == "06", , drop = FALSE]
  limit <- popn_frac * row$population[1]

  make_tbl <- function(value) {
    data.frame(
      target = rep("wk inc flu hosp", length(value)),
      output_type = rep("quantile", length(value)),
      location = rep("06", length(value)),
      value = value,
      stringsAsFactors = FALSE
    )
  }

  below_at <- cstm_check_tbl_value_max_popn_frac(
    tbl = make_tbl(c(limit * 0.99, limit)),
    file_path = "test.csv",
    hub_path = repo_root,
    popn_frac = popn_frac,
    targets = list(target = "wk inc flu hosp"),
    output_types = "quantile",
    popn_file_path = "auxiliary-data/locations.csv"
  )
  testthat::expect_true(inherits(below_at, "check_success"))

  above <- cstm_check_tbl_value_max_popn_frac(
    tbl = make_tbl(limit * 1.01),
    file_path = "test.csv",
    hub_path = repo_root,
    popn_frac = popn_frac,
    targets = list(target = "wk inc flu hosp"),
    output_types = "quantile",
    popn_file_path = "auxiliary-data/locations.csv"
  )
  testthat::expect_true(inherits(above, "check_failure"))
})
