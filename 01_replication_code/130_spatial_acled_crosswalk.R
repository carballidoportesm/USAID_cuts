#==============================================================================
# 130_spatial_acled_crosswalk.R
# Maps every ACLED Admin1 name (current boundaries) to one GADM 3.6 region.
# The aggregated ACLED file has no event coordinates, only Admin1 names and
# centroids, so the match is made in three steps:
#   1. name match within the country (GADM NAME_1 or any VARNAME_1),
#   2. otherwise the GADM region containing the ACLED Admin1 centroid,
#   3. otherwise the nearest GADM region in the same country.
# Rows in crosswalks/acled_admin1_overrides.csv (country, admin1, gid_1), if
# that file exists, replace the automatic match.
#
#   In : ACLED_data/<aggregated Africa file>.csv
#        created/spatial/regions_adm1.gpkg
#   Out: crosswalks/acled_admin1_to_gid1.csv
#        checks/130_acled_crosswalk_report.csv  (every match, method, conflicts)
#        checks/130_acled_units_by_country.csv  (ACLED vs GADM unit counts)
#   Decisions: D02
#==============================================================================
args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("--file=", "", args[grep("--file=", args)])))
source(file.path(here, "_config.R"))

ACLED_ISO3 <- c(
  "Algeria"="DZA","Angola"="AGO","Benin"="BEN","Botswana"="BWA","Burkina Faso"="BFA",
  "Burundi"="BDI","Cameroon"="CMR","Cape Verde"="CPV","Central African Republic"="CAF",
  "Chad"="TCD","Comoros"="COM","Democratic Republic of Congo"="COD","Republic of Congo"="COG",
  "Ivory Coast"="CIV","Djibouti"="DJI","Egypt"="EGY","Equatorial Guinea"="GNQ","Eritrea"="ERI",
  "eSwatini"="SWZ","Ethiopia"="ETH","Gabon"="GAB","Gambia"="GMB","Ghana"="GHA","Guinea"="GIN",
  "Guinea-Bissau"="GNB","Kenya"="KEN","Lesotho"="LSO","Liberia"="LBR","Libya"="LBY",
  "Madagascar"="MDG","Malawi"="MWI","Mali"="MLI","Mauritania"="MRT","Mauritius"="MUS",
  "Morocco"="MAR","Mozambique"="MOZ","Namibia"="NAM","Niger"="NER","Nigeria"="NGA",
  "Rwanda"="RWA","Sao Tome and Principe"="STP","Senegal"="SEN","Seychelles"="SYC",
  "Sierra Leone"="SLE","Somalia"="SOM","South Africa"="ZAF","South Sudan"="SSD","Sudan"="SDN",
  "Tanzania"="TZA","Togo"="TGO","Tunisia"="TUN","Uganda"="UGA","Zambia"="ZMB","Zimbabwe"="ZWE",
  "Mayotte"="MYT","Reunion"="REU","Saint Helena, Ascension and Tristan da Cunha"="SHN",
  "Western Sahara"="ESH")
NOT_IN_SAMPLE <- c("British Indian Ocean Territory")

norm <- function(x) {
  x <- iconv(x, from = "UTF-8", to = "ASCII//TRANSLIT", sub = "")
  gsub("[^a-z]", "", tolower(x))
}

reg <- read_regions()
ac  <- fread(raw_acled, encoding = "UTF-8",
             select = c("country", "admin1", "centroid_latitude", "centroid_longitude"))
ac  <- unique(ac, by = c("country", "admin1"))
ac  <- ac[!country %in% NOT_IN_SAMPLE]
unknown <- setdiff(unique(ac$country), names(ACLED_ISO3))
if (length(unknown)) stop("ACLED countries without an ISO3 code: ", paste(unknown, collapse = ", "))
ac[, iso3 := ACLED_ISO3[country]]

# 1. Name match within country
names_long <- rbindlist(lapply(seq_len(nrow(reg)), function(i) {
  alts <- c(reg$name_1[i], unlist(strsplit(ifelse(is.na(reg$varname_1[i]), "", reg$varname_1[i]), "\\|")))
  data.table(gid_0 = reg$gid_0[i], gid_1 = reg$gid_1[i], key_name = unique(norm(alts[alts != ""])))
}))
names_long <- names_long[key_name != ""]
ac[, key_name := norm(admin1)]
nm <- merge(ac[, .(country, admin1, iso3, key_name)], names_long,
            by.x = c("iso3", "key_name"), by.y = c("gid_0", "key_name"), all.x = TRUE)
nm <- nm[, .(gid_name = if (uniqueN(na.omit(gid_1)) == 1) na.omit(gid_1)[1] else NA_character_),
         by = .(country, admin1)]

# 2. Centroid inside a GADM polygon
pts <- st_as_sf(ac, coords = c("centroid_longitude", "centroid_latitude"), crs = 4326, remove = FALSE)
wi  <- st_within(pts, reg)
ac[, gid_centroid := vapply(wi, function(k) if (length(k)) reg$gid_1[k[1]] else NA_character_, "")]

# 3. Nearest region in the same country
ac[, gid_nearest := NA_character_]
for (i in which(is.na(ac$gid_centroid))) {
  cand <- reg[reg$gid_0 == ac$iso3[i], ]
  if (nrow(cand) == 0) cand <- reg
  ac$gid_nearest[i] <- cand$gid_1[st_nearest_feature(pts[i, ], cand)]
}

ac <- merge(ac, nm, by = c("country", "admin1"), all.x = TRUE)
ac[, gid_1 := fifelse(!is.na(gid_name), gid_name, fifelse(!is.na(gid_centroid), gid_centroid, gid_nearest))]
ac[, method := fifelse(!is.na(gid_name), "name", fifelse(!is.na(gid_centroid), "centroid", "nearest"))]
ac[, name_centroid_conflict := !is.na(gid_name) & !is.na(gid_centroid) & gid_name != gid_centroid]

ov_file <- file.path(crosswalks, "acled_admin1_overrides.csv")
if (file.exists(ov_file)) {
  ov <- fread(ov_file)
  ac[ov, on = .(country, admin1), `:=`(gid_1 = i.gid_1, method = "override")]
  log_msg("Applied", nrow(ov), "manual overrides")
}
stopifnot(!anyNA(ac$gid_1), all(ac$gid_1 %in% reg$gid_1))

fwrite(ac[, .(country, admin1, iso3, gid_1, method)][order(country, admin1)],
       file.path(crosswalks, "acled_admin1_to_gid1.csv"))
fwrite(ac[order(country, admin1)], file.path(checks, "130_acled_crosswalk_report.csv"))

units <- merge(ac[, .(acled_admin1 = .N, gadm_regions_hit = uniqueN(gid_1)), by = .(gid_0 = iso3)],
               as.data.table(st_drop_geometry(reg))[, .(gadm_regions = .N), by = gid_0],
               by = "gid_0", all = TRUE)
fwrite(units[order(gid_0)], file.path(checks, "130_acled_units_by_country.csv"))
log_msg(nrow(ac), "ACLED Admin1 units mapped:", paste(names(table(ac$method)), table(ac$method), collapse = ", "),
        "| name/centroid conflicts:", sum(ac$name_centroid_conflict))
