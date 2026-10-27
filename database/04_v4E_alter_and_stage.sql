-- ============================================================================
-- PhenoFlight v4E load, PART 1 of 3: add date_source, create staging tables
-- ============================================================================
-- Run on NONPROD first, with the admin login, AFTER the backup is verified
-- (*_bak_20261026 tables with matching counts, and the file backup).
-- Repeat the whole sequence on PROD only after the app has been tested on nonprod.
--
-- 1. Run section A (Alt+X) -- adds the date_source column and creates empty staging tables.
-- 2. Import the four CSVs into the staging tables (section B instructions).
-- 3. Run section C -- checks the staging data.
-- ============================================================================

-- ---------------------------------------------------------------- A
-- date_source: PELT | PELT_CURATED | DB_ONLY_CURATED | LEGACY_MANUAL; NULL = no date.
-- Not used by the app. Existing rows get NULL until the load fills it.
ALTER TABLE phenoflight.annual_evi     ADD COLUMN IF NOT EXISTS date_source varchar(20);
ALTER TABLE phenoflight.annual_hls_evi ADD COLUMN IF NOT EXISTS date_source varchar(20);
ALTER TABLE phenoflight.mean_evi       ADD COLUMN IF NOT EXISTS date_source varchar(20);
ALTER TABLE phenoflight.mean_hls_evi   ADD COLUMN IF NOT EXISTS date_source varchar(20);

COMMENT ON COLUMN phenoflight.annual_evi.date_source     IS 'PELT | PELT_CURATED | DB_ONLY_CURATED | LEGACY_MANUAL; NULL = no date. DB_ONLY_CURATED rows are not used in manuscript numbers.';
COMMENT ON COLUMN phenoflight.annual_hls_evi.date_source IS 'PELT | PELT_CURATED | DB_ONLY_CURATED | LEGACY_MANUAL; NULL = no date. DB_ONLY_CURATED rows are not used in manuscript numbers.';
COMMENT ON COLUMN phenoflight.mean_evi.date_source       IS 'PELT | LEGACY_MANUAL';
COMMENT ON COLUMN phenoflight.mean_hls_evi.date_source   IS 'PELT | LEGACY_MANUAL';

-- Staging tables: every column is text, so the import cannot fail on a date or number format.
-- Column order and names match the CSV headers, so DBeaver maps them by name.
DROP TABLE IF EXISTS phenoflight.stg_annual_evi_v4e;
CREATE TABLE phenoflight.stg_annual_evi_v4e (
    site_id text, survey_year text, evi_start text, evi_end text, str_doy text, end_doy text, date_source text);

DROP TABLE IF EXISTS phenoflight.stg_annual_hls_evi_v4e;
CREATE TABLE phenoflight.stg_annual_hls_evi_v4e (
    site_id text, survey_year text, evi_start text, evi_end text, str_day text, end_day text, date_source text);

DROP TABLE IF EXISTS phenoflight.stg_mean_evi_v4e;
CREATE TABLE phenoflight.stg_mean_evi_v4e (
    site_id text, mean_evi_start text, mean_evi_end text, stdev text, mean_evi_mid text,
    mean_evi_width text, height text, num_years text, date_source text);

DROP TABLE IF EXISTS phenoflight.stg_mean_hls_evi_v4e;
CREATE TABLE phenoflight.stg_mean_hls_evi_v4e (
    site_id text, veg_type text, veg_desc text, mean_evi_start text, mean_evi_end text,
    stdev text, num_years text, date_source text);

-- ---------------------------------------------------------------- B
-- IMPORT THE CSVs (DBeaver). Files are in
--   C:\Users\jmusinsky\Documents\Flight Operations\Flight Season Planning\Phenology\PhenoFlight_v4E_Import\
--
--   annual_evi_v4E.csv      -> phenoflight.stg_annual_evi_v4e
--   annual_hls_evi_v4E.csv  -> phenoflight.stg_annual_hls_evi_v4e
--   mean_evi_v4E.csv        -> phenoflight.stg_mean_evi_v4e
--   mean_hls_evi_v4E.csv    -> phenoflight.stg_mean_hls_evi_v4e
--
-- For each: Database Navigator -> phenoflight -> Tables -> right-click the staging table
-- -> Import Data -> CSV -> pick the file -> Header: top, delimiter: comma, Encoding: UTF-8,
-- target type "existing table", columns map by name -> Proceed. (Refresh the Tables node with
-- F5 if a staging table is not listed.)

-- ---------------------------------------------------------------- C
-- Staging checks. Expected results in the comment at the end of each line.
SELECT 'stg_annual_evi_v4e' AS tbl, COUNT(*) AS n_rows,
       COUNT(DISTINCT site_id) AS n_sites,
       COUNT(*) FILTER (WHERE NULLIF(trim(evi_start), '') IS NULL) AS n_blank_dates
FROM phenoflight.stg_annual_evi_v4e                                      -- 911 rows, 44 sites, 37 blank
UNION ALL
SELECT 'stg_annual_hls_evi_v4e', COUNT(*), COUNT(DISTINCT site_id),
       COUNT(*) FILTER (WHERE NULLIF(trim(evi_start), '') IS NULL)
FROM phenoflight.stg_annual_hls_evi_v4e                                  -- 438 rows, 44 sites, 8 blank
UNION ALL
SELECT 'stg_mean_evi_v4e', COUNT(*), COUNT(DISTINCT site_id),
       COUNT(*) FILTER (WHERE NULLIF(trim(mean_evi_start), '') IS NULL)
FROM phenoflight.stg_mean_evi_v4e                                        -- 44 rows, 44 sites, 0 blank
UNION ALL
SELECT 'stg_mean_hls_evi_v4e', COUNT(*), COUNT(DISTINCT site_id),
       COUNT(*) FILTER (WHERE NULLIF(trim(mean_evi_start), '') IS NULL)
FROM phenoflight.stg_mean_hls_evi_v4e;                                   -- 44 rows, 44 sites, 0 blank

-- date_source mix. Expected: annual_evi PELT 862 / blank 37 / LEGACY_MANUAL 10 / PELT_CURATED 2;
-- annual_hls_evi PELT 393 / PELT_CURATED 28 / LEGACY_MANUAL 10 / blank 7.
SELECT 'annual_evi' AS tbl, COALESCE(NULLIF(trim(date_source), ''), '(blank)') AS date_source, COUNT(*)
FROM phenoflight.stg_annual_evi_v4e GROUP BY 2
UNION ALL
SELECT 'annual_hls_evi', COALESCE(NULLIF(trim(date_source), ''), '(blank)'), COUNT(*)
FROM phenoflight.stg_annual_hls_evi_v4e GROUP BY 2
ORDER BY 1, 2;
