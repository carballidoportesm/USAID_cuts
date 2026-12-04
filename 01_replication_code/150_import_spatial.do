*==============================================================================
* 150_import_spatial.do
* Brings the CSV hand-offs of the R spatial scripts (100-140) into Stata format,
* checking keys and counts, so every later script reads .dta files only.
*
*   In : $spatial/regions_adm1.csv, population_adm1.csv, capital_regions_adm1.csv
*        $crosswalks/acled_admin1_to_gid1.csv
*   Out: $build/_regions.dta, _population.dta, _capitals.dta, _acled_xwalk.dta
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import delimited using "$spatial/regions_adm1.csv", varnames(1) clear encoding(UTF-8)
keep gid_0 gid_1 name_0 name_1
isid gid_1
assert _N == $n_regions
save "$build/_regions.dta", replace

import delimited using "$spatial/population_adm1.csv", varnames(1) clear encoding(UTF-8) asdouble
isid gid_1
assert _N == $n_regions
save "$build/_population.dta", replace

import delimited using "$spatial/capital_regions_adm1.csv", varnames(1) clear encoding(UTF-8)
keep gid_1
duplicates drop
generate byte capital = 1
save "$build/_capitals.dta", replace

import delimited using "$crosswalks/acled_admin1_to_gid1.csv", varnames(1) clear encoding(UTF-8) ///
    stringcols(_all)
keep country admin1 gid_1
isid country admin1
save "$build/_acled_xwalk.dta", replace
