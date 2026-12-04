*==============================================================================
* 200_check_population.do
* THE POPULATION CHECK. Compares the US-aid treatment built with each WorldPop
* product against every number the paper reports about it. The aid level
* (no population involved) tests the GODAD aggregation on its own; the
* per-1,000 figures then test the population denominator.
*
*   In : $build/aid_exposure_adm1.dta, $build/_regions.dta
*   Out: $checks/200_population_vs_published.csv, $tables/check_population.tex
*   Decisions tested: D08, D09, D10, D11, D15
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/aid_exposure_adm1.dta", clear
merge 1:1 gid_1 using "$build/_regions.dta", assert(match) nogenerate keepusing(name_1)

tempname fh
postfile `fh' str40 stat double(published r2025a classic) using "$checks/_pop_check.dta", replace

* Named regions (SM p. S9)
foreach r in "Kibale 0" "Kayunga 251" "Kitgum 1393" {
    local nm : word 1 of `r'
    local pv : word 2 of `r'
    quietly summarize us_pc_r2025a if gid_0 == "UGA" & name_1 == "`nm'", meanonly
    local a = r(mean)
    quietly summarize us_pc_classic if gid_0 == "UGA" & name_1 == "`nm'", meanonly
    post `fh' ("`nm' (USD per 1,000)") (`pv') (`a') (r(mean))
}
* Distribution statistics (Table S2 and SM p. S9), on the region-month panel
expand $n_months
foreach p in r2025a classic {
    generate double ihs_`p' = asinh(us_pc_`p')
    generate double log_`p' = ln(1 + us_pc_`p')
    quietly summarize us_pc_`p', detail
    local mean_`p' = r(mean)
    local sd_`p'   = r(sd)
    local med_`p'  = r(p50)
    local max_`p'  = r(max)
    quietly summarize ihs_`p', detail
    local imean_`p' = r(mean)
    local isd_`p'   = r(sd)
    local imed_`p'  = r(p50)
    quietly summarize log_`p', meanonly
    local lmean_`p' = r(mean)
    _pctile us_pc_`p', p(75)
    local p75_`p' = r(r1)
}
quietly summarize ihs_us_lvl, detail
local lvl_mean = r(mean)
local lvl_sd   = r(sd)
_pctile us_lvl, p(75)
local lvl_p75 = r(r1)

post `fh' ("p75 of aid per 1,000 (cutoff)")   (254.2)    (`p75_r2025a')   (`p75_classic')
post `fh' ("Mean of aid per 1,000")            (857.64)   (`mean_r2025a')  (`mean_classic')
post `fh' ("SD of aid per 1,000")              (4021.79)  (`sd_r2025a')    (`sd_classic')
post `fh' ("Median of aid per 1,000")          (11.46)    (`med_r2025a')   (`med_classic')
post `fh' ("Max of aid per 1,000")             (73245.78) (`max_r2025a')   (`max_classic')
post `fh' ("Mean of IHS(aid per 1,000)")       (3.37)     (`imean_r2025a') (`imean_classic')
post `fh' ("SD of IHS(aid per 1,000)")         (3.34)     (`isd_r2025a')   (`isd_classic')
post `fh' ("Mean of log(1 + aid per 1,000)")   (2.99)     (`lmean_r2025a') (`lmean_classic')
post `fh' ("p75 of aid level (USD, no pop.)")  (316451)   (`lvl_p75')      (`lvl_p75')
post `fh' ("Mean of IHS(aid level)")           (7.56)     (`lvl_mean')     (`lvl_mean')
post `fh' ("SD of IHS(aid level)")             (6.53)     (`lvl_sd')       (`lvl_sd')
postclose `fh'

use "$checks/_pop_check.dta", clear
erase "$checks/_pop_check.dta"
export delimited using "$checks/200_population_vs_published.csv", replace
list, clean noobs

* LaTeX table
file open `fh' using "$tables/check_population.tex", write replace
file write `fh' "\begin{tabular}{lrrr}" _n "\toprule" _n ///
    "Statistic & Published & WorldPop R2025A & WorldPop classic \\" _n "\midrule" _n
forvalues i = 1/`=_N' {
    local f = cond(abs(published[`i']) >= 1000, "%12.0fc", "%10.2f")
    file write `fh' "`=stat[`i']' & `=strtrim(string(published[`i'], "`f'"))' & " ///
        "`=strtrim(string(r2025a[`i'], "`f'"))' & `=strtrim(string(classic[`i'], "`f'"))' \\" _n
}
file write `fh' "\bottomrule" _n "\end{tabular}" _n
file close `fh'
