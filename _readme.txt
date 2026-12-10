Replication package: comment on Liu et al. (2026), J Physiother 72:42-52.
Jakob Schmidhaeuser, jakob.schmidhaeuser@zew.de

1. Open code/master.do, set the global root at the top to wherever this folder sits,
   and run the file. That is the only path in the package.
2. Compile main.tex with LuaLaTeX and Biber.

code/master.do writes output/tables/ (four tables) and output/numbers.tex (values quoted
in the text). main.tex inputs both. Delete output/, rerun, and everything rebuilds from
data/ alone.

data/ holds the authors' deposited workbook, the only input, never written to.
The analysis is complete-case: the 24 imputed datasets behind the article's week-16
figures are not deposited. Intervals follow the article's footnotes, estimate +/- 1.96 SE.
