-- ============================================================================
-- PhenoFlight v4E display fix: vegetation labels follow the HLS / MODIS analyses
-- ============================================================================
-- Run on NONPROD first, with the admin login, in ONE editor tab (one session).
-- Run each statement ALONE (select it, Ctrl+Enter), not a partial selection with Alt+X.
--
-- Target labels (both pipelines were processed with these; the app's "Veg ID" / "Veg Type" table
-- columns come from phenocam, so it must carry them too):
--   JORN GR Grassland | MOAB GR Grassland | NIWO SH Shrub | CLBJ DB Deciduous Broadleaf
-- Touches ONLY veg_type / veg_desc, and only rows that differ (counts as of the 2026-10-29 scoping):
--   phenocam                 NIWO (TN -> SH), CLBJ (GR -> DB)                   -> 2 rows
--   mean_hls_evi             D14 JORN, D13 MOAB, D13 NIWO (CLBJ already DB)    -> 3 rows
--   hls_evi_slopderiv_long   D14 JORN (459), D13 MOAB (430), D13 NIWO (432)    -> 1,321 rows
--   modis_evi_slopderiv_long D13 MOAB (SH -> GR), D11 CLBJ (GR -> DB)          -> 1,012 per site
--   modis_evi_slopderiv      D13 NIWO (TN -> SH); CLBJ only if it is not DB     -> 46 per site (the app does not read it)
-- Not touched: windows, curve values, DSNY (all tables already agree). v4E thresholds follow the label
-- (GR, SH, TN 90 / 90; DB 90 / 80); the pipelines already used these labels, so no window should move.
-- Order: section A (backup + read-only checks), section B (opens a transaction, left OPEN),
--        section C (run ONE line: COMMIT or ROLLBACK). Section D is the rollback after a commit.
-- ============================================================================

-- ---------------------------------------------------------------- A. backup and read-only checks
CREATE TABLE phenoflight.phenocam_bak_20261029_lbl                 AS SELECT * FROM phenoflight.phenocam;
CREATE TABLE phenoflight.mean_hls_evi_bak_20261029_lbl             AS SELECT * FROM phenoflight.mean_hls_evi;
CREATE TABLE phenoflight.hls_evi_slopderiv_long_bak_20261029_lbl   AS SELECT * FROM phenoflight.hls_evi_slopderiv_long;
CREATE TABLE phenoflight.modis_evi_slopderiv_long_bak_20261029_lbl AS SELECT * FROM phenoflight.modis_evi_slopderiv_long;
CREATE TABLE phenoflight.modis_evi_slopderiv_bak_20261029_lbl      AS SELECT * FROM phenoflight.modis_evi_slopderiv;

-- A1. Backups equal the live tables in both directions. EXPECTED: 0 and 0 on every line;
-- mean_hls_evi 44 rows, hls_evi_slopderiv_long 18,521, modis_evi_slopderiv_long 44,528, modis_evi_slopderiv 1,932
-- (phenocam: whatever the live count is).
SELECT 'phenocam' AS tbl,
       (SELECT COUNT(*) FROM phenoflight.phenocam_bak_20261029_lbl) AS bak_rows,
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.phenocam EXCEPT SELECT * FROM phenoflight.phenocam_bak_20261029_lbl) a) AS live_not_in_bak,
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.phenocam_bak_20261029_lbl EXCEPT SELECT * FROM phenoflight.phenocam) b) AS bak_not_in_live
UNION ALL
SELECT 'mean_hls_evi',
       (SELECT COUNT(*) FROM phenoflight.mean_hls_evi_bak_20261029_lbl),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.mean_hls_evi EXCEPT SELECT * FROM phenoflight.mean_hls_evi_bak_20261029_lbl) a),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.mean_hls_evi_bak_20261029_lbl EXCEPT SELECT * FROM phenoflight.mean_hls_evi) b)
UNION ALL
SELECT 'hls_evi_slopderiv_long',
       (SELECT COUNT(*) FROM phenoflight.hls_evi_slopderiv_long_bak_20261029_lbl),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.hls_evi_slopderiv_long EXCEPT SELECT * FROM phenoflight.hls_evi_slopderiv_long_bak_20261029_lbl) a),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.hls_evi_slopderiv_long_bak_20261029_lbl EXCEPT SELECT * FROM phenoflight.hls_evi_slopderiv_long) b)
UNION ALL
SELECT 'modis_evi_slopderiv_long',
       (SELECT COUNT(*) FROM phenoflight.modis_evi_slopderiv_long_bak_20261029_lbl),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.modis_evi_slopderiv_long EXCEPT SELECT * FROM phenoflight.modis_evi_slopderiv_long_bak_20261029_lbl) a),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.modis_evi_slopderiv_long_bak_20261029_lbl EXCEPT SELECT * FROM phenoflight.modis_evi_slopderiv_long) b)
