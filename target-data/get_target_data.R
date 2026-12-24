#' Fetch FluSight target Data 
#' Obtain influenza signal
#'
#' @return data frame of flu incidence with columns date, location,
#'   location_name, value, weekly_rate

fetch_flu <- function(locations,
                      hospital_url = "https://data.cdc.gov/resource/mpgq-jmmr.json",
                      ed_url = "https://data.cdc.gov/resource/rdmq-nq56.json",
                      fetch_page = jsonlite::fromJSON) {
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
                                 fetch_page = jsonlite::fromJSON) {
    pages <- list()
    offset <- 0

    repeat {
      # Construct the paged URL with optional filtering
      paged_url <- paste0(base_url, "?$limit=", limit, "&$offset=", offset)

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

    dplyr::bind_rows(pages)
  }
  
  # Define the filter query for the ED data
  filter_query <- "$where=county='All'"

  # Retrieve every row; pagination stops only after a short or empty page.
  health_data_raw <- fetch_socrata_data(
    hospital_url,
    limit = 1000,
    fetch_page = fetch_page
  )
  ed_data_raw <- fetch_socrata_data(
    ed_url,
    limit = 1000,
    filter_query = filter_query,
    fetch_page = fetch_page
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
