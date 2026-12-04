#==============================================================================
# 145_spatial_gdelt.R
# Places the GDELT event locations (from the BigQuery extract, see
# 145_gdelt_extract.sql) in the 870 GADM regions and aggregates to
# region x month x root code x geocoding precision. Locations outside the
# regions (sea, Middle East inside the bounding box) are dropped.
# Skipped, with a message, if the extract is not in GDELT_data yet.
#
#   In : GDELT_data/gdelt_africa_2024m3_2025m11.csv  (ym, root, geotype, fips, lat, lon, events, mentions)
#        created/spatial/regions_adm1.gpkg
#   Out: created/spatial/gdelt_adm1_month.csv  (gid_1, ym, root, geotype, events, mentions)
#        checks/145_gdelt_locations.csv
#   Decisions: D20
#==============================================================================
args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("--file=", "", args[grep("--file=", args)])))
source(file.path(here, "_config.R"))

f <- file.path(dropbox, "GDELT_data", "gdelt_africa_2024m3_2025m11.csv")
if (!file.exists(f)) {
  log_msg("GDELT extract not found (", f, "); skipping. See 01_replication_code/README_gdelt.md")
  quit(save = "no", status = 0)
}

g <- fread(f)
setnames(g, tolower(names(g)))
stopifnot(all(c("ym", "root", "geotype", "lat", "lon", "events") %in% names(g)))
if (!"mentions" %in% names(g)) g[, mentions := NA_real_]
log_msg("Read", nrow(g), "rows,", sum(g$events), "events")

reg <- read_regions()
loc <- unique(g[, .(lat, lon)])
pts <- st_as_sf(loc, coords = c("lon", "lat"), crs = 4326, remove = FALSE)
wi  <- st_within(pts, reg)
loc[, gid_1 := vapply(wi, function(k) if (length(k)) reg$gid_1[k[1]] else NA_character_, "")]

g <- merge(g, loc, by = c("lat", "lon"))
fwrite(g[, .(events = sum(events)), by = .(in_region = !is.na(gid_1), root, geotype)],
       file.path(checks, "145_gdelt_locations.csv"))
g <- g[!is.na(gid_1)]
out <- g[, .(events = sum(events), mentions = sum(mentions)), by = .(gid_1, ym, root, geotype)]
fwrite(out[order(gid_1, ym, root, geotype)], file.path(spatial, "gdelt_adm1_month.csv"))
log_msg("Saved", nrow(out), "region-month-code rows;", sum(out$events), "events inside the regions")
