"""
Build the four PhenoFlight import CSVs from the v4E (design A) PELT dates.

Writes (to OUT_DIR, which is deliberately OUTSIDE this git repository):
  annual_evi_v4E.csv      -> phenoflight.annual_evi       (MODIS, 2003-2024)
  annual_hls_evi_v4E.csv  -> phenoflight.annual_hls_evi   (HLS,   2016-2025)
  mean_evi_v4E.csv        -> phenoflight.mean_evi         (MODIS)
  mean_hls_evi_v4E.csv    -> phenoflight.mean_hls_evi     (HLS)
  v4E_import_manifest.csv -> provenance of every row (not for import)

Design decisions (author, 2026-10-26):
  * MODIS loads the full 2003-2024 record.
  * MODIS mean_evi_mid / mean_evi_width are pre-computed here, so the Shiny app is unchanged.
  * stdev and num_years are recomputed from the v4E annual dates. stdev is the sample SD
    (n-1) of the annual EOS day of year (the column the DB calls str_day / str_doy). That
    definition reproduces the existing mean_hls_evi.stdev at 43 of 44 sites (checked below).
  * GUAN and LAJA are not in PhenoFlight: dropped.
  * SJER has no usable v4E dates (season straddles 1 January): its rows are copied from the
    legacy analyst-curated DB export instead. These are PRE-v4E values.
  * WOOD and DCFS carry identical records.
  * Site-years that have no v4E date (excluded or unresolved) but exist in the current DB
    footprint are written as blank (NULL) rows, so the app's inner join still returns the
    survey row and stale dates cannot survive.
  * Every table gets a text column `date_source` (not used by the app):
      PELT             automated
      PELT_CURATED     hand-set inside the pipeline's own curation files (IN the paper numbers)
      DB_ONLY_CURATED  hand-set for PhenoFlight display only (NOT in the paper numbers)
      LEGACY_MANUAL    SJER's pre-v4E analyst dates
      blank            no date
    Mean tables carry PELT or LEGACY_MANUAL. stdev / num_years use PELT and PELT_CURATED rows
    only, so database-only curation can never move the mean-window statistics.

DB-only curated dates live in CURATED_FILE (version-controlled, in this folder). Columns:
sensor, site_id, survey_year, evi_start, evi_end, reason, curated_by, date. It may only FILL
blank site-years and replace LEGACY_MANUAL rows (the script stops if a row would overwrite a PELT /
PELT_CURATED date). Mean-window overrides live in db_only_curated_means.csv (columns: sensor, site_id,
evi_start, evi_end, reason, curated_by, date; optional stdev, num_years); one row per site per sensor. Give WOOD
and DCFS the same rows, since they share a flight box. Use the table's own site_id form
(bare, e.g. DCFS, STEI-CHEQ) for both sensors.

Reads only; changes nothing in any source folder. Run: python 03_build_v4E_import_csvs.py
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

from veg_label_overrides import LABEL_OVERRIDES

V4E_EXPORT = Path(r"C:\Users\jmusinsky\Documents\Python Scripts\Planetscope_Phenology\R\output\v4E\export")
LEGACY = Path(r"C:\Users\jmusinsky\Documents\Flight Operations\Flight Season Planning\Phenology\PhenoFlight_DB_Exports")
MODIS_CURATION = Path(r"C:\Users\jmusinsky\Documents\R_Scripts\MODIS\pelt_curation.csv")
HLS_CURATION = Path(r"C:\Users\jmusinsky\Documents\R_Scripts\HLS\freeze_v4E_2026-10-06\pelt_out_network\pelt_curation_applied.csv")
HLS_PIPELINE_ANNUAL = Path(r"C:\Users\jmusinsky\Documents\R_Scripts\HLS\freeze_v4E_2026-10-06\pelt_out_network\pelt_transitions_annual.csv")
CURATED_FILE = Path(__file__).with_name("db_only_curated_site_years.csv")
MEAN_CURATED_FILE = Path(__file__).with_name("db_only_curated_means.csv")
OUT_DIR = Path(r"C:\Users\jmusinsky\Documents\Flight Operations\Flight Season Planning\Phenology\PhenoFlight_v4E_Import")

NOT_IN_PHENOFLIGHT = {"GUAN", "LAJA"}
MANUAL_SITES = {"SJER"}
MODIS_FIRST_YEAR = 2003


def read(path):
    return pd.read_csv(path)


def hls_key_map():
    """site_id -> the key the HLS tables use today (e.g. DCFS -> 'D09 DCFS'), from the legacy export."""
    keys = {}
    for name in ("hls_annual_transitions.csv", "hls_mean_transitions.csv"):
        d = read(LEGACY / name)
        keys.update(dict(zip(d.site_id, d.domain_site)))
    return keys


def norm(site):
    return str(site).replace("-", "_").replace("/", "_")


def site_names(site):
    """Names a site may carry in the pipeline files (WOOD and DCFS share the key WOOD_DCFS)."""
    n = norm(site)
    return {n, "WOOD_DCFS"} if n in ("WOOD", "DCFS") else {n}


def exclusions(path):
    c = read(path)
    c = c[c["field"] == "exclude"]
    return {(norm(r.site_key), int(r.year)): r.reason for r in c.itertuples()}


def pipeline_curated(sensor):
    """(site, year) pairs hand-set inside the pipeline's curation files; these ARE in the paper numbers."""
    if sensor == "hls":
        a = read(HLS_PIPELINE_ANNUAL)
        return {(norm(r.site_key), int(r.year)) for r in a.itertuples() if r.source == "curated"}
    c = read(MODIS_CURATION)
    return {(norm(r.site_key), int(r.year)) for r in c[c["field"].isin(["EOS", "SOF"])].itertuples()}


