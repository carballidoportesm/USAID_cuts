-- =============================================================================
-- 145_gdelt_extract.sql
-- GDELT 2.0 events for the Tables S14-S15 robustness check. MANUAL STEP: run once
-- in the Google BigQuery console (free sandbox: https://console.cloud.google.com/bigquery),
-- then save the result as described in 01_replication_code/README_gdelt.md.
--
-- What it returns: event counts by month x CAMEO root code x geocoding precision x
-- event location, for every event located in the Africa bounding box between
-- March 2024 and November 2025. Aggregation happens on Google's servers, so the
-- result is small (a few MB); 145_spatial_gdelt.R then places each location in a
-- GADM region.
--
--   Root codes: 14 = Protest, 15 = Exhibit force posture (the SM groups 14 and 15 as
--               "protests, demonstrations and rallies"), 19 = Fight (battles).
--   Date:       SQLDATE, the date of the event (open decision D20).
--   Location:   ActionGeo (where the action took place). ActionGeo_Type: 1 = country,
--               2 = US state, 3 = US city, 4 = world city/landmark, 5 = world state (ADM1).
--               Country-level points (type 1) are kept and flagged, so the effect of
--               dropping them can be tested.
-- Cost: scans a handful of columns of gdeltv2.events (well inside the 1 TB free tier).
-- =============================================================================
SELECT
  CAST(DIV(SQLDATE, 100) AS INT64)        AS ym,          -- YYYYMM
  EventRootCode                           AS root,
  ActionGeo_Type                          AS geotype,
  ActionGeo_CountryCode                   AS fips,
  ROUND(ActionGeo_Lat, 4)                 AS lat,
  ROUND(ActionGeo_Long, 4)                AS lon,
  COUNT(*)                                AS events,
  SUM(NumMentions)                        AS mentions
FROM `gdelt-bq.gdeltv2.events`
WHERE SQLDATE BETWEEN 20240301 AND 20251130
  AND EventRootCode IN ('14', '15', '19')
  AND ActionGeo_Lat  BETWEEN -47 AND 38
  AND ActionGeo_Long BETWEEN -26 AND 64
GROUP BY ym, root, geotype, fips, lat, lon
ORDER BY ym, root, lat, lon
