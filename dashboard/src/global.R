##############################################################################################
#' @title global file for AOP QAQC Dashboard

#' @author
#' Jim Coloso \email{jcoloso@battelleecology.org} \cr

#' @description 

#' @return 

# changelog and author contributions / copyrights
# Jim Coloso (2025-08-12)
# original creation
##############################################################################################

library(shiny)
library(dplyr)
library(ggplot2)
# library(parallel)
library(data.table)
# library(lidR)
library(tidyr)
library(gridExtra)
library(googleCloudStorageR)
library(gargle)
library(plotly)

#connect to GCS
message('connect to GCS')
my_token <- gargle::token_fetch(scope='https://www.googleapis.com/auth/cloud-platform')
googleCloudStorageR::gcs_auth(token = my_token)
message('connection successful')

HOST <- Sys.getenv('HOST')
# HOST <- 'nonprod' #local testing
message(paste('HOST =',HOST))
if(grepl('nonprod', HOST)){
  googleCloudStorageR::gcs_global_bucket("neon-nonprod-aop-dashboards")
  bucketPath <- 'AopDataQuality'
}else{
  #source GCS creds, PostgreSQL DB creds, and fulcrum token ----
  googleCloudStorageR::gcs_global_bucket("neon-aop-dashboards")
  bucketPath <- 'AopDataQuality'
}

# Load local data
# lidarCoverage <- read.csv('AopDataQuality_lidarCoverageValidity.csv', header = TRUE)
# lidarClass <- read.csv('AopDataQuality_lidarPointClassification.csv', header = TRUE)
# specCoverge <- read.csv('AopDataQuality_spectrometerCoverageValidity.csv', header = TRUE)

#load data from GCS ----
message( 'Getting data from gcs')
lidarCoverage <- googleCloudStorageR::gcs_get_object(object_name = file.path(bucketPath,'lidarCoverageValidity.csv'))
lidarClass <- googleCloudStorageR::gcs_get_object(object_name = file.path(bucketPath,'lidarPointClassification.csv'))
specCoverge <- googleCloudStorageR::gcs_get_object(object_name = file.path(bucketPath,'spectrometerCoverageValidity.csv'))

# Helper: get unique values for selectors
lidar_years <- sort(unique(lidarCoverage$Year))
lidar_sites <- sort(unique(lidarCoverage$Site))
lidar_visits <- sort(unique(lidarCoverage$Visit))
lidar_payloads <- sort(unique(lidarCoverage$Payload))
lidar_sensors <- sort(unique(lidarCoverage$LidarSensor))

spec_years <- sort(unique(specCoverge$Year))
spec_sites <- sort(unique(specCoverge$Site))
spec_visits <- sort(unique(specCoverge$Visit))

# Source plotting functions 
source('AopCoverageUtilities.R')
