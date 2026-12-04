*==============================================================================
* 320_rob_sample_inference.do
* Sample and inference robustness: Table S5 (capital regions dropped), Table S6
* (SE clustered by country), Table S7 (two post periods, country clusters).
* Table S8 (ADM2) is not replicated: it needs event-level ACLED data (D06).
*
*   In : $build/analysis_adm1_month.dta
*   Out: $checks/results_320.dta/.csv, $tables/tab_s5_nocapitals.tex,
*        tab_s6_cluster_country.tex, tab_s7_two_post.tex
*   Decisions: D18 (capital regions)
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/analysis_adm1_month.dta", clear
generate double x_us    = ihs_us * post
generate double x_post1 = ihs_us * post1
generate double x_post2 = ihs_us * post2
quietly count if !capital
assert r(N) == 17073                              // Table S5: N = 17,073 (57 capital regions)

res_open 320
run_grid, table(S5) regs(x_us) cond(if !capital)
run_grid, table(S6) regs(x_us) cluster(cid)
run_grid, table(S7) regs(x_post1 x_post2) cluster(cid)
res_close

local lab `""IHS(US aid p.c.) $\times$ Post""'
write_tab, results(320) table(S5) file(tab_s5_nocapitals) terms(x_us) labels(`lab')
write_tab, results(320) table(S6) file(tab_s6_cluster_country) terms(x_us) labels(`lab') cluster(ADM0)
write_tab, results(320) table(S7) file(tab_s7_two_post) terms(x_post1 x_post2) cluster(ADM0) ///
    labels(`""IHS(US aid p.c.) $\times$ Post1" "IHS(US aid p.c.) $\times$ Post2""')
