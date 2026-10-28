-- ============================================================================
-- PhenoFlight Exports: Peak Greenness Dates & Actual Flight Dates
-- ============================================================================
-- Purpose: Export (1) annual site-year peak greenness dates (SOF/EOS),
--          (2) long-term mean peak greenness dates, and
--          (3) actual AOP flight dates, for all sites, combining both the
--          MODIS (2003-2024) and HLS (2016-2025) EVI data sources.
--
-- How to use in DBeaver:
--   1. Highlight ONE of the three query blocks below (they are independent).
--   2. Run it (Ctrl+Enter).
--   3. In the results grid: right-click -> Export resultset... -> CSV,
--      and save to C:\Users\jmusinsky\Downloads using these file names:
--        - annual_peak_greenness.csv  (query 1)
--        - mean_peak_greenness.csv    (query 2)
--        - flight_dates.csv           (query 3)
--
-- pg_date_source (queries 1 and 2; the database column is date_source, renamed here so it is not
-- confused with data_source = MODIS/HLS) travels with the data. Rows tagged DB_ONLY_CURATED were
-- hand-set for the app display and are NOT in the manuscript numbers: drop them
-- (pg_date_source IS DISTINCT FROM 'DB_ONLY_CURATED') before using an export in any analysis.
--
-- Note: Table names are unqualified to match existing app queries
-- (app/src/server.R). If your search_path does not include the
-- `phenoflight` schema, prefix table names with `phenoflight.`.
-- ============================================================================

SET search_path TO phenoflight, public;

-- ============================================================================
-- 1) ANNUAL SITE-YEAR PEAK GREENNESS DATES (Start-of-Flight / End-of-Season)
--    One row per site, year, and EVI data source (MODIS or HLS)
-- ============================================================================
SELECT
    si.domain_site,
    'MODIS'            AS data_source,
    ae.survey_year::text AS survey_year,  -- cast: annual_evi.survey_year is varchar, annual_hls_evi's is integer
    ae.evi_start        AS sof_date,   -- Start of peak greenness (Start-of-Flight window)
    ae.evi_end          AS eos_date,   -- End of peak greenness (End-of-Season)
    ae.str_doy          AS start_doy,  -- SOF day-of-year
    ae.end_doy          AS end_doy,    -- EOS day-of-year
    ae.date_source      AS pg_date_source -- PELT | PELT_CURATED | DB_ONLY_CURATED | LEGACY_MANUAL; NULL = no date
FROM annual_evi ae
JOIN site_info si ON si.site_id = ae.site_id

UNION ALL

SELECT
    si.domain_site,
    'HLS'              AS data_source,
    ahe.survey_year::text AS survey_year,
    ahe.evi_start        AS sof_date,
    ahe.evi_end          AS eos_date,
    ahe.str_day          AS start_doy,
    ahe.end_day          AS end_doy,
    ahe.date_source      AS pg_date_source
FROM annual_hls_evi ahe
JOIN site_info si ON si.domain_site = ahe.site_id

ORDER BY domain_site, survey_year, data_source;


-- ============================================================================
-- 2) LONG-TERM MEAN PEAK GREENNESS DATES
--    One row per site and EVI data source (MODIS or HLS)
-- ============================================================================
SELECT
    si.domain_site,
    'MODIS'            AS data_source,
    me.mean_evi_start,
    me.mean_evi_end,
    me.mean_evi_mid,     -- midpoint DOY of peak greenness window
    me.mean_evi_width,   -- duration (days) of peak greenness window
    me.stdev,
    me.date_source       AS pg_date_source -- PELT | LEGACY_MANUAL; NULL for GUAN and LAJA (not reloaded)
FROM mean_evi me
JOIN site_info si ON si.site_id = me.site_id

UNION ALL

SELECT
    si.domain_site,
    'HLS'              AS data_source,
    mhe.mean_evi_start,
    mhe.mean_evi_end,
    (EXTRACT(DOY FROM mhe.mean_evi_start::date)
        + EXTRACT(DOY FROM mhe.mean_evi_end::date)) / 2.0   AS mean_evi_mid,
    EXTRACT(DOY FROM mhe.mean_evi_end::date)
        - EXTRACT(DOY FROM mhe.mean_evi_start::date)         AS mean_evi_width,
    mhe.stdev,
    mhe.date_source      AS pg_date_source
FROM mean_hls_evi mhe
JOIN site_info si ON si.domain_site = mhe.site_id

ORDER BY domain_site, data_source;


-- ============================================================================
-- 3) ACTUAL AOP FLIGHT DATES (start and end), all sites and years
-- ============================================================================
SELECT
    si.domain_site,
    s.survey_year,
    s.survey_start,
    s.survey_end,
    s.survey_mid,
    s.survey_width
FROM surveys s
JOIN site_info si ON si.site_id = s.site_id
ORDER BY si.domain_site, s.survey_year;
