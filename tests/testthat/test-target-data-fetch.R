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
source(file.path(repo_root, "target-data", "get_target_data.R"))

locations <- data.frame(
  abbreviation = c("AK", "AL"),
  location = c("02", "01"),
  location_name = c("Alaska", "Alabama"),
  population = c(733000, 5000000),
  stringsAsFactors = FALSE
)

make_page <- function(n, kind = "hosp") {
  if (n == 0L) {
    if (kind == "hosp") {
      return(data.frame(
        jurisdiction = character(),
        weekendingdate = character(),
        totalconfflunewadm = numeric(),
        stringsAsFactors = FALSE
      ))
    }
    return(data.frame(
      week_end = character(),
      geography = character(),
      percent_visits_influenza = numeric(),
      stringsAsFactors = FALSE
    ))
  }
  if (kind == "hosp") {
    data.frame(
      jurisdiction = rep("AK", n),
      weekendingdate = rep("2025-01-04", n),
      totalconfflunewadm = as.numeric(seq_len(n)),
      stringsAsFactors = FALSE
    )
  } else {
    data.frame(
      week_end = rep("2025-01-04", n),
      geography = rep("Alaska", n),
      percent_visits_influenza = rep(2, n),
      stringsAsFactors = FALSE
    )
  }
}

make_fetcher <- function(hospital_pages, ed_pages, fail_offset = NULL) {
  function(url) {
    offset <- as.integer(sub(".*\\$offset=([0-9]+).*", "\\1", url))
    if (!is.null(fail_offset) && offset == fail_offset) {
      stop("simulated Socrata failure at offset ", offset)
    }
    index <- offset / 1000L + 1L
    if (startsWith(url, "hospital://")) {
      if (index > length(hospital_pages)) list() else hospital_pages[[index]]
    } else {
      if (index > length(ed_pages)) list() else ed_pages[[index]]
    }
  }
}

testthat::test_that("pagination stops on short pages and retrieves every row", {
  fetcher <- make_fetcher(
    list(make_page(1000, "hosp"), make_page(250, "hosp")),
    list(make_page(5, "ed"))
  )
  result <- fetch_flu(
    locations = locations,
    hospital_url = "hospital://endpoint",
    ed_url = "ed://endpoint",
    fetch_page = fetcher
  )

  testthat::expect_equal(nrow(result$final_dat), 1250L)
  testthat::expect_equal(nrow(result$ed_full_data), 5L)
})

testthat::test_that("exact-full final page fetches the following empty page", {
  fetcher <- make_fetcher(
    list(make_page(1000, "hosp"), make_page(1000, "hosp")),
    list(make_page(3, "ed"))
  )
  result <- fetch_flu(
    locations = locations,
    hospital_url = "hospital://endpoint",
    ed_url = "ed://endpoint",
    fetch_page = fetcher
  )

  testthat::expect_equal(nrow(result$final_dat), 2000L)
})

testthat::test_that("pagination has no fixed row ceiling", {
  pages <- lapply(seq_len(31L), function(i) make_page(1000, "hosp"))
  fetcher <- make_fetcher(pages, list(make_page(3, "ed")))
  result <- fetch_flu(
    locations = locations,
    hospital_url = "hospital://endpoint",
    ed_url = "ed://endpoint",
    fetch_page = fetcher
  )

  testthat::expect_equal(nrow(result$final_dat), 31000L)
})

testthat::test_that("a failed page aborts the fetch", {
  fetcher <- make_fetcher(
    list(make_page(1000, "hosp"), make_page(1000, "hosp")),
    list(make_page(3, "ed")),
    fail_offset = 1000
  )

  testthat::expect_error(
    fetch_flu(
      locations = locations,
      hospital_url = "hospital://endpoint",
      ed_url = "ed://endpoint",
      fetch_page = fetcher
    ),
    "simulated Socrata failure"
  )
})
