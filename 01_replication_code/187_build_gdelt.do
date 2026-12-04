*==============================================================================
* 187_build_gdelt.do
* GDELT outcomes for Tables S14-S15: region-month counts of protest events
* (CAMEO roots 14 + 15, as the SM groups them) and battle events (root 19),
* their incidence and IHS. Also builds the alternatives tested for D20:
* protests from root 14 only, and counts excluding country-level geocodes.
* Skipped, with a message, if the GDELT extract has not been processed.
*
*   In : $spatial/gdelt_adm1_month.csv (from 145_spatial_gdelt.R), $build/_regions.dta
*   Out: $build/gdelt_adm1_month.dta   (18,270 rows)
*   Decisions: D20
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

capture confirm file "$spatial/gdelt_adm1_month.csv"
if _rc {
    display as text "187_build_gdelt.do: no GDELT extract yet; skipping (see README_gdelt.md)."
    exit
}

import delimited using "$spatial/gdelt_adm1_month.csv", varnames(1) clear encoding(UTF-8) asdouble
generate m = ym(floor(ym / 100), mod(ym, 100))
format m %tm
keep if inrange(m, $win_start, $win_end)
destring root, replace force
generate byte country_pt = geotype == 1             // country-level geocode (country centroid)
foreach g in pr pr14 bat {
    if "`g'" == "pr"   local sel "inlist(root, 14, 15)"
    if "`g'" == "pr14" local sel "root == 14"
    if "`g'" == "bat"  local sel "root == 19"
    generate double g_n_`g'    = events * (`sel')
    generate double g_n_`g'_nc = events * (`sel') * !country_pt
}
collapse (sum) g_n_*, by(gid_1 m)
tempfile ev
save `ev'

use "$build/_regions.dta", clear
keep gid_0 gid_1
expand $n_months
bysort gid_1: generate m = $win_start + _n - 1
format m %tm
merge 1:1 gid_1 m using `ev', keep(master match) nogenerate
foreach v of varlist g_n_* {
    replace `v' = 0 if missing(`v')
    local s = substr("`v'", 5, .)
    generate byte   g_inc_`s'     = `v' > 0
    generate double g_ihs_cnt_`s' = asinh(`v')
}
isid gid_1 m
assert _N == $n_regions * $n_months
save "$build/gdelt_adm1_month.dta", replace
