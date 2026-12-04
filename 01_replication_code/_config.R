#==============================================================================
# _config.R
# Shared setup for the R spatial scripts (100-140): paths, packages, constants.
# Every R script sources this file first, so any script can run on its own:
#   Rscript 01_replication_code/1xx_<name>.R
#==============================================================================

#------------------------------- Paths ----------------------------------------
# Per-user anchors: the ONLY machine-specific lines. Add a block per person.
#   repo    = local clone of USAID_cuts
#   dropbox = the USAID data folder in Dropbox (raw inputs + created data)
user <- Sys.info()[["user"]]
if (user == "matia") {
  repo    <- "C:/Users/matia/dev/USAID_cuts"
  dropbox <- "C:/Users/matia/Carballidoportesm Dropbox/M Carballido Portes/USAID"
} else {
  stop("Unknown user '", user, "'. Add your paths to 01_replication_code/_config.R")
}

# Raw inputs (read-only)
raw_godad     <- file.path(dropbox, "GODAD_data")
raw_gadm      <- file.path(dropbox, "GADM_v3.6_data", "gadm36_levels.gpkg")
raw_worldpop  <- file.path(dropbox, "WORLDPOP_data")
raw_simplemap <- file.path(dropbox, "SIMPLEMAPS_data", "worldcities.csv")
raw_era5      <- file.path(dropbox, "ERA5_data")
raw_acled     <- file.path(dropbox, "ACLED_data",
                           "ACLED Data_2026-12-02_event_date_from_2024-01-01_event_date_to_2026-12-02.csv")

# Created data (outside the repo) and repo outputs
spatial    <- file.path(dropbox, "created", "spatial")
crosswalks <- file.path(dropbox, "crosswalks")
checks     <- file.path(repo, "01.1_replication_outputs", "checks")
for (d in c(spatial, crosswalks, checks)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

#------------------------------- Packages -------------------------------------
.libPaths(unique(c(Sys.getenv("R_LIBS_USER"), .libPaths())))
suppressPackageStartupMessages({
  library(sf); library(terra); library(exactextractr); library(data.table)
})
sf_use_s2(FALSE)   # planar point-in-polygon on lon/lat, as GADM is not s2-valid everywhere

#------------------------------- Constants ------------------------------------
# The 58 African countries/territories whose GADM 3.6 ADM1 units make up the
# paper's 870 regions (open decision D07; verified against GODAD_adm1.csv).
AFRICA_ISO3 <- c("DZA","AGO","BEN","BWA","BFA","BDI","CMR","CPV","CAF","TCD","COM",
                 "COD","COG","CIV","DJI","EGY","GNQ","ERI","SWZ","ETH","GAB","GMB",
                 "GHA","GIN","GNB","KEN","LSO","LBR","LBY","MDG","MWI","MLI","MRT",
                 "MUS","MAR","MOZ","NAM","NER","NGA","RWA","STP","SEN","SYC","SLE",
                 "SOM","ZAF","SSD","SDN","TZA","TGO","TUN","UGA","ZMB","ZWE","ESH",
                 "MYT","REU","SHN")
N_REGIONS <- 870L

# WorldPop 2020 products compared in 200_check_population.do (open decision D08)
WORLDPOP_FILES <- c(r2025a  = "global_pop_2020_CN_1km_R2025A_UA_v1.tif",
                    classic = "ppp_2020_1km_Aggregated.tif")

log_msg <- function(...) cat(format(Sys.time(), "%H:%M:%S"), "|", ..., "\n")

# Read the regions written by 100_spatial_regions.R
read_regions <- function() {
  st_read(file.path(spatial, "regions_adm1.gpkg"), quiet = TRUE)
}
