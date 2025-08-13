##############################################################################################
#' @title AopCoverageUtilities

#' @author
#' Tristan Goulden \email{tgoulden@battelleecology.org} \cr
#' Jim Coloso \email{jcoloso@battelleecology.org} \cr

#' @description Various functions for plotting AOP QAQC data. Converted from AopCoverageUtilities.py 
#' Python script written by Tristan Goulden. For use in the AOP QAQC Dashboard

#' @return 

# changelog and author contributions / copyrights
# Jim Coloso (2025-08-12)
# original R creation, converted from existing Python script
##############################################################################################

# Required libraries
# library(dplyr)
# library(ggplot2)
# library(parallel)
# library(data.table)
# library(lidR) # for LAS/LAZ file reading

classification_map <- c(
  '1' = 'Unclassified',
  '2' = 'Ground',
  '3' = 'Vegetation',
  '6' = 'Building',
  '7' = 'Noise'
)

return_labels <- c(
  '1' = 'FirstReturn',
  '2' = 'SecondReturn',
  '3' = 'ThirdReturn',
  '4' = 'FourthReturn',
  '5' = 'FifthReturn',
  '6' = 'SixthReturn',
  '7' = 'SeventhReturn',
  '8' = 'EighthReturn'
)

#colors
#lidar class
color.veg <- '#65AE65'
color.ground <- '#AE7D5A'
color.unclass <- '#4D4D4D'
color.build <- '#A6A6A6'
color.noise <- '#FFE34C'
#lidar coverage
color.id.dtm <- '#6baed6'
color.id.dsm <- color.id.dtm
color.pointdens.dtm <- '#fdd835'
color.pointdens.dsm <- color.pointdens.dtm
color.vertuncert <- '#bcbddc'
color.horizuncert <- '#a1d99b'
color.above80 <- '#1f78b4'
color.below80 <- '#b22222'
color.blue <- color.above80
#spec
color.green <- color.veg
color.red <- color.below80 #'firebrick'
color.yellow <- color.noise

# Helper: process a single LAS file
process_single_las <- function(file_path) {
  tryCatch({
    las <- readLAS(file_path)
    if (is.na(las)) stop('Invalid LAS file')
    class_counts <- table(las@data$Classification)
    return_counts <- table(las@data$ReturnNumber)
    list(class_counts = class_counts, return_counts = return_counts)
  }, error = function(e) {
    warning(sprintf('Error reading %s: %s', file_path, e$message))
    list(class_counts = integer(0), return_counts = integer(0))
  })
}

# Main: summarize LAS files in parallel - processes = 2, but must be 1 in windows
summarize_las_files <- function(file_paths, year = NA, site = NA, visit = NA, processes = 1) {
  results <- mclapply(file_paths, process_single_las, mc.cores = processes)
  total_class_counts <- Reduce(function(a, b) a + b, lapply(results, function(x) x$class_counts), init = integer(0))
  total_return_counts <- Reduce(function(a, b) a + b, lapply(results, function(x) x$return_counts), init = integer(0))
  row <- list(Year = year, Site = site, Visit = visit)
  for (code in names(classification_map)) {
    label <- classification_map[[code]]
    row[[label]] <- as.integer(total_class_counts[code])
    if (is.na(row[[label]])) row[[label]] <- 0
  }
  for (num in names(return_labels)) {
    label <- return_labels[[num]]
    row[[label]] <- as.integer(total_return_counts[num])
    if (is.na(row[[label]])) row[[label]] <- 0
  }
  as.data.frame(row)
}

# Example usage (uncomment and set your LAS file paths):
# files <- list.files('path/to/las', pattern = '\\.(las|laz)$', full.names = TRUE)
# summary_df <- summarize_las_files(files, year = 2022, site = 'ABC', visit = 1, processes = 4)

