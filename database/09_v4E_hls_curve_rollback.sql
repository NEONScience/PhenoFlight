-- ============================================================================
-- PhenoFlight v4E curve load: ROLLBACK for phenoflight.hls_evi_slopderiv_long
-- ============================================================================
-- Restores the table from phenoflight.hls_evi_slopderiv_long_bak_20261028 (the copy taken before
-- the v4E curve load). Run on the same database the load was run on, as ONE script (Alt+X).
-- ============================================================================
BEGIN;

DELETE FROM phenoflight.hls_evi_slopderiv_long;

INSERT INTO phenoflight.hls_evi_slopderiv_long (site, site_id, veg_type, veg_desc, year, doy, evi_value, mean)
SELECT site, site_id, veg_type, veg_desc, year, doy, evi_value, mean
FROM phenoflight.hls_evi_slopderiv_long_bak_20261028;

-- EXPECTED: 19742 rows, 44 sites, and both differences 0.
SELECT COUNT(*) AS n_rows, COUNT(DISTINCT site) AS n_sites FROM phenoflight.hls_evi_slopderiv_long;
SELECT COUNT(*) AS only_in_live FROM (
  SELECT site, site_id, veg_type, veg_desc, year, doy, evi_value, mean FROM phenoflight.hls_evi_slopderiv_long
  EXCEPT
  SELECT site, site_id, veg_type, veg_desc, year, doy, evi_value, mean FROM phenoflight.hls_evi_slopderiv_long_bak_20261028) x;
SELECT COUNT(*) AS only_in_bak FROM (
  SELECT site, site_id, veg_type, veg_desc, year, doy, evi_value, mean FROM phenoflight.hls_evi_slopderiv_long_bak_20261028
  EXCEPT
  SELECT site, site_id, veg_type, veg_desc, year, doy, evi_value, mean FROM phenoflight.hls_evi_slopderiv_long) y;

-- If all three match:   COMMIT;
-- Otherwise:            ROLLBACK;