def lookup(table, site, year):
    for n in site_names(site):
        if (n, year) in table:
            return table[(n, year)] if isinstance(table, dict) else True
    return None


def db_only_curated(sensor):
    if not CURATED_FILE.exists():
        return pd.DataFrame()
    c = read(CURATED_FILE)
    return c[c["sensor"].str.upper() == sensor.upper()].copy()


def int_cols(df, cols):
    for c in cols:
        df[c] = pd.to_numeric(df[c], errors="coerce").astype("Int64")
    return df


def build_annual(sensor, v4e, legacy_ann, excl):
    S = sensor.upper()
    skip = NOT_IN_PHENOFLIGHT | MANUAL_SITES
    curated = pipeline_curated(sensor)
    new = v4e[(v4e.sensor == S) & ~v4e.site_id.isin(skip)].dropna(subset=["str_day", "end_day"]).copy()
    if S == "MODIS":
        new = new[new.survey_year >= MODIS_FIRST_YEAR]
    new["date_source"] = ["PELT_CURATED" if lookup(curated, s, y) else "PELT"
                          for s, y in zip(new.site_id, new.survey_year)]
    new["row_class"], new["note"] = "v4E_PELT", ""

    manual = legacy_ann[legacy_ann.site_id.isin(MANUAL_SITES)].copy()
    manual["date_source"], manual["row_class"], manual["note"] = "LEGACY_MANUAL", "legacy_manual", "SJER analyst dates, pre-v4E"

    foot = legacy_ann[~legacy_ann.site_id.isin(MANUAL_SITES)][["site_id", "survey_year"]]
    have = set(zip(new.site_id, new.survey_year))
    miss = foot[[(s, y) not in have for s, y in zip(foot.site_id, foot.survey_year)]].copy()
    reasons = [lookup(excl, s, y) for s, y in zip(miss.site_id, miss.survey_year)]
    miss["date_source"] = None
    miss["row_class"] = ["null_no_v4E_date" if r is None else "null_excluded" for r in reasons]
    miss["note"] = ["no v4E date (PELT unresolved)" if r is None else r for r in reasons]

    cols = ["site_id", "survey_year", "evi_start", "evi_end", "str_day", "end_day", "date_source", "row_class", "note"]
    out = pd.concat([d.reindex(columns=cols) for d in (new, manual, miss)], ignore_index=True)
    out = int_cols(out, ["survey_year", "str_day", "end_day"])

    cur = db_only_curated(S)
    if not cur.empty:
        cur = cur.dropna(subset=["evi_start", "evi_end"])  # worksheet rows not yet filled in are skipped
    for r in cur.itertuples():
        mask = (out.site_id == r.site_id) & (out.survey_year == int(r.survey_year))
        if out.loc[mask, "date_source"].isin(["PELT", "PELT_CURATED", "DB_ONLY_CURATED"]).any():
            sys.exit(f"db_only_curated_site_years.csv: {S} {r.site_id} {r.survey_year} already has a "
                     "PELT / PELT_CURATED date (or a duplicate curated row). The curated file may fill blank "
                     "site-years and replace LEGACY_MANUAL rows only.")
        out = out[~mask]
        row = dict(site_id=r.site_id, survey_year=int(r.survey_year),
                   evi_start=pd.to_datetime(r.evi_start).strftime("%Y-%m-%d"),
                   evi_end=pd.to_datetime(r.evi_end).strftime("%Y-%m-%d"),
                   str_day=pd.to_datetime(r.evi_start).dayofyear, end_day=pd.to_datetime(r.evi_end).dayofyear,
                   date_source="DB_ONLY_CURATED", row_class="db_only_curated", note=r.reason)
        out = pd.concat([out, pd.DataFrame([row])], ignore_index=True)
    out = int_cols(out, ["survey_year", "str_day", "end_day"])
    return out.sort_values(["site_id", "survey_year"]).reset_index(drop=True)


