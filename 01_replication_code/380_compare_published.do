*==============================================================================
* 380_compare_published.do
* Compares every replicated coefficient with the published one (transcribed in
* inputs/published_coefficients.csv) and summarises the match by table.
*
*   In : $checks/results_{300,310,320,330,340,350,360}.dta (360 only once GDELT is in), $code/inputs/published_coefficients.csv
*   Out: $checks/380_coefficients_vs_published.csv, $tables/check_match_by_table.tex,
*        $figures/check_scatter_published.pdf/.png
* Match criteria: "exact" if our coefficient rounds to the published 3-decimal
* value (|diff| <= 0.0005); "close" if |diff| <= 0.002. Significance is compared
* at the 10% level, using t = b/se for the published values.
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

clear
foreach r in 300 310 320 330 340 350 360 {
    capture confirm file "$checks/results_`r'.dta"
    if !_rc append using "$checks/results_`r'.dta"
    else display as text "380: results_`r' not found (GDELT step skipped?); its table is left out."
}
* Table S9 = block differences of the main event study (counts, treated > p75)
replace table = "S9" if table == "ES_p75" & panel == "cnt" & strpos(term, "v") > 0
tempfile ours
save `ours'

levelsof table, local(have) clean
import delimited using "$code/inputs/published_coefficients.csv", varnames(1) clear stringcols(1 2 3 4)
generate byte _keep = 0
foreach t of local have {
    replace _keep = 1 if table == "`t'"
}
keep if _keep
drop _keep
merge 1:1 table panel term outcome using `ours', keep(master match)
quietly count if _merge == 1
if r(N) > 0 {
    display as error "Published coefficients without a replicated counterpart:"
    list table panel term outcome if _merge == 1, clean noobs
    exit 459
}
drop _merge
generate double diff     = b - b_pub
generate byte   exact    = abs(diff) <= 0.0005 + 1e-9
generate byte   close    = abs(diff) <= 0.002 + 1e-9
generate byte   samesign = sign(round(b, 0.001)) == sign(b_pub) | (round(b, 0.001) == 0 & b_pub == 0)
generate byte   sig_pub  = abs(b_pub / se_pub) >= 1.645 if se_pub > 0
generate byte   sig_ours = p < 0.10
generate byte   samesig  = sig_pub == sig_ours if !missing(sig_pub)
generate double se_ratio = se / se_pub if se_pub > 0
sort table panel term outcome
export delimited using "$checks/380_coefficients_vs_published.csv", replace

* Summary by table
generate tabnum = real(substr(table, 2, .))
preserve
collapse (count) n = b (mean) exact close samesign samesig (max) maxdiff = diff ///
    (median) se_ratio, by(table tabnum)
sort tabnum
tempname fh
file open `fh' using "$tables/check_match_by_table.tex", write replace
file write `fh' "\begin{tabular}{lrrrrrr}" _n "\toprule" _n ///
    "Table & Coefs. & Exact (\%) & Within 0.002 (\%) & Same sign (\%) & Same 10\% signif. (\%) & Median SE ratio \\" _n "\midrule" _n
forvalues i = 1/`=_N' {
    file write `fh' "`=table[`i']' & `=n[`i']' & `=string(100*exact[`i'], "%5.0f")' & " ///
        "`=string(100*close[`i'], "%5.0f")' & `=string(100*samesign[`i'], "%5.0f")' & " ///
        "`=string(100*samesig[`i'], "%5.0f")' & `=string(se_ratio[`i'], "%5.2f")' \\" _n
}
restore
quietly count
local N = r(N)
foreach v in exact close samesign samesig {
    quietly summarize `v'
    local m_`v' = string(100 * r(mean), "%5.0f")
}
quietly summarize se_ratio, detail
file write `fh' "\midrule" _n "All & `N' & `m_exact' & `m_close' & `m_samesign' & `m_samesig' & `=string(r(p50), "%5.2f")' \\" _n ///
    "\bottomrule" _n "\end{tabular}" _n
file close `fh'
display as result "Coefficients compared: `N'; exact `m_exact'%; within 0.002 `m_close'%; same sign `m_samesign'%."

* Headline numbers as LaTeX macros, \input by the report
quietly summarize close if inlist(table, "S4", "S5", "S6", "S7", "S16", "S17", "S18")
local m_core = string(100 * r(mean), "%5.0f")
quietly summarize exact if table == "S4"
local m_s4exact = string(100 * r(mean), "%5.0f")
file open `fh' using "$tables/num_match.tex", write replace
file write `fh' "\newcommand{\NumCoefs}{`N'}" _n "\newcommand{\PctExact}{`=strtrim("`m_exact'")'}" _n ///
    "\newcommand{\PctClose}{`=strtrim("`m_close'")'}" _n "\newcommand{\PctSign}{`=strtrim("`m_samesign'")'}" _n ///
    "\newcommand{\PctSig}{`=strtrim("`m_samesig'")'}" _n "\newcommand{\PctCoreClose}{`=strtrim("`m_core'")'}" _n ///
    "\newcommand{\PctSFourExact}{`=strtrim("`m_s4exact'")'}" _n
file close `fh'

* Scatter: replicated vs published coefficients
twoway (function y = x, range(-0.06 0.17) lcolor(gs10) lpattern(dash)) ///
       (scatter b b_pub if !inlist(table, "S19", "S20", "S9"), msize(small) mcolor(navy%60)) ///
       (scatter b b_pub if inlist(table, "S19", "S20", "S9"), msize(small) mcolor(cranberry%60)), ///
    xtitle("Published coefficient") ytitle("Replicated coefficient") ///
    legend(order(2 "Continuous treatment (S4-S18, S21-S25)" 3 "Binary/per-person/blocks (S9, S19, S20)") rows(2) size(small)) $gopts
graph export "$figures/check_scatter_published.pdf", replace
graph export "$figures/check_scatter_published.png", replace width(1600)
