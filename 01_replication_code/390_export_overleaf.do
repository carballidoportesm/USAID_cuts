*==============================================================================
* 390_export_overleaf.do
* Copies the generated tables (.tex) and figures (.pdf) to the Overleaf
* project, which \inputs them from 01.1_replication_outputs/.
*
*   In : every .tex in $tables and every .pdf in $figures
*   Out: the same files in $ol_out/tables and $ol_out/figures
*==============================================================================
if "$code" == "" do "C:/Users/matia/dev/USAID_cuts/01_replication_code/_config.do"

capture mkdir "$ol_out"
capture mkdir "$ol_out/tables"
capture mkdir "$ol_out/figures"
local n = 0
local tex : dir "$tables" files "*.tex"
foreach f of local tex {
    copy "$tables/`f'" "$ol_out/tables/`f'", replace
    local ++n
}
local pdf : dir "$figures" files "*.pdf"
foreach f of local pdf {
    copy "$figures/`f'" "$ol_out/figures/`f'", replace
    local ++n
}
display as result "Copied `n' files to $ol_out"
