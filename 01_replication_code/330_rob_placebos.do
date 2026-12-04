*==============================================================================
* 330_rob_placebos.do
* Placebo tests: Tables S10 (other donors), S11 (pooled non-US donors), S12
* (extreme weather as outcome), S13 (heatwave control) and Figure S5 (random
* reshuffling of months).
*
* Figure S5 uses an exact shortcut instead of re-running reghdfe per draw. In a
* balanced panel with region and country-month FE, the FE residual of
* y_im is y_im - ybar_i - ybar_c(i)m + ybar_c(i), and that of a_i * s_m (a_i =
* IHS aid, s_m = placebo post dummy) is (a_i - abar_c)(s_m - 10/21). Hence
*   beta(S) = sum_{m in S} A_m / D,  A_m = sum_i (a_i - abar_c) ytilde_im,
* with D constant across draws. The script checks that this formula
* reproduces the reghdfe coefficient for the true post period.
*
*   In : $build/analysis_adm1_month.dta
*   Out: $checks/results_330.dta/.csv, $checks/330_placebo_draws.dta,
*        $tables/tab_s10_donors.tex, tab_s11_nonus.tex, tab_s12_weather.tex,
*        tab_s13_heatwave.tex, $figures/figS5_placebo_{inc,cnt,dth}.pdf/.png
*   Decisions: D14 (donor definitions), D19 (weather), D22 (placebo draws)
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/analysis_adm1_month.dta", clear
foreach v in us wb cn eu nonus {
    generate double x_`v' = ihs_`v' * post
}

res_open 330
run_grid, table(S10) regs(x_us x_wb x_cn x_eu) terms(x_us x_wb x_cn x_eu)
run_grid, table(S11) regs(x_us x_nonus)
run_grid, table(S12) regs(x_us) absorb(gid m) panels(wx) dep(none) ///
    outcomes(drought flood heatwave coldspell)
run_grid, table(S13) regs(x_us heatwave)

*------------------------- Figure S5: time reshuffle --------------------------
bysort cid: egen double abar = mean(ihs_us)        // balanced panel: equal weights
generate double adev = ihs_us - abar
generate double adev2 = adev^2
quietly summarize adev2 if et == 0
local D = r(sum) * (10 * (11/21)^2 + 11 * (10/21)^2)

tempfile draws
local first = 1
foreach p in inc cnt dth {
    local pre = cond("`p'" == "inc", "inc_", cond("`p'" == "cnt", "ihs_cnt_", "ihs_dth_"))
    foreach o of global outcomes {
        local y "`pre'`o'"
        quietly {
            bysort gid: egen double _yi  = mean(`y')
            bysort cm:  egen double _ycm = mean(`y')
            bysort cid: egen double _yc  = mean(`y')
            generate double _yt = `y' - _yi - _ycm + _yc
            generate double _A  = adev * _yt
        }
        preserve
        collapse (sum) A = _A, by(et)
        tempfile Am
        quietly save `Am'
        quietly summarize A if et >= 0
        scalar bt = r(sum) / `D'
        restore
        drop _yi _ycm _yc _yt _A
        * check the shortcut against reghdfe for the true post period
        quietly reghdfe `y' x_us, absorb(gid cm) vce(cluster gid)
        assert reldif(scalar(bt), _b[x_us]) < 1e-6
        * draws: a random permutation of the 21 month labels; post = the 10 months
        * that receive the labels Feb-Nov 2025 (a random 10-month subset)
        preserve
        clear
        set seed $seed
        quietly set obs `=$n_placebo * $n_months'
        generate draw = ceil(_n / $n_months)
        generate et = mod(_n - 1, $n_months) - 11
        generate double u = runiform()
        bysort draw (u): generate byte sel = _n > 11
        quietly merge m:1 et using `Am', assert(match) nogenerate
        collapse (sum) beta = A if sel, by(draw)
        replace beta = beta / `D'
        generate str3 panel = "`p'"
        generate str3 outcome = "`o'"
        generate double beta_true = scalar(bt)
        if !`first' append using `draws'
        save `draws', replace
        local first = 0
        quietly count if beta >= scalar(bt)
        local share_one = r(N) / _N
        quietly count if abs(beta) >= abs(scalar(bt))
        local share_two = r(N) / _N
        restore
        res_post FS5 `p' share_one `o' `share_one' . . $n_placebo
        res_post FS5 `p' share_two `o' `share_two' . . $n_placebo
    }
}
res_close

use `draws', clear
save "$checks/330_placebo_draws.dta", replace
local nm_inc "Any ACLED event|Any Battle|Any Protest/Riot|Any VAC"
local nm_cnt "IHS(Total event counts)|IHS(event counts Battles)|IHS(Protest/Riots)|IHS(event counts VAC)"
local nm_dth "IHS(Total Fatalities)|IHS(fatalities Battles)|IHS(Protest/Riot Fatalities)|IHS(fatalities VAC)"
foreach p in inc cnt dth {
    local names "`nm_`p''"
    foreach o of global outcomes {
        gettoken t names : names, parse("|")
        if "`t'" == "|" gettoken t names : names, parse("|")
        quietly summarize beta_true if panel == "`p'" & outcome == "`o'", meanonly
        local bt = r(mean)
        quietly count if panel == "`p'" & outcome == "`o'" & beta >= `bt'
        local sh = r(N) / $n_placebo
        twoway (kdensity beta if panel == "`p'" & outcome == "`o'", lcolor(dkgreen)), ///
            xline(`bt', lcolor(cranberry)) xtitle("Placebo coefficient", size(small)) ytitle("Density", size(small)) ///
            title("Placebo timing: `t'", size(medsmall)) note("Share more extreme than true effect: `=string(`sh', "%5.3f")'", size(vsmall)) ///
            legend(off) $gopts name(p_`p'_`o', replace) nodraw
    }
    graph combine p_`p'_all p_`p'_bat p_`p'_pr p_`p'_vac, cols(2) $gopts
    graph export "$figures/figS5_placebo_`p'.pdf", replace
    graph export "$figures/figS5_placebo_`p'.png", replace width(2000)
}

*------------------------------- Tables ---------------------------------------
write_tab, results(330) table(S10) file(tab_s10_donors) terms(x_wb x_cn x_eu) ///
    labels(`""IHS(WB p.c.) $\times$ Post" "IHS(CN p.c.) $\times$ Post" "IHS(European p.c.) $\times$ Post""')
write_tab, results(330) table(S11) file(tab_s11_nonus) terms(x_us x_nonus) ///
    labels(`""IHS(US aid p.c.) $\times$ Post" "IHS(non-US p.c.) $\times$ Post""')
write_tab, results(330) table(S12) file(tab_s12_weather) terms(x_us) panels(wx) ///
    outcomes(drought flood heatwave coldspell) collabels(`""ERA5: Drought" "ERA5: Flood" "ERA5: Heatwave" "ERA5: Coldspell""') ///
    labels(`""IHS(US aid p.c.) $\times$ Post""') fe(`""ADM1 FE" "Month FE""')
write_tab, results(330) table(S13) file(tab_s13_heatwave) terms(x_us heatwave) ///
    labels(`""IHS(US aid p.c.) $\times$ Post" "Heatwave""')
