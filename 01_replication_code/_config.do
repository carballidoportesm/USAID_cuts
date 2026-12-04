*==============================================================================
* _config.do
* Shared setup for every Stata script: paths (globals), package installs,
* analysis parameters and graph style. master.do runs it once; every numbered
* script also loads it (it is idempotent), so any script can run on its own.
*==============================================================================
version 19
set more off
set varabbrev off
set linesize 120

*------------------------------- Paths ----------------------------------------
* Per-user anchors: the ONLY machine-specific lines. Add an else-if per person.
*   $repo     = local clone of USAID_cuts
*   $dropbox  = the USAID data folder in Dropbox (raw inputs + created data)
*   $overleaf = the USAID Overleaf project (synced through Dropbox)
*   $rscript  = R interpreter used for the spatial scripts (100-140)
if c(username) == "matia" {
    global repo     "C:/Users/matia/dev/USAID_cuts"
    global dropbox  "C:/Users/matia/Carballidoportesm Dropbox/M Carballido Portes/USAID"
    global overleaf "C:/Users/matia/Carballidoportesm Dropbox/M Carballido Portes/Aplicaciones/Overleaf/USAID"
    global rscript  "Rscript"
}
else {
    display as error "Unknown user `c(username)'. Add your paths to 01_replication_code/_config.do."
    exit 198
}

* Repo: code and generated outputs (tables, figures, checks, logs)
global code    "$repo/01_replication_code"
global out     "$repo/01.1_replication_outputs"
global tables  "$out/tables"
global figures "$out/figures"
global checks  "$out/checks"
global logs    "$out/logs"
global ol_out  "$overleaf/01.1_replication_outputs"

* Raw inputs (read-only)
global raw_acled  "$dropbox/ACLED_data/ACLED Data_2026-12-02_event_date_from_2024-01-01_event_date_to_2026-12-02.csv"
global raw_godad  "$dropbox/GODAD_data"
global raw_polity "$dropbox/POLITY_V_data/p5v2018.xls"

* Created data (outside the repo)
global spatial    "$dropbox/created/spatial"
global build      "$dropbox/created/build"
global crosswalks "$dropbox/crosswalks"

foreach d in "$out" "$tables" "$figures" "$checks" "$logs" "$dropbox/created" "$spatial" "$build" "$crosswalks" {
    capture mkdir "`d'"
}

*------------------------------- Parameters -----------------------------------
* Pinned by the paper (SM p. S6-S9):
global win_start  = ym(2024, 3)     // first month of the 21-month window
global win_end    = ym(2025, 11)    // last month
global post_start = ym(2025, 2)     // Post = 1 from February 2025 (t = 0)
global exp_y0     2017              // aid-exposure window 2017-2020
global exp_y1     2020
global n_regions  870
global n_months   21

* Our choices (see 00_Context_and_documents/open_decisions.txt):
global pop_product "r2025a"   // D08: WorldPop Global2 R2025A, constrained, UN-adjusted
global week_rule   "start"    // D01: ACLED week assigned to the month of its first day
global all_events  "all6"     // D03: "all events" = all six ACLED event types
global n_placebo   1000       // D22: draws for the time-reshuffle placebo
global gdelt_pr    "pr"       // D20: GDELT protests = CAMEO roots 14 + 15 ("pr14" = root 14 only)
global gdelt_drop  "EGY.26_1" // D20: Sinai region dropped in Tables S14-S15 (North Sinai)
global seed        20260514

* Outcome groups and their labels, used by every table
global outcomes "all bat pr vac"
global lab_all "All Types of Conflict"
global lab_bat "Battle"
global lab_pr  "Protest and Riot"
global lab_vac "VAC"

*------------------------------- Packages -------------------------------------
foreach p in ftools reghdfe {
    capture which `p'
    if _rc {
        display as text "Installing `p' from SSC ..."
        ssc install `p', replace
    }
}
capture which require
if _rc ssc install require, replace

*------------------------------- Graph style ----------------------------------
set scheme s2color
graph set window fontface "Arial"
global gopts "graphregion(color(white)) plotregion(color(white))"
global c_pre  "31 78 181"     // blue: pre-period
global c_post "200 30 40"     // red: post-period
global c_main "40 40 40"
