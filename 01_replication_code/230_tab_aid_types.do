*==============================================================================
* 230_tab_aid_types.do
* Table S23: US aid by type and OECD subcategory, 2017-2020 totals (project
* locations and USD millions), next to the published values.
*
*   In : $build/aid_types_s23.dta, $code/inputs/published_table_s23.csv
*   Out: $tables/tab_s23_aid_types.tex, $checks/230_table_s23_vs_published.csv
*   Decision tested: D13
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import delimited using "$code/inputs/published_table_s23.csv", varnames(1) clear stringcols(1 2)
tempfile pub
save `pub'

use "$build/aid_types_s23.dta", clear
generate double disb_musd = disb / 1e6
merge 1:1 cat subcat using `pub', nogenerate
foreach v in n disb_musd n_pub disb_musd_pub {
    replace `v' = 0 if missing(`v')
}
generate catorder = cond(cat == "gov", 1, cond(cat == "hum", 2, cond(cat == "ecodev", 3, 4)))
sort catorder subcat
export delimited cat subcat n disb_musd n_pub disb_musd_pub using "$checks/230_table_s23_vs_published.csv", replace

tempname fh
file open `fh' using "$tables/tab_s23_aid_types.tex", write replace
file write `fh' "\begin{tabular}{lrrrr}" _n "\toprule" _n ///
    " & \multicolumn{2}{c}{Replication} & \multicolumn{2}{c}{Published} \\" _n ///
    "Category / OECD subcategory & Locations & USD m & Locations & USD m \\" _n "\midrule" _n
foreach c in gov hum ecodev othtype {
    local cl = cond("`c'" == "gov", "Governance", cond("`c'" == "hum", "Humanitarian", ///
               cond("`c'" == "ecodev", "Econ. Development", "Other (residual)")))
    quietly summarize n if cat == "`c'"
    local a = r(sum)
    quietly summarize disb_musd if cat == "`c'"
    local b = r(sum)
    quietly summarize n_pub if cat == "`c'"
    local d = r(sum)
    quietly summarize disb_musd_pub if cat == "`c'"
    file write `fh' "\textbf{`cl'} & \textbf{`=string(`a', "%9.0fc")'} & \textbf{`=string(`b', "%9.1f")'} & " ///
        "\textbf{`=string(`d', "%9.0fc")'} & \textbf{`=string(r(sum), "%9.1f")'} \\" _n
    forvalues i = 1/`=_N' {
        if cat[`i'] != "`c'" continue
        file write `fh' "\quad `=subcat[`i']' & `=string(n[`i'], "%9.0fc")' & `=string(disb_musd[`i'], "%9.1f")' & " ///
            "`=string(n_pub[`i'], "%9.0fc")' & `=string(disb_musd_pub[`i'], "%9.1f")' \\" _n
    }
}
quietly summarize n
local a = r(sum)
quietly summarize disb_musd
local b = r(sum)
quietly summarize n_pub
local d = r(sum)
quietly summarize disb_musd_pub
file write `fh' "\midrule" _n "Total & `=string(`a', "%9.0fc")' & `=string(`b', "%9.1f")' & " ///
    "`=string(`d', "%9.0fc")' & `=string(r(sum), "%9.1f")' \\" _n "\bottomrule" _n "\end{tabular}" _n
file close `fh'
