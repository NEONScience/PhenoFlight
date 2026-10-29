"""
Build the v4E HLS curve import CSV for phenoflight.hls_evi_slopderiv_long.

Why: the 2026-10-26 v4E load replaced the date tables (annual/mean) but not the curve table the
app draws, so the green window did not sit on the 90% / 80% points of the plotted mean curve.
This script rebuilds the curve table's content from the v4E per-site curve files.

Writes (to OUT_DIR, deliberately OUTSIDE this git repository):
  hls_evi_slopderiv_long_v4E.csv         -> staging -> phenoflight.hls_evi_slopderiv_long
  hls_evi_slopderiv_long_v4E_report.csv  -> one row per site, for checking (not for import)

Design decisions (stated so they can be overruled):
  * Per-year values come from the v4E `..._Final_SPAN_0.25_cleaned.csv` files (wide: DOY, Y2016..Y2025).
    Rows with no value (the trimmed, unsupported days) are NOT written. The old table did the same
    for BARR and TOOL; SERC, for example, loses 19 of its 460 days.
  * `mean` is the v4E multi-year mean for that day (from `..._DOY_Means.csv`, which needs >= 3 years).
    The app ignores this column for HLS (it averages evi_value), so it is for reference only.
  * site and site_id are copied from the CURRENT table (the inventory CSV), so every app join keeps working.
    veg_type and veg_desc are copied from it too, EXCEPT the sites in veg_label_overrides.py (JORN, MOAB, NIWO,
    CLBJ), which get the analysis label (author decision, 2026-10-29). The report keeps the table's old label
    (veg_db), the label written (veg_out) and the v4E file's code (veg_file).
  * WOOD and DCFS share one v4E file (WOOD_FB_GR) and get identical rows.
  * GUAN and LAJA are not in PhenoFlight and are skipped. The script stops if any table site has no file.

Reads only; changes nothing in any source folder.
Run: python 07_build_v4E_hls_curve_csv.py   (from PhenoFlight\\database)
"""
import re
import sys
from pathlib import Path

import numpy as np
import pandas as pd

from veg_label_overrides import LABEL_OVERRIDES, label_for

CURVE_DIR = Path(r"C:\Users\jmusinsky\Documents\R_Scripts\HLS\data_out")
PELT_MEAN = Path(r"C:\Users\jmusinsky\Documents\R_Scripts\HLS\pelt_out_network\pelt_transitions_mean.csv")
OUT_DIR = Path(r"C:\Users\jmusinsky\Documents\Flight Operations\Flight Season Planning\Phenology\PhenoFlight_v4E_Import")
INVENTORY = OUT_DIR / "hls_curve_inventory_current.csv"
OUT_CSV = OUT_DIR / "hls_evi_slopderiv_long_v4E.csv"
REPORT_CSV = OUT_DIR / "hls_evi_slopderiv_long_v4E_report.csv"

YEARS = list(range(2016, 2026))
NOT_IN_PHENOFLIGHT = {"GUAN", "LAJA"}
FILE_PAT = re.compile(
    r"^Mean_HLS_EVI_2016_2025_8day_composite_v4E_(?P<key>.+)_HLS_COMBINED_EVI_Final_SPAN_0\.25_cleaned\.csv$")
SPECIAL = {"STEI_CHEQ_TOS_DB": ["STEI-CHEQ"], "STEI_FB_DB": ["STEI-TREE"], "WOOD_FB_GR": ["WOOD", "DCFS"]}
PELT_KEY = {"WOOD": "WOOD_DCFS", "DCFS": "WOOD_DCFS"}


def fail(msg):
    print(f"STOP: {msg}")
    sys.exit(1)


def sites_for(key):
    return SPECIAL.get(key) or [key.split("_")[0]]


