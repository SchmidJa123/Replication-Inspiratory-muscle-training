****************************************************************************************************
*                                                                                                  *
*                         REPRODUCTION OF THE MAIN CLAIMS OF THE ABSTRACT                          *
*                                                                                                  *
****************************************************************************************************

* The abstract makes four separable assertions. This file reproduces each from the deposited data.
*
*   A1  Against sham at week 4, stable IMT improved diaphragmatic thickness, respiratory function,
*       TIS and TUG.
*   A2  Unstable IMT improved those same outcomes, and additionally 6MWD, Stroke Impact Scale and
*       centre-of-pressure measures.
*   A3  Unstable IMT's benefits were "typically with about 50% greater magnitude".
*   A4  "Many of the benefits of stable IMT and most of the benefits of unstable IMT were
*       maintained at week 16."
*
* A1, A2 and A4 come out of the two reproduction tables. A3 is argued in the text, from the
* ratios in numbers.tex. One outcome per domain only, since all eighteen will not fit.





*************
*           *
*   SETUP   *
*           *
*************

paper_reference
build_analysis

*** The analysis set at each visit
* Figure 1 of the article reports 88 randomised, 87 assessed at week 4 and 67 at week 16.
qui count
local nrand = r(N)
qui count if !missing(mip_4)
local nw4 = r(N)
qui count if !missing(mip_16)
local nw16 = r(N)
display as text "randomised `nrand', week 4 `nw4', week 16 `nw16'"





**************
*            *
*   TABLES   *
*            *
**************

write_repro_table, week(4) outcomes(emi_a mip fev1 tis tug smwd sis sway) ///
    file("${tab}/tab_week4.tex") ///
    cap("Reproduction of the Week-4 Difference between Unstable IMT and Sham") ///
    lbl("tab:repro-week4")

*** Week 16 drops sway, which was measured at weeks 0 and 4 only
write_repro_table, week(16) outcomes(emi_a mip fev1 tis tug smwd sis) ///
    file("${tab}/tab_week16.tex") ///
    cap("Reproduction of the Week-16 Difference between Unstable IMT and Sham") ///
    lbl("tab:repro-week16")

*** Randomisation strata behind the commentary's allocation point
write_strata_table, file("${tab}/tab_strata.tex") ///
    cap("Allocation by Randomization Stratum") ///
    lbl("tab:strata")

*** Sensitivity of the week-4 results
write_sens_table, outcomes(emi_a mip fev1 tis tug smwd sis sway) ///
    file("${tab}/tab_sens.tex") ///
    cap("Sensitivity of the Week-4 Difference between Unstable IMT and Sham") ///
    lbl("tab:sens")





*********************************
*                               *
*   VALUES QUOTED IN THE TEXT   *
*                               *
*********************************

*** The ratio behind the abstract's "about 50% greater magnitude"
* Unstable-sham over stable-sham at week 4. Both carry the same sign for all eight outcomes, so
* no sign handling is needed. The printed ratio is what bears on the claim, since the claim is
* the authors' own description of their published numbers.
local macnames "emia mip fevone tis tug smwd sis sway"
qui generate double ratio_p = .
qui generate double ratio_r = .
local i = 0
foreach nm of global MAIN8 {
    local ++i
    matrix RR = P_`nm'_w4
    qui replace ratio_p = RR[1,1] / RR[2,1] in `i'
    anc `nm' 4
    qui replace ratio_r = r(est1) / r(est2) in `i'
}
qui summarize ratio_p, detail
local rmed = trim(string(r(p50), "%9.2f"))
local rmin = trim(string(r(min), "%9.2f"))
local rmax = trim(string(r(max), "%9.2f"))
qui summarize ratio_r, detail
local rmedrep = trim(string(r(p50), "%9.2f"))

*** Written as macros, so no number reaches the report by being retyped
capture file close nums
file open nums using "${out}/numbers.tex", write replace text
file write nums "% Written by 01_reproduce.do. Do not edit by hand." _n
file write nums "\newcommand\nrandomised{`nrand'}" _n
file write nums "\newcommand\nweekfour{`nw4'}" _n
file write nums "\newcommand\nweeksixteen{`nw16'}" _n
file write nums "\newcommand\ratiomedian{`rmed'}" _n
file write nums "\newcommand\ratiomin{`rmin'}" _n
file write nums "\newcommand\ratiomax{`rmax'}" _n
file write nums "\newcommand\ratiomedianrepro{`rmedrep'}" _n
local i = 0
foreach nm of global MAIN8 {
    local ++i
    local mac : word `i' of `macnames'
    local v = trim(string(ratio_p[`i'], "%9.2f"))
    file write nums "\newcommand\ratio`mac'{`v'}" _n
}
file close nums
display as text "wrote ${out}/numbers.tex"
display as text "week-4 ratio of unstable to stable benefit: median `rmed', range `rmin' to `rmax'"
