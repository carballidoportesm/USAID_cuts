*==============================================================================
* 340_rob_treatment_def.do
* Alternative treatment definitions: Tables S16 (winsorized), S17 (log(1+x),
* log outcomes), S18 (aid levels), S19 (binary treatments), S20 (aid per person)
* and Figure S6 (alternative exposure windows).
*
*   In : $build/analysis_adm1_month.dta
*   Out: $checks/results_340.dta/.csv, $tables/tab_s16_winsor.tex, tab_s17_log.tex,
*        tab_s18_levels.tex, tab_s19_binary.tex, tab_s20_perperson.tex,
*        $figures/figS6_windows_{inc,cnt,dth}.pdf/.png
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/analysis_adm1_month.dta", clear
generate double x_usw = ihs_us_w   * post
generate double x_log = log_us     * post
generate double x_lvl = ihs_us_lvl * post
generate double x_pp  = ihs_us_pp  * post
generate double x_bin = .

res_open 340
run_grid, table(S16) regs(x_usw)
run_grid, table(S17) regs(x_log) dep(inc_ lcnt_ ldth_)
run_grid, table(S18) regs(x_lvl)
foreach b in "p75pc treat_p75" "p75lvl treat_lvl_p75" "any treat_any" {
    gettoken nm v : b
    quietly replace x_bin = `v' * post
    run_grid, table(S19) regs(x_bin) names(`nm')
}
run_grid, table(S20) regs(x_pp)
foreach y0 in 2015 2016 2017 2018 2019 2020 {
    capture drop x_win
    generate double x_win = ihs_us_y`y0' * post
    run_grid, table(FS6_`y0') regs(x_win)
}
res_close

write_tab, results(340) table(S16) file(tab_s16_winsor) terms(x_usw) ///
    labels(`""IHS(US aid p.c. Wins.) $\times$ Post""')
write_tab, results(340) table(S17) file(tab_s17_log) terms(x_log) ///
    labels(`""log(US aid p.c.) $\times$ Post""')
write_tab, results(340) table(S18) file(tab_s18_levels) terms(x_lvl) ///
    labels(`""IHS(US aid level) $\times$ Post""')
write_tab, results(340) table(S19) file(tab_s19_binary) terms(p75pc p75lvl any) ///
    labels(`""1[US aid p.c. $>$ p75] $\times$ Post" "1[US aid level $>$ p75] $\times$ Post" "1[US aid $>$ 0] $\times$ Post""')
write_tab, results(340) table(S20) file(tab_s20_perperson) terms(x_pp) ///
    labels(`""IHS(US aid p.p.) $\times$ Post""')

*------------------------------- Figure S6 ------------------------------------
use "$checks/results_340.dta", clear
keep if substr(table, 1, 4) == "FS6_"
generate y0 = real(substr(table, 5, 4))
generate xpos = y0 - 2014                    // 1 = 2015-20 ... 6 = 2020 only
generate double l95 = b - 1.96 * se
generate double h95 = b + 1.96 * se
local t_all "All events"
local t_bat "Battles"
local t_pr  "Protests and riots"
local t_vac "Violence against civilians"
foreach p in inc cnt dth {
    local k = 0
    foreach o of global outcomes {
        local ++k
        local L : word `k' of A B C D
        twoway (rcap l95 h95 xpos if panel == "`p'" & outcome == "`o'", lcolor(gs7)) ///
               (scatter b xpos if panel == "`p'" & outcome == "`o'" & y0 != 2017, mcolor(navy)) ///
               (scatter b xpos if panel == "`p'" & outcome == "`o'" & y0 == 2017, mcolor(cranberry) msymbol(D)), ///
            yline(0, lcolor(black)) xlabel(1 "15-20" 2 "16-20" 3 "17-20" 4 "18-20" 5 "19-20" 6 "20", labsize(small)) ///
            xtitle("Exposure window", size(small)) ytitle("Coefficient", size(small)) ///
            title("`L'. `t_`o''", size(medsmall)) legend(off) $gopts name(w_`p'_`o', replace) nodraw
    }
    local ttl = cond("`p'" == "inc", "Incidence", cond("`p'" == "cnt", "Incidence counts", "Intensity (deaths)"))
    graph combine w_`p'_all w_`p'_bat w_`p'_pr w_`p'_vac, cols(2) $gopts title("`ttl'", size(medsmall)) ///
        note("Red diamond: main window (2017-2020). Whiskers: 95% CI.", size(vsmall))
    graph export "$figures/figS6_windows_`p'.pdf", replace
    graph export "$figures/figS6_windows_`p'.png", replace width(2000)
}
