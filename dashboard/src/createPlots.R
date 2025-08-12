##############################################################################################
#' @title development script to get Python plot functions working in R

#' @author
#' Jim Coloso \email{jcoloso@battelleecology.org} \cr

#' @description Running the plotting functions from AopCoverageUtilities.R. Testing them in R
#' after converting from Python.

#' @return 

# changelog and author contributions / copyrights
# Jim Coloso (2025-08-12)
# original creation
##############################################################################################

# Required libraries
library(dplyr)
library(ggplot2)
library(parallel)
library(data.table)
library(lidR) # for LAS/LAZ file reading

#load data ----
lidarCoverage <- read.csv('AopDataQuality_lidarCoverageValidity.csv', header = TRUE)
lidarClass <- read.csv('AopDataQuality_lidarPointClassification.csv', header = TRUE)
specCoverge <- read.csv('AopDataQuality_spectrometerCoverageValidity.csv', header = TRUE)

# Lidar completeness/validity ----
plot_validity_contribution_relative_area(lidarCoverage) #by Site is default
plot_validity_contribution_relative_area(lidarCoverage, by = 'Payload') #not sure if anything else useful

plot_validity_contributors_pie(lidarCoverage)
plot_validity_contributors_stacked_bar(lidarCoverage)
plot_validity_stacked_bar_single_axis(lidarCoverage)
plot_product_coverage(lidarCoverage, as_percent = TRUE) #completeness
plot_product_coverage(lidarCoverage, as_percent = TRUE, data_validity = TRUE) #validity
plot_aggregated_percentages(lidarCoverage, year = 2024) #this doesn't seem to work, also not in ppt
plot_simple_validity_bar(lidarCoverage) #by site DSM
plot_simple_validity_bar(lidarCoverage, mode = 'NonDSM') #by site non-DSM


#Lidar point classification ----
plot_lidar_class_pie(lidarClass)
plot_classification_stack_by_sensor(lidarClass)
plot_classification_stack_by_site(lidarClass)
plot_lidar_class_pie(lidarClass) #not sure what this is supposed to be
plot_lidar_returns_bar(lidarClass) #needs to be sorted so first return is first


#Spectrometer ----
plot_weather_by_site(specCoverge)


summarize_las_files(lidarCoverage)
summarize_validity_extremes(lidarCoverage) #doesn't seem very useful
plot_multiple_filters(lidarCoverage)