# Note: Only the core LAS summarization logic is ported here. For plotting and other utilities, use ggplot2 and dplyr as needed.
# Relative area-weighted validity contribution plot
# Stacked bar plot for validity metrics (single axis, both DSM and NonDSM)
plot_validity_stacked_bar_single_axis <- function(df, year = NA, site = NA, visit = NA, payload = NA, lidar_sensor = NA, group_by = 'Site', min_coverage = .90, outFile = NA, mode = 'DSM') {
  validity_columns_dsm <- c('DSM_interpolate_distance', 'PointDensityDsm', 'VerticalUncertainty', 'HorizontalUncertainty')
  validity_columns_nondsm <- c('DTM_interpolate_distance', 'PointDensityDtm', 'VerticalUncertainty', 'HorizontalUncertainty')
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(site)) filtered_df <- filtered_df[filtered_df$Site == site, ]
  if (!is.na(visit)) filtered_df <- filtered_df[filtered_df$Visit == visit, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(lidar_sensor)) filtered_df <- filtered_df[filtered_df$LidarSensor == lidar_sensor, ]
  # Apply coverage filter (DSM only)
  if ('DSM' %in% colnames(filtered_df)) {
    filtered_df <- filtered_df[filtered_df$DSM >= min_coverage, ]
  }
  if (nrow(filtered_df) == 0) { message('No data available after applying filters.'); return() }
  # for (mode in c('DSM', 'NonDSM')) {
    if (mode == 'DSM') {
      validity_columns <- validity_columns_dsm
    } else {
      validity_columns <- validity_columns_nondsm
    }
    req_cols <- c(validity_columns, group_by)
    df_valid <- filtered_df[complete.cases(filtered_df[, req_cols]), ]
    if (nrow(df_valid) == 0) { message(paste('No valid data for', mode)); next }
    # Normalize validity columns per row
    row_sums <- rowSums(df_valid[, validity_columns, drop = FALSE])
    df_valid[, validity_columns] <- df_valid[, validity_columns, drop = FALSE] / row_sums
    grouped <- df_valid %>% group_by(.data[[group_by]]) %>% summarise(across(all_of(validity_columns), mean, na.rm = TRUE))
    grouped <- grouped[order(-grouped[[validity_columns[1]]]), ]
    grouped_long <- tidyr::pivot_longer(grouped, cols = validity_columns, names_to = 'Metric', values_to = 'Value')
    p <- ggplot(grouped_long, aes(x = .data[[group_by]], y = Value, fill = Metric)) +
      geom_bar(stat = 'identity', position = 'stack', color = 'black') +
      scale_fill_viridis_d() +
      labs(title = paste0('Validity by ', group_by, ' (', mode, ')'), x = group_by, y = 'Normalized Validity') +
      theme_classic() +
      theme(axis.text.x = element_text(angle = 90, hjust = 1)) +
      scale_y_continuous(limits = c(0, 1), expand = c(0, 0))
    
    plotly::ggplotly(p)
    
    # if (!is.na(outFile)) {
    #   ggsave(paste0(outFile, '_', mode, '.png'), p, width = 12, height = 8, dpi = 300)
    # } else {
    #   print(p)
    # }
  # }
}
plot_validity_contribution_relative_area <- function(df, by = 'Site', mode = 'DSM', year = NA, visit = NA, payload = NA, outFile = NA) {
  if (mode == 'DSM') {
    validity_columns <- c('DSM_interpolate_distance', 'PointDensityDsm')
  } else if (mode == 'NonDSM') {
    validity_columns <- c('DTM_interpolate_distance', 'PointDensityDtm')
  } else {
    stop('Mode must be either "DSM" or "NonDSM"')
  }
  validity_columns <- c(validity_columns, 'VerticalUncertainty', 'HorizontalUncertainty')
  if (!'TotalArea' %in% colnames(df)) stop('DataFrame must include a TotalArea column for weighting.')
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(visit)) filtered_df <- filtered_df[filtered_df$Visit == visit, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  req_cols <- c(validity_columns, by, 'TotalArea')
  filtered_df <- filtered_df[complete.cases(filtered_df[, req_cols]), ]
  if (nrow(filtered_df) == 0) { message('No data available after filtering.'); return() }
  filtered_df$NormalizedArea <- ave(filtered_df$TotalArea, filtered_df[[by]], FUN = function(x) x / sum(x))
  for (col in validity_columns) {
    filtered_df[[paste0(col, '_weighted')]] <- filtered_df[[col]] * filtered_df$NormalizedArea
  }
  weighted_cols <- paste0(validity_columns, '_weighted')
  grouped <- filtered_df %>% group_by(.data[[by]]) %>% summarise(across(all_of(weighted_cols), sum, na.rm = TRUE))
  colnames(grouped)[-1] <- validity_columns
  grouped_long <- tidyr::pivot_longer(grouped, cols = validity_columns, names_to = 'Metric', values_to = 'Value')
  grouped_long$Value <- abs(grouped_long$Value - 1)
  color_map <- c(
    'DTM_interpolate_distance' = '#6baed6',
    'DSM_interpolate_distance' = '#6baed6',
    'PointDensityDtm' = '#fdd835',
    'PointDensityDsm' = '#fdd835',
    'VerticalUncertainty' = '#bcbddc',
    'HorizontalUncertainty' = '#a1d99b'
  )
  p <- ggplot(grouped_long, aes(x = .data[[by]], y = Value, fill = Metric)) +
    geom_bar(stat = 'identity', position = 'stack', color = 'black') +
    scale_fill_manual(values = color_map) +
    labs(y = 'Relative Area-Weighted Contribution', x = by, title = paste0('Validity Metric Contribution by ', by, ' (Normalized by Area, ', mode, ' mode)')) +
    theme_classic() +
    theme(axis.text.x = element_text(angle = 90, hjust = 1)) +
    scale_y_continuous(limits = c(0, NA), expand = c(0, 0))
  
  plotly::ggplotly(p)
  
  # if (!is.na(outFile)) {
  #   ggsave(outFile, p, width = 12, height = 7, dpi = 300)
  # } else {
  #   print(p)
  # }
}
# ---- Plotting and Utility Functions ----

