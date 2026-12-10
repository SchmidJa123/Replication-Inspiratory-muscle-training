****************************************************************************************************
*                                                                                                  *
*                   MASTER -- REPLICATION OF THE MAIN CLAIMS OF LIU ET AL. 2026                    *
*                                                                                                  *
****************************************************************************************************

* The only file to run. It sets the paths, loads the programs and runs the analysis.
*
* Liu F, Jones AYM, Tsang RCC, Yam TTT, Tsang WWN (2026) Inspiratory muscle training with balance
* challenge improves diaphragmatic thickness, respiratory function, balance, exercise capacity and
* quality of life in people after stroke: a randomised trial. Journal of Physiotherapy 72:42-52.
*
* The folder is self-contained. Its only data input is the authors' deposited workbook in data/,
* read exactly as deposited, and every result is written to output/. Set the working directory to
* this folder and run this file.





*************
*           *
*   SETUP   *
*           *
*************

version 15.1
clear all
set more off
set type double

*** Paths
* THE ONE LINE TO EDIT. Point it at the package folder, the one holding code/ and data/.
* Everything below is relative to it, so nothing else needs touching.
global root "INSERT_PATH_HERE"

cd "${root}"
global code "${root}/code"
global data "${root}/data"
global out  "${root}/output"
global tab  "${out}/tables"
global pkg  "${data}/1-s2.0-S183695532500147X-mmc1.xlsx"

*** Check the deposit is where the paths say, before creating anything
* A wrong root otherwise surfaces later as a confusing import error, having first scattered
* empty output folders wherever it pointed.
capture confirm file "${pkg}"
if _rc {
    display as error "the deposited workbook is not at ${pkg}"
    display as error "set root to the package folder itself, the one holding code/ and data/,"
    display as error "not to code/ and not to data/"
    exit 601
}

capture mkdir "${out}"
capture mkdir "${tab}"





***********
*         *
*   RUN   *
*         *
***********

do "${code}/programs.do"
do "${code}/01_reproduce.do"

display as text "replication complete. Results are in ${out}"
