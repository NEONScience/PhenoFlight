-- ============================================================================
-- PhenoFlight v4E display fix: HLS mean windows (SJER, JORN, MOAB, STER) + SJER annual windows
-- ============================================================================
-- Run on NONPROD first, with the admin login, in ONE editor tab (one session).
-- Values are the rows of mean_hls_evi_v4E.csv / annual_hls_evi_v4E.csv written by
-- 03_build_v4E_import_csvs.py on 2026-10-29 from db_only_curated_means.csv and
-- db_only_curated_site_years.csv. All rows are tagged DB_ONLY_CURATED (display only).
--
-- Touches ONLY: mean_hls_evi (4 rows) and annual_hls_evi (SJER, 10 rows). MODIS tables are untouched.
-- Order: section A (backup + read-only checks, run as a script with Alt+X), read the results,
--        section B (opens a transaction and leaves it open), read B's results, then run ONE
--        line from section C (COMMIT or ROLLBACK). Section D is the rollback after a commit.
-- ============================================================================

-- ---------------------------------------------------------------- A. backup and read-only checks
CREATE TABLE phenoflight.mean_hls_evi_bak_20261029   AS SELECT * FROM phenoflight.mean_hls_evi;
CREATE TABLE phenoflight.annual_hls_evi_bak_20261029 AS SELECT * FROM phenoflight.annual_hls_evi;

-- A1. Backups equal the live tables in both directions. EXPECTED: 0 and 0 on every line,
-- row counts 44 (mean_hls_evi) and 438 (annual_hls_evi).
SELECT 'mean_hls_evi' AS tbl,
       (SELECT COUNT(*) FROM phenoflight.mean_hls_evi_bak_20261029) AS bak_rows,
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.mean_hls_evi EXCEPT SELECT * FROM phenoflight.mean_hls_evi_bak_20261029) a) AS live_not_in_bak,
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.mean_hls_evi_bak_20261029 EXCEPT SELECT * FROM phenoflight.mean_hls_evi) b) AS bak_not_in_live
UNION ALL
SELECT 'annual_hls_evi',
       (SELECT COUNT(*) FROM phenoflight.annual_hls_evi_bak_20261029),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.annual_hls_evi EXCEPT SELECT * FROM phenoflight.annual_hls_evi_bak_20261029) a),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.annual_hls_evi_bak_20261029 EXCEPT SELECT * FROM phenoflight.annual_hls_evi) b);

-- A2. Current state of the four mean rows. EXPECTED:
--   D14 JORN 2025-08-14 / 2025-09-14 PELT; D13 MOAB 2025-08-01 / 2025-08-29 PELT;
--   D17 SJER 2026-03-12 / 2026-04-15 stdev 28.2 num_years 10 LEGACY_MANUAL; D10 STER 2025-07-23 / 2025-08-15 PELT.
SELECT site_id, veg_type, mean_evi_start, mean_evi_end, stdev, num_years, date_source
FROM phenoflight.mean_hls_evi WHERE site_id IN ('D14 JORN', 'D13 MOAB', 'D17 SJER', 'D10 STER') ORDER BY site_id;

-- A3. SJER annual rows. EXPECTED: 10 rows (2016-2025), all LEGACY_MANUAL; 2016 has no dates.
SELECT survey_year, evi_start, evi_end, str_day, end_day, date_source
FROM phenoflight.annual_hls_evi WHERE site_id = 'D17 SJER' ORDER BY survey_year;

-- ---------------------------------------------------------------- B. update (transaction left OPEN)
BEGIN;

UPDATE phenoflight.mean_hls_evi t
SET mean_evi_start = v.s::date, mean_evi_end = v.e::date,
    stdev = COALESCE(v.sd::float4, t.stdev), num_years = COALESCE(v.n::int, t.num_years),
    date_source = 'DB_ONLY_CURATED'
FROM (VALUES
    ('D14 JORN', '2025-08-21', '2025-09-28', NULL, NULL),
    ('D13 MOAB', '2025-07-30', '2025-09-06', NULL, NULL),
    ('D17 SJER', '2025-03-10', '2025-04-13', '24.4', '10'),
    ('D10 STER', '2025-07-24', '2025-08-16', NULL, NULL)
) AS v(site_id, s, e, sd, n)
WHERE t.site_id = v.site_id;                                   -- EXPECTED: 4 rows updated

UPDATE phenoflight.annual_hls_evi t
SET evi_start = v.s::date, evi_end = v.e::date, str_day = v.sd::int, end_day = v.ed::int,
    date_source = 'DB_ONLY_CURATED'