# Classification stack by sensor
plot_classification_stack_by_sensor <- function(df, year = NA, payload = NA, site = NA, save_path = NA) {
  class_cols <- c('Ground', 'Vegetation', 'Unclassified', 'Building', 'Noise')
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(site)) filtered_df <- filtered_df[filtered_df$Site == site, ]
  if (nrow(filtered_df) == 0) { message('No data to plot after filtering.'); return() }
  grouped <- filtered_df %>% group_by(LidarSensor) %>% summarise(across(all_of(class_cols), sum, na.rm = TRUE))
  grouped_percent <- grouped
  total <- rowSums(grouped_percent[, class_cols])
  grouped_percent[class_cols] <- sweep(grouped_percent[class_cols], 1, total, '/') * 100
  grouped_percent <- grouped_percent[order(-grouped_percent$Ground), ]
  grouped_long <- tidyr::pivot_longer(grouped_percent, cols = all_of(class_cols), names_to = 'Class', values_to = 'Percent')
  p <- ggplot(grouped_long, aes(x = LidarSensor, y = Percent, fill = Class)) +
    geom_bar(stat = 'identity', position = 'stack', color = 'black', alpha = 1) +
    scale_fill_manual(values = c(Ground = color.ground, Vegetation = color.veg, Unclassified = color.unclass, Building = color.build, Noise = color.noise)) +
    labs(y = 'Percent (%)', title = 'LiDAR Classification Percentages by Sensor (sorted by Ground)') +
    # theme(axis.text.x = element_text(angle = 90, hjust = 1), legend.title = element_text(text = 'Classifications'))
    theme_classic() +
    theme(axis.text.x = element_text(angle = 90, hjust = 1)) +
    scale_y_continuous(limits = c(0, 100), expand = c(0, 0))
  
  plotly::ggplotly(p)
  
  # if (!is.na(save_path)) {
  #   ggsave(save_path, p, width = 12, height = 7, dpi = 300)
  # } else {
  #   print(p)
  # }
}

# Classification stack by site
plot_classification_stack_by_site <- function(df, year = NA, payload = NA, lidar_sensor = NA, save_path = NA) {
  class_cols <- c('Ground', 'Vegetation', 'Unclassified', 'Building', 'Noise')
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(lidar_sensor)) filtered_df <- filtered_df[filtered_df$LidarSensor == lidar_sensor, ]
  if (nrow(filtered_df) == 0) { message('No data to plot after filtering.'); return() }
  grouped <- filtered_df %>% group_by(Site) %>% summarise(across(all_of(class_cols), sum, na.rm = TRUE))
  grouped_percent <- grouped
  total <- rowSums(grouped_percent[, class_cols])
  grouped_percent[class_cols] <- sweep(grouped_percent[class_cols], 1, total, '/') * 100
  grouped_percent <- grouped_percent[order(-grouped_percent$Ground), ]
  grouped_long <- tidyr::pivot_longer(grouped_percent, cols = all_of(class_cols), names_to = 'Class', values_to = 'Percent')
  # Order Site factor by decreasing Ground percent
  grouped_long$Site <- factor(grouped_long$Site, levels = grouped_percent$Site)
  grouped_long$Class <- factor(grouped_long$Class, levels = rev(c('Ground','Vegetation','Unclassified','Building','Noise')))
  p <- ggplot(grouped_long, aes(x = Site, y = Percent, fill = Class)) +
    geom_bar(stat = 'identity', position = 'stack', color = 'black', alpha = 1) +
    scale_fill_manual(values = c(Ground = color.ground, Vegetation = color.veg, Unclassified = color.unclass, Building = color.build, Noise = color.noise)) +
    labs(y = 'Percent (%)', title = 'LiDAR Classification Percentages by Site (sorted by Ground)') +
    # theme(axis.text.x = element_text(angle = 90, hjust = 1), legend.title = element_text(text = 'Classifications'))
    theme_classic() +
    theme(axis.text.x = element_text(angle = 90, hjust = 1)) +
    scale_y_continuous(limits = c(0, 100), expand = c(0, 0))
  
  plotly::ggplotly(p)
  # 
  # if (!is.na(save_path)) {
  #   ggsave(save_path, p, width = 14, height = 8, dpi = 300)
  # } else {
  #   print(p)
  # }
}

# Weather by site (stacked bar)
plot_weather_by_site <- function(df, output_file = NA) {
  required_cols <- c('Site', 'WeatherGreen', 'WeatherYellow', 'WeatherRed')
  if (!all(required_cols %in% colnames(df))) stop('Missing required columns')
  weather <- df %>% group_by(Site) %>% summarise(across(starts_with('Weather'), mean, na.rm = TRUE))
  weather <- weather[order(-weather$WeatherGreen), ]
  weather_long <- tidyr::pivot_longer(weather, cols = starts_with('Weather'), names_to = 'Weather', values_to = 'Percent')
  # Order Site factor by decreasing WeatherGreen
  weather_long$Site <- factor(weather_long$Site, levels = weather$Site)
  weather_long$Weather <- factor(weather_long$Weather, levels = rev(c('WeatherGreen', 'WeatherYellow', 'WeatherRed')))

  p <- ggplot(weather_long, aes(x = Site, y = Percent, fill = Weather)) +
    geom_bar(stat = 'identity', position = 'stack') +
    scale_fill_manual(values = c(WeatherGreen = color.green, WeatherYellow = color.yellow, WeatherRed = color.red)) +
    labs(y = 'Weather Percentage (%)', x = 'Site', title = 'Weather Conditions by Site') +
    theme_classic() +
    theme(axis.text.x = element_text(angle = 90, hjust = 1)) +
    scale_y_continuous(limits = c(0, 100), expand = c(0, 0))
  # if (!is.na(output_file)) {
  #   ggsave(output_file, p, width = 14, height = 6, dpi = 300)
  # } else {
  #   print(p)
  # }
}

