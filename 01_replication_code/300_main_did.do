*==============================================================================
* 300_main_did.do
* Main result: Table S4 and Figure 1. Region and country-month fixed effects,
* SE clustered by region; treatment IHS(US aid per 1,000) x Post.
*
*   In : $build/analysis_adm1_month.dta
*   Out: $checks/results_300.dta/.csv, $tables/tab_s4_main.tex,
*        $figures/fig1_did.pdf/.png
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/analysis_adm1_month.dta", clear
generate double x_us = ihs_us * post

res_open 300
run_grid, table(S4) regs(x_us)
res_close

write_tab, results(300) table(S4) file(tab_s4_main) terms(x_us) ///
    labels(`""IHS(US aid p.c.) $\times$ Post""')

*------------------------------- Figure 1 -------------------------------------
use "$checks/results_300.dta", clear
generate y = cond(panel == "inc", 3, cond(panel == "cnt", 2, 1))
generate double l95 = b - 1.96 * se
generate double h95 = b + 1.96 * se
generate double l90 = b - 1.645 * se
generate double h90 = b + 1.645 * se
local A "All types of conflict"
local B "Battle"
local C "Protest and riot"
local D "Violence against civilians"
local k = 0
foreach o in all bat pr vac {
    local ++k
    local L : word `k' of A B C D
    twoway (rcap l95 h95 y if outcome == "`o'", horizontal lcolor(gs8)) ///
           (rspike l90 h90 y if outcome == "`o'", horizontal lwidth(thick) lcolor(gs4)) ///
           (scatter y b if outcome == "`o'" & panel == "inc", msymbol(D) mcolor("214 39 110")) ///
           (scatter y b if outcome == "`o'" & panel == "cnt", msymbol(O) mcolor("44 160 44")) ///
           (scatter y b if outcome == "`o'" & panel == "dth", msymbol(T) mcolor("140 86 75")), ///
        xline(0, lcolor(black)) xscale(range(-0.01 0.03)) xlabel(-.01(.01).03) ///
        ylabel(3 "Incidence" 2 "Counts" 1 "Deaths", angle(0) labsize(small)) yscale(range(0.5 3.5)) ///
        ytitle("") xtitle("") title("`L'. ``L''", size(medsmall)) legend(off) $gopts name(f1_`o', replace) nodraw
}
graph combine f1_all f1_bat f1_pr f1_vac, cols(2) $gopts ///
    note("Markers: point estimates; thick lines: 90% CI; whiskers: 95% CI. ADM1 and country-month FE; SE clustered by ADM1.", size(vsmall))
graph export "$figures/fig1_did.pdf", replace
graph export "$figures/fig1_did.png", replace width(2000)
