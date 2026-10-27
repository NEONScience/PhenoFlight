-- ============================================================================
-- PhenoFlight v4E load, PART 2 of 3: check, replace, verify
-- ============================================================================
-- Run on NONPROD first. Requires: part 1 done, staging tables imported and checked,
-- and the backup tables phenoflight.*_bak_20261026 present.
--
-- What it does: for each of annual_evi, annual_hls_evi, mean_evi, mean_hls_evi it deletes
-- the rows of every site that is in the staging data, then inserts the staged rows.
-- Sites NOT in the staging data are left alone (e.g. GUAN and LAJA in mean_evi).
-- Each CSV site key is matched to the key already in the table it replaces
-- (so 'STEI-CHEQ' vs 'STEI/CHEQ' and 'D09 DCFS' follow the table's own spelling).
--
-- Order: run section A (read-only), read the results, then run section B (opens a
-- transaction), read section C's results, then run ONE line from section D.
-- Run each section as a script (Alt+X) in the SAME editor tab, so one session is used.
-- ============================================================================

-- ---------------------------------------------------------------- A. read-only checks
-- Key map from each staging site key to the table's existing key.
-- normalised key = upper case, domain prefix removed, '-', '/' and ' ' turned into '_'.
DROP TABLE IF EXISTS phenoflight.stg_keymap_v4e;
CREATE TABLE phenoflight.stg_keymap_v4e (tbl text, stg_key text, db_key text, n_db_matches int,
                                         PRIMARY KEY (tbl, stg_key));  -- a re-run of one INSERT now fails instead of doubling rows

INSERT INTO phenoflight.stg_keymap_v4e
SELECT 'annual_evi', s.site_id, MIN(k.site_id), COUNT(DISTINCT k.site_id)
FROM (SELECT DISTINCT site_id FROM phenoflight.stg_annual_evi_v4e) s
LEFT JOIN (SELECT DISTINCT site_id FROM phenoflight.annual_evi) k
  ON regexp_replace(regexp_replace(upper(k.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
   = regexp_replace(regexp_replace(upper(s.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
GROUP BY s.site_id;

INSERT INTO phenoflight.stg_keymap_v4e
SELECT 'annual_hls_evi', s.site_id, MIN(k.site_id), COUNT(DISTINCT k.site_id)
FROM (SELECT DISTINCT site_id FROM phenoflight.stg_annual_hls_evi_v4e) s
LEFT JOIN (SELECT DISTINCT site_id FROM phenoflight.annual_hls_evi) k
  ON regexp_replace(regexp_replace(upper(k.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
   = regexp_replace(regexp_replace(upper(s.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
GROUP BY s.site_id;

INSERT INTO phenoflight.stg_keymap_v4e
SELECT 'mean_evi', s.site_id, MIN(k.site_id), COUNT(DISTINCT k.site_id)
FROM (SELECT DISTINCT site_id FROM phenoflight.stg_mean_evi_v4e) s
LEFT JOIN (SELECT DISTINCT site_id FROM phenoflight.mean_evi) k
  ON regexp_replace(regexp_replace(upper(k.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
   = regexp_replace(regexp_replace(upper(s.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
GROUP BY s.site_id;

INSERT INTO phenoflight.stg_keymap_v4e
SELECT 'mean_hls_evi', s.site_id, MIN(k.site_id), COUNT(DISTINCT k.site_id)
FROM (SELECT DISTINCT site_id FROM phenoflight.stg_mean_hls_evi_v4e) s
LEFT JOIN (SELECT DISTINCT site_id FROM phenoflight.mean_hls_evi) k
  ON regexp_replace(regexp_replace(upper(k.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
   = regexp_replace(regexp_replace(upper(s.site_id), '^D[0-9]{2}[ _]', ''), '[-/ ]', '_', 'g')
GROUP BY s.site_id;

-- A1. Keys with no match, or more than one: EXPECTED 0 ROWS. If rows appear, send them to me
-- (a site with no existing key would be inserted under the CSV spelling).
SELECT * FROM phenoflight.stg_keymap_v4e WHERE db_key IS NULL OR n_db_matches <> 1 ORDER BY tbl, stg_key;

-- A1b. Key map rows per table. EXPECTED: annual_evi 44, annual_hls_evi 44, mean_evi 44, mean_hls_evi 44.
SELECT tbl, COUNT(*) AS n_keys FROM phenoflight.stg_keymap_v4e GROUP BY tbl ORDER BY tbl;

-- A2. Informational: keys where the table's spelling differs from the CSV's (they will follow the table).
SELECT * FROM phenoflight.stg_keymap_v4e WHERE db_key IS NOT NULL AND db_key <> stg_key ORDER BY tbl, stg_key;

-- A3. Sites already in a table that are NOT in the staging data (left untouched).
-- EXPECTED: only mean_evi GUAN and LAJA.
SELECT 'annual_evi' AS tbl, a.site_id FROM (SELECT DISTINCT site_id FROM phenoflight.annual_evi) a
 WHERE NOT EXISTS (SELECT 1 FROM phenoflight.stg_keymap_v4e m WHERE m.tbl = 'annual_evi' AND m.db_key = a.site_id)
UNION ALL
SELECT 'annual_hls_evi', a.site_id FROM (SELECT DISTINCT site_id FROM phenoflight.annual_hls_evi) a
 WHERE NOT EXISTS (SELECT 1 FROM phenoflight.stg_keymap_v4e m WHERE m.tbl = 'annual_hls_evi' AND m.db_key = a.site_id)
UNION ALL
SELECT 'mean_evi', a.site_id FROM (SELECT DISTINCT site_id FROM phenoflight.mean_evi) a
 WHERE NOT EXISTS (SELECT 1 FROM phenoflight.stg_keymap_v4e m WHERE m.tbl = 'mean_evi' AND m.db_key = a.site_id)
UNION ALL
SELECT 'mean_hls_evi', a.site_id FROM (SELECT DISTINCT site_id FROM phenoflight.mean_hls_evi) a
 WHERE NOT EXISTS (SELECT 1 FROM phenoflight.stg_keymap_v4e m WHERE m.tbl = 'mean_hls_evi' AND m.db_key = a.site_id)
ORDER BY 1, 2;

-- A4. Duplicate (site, year) in the staging data, and HLS years outside 2016-2025: EXPECTED 0 ROWS.
SELECT 'dup annual_evi' AS chk, site_id, survey_year, COUNT(*) FROM phenoflight.stg_annual_evi_v4e
 GROUP BY site_id, survey_year HAVING COUNT(*) > 1
UNION ALL
SELECT 'dup annual_hls_evi', site_id, survey_year, COUNT(*) FROM phenoflight.stg_annual_hls_evi_v4e
 GROUP BY site_id, survey_year HAVING COUNT(*) > 1
UNION ALL
SELECT 'hls year out of range', site_id, survey_year, 1 FROM phenoflight.stg_annual_hls_evi_v4e
 WHERE survey_year::int NOT BETWEEN 2016 AND 2025;

-- A5. SJER carries the legacy analyst dates, so it must be identical to the backup:
-- EXPECTED diff_rows = 0 on every line.
SELECT 'annual_evi SJER' AS chk, COUNT(*) AS diff_rows FROM (
  (SELECT survey_year, NULLIF(trim(evi_start),'')::date, NULLIF(trim(evi_end),'')::date,
          NULLIF(trim(str_doy),'')::int, NULLIF(trim(end_doy),'')::int
     FROM phenoflight.stg_annual_evi_v4e WHERE site_id = 'SJER'
   EXCEPT
   SELECT survey_year, evi_start, evi_end, str_doy, end_doy FROM phenoflight.annual_evi_bak_20261026 WHERE site_id = 'SJER')
  UNION ALL
  (SELECT survey_year, evi_start, evi_end, str_doy, end_doy FROM phenoflight.annual_evi_bak_20261026 WHERE site_id = 'SJER'
   EXCEPT
   SELECT survey_year, NULLIF(trim(evi_start),'')::date, NULLIF(trim(evi_end),'')::date,
          NULLIF(trim(str_doy),'')::int, NULLIF(trim(end_doy),'')::int
     FROM phenoflight.stg_annual_evi_v4e WHERE site_id = 'SJER')) x
UNION ALL
SELECT 'annual_hls_evi SJER', COUNT(*) FROM (
  (SELECT survey_year::int, NULLIF(trim(evi_start),'')::date, NULLIF(trim(evi_end),'')::date,
          NULLIF(trim(str_day),'')::int, NULLIF(trim(end_day),'')::int
     FROM phenoflight.stg_annual_hls_evi_v4e WHERE site_id LIKE '%SJER'
   EXCEPT
   SELECT survey_year, evi_start, evi_end, str_day, end_day FROM phenoflight.annual_hls_evi_bak_20261026 WHERE site_id LIKE '%SJER')
  UNION ALL
  (SELECT survey_year, evi_start, evi_end, str_day, end_day FROM phenoflight.annual_hls_evi_bak_20261026 WHERE site_id LIKE '%SJER'
   EXCEPT
   SELECT survey_year::int, NULLIF(trim(evi_start),'')::date, NULLIF(trim(evi_end),'')::date,
          NULLIF(trim(str_day),'')::int, NULLIF(trim(end_day),'')::int
     FROM phenoflight.stg_annual_hls_evi_v4e WHERE site_id LIKE '%SJER')) y
UNION ALL
SELECT 'mean_evi SJER', COUNT(*) FROM (
  (SELECT NULLIF(trim(mean_evi_start),'')::date, NULLIF(trim(mean_evi_end),'')::date, NULLIF(trim(stdev),'')::float4,
          NULLIF(trim(mean_evi_width),'')::int, NULLIF(trim(mean_evi_mid),'')::int, NULLIF(trim(height),'')::int
     FROM phenoflight.stg_mean_evi_v4e WHERE site_id = 'SJER'
   EXCEPT
   SELECT mean_evi_start, mean_evi_end, stdev, mean_evi_width, mean_evi_mid, height
     FROM phenoflight.mean_evi_bak_20261026 WHERE site_id = 'SJER')
  UNION ALL
  (SELECT mean_evi_start, mean_evi_end, stdev, mean_evi_width, mean_evi_mid, height
     FROM phenoflight.mean_evi_bak_20261026 WHERE site_id = 'SJER'
   EXCEPT
   SELECT NULLIF(trim(mean_evi_start),'')::date, NULLIF(trim(mean_evi_end),'')::date, NULLIF(trim(stdev),'')::float4,
          NULLIF(trim(mean_evi_width),'')::int, NULLIF(trim(mean_evi_mid),'')::int, NULLIF(trim(height),'')::int
     FROM phenoflight.stg_mean_evi_v4e WHERE site_id = 'SJER')) z
UNION ALL
SELECT 'mean_hls_evi SJER', COUNT(*) FROM (
  (SELECT NULLIF(trim(mean_evi_start),'')::date, NULLIF(trim(mean_evi_end),'')::date,
          NULLIF(trim(stdev),'')::float8, NULLIF(trim(num_years),'')::int
     FROM phenoflight.stg_mean_hls_evi_v4e WHERE site_id LIKE '%SJER'
   EXCEPT
   SELECT mean_evi_start, mean_evi_end, stdev, num_years FROM phenoflight.mean_hls_evi_bak_20261026 WHERE site_id LIKE '%SJER')
  UNION ALL
  (SELECT mean_evi_start, mean_evi_end, stdev, num_years FROM phenoflight.mean_hls_evi_bak_20261026 WHERE site_id LIKE '%SJER'
   EXCEPT
   SELECT NULLIF(trim(mean_evi_start),'')::date, NULLIF(trim(mean_evi_end),'')::date,
          NULLIF(trim(stdev),'')::float8, NULLIF(trim(num_years),'')::int
     FROM phenoflight.stg_mean_hls_evi_v4e WHERE site_id LIKE '%SJER')) w;

-- STOP HERE unless A1 and A4 returned no rows and A5 shows 0 everywhere.

-- ---------------------------------------------------------------- B. replace (opens a transaction)
BEGIN;

DELETE FROM phenoflight.annual_evi
 WHERE site_id IN (SELECT db_key FROM phenoflight.stg_keymap_v4e WHERE tbl = 'annual_evi');
INSERT INTO phenoflight.annual_evi (site_id, survey_year, evi_start, evi_end, str_doy, end_doy, date_source)
SELECT COALESCE(m.db_key, s.site_id), s.survey_year,
       NULLIF(trim(s.evi_start),'')::date, NULLIF(trim(s.evi_end),'')::date,
       NULLIF(trim(s.str_doy),'')::int, NULLIF(trim(s.end_doy),'')::int,
       NULLIF(trim(s.date_source),'')
FROM phenoflight.stg_annual_evi_v4e s
LEFT JOIN phenoflight.stg_keymap_v4e m ON m.tbl = 'annual_evi' AND m.stg_key = s.site_id;

DELETE FROM phenoflight.annual_hls_evi
 WHERE site_id IN (SELECT db_key FROM phenoflight.stg_keymap_v4e WHERE tbl = 'annual_hls_evi');
INSERT INTO phenoflight.annual_hls_evi (site_id, survey_year, evi_start, evi_end, str_day, end_day, date_source)
SELECT COALESCE(m.db_key, s.site_id), s.survey_year::int,
       NULLIF(trim(s.evi_start),'')::date, NULLIF(trim(s.evi_end),'')::date,
       NULLIF(trim(s.str_day),'')::int, NULLIF(trim(s.end_day),'')::int,
       NULLIF(trim(s.date_source),'')
FROM phenoflight.stg_annual_hls_evi_v4e s
LEFT JOIN phenoflight.stg_keymap_v4e m ON m.tbl = 'annual_hls_evi' AND m.stg_key = s.site_id;

DELETE FROM phenoflight.mean_evi
 WHERE site_id IN (SELECT db_key FROM phenoflight.stg_keymap_v4e WHERE tbl = 'mean_evi');
INSERT INTO phenoflight.mean_evi
       (site_id, roi, mean_evi_start, mean_evi_end, stdev, avgdev, mean_evi_width, mean_evi_mid, height, date_source)
SELECT COALESCE(m.db_key, s.site_id), NULL,
       NULLIF(trim(s.mean_evi_start),'')::date, NULLIF(trim(s.mean_evi_end),'')::date,
       NULLIF(trim(s.stdev),'')::float4, NULL,
       NULLIF(trim(s.mean_evi_width),'')::int, NULLIF(trim(s.mean_evi_mid),'')::int,
       NULLIF(trim(s.height),'')::int, NULLIF(trim(s.date_source),'')
FROM phenoflight.stg_mean_evi_v4e s
LEFT JOIN phenoflight.stg_keymap_v4e m ON m.tbl = 'mean_evi' AND m.stg_key = s.site_id;

DELETE FROM phenoflight.mean_hls_evi
 WHERE site_id IN (SELECT db_key FROM phenoflight.stg_keymap_v4e WHERE tbl = 'mean_hls_evi');
INSERT INTO phenoflight.mean_hls_evi
       (site_id, veg_type, veg_desc, mean_evi_start, mean_evi_end, stdev, num_years, date_source)
SELECT COALESCE(m.db_key, s.site_id), NULLIF(trim(s.veg_type),''), NULLIF(trim(s.veg_desc),''),
       NULLIF(trim(s.mean_evi_start),'')::date, NULLIF(trim(s.mean_evi_end),'')::date,
       NULLIF(trim(s.stdev),'')::float8, NULLIF(trim(s.num_years),'')::int,
       NULLIF(trim(s.date_source),'')
FROM phenoflight.stg_mean_hls_evi_v4e s
LEFT JOIN phenoflight.stg_keymap_v4e m ON m.tbl = 'mean_hls_evi' AND m.stg_key = s.site_id;

-- ---------------------------------------------------------------- C. checks inside the open transaction
-- C1. Row counts. Expected: annual_evi 911, annual_hls_evi 438, mean_evi 46 (44 + GUAN + LAJA), mean_hls_evi 44.
SELECT 'annual_evi' AS tbl, COUNT(*) AS n_rows, COUNT(DISTINCT site_id) AS n_sites FROM phenoflight.annual_evi
UNION ALL SELECT 'annual_hls_evi', COUNT(*), COUNT(DISTINCT site_id) FROM phenoflight.annual_hls_evi
UNION ALL SELECT 'mean_evi', COUNT(*), COUNT(DISTINCT site_id) FROM phenoflight.mean_evi
UNION ALL SELECT 'mean_hls_evi', COUNT(*), COUNT(DISTINCT site_id) FROM phenoflight.mean_hls_evi;

-- C2. date_source mix. Expected annual_evi: PELT 862, PELT_CURATED 2, LEGACY_MANUAL 10, NULL 37;
-- annual_hls_evi: PELT 393, PELT_CURATED 28, LEGACY_MANUAL 10, NULL 7.
-- mean_evi: PELT 43, LEGACY_MANUAL 1, NULL 2 (GUAN, LAJA); mean_hls_evi: PELT 43, LEGACY_MANUAL 1.
SELECT 'annual_evi' AS tbl, COALESCE(date_source, '(null)') AS date_source, COUNT(*) FROM phenoflight.annual_evi GROUP BY 2
UNION ALL SELECT 'annual_hls_evi', COALESCE(date_source, '(null)'), COUNT(*) FROM phenoflight.annual_hls_evi GROUP BY 2
UNION ALL SELECT 'mean_evi', COALESCE(date_source, '(null)'), COUNT(*) FROM phenoflight.mean_evi GROUP BY 2
UNION ALL SELECT 'mean_hls_evi', COALESCE(date_source, '(null)'), COUNT(*) FROM phenoflight.mean_hls_evi GROUP BY 2
ORDER BY 1, 2;

-- C3. What the app can show: site-years that have a survey record, before (backup) and after.
-- Expected: live_rows = before_rows for both sensors (the blank rows keep the footprint).
SELECT 'MODIS' AS sensor,
  (SELECT COUNT(*) FROM phenoflight.surveys s JOIN phenoflight.annual_evi a
     ON a.site_id = s.site_id AND a.survey_year = s.survey_year) AS live_rows,
  (SELECT COUNT(*) FROM phenoflight.surveys s JOIN phenoflight.annual_evi_bak_20261026 a
     ON a.site_id = s.site_id AND a.survey_year = s.survey_year) AS before_rows
UNION ALL
SELECT 'HLS',
  (SELECT COUNT(*) FROM phenoflight.surveys s
     JOIN phenoflight.site_info si ON si.site_id = s.site_id
     JOIN phenoflight.annual_hls_evi a ON a.site_id = si.domain_site AND a.survey_year::text = s.survey_year),
  (SELECT COUNT(*) FROM phenoflight.surveys s
     JOIN phenoflight.site_info si ON si.site_id = s.site_id
     JOIN phenoflight.annual_hls_evi_bak_20261026 a ON a.site_id = si.domain_site AND a.survey_year::text = s.survey_year);

-- C4. Flown site-years (they have a survey record) that now show a blank date in the app.
-- This is the real cost of leaving them blank; a short list means little curation is needed.
SELECT 'MODIS' AS sensor, s.site_id, s.survey_year
FROM phenoflight.surveys s JOIN phenoflight.annual_evi a ON a.site_id = s.site_id AND a.survey_year = s.survey_year
WHERE a.evi_start IS NULL
UNION ALL
SELECT 'HLS', s.site_id, s.survey_year
FROM phenoflight.surveys s
JOIN phenoflight.site_info si ON si.site_id = s.site_id
JOIN phenoflight.annual_hls_evi a ON a.site_id = si.domain_site AND a.survey_year::text = s.survey_year
WHERE a.evi_start IS NULL
ORDER BY 1, 2, 3;

-- ---------------------------------------------------------------- D. finish (run ONE line)
-- If C1-C3 match the expectations:   COMMIT;
-- If anything is wrong:              ROLLBACK;     (nothing is changed)
-- Then test the app on nonprod. To undo after a COMMIT, run 06_v4E_rollback.sql.

-- ---------------------------------------------------------------- E. cleanup (after the app test passes)
-- DROP TABLE phenoflight.stg_annual_evi_v4e, phenoflight.stg_annual_hls_evi_v4e,
--            phenoflight.stg_mean_evi_v4e, phenoflight.stg_mean_hls_evi_v4e, phenoflight.stg_keymap_v4e;
-- Keep the *_bak_20261026 tables until prod is loaded and validated.
