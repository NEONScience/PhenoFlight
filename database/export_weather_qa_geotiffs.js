// Earth Engine Script to export Weather QA GeoTIFFs for all NEON sites for a given year
// Export Weather QA GeoTIFFs for all NEON sites for a given year
// Exports to Google Drive folder: WeatherQAtiffs
// Filename format: c2025_SITECODE_weatherQA.tif

// ============================================================================
// CONFIGURATION
// ============================================================================

var YEAR = 2025;  // Change this to export different years
var DRIVE_FOLDER = 'WeatherQAtiffs';

// ============================================================================
// PROCESSING
// ============================================================================

// NEON BRDF Reflectance collection
var brdfCollection = ee.ImageCollection("projects/neon-prod-earthengine/assets/HSI_REFL/002");

// Date range for the year
var startDate = YEAR + '-01-01';
var endDate = YEAR + '-12-31';

// Filter collection by year
var yearCollection = brdfCollection.filterDate(startDate, endDate);

// Get unique site codes that have data for this year
var sitesWithData = yearCollection
  .aggregate_array('NEON_SITE')
  .distinct()
  .sort();

print('Exporting Weather QA GeoTIFFs for ' + YEAR);
print('Discovering sites with data...');

// Evaluate to get the actual list of sites
sitesWithData.evaluate(function(sites) {
  
  print('Found ' + sites.length + ' sites with data in ' + YEAR);
  print('Sites: ' + sites.join(', '));
  print('==================================================');
  
  // Loop through each site that has data
  sites.forEach(function(site) {
    
    // Filter collection by site
    var siteImages = yearCollection
      .filterMetadata('NEON_SITE', 'equals', site);
    
    // Mosaic all images for the site (in case multiple flights/dates)
    var mosaicked = siteImages.mosaic();
    
    // Extract Weather QA band
    var weatherQA = mosaicked.select(['Weather_Quality_Indicator']);
    
    // Get the geometry (union of all image footprints)
    var geometry = siteImages.geometry();
    
    // Filename: c2025_SITECODE_weatherQA
    var filename = 'c' + YEAR + '_' + site + '_weatherQA';
    
    // Export to Google Drive
    Export.image.toDrive({
      image: weatherQA,
      description: filename,
      folder: DRIVE_FOLDER,
      fileNamePrefix: filename,
      region: geometry,
      scale: 50,  // Resample to 50m resolution (from 1m native) to reduce file size
      // crs is automatically inherited from the image's projection
      maxPixels: 1e13,
      fileFormat: 'GeoTIFF',
      formatOptions: {
        cloudOptimized: false
      }
    });
    
    print('✓ Queued export: ' + filename);
  });
  
  print('==================================================');
  print('Go to the Tasks tab → Click "RUN" for each export');
  print('Files will be saved to Google Drive/' + DRIVE_FOLDER + '/');
  print('Filename format: c' + YEAR + '_SITECODE_weatherQA.tif');
});
