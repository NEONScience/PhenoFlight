# server.R
library(shiny)

shinyServer(function(input, output, session) {
  # Spectrometer tab ----
  output$weather_by_site <- renderPlot({
    df <- specCoverge
    # filter data based on user inputs. this function doesn't have arguments for year, site so filter data instead
    if (input$spec_year != "All") df <- df[df$Year == input$spec_year, ]
    if (input$spec_site != "All") df <- df[df$Site == input$spec_site, ]
    if (input$spec_visit != "All") df <- df[df$Visit == input$spec_visit, ]
    
    # year.input <- ifelse(input$spec_year == 'All', NULL, input$spec_year)
    # spec_site <- ifelse(input$spec_year == 'All', NULL, input$spec_year)
    # year.input <- ifelse(input$spec_year == 'All', NULL, input$spec_year)
    
    
    plot_weather_by_site(df)
  })

  # Lidar Classification tab ----
  #pie charg ----
  output$lidar_class_pie <- renderPlot({
    df <- lidarClass
    # if (input$class_year != "All") df <- df[df$Year == input$class_year, ]
    # if (input$class_site != "All") df <- df[df$Site == input$class_site, ]
    # if (input$class_payload != "All") df <- df[df$Payload == input$class_payload, ]
    # if (input$class_sensor != "All") df <- df[df$LidarSensor == input$class_sensor, ]
    # browser()     
    year.input <- ifelse(input$class_year == 'All', NA, input$class_year)
    site.input <- ifelse(input$class_site == 'All', NA, input$class_site)
    payload.input <- ifelse(input$class_payload == 'All', NA, input$class_payload)
    sensor.input <- ifelse(input$class_sensor == 'All', NA, input$class_sensor)
  
    plot_lidar_class_pie(df, 
                         year = year.input,
                         site = site.input,
                         payload = payload.input,
                         lidar_sensor = sensor.input
                         )
  })
  #stacked bar by sensor ----
  output$classification_stack_by_sensor <- renderPlot({
    df <- lidarClass
    # if (input$class_year != "All") df <- df[df$Year == input$class_year, ]
    # if (input$class_payload != "All") df <- df[df$Payload == input$class_payload, ]
    # if (input$class_site != "All") df <- df[df$Site == input$class_site, ]
    
    year.input <- ifelse(input$class_year == 'All', NA, input$class_year)
    site.input <- ifelse(input$class_site == 'All', NA, input$class_site)
    payload.input <- ifelse(input$class_payload == 'All', NA, input$class_payload)

    plot_classification_stack_by_sensor(df, 
                                        year = year.input,
                                        site = site.input,
                                        payload = payload.input
                                        )
  })
  #stacked bar by site ----
  output$classification_stack_by_site <- renderPlot({
    df <- lidarClass
    # if (input$class_year != "All") df <- df[df$Year == input$class_year, ]
    # if (input$class_payload != "All") df <- df[df$Payload == input$class_payload, ]
    # if (input$class_sensor != "All") df <- df[df$LidarSensor == input$class_sensor, ]
    
    year.input <- ifelse(input$class_year == 'All', NA, input$class_year)
    payload.input <- ifelse(input$class_payload == 'All', NA, input$class_payload)
    sensor.input <- ifelse(input$class_sensor == 'All', NA, input$class_sensor)
    
    plot_classification_stack_by_site(df, 
                                      year = year.input,
                                      payload = payload.input,
                                      lidar_sensor = sensor.input
                                      )
  })
  
  
  output$lidar_returns_bar <- renderPlot({
    df <- lidarClass
    # if (input$class_year != "All") df <- df[df$Year == input$class_year, ]
    # if (input$class_site != "All") df <- df[df$Site == input$class_site, ]
    # if (input$class_payload != "All") df <- df[df$Payload == input$class_payload, ]
    # if (input$class_sensor != "All") df <- df[df$LidarSensor == input$class_sensor, ]
    
    year.input <- ifelse(input$class_year == 'All', NA, input$class_year)
    site.input <- ifelse(input$class_site == 'All', NA, input$class_site)
    payload.input <- ifelse(input$class_payload == 'All', NA, input$class_payload)
    sensor.input <- ifelse(input$class_sensor == 'All', NA, input$class_sensor)
    
    plot_lidar_returns_bar(df, 
                           year = year.input,
                           site = site.input,
                           payload = payload.input,
                           lidar_sensor = sensor.input
    )
  })

  # Lidar Completeness tab
  output$validity_contribution_relative_area <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    if (input$comp_site != "All") df <- df[df$Site == input$comp_site, ]
    if (input$comp_visit != "All") df <- df[df$Visit == input$comp_visit, ]
    if (input$comp_payload != "All") df <- df[df$Payload == input$comp_payload, ]
    plot_validity_contribution_relative_area(df, mode = input$comp_mode)
  })
  output$validity_contributors_pie <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    if (input$comp_site != "All") df <- df[df$Site == input$comp_site, ]
    if (input$comp_visit != "All") df <- df[df$Visit == input$comp_visit, ]
    if (input$comp_payload != "All") df <- df[df$Payload == input$comp_payload, ]
    plot_validity_contributors_pie(df, mode = input$comp_mode)
  })
  output$validity_contributors_stacked_bar <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    if (input$comp_visit != "All") df <- df[df$Visit == input$comp_visit, ]
    if (input$comp_payload != "All") df <- df[df$Payload == input$comp_payload, ]
    plot_validity_contributors_stacked_bar(df, mode = input$comp_mode)
  })
  output$validity_stacked_bar_single_axis <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    if (input$comp_site != "All") df <- df[df$Site == input$comp_site, ]
    if (input$comp_visit != "All") df <- df[df$Visit == input$comp_visit, ]
    if (input$comp_payload != "All") df <- df[df$Payload == input$comp_payload, ]
    plot_validity_stacked_bar_single_axis(df, mode = input$comp_mode)
  })
  output$product_coverage <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    if (input$comp_site != "All") df <- df[df$Site == input$comp_site, ]
    if (input$comp_visit != "All") df <- df[df$Visit == input$comp_visit, ]
    if (input$comp_payload != "All") df <- df[df$Payload == input$comp_payload, ]
    plot_product_coverage(df, as_percent = TRUE)
  })
  output$product_coverage_validity <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    if (input$comp_site != "All") df <- df[df$Site == input$comp_site, ]
    if (input$comp_visit != "All") df <- df[df$Visit == input$comp_visit, ]
    if (input$comp_payload != "All") df <- df[df$Payload == input$comp_payload, ]
    plot_product_coverage(df, as_percent = TRUE, data_validity = TRUE)
  })
  output$aggregated_percentages <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    plot_aggregated_percentages(df, year = ifelse(input$comp_year == "All", NULL, input$comp_year))
  })
  output$simple_validity_bar <- renderPlot({
    df <- lidarCoverage
    if (input$comp_year != "All") df <- df[df$Year == input$comp_year, ]
    if (input$comp_site != "All") df <- df[df$Site == input$comp_site, ]
    if (input$comp_visit != "All") df <- df[df$Visit == input$comp_visit, ]
    if (input$comp_payload != "All") df <- df[df$Payload == input$comp_payload, ]
    plot_simple_validity_bar(df, mode = input$comp_mode)
  })
})
