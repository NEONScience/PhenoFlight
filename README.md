# PhenoFlight

Shiny application for visualizing vegetation phenology conditions during NEON AOP airborne surveys. For each NEON site and selected year, the app displays the annual peak greenness window derived from MODIS or HLS EVI, overlaid with AOP survey dates, alongside a PhenoCam image from the survey period and an interactive map showing flight boundaries, land cover, and cloud conditions.

## App Features

### Sidebar
- **NEON Site selector**: dropdown populated from the database at startup.
- **EVI Data Source**: radio button to switch between MODIS EVI (2003–2024) and HLS EVI (2016–2025).
- **Year to Highlight**: dynamic dropdown; available years update based on the selected EVI source.
- **PhenoCam image**: displays the site's phenocam image for the selected survey year, downloaded from GCS at runtime. Falls back to a placeholder image if none is available.
- **Help text**: describes the peak greenness methodology and EVI sources.
- **Link**: AOP Earth Engine Data Viewer (external app).

### Main Panel
- **EVI phenology plot** (Plotly): time series of annual EVI curves for all available years (dashed lines), with the selected year highlighted in red/orange, the long-term mean in black/green, a shaded bar for the mean peak greenness window, and a shaded bar for the actual AOP survey dates for the selected year.
- **Data table**: summary of mean and actual phenology dates for the selected site and year (mean/actual EVI start/end, mean/actual phenocam start/end, survey dates).
- **Interactive Leaflet map** with the following toggleable layers:
  - Shaded Relief (Esri)
  - Satellite Imagery (Esri)
  - Land Cover — NLCD 2016 (WMS tile layer)
  - Cloud Cover raster (GeoTIFF from GCS; see raster format notes below)
  - AOP Priority 1 Flight Box (polygon shapefile from GCS, orange)
  - TOS Boundary (polygon shapefile from GCS, red)
  - NEON Tower with Phenocam (point marker from GCS shapefile)

### Cloud Cover Raster Format
All weather QA GeoTIFFs (2015–2025) are now single-band classification rasters exported from GEE:
- **Single-band** (current, 2015–2025): `Weather_Quality_Indicator` band (1 = <10% cloud, 2 = 10–50% cloud, 3 = >50% cloud); 0 set to NA for transparency; rendered with green/yellow/red palette.
- **Multi-band RGB** (legacy, pre-2015 or un-migrated files): 3-band raster rendered as a color image.

The app auto-detects the number of bands and renders accordingly, so both formats remain supported.

## Repository Structure