def main():
    inv = pd.read_csv(INVENTORY)
    if inv.site.duplicated().any():
        fail("duplicate site in inventory")
    inv = inv.set_index("site")
    pelt = pd.read_csv(PELT_MEAN).set_index("site_key")

    files = {}
    for p in CURVE_DIR.iterdir():
        m = FILE_PAT.match(p.name)
        if m:
            files[m.group("key")] = p
    print(f"{len(files)} v4E curve files found")

    covered, unmapped = set(), []
    out, report = [], []
    for key in sorted(files):
        sites = sites_for(key)
        if sites[0] in NOT_IN_PHENOFLIGHT:
            print(f"  skip {key} (not in PhenoFlight)")
            continue
        missing = [s for s in sites if s not in inv.index]
        if missing:
            unmapped.append((key, missing))
            continue

        wide = pd.read_csv(files[key])
        cols = ["DOY"] + [f"Y{y}" for y in YEARS]
        if list(wide.columns) != cols:
            fail(f"{files[key].name}: unexpected columns {list(wide.columns)}")
        means = pd.read_csv(str(files[key]).replace("_Final_SPAN_0.25_cleaned.csv", "_DOY_Means.csv"))
        mean_by_doy = dict(zip(means.DOY, means.MEAN_EVI))

        long = wide.melt(id_vars="DOY", var_name="yr", value_name="evi_value").dropna(subset=["evi_value"])
        long["year"] = long.yr.str[1:].astype(int)
        long["doy"] = long.DOY.astype(int)
        long["mean"] = long.doy.map(mean_by_doy)
        long["evi_value"] = long.evi_value.round(9)
        long["mean"] = long["mean"].round(9)

        n_by_doy = long.groupby("doy").evi_value.count()
        app_mean = long.groupby("doy").evi_value.mean()
        ok3 = n_by_doy[n_by_doy >= 3].index
        diff = (app_mean.loc[ok3] - pd.Series(mean_by_doy).loc[ok3]).abs()
        mean_curve = pd.Series(mean_by_doy).dropna()
        pk_doy, pk_evi = int(mean_curve.idxmax()), float(mean_curve.max())

        for s in sites:
            row = inv.loc[s]
            veg_type, veg_desc = label_for(s, row.veg_type, row.veg_desc)
            part = long[["year", "doy", "evi_value", "mean"]].copy()
            part.insert(0, "veg_desc", veg_desc)
            part.insert(0, "veg_type", veg_type)
            part.insert(0, "site_id", row.site_id)
            part.insert(0, "site", s)
            out.append(part)

            pelt_key = PELT_KEY.get(s, s.replace("-", "_"))
            has_pelt = pelt_key in pelt.index
            pk = pelt.loc[pelt_key] if has_pelt else None
            report.append(dict(
                site=s, file_key=key, n_rows=len(part), n_rows_old=int(row.n_rows),
                veg_db=row.veg_type, veg_out=veg_type, veg_file=key.split("_")[-1],
                veg_differs=veg_type != key.split("_")[-1],
                mean_peak_doy=pk_doy, mean_peak_evi=round(pk_evi, 4),
                pelt_peak_doy=int(pk.peak_doy) if has_pelt else np.nan,
                pelt_peak_evi=round(float(pk.peak_evi), 4) if has_pelt else np.nan,
                peak_matches_pelt=((pk_doy == int(pk.peak_doy)) and abs(pk_evi - float(pk.peak_evi)) < 0.005)
                if has_pelt else "no PELT row",
                days_with_1_or_2_years=int(((n_by_doy >= 1) & (n_by_doy <= 2)).sum()),
                max_abs_app_vs_v4e_mean=round(float(diff.max()), 6) if len(diff) else np.nan))
            covered.add(s)

    if unmapped:
        fail(f"files whose site is not in the inventory: {unmapped}")
    not_covered = sorted(set(inv.index) - covered)
    if not_covered:
        fail(f"table sites with no v4E file: {not_covered}")

    df = pd.concat(out, ignore_index=True)
    if df.duplicated(["site", "year", "doy"]).any():
        fail("duplicate (site, year, doy)")
    if not df.doy.between(1, 365).all() or not df.year.between(2016, 2025).all():
        fail("year or doy out of range")
    df = df.sort_values(["site_id", "year", "doy"])

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    df.to_csv(OUT_CSV, index=False, na_rep="")
    rep = pd.DataFrame(report).sort_values("site")
    rep.to_csv(REPORT_CSV, index=False)

    print(f"\nwrote {OUT_CSV.name}: {len(df)} rows, {df.site.nunique()} sites (live table today: {int(inv.n_rows.sum())} rows)")
    print(f"wrote {REPORT_CSV.name}")
    print(f"\nlabels overridden (veg_label_overrides.py): {sorted(rep[rep.veg_db != rep.veg_out].site.tolist())}")
    print(f"label written differs from the v4E file's veg code: {rep[rep.veg_differs].site.tolist()}")
    print(f"mean-curve peak differs from the PELT output: {rep[rep.peak_matches_pelt.astype(str) == 'False'].site.tolist()}")
    print(f"sites with no PELT row (not compared): {rep[rep.peak_matches_pelt.astype(str) == 'no PELT row'].site.tolist()}")
    print(f"max |app mean - v4E mean| over days with >= 3 years: {rep.max_abs_app_vs_v4e_mean.max()}")
    print(f"site-days with only 1-2 years (app mean uses them, v4E mean does not): {int(rep.days_with_1_or_2_years.sum())}")
    s = rep[rep.site == "SERC"].iloc[0]
    print(f"\nANCHOR  SERC mean-curve peak: DOY {s.mean_peak_doy}, EVI {s.mean_peak_evi}  (expected 177, 0.688)")
    print("Expected: 44 sites, no STOP line above, rows fewer than the live table, SJER the only site with no PELT row.")
    print("Expected labels: overridden = ['JORN', 'MOAB', 'NIWO'] (CLBJ is already DB in the HLS table); "
          "label written differs from the v4E file's veg code = [].")


if __name__ == "__main__":
    main()
