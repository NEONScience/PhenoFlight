-- ============================================================================
-- PhenoFlight v4E curve load: replace phenoflight.hls_evi_slopderiv_long
-- ============================================================================
-- Why: the app draws the HLS mean curve from this table (AVG of evi_value over years). It still
-- holds a pre-v4E version, so the mean-window edges do not sit on the 90% / 80% points of the
-- plotted curve. This replaces the rows of every site in the v4E curve CSV.
--
-- Run on NONPROD first, admin login. Requires:
--   * phenoflight.hls_evi_slopderiv_long_bak_20261028 present and verified equal to the live table
--   * python 07_build_v4E_hls_curve_csv.py run (2026-10-28: 18521 rows, 44 sites)
-- Run each section as a script (Alt+X) in the SAME editor tab. Undo after a COMMIT with
-- 09_v4E_hls_curve_rollback.sql.
-- ============================================================================

-- ---------------------------------------------------------------- A. staging table (all text)
DROP TABLE IF EXISTS phenoflight.stg_hls_curve_v4e;
CREATE TABLE phenoflight.stg_hls_curve_v4e (
    site text, site_id text, veg_type text, veg_desc text, year text, doy text, evi_value text, mean text);

-- IMPORT (DBeaver): right-click phenoflight.stg_hls_curve_v4e -> Import Data -> CSV ->
--   C:\Users\jmusinsky\Documents\Flight Operations\Flight Season Planning\Phenology\PhenoFlight_v4E_Import\hls_evi_slopderiv_long_v4E.csv
-- Header: top, delimiter: comma, "Truncate target table(s) before load" ticked, columns mapped by name.
-- Do the import ONCE, then run section B.

-- ---------------------------------------------------------------- B. read-only checks
-- B1. Staging counts. EXPECTED: n_rows = 18521, n_sites 44, n_distinct_keys = 18521, n_blank_values 0.
SELECT COUNT(*) AS n_rows, COUNT(DISTINCT site) AS n_sites,
       COUNT(DISTINCT (site, year, doy)) AS n_distinct_keys,
       COUNT(*) FILTER (WHERE NULLIF(trim(evi_value),'') IS NULL) AS n_blank_values
FROM phenoflight.stg_hls_curve_v4e;

-- B2. Sites in staging that are not in the live table, and live sites not in staging.
-- EXPECTED: 0 ROWS (all 44 live sites are replaced, none is added).
SELECT 'staging only' AS chk, s.site FROM (SELECT DISTINCT site FROM phenoflight.stg_hls_curve_v4e) s
 WHERE NOT EXISTS (SELECT 1 FROM phenoflight.hls_evi_slopderiv_long l WHERE l.site = s.site)
UNION ALL
SELECT 'live only', l.site FROM (SELECT DISTINCT site FROM phenoflight.hls_evi_slopderiv_long) l
 WHERE NOT EXISTS (SELECT 1 FROM phenoflight.stg_hls_curve_v4e s WHERE s.site = l.site)
ORDER BY 1, 2;

-- B3. Labels that differ from the live table (site_id, veg_type, veg_desc). EXPECTED: 0 ROWS.
SELECT DISTINCT s.site, s.site_id, s.veg_type, s.veg_desc
FROM phenoflight.stg_hls_curve_v4e s
WHERE NOT EXISTS (SELECT 1 FROM phenoflight.hls_evi_slopderiv_long l
                  WHERE l.site = s.site AND l.site_id = s.site_id
                    AND l.veg_type IS NOT DISTINCT FROM s.veg_type AND l.veg_desc IS NOT DISTINCT FROM s.veg_desc);

-- B4. Years outside 2016-2025 or day of year outside 1-365. EXPECTED: 0 ROWS.
SELECT site, year, doy FROM phenoflight.stg_hls_curve_v4e
WHERE year::int NOT BETWEEN 2016 AND 2025 OR doy::int NOT BETWEEN 1 AND 365;

-- B5. Rows per site, new vs live (informational: new <= live, because unsupported days are not loaded).
SELECT s.site, s.n_new, l.n_live
FROM (SELECT site, COUNT(*) AS n_new FROM phenoflight.stg_hls_curve_v4e GROUP BY site) s
JOIN (SELECT site, COUNT(*) AS n_live FROM phenoflight.hls_evi_slopderiv_long GROUP BY site) l USING (site)
ORDER BY s.site;

-- STOP HERE unless B1 matches and B2, B3 and B4 returned no rows.

-- ---------------------------------------------------------------- C. replace (opens a transaction)
BEGIN;

DELETE FROM phenoflight.hls_evi_slopderiv_long
 WHERE site IN (SELECT DISTINCT site FROM phenoflight.stg_hls_curve_v4e);

INSERT INTO phenoflight.hls_evi_slopderiv_long (site, site_id, veg_type, veg_desc, year, doy, evi_value, mean)
SELECT site, site_id, veg_type, veg_desc, year::int, doy::int,
       NULLIF(trim(evi_value),'')::float8, NULLIF(trim(mean),'')::float8
FROM phenoflight.stg_hls_curve_v4e;

-- ---------------------------------------------------------------- D. checks inside the open transaction
-- D1. EXPECTED: n_rows = 18521, n_sites 44.
SELECT COUNT(*) AS n_rows, COUNT(DISTINCT site) AS n_sites FROM phenoflight.hls_evi_slopderiv_long;

-- D2. SERC mean curve as the app draws it (average of evi_value over years).
-- EXPECTED (v4E): 121 about 0.605, 129 about 0.660, 177 about 0.688 (the peak), 233 about 0.607.
SELECT doy, COUNT(evi_value) AS n_years, ROUND(AVG(evi_value)::numeric, 3) AS app_mean
FROM phenoflight.hls_evi_slopderiv_long
WHERE site = 'SERC' AND doy IN (121, 129, 153, 177, 233, 237)
GROUP BY doy ORDER BY doy;

-- D3. Peak of the app mean curve per site. Compare with hls_evi_slopderiv_long_v4E_report.csv
-- (mean_peak_doy, mean_peak_evi): the two should agree except where a day has only 1-2 years.
SELECT DISTINCT ON (site) site, doy AS peak_doy, ROUND(app_mean::numeric, 3) AS peak_evi
FROM (SELECT site, doy, AVG(evi_value) AS app_mean FROM phenoflight.hls_evi_slopderiv_long
      GROUP BY site, doy) t
ORDER BY site, app_mean DESC;

-- ---------------------------------------------------------------- E. finish (run ONE line)
-- If D1, D2 and D3 match:   COMMIT;
-- If anything is wrong:     ROLLBACK;     (nothing is changed)
-- Then prove the commit from a SECOND session (re-run D1) and test the app on nonprod (SERC first).

-- ---------------------------------------------------------------- F. cleanup (after the app test passes)
-- DROP TABLE phenoflight.stg_hls_curve_v4e;
-- Keep hls_evi_slopderiv_long_bak_20261028 until prod is loaded and validated.
