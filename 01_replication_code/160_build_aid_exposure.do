*==============================================================================
* 160_build_aid_exposure.do
* Region-level aid exposure (one row per region): average yearly disbursements
* over 2017-2020 (constant 2014 USD) from GODAD's ADM1 file, per 1,000 people
* (2020 WorldPop), IHS-transformed; plus every alternative measure used in the
* robustness tables.
*
*   In : $raw_godad/GODAD_adm1.csv
*        $spatial/regions_adm1.csv, $spatial/population_adm1.csv
*   Out: $build/aid_exposure_adm1.dta   (870 rows, key gid_1)
*   Serves: treatment of every table; Tables S10-S11 (donors), S16-S20, Fig. S6
*   Decisions: D07, D08, D10, D11, D12, D14, D15
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

*--------------------------- GODAD ADM1, 2015-2020 ----------------------------
import delimited using "$raw_godad/GODAD_adm1.csv", varnames(1) clear encoding(UTF-8) asdouble
keep gid_0 gid_1 year usa_disb usa_disb_eco_split usa_disb_soc_split usa_disb_prod_split ///
     usa_disb_other_split wb_disb chn_comm fra_disb ger_disb gbr_disb
keep if inrange(year, 2015, $exp_y1)
merge m:1 gid_1 using "$build/_regions.dta", keep(match) nogenerate
foreach v of varlist usa_* wb_disb chn_comm fra_disb ger_disb gbr_disb {
    quietly replace `v' = 0 if missing(`v')           // D11: years without aid count as 0
}
assert _N == $n_regions * 6
generate double eu3_disb = fra_disb + ger_disb + gbr_disb   // D14: France + Germany + UK

* Average yearly amounts over the main window and over the Fig. S6 windows
foreach y0 in 2015 2016 2017 2018 2019 2020 {
    bysort gid_1: egen double us_lvl_y`y0' = mean(cond(year >= `y0', usa_disb, .))
}
keep if inrange(year, $exp_y0, $exp_y1)
collapse (mean) usa_disb usa_disb_eco_split usa_disb_soc_split usa_disb_prod_split ///
    usa_disb_other_split wb_disb chn_comm eu3_disb (firstnm) us_lvl_y*, by(gid_0 gid_1)
rename (usa_disb usa_disb_eco_split usa_disb_soc_split usa_disb_prod_split usa_disb_other_split ///
        wb_disb chn_comm eu3_disb) ///
       (us_lvl us_lvl_eco us_lvl_soc us_lvl_prod us_lvl_oth wb_lvl cn_lvl eu_lvl)
generate double nonus_lvl = wb_lvl + cn_lvl + eu_lvl

* D12 check: the four GODAD sector splits add up to the total
generate double _gap = abs(us_lvl_eco + us_lvl_soc + us_lvl_prod + us_lvl_oth - us_lvl)
quietly summarize _gap
assert r(max) < 100            // float rounding only (totals are in the 1e8 range)
drop _gap
assert reldif(us_lvl, us_lvl_y2017) < 1e-9

*--------------------------- Population and scaling ---------------------------
merge 1:1 gid_1 using "$build/_population.dta", assert(match) nogenerate
generate double pop = pop_$pop_product

* Aid per 1,000 people. Four uninhabited island regions have zero population in the
* constrained WorldPop product; they receive no US aid, so their per-capita aid is 0.
capture program drop percap
program define percap
    args newvar lvl popvar scale
    generate double `newvar' = cond(`lvl' == 0, 0, `lvl' / `popvar' * `scale')
end
quietly count if pop <= 0 & us_lvl != 0
assert r(N) == 0

percap us_pc        us_lvl     pop 1000
percap us_pc_classic us_lvl    pop_classic 1000
percap us_pc_r2025a  us_lvl    pop_r2025a 1000
percap us_pp        us_lvl     pop 1
foreach s in eco soc prod oth {
    percap us_pc_`s' us_lvl_`s' pop 1000
}
foreach d in wb cn eu nonus {
    percap `d'_pc `d'_lvl pop 1000
}
foreach y0 in 2015 2016 2017 2018 2019 2020 {
    percap us_pc_y`y0' us_lvl_y`y0' pop 1000
}

*--------------------------- Transformations ----------------------------------
generate double ihs_us     = asinh(us_pc)                  // main treatment
generate double ihs_us_lvl = asinh(us_lvl)                 // Table S18
generate double ihs_us_pp  = asinh(us_pp)                  // Table S20
generate double log_us     = ln(1 + us_pc)                 // Table S17
_pctile us_pc, p(99)
generate double us_pc_w = min(us_pc, r(r1))                // Table S16: winsorized at p99
generate double ihs_us_w = asinh(us_pc_w)
foreach s in eco soc prod oth {
    generate double ihs_us_`s' = asinh(us_pc_`s')          // Table S21
}
foreach d in wb cn eu nonus {
    generate double ihs_`d' = asinh(`d'_pc)                // Tables S10-S11
}
foreach y0 in 2015 2016 2017 2018 2019 2020 {
    generate double ihs_us_y`y0' = asinh(us_pc_y`y0')      // Fig. S6
}

* Binary treatments (D15: percentiles across the 870 regions, strict inequality)
_pctile us_pc, p(75)
scalar p75_pc = r(r1)
_pctile us_lvl, p(75)
scalar p75_lvl = r(r1)
generate byte treat_p75     = us_pc  > scalar(p75_pc)      // event studies, Table S19 A
generate byte treat_lvl_p75 = us_lvl > scalar(p75_lvl)     // Table S19 B
generate byte treat_any     = us_lvl > 0                   // Fig. S3, Table S19 C
summarize cn_pc, meanonly
generate byte china_high    = cn_pc > r(mean)              // Table S25 (above sample mean)
display as result "p75 of US aid per 1,000: " %9.2f scalar(p75_pc) ///
    "   p75 of US aid level: " %12.0f scalar(p75_lvl)

isid gid_1
assert _N == $n_regions
compress
save "$build/aid_exposure_adm1.dta", replace
