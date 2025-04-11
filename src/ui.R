# ui.R

ui<-(fluidPage(
  titlePanel("Domain Lab Titration Data"),
  useSweetAlert(),
  shinyjs::useShinyjs(),
  #make sidebar a little narrower (equivalent to width=2.58 instead of 3)
  tags$head(tags$style(HTML(".col-sm-4 {width: 21.5%;}"))),
  sidebarLayout(
    sidebarPanel(
      fileInput("input_file", label = "Titration Data File", accept = '.csv'),  
      h4("Please select the file to upload"), 
      p("It should be a .csv file that contains the all the titration metadata (ie: site, collectDate, sampleVolume) as well as the titration pairs."),
      p("Please double check the 'parentSampleID' in the result file matches the sampleID in the water chemistry field data and that it has already been entered into fulcrum"),
      br(),
      p("A blank template can be found in the document warehouse: NEON.DOC.002906"),
      br(),
      br(),
      br(),
      br(),
      shinyjs::disabled(downloadButton("downloadData", "Download Result File")), #button disabled until file loaded
      p("Download this result file and then upload it to the official CI spreadsheet uploader, link below"), 
      br(),
      br(),
      a(h4("Spreadsheet Uploader"), href = "http://prod-as-web-1.ci.neoninternal.org:8080/web/fops/file-data-ingest", target = "_blank")
    ),
    
    
    mainPanel(width=9, #make width a little wider - 9 instead of 8
      tabsetPanel(type='tabs',
        #Data and Plot tab
        tabPanel('Data and Plot',
          dataTableOutput('results'),
          uiOutput('settings'),
        withSpinner(plotlyOutput('plot'))
        ),
        #Readme Tab - layout and html guided by pheMap by Greg Chapman
        tabPanel('About This App',
          div(style="width:900px; height:750px; padding:0px 10px 0px 30px; overflow-y:auto;", #remove overflow-y:auto to remove inner yscroll bar. this will cause whole page to scroll down with outer scrollbar such that sidebar will not be visible 
              #Overview
              div(style="background-color:#1f77b450; padding:5px 0px 5px 10px; margin:15px 0px 15px 0px; font-size:18pt;",
                  strong("Overview")
              ),
              div(style='padding:0px 25px 0px 25px; text-align:justify;',
                  'This app is a required step to uploading domain lab titration data to the data portal.',
                  '.CSV files saved from the lab titration Excel template are uploaded here and the titration value',
                  'is calculated in units of mEq/L and mg/L. The data from the uploaded file is plotted along with',
                  'the last five years of data from the NEON data portal. This allows for data QC before the resulting',
                  'file is downloaded and uploaded to SOM.',
                  br(),br(),
                  'This app is intended to be run immediately after completion of the lab titration. That way, if the resulting',
                  'titration value is suspect, the titration can be run again if necessary.',
                  br(),br(),
                  'The original app was developed by Caren Scott. This updated QC version was developed by Jim Coloso',
                  br(),'Last updated on',
                  format(getFileDate("server.R"), "%B %d, %Y."), #pulls date from server.r - from Greg Chapman
              ),#end overview section div
              #using app
              div(style="background-color:#1f77b450; padding:5px 0px 5px 10px; margin:15px 0px 15px 0px; font-size:18pt;",
                  strong("Using the App")
              ),
              div(style="padding:0px 25px 0px 25px; text-align:justify;",
                  #Loading Data
                  div(style="padding-top:0px;",
                      h4(strong("Loading Data"))),
                  'Save the completed titration template Excel file (NEON.DOC.002906) as a .csv. Select the',strong('Browse...'),'button to open a',
                  'Windows file selection window. Select your .csv file and push Open. The App will take a',
                  'few seconds (~10-30 depending on internet speed) to load as it needs to download data from the NEON Data Portal.',
                  'This app now requires you to use NEON.DOC.002906 rev J or later for titrations completed after 2023-02-06.',
                  'Older files can still be submitted.',
                  
                  #Data QC
                  div(style="padding-top:0px;",
                      h4(strong("Data QC"))),
                  strong('Table and Plot'),
                  br(),
                  'The table at the top of the Data and Plot tab contains the processed data for your titration, including the',
                  'calculated titration values in both mEq/L and mg/L. The plot below shows the current titration value along',
                  'with the downloaded NEON Portal data. The App pulls the last five years of data (or less if the site does',
                  'not have data that far back). The red point is the titration value of the file you uploaded. If there are',
                  'multiple locations in the Portal data for that site (e.g. c2, re, w1-w8) the location of your file will be',
                  'in blue and all other locations in gray. The validation window (see below for more details) is shown in a',
                  'light blue box. Note that there is a delay between when you upload data to SOM and when it reaches the Portal,',
                  'so there may be a few recent titration values that are not shown in the plot.',
                  br(),br(),
                  'The Plot is interactive in that you can zoom, pan, and hover over points to get more information. The plot',
                  'controls are visible in the upper right corner of the plot when your cursor is over any part of the plot.',
                  'The zoom tool is very useful as it allows you to draw a box around points of interest and zoom to them.',
                  'Individual lines on the graph can be turned on or off by clicking on them in the legend. A single click',
                  'turns off the line. A double click turns off everything but that line. Double clicking again will turn',
                  'everything back on.',
                  br(),br(),
                  'You can change the plot settings by clicking on the gear icon. Here you can change the units from mEq/L',
                  'to mg/L. You can also change the plot type between lines+markers, lines only, or markers only',
                  br(),br(),
                  strong('Validation Window:'),
                  br(),
                  'The plot shows the validation window as a light blue box. This box represents',
                  'the mean of the Portal data for the current location +/- two standard deviations. If the current titration',
                  'value falls outside of this window, the App will display a pop-up warning. If this occurs, you need to look',
                  'at your titration data and make sure everything is corect. Double check the acid normality. Look for typos',
                  'in the counterReading or pH columns (looking closely at your Excel titration plot can help with this). Make sure the', 
                  'stationID, sampleVolume, and methodType are all correct. If you found a mistake, correct it in the csv file', 
                  'save it, and upload that file into the App again. If your titration data looks normal but your titration value', 
                  'is still outside of the validation window, you should repeat the titration if you still have sample water', 
                  'available. If you are unable to repeat the titration, please submit a ServiceNow incident.',
                  br(),br(),
                  'Please note that the validation window is only a guide to help find suspect data points. Not all data points',
                  'outside of the window are erroneous. Likewise, erroneous data may fall within the validation window. This app',
                  'cannot catch all errors in your data. It is intended to be a tool used in conjunction with your current QC',
                  'procedure.',
                  br(),br(),
                  'If you find data points in the NEON Portal data that look suspect, please investigate those titration files. Look for',
                  'the same types of errors as above. If you find errors that can be corrected, create a ServiceNow incident and',
                  'AOS Science will help you get the data fixed on the Portal',
                  br(),br(),
                  strong('Errors:'),
                  br(),
                  'The App checks for several errors and prevents download if they are found. The first error occurs if you have a blank',
                  'cell instead of a zero in the first line of the titration data counterReading column. A second error occurs if the',
                  'sampleType (i.e. ALK or ANC) is not the same in the data file name and in the data sampleType column. An error also',
                  'occurs if the file is missing any data (e.g. sampleType). Finally, the app creates ane error if the titration time is',
                  'before the sample collection time. The download button is disabled if an error occurs.',
                  
                  #Download data
                  div(style="padding-top:0px;",
                      h4(strong("Download Data"))),
                  'Once you have completed data QC, click the', strong('Download Result File'),'button. This file can now be',
                  'uploaded to SOM. '
                  ),#end Using App section div
              
              #Feedback
              div(style="background-color:#1f77b450; padding:5px 0px 5px 10px; margin:15px 0px 15px 0px; font-size:18pt;",
                  strong("Feedback"),
              ),
              div(style="padding:0px 25px 0px 25px; text-align:justify;",
              'If you have any questions or comments about this app (e.g. bugs, feature changes/additions), please add them',
              'to the',a('blog post in ServiceNow',href='https://neon.service-now.com/community?id=community_blog&sys_id=76c55c79db62601004fbd2c75e96195f',target='_blank')
              )#end feedback section div
              )#end main div
          )#end tab
        )#end tabset
      )#end mainpanel
    )#end sidebarlayout
  )#end fluidpage
)#end ui