FROM (VALUES
    (2016, '2016-02-07', '2016-04-03',  38,  94),
    (2017, '2017-02-24', '2017-04-01',  55,  91),
    (2018, '2018-03-27', '2018-04-22',  86, 112),
    (2019, '2019-03-12', '2019-04-11',  71, 101),
    (2020, '2020-03-23', '2020-04-16',  83, 107),
    (2021, '2021-03-03', '2021-04-03',  62,  93),
    (2022, '2022-01-07', '2022-04-13',   7, 103),
    (2023, '2023-03-19', '2023-04-21',  78, 111),
    (2024, '2024-03-19', '2024-04-26',  79, 117),
    (2025, '2025-03-11', '2025-04-12',  70, 102)
) AS v(yr, s, e, sd, ed)
WHERE t.site_id = 'D17 SJER' AND t.survey_year = v.yr;         -- EXPECTED: 10 rows updated

-- B1. The four mean rows. EXPECTED:
--   D14 JORN 2025-08-21 / 2025-09-28 stdev 24.9 num_years 7; D13 MOAB 2025-07-30 / 2025-09-06 stdev 21.8 num_years 7;
--   D17 SJER 2025-03-10 / 2025-04-13 stdev 24.4 num_years 10; D10 STER 2025-07-24 / 2025-08-16 stdev 4.4 num_years 10;
--   all DB_ONLY_CURATED.
SELECT site_id, veg_type, mean_evi_start, mean_evi_end, stdev, num_years, date_source
FROM phenoflight.mean_hls_evi WHERE site_id IN ('D14 JORN', 'D13 MOAB', 'D17 SJER', 'D10 STER') ORDER BY site_id;

-- B2. date_source mix. EXPECTED: mean_hls_evi PELT 40 / DB_ONLY_CURATED 4 (44 rows);
-- annual_hls_evi PELT 393 / PELT_CURATED 28 / DB_ONLY_CURATED 17 (438 rows), no LEGACY_MANUAL.
SELECT 'mean_hls_evi' AS tbl, COALESCE(date_source, '(null)') AS date_source, COUNT(*) FROM phenoflight.mean_hls_evi GROUP BY 2
UNION ALL
SELECT 'annual_hls_evi', COALESCE(date_source, '(null)'), COUNT(*) FROM phenoflight.annual_hls_evi GROUP BY 2
ORDER BY 1, 2;

-- B3. Only these rows changed. EXPECTED: 14 rows (4 mean + 10 SJER annual), no other site.
SELECT 'mean_hls_evi' AS tbl, site_id, NULL::int AS survey_year FROM (
    SELECT * FROM phenoflight.mean_hls_evi EXCEPT SELECT * FROM phenoflight.mean_hls_evi_bak_20261029) a
UNION ALL
SELECT 'annual_hls_evi', site_id, survey_year FROM (
    SELECT * FROM phenoflight.annual_hls_evi EXCEPT SELECT * FROM phenoflight.annual_hls_evi_bak_20261029) b
ORDER BY 1, 2, 3;

-- ---------------------------------------------------------------- C. finish (run ONE line)
-- COMMIT;
-- ROLLBACK;

-- Optional, after COMMIT: record the new allowed values in the column comments.
-- COMMENT ON COLUMN phenoflight.mean_evi.date_source     IS 'PELT | DB_ONLY_CURATED | LEGACY_MANUAL';
-- COMMENT ON COLUMN phenoflight.mean_hls_evi.date_source IS 'PELT | DB_ONLY_CURATED | LEGACY_MANUAL';

-- ---------------------------------------------------------------- D. rollback AFTER a commit
-- Restores the 14 rows from the 2026-10-29 backups. Run in one tab; check the counts, then COMMIT.
-- BEGIN;
-- UPDATE phenoflight.mean_hls_evi t
-- SET mean_evi_start = b.mean_evi_start, mean_evi_end = b.mean_evi_end, stdev = b.stdev,
--     num_years = b.num_years, date_source = b.date_source
-- FROM phenoflight.mean_hls_evi_bak_20261029 b
-- WHERE t.site_id = b.site_id AND t.site_id IN ('D14 JORN', 'D13 MOAB', 'D17 SJER', 'D10 STER');   -- 4 rows
-- UPDATE phenoflight.annual_hls_evi t
-- SET evi_start = b.evi_start, evi_end = b.evi_end, str_day = b.str_day, end_day = b.end_day,
--     date_source = b.date_source
-- FROM phenoflight.annual_hls_evi_bak_20261029 b
-- WHERE t.site_id = b.site_id AND t.survey_year = b.survey_year AND t.site_id = 'D17 SJER';          -- 10 rows
-- (then re-run B3: EXPECTED 0 rows)  COMMIT;
