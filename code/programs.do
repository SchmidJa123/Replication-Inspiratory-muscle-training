****************************************************************************************************
*                                                                                                  *
*                                             PROGRAMS                                             *
*                                                                                                  *
****************************************************************************************************

* Every program the replication uses. Run by master.do before any analysis dofile.





************
*          *
*   DATA   *
*          *
************

capture program drop build_analysis
program define build_analysis
    * Rebuilds the analysis variables from the workbook. Called at the top of each analysis
    * dofile, so nothing derived is kept on disk.
    *
    * Three header rows, data from row 4. Columns come in by position and keep their spreadsheet
    * letters until renamed below.
    import excel using "${pkg}", sheet("Individual outcome data") cellrange(A4:BQ100) clear
    drop if missing(A)

    * B is the only text column. 1 unstable, 2 stable, 3 sham, the order every contrast uses.
    generate byte group = .
    replace group = 1 if strtrim(B) == "Unstable"
    replace group = 2 if strtrim(B) == "Stable"
    replace group = 3 if strtrim(B) == "Sham"
    label define grouplab 1 "Unstable" 2 "Stable" 3 "Sham"
    label values group grouplab
    drop B
    qui count if missing(group)
    if r(N) > 0 {
        display as error "the arm column does not read as Unstable, Stable or Sham in `r(N)' records"
        exit 459
    }

    * #NULL! error cells must read as missing. Such a column can arrive numeric or as text
    * depending on what else is in it, hence both branches.
    foreach v of varlist _all {
        if "`v'" != "group" {
            capture confirm string variable `v'
            if _rc == 0 {
                rename `v' s_`v'
                generate double `v' = real(s_`v')
                drop s_`v'
            }
            else recast double `v'
        }
    }

    generate double id = A
    rename (C D E F G H I J K L M N O P Q R S T) ///
           (sex age height weight bmi smoke drink diag side dur htn dm hld renal nihss mrs rmi bi)

    * Each block is weeks 0, 4, 16. Diaphragm thickness is deposited in cm but printed in mm,
    * hence the x10 on those six.
    local V_eti_u "U V W"
    local V_eti_a "X Y Z"
    local V_ete_u "AA AB AC"
    local V_ete_a "AD AE AF"
    local V_emi_u "AG AH AI"
    local V_emi_a "AJ AK AL"
    local V_mip   "AM AN AO"
    local V_fev1  "AP AQ AR"
    local V_fvc   "AS AT AU"
    local V_tis   "AV AW AX"
    local V_tug   "AY AZ BA"
    local V_smwd  "BB BC BD"
    local V_sis   "BE BF BG"
    local blk "eti_u eti_a ete_u ete_a emi_u emi_a mip fev1 fvc tis tug smwd sis"
    local dia "eti_u eti_a ete_u ete_a emi_u emi_a"
    foreach nm of local blk {
        local isdia : list nm in dia
        local scale = cond(`isdia', 10, 1)
        forvalues k = 1/3 {
            local src : word `k' of `V_`nm''
            local w   : word `k' of 0 4 16
            generate double `nm'_`w' = `src' * `scale'
        }
    }

    * Center of pressure was measured at weeks 0 and 4 only.
    local V_sway "BH BI"
    local V_flex "BJ BK"
    local V_ext  "BL BM"
    local V_latu "BN BO"
    local V_lata "BP BQ"
    foreach nm in sway flex ext latu lata {
        forvalues k = 1/2 {
            local src : word `k' of `V_`nm''
            local w   : word `k' of 0 4
            generate double `nm'_`w' = `src'
        }
    }

    keep id group sex age height weight bmi smoke drink diag side dur htn dm hld renal ///
         nihss mrs rmi bi *_0 *_4 *_16
    order id group
    qui count
    if r(N) != 88 {
        display as error "expected the 88 randomized records, read `r(N)'"
        exit 459
    }
end





******************
*                *
*   ESTIMATION   *
*                *
******************

