# HLS Data Format Reference

This document describes the expected format for HLS EVI data files.

## 1. hls_evi_slopderiv_long.csv

Time series data with one row per site, vegetation type, year, and day of year.

### Required Columns:
```
site,site_id,veg_type,veg_desc,year,doy,evi_value,mean
```

### Example Data:
```csv
site,site_id,veg_type,veg_desc,year,doy,evi_value,mean
BART,D01 BART,41,Deciduous Broadleaf Forest,2016,1,0.2145,0.2234
BART,D01 BART,41,Deciduous Broadleaf Forest,2016,2,0.2156,0.2245
BART,D01 BART,41,Deciduous Broadleaf Forest,2016,3,0.2167,0.2256
HARV,D01 HARV,41,Deciduous Broadleaf Forest,2016,1,0.2089,0.2178
```

### Data Requirements:
- **site**: Short 4-letter site code (e.g., "BART", "HARV")
- **site_id**: Domain + site code (e.g., "D01 BART", "D01 HARV")
- **veg_type**: NLCD vegetation type code (e.g., "41", "42", "71")
- **veg_desc**: Full vegetation description (e.g., "Deciduous Broadleaf Forest")
- **year**: Integer 2016-2025
- **doy**: Day of year, integer 1-365
- **evi_value**: EVI value for that specific year/DOY (float)
- **mean**: Multi-year mean EVI for that DOY (float, same for all years at same DOY)

### Expected Record Count:
- ~47 sites (excluding D18 TOOL, D18 BARR)
- 10 years (2016-2025)
- 365 days per year
- **Approximate total: 171,000+ rows** (may vary by site/veg type)

---

## 2. mean_hls_evi.csv

Multi-year mean statistics, one row per site.

### Required Columns:
```
site_id,veg_type,veg_desc,mean_evi_start,mean_evi_end,stdev,num_years
```

### Example Data:
```csv
site_id,veg_type,veg_desc,mean_evi_start,mean_evi_end,stdev,num_years
D01 BART,41,Deciduous Broadleaf Forest,2024-05-15,2024-09-20,8.5,10
D01 HARV,41,Deciduous Broadleaf Forest,2024-05-18,2024-09-22,7.2,10
D02 SCBI,41,Deciduous Broadleaf Forest,2024-04-25,2024-10-10,6.8,10
```

### Data Requirements:
- **site_id**: Domain + site code (e.g., "D01 BART")
- **veg_type**: NLCD vegetation type code
- **veg_desc**: Full vegetation description
- **mean_evi_start**: Mean start date of peak greenness (DATE format: YYYY-MM-DD)
- **mean_evi_end**: Mean end date of peak greenness (DATE format: YYYY-MM-DD)
- **stdev**: Standard deviation of peak greenness dates (float, in days)
- **num_years**: Number of years used in calculation (integer, typically 10)

### Expected Record Count:
- **~47 rows** (one per site, excluding TOOL and BARR)

---

## 3. annual_hls_evi.csv

Annual peak greenness dates, one row per site/year combination.

### Required Columns:
```
site_id,year,evi_start,evi_end,max_evi,max_evi_doy,veg_type,veg_desc
```

### Example Data:
```csv
site_id,year,evi_start,evi_end,max_evi,max_evi_doy,veg_type,veg_desc
D01 BART,2016,2016-05-20,2016-09-15,0.6234,185,41,Deciduous Broadleaf Forest
D01 BART,2017,2017-05-18,2017-09-18,0.6456,183,41,Deciduous Broadleaf Forest
D01 HARV,2016,2016-05-25,2016-09-20,0.6123,188,41,Deciduous Broadleaf Forest
```

### Data Requirements:
- **site_id**: Domain + site code (e.g., "D01 BART")
- **year**: Integer 2016-2025
- **evi_start**: Annual peak greenness start date (DATE format: YYYY-MM-DD)
- **evi_end**: Annual peak greenness end date (DATE format: YYYY-MM-DD)
- **max_evi**: Maximum EVI value for that year (float)
- **max_evi_doy**: Day of year of maximum EVI (integer 1-365)
- **veg_type**: NLCD vegetation type code
- **veg_desc**: Full vegetation description

### Expected Record Count:
- **~470 rows** (47 sites × 10 years)

---

## Notes

1. **Date Formats**: All dates must be in `YYYY-MM-DD` format (e.g., "2016-05-15")
2. **Missing Values**: Use `NA` or leave blank for missing values
3. **Site Coverage**: Includes all NEON sites EXCEPT D18 TOOL and D18 BARR
4. **Vegetation Types**: Should match existing MODIS classification:
   - 41: Deciduous Broadleaf Forest
   - 42: Evergreen Needleleaf Forest
   - 43: Mixed Forest
   - 52: Shrub/Scrub
   - 71: Grassland/Herbaceous
   - 81: Pasture/Hay
   - 82: Cultivated Crops
   - 90: Woody Wetlands
   - 95: Emergent Herbaceous Wetland
5. **File Formats**: CSV (preferred) or RDS files are supported by the import script
6. **Character Encoding**: UTF-8 recommended

---

## Validation Checklist

Before importing, verify:

- [ ] All required columns are present
- [ ] No duplicate rows (site_id + year + doy for long format)
- [ ] Years are within 2016-2025 range
- [ ] DOY values are within 1-365 range
- [ ] Dates are in YYYY-MM-DD format
- [ ] Site codes match those in site_info table
- [ ] All 47 sites are included (minus TOOL and BARR)
- [ ] EVI values are reasonable (typically 0-1 range)