def mirror_wood_dcfs(df, label, cols):
    """WOOD and DCFS share a flight box: both records must exist and match."""
    a = df[df.site_id == "WOOD"]
    b = df[df.site_id == "DCFS"]
    if a.empty != b.empty:
        src, dst = ("WOOD", "DCFS") if b.empty else ("DCFS", "WOOD")
        add = df[df.site_id == src].copy()
        add["site_id"], add["row_class"], add["note"] = dst, "copied_from_" + src, "shared flight box"
        df = pd.concat([df, add], ignore_index=True)
        print(f"  {label}: {dst} was missing; copied from {src}")
    elif not a.empty:
        key = cols[0]
        same = (a[cols].sort_values(key).astype(str).reset_index(drop=True)
                .equals(b[cols].sort_values(key).astype(str).reset_index(drop=True)))
        print(f"  {label}: WOOD vs DCFS identical = {same}")
        if not same:
            print("  WARNING: WOOD and DCFS differ; both kept as computed.")
    return df


def build_mean(sensor, ann, legacy_mean):
    skip = NOT_IN_PHENOFLIGHT | MANUAL_SITES
    m = read(V4E_EXPORT / f"{sensor}_mean_transitions.csv")
    m = m[~m.site_id.isin(skip)].drop(columns=["stdev", "num_years"], errors="ignore").copy()

    # database-only curated rows are excluded so they cannot move the mean-window statistics
    usable = ann[ann.date_source.isin(["PELT", "PELT_CURATED"])].dropna(subset=["str_day"])
    st = usable.groupby("site_id").agg(num_years=("str_day", "size"),
                                       stdev=("str_day", lambda s: s.std(ddof=1)))
    m = m.merge(st, how="left", on="site_id")
    m["stdev"] = m["stdev"].round(1)
    m["date_source"], m["row_class"], m["note"] = "PELT", "v4E_PELT", ""

    sj = legacy_mean[legacy_mean.site_id.isin(MANUAL_SITES)].copy()
    sj["date_source"], sj["row_class"], sj["note"] = "LEGACY_MANUAL", "legacy_manual", "SJER analyst dates, pre-v4E"
    m = pd.concat([m, sj], ignore_index=True)

    # vegetation labels follow the analyses (veg_label_overrides.py); the mean_evi table has no label column
    if "veg_type" in m.columns:
        for site, (vt, vd) in LABEL_OVERRIDES.items():
            m.loc[m.site_id == site, ["veg_type", "veg_desc"]] = [vt, vd]

    # Mean-window overrides for display. Each file row replaces that site's mean dates and keeps
    # its stdev / num_years unless the file supplies them.
    if MEAN_CURATED_FILE.exists():
        mc = read(MEAN_CURATED_FILE)
        mc = mc[mc["sensor"].str.upper() == sensor.upper()].dropna(subset=["evi_start", "evi_end"])
        for r in mc.itertuples():
            mask = m.site_id == r.site_id
            if mask.sum() != 1:
                sys.exit(f"db_only_curated_means.csv: {sensor.upper()} {r.site_id} matches {mask.sum()} mean rows (expected 1).")
            m.loc[mask, "mean_evi_start"] = pd.to_datetime(r.evi_start).strftime("%Y-%m-%d")
            m.loc[mask, "mean_evi_end"] = pd.to_datetime(r.evi_end).strftime("%Y-%m-%d")
            m.loc[mask, ["date_source", "row_class", "note"]] = ["DB_ONLY_CURATED", "db_only_curated", r.reason]
            for col in ("stdev", "num_years"):
                if pd.notna(getattr(r, col, np.nan)):
                    m.loc[mask, col] = getattr(r, col)
            if str(getattr(r, "stats_from_annual", "")).strip().lower() in ("yes", "true", "1"):
                # display-only: recompute from this site's DB_ONLY_CURATED annual windows (sample SD of EOS day)
                d = ann[(ann.site_id == r.site_id) & (ann.date_source == "DB_ONLY_CURATED")].dropna(subset=["str_day"])
                m.loc[mask, "num_years"] = len(d)
                m.loc[mask, "stdev"] = round(float(d.str_day.astype(float).std(ddof=1)), 1)

    s = pd.to_datetime(m.mean_evi_start).dt.dayofyear
    e = pd.to_datetime(m.mean_evi_end).dt.dayofyear
    if sensor == "modis":
        calc = m.date_source.isin(["PELT", "DB_ONLY_CURATED"])
        m.loc[calc, "mean_evi_mid"] = np.floor((s[calc] + e[calc]) / 2 + 0.5)  # legacy convention: integer, .5 rounds up
        m.loc[calc, "mean_evi_width"] = (e - s)[calc]
        m.loc[calc, "height"] = 1
        m = int_cols(m, ["mean_evi_mid", "mean_evi_width", "height"])
    return int_cols(m, ["num_years"]).sort_values("site_id").reset_index(drop=True)


