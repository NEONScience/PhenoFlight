# ==============================================================================
# Import HLS EVI Data to PhenoFlight Database
# ==============================================================================
# Purpose: Load HLS EVI data from CSV/RDS files into PostgreSQL database
# Author: PhenoFlight project
# Date: 2026-02-06
# ==============================================================================

library(DBI)
library(RPostgres)
library(dplyr)
library(readr)
setwd("C:/Users/jmusinsky/Documents/GitHub/PhenoFlight")
# ==============================================================================
# Configuration
# ==============================================================================

# Database connection settings
# Update these or set environment variables before running
DB_HOST <- Sys.getenv("DB_HOST", "externaldb-nonprod.neonscience.org")
DB_NAME <- "phenoflight-nonprod-external"
DB_USER <- Sys.getenv("DB_ADMIN_USER", "jmusinsky@battelleecology.org")  # ADMIN USER, not shiny_phenoflight
DB_PASS <- Sys.getenv("DB_ADMIN_PASSWORD", "1")
DB_PORT <- 5432

# Data file paths - MODIFY THESE TO MATCH YOUR DATA LOCATION
HLS_EVI_LONG_FILE <- "C:/Users/jmusinsky/Documents/R_Scripts/R_Shiny/PhenoFlight_Support_Scripts/neon_hls_combined_output.csv"
MEAN_HLS_EVI_FILE <- "C:/Users/jmusinsky/Documents/R_Scripts/R_Shiny/PhenoFlight_Support_Scripts/mean_hls_evi.csv"
ANNUAL_HLS_EVI_FILE <- "C:/Users/jmusinsky/Documents/R_Scripts/R_Shiny/PhenoFlight_Support_Scripts/annual_hls_evi.csv"

# ==============================================================================
# Helper Functions
# ==============================================================================

# Function to connect to database
connect_db <- function() {
  tryCatch({
    conn <- dbConnect(
      RPostgres::Postgres(),
      dbname = DB_NAME,
      host = DB_HOST,
      port = DB_PORT,
      user = DB_USER,
      password = DB_PASS
    )
    message("Connected to database successfully")
    return(conn)
  }, error = function(e) {
    stop("Failed to connect to database: ", e$message)
  })
}

# Function to validate data frame structure
validate_hls_evi_long <- function(df) {
  required_cols <- c("site", "site_id", "veg_type", "veg_desc", "year", "doy", "evi_value", "mean")
  missing_cols <- setdiff(required_cols, names(df))

  if (length(missing_cols) > 0) {
    stop("Missing required columns: ", paste(missing_cols, collapse = ", "))
  }

  # Validate year range
  if (any(df$year < 2016 | df$year > 2025, na.rm = TRUE)) {
    warning("Some years are outside expected range (2016-2025)")
  }

  # Validate DOY range
  if (any(df$doy < 1 | df$doy > 365, na.rm = TRUE)) {
    warning("Some DOY values are outside valid range (1-365)")
  }

  message("Data validation passed: ", nrow(df), " rows")
  return(TRUE)
}

# ==============================================================================
# Main Import Functions
# ==============================================================================

# Import hls_evi_slopderiv_long data
import_hls_evi_long <- function(conn, file_path) {
  message("Importing HLS EVI long format data...")

  if (grepl("\\.csv$", file_path, ignore.case = TRUE)) {
    data <- read_csv(file_path, show_col_types = FALSE)
  } else if (grepl("\\.rds$", file_path, ignore.case = TRUE)) {
    data <- readRDS(file_path)
  } else {
    stop("Unsupported file format. Use CSV or RDS.")
  }

  validate_hls_evi_long(data)

  if ("id" %in% names(data)) data <- data %>% select(-id)

  message("Writing ", nrow(data), " rows to database...")
  dbWriteTable(conn, DBI::Id(schema = "phenoflight", table = "hls_evi_slopderiv_long"), data, append = TRUE, row.names = FALSE)

  count <- dbGetQuery(conn, "SELECT COUNT(*) FROM phenoflight.hls_evi_slopderiv_long")
  message("Import complete. Total rows in table: ", count[[1]])
  return(count[[1]])
}