# LiDAR returns bar plot
plot_lidar_returns_bar <- function(df, year = NA, site = NA, payload = NA, lidar_sensor = NA, output_file = NA) {
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(site)) filtered_df <- filtered_df[filtered_df$Site == site, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(lidar_sensor)) filtered_df <- filtered_df[filtered_df$LidarSensor == lidar_sensor, ]
  if (nrow(filtered_df) == 0) { message('No matching data found for the given filters.'); return() }
  return_cols <- c('FirstReturn', 'SecondReturn', 'ThirdReturn', 'FourthReturn', 'FifthReturn', 'SixthReturn', 'SeventhReturn', 'EighthReturn')
  return_cols <- return_cols[return_cols %in% colnames(filtered_df)]
  return_sums <- colSums(filtered_df[, return_cols, drop = FALSE], na.rm = TRUE)
  total_returns <- sum(return_sums)
  if (total_returns == 0) { message('No returns found in the filtered data.'); return() }
  return_percents <- return_sums / total_returns * 100

  df_plot <- data.frame(Return = names(return_percents), 
                        Percent = as.numeric(return_percents), 
                        Count = as.numeric(return_sums))
  # Ensure correct order on x-axis
  df_plot$Return <- factor(df_plot$Return, levels = c('FirstReturn', 'SecondReturn', 'ThirdReturn', 'FourthReturn', 'FifthReturn', 'SixthReturn', 'SeventhReturn', 'EighthReturn'))
  p <- ggplot(df_plot, aes(x = Return, y = Percent)) +
    geom_bar(stat = 'identity', fill = color.blue, color = 'black', alpha = 1, width = 0.7) +
    geom_text(aes(label = scales::comma(Count), y = Percent + 3), vjust = 0, size = 3) +
    labs(title = 'LiDAR Return Distribution (as % of total)', y = 'Percent of Total Returns', x = 'Return Number') +
    ylim(0, 100) +
    theme_classic() +
    scale_y_continuous(limits = c(0, 100), expand = c(0, 0))
  
  plotly::ggplotly(p)
  
  # if (!is.na(output_file)) {
  #   ggsave(output_file, p, width = 10, height = 5, dpi = 300)
  # } else {
  #   print(p)
  # }
}

# LiDAR class pie chart
plot_lidar_class_pie <- function(df, year = NA, site = NA, payload = NA, lidar_sensor = NA, outFile = NA) {
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(site)) filtered_df <- filtered_df[filtered_df$Site == site, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(lidar_sensor)) filtered_df <- filtered_df[filtered_df$LidarSensor == lidar_sensor, ]
  if (nrow(filtered_df) == 0) { message('No matching data found for the given filters.'); return() }
  class_cols <- c('Vegetation', 'Ground', 'Unclassified', 'Building', 'Noise')
  class_sums <- colSums(filtered_df[, class_cols, drop = FALSE], na.rm = TRUE)
  building_noise_total <- class_sums['Building'] + class_sums['Noise']
  total_points <- sum(class_sums)
  percent_combined <- building_noise_total / total_points
  if (percent_combined < 0.02) {
    class_sums <- class_sums[setdiff(names(class_sums), c('Building', 'Noise'))]
    class_sums['Building and Noise'] <- building_noise_total
  }
  base_colors <- c(Vegetation = color.veg, Ground = color.ground, Unclassified = color.unclass, Building = color.build, Noise = color.noise)
  df_pie <- data.frame(Class = names(class_sums), Count = as.numeric(class_sums))
  ggplot(df_pie, aes(x = '', y = Count, fill = Class)) +
    geom_bar(stat = 'identity', width = 1, color = 'black', alpha = 1) +
    coord_polar('y', start = 0) +
    scale_fill_manual(values = base_colors[names(class_sums)]) +
    theme_void() +
    labs(title = 'Lidar Classification Distribution') +
    theme(plot.title = element_text(hjust = 0.5, size = 18))

  # plotly::ggplotly(p) #doesn't work with pie chart - just leave as ggplot
  
  # if (!is.na(outFile)) {
  #   ggsave(outFile, p, width = 7, height = 7, dpi = 300)
  # } else {
  #   print(p)
  # }
}

# Summarize validity extremes (min/max by site and sensor)
summarize_validity_extremes <- function(df, mode = 'DSM', year = NA, visit = NA, payload = NA, coverage_column = 'DSM', min_coverage = 0.90) {
  if (mode == 'DSM') {
    validity_columns <- c('DSM_interpolate_distance', 'PointDensityDsm')
  } else if (mode == 'NonDSM') {
    validity_columns <- c('DTM_interpolate_distance', 'PointDensityDtm')
  } else {
    stop('Mode must be either "DSM" or "NonDSM"')
  }
  validity_columns <- c(validity_columns, 'VerticalUncertainty', 'HorizontalUncertainty')
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(visit)) filtered_df <- filtered_df[filtered_df$Visit == visit, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (coverage_column %in% colnames(filtered_df)) {
    filtered_df <- filtered_df[filtered_df[[coverage_column]] >= min_coverage, ]
  }
  filtered_df <- filtered_df[complete.cases(filtered_df[, validity_columns]), ]
  if (nrow(filtered_df) == 0) return('No valid data found after applying filters and coverage threshold.')
  filtered_df$Validity <- apply(filtered_df[, validity_columns, drop = FALSE], 1, min)
  site_validity <- aggregate(Validity ~ Site, filtered_df, mean)
  sensor_validity <- aggregate(Validity ~ LidarSensor, filtered_df, mean)
  result <- list(
    'Lowest Validity Site' = site_validity$Site[which.min(site_validity$Validity)],
    'Lowest Validity Site Value' = min(site_validity$Validity),
    'Highest Validity Site' = site_validity$Site[which.max(site_validity$Validity)],
    'Highest Validity Site Value' = max(site_validity$Validity),
    'Lowest Validity LidarSensor' = sensor_validity$LidarSensor[which.min(sensor_validity$Validity)],
    'Lowest Validity LidarSensor Value' = min(sensor_validity$Validity),
    'Highest Validity LidarSensor' = sensor_validity$LidarSensor[which.max(sensor_validity$Validity)],
    'Highest Validity LidarSensor Value' = max(sensor_validity$Validity)
  )
  return(result)
}

