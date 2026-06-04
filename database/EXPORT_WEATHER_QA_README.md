# Exporting Weather QA GeoTIFFs from Google Earth Engine

This workflow replaces the PNG→GeoTIFF conversion approach with direct export from NEON's BRDF reflectance data in GEE.

## Prerequisites

- Google Earth Engine account with access to NEON data
- Access to the NEON BRDF collection: `projects/neon-prod-earthengine/assets/HSI_REFL/002`

## Steps

### 1. Run the GEE Export Script

1. Open the [Google Earth Engine Code Editor](https://code.earthengine.google.com/)
2. Copy the contents of `export_weather_qa_geotiffs.js` into the editor
3. **Configure the year** (line 8):
   ```javascript
   var YEAR = 2025;  // Change to desired year
   ```
4. Click **Run** at the top of the code editor
5. Check the Console panel - it will list which sites are queued for export
6. Go to the **Tasks** tab (right side panel)
7. You'll see ~47 export tasks (one per site that has data)
8. Click **RUN** on each task to start the export
   - Tip: You can select multiple tasks and click "Run" to batch-start them
9. Wait for exports to complete (monitor in Tasks tab)

### 2. Download from Google Drive

1. Go to [Google Drive](https://drive.google.com/)
2. Navigate to the `WeatherQAtiffs` folder
3. Download all GeoTIFF files to your local machine
4. Files will be named: `c2025_ABBY_weatherQA.tif`, `c2025_BART_weatherQA.tif`, etc.

### 3. Upload to GCS

Upload the downloaded GeoTIFFs to your PhenoFlight GCS bucket:

```bash
gsutil -m cp c2025_*_weatherQA.tif gs://your-bucket-name/phenoflight/rasters/
```

Or use Google Cloud Console to upload manually.

### 4. Update Database

Update the `weather_qa` table in PostgreSQL:

```sql
-- Add entries for 2025 weather QA files
INSERT INTO weather_qa (site_id, survey_year, wqa_tif)
SELECT 
    s.site_id,
    2025,
    'phenoflight/rasters/c2025_' || s.site_code || '_weatherQA.tif'
FROM sites s
WHERE EXISTS (
    -- Only insert if the file exists (you uploaded it)
    SELECT 1 FROM unnest(ARRAY[
        'ABBY', 'BART', 'HARV', -- ... list sites you actually exported
    ]) AS code
    WHERE code = s.site_code
)
ON CONFLICT (site_id, survey_year) DO UPDATE
SET wqa_tif = EXCLUDED.wqa_tif;
```

Or import from a CSV list of sites that had data.

> **Note**: Weather QA GeoTIFF files matching `*_weatherQA.tif` (new convention) or `*Weather_Quality.tif` (legacy 2022–2024 convention, e.g. `c2023TALLWeather_Quality.tif`) are excluded from the git repository via `.gitignore`. All weather QA rasters are stored in GCS and downloaded by the app at runtime — do not commit them to the repo.

## Expected Output

Each GeoTIFF will have:
- **Single band**: Weather_Quality_Indicator (values: 1, 2, 3)
  - 1 = green (<10% cloud cover)
  - 2 = yellow (10-50% cloud cover)  
  - 3 = red (>50% cloud cover)
- **Native CRS**: Site-specific UTM zone (EPSG code embedded)
- **Resolution**: ~1m (NEON AOP native resolution)
- **Extent**: Full site coverage (mosaicked if multiple flights)

## Display in PhenoFlight

The existing `server.R` code (lines 470-545) already handles these files correctly:
- Detects year ≥ 2022 from filename prefix `c20XX`
- Applies colorFactor palette: green/yellow/red for classes 1/2/3
- Projects to Leaflet's CRS automatically

No code changes needed in PhenoFlight app!

## Troubleshooting

**"No data for SITE in 2025"**: That site didn't have BRDF data collected in 2025. Check NEON's data availability.

**Export fails with "User memory limit exceeded"**: The site coverage is very large. Try:
- Reducing `maxPixels` in the export (but may clip data)
- Exporting at coarser resolution (change `scale: 1` to `scale: 3`)

**GeoTIFF appears blank in viewers**: Use QGIS or load in R with `raster()` to verify. Some viewers don't display single-band classified rasters correctly.

## Notes

- **Replaces PNG workflow**: This approach bypasses `png_to_geotiff.py` entirely
- **Better quality**: No matplotlib artifacts, correct georeferencing, square pixels
- **Scalable**: Easy to re-export for new years or updated data
- **Batch processing**: Can export all sites in one GEE session
