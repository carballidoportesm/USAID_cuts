*==============================================================================
* _progs.do
* Helper programs shared by the 2xx/3xx scripts:
*   res_open / res_post_reg / res_post / res_close   store estimates in
*       $checks/results_<name>.dta (+ .csv), one row per coefficient
*   run_grid      the paper's 3 x 4 grid: {incidence, counts, deaths} x
*                 {all, battles, protests/riots, VAC}, one reghdfe per cell
*   write_tab     writes a results table as a LaTeX tabular in the paper's layout
*   es_run        event study (t = -11..9, ref. t = -1) with block averages,
*                 Post - Pre difference, block differences and a panel graph
*   make_conflict_panel   ACLED weekly rows -> region-month outcome panel
* Loaded by master.do and by every numbered script (idempotent).
*==============================================================================

*------------------------------ Result storage --------------------------------
capture program drop res_open
program define res_open
    args name
    capture postclose resh
    postfile resh str16 table str8 panel str16 term str10 outcome ///
        double(b se p) long N using "$checks/results_`name'.dta", replace
    global RESNAME "`name'"
end

capture program drop res_post
program define res_post
    * res_post table panel term outcome b se p N
    args table panel term outcome b se p N
    post resh ("`table'") ("`panel'") ("`term'") ("`outcome'") (`b') (`se') (`p') (`N')
end

capture program drop res_post_reg
program define res_post_reg
    * Posts the coefficients `terms' of the last regression, stored under `names'
    syntax , table(string) panel(string) outcome(string) terms(string) [names(string)]
    if "`names'" == "" local names "`terms'"
    local k = 0
    foreach t of local terms {
        local ++k
        local nm : word `k' of `names'
        local b  = _b[`t']
        local se = _se[`t']
        local p  = 2 * ttail(e(df_r), abs(`b' / `se'))
        post resh ("`table'") ("`panel'") ("`nm'") ("`outcome'") (`b') (`se') (`p') (e(N))
    }
end

capture program drop res_close
program define res_close
    postclose resh
    preserve
    use "$checks/results_$RESNAME.dta", clear
    export delimited using "$checks/results_$RESNAME.csv", replace
    restore
end

*------------------------------ Regression grid -------------------------------
capture program drop run_grid
program define run_grid
    * One reghdfe per panel x outcome; dependent variable = <prefix><outcome>.
    *   regs()    regressors;  terms()/names(): which to store and under what name
    *   dep()     prefixes parallel to panels() ("none" = outcome is the variable)
    *   cond()    sample restriction, e.g. "if !capital"
    syntax , table(string) regs(string) [terms(string) names(string) absorb(string) ///
        cluster(string) cond(string) panels(string) outcomes(string) dep(string)]
    if "`terms'"    == "" local terms    "`regs'"
    if "`absorb'"   == "" local absorb   "gid cm"
    if "`cluster'"  == "" local cluster  "gid"
    if "`panels'"   == "" local panels   "inc cnt dth"
    if "`outcomes'" == "" local outcomes "$outcomes"
    if "`dep'"      == "" local dep      "inc_ ihs_cnt_ ihs_dth_"
    local k = 0
    foreach p of local panels {
        local ++k
        local pre : word `k' of `dep'
        foreach o of local outcomes {
            local y = cond("`pre'" == "none", "`o'", "`pre'`o'")
            quietly reghdfe `y' `regs' `cond', absorb(`absorb') vce(cluster `cluster')
            res_post_reg, table(`table') panel(`p') outcome(`o') terms(`terms') names(`names')
        }
    }
end

*------------------------------ LaTeX tables ----------------------------------
capture program drop fmt_coef
program define fmt_coef, rclass
    args b p
    local s = strtrim(string(`b', "%9.3f"))
    if `p' < 0.01      local s "`s'\sym{***}"
    else if `p' < 0.05 local s "`s'\sym{**}"
    else if `p' < 0.10 local s "`s'\sym{*}"
    return local s "`s'"
end

capture program drop write_tab
program define write_tab
    * Writes $tables/<file>.tex from $checks/results_<results>.dta.
    *   terms()/labels()   rows (stored term names / LaTeX labels, labels quoted)
    *   pval()             term holding a Wald p-value, shown under each panel
    *   fe()               quoted list of FE rows marked "Yes"; cluster() a final row
    syntax , results(string) table(string) file(string) terms(string) labels(string) ///
        [panels(string) outcomes(string) collabels(string) fe(string) ///
         cluster(string) pval(string) pvallabel(string) nlabel(string)]
    if "`panels'"   == "" local panels   "inc cnt dth"
    if "`outcomes'" == "" local outcomes "$outcomes"
    if `"`collabels'"' == "" local collabels `""$lab_all" "$lab_bat" "$lab_pr" "$lab_vac""'
    if `"`fe'"' == "" local fe `""ADM1 FE" "Country-Month FE""'
    if "`pvallabel'" == "" local pvallabel "High = Low (p-val)"
    if "`nlabel'" == "" local nlabel "N"
    local nc : word count `outcomes'

    preserve
    use "$checks/results_`results'.dta", clear
    keep if table == "`table'"
    quietly count
    if r(N) == 0 {
        display as error "write_tab: no results for table `table'"
        exit 498
    }
    tempname fh
    file open `fh' using "$tables/`file'.tex", write replace
    file write `fh' "\begin{tabular}{l*{`nc'}{c}}" _n "\toprule" _n
    local hdr ""
    local num ""
    local clrest `"`collabels'"'
    forvalues j = 1/`nc' {
        gettoken cl clrest : clrest
        local cl : subinstr local cl `"""' "", all
        local hdr `"`hdr' & `cl'"'
        local num "`num' & (`j')"
    }
    file write `fh' `"`hdr' \\"' _n "`num' \\" _n

    foreach p of local panels {
        local ptitle = cond("`p'" == "inc", "Incidence", cond("`p'" == "cnt", "Incidence Counts", ///
                       cond("`p'" == "dth", "Intensity (Deaths)", "")))
        file write `fh' "\midrule" _n
        if "`ptitle'" != "" file write `fh' "\multicolumn{`=`nc'+1'}{l}{\textit{`ptitle'}} \\" _n
        local labrest `"`labels'"'
        foreach t of local terms {
            gettoken lab labrest : labrest
            local lab : subinstr local lab `"""' "", all
            local row1 `"`lab'"'
            local row2 ""
            foreach o of local outcomes {
                quietly summarize b if panel == "`p'" & term == "`t'" & outcome == "`o'", meanonly
                if r(N) == 0 {
                    local row1 `"`row1' & "'
                    local row2 "`row2' & "
                    continue
                }
                local b = r(mean)
                quietly summarize se if panel == "`p'" & term == "`t'" & outcome == "`o'", meanonly
                local se = r(mean)
                quietly summarize p if panel == "`p'" & term == "`t'" & outcome == "`o'", meanonly
                fmt_coef `b' `r(mean)'
                local row1 `"`row1' & `r(s)'"'
                local row2 "`row2' & (`=strtrim(string(`se', "%9.3f"))')"
            }
            file write `fh' `"`row1' \\"' _n `"`row2' \\"' _n
        }
        if "`pval'" != "" {
            local row "`pvallabel'"
            foreach o of local outcomes {
                quietly summarize b if panel == "`p'" & term == "`pval'" & outcome == "`o'", meanonly
                local row "`row' & `=strtrim(string(r(mean), "%9.3f"))'"
            }
            file write `fh' "`row' \\" _n
        }
    }
    file write `fh' "\midrule" _n
    quietly summarize N if N < ., meanonly
    local row "`nlabel'"
    forvalues j = 1/`nc' {
        local row "`row' & `=string(r(max), "%9.0f")'"
    }
    file write `fh' "`row' \\" _n
    foreach f of local fe {
        local row "`f'"
        forvalues j = 1/`nc' {
            local row "`row' & Yes"
        }
        file write `fh' "`row' \\" _n
    }
    if "`cluster'" != "" {
        local row "S.E. Cluster"
        forvalues j = 1/`nc' {
            local row "`row' & `cluster'"
        }
        file write `fh' "`row' \\" _n
    }
    file write `fh' "\bottomrule" _n "\end{tabular}" _n
    file close `fh'
    restore
end

*------------------------------ Event study -----------------------------------
* Blocks read off Fig. S1/S4 (open decision D21): B3 contains the reference t = -1.
global es_blocks "-11 -8 | -7 -5 | -4 -1 | 0 2 | 3 5 | 6 9"

capture program drop es_name
program define es_name, rclass
    args t
    return local s = cond(`t' < 0, "_es_m" + string(abs(`t')), "_es_p" + string(`t'))
end

capture program drop es_run
program define es_run
    * Event study of y on treat x event-time dummies (ref. t = -1), region and
    * country-month FE, SE clustered by region. Stores coefficients (term t_m11 ...
    * t_p9), block means (B1-B6), block differences (B2vB1 ... B6vB3) and the
    * Post - Pre difference (postpre) under table(), and draws graph name(gname).
    syntax , y(varname) treat(varname) table(string) panel(string) outcome(string) ///
        gname(string) [title(string)]
    capture drop _es_*
    forvalues t = -11/9 {
        if `t' == -1 continue
        es_name `t'
        quietly generate byte `r(s)' = `treat' * (et == `t')
    }
    quietly reghdfe `y' _es_*, absorb(gid cm) vce(cluster gid)
    local df = e(df_r)
    local N  = e(N)
    local z95 = invttail(`df', 0.025)
    local z90 = invttail(`df', 0.05)

    * per-period coefficients
    tempname C
    matrix `C' = J(21, 3, .)
    local i = 0
    forvalues t = -11/9 {
        local ++i
        matrix `C'[`i', 1] = `t'
        if `t' == -1 {
            matrix `C'[`i', 2] = 0
            matrix `C'[`i', 3] = 0
            continue
        }
        es_name `t'
        local nm "`r(s)'"
        matrix `C'[`i', 2] = _b[`nm']
        matrix `C'[`i', 3] = _se[`nm']
        local tn = cond(`t' < 0, "t_m" + string(abs(`t')), "t_p" + string(`t'))
        local p = 2 * ttail(`df', abs(_b[`nm'] / _se[`nm']))
        res_post `table' `panel' `tn' `outcome' `=_b[`nm']' `=_se[`nm']' `p' `N'
    }

    * block means: sum of coefficients / block length (t = -1 counts as 0)
    tempname B
    matrix `B' = J(6, 7, .)
    local blocks "$es_blocks"
    forvalues k = 1/6 {
        gettoken blk blocks : blocks, parse("|")
        if "`blk'" == "|" gettoken blk blocks : blocks, parse("|")
        local a : word 1 of `blk'
        local z : word 2 of `blk'
        local expr ""
        forvalues t = `a'/`z' {
            if `t' == -1 continue
            es_name `t'
            local expr = cond("`expr'" == "", "_b[`r(s)']", "`expr' + _b[`r(s)']")
        }
        local len = `z' - `a' + 1
        local mexpr`k' "(`expr')/`len'"
        quietly lincom `mexpr`k''
        local p = 2 * ttail(`df', abs(r(estimate) / r(se)))
        res_post `table' `panel' B`k' `outcome' `r(estimate)' `r(se)' `p' `N'
        matrix `B'[`k', 1] = `a'
        matrix `B'[`k', 2] = `z'
        matrix `B'[`k', 3] = r(estimate)
        matrix `B'[`k', 4] = r(estimate) - `z95' * r(se)
        matrix `B'[`k', 5] = r(estimate) + `z95' * r(se)
        matrix `B'[`k', 6] = r(estimate) - `z90' * r(se)
        matrix `B'[`k', 7] = r(estimate) + `z90' * r(se)
    }
    * block differences (Table S9)
    foreach pair in "2 1" "3 2" "3 1" "4 3" "5 3" "6 3" {
        local h : word 1 of `pair'
        local l : word 2 of `pair'
        quietly lincom `mexpr`h'' - `mexpr`l''
        local p = 2 * ttail(`df', abs(r(estimate) / r(se)))
        res_post `table' `panel' B`h'vB`l' `outcome' `r(estimate)' `r(se)' `p' `N'
    }
    * Post - Pre: mean of the 10 post coefficients - mean of the 11 pre (ref = 0)
    local post ""
    local pre ""
    forvalues t = -11/9 {
        if `t' == -1 continue
        es_name `t'
        if `t' >= 0 local post = cond("`post'" == "", "_b[`r(s)']", "`post' + _b[`r(s)']")
        else        local pre  = cond("`pre'"  == "", "_b[`r(s)']", "`pre' + _b[`r(s)']")
    }
    quietly lincom (`post')/10 - (`pre')/11
    local pp_b = r(estimate)
    local pp_se = r(se)
    local pp_p = 2 * ttail(`df', abs(r(estimate) / r(se)))
    res_post `table' `panel' postpre `outcome' `pp_b' `pp_se' `pp_p' `N'
    capture drop _es_*

    * graph
    preserve
    clear
    quietly svmat double `C', names(c)
    rename (c1 c2 c3) (t b se)
    generate double l95 = b - `z95' * se
    generate double h95 = b + `z95' * se
    tempfile coefs
    quietly save `coefs'
    clear
    quietly svmat double `B', names(k)
    generate blk = _n
    quietly expand 2
    bysort blk: generate double bx = cond(_n == 1, k1 - 0.4, k2 + 0.4)
    rename (k3 k4 k5 k6 k7) (bm bl95 bh95 bl90 bh90)
    quietly append using `coefs'
    local plots ""
    forvalues k = 1/6 {
        local c = cond(`k' <= 3, "$c_pre", "$c_post")
        local plots `"`plots' (rarea bh95 bl95 bx if blk == `k', color("`c'%12") lwidth(none))"'
        local plots `"`plots' (rarea bh90 bl90 bx if blk == `k', color("`c'%25") lwidth(none))"'
        local plots `"`plots' (line bm bx if blk == `k', lcolor("`c'") lpattern(dash))"'
    }
    local plots `"`plots' (rcap h95 l95 t if t < 0, lcolor("$c_pre")) (scatter b t if t < 0, mcolor("$c_pre") msize(small))"'
    local plots `"`plots' (rcap h95 l95 t if t >= 0, lcolor("$c_post")) (scatter b t if t >= 0, mcolor("$c_post") msize(small))"'
    local lo = `pp_b' - `z95' * `pp_se'
    local hi = `pp_b' + `z95' * `pp_se'
    local note = "Post - Pre (95% CI): " + strtrim(string(`pp_b', "%9.3f")) + " [" + ///
        strtrim(string(`lo', "%9.3f")) + ", " + strtrim(string(`hi', "%9.3f")) + "], p-value " + ///
        strtrim(string(`pp_p', "%9.3f"))
    twoway `plots', xline(-0.5, lcolor(black)) yline(0, lcolor(black)) legend(off) ///
        xlabel(-10(5)10) ylabel(, angle(0) labsize(small)) xtitle("Time to Event", size(small)) ytitle("Coefficient", size(small)) ///
        title("`title'", size(medsmall)) note("`note'", size(vsmall)) $gopts name(`gname', replace) nodraw
    restore
end

*------------------------------ Conflict panel --------------------------------
capture program drop make_conflict_panel
program define make_conflict_panel
    * Turns $build/acled_weekly_gid.dta into the 870 x 21 region-month panel.
    *   rule():  start | end | mid   month of a Saturday-Friday week (D01)
    *   events(): all6 | five        event types counted as "all events" (D03)
    syntax , rule(string) events(string)
    use "$build/acled_weekly_gid.dta", clear
    if "`rule'" == "start"    generate m = mofd(wk)
    else if "`rule'" == "end" generate m = mofd(wk + 6)
    else if "`rule'" == "mid" generate m = mofd(wk + 3)
    else {
        display as error "make_conflict_panel: unknown rule `rule'"
        exit 198
    }
    format m %tm
    keep if inrange(m, $win_start, $win_end)
    generate byte in_all = 1
    if "`events'" == "five" replace in_all = event_type != "Explosions/Remote violence"
    generate byte in_bat = event_type == "Battles"
    generate byte in_pr  = inlist(event_type, "Protests", "Riots")
    generate byte in_vac = event_type == "Violence against civilians"
    foreach g in all bat pr vac {
        generate double n_`g' = events * in_`g'
        generate double d_`g' = fatalities * in_`g'
    }
    collapse (sum) n_* d_*, by(gid_1 m)
    tempfile ev
    save `ev'

    * full grid: 870 regions x 21 months
    import delimited using "$spatial/regions_adm1.csv", varnames(1) clear encoding(UTF-8)
    keep gid_0 gid_1
    expand $n_months
    bysort gid_1: generate m = $win_start + _n - 1
    format m %tm
    merge 1:1 gid_1 m using `ev', keep(master match) nogenerate
    foreach g in all bat pr vac {
        replace n_`g' = 0 if missing(n_`g')
        replace d_`g' = 0 if missing(d_`g')
        generate byte   inc_`g'     = n_`g' > 0
        generate double ihs_cnt_`g' = asinh(n_`g')
        generate double ihs_dth_`g' = asinh(d_`g')
        generate double lcnt_`g'    = ln(1 + n_`g')
        generate double ldth_`g'    = ln(1 + d_`g')
    }
    assert _N == $n_regions * $n_months
end
