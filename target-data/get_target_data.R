#' Fetch FluSight target Data 
#' Obtain influenza signal
#'
#' @return data frame of flu incidence with columns date, location,
#'   location_name, value, weekly_rate

fetch_flu <- function(locations,
                      hospital_url = "https://data.cdc.gov/resource/mpgq-jmmr.json",
                      ed_url = "https://data.cdc.gov/resource/rdmq-nq56.json",
                      fetch_page = jsonlite::fromJSON,
                      max_pages = 1000L) {
  require(dplyr)
  require(lubridate)
  require(jsonlite)
  require(purrr)
  require(stringr)
  #require(RSocrata)
  
  #read data from data.cdc.gov, filtering for when flu reporting became mandatory
  # health_data = RSocrata::read.socrata(url = "https://data.cdc.gov/resource/mpgq-jmmr.json") %>% 
  #   dplyr::filter(weekendingdate >= as.Date("2022-02-01"))
  
  # Function to fetch paginated data
  # fetch_socrata_data <- function(base_url, limit = 1000, max_rows = 30000) {
  #   offsets <- seq(0, max_rows, by = limit)
  #   
  #   all_data <- map_dfr(offsets, function(offset) {
  #     paged_url <- paste0(base_url, "?$limit=", limit, "&$offset=", offset)
  #     message("Fetching offset: ", offset)
  #     tryCatch(
  #       fromJSON(paged_url),
  #       error = function(e) {
  #         message("Error at offset ", offset, ": ", e$message)
  #         NULL
  #       }
  #     )
  #   })
  #   
  #   return(all_data)
  # }
  fetch_socrata_data <- function(base_url, limit = 1000, filter_query = NULL,
                                 order_clause = NULL, key_cols = NULL,
                                 fetch_page = jsonlite::fromJSON,
                                 max_pages = 1000L) {
    pages <- list()
    offset <- 0
    page_count <- 0L

    repeat {
      page_count <- page_count + 1L
      if (page_count > max_pages) {
        stop(
          "Socrata fetch exceeded maximum page limit (", max_pages,
          " pages). Refusing to continue; the endpoint may be ignoring $offset."
        )
      }

      # Construct the paged URL with an explicit deterministic ordering so
      # page boundaries are stable across requests.
      paged_url <- paste0(base_url, "?$limit=", limit, "&$offset=", offset)

      if (!is.null(order_clause)) {
        paged_url <- paste0(
          paged_url,
          "&$order=",
          utils::URLencode(order_clause, reserved = TRUE)
        )
      }

      # Add filter query if provided
      if (!is.null(filter_query)) {
        paged_url <- paste0(paged_url, "&", filter_query)
      }

      message("Fetching offset: ", offset)
      page <- fetch_page(paged_url)

      if (length(page) == 0L) {
        break
      }

      if (!is.data.frame(page)) {
        stop("Socrata response at offset ", offset, " was not tabular.")
      }

      if (nrow(page) == 0L) {
        break
      }

      pages[[length(pages) + 1L]] <- page

      # Stop once the API returns a short (or exact-final) page.
      if (nrow(page) < limit) {
        break
      }

      offset <- offset + limit
    }

    combined <- dplyr::bind_rows(pages)

    if (!is.null(key_cols) && nrow(combined) > 0L) {
      missing_keys <- setdiff(key_cols, names(combined))
      if (length(missing_keys) > 0L) {
        stop(
          "Socrata response is missing expected key column(s): ",
          paste(missing_keys, collapse = ", ")
        )
      }
      keys <- do.call(paste, c(combined[key_cols], sep = "|"))
      if (anyDuplicated(keys) > 0L) {
        stop(
          "Socrata fetch returned duplicate key(s) for ",
          paste(key_cols, collapse = ", "),
          "; refusing to continue with incomplete or duplicated data."
        )
      }
    }

    combined
  }
  
  # Define the filter query for the ED data
  filter_query <- "$where=county='All'"

  # Retrieve every row; pagination stops only after a short or empty page.
  health_data_raw <- fetch_socrata_data(
    hospital_url,
    limit = 1000,
    order_clause = "weekendingdate,jurisdiction",
    key_cols = c("weekendingdate", "jurisdiction"),
    fetch_page = fetch_page,
    max_pages = max_pages
  )
  ed_data_raw <- fetch_socrata_data(
    ed_url,
    limit = 1000,
    filter_query = filter_query,
    order_clause = "week_end,geography",
    key_cols = c("week_end", "geography"),
    fetch_page = fetch_page,
    max_pages = max_pages
  )

  if (nrow(health_data_raw) == 0L || nrow(ed_data_raw) == 0L) {
    stop("Socrata fetch returned no rows; refusing to replace target data.")
  }
  
  # Now filter it
  health_data <- health_data_raw %>%
    mutate(weekendingdate = as.Date(weekendingdate)) %>%
    filter(weekendingdate >= as.Date("2022-02-01"))
  
  
  #remove  VI, AS, and regions as they are not included for FluSight, keep only necessary vars and add epiweek and epiyear 
  recent_data = health_data %>% 
    dplyr::filter(!jurisdiction %in% c("VI", "AS", "GU", "MP")) %>%
    filter(!str_detect(jurisdiction, "Region")) %>%
    dplyr::select(jurisdiction, weekendingdate, totalconfflunewadm) %>% 
    dplyr::rename("value" = "totalconfflunewadm", "date"="weekendingdate", "state"="jurisdiction") %>% 
    dplyr::mutate(date = as.Date(date), 
                  value = as.numeric(value),
                  state = gsub("USA", "US", state))
                  #target="wk inc flu hosp")
  
  #filter
  ed_data <- ed_data_raw %>% 
    dplyr::select(week_end, geography, percent_visits_influenza) %>% 
    dplyr::rename("date" = "week_end", "state" = "geography", "value" = "percent_visits_influenza") %>% 
    dplyr::mutate(date = as.Date(date), 
                  value = as.numeric(value)/100,
                  state = gsub("United States", "US", state))
                  #target="wk inc flu prop ed visits")
    
  
  ed_full_data = dplyr::left_join(ed_data, locations, by = join_by("state" == "location_name")) %>% 
    rename(location_name = state, state = abbreviation) %>% select(-state, -population)
  
  #bind state population data
  full_data = dplyr::left_join(recent_data, locations, by = join_by("state" == "abbreviation"))
  
  
  #calculates weekly rate 
  final_dat = full_data %>% 
    dplyr::mutate(weekly_rate = (value*100000)/population) %>% 
    select(date, location, location_name, value, weekly_rate)
  
  #return(final_dat, ed_full_data)
    ed_full_data = dplyr::left_join(ed_data, locations, by = join_by("state" == "location_name")) %>% 
    rename(location_name = state, state = abbreviation) %>% select(-state, -population)
  
  #bind state population data
  full_data = dplyr::left_join(recent_data, locations, by = join_by("state" == "abbreviation"))
  
  
  #calculates weekly rate 
  final_dat = full_data %>% 
    dplyr::mutate(weekly_rate = (value*100000)/population) %>% 
    select(date, location, location_name, value, weekly_rate)
  
  #return(final_dat, ed_full_data)
  return(list(final_dat = final_dat, ed_full_data = ed_full_data))
  
}

library(dplyr)
library(lubridate)
library(jsonlite)
library(purrr)
library(stringr)

main <- function() {
  locations <- read.csv(file = "https://raw.githubusercontent.com/cdcepi/FluSight-forecast-hub/main/auxiliary-data/locations.csv") %>%
    dplyr::select(1:4)

  result <- fetch_flu(locations = locations)
  final_data <- result$final_dat %>% arrange(desc(date))
  ed_full_data <- result$ed_full_data %>% arrange(desc(date))

  if (nrow(final_data) == 0L || nrow(ed_full_data) == 0L) {
    stop("Refusing to overwrite target data with an empty fetch result.")
  }

  options(scipen = 999)

  write.csv(final_data, file = "./target-data/target-hospital-admissions.csv", row.names = FALSE)
  write.csv(ed_full_data, file = "./target-data/target-ed-visits-prop.csv", row.names = FALSE)
}

if (sys.nframe() == 0L) {
  main()
}
