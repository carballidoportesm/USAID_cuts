#==============================================================================
# 110_spatial_population.R
# Sums 2020 WorldPop population within each of the 870 regions, for both
# candidate WorldPop products, using coverage-fraction weights.
#
#   In : created/spatial/regions_adm1.gpkg
#        WORLDPOP_data/global_pop_2020_CN_1km_R2025A_UA_v1.tif   (R2025A)
#        WORLDPOP_data/ppp_2020_1km_Aggregated.tif               (classic)
#   Out: created/spatial/population_adm1.csv  (gid_1, pop_r2025a, pop_classic)
#        checks/110_population_by_country.csv
#   Decisions: D08 (product), D09 (zonal method)
#==============================================================================
args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("--file=", "", args[grep("--file=", args)])))
source(file.path(here, "_config.R"))

reg <- read_regions()
out <- data.table(gid_0 = reg$gid_0, gid_1 = reg$gid_1)

for (p in names(WORLDPOP_FILES)) {
  log_msg("Zonal sums for WorldPop product", p)
  r <- rast(file.path(raw_worldpop, WORLDPOP_FILES[[p]]))
  r <- crop(r, ext(vect(reg)) + 1)          # Africa only, for speed
  out[, paste0("pop_", p) := exact_extract(r, reg, "sum", progress = FALSE)]
}

# Constrained products leave uninhabited units (small islands, reserves) at zero.
# Those regions are reported here; 160_build_aid_exposure.do decides how to treat them.
stopifnot(nrow(out) == N_REGIONS, !anyNA(out$pop_r2025a), !anyNA(out$pop_classic))
zero <- out[pop_r2025a <= 0 | pop_classic <= 0]
if (nrow(zero)) log_msg("Regions with zero population:", paste(zero$gid_1, collapse = ", "))
fwrite(merge(zero, as.data.table(st_drop_geometry(reg))[, .(gid_1, name_0, name_1)], by = "gid_1"),
       file.path(checks, "110_zero_population_regions.csv"))

fwrite(out[, .(gid_1, pop_r2025a, pop_classic)], file.path(spatial, "population_adm1.csv"))
by_cty <- out[, .(regions = .N, pop_r2025a = sum(pop_r2025a), pop_classic = sum(pop_classic)), by = gid_0]
fwrite(by_cty[order(gid_0)], file.path(checks, "110_population_by_country.csv"))
log_msg("Africa total (millions): R2025A", round(sum(out$pop_r2025a) / 1e6, 1),
        "| classic", round(sum(out$pop_classic) / 1e6, 1))
