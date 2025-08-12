# global.R
library(shiny)
library(dplyr)
library(ggplot2)
library(parallel)
library(data.table)
library(lidR)
library(tidyr)
library(gridExtra)

# Load data
lidarCoverage <- read.csv('AopDataQuality_lidarCoverageValidity.csv', header = TRUE)
lidarClass <- read.csv('AopDataQuality_lidarPointClassification.csv', header = TRUE)
specCoverge <- read.csv('AopDataQuality_spectrometerCoverageValidity.csv', header = TRUE)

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
