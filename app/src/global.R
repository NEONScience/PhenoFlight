### Project Info ####
#****************************************************#
# Project: PhenoFlight                               #
# AOP Contact: jmusinsky@battelleecology.org         #
# National Ecological Observatory Network, Battelle  #
#****************************************************#

### Globally required data for PhenoFlight Shiny application #### 

# Load required libraries
library(DBI)
# library(ggplot2)
# library(tidyverse)
library(dplyr)
library(plotly)
library(raster)
# library(sp)
library(sf)
library(leaflet)
#library(leaflet.extras)
library(leafem)
library(glue)
library(shiny)
library(gargle)
library(googleCloudStorageR)
library(waiter)  # Full-page loading spinner
library(shinycssloaders)  # Spinners for individual outputs



# Database connection settings
# These will be overridden by environment variables in Docker
# db <- Sys.getenv("DB_NAME", "PhenoFlightDB")
db_host <- Sys.getenv("DB_HOST", "localhost")
# db_port <- Sys.getenv("DB_PORT", "5432")
# db_user <- Sys.getenv("DB_USER", "postgres")
db_pass <- Sys.getenv("DB_TOKEN", "neonaop")

#connect to GCS
message('connect to GCS')
my_token <- gargle::token_fetch(scope='https://www.googleapis.com/auth/cloud-platform')
googleCloudStorageR::gcs_auth(token = my_token)
message('connection successful')

#set GCS bucket - always point to prod? or should nonprod use nonprod bucket and prod use prod bucket? 
if(grepl("nonprod", db_host)){
  googleCloudStorageR::gcs_global_bucket("neon-nonprod-aop-dashboards")
}else{
  googleCloudStorageR::gcs_global_bucket("neon-aop-dashboards")
}

# Initial database query for site names
db_name <- Sys.getenv("DB_NAME", "phenoflight")
conn <- dbConnect(
  RPostgres::Postgres(),
  dbname = db_name,
  host = db_host,
  port = '5432',
  user = 'shiny_phenoflight',
  password = db_pass
)

df <- dbGetQuery(conn,
                 "SELECT mes.site_id, mes.veg_type, mes.veg_desc, mes.doy,
                  MAX(CASE WHEN mes.year = 2003 THEN mes.evi_value END) as yr_2003,
                  MAX(CASE WHEN mes.year = 2004 THEN mes.evi_value END) as yr_2004,
                  MAX(CASE WHEN mes.year = 2005 THEN mes.evi_value END) as yr_2005,
                  MAX(CASE WHEN mes.year = 2006 THEN mes.evi_value END) as yr_2006,
                  MAX(CASE WHEN mes.year = 2007 THEN mes.evi_value END) as yr_2007,
                  MAX(CASE WHEN mes.year = 2008 THEN mes.evi_value END) as yr_2008,
                  MAX(CASE WHEN mes.year = 2009 THEN mes.evi_value END) as yr_2009,
                  MAX(CASE WHEN mes.year = 2010 THEN mes.evi_value END) as yr_2010,
                  MAX(CASE WHEN mes.year = 2011 THEN mes.evi_value END) as yr_2011,
                  MAX(CASE WHEN mes.year = 2012 THEN mes.evi_value END) as yr_2012,
                  MAX(CASE WHEN mes.year = 2013 THEN mes.evi_value END) as yr_2013,
                  MAX(CASE WHEN mes.year = 2014 THEN mes.evi_value END) as yr_2014,
                  MAX(CASE WHEN mes.year = 2015 THEN mes.evi_value END) as yr_2015,
                  MAX(CASE WHEN mes.year = 2016 THEN mes.evi_value END) as yr_2016,
                  MAX(CASE WHEN mes.year = 2017 THEN mes.evi_value END) as yr_2017,
                  MAX(CASE WHEN mes.year = 2018 THEN mes.evi_value END) as yr_2018,
                  MAX(CASE WHEN mes.year = 2019 THEN mes.evi_value END) as yr_2019,
                  MAX(CASE WHEN mes.year = 2020 THEN mes.evi_value END) as yr_2020,
                  MAX(CASE WHEN mes.year = 2021 THEN mes.evi_value END) as yr_2021,
                  MAX(CASE WHEN mes.year = 2022 THEN mes.evi_value END) as yr_2022,
                  MAX(CASE WHEN mes.year = 2023 THEN mes.evi_value END) as yr_2023,
                  MAX(CASE WHEN mes.year = 2024 THEN mes.evi_value END) as yr_2024
                  FROM modis_evi_slopderiv_long mes
                  JOIN site_info si
                  ON si.site_id = mes.site
                  GROUP BY mes.site_id, mes.veg_type, mes.veg_desc, mes.doy")
# dbDisconnect(conn)
#close database connection when app closes
shiny::onStop(function() {
  DBI::dbDisconnect(conn)
})

# Create the site names list for selection input
site.names <- sort(as.vector(unique(df$site_id)))

# Define helper function for DOY to date conversion
doy_to_date <- function(doy) {
  # Use a non-leap year for consistency
  date <- as.Date(doy - 1, origin = "2023-01-01")
  format(date, "%b %d")  # Format as "Jan 01"
}

# Create month breaks for the x-axis
month_breaks <- c(1, 15, 32, 46, 60, 74, 91, 105, 121, 135, 152, 166, 182, 196, 213, 227, 244, 258, 274, 288, 305, 319, 335, 349)
month_labels <- sapply(month_breaks, doy_to_date)

# Topographic relief tile URL
topo_relief <- 'https://stamen-tiles-{s}.a.ssl.fastly.net/{variant}/{z}/{x}/{y}{r}.{ext}'
