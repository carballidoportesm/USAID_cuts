*==============================================================================
* 360_rob_gdelt.do
* Alternative event data: Table S14 (main specification with ACLED and GDELT
* outcomes) and Table S15 (summary statistics). The Sinai region with the
* extreme GDELT battle reporting is dropped (N = 18,249 = 18,270 - 21).
* Also compares GDELT construction choices with the published Table S15 (D20).
* Skipped, with a message, if the GDELT extract has not been processed.
*
*   In : $build/analysis_adm1_month.dta, $build/gdelt_adm1_month.dta,
*        $code/inputs/published_table_s15.csv
*   Out: $checks/results_360.dta/.csv, $tables/tab_s14_gdelt.tex, tab_s15_gdelt_summary.tex,
*        $tables/check_gdelt_choices.tex, $checks/360_gdelt_choices.csv
*   Decisions: D20
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

capture confirm file "$build/gdelt_adm1_month.dta"
if _rc {
    display as text "360_rob_gdelt.do: no GDELT data yet; skipping (see README_gdelt.md)."
    exit
}

*----------------------- D20: which construction matches S15 ------------------
import delimited using "$code/inputs/published_table_s15.csv", varnames(1) clear
tempfile pub
save `pub'
use "$build/analysis_adm1_month.dta", clear
merge 1:1 gid_1 m using "$build/gdelt_adm1_month.dta", assert(match) nogenerate
tempname fh
postfile `fh' str24 variant str14 var double(mean sd max) using "$checks/_gd.dta", replace
foreach drop in EGY.26_1 EGY.22_1 {
    foreach v in pr pr14 pr_nc pr14_nc bat bat_nc {
        quietly summarize g_n_`v' if gid_1 != "`drop'"
        local m = r(mean)
        local s = r(sd)
        local x = r(max)
        post `fh' ("drop `drop'") ("`v'") (`m') (`s') (`x')
    }
}
postclose `fh'
use "$checks/_gd.dta", clear
erase "$checks/_gd.dta"
generate str14 target = cond(substr(var, 1, 2) == "pr", "pr", "bat")
merge m:1 target using `pub', keep(match) nogenerate
generate double dev_mean = abs(mean - mean_pub) / mean_pub
export delimited using "$checks/360_gdelt_choices.csv", replace
file open `fh' using "$tables/check_gdelt_choices.tex", write replace
file write `fh' "\begin{tabular}{llrrrr}" _n "\toprule" _n ///
    "Region dropped & GDELT count & Mean & SD & Max & Published mean \\" _n "\midrule" _n
forvalues i = 1/`=_N' {
    local d = cond(strpos(variant[`i'], "26_1"), "North Sinai", "South Sinai")
    local lab = var[`i']
    local lab = subinstr("`lab'", "pr14", "Roots 14 (protest)", 1)
    local lab = subinstr("`lab'", "pr", "Roots 14+15 (protest)", 1)
    local lab = subinstr("`lab'", "bat", "Root 19 (fight)", 1)
    local lab = subinstr("`lab'", "_nc", ", no country-level points", 1)
    file write `fh' "`d' & `lab' & `=string(mean[`i'], "%9.2f")' & `=string(sd[`i'], "%9.2f")' & " ///
        "`=string(max[`i'], "%9.0f")' & `=string(mean_pub[`i'], "%9.2f")' \\" _n
}
file write `fh' "\bottomrule" _n "\end{tabular}" _n
file close `fh'

*------------------------------- Table S14 ------------------------------------
use "$build/analysis_adm1_month.dta", clear
merge 1:1 gid_1 m using "$build/gdelt_adm1_month.dta", assert(match) nogenerate
generate double x_us = ihs_us * post
drop if gid_1 == "$gdelt_drop"
assert _N == 18249
foreach o in pr bat {
    generate byte   inc_acl_`o'     = inc_`o'
    generate double ihs_cnt_acl_`o' = ihs_cnt_`o'
    generate double ihs_dth_acl_`o' = ihs_dth_`o'
}
* GDELT outcomes per the chosen construction ($gdelt_pr = "pr": roots 14 + 15)
generate byte   inc_gd_pr      = g_inc_$gdelt_pr
generate byte   inc_gd_bat     = g_inc_bat
generate double ihs_cnt_gd_pr  = g_ihs_cnt_$gdelt_pr
generate double ihs_cnt_gd_bat = g_ihs_cnt_bat

res_open 360
run_grid, table(S14) regs(x_us) outcomes(acl_pr acl_bat gd_pr gd_bat) panels(inc cnt)
run_grid, table(S14) regs(x_us) outcomes(acl_pr acl_bat) panels(dth) dep(ihs_dth_)
res_close
write_tab, results(360) table(S14) file(tab_s14_gdelt) terms(x_us) outcomes(acl_pr acl_bat gd_pr gd_bat) ///
    collabels(`""ACLED Protest/Riot" "ACLED Battle" "GDELT Protest/Demo/Rally" "GDELT Battle""') ///
    labels(`""IHS(US aid p.c.) $\times$ Post""')

*------------------------------- Table S15 ------------------------------------
generate double g_n_pr_main = g_n_$gdelt_pr
generate byte   g_inc_pr_main = g_inc_$gdelt_pr
local vars  "inc_bat inc_pr n_bat n_pr g_inc_pr_main g_n_pr_main g_inc_bat g_n_bat"
local labs `""ACLED: Any Battle" "ACLED: Any Protest/Riot" "ACLED: Battle Counts" "ACLED: Protest/Riot Counts" "GDELT: Any Protest/Demo/Rally" "GDELT: Protest/Demo/Rally Counts" "GDELT: Any Battle" "GDELT: Battle Counts""'
local pubm "0.15 0.32 1.21 1.44 0.37 5.66 0.53 24.05"
local pubs "0.35 0.47 6.48 4.89 0.48 24.20 0.50 83.87"
file open `fh' using "$tables/tab_s15_gdelt_summary.tex", write replace
file write `fh' "\begin{tabular}{lrrrrrr|rr}" _n "\toprule" _n ///
    " & \multicolumn{6}{c|}{Replication} & \multicolumn{2}{c}{Published} \\" _n ///
    "Variable & Mean & SD & Min & Median & Max & N & Mean & SD \\" _n "\midrule" _n
local k = 0
foreach v of local vars {
    local ++k
    gettoken lab labs : labs
    quietly summarize `v', detail
    file write `fh' "`lab' & `=string(r(mean), "%9.2f")' & `=string(r(sd), "%9.2f")' & " ///
        "`=string(r(min), "%9.2f")' & `=string(r(p50), "%9.2f")' & `=string(r(max), "%9.2f")' & " ///
        "`=string(r(N), "%9.0f")' & `: word `k' of `pubm'' & `: word `k' of `pubs'' \\" _n
}
file write `fh' "\bottomrule" _n "\end{tabular}" _n
file close `fh'
