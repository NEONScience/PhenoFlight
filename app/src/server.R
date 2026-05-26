### Project Info ####
#****************************************************#
# Project: PhenoFlight                               #
# AOP Contact: jmusinsky@battelleecology.org         #
# National Ecological Observatory Network, Battelle  #
#****************************************************#


### Define Server function for PhenoFlight application ####
server <-function(input, output, session) {
  # Hide the loading screen once server is ready
  waiter_hide()
  
  # Function to transform paths from database to the new file structure
  transformFilePath <- function(path, file_type) {
    if(is.na(path) || is.null(path)) return(NA)
    
    # Extract just the filename
    filename <- basename(path)
    
    # Map to new directory structure based on file type - this needs to match structure in GCS bucket
    if(file_type == "phenocam") {
      return(file.path("phenoflight/phenocam", filename))
    } else if(file_type == "geotiff" || file_type == "tif") {
      return(file.path("phenoflight/rasters", filename))
    } else if(file_type == "shapefile" || file_type == "geojson") {
      return(file.path("phenoflight/shapefiles", filename))
    }
    
    # Return original if no mapping found
    return(path)
  }
  
  # Function to check if a file exists and return a valid path or NA
  validateFilePath <- function(path) {
    if(is.na(path) || is.null(path)) return(NA)
    
    if(file.exists(path)) {
      return(path)
    }
    
    # Try alternative directory structures
    possible_paths <- c(
      path,
      file.path("www/phenocam", basename(path)),
      file.path("data/rasters", basename(path)),
      file.path("data/shapefiles", basename(path))
    )
    
    for(alt_path in possible_paths) {
      if(file.exists(alt_path)) {
        return(alt_path)
      }
    }
    
    # Return NA if no valid path found
    warning(paste("File not found:", path))
    return(NA)
  }
  
  # Dynamic year selector based on EVI source
  output$year_selector <- renderUI({
    if(is.null(input$evi_source) || input$evi_source == "MODIS") {
      choices <- paste0('YR_', 2003:2024)
      selected <- 'YR_2024'
    } else {
      choices <- paste0('YR_', 2016:2025)
      selected <- 'YR_2025'
    }
    selectInput("year", "Year to Highlight:", choices = choices, selected = selected)
  })
  
  # Dynamic EVI source title
  output$evi_source_title <- renderUI({
    if(is.null(input$evi_source) || input$evi_source == "MODIS") {
      source_text <- "MODIS EVI Data (MOD13Q1.006 Terra & MYD13Q1.006 Aqua)"
    } else {
      source_text <- "Harmonized Landsat-Sentinel EVI Data (NASA HLS v2.0)"
    }
    tags$div(
      style = "text-align: center; margin-top: 0px; margin-bottom: 5px;",
      tags$strong(style = "font-size: 16px;", source_text)
    )
  })

  #df_subset reactive ----
  df_subset <- reactive({
    req(input$year)

    # Select table and years based on EVI source
    if(is.null(input$evi_source) || input$evi_source == "MODIS") {
      evi_table <- "modis_evi_slopderiv_long"
      evi_years <- 2003:2024
    } else {
      evi_table <- "hls_evi_slopderiv_long"
      evi_years <- 2016:2025
    }

    # Build dynamic CASE WHEN clauses
    case_whens <- paste0(
      "MAX(CASE WHEN mes.year = ", evi_years, " THEN mes.evi_value END) as yr_", evi_years,
      collapse = ",\n      "
    )

    # MODIS: use pre-computed mean column; HLS: mean column is per-year, compute from evi_value
    mean_expr <- if(is.null(input$evi_source) || input$evi_source == "MODIS") {
      "AVG(mes.mean)"
    } else {
      "AVG(mes.evi_value)"
    }

    df1 <- dbGetQuery(conn, glue("
    SELECT
      mes.site_id,
      mes.veg_type,
      mes.veg_desc,
      mes.doy,
      {case_whens},
      {mean_expr} as mean,
      si.domain_site
    FROM site_info si
    JOIN {evi_table} mes
    ON si.site_id = mes.site
    WHERE si.domain_site = '{input$site}'
    GROUP BY mes.site_id, si.domain_site, mes.veg_type, mes.veg_desc, mes.doy
    ORDER BY mes.doy"))

    # Dynamic rename: yr_XXXX -> YR_XXXX
    rename_pairs <- setNames(paste0("yr_", evi_years), paste0("YR_", evi_years))
    df1 <- df1 %>% rename(!!!rename_pairs, DOY = doy, MEAN = mean)

    data.frame(df1)
  })
  
  # Create data frame for table under plot
  #df_data_subset reactive ----
  df_data_subset <- reactive({
    req(input$year)

    year_num <- sub("YR_", "", input$year)

    # Select mean and annual tables based on EVI source
    # HLS tables use domain_site ("D01 BART") as site_id, MODIS uses bare site_id ("BART")
    if(is.null(input$evi_source) || input$evi_source == "MODIS") {
      mean_tbl <- "mean_evi"
      annual_tbl <- "annual_evi"
      site_join_col <- "si.site_id"
    } else {
      mean_tbl <- "mean_hls_evi"
      annual_tbl <- "annual_hls_evi"
      site_join_col <- "si.domain_site"
    }

    query <- glue("SELECT si.site_id, si.domain_site,
          p.veg_type, p.veg_desc,
          TO_CHAR(p.mean_phenocam_start::date, 'Mon-DD') as mean_phenocam_start,
          TO_CHAR(p.mean_phenocam_end::date, 'Mon-DD') as mean_phenocam_end,
          TO_CHAR(me.mean_evi_start::date, 'Mon-DD') as mean_evi_start,
          TO_CHAR(me.mean_evi_end::date, 'Mon-DD') as mean_evi_end,
          me.stdev,
          TO_CHAR(s.survey_start::date, 'YYYY-MM-DD') as survey_start,
          TO_CHAR(s.survey_end::date, 'YYYY-MM-DD') as survey_end,
          TO_CHAR(ae.evi_start::date, 'YYYY-MM-DD') as evi_start,
          TO_CHAR(ae.evi_end::date, 'YYYY-MM-DD') as evi_end
          FROM phenocam p
          JOIN site_info si ON si.site_id = p.site_id
          JOIN {mean_tbl} me ON {site_join_col} = me.site_id
          JOIN surveys s ON s.site_id = si.site_id
            AND s.survey_year = '{year_num}'
          JOIN {annual_tbl} ae ON ae.site_id = {site_join_col}
            AND ae.survey_year::text = s.survey_year
          WHERE si.domain_site = '{input$site}'")

    df2 <- dbGetQuery(conn, query)

    df2 <- df2 %>%
      rename(
        "Site ID" = site_id,
        "Domain & Site" = domain_site,
        "Veg ID" = veg_type,
        "Veg Type" = veg_desc,
        "Mean PhenoCam PG Start" = mean_phenocam_start,
        "Mean PhenoCam PG End" = mean_phenocam_end,
        "Mean EVI PG Start" = mean_evi_start,
        "Mean EVI PG End" = mean_evi_end,
        "Std Dev" = stdev,
        "Survey Start" = survey_start,
        "Survey End" = survey_end,
        "Actual EVI Start" = evi_start,
        "Actual EVI End" = evi_end
      )
    df2
  })
  
  #df_data_subset2 reactive ----
  df_data_subset2 <- reactive({
    # conn3 <- dbConnect(
    #   RPostgres::Postgres(),
    #   dbname = db,
    #   host = db_host,
    #   port = db_port,
    #   user = db_user,
    #   password = db_pass
    # )
    
    req(input$year)
    # Extract year number from input$year
    year_num <- sub("YR_", "", input$year)

    # Select mean table and columns based on EVI source
    if(is.null(input$evi_source) || input$evi_source == "MODIS") {
      mean_join <- "LEFT JOIN mean_evi me ON me.site_id = si.site_id"
      mean_cols <- "me.mean_evi_mid, me.mean_evi_width"
    } else {
      mean_join <- "LEFT JOIN mean_hls_evi me ON me.site_id = si.domain_site"
      mean_cols <- paste0("(EXTRACT(DOY FROM me.mean_evi_start::date) + EXTRACT(DOY FROM me.mean_evi_end::date)) / 2.0 as mean_evi_mid, ",
                          "EXTRACT(DOY FROM me.mean_evi_end::date) - EXTRACT(DOY FROM me.mean_evi_start::date) as mean_evi_width")
    }

    print(paste("Processing request for site:", input$site, "year:", year_num))
    
    # More robust query with LEFT JOINs to handle missing related data
    df3 <- dbGetQuery(conn, 
                      glue("SELECT si.domain_site, si.nlcd_shp, si.fb_shp, si.tos_shp, si.fs_shp, wq.wqa_tif, 
      pi2.pheno_img, si.lat, si.lon, si.zoom, si.xrange, si.yrange, 
      si.nlcdtype, si.nlcdleg, si.nlcdlayername,
      s.survey_mid, s.survey_width, {mean_cols}, 
      '{year_num}' as survey_year  
      FROM site_info si
      LEFT JOIN surveys s ON si.site_id = s.site_id AND s.survey_year = '{year_num}'
      LEFT JOIN pheno_img pi2 ON pi2.site_id = si.site_id AND pi2.survey_year = '{year_num}'
      LEFT JOIN weather_qa wq ON wq.site_id = si.site_id AND wq.survey_year = '{year_num}'
      {mean_join}
      WHERE si.domain_site = '{input$site}'
      LIMIT 1"))
    
    print("Retrieved data structure:")
    print(str(df3))
    
    if(nrow(df3) > 0) {
      # Transform file paths
      df3$nlcd_shp <- sapply(df3$nlcd_shp, function(path) transformFilePath(path, "shapefile"))
      df3$fb_shp <- sapply(df3$fb_shp, function(path) transformFilePath(path, "shapefile"))
      df3$tos_shp <- sapply(df3$tos_shp, function(path) transformFilePath(path, "shapefile"))
      df3$fs_shp <- sapply(df3$fs_shp, function(path) transformFilePath(path, "shapefile"))
      df3$wqa_tif <- sapply(df3$wqa_tif, function(path) transformFilePath(path, "geotiff"))
      df3$pheno_img <- sapply(df3$pheno_img, function(path) transformFilePath(path, "phenocam"))
      
      df3 <- df3 %>% rename(
        NLCD_SHP = nlcd_shp, 
        FB_SHP = fb_shp, 
        TOS_SHP = tos_shp, 
        FS_SHP = fs_shp,
        WQA_TIF = wqa_tif, 
        PHENO_IMG = pheno_img, 
        LAT = lat, 
        LON = lon, 
        ZOOM = zoom, 
        XRANGE = xrange, 
        YRANGE = yrange, 
        NLCDTYPE = nlcdtype, 
        NLCDLEG = nlcdleg, 
        NLCDLAYERNAME = nlcdlayername,
        EVIMIDPOINT = mean_evi_mid, 
        EVIWIDTH = mean_evi_width,
        ACTUAL_SURVEY_MID = survey_mid,
        ACTUAL_SURVEY_WIDTH = survey_width
      )
    } else {
      # Create a default dataframe with site info
      df3 <- dbGetQuery(conn, glue("
      SELECT 
        domain_site, 
        nlcd_shp, fb_shp, tos_shp, fs_shp,
        lat, lon, zoom, xrange, yrange,
        nlcdtype, nlcdleg, nlcdlayername
      FROM site_info
      WHERE domain_site = '{input$site}'
      LIMIT 1
    "))
      
      if(nrow(df3) > 0) {
        # Add default values for missing columns
        df3$WQA_TIF <- NA
        df3$PHENO_IMG <- NA
        df3$EVIMIDPOINT <- NA
        df3$EVIWIDTH <- NA
        df3$ACTUAL_SURVEY_MID <- NA
        df3$ACTUAL_SURVEY_WIDTH <- NA
        df3$survey_year <- year_num
        
        df3 <- df3 %>% rename(
          NLCD_SHP = nlcd_shp, 
          FB_SHP = fb_shp, 
          TOS_SHP = tos_shp,
          FS_SHP = fs_shp, 
          LAT = lat, 
          LON = lon, 
          ZOOM = zoom, 
          XRANGE = xrange, 
          YRANGE = yrange, 
          NLCDTYPE = nlcdtype, 
          NLCDLEG = nlcdleg, 
          NLCDLAYERNAME = nlcdlayername
        )
      } else {
        warning("No site info found - creating empty dataframe")
        df3 <- data.frame(
          domain_site = input$site,
          NLCD_SHP = NA, FB_SHP = NA, TOS_SHP = NA, FS_SHP = NA, WQA_TIF = NA, 
          PHENO_IMG = NA, LAT = NA, LON = NA, ZOOM = NA, XRANGE = NA, YRANGE = NA,
          NLCDTYPE = NA, NLCDLEG = NA, NLCDLAYERNAME = NA,
          EVIMIDPOINT = NA, EVIWIDTH = NA, ACTUAL_SURVEY_MID = NA, 
          ACTUAL_SURVEY_WIDTH = NA, survey_year = year_num
        )
      }
    }
   
    # dbDisconnect(conn3)
    print("Final column names:")
    print(names(df3))
    data.frame(df3)
  })
  
  # Display EVI plot
  output$phenoPlot <- renderPlotly({
    req(input$year)
    df <- df_subset()
    req(input$year %in% names(df))

    # Get years and label based on EVI source
    if(is.null(input$evi_source) || input$evi_source == "MODIS") {
      evi_years <- 2003:2024
      evi_label <- "MODIS EVI"
    } else {
      evi_years <- 2016:2025
      evi_label <- "HLS EVI"
    }

    # Build base plot with first background year trace
    first_col <- paste0("YR_", evi_years[1])
    p <- plot_ly(x = df$DOY, y = df[[first_col]],
                 type = 'scatter', mode = 'lines',
                 name = as.character(evi_years[1]),
                 line = list(width = 1, dash = "dash"))

    # Add remaining background year traces
    for(yr in evi_years[-1]) {
      col_name <- paste0("YR_", yr)
      if(col_name %in% names(df)) {
        p <- add_trace(p, x = df$DOY, y = df[[col_name]],
                       type = 'scatter', mode = 'lines',
                       name = as.character(yr),
                       line = list(width = 1, dash = "dash"))
      }
    }

    # Add highlighted year
    p <- add_trace(p, x = df$DOY, y = df[[input$year]],
                   type = 'scatter', mode = 'lines+markers',
                   marker = list(color = 'orange', symbol = 'square', size = 6,
                                 line = list(color = 'black', width = 1)),
                   name = "Highlighted Year",
                   line = list(color = 'red', width = 2, dash = "line"))

    # Add mean
    p <- add_trace(p, x = df$DOY, y = df$MEAN,
                   type = 'scatter', mode = 'lines+markers',
                   marker = list(color = 'green', symbol = 'triangle-up', size = 10,
                                 line = list(color = 'yellow', width = 1)),
                   name = "MEAN",
                   line = list(color = 'black', dash = 'line', width = 3))

    # Add mean EVI peak greenness window bar
    p <- add_trace(p, x = df_data_subset2()$EVIMIDPOINT, y = 1,
                   width = df_data_subset2()$EVIWIDTH,
                   type = 'bar', color = I('dark green'),
                   name = "Mean EVI Peak Greenness Window", opacity = 0.2)

    # Add AOP survey dates bar
    p <- add_trace(p, x = df_data_subset2()$ACTUAL_SURVEY_MID, y = 1,
                   width = df_data_subset2()$ACTUAL_SURVEY_WIDTH,
                   type = 'bar', color = I('orange'),
                   name = "AOP Survey Dates for Highlighted Year", opacity = 0.5)

    p <- layout(p,
                xaxis = list(
                  title = "DATE",
                  tickvals = month_breaks,
                  ticktext = month_labels,
                  tickangle = 45
                ),
                yaxis = list(
                  title = evi_label,
                  range = c(0, as.numeric(df_data_subset2()$YRANGE[1]))
                ))
    p
  })
  
  # Display phenocam image
  output$phenoImage <- renderImage({
    req(df_data_subset2()$PHENO_IMG)
    
    # Take just the first image path if multiple exist
    # image_path <- sub('www/','',df_data_subset2()$PHENO_IMG[1])
    image_path <- df_data_subset2()$PHENO_IMG[1]
    
    image_name <- basename(image_path)
    #download phenocam from GCS ----
    temp.image <- googleCloudStorageR::gcs_get_object(
      object_name = image_path,
      overwrite = TRUE,
      saveToDisk = file.path(tempdir(),image_name)
    )
   
    # Check if file exists
    if(!file.exists(file.path(tempdir(), image_name))) {
      warning(paste("Image file not found:", image_path))
      # Return a default/placeholder image
      return(list(
        src = "www/images/placeholder.jpg",
        contentType = "image/jpg",
        width = "100%",
        height = "auto",
        deleteFile = FALSE
      ))
    }
    
    list(
      src = file.path(tempdir(),image_name),
      contentType = "image/jpg",
      width = "100%",
      height = "auto",
      deleteFile = FALSE
    )
  }, deleteFile = FALSE)
  
  # Display table ----
  output$phenoTable <- renderTable({
    df_data_subset()
  }, bordered = TRUE, digits = 2)
  
  #Display map ----
  output[["pheno_map"]] <- renderLeaflet({
    req(df_data_subset2())
    print("Starting map render")
    print("WQA_TIF path:")
    print(df_data_subset2()$WQA_TIF)
    
    # Initialize map
    map <- leaflet() %>% 
      setView(lng = df_data_subset2()$LON[1], 
              lat = df_data_subset2()$LAT[1], 
              zoom = df_data_subset2()$ZOOM[1])
    
    # Add base layers
    map <- map %>%
      addProviderTiles(providers$Esri.WorldShadedRelief, group = "Shaded Relief") %>%
      addProviderTiles(providers$Esri.WorldImagery, group = "Satellite Imagery")
    
    # Add NLCD layer
    nlcd_active <- FALSE  # Flag to track if NLCD layer is added
    nlcd_legend_url <- NULL  # Store legend URL
    
    tryCatch({
      if(!is.null(df_data_subset2()$NLCDTYPE)) {
        map <- map %>%
          addWMSTiles(df_data_subset2()$NLCDTYPE[1], 
                      layers = df_data_subset2()$NLCDLAYERNAME[1],
                      group = "Land Cover (NLCD 2016)",
                      options = WMSTileOptions(format = "image/png", transparent = TRUE))
        
        if(!is.null(df_data_subset2()$NLCDLEG)) {
          nlcd_legend_url <- df_data_subset2()$NLCDLEG[1]
          nlcd_active <- TRUE
        }
      }
    }, error = function(e) {
      warning(paste("Error adding WMS layers:", e$message))
    })
    
    # Try to add cloud cover raster if file exists
    tryCatch({
      wqa_file <- df_data_subset2()$WQA_TIF[1]
      
      #download raster from gcs ----
      # image_path <- df_data_subset2()$WQA_TIF[1]
      image_name <- basename(wqa_file)
      temp.raster <-googleCloudStorageR::gcs_get_object(
        object_name = wqa_file,
        overwrite = TRUE,
        saveToDisk = file.path(tempdir(), image_name)
      )
      wqa_temp_file <- file.path(tempdir(), image_name)
      
      print("Checking cloud cover file:")
      print(wqa_file)
      
      if(!is.null(wqa_file) && file.exists(wqa_temp_file)) {
        # Get the first 5 characters of the filename to determine file type
        file_basename <- basename(wqa_file)
        file_prefix <- substr(file_basename, 1, 5)
        
        # Extract year more robustly
        if(grepl("^c20[0-9]{2}", file_prefix)) {
          year_num <- as.numeric(substr(file_prefix, 2, 5))
          print(paste("Extracted year:", year_num))
        } else {
          # Default to classification format if pattern doesn't match
          print("Could not extract year from filename, defaulting to RGB format")
          year_num <- 2021
        }
        
        if(year_num >= 2022) {
          # For 2022+ files (classification format with values 0,1,2,3)
          print("Loading classification raster (2022+)")
          cloud_raster <- raster(wqa_temp_file)
          
          # Set 0 values to NA for transparency
          cloud_raster[cloud_raster == 0] <- NA
          
          # Create a color palette for the three classes
          cloud_pal <- colorFactor(
            palette = c("green", "yellow", "red"),
            levels = c(1, 2, 3),
            na.color = "transparent"
          )
          
          print("Adding classification raster to map")
          map <- map %>%
            addRasterImage(
              cloud_raster,
              colors = cloud_pal,
              opacity = 0.7,
              project = TRUE,
              group = "Cloud Cover (green: <10%, yellow: 11-50%, red: >50%)"
            )
        } else {
          # For pre-2022 files (RGB format)
          print("Loading RGB raster stack (pre-2022)")
          aopRGBactualYear <- stack(wqa_temp_file)
          
          print("Adding RGB raster to map")
          map <- map %>%
            addRasterRGB(
              aopRGBactualYear, 
              r = 1, g = 2, b = 3,
              opacity = 0.5,
              group = "Cloud Cover (green: <10%, yellow: 11-50%, red: >50%)",
              na.color = "transparent"
            )
        }
        print("Cloud cover raster added to map")
      } else {
        warning(paste("Cloud cover TIF file not found:", wqa_file))
      }
    }, error = function(e) {
      warning(paste("Error adding cloud cover raster:", e$message))
    })
    
    #download shapefile from GCS ----
    FB_SHP.path <- df_data_subset2()$FB_SHP[1]
    FB_SHP.temp <- file.path(tempdir(), basename(FB_SHP.path))  
    temp.FB_SHP <-googleCloudStorageR::gcs_get_object(
      object_name = FB_SHP.path,
      overwrite = TRUE,
      saveToDisk = FB_SHP.temp
    )
    
    #download tos shapefile from GCS ----
    TOS_SHP.path <- df_data_subset2()$TOS_SHP[1]
    TOS_SHP.temp <- file.path(tempdir(), basename(TOS_SHP.path))  
    temp.TOS_SHP <-googleCloudStorageR::gcs_get_object(
      object_name = TOS_SHP.path,
      overwrite = TRUE,
      saveToDisk = TOS_SHP.temp
    )
    
    #download fs shapefile from GCS ----
    FS_SHP.path <- df_data_subset2()$FS_SHP[1]
    FS_SHP.temp <- file.path(tempdir(), basename(FS_SHP.path))  
    temp.FS_SHP <-googleCloudStorageR::gcs_get_object(
      object_name = FS_SHP.path,
      overwrite = TRUE,
      saveToDisk = FS_SHP.temp
    )
    
    # Try to add shapefiles if they exist
    tryCatch({
      if(!is.null(FB_SHP.path) && file.exists(FB_SHP.temp)) {
        
        fb_data <- st_read(FB_SHP.temp, quiet = TRUE)
        map <- map %>%
          addPolygons(data = fb_data,
                      fill = FALSE,
                      weight = 3,
                      opacity = 1,
                      color = 'orange',
                      group = "AOP Priority 1 Flight Box")
      }
      
      if(!is.null(TOS_SHP.path) && file.exists(TOS_SHP.temp)) {
        tos_data <- st_read(TOS_SHP.temp, quiet = TRUE)
        map <- map %>%
          addPolygons(data = tos_data,
                      fill = TRUE,
                      weight = 1,
                      opacity = 1,
                      color = 'red',
                      group = "TOS Boundary")
      }
    }, error = function(e) {
      warning(paste("Error adding shapefiles:", e$message))
    })
    
    # Try to add NEON Tower with Phenocam markers
    tryCatch({
      # Check if FS_SHP field exists and has a valid shapefile path
      if("FS_SHP" %in% names(df_data_subset2()) && 
         !is.null(df_data_subset2()$FS_SHP[1]) && 
         !is.na(df_data_subset2()$FS_SHP[1]) && 
         file.exists(FS_SHP.temp)) {
        
        print(paste("Reading NEON Tower shapefile:", df_data_subset2()$FS_SHP[1]))
        tower_data <- st_read(FS_SHP.temp, quiet = TRUE)
        
        map <- map %>%
          addMarkers(
            data = tower_data,
            popup = "NEON Tower with Phenocam",
            group = "NEON Tower with Phenocam"
          )
        print("NEON Tower markers added to map")
      } else {
        # Fallback options from your original code
        shapefile_cols <- grep("shp|SHP", names(df_data_subset2()), value = TRUE, ignore.case = TRUE)
        
        tower_field <- NULL
        possible_fields <- c("FS_SHP", "fs_shp", "tower_shp", "TOWER_SHP", "phenocam_shp", "PHENOCAM_SHP")
        
        for(field in possible_fields) {
          if(field %in% names(df_data_subset2())) {
            tower_field <- field
            print(paste("Found tower field:", tower_field))
            break
          }
        }
        
        if(!is.null(tower_field) && !is.null(df_data_subset2()[[tower_field]][1]) && 
           file.exists(df_data_subset2()[[tower_field]][1])) {
          print(paste("Using shapefile:", df_data_subset2()[[tower_field]][1]))
          map <- map %>%
            addMarkers(
              data = st_read(df_data_subset2()[[tower_field]][1], quiet = TRUE),
              group = "NEON Tower with Phenocam"
            )
        } else if("tower_lat" %in% names(df_data_subset2()) && "tower_lon" %in% names(df_data_subset2())) {
          print("Using tower_lat/tower_lon coordinates")
          map <- map %>%
            addMarkers(
              lng = df_data_subset2()$tower_lon, 
              lat = df_data_subset2()$tower_lat,
              popup = "NEON Tower with Phenocam",
              group = "NEON Tower with Phenocam"
            )
        } else {
          warning("NEON Tower shapefile not found and coordinates not available.")
        }
      }
    }, error = function(e) {
      warning(paste("Error adding NEON Tower markers:", e$message))
    })
    
    # Add layer controls
    map <- map %>% 
      addLayersControl(
        baseGroups = c("Satellite Imagery", "Land Cover (NLCD 2016)", "Shaded Relief"),
        overlayGroups = c("Cloud Cover (green: <10%, yellow: 11-50%, red: >50%)", "AOP Priority 1 Flight Box", "TOS Boundary", "NEON Tower with Phenocam"),
        options = layersControlOptions(
          collapsed = FALSE,
          autoZIndex = TRUE,
          position = "topright"
        )
      ) %>%
      addScaleBar(position = c("topleft"))
    
    # Hide the Cloud Cover layer
    map <- map %>% hideGroup("Cloud Cover (green: <10%, yellow: 11-50%, red: >50%)")
    
    # Create a custom image legend if NLCD is active
    if(nlcd_active && !is.null(nlcd_legend_url)) {
      # Create a proxy for the map to handle events
      map <- map %>%
        htmlwidgets::onRender(sprintf("
        function(el, x) {
          // Create legend control
          var nlcdLegend = L.control({position: 'topright'});
          
          nlcdLegend.onAdd = function(map) {
            var div = L.DomUtil.create('div', 'info legend');
            div.style.backgroundColor = 'white';
            div.style.padding = '8px';
            div.style.border = '1px solid #ccc';
            div.style.borderRadius = '5px';
            div.style.marginTop = '10px';
            div.style.maxWidth = '250px';
            div.id = 'nlcd-legend';
            
            div.innerHTML = 
              '<div style=\"text-align:center; margin-bottom:5px; padding-bottom:5px; border-bottom:1px solid #ddd;\">' +
              '<span style=\"font-weight:bold; font-size:14px;\">National Land Cover Database</span><br>' +
              '<span style=\"font-size:12px; color:#666;\">2016 Classification</span>' +
              '</div>' +
              '<img src=\"%s\" style=\"max-width:100%%;\">';
            
            return div;
          };
          
          // Add legend to map initially if NLCD is the active baselayer
          var isNLCDActive = false;
          
          // Check which layers are active at startup
          this.eachLayer(function(layer) {
            if (layer.options && layer.options.group === 'Land Cover (NLCD 2016)') {
              isNLCDActive = true;
            }
          });
          
          var legendAdded = false;
          if(isNLCDActive) {
            nlcdLegend.addTo(this);
            legendAdded = true;
          }
          
          // Add event handler for layer changes
          this.on('baselayerchange', function(e) {
            if(e.name === 'Land Cover (NLCD 2016)') {
              if(!legendAdded) {
                nlcdLegend.addTo(this);
                legendAdded = true;
              }
            } else {
              if(legendAdded) {
                this.removeControl(nlcdLegend);
                legendAdded = false;
              }
            }
          });
        }
      ", nlcd_legend_url))
    }
    
    # Return the map
    return(map)
  })
  
}