*==============================================================================
* master.do
* Entry point of the replication of Rohner, Sunde, Vanden Eynde, Wright & Zeng
* (2026), "Aiding peace or conflict? The impact of USAID cuts on violence",
* Science 392, eaed6802. Running it end to end rebuilds every dataset, table,
* figure and check from the raw data, and copies tables and figures to Overleaf.
*
*   To run (batch):  StataMP-64.exe /e do "C:/Users/matia/dev/USAID_cuts/01_replication_code/master.do"
*
* Stages:
*   1XX  build    100-145 R spatial steps (called from here), 150-190 Stata build
*                 (145_gdelt_extract.sql is a one-off MANUAL BigQuery step: README_gdelt.md)
*   2XX  checks   comparisons with published numbers, descriptive tables
*   3XX  analysis main result, event studies, robustness, heterogeneity, export
*==============================================================================

* Per-user anchor for the repo (mirrored in _config.do, which sets everything else)
if c(username) == "matia" global repo "C:/Users/matia/dev/USAID_cuts"
else {
    display as error "Unknown user `c(username)'. Add your paths to master.do and _config.do."
    exit 198
}
do "$repo/01_replication_code/_config.do"
do "$code/_progs.do"

capture log close _all
log using "$logs/replication_run.log", replace text name(master)
display as result "Replication run started $S_DATE $S_TIME"

*--------------------------- 1XX  build: R spatial ----------------------------
* Set to 0 to reuse the spatial outputs from a previous run (they take ~5 min).
local run_spatial 1
if `run_spatial' {
    foreach s in 100_spatial_regions 110_spatial_population 120_spatial_capitals ///
                 130_spatial_acled_crosswalk 140_spatial_climate 145_spatial_gdelt {
        display as text "Running `s'.R ..."
        shell $rscript "$code/`s'.R" > "$logs/`s'.log" 2>&1
        * R stops on any failed check; its log must end with a timestamped success line
        tempname fh
        file open `fh' using "$logs/`s'.log", read text
        local ok 0
        file read `fh' line
        while r(eof) == 0 {
            if strpos(`"`macval(line)'"', "Error") local ok -1
            if `ok' >= 0 & regexm(`"`macval(line)'"', "^[0-9][0-9]:[0-9][0-9]:[0-9][0-9] \|") local ok 1
            file read `fh' line
        }
        file close `fh'
        if `ok' != 1 {
            display as error "`s'.R failed; see $logs/`s'.log"
            exit 9
        }
    }
}

*--------------------------- 1XX  build: Stata --------------------------------
do "$code/150_import_spatial.do"        // R hand-offs -> .dta
do "$code/160_build_aid_exposure.do"    // treatment and alternative exposures
do "$code/165_build_aid_types.do"       // aid types (Table S23 mapping)
do "$code/170_build_conflict_panel.do"  // ACLED -> region-month outcomes
do "$code/180_build_institutions.do"    // Polity V executive constraints
do "$code/185_build_climate.do"         // ERA5 extreme-weather flags
do "$code/187_build_gdelt.do"           // GDELT outcomes (skipped until the extract is in)
do "$code/190_build_analysis_panel.do"  // analysis file (18,270 rows)

*--------------------------- 2XX  checks and descriptives ---------------------
do "$code/200_check_population.do"      // population / treatment check
do "$code/210_check_conflict.do"        // week-to-month rule and "all events"
do "$code/220_tab_summary_stats.do"     // Table S2
do "$code/230_tab_aid_types.do"         // Table S23

*--------------------------- 3XX  analysis ------------------------------------
do "$code/300_main_did.do"              // Table S4, Figure 1
do "$code/310_event_study.do"           // Figure 2, Figures S1-S4, Table S9
do "$code/320_rob_sample_inference.do"  // Tables S5-S7
do "$code/330_rob_placebos.do"          // Tables S10-S13, Figure S5
do "$code/340_rob_treatment_def.do"     // Tables S16-S20, Figure S6
do "$code/350_heterogeneity.do"         // Tables S21, S22, S24, S25
do "$code/360_rob_gdelt.do"             // Tables S14-S15 (skipped until GDELT is in)
do "$code/380_compare_published.do"     // every coefficient vs the published one
do "$code/390_export_overleaf.do"       // copy tables and figures to Overleaf

display as result "Replication run finished $S_DATE $S_TIME"
log close master
