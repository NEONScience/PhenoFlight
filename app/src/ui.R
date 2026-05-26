### Project Info ####
#****************************************************#
# Project: PhenoFlight                               #
# AOP Contact: jmusinsky@battelleecology.org         #
# National Ecological Observatory Network, Battelle  #
#****************************************************#


### Define UI for PhenoFlight application ####
ui <- fluidPage(
  # Initialize waiter for full-page loading
  use_waiter(),
  waiter_show_on_load(
    html = tagList(
      spin_folding_cube(),
      h2("Loading PhenoFlight Data...", style = "color: white; margin-top: 20px;"),
      p("Connecting to database and loading site information", style = "color: #ecf0f1;")
    ),
    color = "rgba(44, 62, 80, 0.95)"
  ),
  
  img(src="images/logo.svg", align = "left", height='100px', width='200px'), 
  
  img(src="images/Main_AOP_Neon.png", align = "right", height='90px', width='90px'),
  
  headerPanel("PhenoFlight: Vegetation Phenology during NEON AOP Surveys"),
  
  sidebarLayout(      
    
    sidebarPanel(
      
      width = 3,
      
      selectInput("site","NEON Site:", choices=site.names, selected="D01 BART", multiple=FALSE),
      
      radioButtons("evi_source", "EVI Data Source:",
                   choices = c("MODIS EVI (2003-2024)" = "MODIS", "HLS EVI (2016-2025)" = "HLS"),
                   selected = "MODIS",
                   inline = TRUE),
      
      uiOutput("year_selector"),
      
      helpText("This application displays the annual peak greenness windows and vegetation phenology during airborne remote sensing 
              collections at NEON sites. Annual vegetation phenology is determined from MODIS MOD13Q1.006 Terra and MYD13Q1.006 Aqua 16-Day 250m Global Enhanced Vegetation Indices (EVI) from 2003-2024, 
              and Harmonized Landsat-Sentinel (HLS) 30m EVI derived from NASA's HLS v2.0 product combining Landsat 8/9 and Sentinel-2 observations from 2016-2025. 
               Start of peak greenness (PG) for all vegetation types is defined as the date corresponding to 90% of the pre-peak amplitude from start-of-spring 
               to the maximum EVI value of the long-term mean phenology curve. End of peak greenness is defined as the date corresponding to 90% of the post-peak amplitude 
               threshold for grasslands, shrublands, agriculture and tundra, and the 80% post-peak amplitude threshold for deciduous broadleaf forest, 
               mixed forest, and woody wetlands. Cloud cover is determined through visual estimation of the percent of cloud cover present during data acquisition along each flight line."),
      hr(),
      
      imageOutput("phenoImage", width = "auto", height = "auto"),
      helpText("Phenocam image for site during airborne survey in year selected"),
      hr(),
      div(style="text-align: center;",
          tags$a(href="https://neon-prod-earthengine.projects.earthengine.app/view/neon-aop-gee-data-viewer---desktop", 
                 tags$strong("AOP Earth Engine Data Viewer App"), 
                 target="_blank")
      )
    ),
    
    mainPanel(
      uiOutput("evi_source_title"),
      withSpinner(
        plotlyOutput("phenoPlot",  width = "100%", height = 600),
        type = 6,
        color = "#2C3E50"
      ),
      br(),
      br(),
      div(tableOutput("phenoTable"), 
          style = "font-size:80%; white-space: nowrap; width: 100%;
             table-layout: fixed;", 
          bordered=TRUE),
      br(),
      br(),
      leafletOutput("pheno_map", height = 780)
    )
  )
)