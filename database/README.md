# PhenoFlight Database Setup

This folder contains SQL scripts and data import utilities for the PhenoFlight database.

## Database Structure

### HLS EVI Tables (New)
- **hls_evi_slopderiv_long**: Time series of HLS EVI values (2016-2025)
- **mean_hls_evi**: Multi-year mean peak greenness statistics
- **annual_hls_evi**: Annual peak greenness dates by site and year

### Existing MODIS Tables
- **modis_evi_slopderiv_long**: Time series of MODIS EVI values (2003-2024)
- **mean_evi**: Multi-year mean peak greenness statistics
- **annual_evi**: Annual peak greenness dates by site and year
- **site_info**: NEON site metadata
- **phenocam**: PhenoCam images
- **surveys**: AOP survey information

## Setup Instructions

### 1. Create HLS Tables

Connect to the PostgreSQL database with admin privileges in DBeaver:
- **Nonprod host**: `nonprod-commondb.gcp.neoninternal.org`
- **Prod host**: `prod-commondb.gcp.neoninternal.org`
- **Database**: `phenoflight`
- **User**: admin user (not `shiny_phenoflight`)

Open `01_create_hls_tables.sql` in DBeaver's SQL editor, select all, and execute (Ctrl+A, then F5).

### 2. Import Data

Update the file paths at the top of `02_import_hls_data.R` to point to your local CSV files, then run in R:

```r
source("database/02_import_hls_data.R")
main()
```

Or step-by-step:
```r
conn <- connect_db()
import_hls_evi_long(conn, HLS_EVI_LONG_FILE)
import_mean_hls_evi(conn, MEAN_HLS_EVI_FILE)
import_annual_hls_evi(conn, ANNUAL_HLS_EVI_FILE)
dbDisconnect(conn)
```

### 3. Verify Data

```sql
-- Check record counts
SELECT 'hls_evi_slopderiv_long' as table_name, COUNT(*) as records FROM hls_evi_slopderiv_long
UNION ALL
SELECT 'mean_hls_evi', COUNT(*) FROM mean_hls_evi
UNION ALL
SELECT 'annual_hls_evi', COUNT(*) FROM annual_hls_evi;

-- Check site coverage
SELECT site_id, COUNT(DISTINCT year) as num_years
FROM hls_evi_slopderiv_long
GROUP BY site_id
ORDER BY site_id;
```

## Data Format

See `DATA_FORMAT.md` for detailed specifications on the required CSV format for each table.

## Notes

- Foreign keys reference the existing `site_info` table
- Indexes are created for optimal query performance
- Read-only access is granted to `shiny_phenoflight` user by the SQL script
- HLS data covers all NEON sites except D18 TOOL and D18 BARR (2016-2025)
- Years 2016-2024 overlap with MODIS data (future comparison opportunity)
- Always make schema changes to nonprod first, then promote to prod
