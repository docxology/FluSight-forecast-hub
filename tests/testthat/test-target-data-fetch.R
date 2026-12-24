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

make_page <- function(n, kind = "hosp", start = 1L) {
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
  idx <- start + seq_len(n) - 1L
  if (kind == "hosp") {
    data.frame(
      jurisdiction = sprintf("S%05d", idx),
      weekendingdate = rep("2025-01-04", n),
      totalconfflunewadm = as.numeric(seq_len(n)),
      stringsAsFactors = FALSE
    )
  } else {
    data.frame(
      week_end = rep("2025-01-04", n),
      geography = sprintf("State %05d", idx),
      percent_visits_influenza = rep(2, n),
      stringsAsFactors = FALSE
    )
  }
}

make_pages <- function(sizes, kind) {
  starts <- cumsum(c(1L, utils::head(sizes, -1L)))
  Map(function(n, start) make_page(n, kind, start), sizes, starts)
}

make_fetcher <- function(hospital_pages, ed_pages, fail_offset = NULL) {
  urls <- character()
  fetch <- function(url) {
    urls <<- c(urls, url)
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
  list(fetch = fetch, urls = function() urls)
}

testthat::test_that("pagination stops on short pages and retrieves every row", {
  fetcher <- make_fetcher(
    make_pages(c(1000L, 250L), "hosp"),
    make_pages(c(5L), "ed")
  )
  result <- fetch_flu(
    locations = locations,
    hospital_url = "hospital://endpoint",
    ed_url = "ed://endpoint",
    fetch_page = fetcher$fetch
  )

  testthat::expect_equal(nrow(result$final_dat), 1250L)
  testthat::expect_equal(nrow(result$ed_full_data), 5L)
})

testthat::test_that("exact-full final page fetches the following empty page", {
  fetcher <- make_fetcher(
    make_pages(c(1000L, 1000L), "hosp"),
    make_pages(c(3L), "ed")
  )
  result <- fetch_flu(
    locations = locations,
    hospital_url = "hospital://endpoint",
    ed_url = "ed://endpoint",
    fetch_page = fetcher$fetch
  )

  testthat::expect_equal(nrow(result$final_dat), 2000L)
})

testthat::test_that("pagination has no fixed row ceiling", {
  pages <- make_pages(rep(1000L, 31L), "hosp")
  fetcher <- make_fetcher(pages, make_pages(c(3L), "ed"))
  result <- fetch_flu(
    locations = locations,
    hospital_url = "hospital://endpoint",
    ed_url = "ed://endpoint",
    fetch_page = fetcher$fetch
  )

  testthat::expect_equal(nrow(result$final_dat), 31000L)
})

testthat::test_that("a failed page aborts the fetch", {
  fetcher <- make_fetcher(
    make_pages(c(1000L, 1000L), "hosp"),
    make_pages(c(3L), "ed"),
    fail_offset = 1000
  )

  testthat::expect_error(
    fetch_flu(
      locations = locations,
      hospital_url = "hospital://endpoint",
      ed_url = "ed://endpoint",
      fetch_page = fetcher$fetch
    ),
    "simulated Socrata failure"
  )
})

testthat::test_that("requests include a deterministic order clause", {
  fetcher <- make_fetcher(
    make_pages(c(5L), "hosp"),
    make_pages(c(3L), "ed")
  )
  fetch_flu(
    locations = locations,
    hospital_url = "hospital://endpoint",
    ed_url = "ed://endpoint",
    fetch_page = fetcher$fetch
  )

  urls <- fetcher$urls()
  hospital_urls <- urls[startsWith(urls, "hospital://")]
  ed_urls <- urls[startsWith(urls, "ed://")]

  testthat::expect_true(length(hospital_urls) > 0L)
  testthat::expect_true(all(grepl(
    "\\$order=weekendingdate%2Cjurisdiction", hospital_urls
  )))
  testthat::expect_true(length(ed_urls) > 0L)
  testthat::expect_true(all(grepl("\\$order=week_end%2Cgeography", ed_urls)))
})

testthat::test_that("duplicate keys abort the fetch", {
  first <- make_page(1000L, "hosp", start = 1L)
  fetcher <- make_fetcher(
    list(first, first),
    make_pages(c(3L), "ed")
  )

  testthat::expect_error(
    fetch_flu(
      locations = locations,
      hospital_url = "hospital://endpoint",
      ed_url = "ed://endpoint",
      fetch_page = fetcher$fetch
    ),
    "duplicate key"
  )
})

testthat::test_that("a page limit guard stops endpoints that ignore offset", {
  unlimited <- function(url) {
    offset <- as.integer(sub(".*\\$offset=([0-9]+).*", "\\1", url))
    kind <- if (startsWith(url, "hospital://")) "hosp" else "ed"
    make_page(1000L, kind, start = offset + 1L)
  }

  testthat::expect_error(
    fetch_flu(
      locations = locations,
      hospital_url = "hospital://endpoint",
      ed_url = "ed://endpoint",
      fetch_page = unlimited,
      max_pages = 3L
    ),
    "exceeded maximum page limit"
  )
})