UNION ALL
SELECT 'modis_evi_slopderiv',
       (SELECT COUNT(*) FROM phenoflight.modis_evi_slopderiv_bak_20261029_lbl),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.modis_evi_slopderiv EXCEPT SELECT * FROM phenoflight.modis_evi_slopderiv_bak_20261029_lbl) a),
       (SELECT COUNT(*) FROM (SELECT * FROM phenoflight.modis_evi_slopderiv_bak_20261029_lbl EXCEPT SELECT * FROM phenoflight.modis_evi_slopderiv) b);

-- A2. Current labels (DSNY is included as a no-change control: it should read the same in every table).
-- EXPECTED (from the 2026-10-29 scoping): phenocam CLBJ GR, JORN GR, MOAB GR, NIWO TN;
--   mean_hls_evi and hls_evi_slopderiv_long CLBJ DB, JORN SH, MOAB SH, NIWO TN;
--   modis_evi_slopderiv_long D11 CLBJ GR, D13 MOAB SH, D13 NIWO SH, D14 JORN GR;
--   modis_evi_slopderiv: MOAB GR, NIWO TN, JORN GR, CLBJ not seen yet (this shows it).
SELECT 'phenocam' AS tbl, site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.phenocam WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'mean_hls_evi', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.mean_hls_evi WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'hls_evi_slopderiv_long', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.hls_evi_slopderiv_long WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'modis_evi_slopderiv_long', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.modis_evi_slopderiv_long WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'modis_evi_slopderiv', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.modis_evi_slopderiv WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
ORDER BY 1, 2;

-- ---------------------------------------------------------------- B. update (transaction left OPEN)
BEGIN;

UPDATE phenoflight.phenocam SET veg_type = 'SH', veg_desc = 'Shrub' WHERE site_id = 'NIWO';                                   -- EXPECTED: 1 row
UPDATE phenoflight.phenocam SET veg_type = 'DB', veg_desc = 'Deciduous Broadleaf' WHERE site_id = 'CLBJ';                     -- EXPECTED: 1 row

UPDATE phenoflight.mean_hls_evi t
SET veg_type = v.vt, veg_desc = v.vd
FROM (VALUES ('D14 JORN', 'GR', 'Grassland'), ('D13 MOAB', 'GR', 'Grassland'), ('D13 NIWO', 'SH', 'Shrub')) AS v(site_id, vt, vd)
WHERE t.site_id = v.site_id;                                                                                                  -- EXPECTED: 3 rows

UPDATE phenoflight.hls_evi_slopderiv_long t
SET veg_type = v.vt, veg_desc = v.vd
FROM (VALUES ('D14 JORN', 'GR', 'Grassland'), ('D13 MOAB', 'GR', 'Grassland'), ('D13 NIWO', 'SH', 'Shrub')) AS v(site_id, vt, vd)
WHERE t.site_id = v.site_id;                                                                                                  -- EXPECTED: 1,321 rows

UPDATE phenoflight.modis_evi_slopderiv_long SET veg_type = 'GR', veg_desc = 'Grassland' WHERE site_id = 'D13 MOAB';           -- EXPECTED: 1,012 rows
UPDATE phenoflight.modis_evi_slopderiv_long SET veg_type = 'DB', veg_desc = 'Deciduous Broadleaf' WHERE site_id = 'D11 CLBJ';  -- EXPECTED: 1,012 rows (A2 shows the exact count)

UPDATE phenoflight.modis_evi_slopderiv SET veg_type = 'SH', veg_desc = 'Shrub' WHERE site_id = 'D13 NIWO';                    -- EXPECTED: 46 rows
UPDATE phenoflight.modis_evi_slopderiv SET veg_type = 'DB', veg_desc = 'Deciduous Broadleaf'
 WHERE site_id = 'D11 CLBJ' AND veg_type IS DISTINCT FROM 'DB';                                                               -- EXPECTED: 46 rows, or 0 if A2 showed CLBJ already DB

-- B1. New labels. EXPECTED: every table reads JORN GR Grassland, MOAB GR Grassland, NIWO SH Shrub,
-- CLBJ DB Deciduous Broadleaf (phenocam and the HLS tables included); DSNY unchanged from A2.
SELECT 'phenocam' AS tbl, site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.phenocam WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'mean_hls_evi', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.mean_hls_evi WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'hls_evi_slopderiv_long', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.hls_evi_slopderiv_long WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'modis_evi_slopderiv_long', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.modis_evi_slopderiv_long WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
UNION ALL SELECT 'modis_evi_slopderiv', site_id, veg_type, veg_desc, COUNT(*) FROM phenoflight.modis_evi_slopderiv WHERE site_id ~ 'NIWO|JORN|MOAB|CLBJ|DSNY' GROUP BY 2,3,4
ORDER BY 1, 2;

