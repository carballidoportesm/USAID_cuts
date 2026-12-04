#==============================================================================
# 100_spatial_regions.R
# Defines the 870-region universe: the GADM 3.6 ADM1 units of the 58 African
# countries/territories that appear in GODAD's ADM1 file, and saves their
# polygons for every later spatial step.
#
#   In : GODAD_data/GODAD_adm1.csv (region IDs)
#        GADM_v3.6_data/gadm36_levels.gpkg (layer level1)
#   Out: created/spatial/regions_adm1.gpkg   (870 polygons)
#        created/spatial/regions_adm1.csv    (gid_0, gid_1, names)
#   Decisions: D07
#==============================================================================
args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("--file=", "", args[grep("--file=", args)])))
source(file.path(here, "_config.R"))

log_msg("Reading GODAD ADM1 region IDs")
godad <- fread(file.path(raw_godad, "GODAD_adm1.csv"),
               select = c("gid_0", "gid_1", "name_0", "name_1", "year"))
godad <- unique(godad[year == 2020 & gid_0 %in% AFRICA_ISO3, .(gid_0, gid_1)])
stopifnot(nrow(godad) == N_REGIONS, uniqueN(godad$gid_0) == length(AFRICA_ISO3))

log_msg("Reading GADM 3.6 level-1 polygons")
q <- sprintf("SELECT GID_0, NAME_0, GID_1, NAME_1, VARNAME_1, geom FROM level1 WHERE GID_0 IN (%s)",
             paste0("'", AFRICA_ISO3, "'", collapse = ","))
reg <- st_read(raw_gadm, query = q, quiet = TRUE)
names(reg) <- tolower(names(reg))
st_geometry(reg) <- "geom"
reg <- st_make_valid(reg)

# The GODAD regions and the GADM polygons must be the same 870 units
stopifnot(nrow(reg) == N_REGIONS, setequal(reg$gid_1, godad$gid_1), !anyDuplicated(reg$gid_1))

reg <- reg[order(reg$gid_1), ]
st_write(reg, file.path(spatial, "regions_adm1.gpkg"), delete_dsn = TRUE, quiet = TRUE)
fwrite(st_drop_geometry(reg), file.path(spatial, "regions_adm1.csv"))
log_msg("Saved", nrow(reg), "regions in", uniqueN(reg$gid_0), "countries")
