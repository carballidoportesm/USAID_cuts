*==============================================================================
* 190_build_analysis_panel.do
* The analysis file: one row per region-month (870 x 21 = 18,270), merging the
* conflict outcomes, aid exposures, institutions, climate flags and capital
* flag, and creating the fixed-effect identifiers and treatment timing.
*
*   In : $build/conflict_adm1_month.dta, aid_exposure_adm1.dta, aid_types_adm1.dta,
*        institutions_country.dta, climate_adm1_month.dta, _capitals.dta
*   Out: $build/analysis_adm1_month.dta
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/conflict_adm1_month.dta", clear
merge m:1 gid_1 using "$build/aid_exposure_adm1.dta", assert(match) nogenerate
merge m:1 gid_1 using "$build/aid_types_adm1.dta", assert(match) nogenerate
merge 1:1 gid_1 m using "$build/climate_adm1_month.dta", assert(match) nogenerate
merge m:1 gid_0 using "$build/institutions_country.dta", keep(master match) nogenerate
merge m:1 gid_1 using "$build/_capitals.dta", keep(master match) nogenerate
replace capital = 0 if missing(capital)

* Identifiers and timing
egen long gid = group(gid_1)
egen int  cid = group(gid_0)
egen long cm  = group(gid_0 m)
generate int  et    = m - $post_start                       // event time, 0 = Feb 2025
generate byte post  = m >= $post_start
generate byte post1 = inrange(m, ym(2025, 2), ym(2025, 7))   // Table S7
generate byte post2 = m >= ym(2025, 8)

label variable ihs_us "IHS(US aid per 1,000)"
label variable post   "Post (Feb 2025 onward)"
isid gid m
assert _N == $n_regions * $n_months
assert !missing(ihs_us, post, cm)
compress
save "$build/analysis_adm1_month.dta", replace
