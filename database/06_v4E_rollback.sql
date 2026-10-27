-- ============================================================================
-- PhenoFlight v4E load, PART 3 of 3: ROLLBACK to the 2026-10-26 backup
-- ============================================================================
-- Use only if the v4E load (05_v4E_replace.sql) was committed and has to be undone.
-- Restores the four tables to the contents of phenoflight.*_bak_20261026 (taken before
-- the load). The date_source column stays in place (nullable, not used by the app);
-- restored rows get NULL there.
-- Run as one script (Alt+X); check the counts; then COMMIT or ROLLBACK.
-- ============================================================================

BEGIN;

DELETE FROM phenoflight.annual_evi;
INSERT INTO phenoflight.annual_evi (site_id, survey_year, evi_start, evi_end, str_doy, end_doy)
SELECT site_id, survey_year, evi_start, evi_end, str_doy, end_doy FROM phenoflight.annual_evi_bak_20261026;

DELETE FROM phenoflight.mean_evi;
INSERT INTO phenoflight.mean_evi
       (site_id, roi, mean_evi_start, mean_evi_end, stdev, avgdev, mean_evi_width, mean_evi_mid, height)
SELECT site_id, roi, mean_evi_start, mean_evi_end, stdev, avgdev, mean_evi_width, mean_evi_mid, height
FROM phenoflight.mean_evi_bak_20261026;

DELETE FROM phenoflight.annual_hls_evi;
INSERT INTO phenoflight.annual_hls_evi (id, site_id, survey_year, evi_start, evi_end, str_day, end_day)
SELECT id, site_id, survey_year, evi_start, evi_end, str_day, end_day FROM phenoflight.annual_hls_evi_bak_20261026;

DELETE FROM phenoflight.mean_hls_evi;
INSERT INTO phenoflight.mean_hls_evi (id, site_id, veg_type, veg_desc, mean_evi_start, mean_evi_end, stdev, num_years)
SELECT id, site_id, veg_type, veg_desc, mean_evi_start, mean_evi_end, stdev, num_years
FROM phenoflight.mean_hls_evi_bak_20261026;

-- Counts must equal the backup tables, and every diff must be 0.
SELECT 'annual_evi' AS tbl,
       (SELECT COUNT(*) FROM phenoflight.annual_evi) AS live,
       (SELECT COUNT(*) FROM phenoflight.annual_evi_bak_20261026) AS bak,
       (SELECT COUNT(*) FROM (SELECT site_id, survey_year, evi_start, evi_end, str_doy, end_doy FROM phenoflight.annual_evi
                              EXCEPT SELECT * FROM phenoflight.annual_evi_bak_20261026) x) AS diff
UNION ALL
SELECT 'mean_evi',
       (SELECT COUNT(*) FROM phenoflight.mean_evi),
       (SELECT COUNT(*) FROM phenoflight.mean_evi_bak_20261026),
       (SELECT COUNT(*) FROM (SELECT site_id, roi, mean_evi_start, mean_evi_end, stdev, avgdev, mean_evi_width, mean_evi_mid, height
                              FROM phenoflight.mean_evi EXCEPT SELECT * FROM phenoflight.mean_evi_bak_20261026) x)
UNION ALL
SELECT 'annual_hls_evi',
       (SELECT COUNT(*) FROM phenoflight.annual_hls_evi),
       (SELECT COUNT(*) FROM phenoflight.annual_hls_evi_bak_20261026),
       (SELECT COUNT(*) FROM (SELECT id, site_id, survey_year, evi_start, evi_end, str_day, end_day FROM phenoflight.annual_hls_evi
                              EXCEPT SELECT * FROM phenoflight.annual_hls_evi_bak_20261026) x)
UNION ALL
SELECT 'mean_hls_evi',
       (SELECT COUNT(*) FROM phenoflight.mean_hls_evi),
       (SELECT COUNT(*) FROM phenoflight.mean_hls_evi_bak_20261026),
       (SELECT COUNT(*) FROM (SELECT id, site_id, veg_type, veg_desc, mean_evi_start, mean_evi_end, stdev, num_years
                              FROM phenoflight.mean_hls_evi EXCEPT SELECT * FROM phenoflight.mean_hls_evi_bak_20261026) x);

-- Then run ONE line:   COMMIT;    or    ROLLBACK;
