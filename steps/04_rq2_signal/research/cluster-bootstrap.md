# How to get CIs and p-values for participant-level effect sizes with 11 participants?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged.

## Question
Windows are clustered within participants and strongly autocorrelated (window-overlap-autocorrelation.md). Which resampling scheme gives honest CIs for d_z, A, mean LOSO AUC and per-utensil recall, and which test gives p-values for the 18 features?

## Findings
- For two-level data, resampling the top-level units (clusters) with replacement and keeping each cluster's data intact gives consistent variance estimates as the number of clusters grows. Resampling lower-level units ignores the within-cluster correlation and gives CIs that are too narrow (Field & Welsh 2007; Davison & Hinkley 1997, §3.8).
- With few clusters, cluster-bootstrap percentile CIs tend to under-cover (Cameron, Gelbach & Miller 2008 show this for regression with few clusters). With 11 participants the CIs are approximate.
- The Wilcoxon signed-rank test on the 11 paired differences is distribution-free. Without ties or zeros it has an exact null distribution for small n (Wilcoxon 1945). In SciPy, `scipy.stats.wilcoxon` with `method="auto"` uses the exact distribution for small n without ties/zeros (SciPy docs). The smallest attainable two-sided p with n = 11 is 2/2^11 ≈ 0.001, so BH across 18 tests can still reject.
- Benjamini–Hochberg controls the false discovery rate for independent or positively dependent tests (Benjamini & Hochberg 1995; Benjamini & Yekutieli 2001). The plan (§8.3) prescribes BH across the RQ2 features.

## Conclusion / decision
- Participant bootstrap: B = 2000 draws of n participants with replacement (seeded). The statistic is recomputed from participant-level summaries (D_i, A_i, AUC_i, or TP_i and N_i for recall). CI = 2.5 / 97.5 % percentiles; NaN draws (e.g. SD = 0) are dropped.
- p-values: two-sided Wilcoxon signed-rank on D_i (H0: median difference 0). BH within each contrast across the 18 features gives `p_bh`.
- Mean LOSO AUC: one-sample Wilcoxon of AUC_i − 0.5.
- The few-cluster undercoverage caveat is stated in the notebook.

## Sources
- Field CA, Welsh AH. Bootstrapping clustered data. *J R Stat Soc B* 2007;69(3):369–390. doi:10.1111/j.1467-9868.2007.00593.x
- Davison AC, Hinkley DV. *Bootstrap Methods and their Application*. Cambridge University Press, 1997.
- Cameron AC, Gelbach JB, Miller DL. Bootstrap-based improvements for inference with clustered errors. *Rev Econ Stat* 2008;90(3):414–427. doi:10.1162/rest.90.3.414
- Wilcoxon F. Individual comparisons by ranking methods. *Biometrics Bulletin* 1945;1(6):80–83. doi:10.2307/3001968
- Benjamini Y, Hochberg Y. Controlling the false discovery rate: a practical and powerful approach to multiple testing. *J R Stat Soc B* 1995;57(1):289–300. doi:10.1111/j.2517-6161.1995.tb02031.x
- Benjamini Y, Yekutieli D. The control of the false discovery rate in multiple testing under dependency. *Ann Stat* 2001;29(4):1165–1188. doi:10.1214/aos/1013699998
- SciPy documentation, `scipy.stats.wilcoxon` (`.venv` has SciPy 1.18.1).
- Note: citations are from memory; the DOIs were not re-checked online in this session (unverified).
