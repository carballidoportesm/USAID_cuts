#==============================================================================
# 140_spatial_climate.R
# Region-month climate series from ERA5 monthly means: the coverage-weighted
# mean of the 0.25-degree cells over each region, 1991-2025. The anomaly flags
# (flood, drought, heatwave, cold spell) are built in 185_build_climate.do.
#
#   In : ERA5_data/data_stream-moda_stepType-avgua.nc   (2 m temperature, K)
#        ERA5_data/data_stream-moda_stepType-avgad.nc   (total precipitation, m/day)
#        created/spatial/regions_adm1.gpkg
#   Out: created/spatial/climate_adm1_month.csv  (gid_1, ym, t2m, tp)
#   Decisions: D19
#==============================================================================
args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("--file=", "", args[grep("--file=", args)])))
source(file.path(here, "_config.R"))

reg <- read_regions()

# Coverage weights are computed once on the ERA5 grid (both files share it) and
# applied to all months at once: region mean = sum(w * value) / sum(w), the same
# coverage-weighted mean exact_extract(..., "mean") returns, ~50x faster than
# extracting the 420 layers polygon by polygon.
grid <- rast(file.path(raw_era5, "data_stream-moda_stepType-avgua.nc"))[[1]]
log_msg("Computing coverage weights of", nrow(reg), "regions on the ERA5 grid")
wts <- exact_extract(grid, reg, include_cell = TRUE, progress = FALSE)
wts <- rbindlist(lapply(seq_along(wts), function(i)
  data.table(region = i, cell = wts[[i]]$cell, w = wts[[i]]$coverage_fraction)))
stopifnot(all(seq_len(nrow(reg)) %in% wts$region))
W <- Matrix::sparseMatrix(i = wts$region, j = match(wts$cell, sort(unique(wts$cell))), x = wts$w,
                          dims = c(nrow(reg), uniqueN(wts$cell)))
W <- W / Matrix::rowSums(W)
cells <- sort(unique(wts$cell))

region_means <- function(file, var) {
  r  <- rast(file)
  stopifnot(compareGeom(r[[1]], grid))
  ym <- format(time(r), "%Y-%m")
  keep <- which(ym >= "1991-01" & ym <= "2025-12")
  log_msg("Region means for", var, "-", length(keep), "months")
  v <- r[[keep]][cells]                    # cells x months
  m <- as.matrix(W %*% as.matrix(v))       # regions x months
  m <- as.data.table(m)
  setnames(m, ym[keep])
  m[, gid_1 := reg$gid_1]
  melt(m, id.vars = "gid_1", variable.name = "ym", value.name = var, variable.factor = FALSE)
}

t2m <- region_means(file.path(raw_era5, "data_stream-moda_stepType-avgua.nc"), "t2m")
tp  <- region_means(file.path(raw_era5, "data_stream-moda_stepType-avgad.nc"), "tp")
cl  <- merge(t2m, tp, by = c("gid_1", "ym"))

stopifnot(nrow(cl) == N_REGIONS * 35 * 12, !anyNA(cl$t2m), !anyNA(cl$tp))
fwrite(cl[order(gid_1, ym)], file.path(spatial, "climate_adm1_month.csv"))
log_msg("Saved", nrow(cl), "region-months")
