*==============================================================================
* 220_tab_summary_stats.do
* Table S2: summary statistics of the main variables on the analysis panel,
* next to the published values.
*
*   In : $build/analysis_adm1_month.dta, $code/inputs/published_table_s2.csv
*   Out: $tables/tab_s2_summary.tex, $checks/220_table_s2_vs_published.csv
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import delimited using "$code/inputs/published_table_s2.csv", varnames(1) clear
generate order = _n
tempfile pub
save `pub'
local n = _N
forvalues i = 1/`n' {
    local v`i' = var[`i']
    local l`i' = label[`i']
}

use "$build/analysis_adm1_month.dta", clear
tempname fh
postfile `fh' str16 var double(mean sd min median max N) using "$checks/_s2.dta", replace
forvalues i = 1/`n' {
    quietly summarize `v`i'', detail
    post `fh' ("`v`i''") (r(mean)) (r(sd)) (r(min)) (r(p50)) (r(max)) (r(N))
}
postclose `fh'
use "$checks/_s2.dta", clear
erase "$checks/_s2.dta"
merge 1:1 var using `pub', assert(match) nogenerate
sort order
export delimited var label mean sd min median max N mean_pub sd_pub median_pub max_pub ///
    using "$checks/220_table_s2_vs_published.csv", replace

file open `fh' using "$tables/tab_s2_summary.tex", write replace
file write `fh' "\begin{tabular}{lrrrrrr|rrrr}" _n "\toprule" _n ///
    " & \multicolumn{6}{c|}{Replication} & \multicolumn{4}{c}{Published} \\" _n ///
    "Variable & Mean & SD & Min & Median & Max & N & Mean & SD & Median & Max \\" _n "\midrule" _n
forvalues i = 1/`=_N' {
    local row "`=label[`i']'"
    foreach s in mean sd min median max {
        local row "`row' & `=strtrim(string(`s'[`i'], "%12.2f"))'"
    }
    local row "`row' & `=string(N[`i'], "%9.0f")'"
    foreach s in mean_pub sd_pub median_pub max_pub {
        local row "`row' & `=strtrim(string(`s'[`i'], "%12.2f"))'"
    }
    file write `fh' "`row' \\" _n
}
file write `fh' "\bottomrule" _n "\end{tabular}" _n
file close `fh'