# Pie chart of validity contributors
plot_validity_contributors_pie <- function(df, mode = 'DSM', year = NA, site = NA, visit = NA, payload = NA, lidar_sensor = NA, outFile = NA) {
  if (mode == 'DSM') {
    validity_columns <- c('DSM_interpolate_distance', 'PointDensityDsm')
  } else if (mode == 'NonDSM') {
    validity_columns <- c('DTM_interpolate_distance', 'PointDensityDtm')
  } else {
    stop('Mode must be either "DSM" or "NonDSM"')
  }
  validity_columns <- c(validity_columns, 'VerticalUncertainty', 'HorizontalUncertainty')
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(site)) filtered_df <- filtered_df[filtered_df$Site == site, ]
  if (!is.na(visit)) filtered_df <- filtered_df[filtered_df$Visit == visit, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(lidar_sensor)) filtered_df <- filtered_df[filtered_df$LidarSensor == lidar_sensor, ]
  filtered_df <- filtered_df[complete.cases(filtered_df[, validity_columns]), ]
  if (nrow(filtered_df) == 0) { 
    message('No data available after applying filters.')
    blankplot <- ggplot() +
      theme_void() +      
      annotate("text", x = 0.5, y = 0.5, label = "No data for this site. Choose a site from the plot above.", size = 6, hjust = 0.5, vjust = 0.5)
    
    return(blankplot) 
    }
  # For each unique Year-Site-Visit, get the column with the minimum value
  unique_rows <- filtered_df[!duplicated(filtered_df[, c('Year', 'Site', 'Visit')]), ]
  min_cols <- apply(unique_rows[, validity_columns, drop = FALSE], 1, function(row) validity_columns[which.min(row)])
  contributors <- as.factor(min_cols)
  df_pie <- as.data.frame(table(contributors))
  colnames(df_pie) <- c('Contributor', 'Count')
  color_map <- c(
    'DTM_interpolate_distance' = '#6baed6',
    'DSM_interpolate_distance' = '#6baed6',
    'PointDensityDtm' = '#fdd835',
    'PointDensityDsm' = '#fdd835',
    'VerticalUncertainty' = '#bcbddc',
    'HorizontalUncertainty' = '#a1d99b'
  )
  ggplot(df_pie, aes(x = '', y = Count, fill = Contributor)) +
    geom_bar(stat = 'identity', width = 1, color = 'black') +
    coord_polar('y', start = 0) +
    scale_fill_manual(values = color_map) +
    theme_void() +
    theme(plot.title = element_text(hjust = 0.5, size = 18)) +
    labs(title = paste0('Limiting Factors for Data Validity (', mode, ')'))
  # if (!is.na(outFile)) {
  #   ggsave(outFile, p, width = 7, height = 7, dpi = 300)
  # } else {
  #   print(p)
  # }
}

# Stacked bar of validity contributors by group
plot_validity_contributors_stacked_bar <- function(df, by = 'Site', mode = 'DSM', year = NA, visit = NA, payload = NA, outFile = NA) {
  if (mode == 'DSM') {
    validity_columns <- c('DSM_interpolate_distance', 'PointDensityDsm')
  } else if (mode == 'NonDSM') {
    validity_columns <- c('DTM_interpolate_distance', 'PointDensityDtm')
  } else {
    stop('Mode must be either "DSM" or "NonDSM"')
  }
  validity_columns <- c(validity_columns, 'VerticalUncertainty', 'HorizontalUncertainty')
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(visit)) filtered_df <- filtered_df[filtered_df$Visit == visit, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  req_cols <- c(validity_columns, by)
  filtered_df <- filtered_df[complete.cases(filtered_df[, req_cols]), ]
  if (nrow(filtered_df) == 0) { message('No data available after applying filters.'); return() }
  unique_rows <- filtered_df[!duplicated(filtered_df[, c('Year', 'Site', 'Visit')]), ]
  min_cols <- apply(unique_rows[, validity_columns, drop = FALSE], 1, function(row) validity_columns[which.min(row)])
  contributors <- data.frame(Group = unique_rows[[by]], Contributor = min_cols)
  summary_df <- as.data.frame(table(contributors$Group, contributors$Contributor))
  colnames(summary_df) <- c(by, 'Contributor', 'Count')
  summary_df <- summary_df %>% group_by(.data[[by]]) %>% mutate(Percent = Count / sum(Count) * 100)
  color_map <- c(
    'DTM_interpolate_distance' = '#6baed6',
    'DSM_interpolate_distance' = '#6baed6',
    'PointDensityDtm' = '#fdd835',
    'PointDensityDsm' = '#fdd835',
    'VerticalUncertainty' = '#bcbddc',
    'HorizontalUncertainty' = '#a1d99b'
  )
  p <- ggplot(summary_df, aes(x = .data[[by]], y = Percent, fill = Contributor)) +
    geom_bar(stat = 'identity', position = 'stack', color = 'black') +
    scale_fill_manual(values = color_map) +
    labs(y = 'Percent of Sites', x = by, title = paste0('Validity Contributors by ', by, ' (', mode, ' mode)')) +
    theme_classic() +
    theme(axis.text.x = element_text(angle = 90, hjust = 1)) +
    scale_y_continuous(limits = c(0, 100), expand = c(0, 0))
  
  plotly::ggplotly(p)
  
  # if (!is.na(outFile)) {
  #   ggsave(outFile, p, width = 12, height = 7, dpi = 300)
  # } else {
  #   print(p)
  # }

}