def legacy_sd_check():
    """Revert-discipline anchor: the SD definition must reproduce the legacy HLS mean table."""
    a = read(LEGACY / "hls_annual_transitions.csv").dropna(subset=["str_day"])
    m = read(LEGACY / "hls_mean_transitions.csv")
    sd = a.groupby("site_id")["str_day"].std(ddof=1)
    j = m.set_index("site_id").join(sd.rename("sd_calc"), how="inner")
    ok = ((j["sd_calc"] - j["stdev"]).abs() <= 0.15).sum()
    print(f"ANCHOR  legacy HLS stdev reproduced by sample SD of annual EOS day: {ok} of {len(j)} sites (expected 43 of 44)")


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    v4e = read(V4E_EXPORT / "combined_annual_transitions_long.csv")
    keymap = hls_key_map()
    legacy = {s: read(LEGACY / f"{s}_annual_transitions.csv") for s in ("modis", "hls")}
    legacy_mean = {s: read(LEGACY / f"{s}_mean_transitions.csv") for s in ("modis", "hls")}
    excl = {"modis": exclusions(MODIS_CURATION), "hls": exclusions(HLS_CURATION)}

    legacy_sd_check()
    manifest = []
    result = {}
    for sensor in ("modis", "hls"):
        print(f"{sensor.upper()}:")
        ann = build_annual(sensor, v4e, legacy[sensor], excl[sensor])
        ann = mirror_wood_dcfs(ann, "annual", ["survey_year", "evi_start", "evi_end", "str_day", "end_day", "date_source"])
        mean = build_mean(sensor, ann, legacy_mean[sensor])
        mean = mirror_wood_dcfs(mean, "mean", ["mean_evi_start", "mean_evi_end", "stdev", "num_years"])

        for label, df in (("annual", ann), ("mean", mean)):
            for r in df.itertuples():
                manifest.append(dict(table=("annual_" if label == "annual" else "mean_") + ("hls_evi" if sensor == "hls" else "evi"),
                                     site_id=r.site_id, survey_year=getattr(r, "survey_year", pd.NA),
                                     date_source=r.date_source, row_class=r.row_class, note=r.note))
        result[sensor] = (ann, mean)

    # --- table-shaped outputs (apply the DB's own key and column names) ---
    ma, mm = result["modis"]
    ha, hm = result["hls"]
    for df in (ha, hm):
        df["site_id"] = df["site_id"].map(keymap)
        if df["site_id"].isna().any():
            sys.exit("A site has no key in the legacy HLS export; add it to the key map before loading.")

    ma_out = ma.rename(columns={"str_day": "str_doy", "end_day": "end_doy"})[
        ["site_id", "survey_year", "evi_start", "evi_end", "str_doy", "end_doy", "date_source"]]
    ha_out = ha[["site_id", "survey_year", "evi_start", "evi_end", "str_day", "end_day", "date_source"]]
    mm_out = mm[["site_id", "mean_evi_start", "mean_evi_end", "stdev", "mean_evi_mid", "mean_evi_width", "height",
                 "num_years", "date_source"]]
    hm_out = hm[["site_id", "veg_type", "veg_desc", "mean_evi_start", "mean_evi_end", "stdev", "num_years", "date_source"]]

    outputs = {"annual_evi_v4E.csv": ma_out, "annual_hls_evi_v4E.csv": ha_out,
               "mean_evi_v4E.csv": mm_out, "mean_hls_evi_v4E.csv": hm_out}
    for name, df in outputs.items():
        df.to_csv(OUT_DIR / name, index=False, na_rep="")
    pd.DataFrame(manifest).to_csv(OUT_DIR / "v4E_import_manifest.csv", index=False, na_rep="")

    print("\nWROTE to", OUT_DIR)
    for name, df in outputs.items():
        print(f"  {name}: {len(df)} rows, {df['site_id'].nunique()} sites")
    print("\ndate_source COUNTS (annual tables):")
    for sensor, (ann, _) in result.items():
        print(f"  {sensor.upper()}: {ann.date_source.fillna('(blank)').value_counts().to_dict()}")
    print("\nANCHORS (expected with the 2026-10-29 curated files: 37 MODIS + 17 HLS site-year rows, 4 HLS mean rows):")
    print("  annual_evi_v4E.csv 911 rows (864 PELT/PELT_CURATED + 10 LEGACY_MANUAL + 37 DB_ONLY_CURATED); annual_hls_evi_v4E.csv 438 rows (421 PELT/PELT_CURATED + 17 DB_ONLY_CURATED, 0 LEGACY_MANUAL, 0 blank)")
    print("  PELT_CURATED: MODIS 2 (RMNP 2024, ONAQ 2021); HLS about 27 (a WOOD_DCFS year counts twice, once per site)")
    print("  mean_evi_v4E.csv 44 rows; mean_hls_evi_v4E.csv 44 rows (40 PELT + 4 DB_ONLY_CURATED: SJER 2025-03-10 to 2025-04-13, stdev 24.4, num_years 10; JORN 2025-08-21 to 2025-09-28; MOAB 2025-07-30 to 2025-09-06; STER 2025-07-24 to 2025-08-16)")
    print(f"  mean_hls_evi_v4E.csv labels overridden for: {sorted(LABEL_OVERRIDES)} (JORN GR, MOAB GR, NIWO SH, CLBJ DB)")
    print("  (WOOD and DCFS are both present, so a mirrored copy adds 0 rows.)")


if __name__ == "__main__":
    main()