- **app/**: PhenoFlight Shiny application and Dockerfile to create container running Shiny server.
  - `src/global.R` — library loading, GCS auth, database connection, startup MODIS EVI query (preloads all sites for the site selector), month-break helpers.
  - `src/ui.R` — UI layout.
  - `src/server.R` — reactive logic, database queries, plot/map/table/image rendering.
  - `src/DESCRIPTION` — R package dependencies used to build the Docker container.
- **dashboard/**: AOP coverage dashboard application and Dockerfile.
- **database/**: SQL scripts, R import utilities, and GEE export workflow for PostgreSQL database setup (see `database/README.md`).
  - `export_weather_qa_geotiffs.js` — Google Earth Engine script to export single-band weather QA GeoTIFFs for all NEON sites for a given year; configure `YEAR` and run in the [GEE Code Editor](https://code.earthengine.google.com/).
  - `EXPORT_WEATHER_QA_README.md` — Step-by-step instructions for the GEE export → Google Drive → GCS → database update workflow.

## Branches

- **main**: PR protected; commit via PR triggers GCP prod container build (https://phenoflight.gcp.neoninternal.org)
- **nonprod**: PR protected; commit via PR triggers GCP nonprod container build (https://phenoflight-nonprod.gcp.neoninternal.org)
- **other**: variously named branches for development and testing; no GCP containers associated.

## Database

The app connects to a PostgreSQL database at startup and holds a persistent connection (closed on app stop). The database name is set via the `DB_NAME` environment variable (default: `phenoflight`).

### Key Tables
| Table | Description |
|---|---|
| `site_info` | NEON site metadata (lat/lon, zoom, shapefile paths, NLCD info) |
| `surveys` | AOP survey date windows per site and year |
| `phenocam` | PhenoCam image paths and mean phenocam start/end dates |
| `weather_qa` | Weather QA GeoTIFF paths per site and year |
| `pheno_img` | PhenoCam JPG paths per site and year |
| `modis_evi_slopderiv_long` | MODIS EVI time series (2003–2024) |
| `mean_evi` | Long-term mean MODIS EVI peak greenness stats |
| `annual_evi` | Annual MODIS EVI peak greenness dates |
| `hls_evi_slopderiv_long` | HLS EVI time series (2016–2025) |
| `mean_hls_evi` | Long-term mean HLS EVI peak greenness stats |
| `annual_hls_evi` | Annual HLS EVI peak greenness dates |

## GCS File Storage

Static assets are stored in Google Cloud Storage (GCS) and downloaded at runtime via `googleCloudStorageR`. The bucket is selected based on the `DB_HOST` environment variable (nonprod vs. prod).

### PhenoCam Images (JPG)
- **prod** → `neon-aop-dashboards/phenoflight/phenocam`
- **nonprod** → `neon-nonprod-aop-dashboards/phenoflight/phenocam`

### Weather QA Rasters (GeoTIFF)
- **prod** → `neon-aop-dashboards/phenoflight/rasters`
- **nonprod** → `neon-nonprod-aop-dashboards/phenoflight/rasters`

### Shapefiles (GeoJSON / Shapefile)
- **prod** → `neon-aop-dashboards/phenoflight/shapefiles`
- **nonprod** → `neon-nonprod-aop-dashboards/phenoflight/shapefiles`

## Recent Changes

### Weather QA GeoTIFF Re-export from GEE (2015–2025)

- **All years updated**: Weather QA GeoTIFFs for 2015–2025 have been re-exported as single-band rasters directly from NEON's BRDF reflectance collection in Google Earth Engine (`projects/neon-prod-earthengine/assets/HSI_REFL/002`), replacing the previous PNG→GeoTIFF conversion approach.
- **New GEE export script**: `database/export_weather_qa_geotiffs.js` — exports the `Weather_Quality_Indicator` band at 50 m resolution to Google Drive (`WeatherQAtiffs/`), one file per NEON site per year (e.g., `c2025_ABBY_weatherQA.tif`).
- **Workflow documentation**: `database/EXPORT_WEATHER_QA_README.md` — describes the full export → download → GCS upload → database update workflow.
- **App rendering**: No app code changes required; the server already auto-detects single-band vs. RGB rasters. Single-band files are rendered with a green/yellow/red color palette.

### HLS EVI Support (branch: jm_20251201)

- **UI**: Added a radio button to select EVI data source — **MODIS EVI (2003–2024)** or **HLS EVI (2016–2025)**. The "Year to Highlight" selector updates dynamically based on the selected source.
- **EVI plot**: Refactored from hardcoded 2003–2024 MODIS traces to a dynamic loop that renders the appropriate year range for the selected EVI source. Y-axis label reflects the active source ("MODIS EVI" or "HLS EVI"). Mean EVI bar label updated from "Mean 22-year EVI Peak Greenness Window" to "Mean EVI Peak Greenness Window".
- **Database queries**: All three reactive queries (`df_subset`, `df_data_subset`, `df_data_subset2`) now branch on EVI source to use the appropriate tables (`modis_evi_slopderiv_long` / `hls_evi_slopderiv_long`, `mean_evi` / `mean_hls_evi`, `annual_evi` / `annual_hls_evi`).
- **Database name**: Now configurable via `DB_NAME` environment variable (defaults to `phenoflight`).
- **New database tables**: `hls_evi_slopderiv_long`, `mean_hls_evi`, `annual_hls_evi` — see `database/01_create_hls_tables.sql`.
- **Data import script**: `database/02_import_hls_data.R` — loads HLS EVI data from CSV/RDS files into the PostgreSQL database.
- **Help text**: Updated to describe both MODIS and HLS EVI as data source options.

## POCC

John Musinsky (jmusinsky@battelleecology.org)
