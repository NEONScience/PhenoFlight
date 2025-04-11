##titration tracker global

library(shiny)
library(shinyjs)
library(plotly)
library(DT)
library(shinycssloaders)
# library(shinydashboard)
# library(shinydashboardPlus)
library(shinyWidgets)
library(neonUtilities)

debug<-0
testmode<-0
unit.choices<-c('mEq/L'='MeqPerL','mg/L'='MgPerL') #this allows access to unit name from server

# Returns a file's creation date - stole this from Greg Chapman
getFileDate <- function(filename) {
  result <- as.Date(substr(file.info(filename)[ ,"mtime"], 1, 10))
  return(result)
}
message(paste('neonUtilities version',packageVersion('neonUtilities')))