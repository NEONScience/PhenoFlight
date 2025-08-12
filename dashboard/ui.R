# ui.R
library(shiny)

shinyUI(
  fluidPage(
    titlePanel("NEON AOP Data Quality Dashboard"),
    tabsetPanel(
      tabPanel("Spectrometer",
        sidebarLayout(
          sidebarPanel(
            selectInput("spec_year", "Year", choices = c("All", spec_years)),
            selectInput("spec_site", "Site", choices = c("All", spec_sites)),
            selectInput("spec_visit", "Visit", choices = c("All", spec_visits))
          ),
          mainPanel(
            plotOutput("weather_by_site")
          )
        )
      ),
      tabPanel("Lidar Classification",
        sidebarLayout(
          sidebarPanel(
            selectInput("class_year", "Year", choices = c("All", lidar_years)),
            selectInput("class_site", "Site", choices = c("All", lidar_sites)),
            selectInput("class_payload", "Payload", choices = c("All", lidar_payloads)),
            selectInput("class_sensor", "LidarSensor", choices = c("All", lidar_sensors))
          ),
          mainPanel(
            plotOutput("lidar_class_pie"),
            plotOutput("classification_stack_by_sensor"),
            plotOutput("classification_stack_by_site"),
            plotOutput("lidar_returns_bar")
          )
        )
      ),
      tabPanel("Lidar Completeness",
        sidebarLayout(
          sidebarPanel(
            selectInput("comp_year", "Year", choices = c("All", lidar_years)),
            selectInput("comp_site", "Site", choices = c("All", lidar_sites)),
            selectInput("comp_visit", "Visit", choices = c("All", lidar_visits)),
            selectInput("comp_payload", "Payload", choices = c("All", lidar_payloads)),
            selectInput("comp_sensor", "LidarSensor", choices = c("All", lidar_sensors)),
            selectInput("comp_mode", "Mode", choices = c("DSM", "NonDSM"))
          ),
          mainPanel(
            plotOutput("validity_contribution_relative_area"),
            plotOutput("validity_contributors_pie"),
            plotOutput("validity_contributors_stacked_bar"),
            plotOutput("validity_stacked_bar_single_axis"),
            plotOutput("product_coverage"),
            plotOutput("product_coverage_validity"),
            plotOutput("aggregated_percentages"),
            plotOutput("simple_validity_bar")
          )
        )
      )
    )
  )
)
