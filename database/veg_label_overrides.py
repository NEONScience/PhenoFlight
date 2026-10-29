"""
Vegetation-label overrides shared by 03_build_v4E_import_csvs.py and 07_build_v4E_hls_curve_csv.py.

Author decision (2026-10-29): the label PhenoFlight shows for a site must be the veg type used in the
HLS / MODIS analyses (the pipelines' own labels), not the older label that the legacy export and the
live curve table carry. Without these overrides a reload would bring the old HLS labels back.

Keys are the bare site_id used in the build scripts (not the 'D13 MOAB' form). Only sites whose
loaded label differs from the analysis label are listed.

These scripts only write the HLS tables (mean_hls_evi, hls_evi_slopderiv_long). The other tables that
carry a label (phenocam, modis_evi_slopderiv_long, modis_evi_slopderiv) are not built by a script; they were
fixed in place by 11_v4E_veg_label_fix.sql and must get the same labels again on any prod load.
"""
LABEL_OVERRIDES = {
    "JORN": ("GR", "Grassland"),
    "MOAB": ("GR", "Grassland"),
    "NIWO": ("SH", "Shrub"),
    "CLBJ": ("DB", "Deciduous Broadleaf"),
}


def label_for(site, veg_type, veg_desc):
    """Return (veg_type, veg_desc) for a site, applying an override when one exists."""
    return LABEL_OVERRIDES.get(site, (veg_type, veg_desc))