#

#' Plot area coverage of selected products, filtered by year, site, visit, Payload, and/or LidarSensor.
#' @param df DataFrame with 'Year', 'Site', 'Visit', 'TotalArea', 'Payload', 'LidarSensor', and product columns like 'DTM', 'DSM', etc.
#' @param year Filter by year if provided.
#' @param site Filter by site name/code if provided.
#' @param visit Filter by visit if provided.
#' @param products List of product columns to include (default: all).
#' @param as_percent If TRUE, shows coverage as percentage of total area.
#' @param data_validity If TRUE, multiplies each product by the appropriate validity column.
#' @param payload Filter by Payload type if provided.
#' @param lidar_sensor Filter by LidarSensor if provided.
#' @param return_data If TRUE, returns the data values used for the plot.
#' @param outFile If provided, saves the plot to this file.
plot_product_coverage <- function(df, year = NA, site = NA, visit = NA, products = NA, as_percent = FALSE, data_validity = FALSE, payload = NA, lidar_sensor = NA, return_data = FALSE, outFile = NA) {
  default_products <- c('DTM', 'DSM', 'CHM', 'Slope', 'Aspect')
  if (is.na(products)) {
    products <- default_products
  } else {
    invalid <- setdiff(products, colnames(df))
    if (length(invalid) > 0) stop(paste('Invalid product columns:', paste(invalid, collapse = ', ')))
  }
  # Step 1: Apply filters
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(site)) filtered_df <- filtered_df[filtered_df$Site == site, ]
  if (!is.na(visit)) filtered_df <- filtered_df[filtered_df$Visit == visit, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(lidar_sensor)) filtered_df <- filtered_df[filtered_df$LidarSensor == lidar_sensor, ]
  if (nrow(filtered_df) == 0) {
    message('No data found for the given filters.')
    return()
  }
  # Step 2: Apply validity adjustments per product if requested
  df_area <- filtered_df
  for (col in products) {
    validity_factor <- 1.0
    if (data_validity) {
      if (col %in% c('DTM', 'Slope', 'Aspect') && 'DataValidityNonDsm' %in% colnames(filtered_df)) {
        validity_factor <- filtered_df$DataValidityNonDsm
      } else if (col %in% c('DSM', 'CHM') && 'DataValidityDsm' %in% colnames(filtered_df)) {
        validity_factor <- filtered_df$DataValidityDsm
      }
      plottitle <- 'Product Coverage Validity -'
    }else{
      plottitle <- 'Product Coverage Completeness -'
    }
    df_area[[col]] <- filtered_df[[col]] * filtered_df$TotalArea * validity_factor
  }
  # Step 3: Determine aggregation
  area_sum <- colSums(df_area[, products, drop = FALSE], na.rm = TRUE)
  total_area <- sum(filtered_df$TotalArea, na.rm = TRUE)
  title_parts <- c()
  if (!is.na(year)) title_parts <- c(title_parts, paste('Year:', year))
  if (!is.na(site)) title_parts <- c(title_parts, paste('Site:', site))
  if (!is.na(visit)) title_parts <- c(title_parts, paste('Visit:', visit))
  if (!is.na(payload)) title_parts <- c(title_parts, paste('Payload:', payload))
  if (!is.na(lidar_sensor)) title_parts <- c(title_parts, paste('LidarSensor:', lidar_sensor))
  title <- if (length(title_parts) > 0) paste(title_parts, collapse = ', ') else 'All Data'
  # Step 4: Prepare Data for Returning
  if (return_data) {
    data_values <- if (as_percent) area_sum / total_area * 100 else area_sum
    return(list(data = data_values, title = title))
  }
  # Step 5: Plot
  if (as_percent) {
    data_to_plot <- round(area_sum / total_area * 100, 2)
    ylabel <- 'Percent Area Covered (%)'
  } else {
    data_to_plot <- area_sum
    ylabel <- 'Area Covered (m²)'
  }
  # muted_blue <- '#1f78b4'
  # darker_red <- '#b22222'
  colors <- if (as_percent) ifelse(data_to_plot < 80, color.below80, color.above80) else color.above80
  df_plot <- data.frame(Product = names(data_to_plot), Value = as.numeric(data_to_plot))
  p <- ggplot(df_plot, aes(x = Product, y = Value, fill = Product)) +
    geom_bar(stat = 'identity', color = 'black', alpha = 1) +
    scale_fill_manual(values = rep(colors, length.out = length(data_to_plot))) +
    labs(y = ylabel, x = 'Product', title = paste(plottitle, title)) +
    theme_classic() +
    theme(
      # axis.text.x = element_text(angle = 45, hjust = 1),
      legend.position = 'none') +
    if (as_percent) {
      scale_y_continuous(limits = c(0, 100), expand = c(0, 0))
    } else {
      scale_y_continuous(expand = expansion(mult = c(0, 0.05)))
    }
  
  plotly::ggplotly(p)
  
  # if (!is.na(outFile)) {
  #   ggsave(outFile, p, width = 9, height = 5, dpi = 300)
  # } else {
  #   print(p)
  # }
}


