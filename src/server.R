#server.r

server<-function(input, output,session) {
  
  rv <- shiny::reactiveValues(enableDownload = FALSE)

  generate_output <- reactive({
    if(debug==1){browser()}
    ##############################################################
    ##for testing only
    #setwd("C:/Users/cscott/Documents/NEON-titration-shiny-app/titration-app-test")
    #options(stringsAsFactors = F)
    #inputFile <- read.csv("titrationDataTemplate-example2.csv", header = T, skip = 1)
    #inputFile <- read.csv("titration_PRIN_20170317_ANC.csv", header = T)
    #inputFile <- read.csv("titration_CRAM_20170606_GRAN_ANC.csv", header = T)
    #inputFile <- read.csv("titration_PRLA_20170614_IPT_ALK.csv", header = T)
    ##############################################################
    
    #turn off download button
    shinyjs::disable('downloadData')
    
    #read in file ----
    inFile <- input$input_file
    if(is.null(inFile))     
      return(NULL)
    inputFile <- read.csv(inFile$datapath, header = T, as.is = T, skip = 1)

    #Check that file is good - has rows, first column is siteID (likely to be titration file if true)
    if(nrow(inputFile)<1 | names(inputFile)[1] != 'siteID'){
      shinyWidgets::sendSweetAlert(session = session,
                                   type = 'error',
                                   title = 'Error',
                                   text = 'The file contains no data or is not a titration file')
      return(NULL)
    }
    
    if(!"replicate" %in% names(inputFile)){
        inputFile$replicate <- "No"
    }
    # inputFile <- inputFile[c("siteID", "stationID", "measuredBy", "titrationLocation", "collectDate", "collectTime", "titrationDate", "titrationTime", "sampleType", 
    #                "pHMeterCalibration", "pH4CheckValue", "pH7CheckValue", "normality", "initialSampleTemp", "sampleVolume", "methodType", "replicate", "remarks", 
    #                "counterReading", "pH", "changeCount", "changepH", "pHPerCount", "Titrant.volume..Vt..mL.", "Vo...Vt..mL.", "X10..pH", "X.Vo.Vt.10..pH..mL.")]
    # 
    
    # ##alert user to use new format ----
    # if doesn't have fieldpH AND it is newer than release date of spreadsheet, then alert  #
    if(!'fieldpH' %in% names(inputFile) & as.Date(as.character(inputFile$titrationDate[1]),format='%Y%m%d') > as.Date('2023-02-05')){
      sendSweetAlert(
        session=session,
        title='Error',
        text='Please use the new titration data spreadsheet in NEON.DOC.002906 Rev J',
        type='error',
        html=TRUE,
        closeOnClickOutside = FALSE,
        width='40%'
      )
      return(NULL)
    }
    
    outputFile <- inputFile[1, 1:19]
    temp <- inputFile$initialSampleTemp[1]
    volume <- inputFile$sampleVolume[1]
    acid_conc <- inputFile$normality[1]
    methodType <- toupper(inputFile$methodType[1])
    inc_method <- ifelse(methodType=="IPT", 1, 0) 
    gran_method <- ifelse(methodType=="GRAN", 1, 0)
    fit_method <- 0 
    fixed_method <- 0
    #create one cell of pH counter pairs
    pHCounterPair <- paste(inputFile$pH[!is.na(inputFile$pH)], inputFile$counterReading[!is.na(inputFile$pH)], sep=" ")
    data <- paste(pHCounterPair, sep = '', collapse = ' ')
   
    #other inputs that won't come from our inputFile
    filtered <- ifelse(inputFile$sampleType[1]=="ALK", "no", "yes")
    cor_factor <- 1.01
    units <- "digital"
    
    perl_script <- "ac_calcs_justcalcs.pl"
    # perl_script <- "test.pl"
    #run perl script, return alk/anc values!
    cmd <- paste ("perl", perl_script, temp, volume, filtered, acid_conc, cor_factor, units, paste("\"(", data, ")\"", sep=""), inc_method, gran_method, fit_method, fixed_method, sep = " ")
    perl_output <- system(cmd, intern=T)
    perl_output <- as.numeric(perl_output)
    #perl_output
    
    ##############################################################################################################
    ##############################################################################################################
    ##############################################################################################################
    if (!is.na(perl_output[3])){
      GRAN_meq_output <- perl_output[3] 
      GRAN_mg_output <- perl_output[4]
    } else {
      GRAN_meq_output <- perl_output[5] 
      GRAN_mg_output <- perl_output[6] 
    }
    outputFile$alkMeqPerL <- ifelse(inputFile$sampleType[1]=="ALK", ifelse(methodType=="IPT", perl_output[1], GRAN_meq_output), NA)
    outputFile$alkMgPerL <- ifelse(inputFile$sampleType[1]=="ALK", ifelse(methodType=="IPT", perl_output[2], GRAN_mg_output), NA)
    outputFile$ancMeqPerL <- ifelse(inputFile$sampleType[1]=="ANC", ifelse(methodType=="IPT", perl_output[1], GRAN_meq_output), NA)
    outputFile$ancMgPerL <- ifelse(inputFile$sampleType[1]=="ANC", ifelse(methodType=="IPT", perl_output[2], GRAN_mg_output), NA)
    outputFile$alkMeqPerL <- ifelse(!is.na(outputFile$alkMeqPerL), round(outputFile$alkMeqPerL, 2), NA)
    outputFile$alkMgPerL <- ifelse(!is.na(outputFile$alkMgPerL), round(outputFile$alkMgPerL, 2), NA)
    outputFile$ancMeqPerL <- ifelse(!is.na(outputFile$ancMeqPerL), round(outputFile$ancMeqPerL, 2), NA)
    outputFile$ancMgPerL <- ifelse(!is.na(outputFile$ancMgPerL), round(outputFile$ancMgPerL, 2), NA)
    
    #create the rest of the fields required for ingest
    
    #create stationID as actual named location: 
    #validate stationID input against one of these: c("s2", "re", "in", "ot", "c0", "c1", "c2", "c3", "w1", "w2", "w3", "w4", "w5", "w6", "w7", "w8")
    outputFile$stationID <- ifelse(substr(inputFile$stationID[1], 1, 1) == "c", 
                                   paste(toupper(inputFile$siteID[1]), "AOS.buoy", tolower(inputFile$stationID[1]), sep = "."),
                                   ifelse(inputFile$stationID[1]=="re", 
                                          paste(toupper(inputFile$siteID[1]), "AOS.reach", sep = "."),
                                          ifelse(substr(inputFile$stationID[1], 1, 1) == "w", 
                                                 paste(toupper(inputFile$siteID[1]), "AOS.groundwater.well", paste0("00", substr(inputFile$stationID[1], nchar(inputFile$stationID[1]), nchar(inputFile$stationID[1]))), sep = "."), 
                                                 ifelse(inputFile$stationID[1]=="if", 
                                                        paste0(toupper(inputFile$siteID[1]), ".AOS.inflow"), 
                                                        ifelse(inputFile$stationID[1]=="ot", 
                                                               paste0(toupper(inputFile$siteID[1]), ".AOS.littoral4"),
                                                               paste0(toupper(inputFile$siteID[1]), ".AOS.S2"))))))
    
    #combine date and time (make sure date is in right format first), and startDate = collectDate
    if(substr(inputFile$collectDate[1], 1, 2)=="20" & grepl("-", inputFile$collectDate[1])){
      collectDate <- as.Date(inputFile$collectDate[1], "%Y-%m-%d")
    } else if(substr(inputFile$collectDate[1], 1, 2)=="20" & !grepl("-", inputFile$collectDate[1])){
      collectDate <- paste(substr(inputFile$collectDate[1], 1, 4), substr(inputFile$collectDate[1], 5, 6), substr(inputFile$collectDate[1], 7, 8), sep = "-")
    } else {
      collectDate <- as.Date(inputFile$collectDate[1], "%m/%d/%Y")
    }
    
    if(substr(inputFile$titrationDate[1], 1, 2)=="20" & grepl("-", inputFile$titrationDate[1])){
      titrationDate <- as.Date(inputFile$titrationDate[1], "%Y-%m-%d")
    } else if(substr(inputFile$titrationDate[1], 1, 2)=="20" & !grepl("-", inputFile$titrationDate[1])){
      titrationDate <- paste(substr(inputFile$titrationDate[1], 1, 4), substr(inputFile$titrationDate[1], 5, 6), substr(inputFile$titrationDate[1], 7, 8), sep = "-")
    } else {
      titrationDate <- as.Date(inputFile$titrationDate[1], "%m/%d/%Y")
    }
    
    outputFile$collectDate <- ifelse(nchar(inputFile$collectTime[1])==3,
                                     paste(collectDate, "T0", substr(inputFile$collectTime[1], 1, 1), ":", substr(inputFile$collectTime[1], 2, 3), sep = ""),
                                     ifelse(nchar(inputFile$collectTime[1])==4 & !grepl(":", inputFile$collectTime[1]), 
                                            paste(collectDate, "T", substr(inputFile$collectTime[1], 1, 2), ":", substr(inputFile$collectTime[1], 3, 4), sep = ""),
                                            ifelse(nchar(inputFile$collectTime[1])==4 & grepl(":", inputFile$collectTime[1]),
                                            paste(collectDate, "T0", inputFile$collectTime[1], sep = ""),
                                                   paste(collectDate, "T", inputFile$collectTime[1], sep = ""))))
    outputFile$titrationDate <- ifelse(nchar(inputFile$titrationTime[1])==3,
                                     paste(titrationDate, "T0", substr(inputFile$titrationTime[1], 1, 1), ":", substr(inputFile$titrationTime[1], 2, 3), sep = ""),
                                     ifelse(nchar(inputFile$titrationTime[1])==4 & !grepl(":", inputFile$titrationTime[1]), 
                                            paste(titrationDate, "T", substr(inputFile$titrationTime[1], 1, 2), ":", substr(inputFile$titrationTime[1], 3, 4), sep = ""),
                                            ifelse(nchar(inputFile$titrationTime[1])==4 & grepl(":", inputFile$titrationTime[1]),
                                                   paste(titrationDate, "T0", inputFile$titrationTime[1], sep = ""),
                                                   paste(titrationDate, "T", inputFile$titrationTime[1], sep = ""))))
    

    outputFile$startDate <- outputFile$collectDate
    
    #create parentSampleID and domainLabSampleID
    outputFile$parentSampleID <- paste(inputFile$siteID[1], inputFile$stationID[1], gsub("-", "", collectDate), sep = ".")
    outputFile$parentSampleFate <- 'active'
    outputFile$parentSampleCode <- NA
    outputFile$domainSampleID <- ifelse(inputFile$sampleType[1]=="ALK", paste(outputFile$parentSampleID, "ALK", sep = "."), paste(outputFile$parentSampleID, "ANC", sep = ".")) 
    outputFile$domainSampleID <- ifelse(outputFile$replicate=="Yes", paste(outputFile$domainSampleID, "Rep2", sep = "."), outputFile$domainSampleID)
    outputFile$domainSampleFate <- 'processed'
    outputFile$domainSampleCode <- NA
    
    outputFile$titrationDataString <- data ###double check this might need to be in different format to match existing data
    outputFile$initialSamplepH <- ifelse(inputFile$counterReading[1]==0, inputFile$pH[1], "")
    
    #add dataQF to be populated by warnings below
    outputFile$dataQF <- NA
    
    #maybe also need blank uid column (I think not because it will be created by parser coming in)
    outputFile$uid <- NA
    
    #don't restrict fields here - need to be able to allow older files to work in app. let ingest wb decide which fields to ingest
    # #******THIS WILL NEED TO CHANGE IF INGEST FOR DOMAIN LAB EVER CHANGES**********************
    # ingestFields <- c('uid', 'stationID', 'startDate', 'collectDate', 'titrationDate', 'parentSampleID', 'parentSampleFate', 'parentSampleCode', 'domainSampleID', 'domainSampleFate', 'domainSampleCode', 'titrationLocation', 'sampleType', 'pH4CheckValue', 'pH7CheckValue', 'pHMeterCalibration', 'initialSamplepH', 'initialSampleTemp', 'normality', 'sampleVolume', 'methodType', 'remarks', 'measuredBy', 'dataQF', 'titrationDataString', 'alkMeqPerL', 'alkMgPerL', 'ancMeqPerL', 'ancMgPerL')
    #names(inputFile)
    #ingestFields[!ingestFields%in%names(outputFile)]
    #put columns in right order to make checking easier
    # outputFile2 <- outputFile[c(ingestFields)]
    

    #Jim addition:
    rep<-ifelse(outputFile$replicate=='Yes',TRUE,FALSE) #this is used in downloadHandler
   
    #If titration date > 72 hours from collection, add remark
    outputFile$collectDateDate <- as.POSIXct(outputFile$collectDate, format='%Y-%m-%dT%H:%M')
    outputFile$titrationDateDate <- as.POSIXct(outputFile$titrationDate, format='%Y-%m-%dT%H:%M')

    if(difftime(outputFile$titrationDateDate, outputFile$collectDateDate, units = 'hours') > 72){
      if(is.na(outputFile$remarks)){
        outputFile$remarks <- 'sample titration completed >72 hours after collection'
      }else{
        sep <- ifelse(substr(outputFile$remarks, nchar(outputFile$remarks),nchar(outputFile$remarks)) == '.', ' ', '. ') #avoid double period
        outputFile$remarks <- paste(outputFile$remarks,'sample titration completed >72 hours after collection', sep = sep)
      }
    }

    outputFile <- outputFile %>% rename(pH4pH7Slope = pH4_pH7_slope, pH7pH10Slope = pH7_pH10_slope)
    outputFile <- select(outputFile, -collectDateDate, -titrationDateDate) 
    return(list(outputFile, inputFile, collectDate,rep)) #added rep
    
    #Result <- outputFile[1, 26:29]
    #Result
    
    #outputFile_name <- paste(inputFile$siteID[1], inputFile$stationID[1], gsub("-", "",collectDate), "titrationResult.csv", sep="_")
    #write.csv(outputFile, outputFile_name, na="", row.names = F)
    # output$downloadData <- downloadHandler(
    #   filename = function() { paste(inputFile$siteID[1], inputFile$stationID[1], gsub("-", "",collectDate), "titrationResult.csv", sep="_") },
    #   content = function(file) {
    #     write.csv(datasetInput(), file)

  }) #end generate_output
  
  #Jim's mod:
  #download file ----
  output$downloadData <- downloadHandler(
    # shiny::validate(need(input$input_file!='','Select a file'))

    filename = function() {
      if(generate_output()[[4]]){ #if replicate sample
        filename<-paste(generate_output()[[2]]$siteID[1], generate_output()[[2]]$stationID[1], gsub("-", "", generate_output()[[3]]), generate_output()[[2]]$sampleType[1], "titrationResult","Rep2.csv", sep="_")
      }else{
        filename<-paste(generate_output()[[2]]$siteID[1], generate_output()[[2]]$stationID[1], gsub("-", "", generate_output()[[3]]), generate_output()[[2]]$sampleType[1], "titrationResult.csv", sep="_")
      }
      },
    content = function(file) {
      write.table(generate_output()[[1]], file, sep = ",", row.names = F)
    },
    contentType = "text/csv"
  )

  ###Jim addition####
  #create new results table to replace original. Changes to new table:
  #1. no wrapping so takes up less vertical space
  #2. reordered columns moved sampleID, normality, type, method, titration values to front so easily visible. moved titrationDataString to end
  #Create Table ----
  output$results<-DT::renderDT({
    if(debug==1){browser()}

    data<-generate_output()[[1]]
    # data<-out()
    shiny::validate(need(!is.null(data),''))
    #move titrationDataString to the last column
    # data<-data[,c(1:24,26:29,25)] #original w/ just titration string moved to end
 
    if(data$sampleType=='ALK'){
      # col.order<-c(9,4,19,13,20:21,26:27,5,1:3,6:8,10:12,14:18,22:25,28:29) #alk values near front
      if('fieldpH' %in% names(data)){ #new spreadsheet
        data<-subset(data,select=c(sampleType,normality,sampleVolume,methodType,alkMeqPerL,alkMgPerL,fieldpH,initialSamplepH,pH4pH7Slope,pH7pH10Slope,pHMeterCalibration,initialSampleTemp,domainSampleCode,replicate,collectDate,titrationDate,measuredBy,remarks,titrationDataString))
      }else{ #old spreadsheet
        data<-subset(data,select=c(sampleType,normality,sampleVolume,methodType,alkMeqPerL,alkMgPerL,initialSamplepH,pH4CheckValue,pH7CheckValue,pHMeterCalibration,initialSampleTemp,domainSampleCode,replicate,collectDate,titrationDate,measuredBy,remarks,titrationDataString))
      }
    }else{ #ANC
      if('fieldpH' %in% names(data)){ #new spreadsheet
        data<-subset(data,select=c(sampleType,normality,sampleVolume,methodType,ancMeqPerL,ancMgPerL,fieldpH,initialSamplepH,pH4pH7Slope,pH7pH10Slope,pHMeterCalibration,initialSampleTemp,domainSampleCode,replicate,collectDate,titrationDate,measuredBy,remarks,titrationDataString))
      }else{ #old spreadsheet
        data<-subset(data,select=c(sampleType,normality,sampleVolume,methodType,ancMeqPerL,ancMgPerL,initialSamplepH,pH4CheckValue,pH7CheckValue,pHMeterCalibration,initialSampleTemp,domainSampleCode,replicate,collectDate,titrationDate,measuredBy,remarks,titrationDataString))
      }
    } 
    # data<-data[,col.order] #reorder table using order set above
    mytable<-datatable(data,
                       rownames=FALSE,
                       class='compact cell-border nowrap',
                       options=list(dom='t',
                                    ordering=FALSE,
                                    scrollX=TRUE,
                                    autoWidth=TRUE,
                                    columnDefs=list(list(className='dt-center',targets='_all'))
                       )
                     )
  },server=TRUE)
  
  #### validate data ----
  #validate data file before downloading from portal
  data.valid<-reactive({
    if(debug==1){browser()}
    data.file<-generate_output()[[1]]
    # shiny::validate(need(nrow(data.file)>0,'Please select a file to upload'))
    
    #format collectDate
    data.file$collectDate <- as.POSIXct(data.file$collectDate, format='%Y-%m-%dT%H:%M')
    data.file$titrationDate <- as.POSIXct(data.file$titrationDate, format='%Y-%m-%dT%H:%M')
    #get user selected input
    # units.name<-names(unit.choices[unit.choices==input$units])
    
    #get site and sample type from file uploaded by user
    site<-substr(data.file$stationID,1,4)
    sampleType<-data.file$sampleType
    # loc<-substr(data.file$domainSampleID,6,7)
    
    ##get just ALK or ANC (based on uploaded file) and selected units (user choice) and location (ss,c0,c1,c2,r0,r1)
    sample.units<-paste0(tolower(sampleType),input$units)

    #from file upload
    data<-data.file[,c('collectDate','domainSampleID',grep(sample.units,names(data.file),value=TRUE))]
    names(data)<-c('collectDate','domainSampleID','titration')
    
    #make sure sampleType (ALK or ANC) in filename matches what in the file
    filename<-input$input_file$name
    match.alk<-gregexpr("ALK|ANC",filename)
    matchlength<-length(attr(match.alk[[1]],'match.length'))
    if(site=='WALK'){ #WALK has 'ALK' in it so need second occurance (assuming site will be first in filename)
      sampleType.file<-substr(filename,match.alk[[1]][2],match.alk[[1]][2]+2) 
    }else{
      sampleType.file<-substr(filename,match.alk[[1]][1],match.alk[[1]][1]+2)
    }
    type.match<-sampleType==sampleType.file
    error<-FALSE #default error
   
    if(!type.match){
      error<-TRUE
      error.text<-tags$span('The sample types do not match.',tags$br(),
                            'Sample type in file name =',sampleType.file,tags$br(),'Sample type in data =',sampleType)
    }
    
    #check if titration value is NA
    if(is.na(data$titration)){
      error <- TRUE
      error.text <- tags$span('Your titration value is missing',tags$br(),tags$b('Do not upload your data'),
                     tags$br(),'Check your data and make sure everything is correct. Is methodType missing or incorrect? Is there a zero in the first row of the counterReading column?')
    }
    #check that all necessary fields are filled in
    missingFields<-data.frame(is.na(data.file[,c('stationID','measuredBy','titrationLocation','collectDate','titrationDate','sampleType','pHMeterCalibration','normality','initialSampleTemp','sampleVolume','methodType', 'replicate')]))
    if(rowSums(missingFields)>0){
      error <- TRUE
      missingFieldNames<-names(missingFields)[unlist(missingFields)]
      error.text <- tags$span('Your titration file is missing:',tags$tr(HTML(paste(missingFieldNames,collapse=", "))),tags$br(),'Please fix and upload file again')
      # note on above line: tags$tr(HTML(paste(missingFieldNames,collapse=", "))) this code is needed if multiple elements in missingFieldNames. this gets them all to print out with a delimiter set by collapse
    }
    #check that titration date > collection date
    if(data.file$collectDate > data.file$titrationDate){
      error <- TRUE
      error.text <- tags$span('The titration time is before the collection time')
    }
    
    #check that titration date < 72 hours from collection
    #this check is done in generate_output and the alert created in plot (along with warning about being outside of window).
    #It is there because it download is still allowed for this and alerts will overwrite if both >72 hrs and outside window.

    
    #check if titration date is > 1 week (168 hrs) after collection time - don't allow upload
    if(difftime(data.file$titrationDate, data.file$collectDate, units = 'hours') > 168){
      error <- TRUE
      error.text <- tags$span('The titration time is more than 1 week after collection. Titration no longer valid. Please create a ServiceNow INC')
    }
    
    #allow download if no errors
    if(!error){
      # shinyjs::enable('downloadData')
      return(TRUE) 
    }else{
     # if(error){
      #send a sweet alert for the error
      sendSweetAlert(
        session=session,
        title='Error',
        text=error.text,
        type='error',
        html=TRUE,
        closeOnClickOutside = FALSE,
        width='40%'
      )
       #turn off download button if error
       shinyjs::disable('downloadData')
       return(FALSE) 
       
      }
  })

  #pull data from Portal ----
  data.portal<-reactive({
    if(debug==1){browser()}
    shiny::validate(need(data.valid(),'Data file contains an error, please fix and upload it again')) #this required valid data to download from portal - don't delete this
    
    data.file<-generate_output()[[1]]
    shiny::validate(need(nrow(data.file)>0,'Please select a file to upload'))
    
    #pull site and location from uploaded data
    site<-substr(data.file$stationID,1,4)
    loc<-substr(data.file$domainSampleID,6,7)
    sample.date<-as.POSIXlt(data.file$startDate)
    #Get data from NEON Data Portal
    if(testmode==1){
      domlab<-readRDS('TestDataPOSE.rds')
      data<-read.csv('test data/POSE_ss_20201208_ALK_newFields.csv',header=TRUE)
      # domlab<-readRDS('TestDataCRAM.rds')
      # data<-read.csv('CRAM_c1_20201020_ALK_titrationResult.csv',header=TRUE)
      
      input<-data.frame(units=c('MeqPerL'))
    }else{
      startdate<-as.POSIXlt(Sys.Date())
      startdate$year<-startdate$year-5 #subtract five years
      #set NEON data product ID dpid - ground or surface water chem
      if(grepl('w',loc)){ #if from a well
        dpid<-'DP1.20092.001' #groundwater chem
        datatable<-'gwc_domainLabData'
        }else{
          dpid<-"DP1.20093.001"
          datatable<-'swc_domainLabData'
        }
        
        data.neon<-loadByProduct(dpID=dpid,
                                 site=site,
                                 startdate=format(startdate,'%Y-%m-%d'), #5 years ago
                                 enddate=format(sample.date,'%Y-%m-%d'), #today format(Sys.Date(),'%Y-%m')
                                 check.size=FALSE,
                                 tabl=datatable,
                                 include.provisional = TRUE,
                                 release = 'LATEST',
                                 token=Sys.getenv("NEON_LATEST")
                                )

        list2env(data.neon,globalenv())
        domlab<-get(datatable) #assigns datatable chosen above to domlab
      }
      domlab$loc<-tolower(substr(domlab$domainSampleID,6,7))
    
    return(domlab)
  })#end reactive
  
  
  #create plot ----
  output$plot<-renderPlotly({
    if(debug==1){browser()}
    # shiny::validate(need(nrow(generate_output()[[1]]>0),''))
    shiny::req(generate_output())
    shiny::req(input$units)
    shiny::validate(need(data.valid(),'Data file contains an error, please fix and upload it again')) #needed?
    # shiny::req(out())
    data.portal<-data.portal()
    data.file<-generate_output()[[1]]
    # data.file <- out()
    
    #format collectDate in data.portal
    data.portal$collectDate<-as.Date(data.portal$collectDate)
    data.file$collectDate<-as.Date(data.file$collectDate)
    #get user selected input
    units.name<-names(unit.choices[unit.choices==input$units])
 
    #get site and sample type from file uploaded by user
    site<-substr(data.file$stationID,1,4)
    sampleType<-data.file$sampleType
    loc<-substr(data.file$domainSampleID,6,7)
    
    ##get just ALK or ANC (based on uploaded file) and selected units (user choice) and location (ss,c0,c1,c2,r0,r1)
    sample.units<-paste0(tolower(sampleType),input$units)
    print(sample.units)

    #portal
    data.portal$loc[data.portal$loc %in% c('c0','c1')]<-'c0/c1'
    data.portal<-data.portal[,c('collectDate','domainSampleID',grep(sample.units,names(data.portal),value=TRUE),'loc')]
    names(data.portal)<-c('collectDate','domainSampleID','titration','location')
    
    #from file upload
    data<-data.file[,c('collectDate','domainSampleID',grep(sample.units,names(data.file),value=TRUE))]
    names(data)<-c('collectDate','domainSampleID','titration')
    
    # shiny::validate(
    #   need(!is.na(data$titration),'Titration value missing. Check your data. Make sure there is a zero in the first row of the counterReading column'),
    #   errorClass='NAvalue'
    #   )
    
    #remove NA values before plotting
    data.portal<-data.portal[!(is.na(data.portal$titration)),]
    # data.portal<-data.portal[!(is.na(data.portal$alkMeqPerL)),]
    
    
    #validate current data - is it within the threshold of the mean of past data?
    thresh<-2
    #use only data form current location
    loc.adj<-ifelse(loc %in% c('c0','c1'),'c0/c1',loc) #need to adj loc (from data.file) so that it matches portal data 
    data.loc<-data.portal[data.portal$loc==loc.adj,]
    mean.portal<-mean(data.loc$titration)
    titration.value<-data$titration
    
    #need to handle when wells are sampled for the first time or when well only sampled once before (sd won't work on 0 or 1 value)
    #this may happen if a target well is dry or cannot be sampled for some other reason
    if(nrow(data.loc)<1){
      sd.portal <- 0 #no previous data. set to zero so there is no range
      valcheck <- FALSE #bypass the check
      upperlim<-0
      lowerlim<-0
    }else{
      if(nrow(data.loc)<2){
        sd.portal <- data.loc$titration*.1 #only 1 previous value so can't do sd. just take 10%
      }else{
        sd.portal<-sd(data.loc$titration)
      }
      #when 1 or more rows calc lims and do check
      upperlim<-mean.portal+thresh*sd.portal
      lowerlim<-mean.portal-thresh*sd.portal
      valcheck<-titration.value>upperlim | titration.value<lowerlim
    }

    # valcheck<-ifelse(is.na(valcheck),FALSE,valcheck) #avoids warning on ln445 b/c valcheck is NA initially. could prob fix this with validation but I couldn't figure it out
    # textval <- tags$span('Your titration value is outside the validation window (mean +/- 2SD).',tags$br(),'Check your data before uploading')

    hr72check <- ifelse(grepl('>72 hours', data.file$remarks), TRUE, FALSE)
      # hr72check <- TRUE
      # text72 <- tags$span('Titration time is more than 72 hours after collection. Submit a ServiceNow INC.')
    # }
    # }else{
    #   hr72check <- FALSE
    # }
    # textFinal <- ifelse(valcheck & hr72check, tagList(textval, text72),
    #                     ifelse(valcheck & !hr72check, textval,
    #                            ifelse(!valcheck & hr72check,text72,'no text')))

    if(valcheck & hr72check){
      text <- tags$span('Your titration value is outside the validation window (mean +/- 2 SD).',tags$br(),'Check your data before uploading', tags$br(), tags$br(),
                        'The titration time is more than 72 hours after collection.', tags$b('Please create a ServiceNow INC'))
    }else if(valcheck){
      text <- tags$span('Your titration value is outside the validation window (mean +/- 2 SD).',tags$br(),'Check your data before uploading')
    }else if(hr72check){
      text <- tags$span('The titration time is more than 72 hours after collection.', tags$b('Please create a ServiceNow INC'))
    }
    # shiny::req(out())  
   if(valcheck | hr72check){
     # text <- paste(text, text72)
    sendSweetAlert(
      session=session,
      title='Warning',
      text=text,
      type='warning',
      html=TRUE,
      closeOnClickOutside = FALSE,
      width='40%'
    )
   }#else{
     shinyjs::enable('downloadData')
   # }
    
    #hovertext
    hover.text<-paste(data.portal$location,format(data.portal$collectDate,'%Y-%m-%d'),data.portal$titration,sep=', ')
    ht<-paste(format(data$collectDate,'%Y-%m-%d'))
    #create plot of portal data plus current data 
      shiny::validate(need(nrow(data>0),'Please select a file to upload'))

      mycolors<-c('LightGray','#1f77b4')
      data.portal$location<-as.factor(data.portal$location)
      
      #add switch to determine order of levels and colors 
      all.loc<-unique(data.portal$location)

      if(grepl('w',loc)){
        wells<-sort(unique(all.loc))
        if(any(grepl(loc,wells))){
          #if loc is in wells remove loc from wells so can add it to end below
          w<-wells[-grep(loc,wells)]
        }else{
          #keep wells as is
          w <- wells 
        }
        mylevels <- c(as.character(rev(w)),loc) #add loc to end of wells
        mycolors<-c(rep('LightGray',length(mylevels)-1),'#1f77b4')
        
      }else if(loc=='in'){
        mylevels<-c('c2','c0/c1','ot','in')
        mycolors<-c(rep('LightGray',3),'#1f77b4')
          
      }else if(loc=='ot'){
        mylevels<-c('c2','c0/c1','in','ot')
        mycolors<-c(rep('LightGray',3),'#1f77b4')
        }else{
          mylevels<-switch(loc,
                         'ss'=c('re','ss'),
                         're'=c('ss','re'),
                         'c0'=c('c2','c0/c1'),
                         'c1'=c('c2','c0/c1'),
                         'c2'=c('c0/c1','c2')
                         )
        }
      plot_ly(data=data.portal)%>%
        add_trace(x=c(min(data.portal$collectDate),data$collectDate),y=c(lowerlim,lowerlim),
                  type='scatter',
                  mode='lines',
                  showlegend=FALSE,
                  colors=mycolors,
                  line=list(color='rgba(0,0,0,0)'))%>%
        add_trace(x=c(min(data.portal$collectDate),data$collectDate),y=c(upperlim,upperlim),
                  type='scatter',
                  mode='lines',
                  fill='tonexty',
                  fillcolor='rgba(31,119,180,0.1)',
                  name=paste0('Validation Window<br>(', as.character(mylevels[length(mylevels)]),')'),
                  line=list(color='rgba(0,0,0,0)'))%>% 
        add_trace(data=data.portal,
              x=~collectDate,
              y=~titration,
              type='scatter',
              mode=mode(), #selected by user
              color=factor(data.portal$location,levels=mylevels),
              inherit = FALSE,
              showlegend=TRUE,
              hovertext=hover.text,
              hoverinfo='text'
              )%>%
        add_trace(data=data,
                  x=~collectDate,
                  y=~titration,
                  type='scatter',
                  mode='markers',
                  marker=list(color='red',size=8,symbol='circle'),
                  inherit=FALSE,
                  showlegend=TRUE,
                  name = 'Current Bout',
                  # hovertext=ht,
                  hovertext=paste(data$collectDate,data$titration,'Current Bout',sep=', '),
                  hoverinfo='text'
                  # hoverinfo='x+y'
        )%>%
        layout(title=paste(site,sampleType,mylevels[length(mylevels)]),
               yaxis=list(title=paste0(sampleType,' (',units.name,')')),
               legend=list(traceorder='reversed'))
  })#end renderplotly

  #eventReactive for mode because otherwise plotly plot created first without mode with causes brief error to appear to user
  mode<-eventReactive(input$mode,{
    if(debug==1){browser()}
    input$mode})
  
  #### create plot settings menu ####
  output$settings<-renderUI({
    if(debug==1){browser()}

    shiny::validate(need(nrow(generate_output()[[1]]>0),''))
    shiny::req(data.valid()) #keep this to prevent error alert from appearing twice
    
    dropdownButton(
      tags$h3('Plot Settings'),
      prettyRadioButtons(
        inputId='units',
        label='Select Units',
        # choiceNames=c('mg/L','mEq/L'), #moved to global.r
        # choiceValues = c('MgPerL','MeqPerL'),
        choices=unit.choices,
        selected = 'MgPerL', #default value
        icon=icon('check'),
        bigger=TRUE,
        status='info',
        animation = 'jelly'
      ),
      prettyRadioButtons(
        inputId = 'mode',
        label='Select Plot Type',
        choiceNames=c('Lines+Markers','Lines','Markers'),
        choiceValues=c('lines+markers','lines','markers'),
        icon=icon('check'),
        bigger=TRUE,
        status='info',
        animation='jelly'
      ),
      circle=TRUE,
      status='primary',
      icon=icon('gear'),
      width='300px',
      tooltip=tooltipOptions(title='Click to change settings')
    )
  })
  
}#end server