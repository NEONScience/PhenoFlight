-- ============================================================================
-- PhenoFlight Database Schema: HLS EVI Tables
-- ============================================================================
-- Purpose: Create tables for Harmonized Landsat-Sentinel (HLS) EVI data
--          to complement existing MODIS EVI data (2016-2025)
-- Author: Generated for PhenoFlight project
-- Date: 2026-02-06
-- ============================================================================

-- Table 1: hls_evi_slopderiv_long
-- Main time series table for HLS EVI values
-- Stores daily EVI values by site, vegetation type, and year
-- ============================================================================

CREATE TABLE IF NOT EXISTS hls_evi_slopderiv_long (
    id SERIAL PRIMARY KEY,
    site VARCHAR(50) NOT NULL,                    -- Short site code (e.g., 'BART')
    site_id VARCHAR(50) NOT NULL,                 -- Full site ID with domain (e.g., 'D01 BART')
    veg_type VARCHAR(10),                         -- Vegetation type code
    veg_desc VARCHAR(255),                        -- Vegetation description
    year INTEGER NOT NULL CHECK (year BETWEEN 2016 AND 2025),  -- Year of observation
    doy INTEGER NOT NULL CHECK (doy BETWEEN 1 AND 365),        -- Day of year
    evi_value FLOAT,                              -- EVI value for this DOY/year
    mean FLOAT,                                   -- Multi-year mean EVI for this DOY
    CONSTRAINT hls_evi_unique_record UNIQUE (site, site_id, veg_type, year, doy)
);

-- Create indexes for performance
CREATE INDEX idx_hls_evi_site ON hls_evi_slopderiv_long(site);
CREATE INDEX idx_hls_evi_site_id ON hls_evi_slopderiv_long(site_id);
CREATE INDEX idx_hls_evi_year ON hls_evi_slopderiv_long(year);
CREATE INDEX idx_hls_evi_site_year ON hls_evi_slopderiv_long(site, year);

COMMENT ON TABLE hls_evi_slopderiv_long IS 'HLS EVI time series data with slope derivatives for phenology analysis (2016-2025)';


-- ============================================================================
-- Table 2: mean_hls_evi
-- Multi-year mean statistics for peak greenness periods
-- ============================================================================

CREATE TABLE IF NOT EXISTS mean_hls_evi (
    id SERIAL PRIMARY KEY,
    site_id VARCHAR(50) NOT NULL UNIQUE,          -- Full site ID (e.g., 'D01 BART')
    veg_type VARCHAR(10),                         -- Vegetation type code
    veg_desc VARCHAR(255),                        -- Vegetation description
    mean_evi_start DATE,                          -- Mean start date of peak greenness
    mean_evi_end DATE,                            -- Mean end date of peak greenness
    stdev FLOAT,                                  -- Standard deviation of peak greenness dates
    num_years INTEGER,                            -- Number of years used in calculation
    CONSTRAINT fk_hls_mean_site FOREIGN KEY (site_id) REFERENCES site_info(site_id) ON DELETE CASCADE
);

CREATE INDEX idx_mean_hls_evi_site ON mean_hls_evi(site_id);

COMMENT ON TABLE mean_hls_evi IS 'Multi-year mean peak greenness statistics from HLS EVI data';


-- ============================================================================
-- Table 3: annual_hls_evi
-- Annual peak greenness dates by site and year
-- ============================================================================

CREATE TABLE IF NOT EXISTS annual_hls_evi (
    id SERIAL PRIMARY KEY,
    site_id VARCHAR(50) NOT NULL,                 -- Full site ID (e.g., 'D01 BART')
    year INTEGER NOT NULL CHECK (year BETWEEN 2016 AND 2025),
    evi_start DATE,                               -- Annual EVI peak start date
    evi_end DATE,                                 -- Annual EVI peak end date
    max_evi FLOAT,                                -- Maximum EVI value for the year
    max_evi_doy INTEGER,                          -- DOY of maximum EVI
    veg_type VARCHAR(10),                         -- Vegetation type code
    veg_desc VARCHAR(255),                        -- Vegetation description
    CONSTRAINT annual_hls_evi_unique UNIQUE (site_id, year),
    CONSTRAINT fk_annual_hls_site FOREIGN KEY (site_id) REFERENCES site_info(site_id) ON DELETE CASCADE
);

CREATE INDEX idx_annual_hls_evi_site ON annual_hls_evi(site_id);
CREATE INDEX idx_annual_hls_evi_year ON annual_hls_evi(year);
CREATE INDEX idx_annual_hls_evi_site_year ON annual_hls_evi(site_id, year);

COMMENT ON TABLE annual_hls_evi IS 'Annual peak greenness dates and statistics from HLS EVI data';


-- ============================================================================
-- Grant permissions to shiny user (read-only)
-- ============================================================================

GRANT SELECT ON hls_evi_slopderiv_long TO shiny_phenoflight;
GRANT SELECT ON mean_hls_evi TO shiny_phenoflight;
GRANT SELECT ON annual_hls_evi TO shiny_phenoflight;

-- Grant permissions on sequences if needed
GRANT USAGE, SELECT ON SEQUENCE hls_evi_slopderiv_long_id_seq TO shiny_phenoflight;
GRANT USAGE, SELECT ON SEQUENCE mean_hls_evi_id_seq TO shiny_phenoflight;
GRANT USAGE, SELECT ON SEQUENCE annual_hls_evi_id_seq TO shiny_phenoflight;


-- ============================================================================
-- Verification queries
-- ============================================================================

-- Run these after data import to verify:
-- SELECT COUNT(*) FROM hls_evi_slopderiv_long;
-- SELECT COUNT(DISTINCT site_id) FROM hls_evi_slopderiv_long;
-- SELECT MIN(year), MAX(year) FROM hls_evi_slopderiv_long;
-- SELECT site_id, COUNT(DISTINCT year) as num_years FROM hls_evi_slopderiv_long GROUP BY site_id ORDER BY site_id;