#' Plot area coverage for each value in a filter column (e.g., Payload, LidarSensor, Site, Year)
#' for the selected products, with multiple bars for each filter value.
#' @param df DataFrame with 'Year', 'Site', 'Visit', 'TotalArea', 'Payload', 'LidarSensor', and product columns like 'DTM', 'DSM', etc.
#' @param filter_column The column to filter by (e.g., 'Payload', 'LidarSensor', 'Site', 'Year').
#' @param filter_values List of filter values to plot (e.g., c('LiDAR', 'Multispectral')).
#' @param products List of product columns to include (default: all).
#' @param as_percent If TRUE, shows coverage as percentage of total area.
#' @param data_validity If TRUE, multiplies each product by the appropriate validity column.
#' @param outFile If provided, saves the plot to this file.
plot_multiple_filters <- function(df, filter_column, filter_values, products = NA, as_percent = FALSE, data_validity = FALSE, outFile = NA) {
  default_products <- c('DTM', 'DSM', 'CHM', 'Slope', 'Aspect')
  if (is.na(products)) products <- default_products
  data_to_plot_all <- list()
  for (filter_value in filter_values) {
    message(sprintf('Processing %s: %s', filter_column, filter_value))
    filter_args <- list()
    filter_args[[filter_column]] <- filter_value
    res <- do.call(plot_product_coverage, c(list(df = df, products = products, as_percent = as_percent, data_validity = data_validity, return_data = TRUE), filter_args))
    data_to_plot_all[[as.character(filter_value)]] <- as.numeric(res$data)
  }
  df_plot <- as.data.frame(do.call(rbind, data_to_plot_all))
  colnames(df_plot) <- products
  df_plot[[filter_column]] <- rownames(df_plot)
  df_long <- tidyr::pivot_longer(df_plot, cols = products, names_to = 'Product', values_to = 'Value')
  p <- ggplot(df_long, aes_string(x = filter_column, y = 'Value', fill = 'Product')) +
    geom_bar(stat = 'identity', position = 'dodge', alpha = 1) +
    labs(y = if (as_percent) 'Percent Area Covered (%)' else 'Area Covered (m²)', x = filter_column, title = paste('Product Coverage by', filter_column)) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1))
  # if (!is.na(outFile)) {
  #   ggsave(outFile, p, width = 10, height = 6, dpi = 300)
  # } else {
  #   print(p)
  # }
}

#' Plot either percentages or total areas (km²) for the selected Site, Year, and Visit combination.
#' @param df DataFrame with 'Site', 'Year', 'Visit', 'TotalArea', 'WeatherRed', 'WeatherGreen', 'WeatherYellow'.
#' @param site Filter by site if provided.
#' @param year Filter by year if provided.
#' @param visit Filter by visit if provided.
#' @param output_mode 'percent' or 'area' (default is 'percent').
#' @param outputFile If provided, saves the plot to this file.
plot_aggregated_percentages <- function(df, site = NA, year = NA, visit = NA, output_mode = 'percent', outputFile = NA) {
  # Filter the DataFrame based on input or use the whole DataFrame if no filters are provided
  if (!is.na(site) && !is.na(year) && !is.na(visit)) {
    rows <- df[df$Site == site & df$Year == year & df$Visit == visit, ]
  } else if (!is.na(site) && !is.na(year)) {
    rows <- df[df$Site == site & df$Year == year, ]
  } else if (!is.na(site)) {
    rows <- df[df$Site == site, ]
  } else if (!is.na(year)) {
    rows <- df[df$Year == year, ]
  } else if (!is.na(visit)) {
    rows <- df[df$Visit == visit, ]
  } else {
    rows <- df
  }
  if (nrow(rows) == 0) {
    message('No data found for the provided filter.')
    return()
  }
  total_area <- sum(rows$TotalArea, na.rm = TRUE)
  if (output_mode == 'percent') {
    weighted_red <- sum(rows$WeatherRed * rows$TotalArea, na.rm = TRUE) / total_area
    weighted_green <- sum(rows$WeatherGreen * rows$TotalArea, na.rm = TRUE) / total_area
    weighted_yellow <- sum(rows$WeatherYellow * rows$TotalArea, na.rm = TRUE) / total_area
    total_percentage <- weighted_red + weighted_green + weighted_yellow
    missing_percentage <- if (total_percentage < 100) 100 - total_percentage else 0
    labels <- c('Poor', 'Good', 'Moderate')
    colors <- c('#cc0000', '#338a33', '#b38f00')
    if (missing_percentage > 0) {
      labels <- c(labels, 'Missing')
      colors <- c(colors, '#0051cc')
      values <- c(weighted_red, weighted_green, weighted_yellow, missing_percentage)
    } else {
      values <- c(weighted_red, weighted_green, weighted_yellow)
    }
    bar_values <- values
    ylabel <- 'Percent (%)'
  } else if (output_mode == 'area') {
    total_red_area <- sum((rows$WeatherRed / 100) * rows$TotalArea, na.rm = TRUE) / 1e6
    total_green_area <- sum((rows$WeatherGreen / 100) * rows$TotalArea, na.rm = TRUE) / 1e6
    total_yellow_area <- sum((rows$WeatherYellow / 100) * rows$TotalArea, na.rm = TRUE) / 1e6
    total_reported_area <- total_red_area + total_green_area + total_yellow_area
    missing_area <- if (total_reported_area < total_area / 1e6) (total_area / 1e6) - total_reported_area else 0
    labels <- c('Poor', 'Good', 'Moderate')
    colors <- c('#cc0000', '#338a33', '#b38f00')
    if (missing_area > 0) {
      labels <- c(labels, 'Missing')
      colors <- c(colors, '#0051cc')
      values <- c(total_red_area, total_green_area, total_yellow_area, missing_area)
    } else {
      values <- c(total_red_area, total_green_area, total_yellow_area)
    }
    bar_values <- values
    ylabel <- 'Area (km²)'
  }
  df_bar <- data.frame(Label = labels, Value = bar_values)
  p1 <- ggplot(df_bar, aes(x = Label, y = Value, fill = Label)) +
    geom_bar(stat = 'identity', color = 'black', alpha = 1) +
    scale_fill_manual(values = colors) +
    labs(y = ylabel, x = '', title = paste('Site:', ifelse(is.na(site), 'All Sites', site), 'Year:', ifelse(is.na(year), 'All Years', year), 'Visit:', ifelse(is.na(visit), 'All Visits', visit))) +
    theme(axis.text.x = element_text(angle = 0, hjust = 0.5))
  df_pie <- df_bar
  p2 <- ggplot(df_pie, aes(x = '', y = Value, fill = Label)) +
    geom_bar(stat = 'identity', width = 1, color = 'black', alpha = 1) +
    coord_polar('y', start = 0) +
    scale_fill_manual(values = colors) +
    theme_void() +
    labs(title = 'Weather Distribution')
  gridExtra::grid.arrange(p1, p2, ncol = 2)
  if (!is.na(outputFile)) {
    ggsave(outputFile, p1, width = 6, height = 5, dpi = 300)
  }
}

