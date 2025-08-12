##############################################################################################
#' @title ui for AOP QAQC Dashboard

#' @author
#' Jim Coloso \email{jcoloso@battelleecology.org} \cr

#' @description 

#' @return 

# changelog and author contributions / copyrights
# Jim Coloso (2025-08-12)
# original creation
##############################################################################################

library(shiny)

shinyUI(
  fluidPage(
    titlePanel("NEON AOP Data Quality Dashboard"),
    tabsetPanel(
      tabPanel("Spectrometer",
        sidebarLayout(
          sidebarPanel(width = 2,
            selectInput("spec_year", "Year", choices = c("All", spec_years)),
            selectInput("spec_site", "Site", choices = c("All", spec_sites)),
            selectInput("spec_visit", "Visit", choices = c("All", spec_visits))
          ),
          mainPanel(
            fluidRow(column(12, plotly::plotlyOutput("weather_by_site", width = '80vw')))
          )
        )
      ),
      tabPanel("Lidar Classification",
        sidebarLayout(
          sidebarPanel(width = 2,
            selectInput("class_year", "Year", choices = c("All", lidar_years)),
            selectInput("class_site", "Site", choices = c("All", lidar_sites)),
            selectInput("class_payload", "Payload", choices = c("All", lidar_payloads)),
            selectInput("class_sensor", "LidarSensor", choices = c("All", lidar_sensors))
          ),
          mainPanel(
            plotOutput("lidar_class_pie", width = '80vw'),
            plotly::plotlyOutput("classification_stack_by_sensor", width = '80vw'),
            plotly::plotlyOutput("classification_stack_by_site", width = '80vw'),
            plotly::plotlyOutput("lidar_returns_bar", width = '80vw')
          )
        )
      ),
      tabPanel("Lidar Completeness",
        sidebarLayout(
          sidebarPanel(width = 2,
            selectInput("comp_year", "Year", choices = c("All", lidar_years)),
            selectInput("comp_site", "Site", choices = c("All", lidar_sites)),
            selectInput("comp_visit", "Visit", choices = c("All", lidar_visits)),
            selectInput("comp_payload", "Payload", choices = c("All", lidar_payloads)),
            selectInput("comp_sensor", "LidarSensor", choices = c("All", lidar_sensors)),
            selectInput("comp_mode", "Mode", choices = c("DSM", "NonDSM"))
          ),
          mainPanel(
            plotly::plotlyOutput("validity_contribution_relative_area", width = '80vw'),
            plotOutput("validity_contributors_pie", width = '80vw'),
            plotly::plotlyOutput("validity_contributors_stacked_bar", width = '80vw'),
            plotly::plotlyOutput("validity_stacked_bar_single_axis", width = '80vw'),
            plotly::plotlyOutput("product_coverage", width = '80vw'),
            plotly::plotlyOutput("product_coverage_validity", width = '80vw'),
            plotly::plotlyOutput("simple_validity_bar", width = '80vw')
          )
        )
      )
    )
  )
)
