*==============================================================================
* 170_build_conflict_panel.do
* ACLED outcomes. Maps the weekly Admin1 rows of the aggregated ACLED file to
* GADM regions, keeps them as a weekly file, then builds the 870 x 21
* region-month outcome panel with make_conflict_panel (see _progs.do).
*
*   In : $raw_acled (weekly Admin1 aggregated file, Africa)
*        $build/_acled_xwalk.dta
*   Out: $build/acled_weekly_gid.dta     (gid_1 x week x event type)
*        $build/conflict_adm1_month.dta  (18,270 rows: counts, deaths, incidence, IHS)
*   Decisions: D01 ($week_rule), D02, D03 ($all_events), D04, D05
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import delimited using "$raw_acled", varnames(1) clear encoding(UTF-8) stringcols(1 2 3 4 5 6 10)
keep week country admin1 event_type events fatalities
generate wk = date(week, "YMD")
format wk %td
assert !missing(wk)
* keep every week that can touch the window under any assignment rule
keep if inrange(wk, mdy(2, 15, 2024), mdy(12, 6, 2025))
drop if country == "British Indian Ocean Territory"      // outside the 58-country sample

merge m:1 country admin1 using "$build/_acled_xwalk.dta", keep(master match)
quietly count if _merge == 1
assert r(N) == 0
drop _merge

collapse (sum) events fatalities, by(gid_1 wk event_type)
save "$build/acled_weekly_gid.dta", replace

make_conflict_panel, rule($week_rule) events($all_events)
isid gid_1 m
compress
save "$build/conflict_adm1_month.dta", replace
