##############################################################################################
#' @title server for AOP QAQC Dashboard

#' @author
#' Jim Coloso \email{jcoloso@battelleecology.org} \cr

#' @description 

#' @return 

# changelog and author contributions / copyrights
# Jim Coloso (2025-08-12)
# original creation
##############################################################################################

library(shiny)

blank_no_data_plot <- function() {
  ggplot() +
    theme_void() +
    annotate("text", x = 0.5, y = 0.5, label = "No data for this site. Choose a site from the plot above.", size = 6, hjust = 0.5, vjust = 0.5)
}

shinyServer(function(input, output, session) {
  # Spectrometer tab ----
  output$weather_by_site <- plotly::renderPlotly({
    df <- specCoverge
    # filter data based on user inputs. this function doesn't have arguments for year, site so filter data instead
    if (input$spec_year != "All") df <- df[df$Year == input$spec_year, ]
    if (input$spec_site != "All") df <- df[df$Site == input$spec_site, ]
    if (input$spec_visit != "All") df <- df[df$Visit == input$spec_visit, ]
    plot <- plot_weather_by_site(df)
    ggplotly(plot)

  })

  # Lidar Classification tab ----
  #pie charg ----
  output$lidar_class_pie <- renderPlot({
    df <- lidarClass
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
  output$classification_stack_by_sensor <- plotly::renderPlotly({
    df <- lidarClass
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
  output$classification_stack_by_site <- plotly::renderPlotly({
    df <- lidarClass
    year.input <- ifelse(input$class_year == 'All', NA, input$class_year)
    payload.input <- ifelse(input$class_payload == 'All', NA, input$class_payload)
    sensor.input <- ifelse(input$class_sensor == 'All', NA, input$class_sensor)
    plot_classification_stack_by_site(df, 
                                      year = year.input,
                                      payload = payload.input,
                                      lidar_sensor = sensor.input
                                      )
  })
  
  #lidar returns
  output$lidar_returns_bar <- plotly::renderPlotly({
    df <- lidarClass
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

  # Lidar Completeness tab ----
  #relative area by site ----
  output$validity_contribution_relative_area <- plotly::renderPlotly({
    df <- lidarCoverage
    year.input <- ifelse(input$comp_year == 'All', NA, input$comp_year)
    visit.input <- ifelse(input$comp_visit == 'All', NA, input$comp_visit)
    payload.input <- ifelse(input$comp_payload == 'All', NA, input$comp_payload)
    plot_validity_contribution_relative_area(df,
                                             year = year.input,
                                             by = 'Site', #default - add input for this? not sure what is useful
                                             visit = visit.input,
                                             payload = payload.input,
                                             mode = input$comp_mode)
  })
  
  #validity pie ----
  output$validity_contributors_pie <- renderPlot({
    df <- lidarCoverage
    year.input <- ifelse(input$comp_year == 'All', NA, input$comp_year)
    site.input <- ifelse(input$comp_site == 'All', NA, input$comp_site)
    visit.input <- ifelse(input$comp_visit == 'All', NA, input$comp_visit)
    payload.input <- ifelse(input$comp_payload == 'All', NA, input$comp_payload)
    sensor.input <- ifelse(input$comp_sensor == 'All', NA, input$comp_sensor)
    
    plot_validity_contributors_pie(df, 
                                   year = year.input,
                                   site = site.input,
                                   visit = visit.input,
                                   payload = payload.input,
                                   lidar_sensor = sensor.input,
                                   mode = input$comp_mode)
  })
  
  #validity by site ----
  output$validity_contributors_stacked_bar <- plotly::renderPlotly({
    df <- lidarCoverage

    year.input <- ifelse(input$comp_year == 'All', NA, input$comp_year)
    # site.input <- ifelse(input$comp_site == 'All', NA, input$comp_site)
    visit.input <- ifelse(input$comp_visit == 'All', NA, input$comp_visit)
    payload.input <- ifelse(input$comp_payload == 'All', NA, input$comp_payload)
    
    plot_validity_contributors_stacked_bar(df, 
                                           year = year.input,
                                           # site = site.input,
                                           visit = visit.input,
                                           payload = payload.input,
                                           # lidar_sensor = sensor.input,
                                           mode = input$comp_mode)
  })
  
  #validity by site
  output$validity_stacked_bar_single_axis <- plotly::renderPlotly({
    df <- lidarCoverage
    year.input <- ifelse(input$comp_year == 'All', NA, input$comp_year)
    site.input <- ifelse(input$comp_site == 'All', NA, input$comp_site)
    visit.input <- ifelse(input$comp_visit == 'All', NA, input$comp_visit)
    payload.input <- ifelse(input$comp_payload == 'All', NA, input$comp_payload)
    sensor.input <- ifelse(input$comp_sensor == 'All', NA, input$comp_sensor)
    plot_validity_stacked_bar_single_axis(df, 
                                          year = year.input,
                                          site = site.input,
                                          visit = visit.input,
                                          payload = payload.input,
                                          lidar_sensor = sensor.input,
                                          mode = input$comp_mode,
                                          min_coverage = 0.9, #default - add input for this?
                                          group_by = 'Site' #default - add input for this?
                                          )
  })
  
  
  #completeness percent
  output$product_coverage <- plotly::renderPlotly({
    df <- lidarCoverage

    year.input <- ifelse(input$comp_year == 'All', NA, input$comp_year)
    site.input <- ifelse(input$comp_site == 'All', NA, input$comp_site)
    visit.input <- ifelse(input$comp_visit == 'All', NA, input$comp_visit)
    payload.input <- ifelse(input$comp_payload == 'All', NA, input$comp_payload)
    sensor.input <- ifelse(input$comp_sensor == 'All', NA, input$comp_sensor)
    
    plot_product_coverage(df, 
                          year = year.input,
                          site = site.input,
                          visit = visit.input,
                          payload = payload.input,
                          lidar_sensor = sensor.input,
                          as_percent = TRUE
    )
  })
  
  #validity percent
  output$product_coverage_validity <- plotly::renderPlotly({
    df <- lidarCoverage
    year.input <- ifelse(input$comp_year == 'All', NA, input$comp_year)
    site.input <- ifelse(input$comp_site == 'All', NA, input$comp_site)
    visit.input <- ifelse(input$comp_visit == 'All', NA, input$comp_visit)
    payload.input <- ifelse(input$comp_payload == 'All', NA, input$comp_payload)
    sensor.input <- ifelse(input$comp_sensor == 'All', NA, input$comp_sensor)
    plot_product_coverage(df, 
                          year = year.input,
                          site = site.input,
                          visit = visit.input,
                          payload = payload.input,
                          lidar_sensor = sensor.input,
                          as_percent = TRUE,
                          data_validity = TRUE)
  })
  
  #validity by site 
  output$simple_validity_bar <- plotly::renderPlotly({
    df <- lidarCoverage
    year.input <- ifelse(input$comp_year == 'All', NA, input$comp_year)
    site.input <- ifelse(input$comp_site == 'All', NA, input$comp_site)
    visit.input <- ifelse(input$comp_visit == 'All', NA, input$comp_visit)
    payload.input <- ifelse(input$comp_payload == 'All', NA, input$comp_payload)
    sensor.input <- ifelse(input$comp_sensor == 'All', NA, input$comp_sensor)
    plot_simple_validity_bar(df, 
                             year = year.input,
                             site = site.input,
                             visit = visit.input,
                             payload = payload.input,
                             lidar_sensor = sensor.input,
                             mode = input$comp_mode,
                             min_coverage = 0.9, #default - add input for this?
                             group_by = 'Site' #default - add input for this?
    )
  })
})
