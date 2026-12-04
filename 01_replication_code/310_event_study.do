*==============================================================================
* 310_event_study.do
* Event studies (t = -11..9, reference January 2025): Figure 2 (counts, treated
* = above p75), Figures S1 (incidence), S2 (deaths), S3 (counts, treated = any
* US aid), S4 (Figure 2 with numbered blocks) and Table S9 (block differences).
*
*   In : $build/analysis_adm1_month.dta
*   Out: $checks/results_310.dta/.csv, $tables/tab_s9_blocks.tex,
*        $figures/fig2_es_counts, figS1_es_incidence, figS2_es_deaths, figS3_es_counts_any (.pdf/.png)
*   Decisions: D21 (block boundaries)
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

use "$build/analysis_adm1_month.dta", clear

local t_inc_all "Any ACLED event"
local t_inc_bat "Any Battle"
local t_inc_pr  "Any Protest/Riot"
local t_inc_vac "Any VAC"
local t_cnt_all "IHS(Total event counts)"
local t_cnt_bat "IHS(event counts Battles)"
local t_cnt_pr  "IHS(Protest/Riots)"
local t_cnt_vac "IHS(event counts VAC)"
local t_dth_all "IHS(Total Fatalities)"
local t_dth_bat "IHS(fatalities Battles)"
local t_dth_pr  "IHS(Protest/Riot Fatalities)"
local t_dth_vac "IHS(fatalities VAC)"

res_open 310
* Treated = above the 75th percentile of US aid per 1,000
foreach p in inc cnt dth {
    local pre = cond("`p'" == "inc", "inc_", cond("`p'" == "cnt", "ihs_cnt_", "ihs_dth_"))
    local k = 0
    foreach o of global outcomes {
        local ++k
        local L : word `k' of A B C D
        es_run, y(`pre'`o') treat(treat_p75) table(ES_p75) panel(`p') outcome(`o') ///
            gname(es_`p'_`o') title("`L'. `t_`p'_`o''")
    }
}
* Treated = any US aid (Figure S3)
local k = 0
foreach o of global outcomes {
    local ++k
    local L : word `k' of A B C D
    es_run, y(ihs_cnt_`o') treat(treat_any) table(ES_any) panel(cnt) outcome(`o') ///
        gname(es_any_`o') title("`L'. `t_cnt_`o''")
}
res_close

local win "Window: 2024m3-2025m11"
foreach f in "cnt fig2_es_counts Incidence Counts|p75" "inc figS1_es_incidence Incidence|p75" ///
             "dth figS2_es_deaths Intensity (Deaths)|p75" "any figS3_es_counts_any Incidence Counts|0" {
    gettoken p rest : f
    gettoken file rest : rest
    gettoken ttl thr : rest, parse("|")
    local thr = subinstr("`thr'", "|", "", .)
    local tr = cond("`thr'" == "p75", "Treated: USAID p.c. > p75", "Treated: USAID p.c. > 0")
    graph combine es_`p'_all es_`p'_bat es_`p'_pr es_`p'_vac, cols(2) $gopts ///
        title("Outcome: `=strtrim("`ttl'")' (ADM1)", size(medsmall)) subtitle("`tr' | `win'", size(small))
    graph export "$figures/`file'.pdf", replace
    graph export "$figures/`file'.png", replace width(2000)
}

*------------------------------- Table S9 -------------------------------------
use "$checks/results_310.dta", clear
keep if table == "ES_p75" & panel == "cnt" & strpos(term, "v") > 0
tempname fh
file open `fh' using "$tables/tab_s9_blocks.tex", write replace
file write `fh' "\begin{tabular}{lrrrrr}" _n "\toprule" _n ///
    " & Diff & SE & p-value & Low95 & High95 \\" _n
local k = 0
foreach o of global outcomes {
    local ++k
    local L : word `k' of A B C D
    local nm = cond("`o'" == "all", "Total Counts", cond("`o'" == "bat", "Battle Counts", ///
               cond("`o'" == "pr", "Protest/Riot Counts", "VAC Counts")))
    file write `fh' "\midrule" _n "\multicolumn{6}{l}{\textit{Panel `L': `nm'}} \\" _n
    foreach d in B2vB1 B3vB2 B3vB1 B4vB3 B5vB3 B6vB3 {
        quietly summarize b if outcome == "`o'" & term == "`d'", meanonly
        local b = r(mean)
        quietly summarize se if outcome == "`o'" & term == "`d'", meanonly
        local se = r(mean)
        quietly summarize p if outcome == "`o'" & term == "`d'", meanonly
        local p = r(mean)
        fmt_coef `b' `p'
        local lab = subinstr("`d'", "v", " vs.\ ", 1)
        file write `fh' "`lab' & `r(s)' & `=string(`se', "%5.3f")' & `=string(`p', "%5.3f")' & " ///
            "`=string(`b' - 1.96*`se', "%6.3f")' & `=string(`b' + 1.96*`se', "%6.3f")' \\" _n
    }
}
file write `fh' "\bottomrule" _n "\end{tabular}" _n
file close `fh'
