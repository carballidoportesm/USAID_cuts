#==============================================================================
# 120_spatial_capitals.R
# Flags the regions that contain a national capital (SimpleMaps capital ==
# "primary"), for the Table S5 robustness check that drops capital regions.
#
#   In : SIMPLEMAPS_data/worldcities.csv
#        created/spatial/regions_adm1.gpkg
#   Out: created/spatial/capital_regions_adm1.csv  (one row per capital city)
#        checks/120_capitals.csv
#   Decisions: D18 (target: Table S5 has N = 17,073, i.e. 57 regions dropped)
#==============================================================================
args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("--file=", "", args[grep("--file=", args)])))
source(file.path(here, "_config.R"))

reg <- read_regions()
wc  <- fread(raw_simplemap, encoding = "UTF-8")
cap <- wc[capital == "primary" & iso3 %in% AFRICA_ISO3, .(city = city_ascii, iso3, lat, lng, population)]
# SimpleMaps lists several "primary" capitals for six countries (e.g. Pretoria, Cape Town and
# Bloemfontein). Keeping the most populous one per country gives 57 capital regions, the
# number implied by Table S5 (18,270 - 17,073 = 57 x 21). Decision D18.
cap <- cap[order(iso3, -population)][, .SD[1], by = iso3][, population := NULL]
pts <- st_as_sf(cap, coords = c("lng", "lat"), crs = 4326)

j <- st_join(pts, reg[, c("gid_0", "gid_1", "name_1")], join = st_within)
# Coastal capitals can fall just outside the simplified coastline: use the nearest region
miss <- which(is.na(j$gid_1))
if (length(miss)) {
  nn <- st_nearest_feature(pts[miss, ], reg)
  j$gid_0[miss] <- reg$gid_0[nn]; j$gid_1[miss] <- reg$gid_1[nn]; j$name_1[miss] <- reg$name_1[nn]
}
j$method <- ifelse(seq_len(nrow(j)) %in% miss, "nearest", "within")

out <- as.data.table(st_drop_geometry(j))[, .(city, iso3, gid_0, gid_1, name_1, method)]
fwrite(out, file.path(spatial, "capital_regions_adm1.csv"))
fwrite(out, file.path(checks, "120_capitals.csv"))
log_msg(nrow(out), "primary capitals in", uniqueN(out$iso3), "countries ->",
        uniqueN(out$gid_1), "capital regions")
