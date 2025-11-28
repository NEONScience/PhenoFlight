# run_app.R
# Local development script for running the Shiny app in VS Code
# Not used in production deployment

# Use absolute path to your app
phenoflight_root <- "C:/Users/jmusinsky/Documents/GitHub/PhenoFlight"
app_src <- file.path(phenoflight_root, "app", "src")

# Check if directory exists
if (!dir.exists(app_src)) {
  stop("App directory not found: ", app_src)
}

# Source .Renviron from app/src
renviron_path <- file.path(app_src, ".Renviron")
if (file.exists(renviron_path)) {
  readRenviron(renviron_path)
  cat("Loaded .Renviron from app/src/\n")
  cat("DB_HOST =", Sys.getenv("DB_HOST"), "\n")
  cat("DB_TOKEN =", substr(Sys.getenv("DB_TOKEN"), 1, 10), "...\n")
} else {
  stop(".Renviron file not found at: ", renviron_path)
}

# Verify environment variables are set
if (Sys.getenv("DB_HOST") == "" || Sys.getenv("DB_TOKEN") == "") {
  stop("DB_HOST or DB_TOKEN not set. Check .Renviron file.")
}

# Set browser option to use system default browser
options(browser = function(url) {
  shell.exec(url)  # Windows-specific command to open in default browser
})

# Run the app
library(shiny)
runApp(app_src, launch.browser = TRUE)