# Import mean_hls_evi data
import_mean_hls_evi <- function(conn, file_path) {
  message("Importing mean HLS EVI data...")

  if (grepl("\\.csv$", file_path, ignore.case = TRUE)) {
    data <- read_csv(file_path, show_col_types = FALSE)
  } else if (grepl("\\.rds$", file_path, ignore.case = TRUE)) {
    data <- readRDS(file_path)
  } else {
    stop("Unsupported file format. Use CSV or RDS.")
  }

  if ("id" %in% names(data)) data <- data %>% select(-id)

  message("Writing ", nrow(data), " rows to database...")
  dbWriteTable(conn, Id(schema = "phenoflight", table = "mean_hls_evi"), data, append = TRUE, row.names = FALSE)

  count <- dbGetQuery(conn, "SELECT COUNT(*) FROM phenoflight.mean_hls_evi")
  message("Import complete. Total rows in table: ", count[[1]])
  return(count[[1]])
}

# Import annual_hls_evi data
import_annual_hls_evi <- function(conn, file_path) {
  message("Importing annual HLS EVI data...")

  if (grepl("\\.csv$", file_path, ignore.case = TRUE)) {
    data <- read_csv(file_path, show_col_types = FALSE)
  } else if (grepl("\\.rds$", file_path, ignore.case = TRUE)) {
    data <- readRDS(file_path)
  } else {
    stop("Unsupported file format. Use CSV or RDS.")
  }

  if ("id" %in% names(data)) data <- data %>% select(-id)

  message("Writing ", nrow(data), " rows to database...")
  dbWriteTable(conn, Id(schema = "phenoflight", table = "annual_hls_evi"), data, append = TRUE, row.names = FALSE)

  count <- dbGetQuery(conn, "SELECT COUNT(*) FROM phenoflight.annual_hls_evi")
  message("Import complete. Total rows in table: ", count[[1]])
  return(count[[1]])
}

# ==============================================================================
# Main Execution
# ==============================================================================

main <- function() {
  cat("\n==============================================================\n")
  cat("  HLS EVI Data Import for PhenoFlight\n")
  cat("==============================================================\n\n")

  if (!file.exists(HLS_EVI_LONG_FILE)) stop("HLS EVI long file not found: ", HLS_EVI_LONG_FILE)
  if (!file.exists(MEAN_HLS_EVI_FILE)) stop("Mean HLS EVI file not found: ", MEAN_HLS_EVI_FILE)
  if (!file.exists(ANNUAL_HLS_EVI_FILE)) stop("Annual HLS EVI file not found: ", ANNUAL_HLS_EVI_FILE)

  conn <- connect_db()

  tables_exist <- dbExistsTable(conn, DBI::Id(schema = "phenoflight", table = "hls_evi_slopderiv_long")) &&
                  dbExistsTable(conn, DBI::Id(schema = "phenoflight", table = "mean_hls_evi")) &&
                  dbExistsTable(conn, DBI::Id(schema = "phenoflight", table = "annual_hls_evi"))

  if (!tables_exist) {
    stop("HLS tables do not exist. Run 01_create_hls_tables.sql first.")
  }

  tryCatch({
    import_hls_evi_long(conn, HLS_EVI_LONG_FILE)
    import_mean_hls_evi(conn, MEAN_HLS_EVI_FILE)
    import_annual_hls_evi(conn, ANNUAL_HLS_EVI_FILE)

    cat("\n==============================================================\n")
    cat("  All data imported successfully!\n")
    cat("==============================================================\n\n")

    sites <- dbGetQuery(conn, "SELECT COUNT(DISTINCT site_id) as n FROM phenoflight.hls_evi_slopderiv_long")
    years <- dbGetQuery(conn, "SELECT MIN(year) as min_yr, MAX(year) as max_yr FROM phenoflight.hls_evi_slopderiv_long")
    cat("Summary:\n")
    cat("  - Sites:", sites$n, "\n")
    cat("  - Year range:", years$min_yr, "-", years$max_yr, "\n")

  }, error = function(e) {
    message("Error during import: ", e$message)
    stop(e)
  }, finally = {
    dbDisconnect(conn)
    message("Database connection closed")
  })
}

# ==============================================================================
# Run if executed as script
# ==============================================================================

if (!interactive()) {
  main()
} else {
  cat("To run the import, call: main()\n")
  cat("Or run step-by-step:\n")
  cat("  conn <- connect_db()\n")
  cat("  import_hls_evi_long(conn, HLS_EVI_LONG_FILE)\n")
  cat("  import_mean_hls_evi(conn, MEAN_HLS_EVI_FILE)\n")
  cat("  import_annual_hls_evi(conn, ANNUAL_HLS_EVI_FILE)\n")
  cat("  dbDisconnect(conn)\n")
}
