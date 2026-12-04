# GDELT extract (Tables S14–S15): one-off manual step

The GDELT data comes from Google BigQuery, which needs your Google account, so this is the
only step `master.do` cannot do for you. Until the file below exists, the GDELT scripts
(`145_spatial_gdelt.R`, `187_build_gdelt.do`, `360_rob_gdelt.do`) skip themselves and the
rest of the pipeline runs normally.

## Steps (about 10 minutes, free)

1. Open <https://console.cloud.google.com/bigquery> and sign in with a Google account.
   If asked, create a project (any name). The free **sandbox** needs no credit card and
   allows 1 TB of queries a month; this query uses well under that.
2. Click **+** (new query tab), paste the whole contents of `145_gdelt_extract.sql`, and
   click **Run**. Before running, the editor shows "This query will process … GB".
3. When it finishes, click **Save results** (or **Export**) and choose:
   - **CSV (local file)** if the result is under 10 MB, or
   - **CSV (Google Drive)** if it is larger, then download it from Drive.
4. Save it as exactly:

   `C:\Users\matia\Carballidoportesm Dropbox\M Carballido Portes\USAID\GDELT_data\gdelt_africa_2024m3_2025m11.csv`

   Keep the column names the query produces: `ym, root, geotype, fips, lat, lon, events, mentions`.
5. Re-run `master.do`. Tables S14 and S15 and the GDELT checks are then produced and
   appear in the Overleaf report.

## What the query does

It counts GDELT 2.0 events with CAMEO root codes 14 (protest), 15 (exhibit force posture)
and 19 (fight), dated March 2024 to November 2025 and located in a box around Africa,
grouped by month, code, geocoding precision and location. `145_spatial_gdelt.R` places
each location in one of the 870 regions. Choices the paper leaves open (which codes count
as protests, whether country-level geocodes count, which Sinai region is dropped) are
tested against the published Table S15 by `360_rob_gdelt.do` (decision D20).
