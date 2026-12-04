*==============================================================================
* 165_build_aid_types.do
* US aid by type (Governance, Humanitarian, Economic development, Other), built
* from GODAD's project-location file by grouping OECD sector codes as in
* Table S23. Writes the Table S23 tabulation and region-level exposures.
*
*   In : $raw_godad/GODAD_projectlevel.csv
*        $build/_regions.dta, $build/_population.dta
*   Out: $build/aid_types_s23.dta    (category x subcategory: locations, USD)
*        $build/aid_types_adm1.dta   (870 rows: ihs_us_gov ihs_us_hum ihs_us_ecodev ihs_us_othtype)
*        $checks/165_types_vs_adm1_total.csv
*   Serves: Tables S2, S22, S23.   Decisions: D13 (mapping matches Table S23 exactly)
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import delimited using "$raw_godad/GODAD_projectlevel.csv", varnames(1) clear encoding(UTF-8) ///
    bindquote(strict) maxquotedrows(unlimited) stringcols(_all)
keep if donor == "United States"
keep donor gid_1 paymentyear sector_codes disb_loc_evensplit
generate double _d = real(disb_loc_evensplit)
drop disb_loc_evensplit
rename _d disb_loc_evensplit
destring paymentyear, replace force
keep if inrange(paymentyear, $exp_y0, $exp_y1)
merge m:1 gid_1 using "$build/_regions.dta", keep(match) nogenerate keepusing(gid_0)
replace disb_loc_evensplit = 0 if missing(disb_loc_evensplit)

* OECD sector code (3 digits) -> Table S23 subcategory and category
generate sector3 = real(substr(sector_codes, 1, 3))
generate str32 subcat = ""
replace subcat = "I.1 Education"              if inrange(sector3, 110, 114)
replace subcat = "I.2 Health"                 if inrange(sector3, 120, 123)
replace subcat = "I.3 Pop./Repro. Health"     if sector3 == 130
replace subcat = "I.4 Water/Sanitation"       if sector3 == 140
replace subcat = "I.5 Govt and Civil Society" if inlist(sector3, 150, 151, 152)
replace subcat = "I.6 Other Social Infra."    if sector3 == 160
replace subcat = "II Economic Infrastructure" if inrange(sector3, 210, 250)
replace subcat = "III Production Sectors"     if inrange(sector3, 310, 332)
replace subcat = "IV Multi-Sector"            if inrange(sector3, 400, 430)
replace subcat = "VI Food Aid"                if sector3 == 520
replace subcat = "VIII Emergency Response"    if inrange(sector3, 700, 740)
replace subcat = "IX Unallocated"             if sector3 >= 900
replace subcat = "VI Other Commodity Aid"     if inlist(sector3, 510, 530)
replace subcat = "VII Debt"                   if sector3 == 600
replace subcat = "Missing sector"             if subcat == ""

generate str14 cat = "othtype"
replace cat = "gov"    if inlist(subcat, "I.5 Govt and Civil Society", "I.6 Other Social Infra.")
replace cat = "hum"    if inlist(subcat, "VI Food Aid", "VIII Emergency Response")
replace cat = "ecodev" if inlist(subcat, "II Economic Infrastructure", "III Production Sectors")

* Table S23 tabulation (project locations and USD, 2017-2020 totals)
preserve
generate n = 1
collapse (sum) n disb = disb_loc_evensplit, by(cat subcat)
save "$build/aid_types_s23.dta", replace
restore

* Region exposures: average yearly disbursements by type, per 1,000 people
collapse (sum) disb = disb_loc_evensplit, by(gid_1 cat)
replace disb = disb / ($exp_y1 - $exp_y0 + 1)
reshape wide disb, i(gid_1) j(cat) string
merge 1:1 gid_1 using "$build/_regions.dta", nogenerate keepusing(gid_0)
merge 1:1 gid_1 using "$build/_population.dta", assert(match) nogenerate
foreach c in gov hum ecodev othtype {
    capture confirm variable disb`c'
    if _rc generate double disb`c' = 0
    replace disb`c' = 0 if missing(disb`c')
    generate double us_pc_`c' = cond(disb`c' == 0, 0, disb`c' / pop_$pop_product * 1000)
    generate double ihs_us_`c' = asinh(us_pc_`c')
}

* Consistency with GODAD's ADM1 totals (USA_disb) used for the main treatment
generate double types_total = disbgov + disbhum + disbecodev + disbothtype
merge 1:1 gid_1 using "$build/aid_exposure_adm1.dta", keepusing(us_lvl) assert(match) nogenerate
generate double gap = types_total - us_lvl
quietly summarize gap
display as result "Types total vs ADM1 USA_disb: max abs gap = " %12.2f max(abs(r(min)), abs(r(max)))
preserve
keep gid_1 types_total us_lvl gap
export delimited using "$checks/165_types_vs_adm1_total.csv", replace
restore

keep gid_1 ihs_us_gov ihs_us_hum ihs_us_ecodev ihs_us_othtype us_pc_gov us_pc_hum us_pc_ecodev us_pc_othtype
isid gid_1
assert _N == $n_regions
save "$build/aid_types_adm1.dta", replace