#' Plot a simple bar chart of average validity by group (Site or LidarSensor), for DSM or NonDSM mode.
#' @param df DataFrame with validity columns and metadata.
#' @param group_by Column to group by ('Site' or 'LidarSensor').
#' @param mode 'DSM' or 'NonDSM'.
#' @param year Filter by year if provided.
#' @param site Filter by site if provided.
#' @param visit Filter by visit if provided.
#' @param payload Filter by payload if provided.
#' @param lidar_sensor Filter by lidar_sensor if provided.
#' @param min_coverage Minimum DSM coverage required (default 90).
#' @param outFile If provided, saves the plot to this file.
plot_simple_validity_bar <- function(df, group_by = 'Site', mode = 'DSM', year = NA, site = NA, visit = NA, payload = NA, lidar_sensor = NA, min_coverage = 0.90, outFile = NA) {
  # Choose validity columns based on mode
  if (mode == 'DSM') {
    validity_columns <- c('DSM_interpolate_distance', 'PointDensityDsm', 'VerticalUncertainty', 'HorizontalUncertainty')
  } else if (mode == 'NonDSM') {
    validity_columns <- c('DTM_interpolate_distance', 'PointDensityDtm', 'VerticalUncertainty', 'HorizontalUncertainty')
  } else {
    stop('mode must be either "DSM" or "NonDSM"')
  }
  # Filter by metadata
  filtered_df <- df
  if (!is.na(year)) filtered_df <- filtered_df[filtered_df$Year == year, ]
  if (!is.na(site)) filtered_df <- filtered_df[filtered_df$Site == site, ]
  if (!is.na(visit)) filtered_df <- filtered_df[filtered_df$Visit == visit, ]
  if (!is.na(payload)) filtered_df <- filtered_df[filtered_df$Payload == payload, ]
  if (!is.na(lidar_sensor)) filtered_df <- filtered_df[filtered_df$LidarSensor == lidar_sensor, ]
  # Coverage filter (only for DSM mode, as in Python)
  if ('DSM' %in% colnames(filtered_df)) {
    filtered_df <- filtered_df[filtered_df$DSM >= min_coverage, ]
  }
  # Drop rows with missing validity data
  filtered_df <- filtered_df[complete.cases(filtered_df[, validity_columns]), ]
  if (nrow(filtered_df) == 0) {
    message('No valid data after filtering.')
    return()
  }
  # Calculate overall validity per row (minimum value of validity metrics)
  filtered_df$OverallValidity <- apply(filtered_df[, validity_columns, drop = FALSE], 1, min)
  # Group by Site or Sensor and take the mean
  summary <- aggregate(OverallValidity ~ get(group_by), filtered_df, mean)
  colnames(summary)[1] <- group_by
  # Plot
  p <- ggplot(summary, aes_string(x = group_by, y = 'OverallValidity')) +
    geom_bar(stat = 'identity', fill = color.blue, color = 'black') +
    labs(y = 'Average Validity (lower is better)', x = group_by, title = paste('Overall Validity by', group_by, '(', mode, ')')) +
    theme_classic() +
    theme(axis.text.x = element_text(angle = 90, hjust = 1)) +
    scale_y_continuous(limits = c(0, 1), expand = c(0, 0))
  
  plotly::ggplotly(p)
  
  # if (!is.na(outFile)) {
  #   ggsave(outFile, p, width = 10, height = 6, dpi = 300)
  # } else {
  #   print(p)
  # }
}