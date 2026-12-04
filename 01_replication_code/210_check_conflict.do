*==============================================================================
* 210_check_conflict.do
* Tests the ambiguous ACLED choices against Table S2: rebuilds the outcome
* panel for each week-to-month rule (D01) and each definition of "all events"
* (D03) and compares the summary statistics with the published ones.
*
*   In : $build/acled_weekly_gid.dta, $code/inputs/published_table_s2.csv
*   Out: $checks/210_conflict_rules.csv, $tables/check_conflict_rules.tex
*   Decisions tested: D01, D02, D03, D04
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import delimited using "$code/inputs/published_table_s2.csv", varnames(1) clear
keep if regexm(var, "^(n|d|inc)_")
tempfile pub
save `pub'

import delimited using "$code/inputs/published_coefficients.csv", varnames(1) clear stringcols(1 2 3 4)
keep if table == "S4"
tempfile pubS4
save `pubS4'

local vars "n_all n_bat n_pr n_vac d_all d_bat d_pr d_vac inc_all inc_bat inc_pr inc_vac"
tempname fh fc
postfile `fh' str8 rule str5 events str8 var double(mean sd max) using "$checks/_rules.dta", replace
postfile `fc' str8 rule str5 events str4 panel str4 outcome double b using "$checks/_rules_s4.dta", replace
foreach rule in start mid end {
    foreach ev in all6 five {
        make_conflict_panel, rule(`rule') events(`ev')
        foreach v of local vars {
            quietly summarize `v'
            post `fh' ("`rule'") ("`ev'") ("`v'") (r(mean)) (r(sd)) (r(max))
        }
        * Table S4 under this rule: the sharper test
        quietly merge m:1 gid_1 using "$build/aid_exposure_adm1.dta", keepusing(ihs_us) assert(match) nogenerate
        quietly egen long gid = group(gid_1)
        quietly egen long cm  = group(gid_0 m)
        quietly generate double x_us = ihs_us * (m >= $post_start)
        foreach p in inc cnt dth {
            local pre = cond("`p'" == "inc", "inc_", cond("`p'" == "cnt", "ihs_cnt_", "ihs_dth_"))
            foreach o of global outcomes {
                quietly reghdfe `pre'`o' x_us, absorb(gid cm) vce(cluster gid)
                post `fc' ("`rule'") ("`ev'") ("`p'") ("`o'") (_b[x_us])
            }
        }
    }
}
postclose `fh'
postclose `fc'

use "$checks/_rules_s4.dta", clear
erase "$checks/_rules_s4.dta"
merge m:1 panel outcome using `pubS4', keep(match) nogenerate
generate double absdiff = abs(b - b_pub)
generate byte exact = absdiff <= 0.0005 + 1e-9
collapse (mean) s4_absdiff = absdiff s4_exact = exact, by(rule events)
tempfile s4
save `s4'

use "$checks/_rules.dta", clear
erase "$checks/_rules.dta"
merge m:1 var using `pub', keep(match) nogenerate
generate double dev_mean = abs(mean - mean_pub) / mean_pub
generate double dev_sd   = abs(sd - sd_pub) / sd_pub
generate double dev_max  = abs(max - max_pub) / max_pub
export delimited rule events var label mean sd max mean_pub sd_pub max_pub dev_* ///
    using "$checks/210_conflict_rules.csv", replace

* Summary by rule: deviation from Table S2 and from the Table S4 coefficients
collapse (mean) dev_mean dev_sd dev_max, by(rule events)
merge 1:1 rule events using `s4', assert(match) nogenerate
gsort s4_absdiff
list, clean noobs
export delimited using "$checks/210_conflict_rules_summary.csv", replace
file open `fh' using "$tables/check_conflict_rules.tex", write replace
file write `fh' "\begin{tabular}{llrrrrr}" _n "\toprule" _n ///
    " & & \multicolumn{3}{c}{Mean abs.\ dev.\ from Table S2 (\%)} & \multicolumn{2}{c}{Table S4 coefficients} \\" _n ///
    "Week-to-month rule & All events & Means & SDs & Maxima & Mean abs. diff. & Exact (\%) \\" _n "\midrule" _n
forvalues i = 1/`=_N' {
    local r = cond(rule[`i'] == "start", "First day (Saturday)", cond(rule[`i'] == "mid", "Middle day (Tuesday)", "Last day (Friday)"))
    local e = cond(events[`i'] == "all6", "6 types", "5 types")
    file write `fh' "`r' & `e' & `=string(100*dev_mean[`i'], "%5.1f")' & " ///
        "`=string(100*dev_sd[`i'], "%5.1f")' & `=string(100*dev_max[`i'], "%5.1f")' & " ///
        "`=string(s4_absdiff[`i'], "%6.4f")' & `=string(100*s4_exact[`i'], "%5.0f")' \\" _n
}
file write `fh' "\bottomrule" _n "\end{tabular}" _n
file close `fh'
