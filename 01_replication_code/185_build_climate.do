*==============================================================================
* 185_build_climate.do
* Extreme-weather flags for each region-month of the window: precipitation or
* temperature more than 2 SD above/below the region's own calendar-month mean
* over 1991-2020 (SM p. S13, Table S3).
*
*   In : $spatial/climate_adm1_month.csv   (gid_1, ym, t2m, tp; 1991-2025)
*   Out: $build/climate_adm1_month.dta     (18,270 rows: flood drought heatwave coldspell)
*   Serves: Tables S2, S12, S13.   Decisions: D19
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import delimited using "$spatial/climate_adm1_month.csv", varnames(1) clear encoding(UTF-8) stringcols(2)
generate m = monthly(ym, "YM")
format m %tm
generate cal = month(dofm(m))
foreach v in t2m tp {
    bysort gid_1 cal: egen double mu_`v' = mean(cond(inrange(year(dofm(m)), 1991, 2020), `v', .))
    bysort gid_1 cal: egen double sd_`v' = sd(cond(inrange(year(dofm(m)), 1991, 2020), `v', .))
}
generate byte flood     = tp  > mu_tp  + 2 * sd_tp
generate byte drought   = tp  < mu_tp  - 2 * sd_tp
generate byte heatwave  = t2m > mu_t2m + 2 * sd_t2m
generate byte coldspell = t2m < mu_t2m - 2 * sd_t2m
keep if inrange(m, $win_start, $win_end)
keep gid_1 m flood drought heatwave coldspell
isid gid_1 m
assert _N == $n_regions * $n_months
save "$build/climate_adm1_month.dta", replace
