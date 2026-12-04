*==============================================================================
* 180_build_institutions.do
* Country-level executive constraints from Polity V: average XCONST over
* 2000-2018 (special codes -66/-77/-88 treated as missing), countries missing
* more than half of the years excluded, and a High/Low split at the median of
* the country averages (Table S24 note).
*
*   In : $raw_polity (p5v2018.xls)
*   Out: $build/institutions_country.dta   (gid_0, xconst_avg, n_valid, high_xconst)
*   Serves: Tables S2 (Avg. Exc. Constraint), S24.   Decisions: D16, D17
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

import excel using "$raw_polity", firstrow clear
keep ccode country year xconst
keep if inrange(year, 2000, 2018) & inrange(ccode, 400, 699)

* Correlates of War codes -> ISO3 (African countries in Polity V)
generate str3 gid_0 = ""
local map "402 CPV 404 GNB 411 GNQ 420 GMB 432 MLI 433 SEN 434 BEN 435 MRT 436 NER 437 CIV 438 GIN 439 BFA 450 LBR 451 SLE 452 GHA 461 TGO 471 CMR 475 NGA 481 GAB 482 CAF 483 TCD 484 COG 490 COD 500 UGA 501 KEN 510 TZA 516 BDI 517 RWA 520 SOM 522 DJI 525 SSD 529 ETH 530 ETH 531 ERI 540 AGO 541 MOZ 551 ZMB 552 ZWE 553 MWI 560 ZAF 565 NAM 570 LSO 571 BWA 572 SWZ 580 MDG 581 COM 590 MUS 600 MAR 615 DZA 616 TUN 620 LBY 625 SDN 626 SDN 651 EGY"
while "`map'" != "" {
    gettoken cc map : map
    gettoken iso map : map
    quietly replace gid_0 = "`iso'" if ccode == `cc'
}
keep if gid_0 != ""

* Sudan appears as ccode 625 until 2011 and 626 ("Sudan-North") after: one row per year
replace xconst = . if !inrange(xconst, 1, 7)               // D17: -66/-77/-88 -> missing
collapse (mean) xconst, by(gid_0 year)
collapse (mean) xconst_avg = xconst (count) n_valid = xconst, by(gid_0)
generate byte excluded = n_valid < 19 / 2                  // more than half of 19 years missing
replace xconst_avg = . if excluded
summarize xconst_avg, detail
generate byte high_xconst = xconst_avg > r(p50) if !missing(xconst_avg)   // D16
list gid_0 xconst_avg n_valid excluded high_xconst, clean noobs
isid gid_0
save "$build/institutions_country.dta", replace