capture program drop hu
program define hu, rclass
    * Half-up rounding, to show a value at the article's printed precision. Stata rounds half to
    * even, hence the 1e-9 nudge.
    syntax anything(name=x) [, DIG(integer 0)]
    return scalar hu = sign(`x') * floor(abs(`x') * 10^`dig' + 0.5 + 1e-9) / 10^`dig'
end

capture program drop anc
program define anc, rclass
    * ANCOVA of the change from week 0 on arm and baseline, the model the table footnotes
    * describe. Complete case. Limits are estimate +/- 1.96 SE, again following the footnotes.
    *
    * Contrasts: 1 unstable-sham, 2 stable-sham, 3 unstable-stable.
    * Options: sub() narrows the sample, vce(hc3) for robust SEs, cov() adds covariates.
    syntax anything(name=spec) [, SUB(string) VCE(string) COV(string)]
    local nm : word 1 of `spec'
    local w  : word 2 of `spec'
    local cond
    if `"`sub'"' != "" local cond "& `sub'"
    if "`vce'" == "" local vce "ols"
    tempvar ch
    qui generate double `ch' = `nm'_`w' - `nm'_0
    qui regress `ch' ib1.group `nm'_0 `cov' if !missing(`ch', `nm'_0) `cond', vce(`vce')
    return scalar n  = e(N)
    return scalar df = e(df_r)
    forvalues k = 1/3 {
        if `k' == 1 local L "-_b[3.group]"
        if `k' == 2 local L "_b[2.group] - _b[3.group]"
        if `k' == 3 local L "-_b[2.group]"
        qui lincom `L'
        return scalar est`k' = r(estimate)
        return scalar se`k'  = r(se)
        return scalar p`k'   = r(p)
        return scalar lo`k'  = r(estimate) - 1.96 * r(se)
        return scalar hi`k'  = r(estimate) + 1.96 * r(se)
    }
end





************************
*                      *
*   REFERENCE VALUES   *
*                      *
************************

capture program drop paper_reference
program define paper_reference
    * The printed values, read off Tables 2 to 5. One matrix per outcome and visit. Rows are the
    * three contrasts in the order anc returns them, columns are estimate, lower, upper.
    *
    * MAIN8 picks one outcome per domain the abstract names. DIG is the printed decimals.
    global MAIN8 "emi_a mip fev1 tis tug smwd sis sway"

    matrix P_emi_a_w4  = (0.8, 0.7, 1.0 \  0.4,  0.2, 0.5 \  0.5,  0.3, 0.6)
    matrix P_mip_w4    = ( 29,  25,  34 \   19,   14,  23 \   11,    7,  15)
    matrix P_fev1_w4   = (0.49, 0.31, 0.67 \ 0.28, 0.10, 0.46 \ 0.21, 0.03, 0.39)
    matrix P_tis_w4    = (  3,   2,   4 \    1,    0,   2 \    2,    1,   3)
    matrix P_tug_w4    = ( -6,  -9,  -3 \   -4,   -7,  -1 \   -2,   -5,   1)
    matrix P_smwd_w4   = ( 51,  26,  75 \   16,   -8,  41 \   35,   10,  59)
    matrix P_sis_w4    = (  7,   3,  11 \    4,    0,   8 \    3,   -1,   8)
    matrix P_sway_w4   = ( -8, -13,  -2 \   -4,  -10,   1 \   -3,   -9,   2)

    matrix P_emi_a_w16 = (0.8, 0.5, 1.1 \  0.4,  0.0, 0.7 \  0.4,  0.1, 0.7)
    matrix P_mip_w16   = ( 28,  20,  35 \   17,    8,  25 \   11,    3,  19)
    matrix P_fev1_w16  = (0.41, 0.19, 0.63 \ 0.37, 0.14, 0.59 \ 0.04, -0.18, 0.27)
    matrix P_tis_w16   = (  3,   2,   5 \    1,   -1,   3 \    2,    0,   4)
    matrix P_tug_w16   = ( -5,  -9,   0 \   -3,   -9,   2 \   -2,   -7,   2)
    matrix P_smwd_w16  = ( 93,  42, 145 \   26,  -31,  83 \   67,   11, 123)
    matrix P_sis_w16   = ( 10,   1,  20 \    2,   -8,  13 \    8,   -3,  18)

    global DIG_emi_a 1
    global DIG_mip   0
    global DIG_fev1  2
    global DIG_tis   0
    global DIG_tug   0
    global DIG_smwd  0
    global DIG_sis   0
    global DIG_sway  0

    global NAME_emi_a "Diaphragm thick."
    global NAME_mip   "MIP (cmH\textsubscript{2}O)"
    global NAME_fev1  "FEV\textsubscript{1} (L)"
    global NAME_tis   "TIS (0--23)"
    global NAME_tug   "TUG (s)"
    global NAME_smwd  "6MWD (m)"
    global NAME_sis   "SIS (0--100)"
    global NAME_sway  "Sway area (mm\textsuperscript{2})"
end





**************
*            *
*   OUTPUT   *
*            *
**************

capture program drop write_repro_table
program define write_repro_table
    * One reproduction table, written as a standalone LaTeX table environment. Reported row above
    * Reproduced row for each outcome, unstable minus sham only.
    syntax, WEEK(integer) OUTCOMES(string) FILE(string) CAP(string) LBL(string)

    tempname fh
    file open `fh' using "`file'", write replace text
    file write `fh' "\begin{table}[htbp]" _n
    file write `fh' "  \caption{`cap'}" _n
    file write `fh' "  \label{`lbl'}" _n
    file write `fh' "  \tagpdfsetup{table/header-rows={1}}" _n
    file write `fh' "  \begin{tabular*}{\linewidth}{@{\extracolsep{\fill}} l l" _n
    file write `fh' "      S[table-format=-3.2] S[table-format=2.2] l l @{}}" _n
    file write `fh' "    \toprule" _n
    file write `fh' "    \textbf{Outcome} & \textbf{Source} & {\textbf{\textit{b}}} & {\textbf{\textit{SE}}}" _n
    file write `fh' "      & \textbf{95\% CI} & \textbf{\textit{p}} \\" _n
    file write `fh' "    \midrule" _n

    * anc and hu are both rclass, so copy out before calling hu.
    tempname PP e1 s1 l1 h1 p1
    foreach nm of local outcomes {
        local d   = ${DIG_`nm'}
        local lab "${NAME_`nm'}"
        matrix `PP' = P_`nm'_w`week'
        anc `nm' `week'
        scalar `e1' = r(est1)
        scalar `s1' = r(se1)
        scalar `l1' = r(lo1)
        scalar `h1' = r(hi1)
        scalar `p1' = r(p1)

        * Reported row keeps the article's precision. No SE or p is printed there, hence \na.
        local pe = trim(string(`PP'[1,1], "%9.`d'f"))
        local pl = trim(string(`PP'[1,2], "%9.`d'f"))
        local ph = trim(string(`PP'[1,3], "%9.`d'f"))

        * Two decimals, p to three. The cond() stops a limit rounding to "-0".
        local re = trim(string(cond(round(`e1', 0.01) == 0, 0, `e1'), "%9.2f"))
        local rs = trim(string(`s1', "%9.2f"))
        local rl = trim(string(cond(round(`l1', 0.01) == 0, 0, `l1'), "%9.2f"))
        local rh = trim(string(cond(round(`h1', 0.01) == 0, 0, `h1'), "%9.2f"))
        if `p1' < 0.0005 local rp "<.001"
        else local rp = substr(trim(string(`p1', "%9.3f")), 2, .)

        file write `fh' "    `lab' & Reported & `pe' & {\na} & `pl' to `ph' & {\na} \\" _n
        file write `fh' "     & Reproduced & `re' & `rs' & `rl' to `rh' & `rp' \\" _n
    }

    file write `fh' "    \bottomrule" _n
    file write `fh' "  \end{tabular*}" _n

    local note "b is the difference between unstable inspiratory muscle training and sham in the change from week 0. Reported rows give the values printed in the article, at the precision it prints them. The article reports no standard error and no test for these comparisons. Reproduced rows are a complete-case analysis of covariance of the change on arm and the week-0 value, which is the model the article's table footnotes describe, fitted separately at each visit rather than as a single repeated-measures model, with limits as the estimate plus or minus 1.96 standard errors, shown to two decimals and p to three. The article's estimates come from multiply imputed data that the deposit does not allow to reconstruct, so exact agreement is not expected. Tests are two-sided. Outcomes are diaphragm thickness at end-maximal inspiration on the affected side, maximal inspiratory pressure (MIP), forced expiratory volume in 1 second (FEV\textsubscript{1}), Trunk Impairment Scale (TIS), Timed Up and Go (TUG), 6-minute walk distance (6MWD), Stroke Impact Scale (SIS) and quiet sitting center-of-pressure sway area."
    if `week' == 16 local note "`note' Sway area is absent because center of pressure was measured at weeks 0 and 4 only."
    file write `fh' "  \tablenote{`note'}" _n
    file write `fh' "\end{table}" _n
    file close `fh'
    display as text "wrote `file'"
end

capture program drop write_strata_table
program define write_strata_table
    * Arm counts per occupied stratum, with the spread. Strata are sex x age over 65 x duration over
    * 6 months. The article never gives the duration cut-off, so 6 months is my choice.
    syntax, FILE(string) CAP(string) LBL(string)

    capture drop strat_code
    qui generate double strat_code = sex * 100 + (age > 65) * 10 + (dur > 6) ///
        if !missing(sex, age, dur)
    qui tabulate strat_code group, matcell(SC) matrow(SR)

    tempname fh
    file open `fh' using "`file'", write replace text
    file write `fh' "\begin{table}[htbp]" _n
    file write `fh' "  \caption{`cap'}" _n
    file write `fh' "  \label{`lbl'}" _n
    file write `fh' "  \tagpdfsetup{table/header-rows={1}}" _n
    file write `fh' "  \begin{tabular*}{\linewidth}{@{\extracolsep{\fill}} l l l" _n
    file write `fh' "      S[table-format=2.0] S[table-format=2.0] S[table-format=2.0]" _n
    file write `fh' "      S[table-format=1.0] @{}}" _n
    file write `fh' "    \toprule" _n
    file write `fh' "    \textbf{Sex} & \textbf{\shortstack{Age over\\ 65}} & \textbf{\shortstack{Over 6\\ months}}" _n
    file write `fh' "      & {\textbf{Unstable}} & {\textbf{Stable}} & {\textbf{Sham}} & {\textbf{Spread}} \\" _n
    file write `fh' "    \midrule" _n
    forvalues r = 1/`=rowsof(SC)' {
        local code = SR[`r',1]
        local n1   = SC[`r',1]
        local n2   = SC[`r',2]
        local n3   = SC[`r',3]
        local sp   = max(`n1', `n2', `n3') - min(`n1', `n2', `n3')
        local sxl  = cond(int(`code'/100) == 1, "Male", "Female")
        local agl  = cond(mod(int(`code'/10), 10) == 1, "Yes", "No")
        local dul  = cond(mod(`code', 10) == 1, "Yes", "No")
        file write `fh' "    `sxl' & `agl' & `dul' & `n1' & `n2' & `n3' & `sp' \\" _n
    }
    file write `fh' "    \bottomrule" _n
    file write `fh' "  \end{tabular*}" _n
    local note "Counts of participants allocated to each arm within each occupied stratum. The article stratified on sex, age over 65 years, and sub-acute against chronic stroke, giving eight strata, of which seven contain anyone. Spread is the largest of the three arm counts minus the smallest. Permuted blocks of three allocated within a stratum admit a spread of at most 1, because only the final incomplete block can leave an imbalance. The article does not state where the boundary between sub-acute and chronic stroke falls, so six months is used here. No cut-off between one and eleven months yields a stratification consistent with blocks of three."
    file write `fh' "  \tablenote{`note'}" _n
    file write `fh' "\end{table}" _n
    file close `fh'
    display as text "wrote `file'"
end

capture program drop write_sens_table
program define write_sens_table
    * Week-4 sensitivity table, one row per outcome and analysis. N is carried so the rows that
    * drop participants show how many are left. Unstable minus sham only.
    syntax, OUTCOMES(string) FILE(string) CAP(string) LBL(string)

    * Box 1: age 40 to under 80, and TIS of 20 or more excluded. Strata 110 and 200 are the two
    * whose arm counts blocks of three cannot give.
    capture drop sens_inelig
    capture drop sens_imbal
    qui generate byte sens_inelig = (age < 40) | (age >= 80) | (tis_0 >= 20)
    tempvar key
    qui generate double `key' = sex * 100 + (age > 65) * 10 + (dur > 6)
    qui generate byte sens_imbal = inlist(`key', 110, 200)

    tempname fh
    file open `fh' using "`file'", write replace text
    file write `fh' "\begin{table}[htbp]" _n
    file write `fh' "  \caption{`cap'}" _n
    file write `fh' "  \label{`lbl'}" _n
    file write `fh' "  \tagpdfsetup{table/header-rows={1}}" _n
    file write `fh' "  \scriptsize" _n
    file write `fh' "  \begin{tabular*}{\linewidth}{@{\extracolsep{\fill}} l l" _n
    file write `fh' "      S[table-format=2.0] S[table-format=-3.2] S[table-format=2.2] l @{}}" _n
    file write `fh' "    \toprule" _n
    file write `fh' "    \textbf{Outcome} & \textbf{Analysis} & {\textbf{\textit{N}}} & {\textbf{\textit{b}}}" _n
    file write `fh' "      & {\textbf{\textit{SE}}} & \textbf{\textit{p}} \\" _n
    file write `fh' "    \midrule" _n

    local first 1
    tempname e s p
    foreach nm of local outcomes {
        local lab "${NAME_`nm'}"
        if !`first' file write `fh' "    \addlinespace" _n
        local first 0
        forvalues j = 1/6 {
            if `j' == 1 local alab "Main (complete case)"
            if `j' == 2 local alab "Bonferroni adjustment"
            if `j' == 3 local alab "Eligible participants only"
            if `j' == 4 local alab "Balanced strata only"
            if `j' == 5 local alab "Robust (HC3) SE"
            if `j' == 6 local alab "Pre-treatment covariates"

            local sub
            local vce
            local cov
            if `j' == 3 local sub "sens_inelig == 0"
            if `j' == 4 local sub "sens_imbal == 0"
            if `j' == 5 local vce "hc3"
            if `j' == 6 local cov "i.sex age dur bmi nihss"
            anc `nm' 4, sub(`sub') vce(`vce') cov(`cov')
            scalar `e' = r(est1)
            scalar `s' = r(se1)
            scalar `p' = r(p1)
            local n = r(n)

            * Bonferroni row: estimate unchanged, p times three, capped at one.
            if `j' == 2 scalar `p' = min(1, 3 * `p')

            local be = trim(string(cond(round(`e', 0.01) == 0, 0, `e'), "%9.2f"))
            local bs = trim(string(`s', "%9.2f"))
            if `p' < 0.0005 local bp "<.001"
            else local bp = substr(trim(string(`p', "%9.3f")), 2, .)

            file write `fh' "    `lab' & `alab' & `n' & `be' & `bs' & `bp' \\" _n
        }
    }

    file write `fh' "    \bottomrule" _n
    file write `fh' "  \end{tabular*}" _n
    local note "b is the week-4 difference between unstable inspiratory muscle training and sham in the change from week 0, from a complete-case analysis of covariance of the change on arm and the week-0 value. N is the number of participants contributing to the model. Every row departs from the main analysis in one respect only. \enquote{Main} follows the article's specification, fitted at week 4 alone. \enquote{Bonferroni adjustment} leaves the estimate unchanged and multiplies p by the three pairwise comparisons the article makes for each outcome. \enquote{Eligible participants only} drops the nine records that fall outside the age or Trunk Impairment Scale limits of Box 1. \enquote{Balanced strata only} drops the two randomization strata whose arm counts blocks of three cannot produce, using a 6-month boundary between sub-acute and chronic stroke because the article does not state one. \enquote{Robust (HC3) SE} leaves the sample and the estimate unchanged and recomputes the standard error without assuming equal residual variance across arms. \enquote{Pre-treatment covariates} adds sex, age, months since stroke, body mass index and the National Institutes of Health Stroke Scale to the model, all of them complete at baseline. Values are shown to two decimals and p to three, and p is the two-sided t test throughout."
    file write `fh' "  \tablenote{`note'}" _n
    file write `fh' "\end{table}" _n
    file close `fh'
    display as text "wrote `file'"
end