-- B2. Rows that differ from the backups, by site. EXPECTED: phenocam CLBJ 1, NIWO 1; mean_hls_evi D13 MOAB, D13 NIWO,
-- D14 JORN 1 each; hls_evi_slopderiv_long D13 MOAB 430, D13 NIWO 432, D14 JORN 459; modis_evi_slopderiv_long
-- D11 CLBJ and D13 MOAB 1,012 each; modis_evi_slopderiv D13 NIWO 46 (plus D11 CLBJ 46 if it was not DB). No other site.
SELECT 'phenocam' AS tbl, site_id, COUNT(*) AS n_changed FROM (
    SELECT * FROM phenoflight.phenocam EXCEPT SELECT * FROM phenoflight.phenocam_bak_20261029_lbl) a GROUP BY 2
UNION ALL
SELECT 'mean_hls_evi', site_id, COUNT(*) FROM (
    SELECT * FROM phenoflight.mean_hls_evi EXCEPT SELECT * FROM phenoflight.mean_hls_evi_bak_20261029_lbl) b GROUP BY 2
UNION ALL
SELECT 'hls_evi_slopderiv_long', site_id, COUNT(*) FROM (
    SELECT * FROM phenoflight.hls_evi_slopderiv_long EXCEPT SELECT * FROM phenoflight.hls_evi_slopderiv_long_bak_20261029_lbl) c GROUP BY 2
UNION ALL
SELECT 'modis_evi_slopderiv_long', site_id, COUNT(*) FROM (
    SELECT * FROM phenoflight.modis_evi_slopderiv_long EXCEPT SELECT * FROM phenoflight.modis_evi_slopderiv_long_bak_20261029_lbl) d GROUP BY 2
UNION ALL
SELECT 'modis_evi_slopderiv', site_id, COUNT(*) FROM (
    SELECT * FROM phenoflight.modis_evi_slopderiv EXCEPT SELECT * FROM phenoflight.modis_evi_slopderiv_bak_20261029_lbl) e GROUP BY 2
ORDER BY 1, 2;

-- B3. Re-run the 2026-10-29 scoping query. EXPECTED: 0 rows apart from GUAN and LAJA (camera label only, no analysis data).
WITH p AS (SELECT site_id AS site, veg_type FROM phenoflight.phenocam),
     h AS (SELECT DISTINCT regexp_replace(site_id, '^D[0-9]{2} ', '') AS site, veg_type FROM phenoflight.hls_evi_slopderiv_long),
     m AS (SELECT DISTINCT regexp_replace(site_id, '^D[0-9]{2} ', '') AS site, veg_type FROM phenoflight.modis_evi_slopderiv_long)
SELECT COALESCE(p.site, h.site, m.site) AS site, p.veg_type AS phenocam, h.veg_type AS hls, m.veg_type AS modis
FROM p FULL JOIN h ON h.site = p.site FULL JOIN m ON m.site = COALESCE(p.site, h.site)
WHERE p.veg_type IS DISTINCT FROM h.veg_type OR h.veg_type IS DISTINCT FROM m.veg_type
ORDER BY 1;

-- ---------------------------------------------------------------- C. finish (run ONE line)
-- COMMIT;
-- ROLLBACK;

-- ---------------------------------------------------------------- D. rollback AFTER a commit
-- Run in one tab; re-run B2 afterwards (EXPECTED 0 rows), then COMMIT. Restores only the sites touched above.
-- BEGIN;
-- UPDATE phenoflight.phenocam t SET veg_type = b.veg_type, veg_desc = b.veg_desc
--   FROM phenoflight.phenocam_bak_20261029_lbl b WHERE t.site_id = b.site_id AND t.site_id IN ('NIWO', 'CLBJ');
-- UPDATE phenoflight.mean_hls_evi t SET veg_type = b.veg_type, veg_desc = b.veg_desc
--   FROM phenoflight.mean_hls_evi_bak_20261029_lbl b
--   WHERE t.site_id = b.site_id AND t.site_id IN ('D14 JORN', 'D13 MOAB', 'D13 NIWO');
-- UPDATE phenoflight.hls_evi_slopderiv_long t SET veg_type = b.veg_type, veg_desc = b.veg_desc
--   FROM (SELECT DISTINCT site_id, veg_type, veg_desc FROM phenoflight.hls_evi_slopderiv_long_bak_20261029_lbl
--         WHERE site_id IN ('D14 JORN', 'D13 MOAB', 'D13 NIWO')) b
--   WHERE t.site_id = b.site_id;
-- UPDATE phenoflight.modis_evi_slopderiv_long t SET veg_type = b.veg_type, veg_desc = b.veg_desc
--   FROM (SELECT DISTINCT site_id, veg_type, veg_desc FROM phenoflight.modis_evi_slopderiv_long_bak_20261029_lbl
--         WHERE site_id IN ('D13 MOAB', 'D11 CLBJ')) b
--   WHERE t.site_id = b.site_id;
-- UPDATE phenoflight.modis_evi_slopderiv t SET veg_type = b.veg_type, veg_desc = b.veg_desc
--   FROM (SELECT DISTINCT site_id, veg_type, veg_desc FROM phenoflight.modis_evi_slopderiv_bak_20261029_lbl
--         WHERE site_id IN ('D13 NIWO', 'D11 CLBJ')) b
--   WHERE t.site_id = b.site_id;
