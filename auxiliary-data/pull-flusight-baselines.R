
# Script that runs with the Pull baselines action to download and save the weekly baselines from the FluSight-baseline repository.
# Retrieves specifically FluSight-baseline, FluSight-base_seasonal, and FluSight-equal_cat.
# Runs Hub Validations on the files. Exits nonzero if any download or validation fails.

# Prepare output file for PR body
result_file <- "validation_result.md"

default_validator <- function(hub_path, file_path) {
  v <- hubValidations::validate_submission(hub_path = hub_path, file_path = file_path)
  err_msg <- tryCatch({
    hubValidations::check_for_errors(v, verbose = TRUE)
    NULL
  }, error = function(e) {
    e$message
  })
  list(status = if (is.null(err_msg)) "pass" else "fail", message = err_msg)
}

compose_validation_messages <- function(validation_results) {
  messages <- c("### 🧪 Validation Results")
  for (file in names(validation_results)) {
    res <- validation_results[[file]]
    if (identical(res$status, "pass")) {
      messages <- c(messages, paste0("✅ **", file, "** passed validation."))
    } else {
      messages <- c(messages, paste0("❌ **", file, "**: ", res$message))
    }
  }
  messages
}

pull_flusight_baselines <- function(
  current_ref_date = lubridate::ceiling_date(Sys.Date(), "week") - lubridate::days(1),
  baseline_types = c("FluSight-baseline", "FluSight-base_seasonal", "FluSight-equal_cat"),
  baseline_folders = c("Flusight-baseline", "Flusight-seasonal-baseline", "Flusight-equal_cat"),
  base_url = "https://raw.githubusercontent.com/cdcepi/Flusight-baseline/main/weekly-submission/forecasts/",
  download_file = utils::download.file,
  validate_submission = default_validator
) {
  date_str <- format(current_ref_date, "%Y-%m-%d")
  validation_results <- list()

  for (i in seq_along(baseline_types)) {
    type <- baseline_types[i]
    folder <- baseline_folders[i]
    filename <- paste0(date_str, "-", type, ".csv")

    file_url <- paste0(base_url, folder, "/", filename)

    target_dir <- file.path("model-output", type)
    fs::dir_create(target_dir, recurse = TRUE)
    destfile <- file.path(target_dir, filename)

    # Download to a temporary path so a failed transfer cannot leave a partial
    # file in model-output/.
    tmpfile <- tempfile(pattern = paste0(type, "-"), tmpdir = target_dir, fileext = ".csv")
    download_success <- tryCatch({
      status <- download_file(url = file_url, destfile = tmpfile, method = "libcurl")
      if (!identical(as.integer(status), 0L)) {
        stop("download.file returned status ", status)
      }
      if (!file.rename(tmpfile, destfile)) {
        stop("Failed to move downloaded file into place")
      }
      cat("✅ Downloaded and saved:", destfile, "\n")
      TRUE
    }, error = function(e) {
      if (file.exists(tmpfile)) {
        unlink(tmpfile)
      }
      msg <- paste("❌ Failed to download", filename, "Reason:", e$message)
      cat(msg, "\n")
      validation_results[[file.path(type, filename)]] <<- list(status = "error", message = msg)
      FALSE
    })

    # Only attempt validation if download succeeded
    if (download_success) {
      file_path <- file.path(type, filename)
      result <- tryCatch(
        validate_submission(hub_path = ".", file_path = file_path),
        error = function(e) {
          list(status = "error", message = e$message)
        }
      )
      validation_results[[file_path]] <- result
    }
  }

  all_passed <- length(validation_results) > 0L &&
    all(vapply(validation_results, function(res) identical(res$status, "pass"), logical(1)))

  list(
    validation_results = validation_results,
    messages = compose_validation_messages(validation_results),
    all_passed = all_passed
  )
}

main <- function(runner = pull_flusight_baselines) {
  outcome <- tryCatch(
    runner(),
    error = function(e) {
      list(
        messages = c("### 🧪 Validation Results", "❌ Script failed unexpectedly:", e$message),
        all_passed = FALSE
      )
    }
  )

  writeLines(outcome$messages, result_file)

  if (!isTRUE(outcome$all_passed)) {
    quit(save = "no", status = 1)
  }
}

if (sys.nframe() == 0L) {
  main()
}


