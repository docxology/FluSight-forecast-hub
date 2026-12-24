
# Script that runs with the Pull ensembles action to download and save the weekly ensembles from the FluSight-ensemble repository.
# Retrieves specifically FluSight-ensemble, FluSight-lop_norm, FluSight-trained_mean, FluSight-trained_med,
# FluSight-baseline_cat, FluSight-equal_cat, and FluSight-ens_q_cat.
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

pull_flusight_ensembles <- function(
  current_ref_date = lubridate::ceiling_date(Sys.Date(), "week") - lubridate::days(1),
  ensemble_types = c(
    "FluSight-ensemble",
    "FluSight-lop_norm",
    "FluSight-trained_mean",
    "FluSight-trained_med",
    "FluSight-baseline_cat",
    "FluSight-equal_cat",
    "FluSight-ens_q_cat"
  ),
  ensemble_folders = ensemble_types,
  base_url = "https://raw.githubusercontent.com/cdcepi/Flusight-ensemble/main/model-output/",
  download_file = utils::download.file,
  validate_submission = default_validator
) {
  date_str <- format(current_ref_date, "%Y-%m-%d")
  validation_results <- list()

  for (i in seq_along(ensemble_types)) {
    type <- ensemble_types[i]
    folder <- ensemble_folders[i]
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

main <- function(runner = pull_flusight_ensembles) {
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
