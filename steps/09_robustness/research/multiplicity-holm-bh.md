# Which multiplicity corrections, over which families, for the headline tests?

**Date:** 2026-12-02 · **Step:** 09_robustness · **Status:** answered

## Question
Plan §8.3 asks for Holm across the confirmatory tests and Benjamini–Hochberg (BH) across the RQ4 features. The plan says the confirmatory tests are listed in `wimid_research_details.md`, which does not exist. We need (a) a definition of the Holm family, (b) a definition of the BH family, (c) the implementation.

## Findings
- **Holm (1979)**: the sequentially rejective Bonferroni procedure. Sort the m p-values, compare p_(i) with α/(m − i + 1), stop at the first non-rejection. It controls the family-wise error rate (FWER) in the strong sense under any dependence between the tests, and is uniformly more powerful than plain Bonferroni (Holm 1979).
- **Benjamini & Hochberg (1995)**: the step-up procedure. Find the largest i with p_(i) ≤ (i/m)·q and reject H_(1)…H_(i). It controls the false discovery rate (FDR) at q for independent test statistics (Benjamini & Hochberg 1995). Benjamini & Yekutieli (2001) show it also controls FDR under positive regression dependence (PRDS), which is the plausible structure for correlated window features of the same movement.
- **Adjusted p-values in R.** `stats::p.adjust(p, method = "holm")` and `p.adjust(p, method = "BH")` return adjusted p-values such that rejecting when the adjusted value ≤ α is equivalent to running the procedure at level α. NA p-values stay NA and, with the default `n = length(p)` evaluated on the non-NA values, are not counted in m (R documentation `?p.adjust`, R 4.5.0).
- Holm suits a small, pre-declared set of confirmatory hypotheses where any single false claim matters; BH suits a screen over many related features (the RQ4 window features) where a controlled proportion of false discoveries is acceptable (Benjamini & Hochberg 1995, §1).

## Conclusion / decision
- **Holm family:** every row with `confirmatory == TRUE` and a non-missing `p_value` in the `headline_estimates.csv` of steps 04–08, pooled across RQs (one family for the whole project). Because `wimid_research_details.md` is missing, the `confirmatory` flag set by each step is the authoritative list; this is recorded in the deviations log. Exploratory rows get no Holm adjustment.
- **BH family:** RQ4 features in `steps/05_rq4_signal/outputs/effect_sizes.csv`, adjusted **within each `contrast`**, because each contrast is a separate question (the primary contrast is eating vs non-eating sedentary). The notebook recomputes BH and compares it with step 05's `p_bh`; differences are reported, not silently overwritten.
- Implementation: `stats::p.adjust`, α = 0.05 reported as a `reject_0.05` column.

## Sources
- Holm S. A simple sequentially rejective multiple test procedure. *Scandinavian Journal of Statistics*. 1979;6(2):65–70. https://www.jstor.org/stable/4615733
- Benjamini Y, Hochberg Y. Controlling the false discovery rate: a practical and powerful approach to multiple testing. *Journal of the Royal Statistical Society, Series B*. 1995;57(1):289–300. https://doi.org/10.1111/j.2517-6161.1995.tb02031.x
- Benjamini Y, Yekutieli D. The control of the false discovery rate in multiple testing under dependency. *Annals of Statistics*. 2001;29(4):1165–1188. https://doi.org/10.1214/aos/1013699998
- R Core Team. `stats::p.adjust` documentation, R 4.5.0.
