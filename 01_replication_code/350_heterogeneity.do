*==============================================================================
* 350_heterogeneity.do
* Mechanisms and heterogeneity: Tables S21 (aid sectors), S22 (aid types),
* S24 (high vs low executive constraints) and S25 (high vs low Chinese aid).
*
*   In : $build/analysis_adm1_month.dta
*   Out: $checks/results_350.dta/.csv, $tables/tab_s21_sectors.tex,
*        tab_s22_types.tex, tab_s24_institutions.tex, tab_s25_china.tex
*   Decisions: D12, D13, D16, D17
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/analysis_adm1_month.dta", clear
foreach s in eco soc prod oth gov hum ecodev othtype {
    generate double x_`s' = ihs_us_`s' * post
}
generate double x_hi   = ihs_us * post * (high_xconst == 1) if !missing(high_xconst)
generate double x_lo   = ihs_us * post * (high_xconst == 0) if !missing(high_xconst)
generate double x_chhi = ihs_us * post * (china_high == 1)
generate double x_chlo = ihs_us * post * (china_high == 0)

res_open 350
run_grid, table(S21) regs(x_eco x_soc x_prod x_oth)
run_grid, table(S22) regs(x_ecodev x_gov x_hum x_othtype)

* Split-coefficient regressions with a Wald test of equality
foreach spec in "S24 x_hi x_lo" "S25 x_chhi x_chlo" {
    tokenize `spec'
    local cond = cond("`1'" == "S24", "if !missing(high_xconst)", "")
    foreach p in inc cnt dth {
        local pre = cond("`p'" == "inc", "inc_", cond("`p'" == "cnt", "ihs_cnt_", "ihs_dth_"))
        foreach o of global outcomes {
            quietly reghdfe `pre'`o' `2' `3' `cond', absorb(gid cm) vce(cluster gid)
            res_post_reg, table(`1') panel(`p') outcome(`o') terms(`2' `3')
            quietly test `2' = `3'
            res_post `1' `p' pval_eq `o' `r(p)' . . `e(N)'
        }
    }
}
res_close

write_tab, results(350) table(S21) file(tab_s21_sectors) terms(x_eco x_soc x_prod x_oth) ///
    labels(`""IHS(US aid p.c., ECO) $\times$ Post" "IHS(US aid p.c., SOC) $\times$ Post" "IHS(US aid p.c., PROD) $\times$ Post" "IHS(US aid p.c., Other) $\times$ Post""')
write_tab, results(350) table(S22) file(tab_s22_types) terms(x_ecodev x_gov x_hum x_othtype) ///
    labels(`""IHS(US aid p.c., ECODEV) $\times$ Post" "IHS(US aid p.c., GOV) $\times$ Post" "IHS(US aid p.c., HUM) $\times$ Post" "IHS(US aid p.c., Other) $\times$ Post""')
write_tab, results(350) table(S24) file(tab_s24_institutions) terms(x_hi x_lo) pval(pval_eq) ///
    labels(`""IHS(US aid p.c.) $\times$ Post (High exec. constraints)" "IHS(US aid p.c.) $\times$ Post (Low exec. constraints)""')
write_tab, results(350) table(S25) file(tab_s25_china) terms(x_chhi x_chlo) pval(pval_eq) ///
    labels(`""IHS(US aid p.c.) $\times$ Post (High China p.c.)" "IHS(US aid p.c.) $\times$ Post (Low China p.c.)""')
