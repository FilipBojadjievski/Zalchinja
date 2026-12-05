# How to impute the 84 missing intake counts in a multilevel design?

**Date:** 2026-12-02 · **Step:** 05_rq1_utensil (former step 06, former RQ3; renumbered 2026-12-05) · **Status:** answered

## Question
If the count-quality pre-step decides `missing_mechanism = "MAR-use-imputation"`, the primary RQ1 analysis uses all 159 meals with multiple imputation (plan §7, m = 50). The incomplete variable is a count, meals are nested in 11 participants, and the analysis model is a random-intercept NB GLMM. Which imputation model, how many imputations, and how to pool?

## Findings
- `mice` implements multivariate imputation by chained equations, including predictive mean matching (PMM) (van Buuren & Groothuis-Oudshoorn 2011). PMM imputes observed donor values, so imputations stay inside the observed range and keep a skewed distribution (van Buuren 2018, §3.4; Morris, White & Royston 2014).
- For clustered data the imputation model must reflect the cluster structure, or the intra-class correlation is underestimated (Lüdtke, Robitzsch & Grund 2017). Two common approaches: (a) cluster indicators as fixed-effect dummies in a single-level imputation model; (b) multilevel ("2l") imputation methods. With a random-intercept analysis model, fixed-effect dummies give approximately unbiased fixed effects and tend to overstate the between-cluster variance, i.e. they are conservative for the variance component (Andridge 2011; Lüdtke et al. 2017; van Buuren 2018, §7.4). With 11 clusters, a 2l imputation model has little information on the cluster variance (design observation).
- Count-specific 2l methods (`2l.poisson`, `2l.nb2`) are in the `countimp` package (Kleinke & Reinecke 2013), which is not on CRAN — not used, to keep the environment CRAN-only.
- Imputing on the log-rate scale `log((y + 0.5)/duration)` keeps the imputation model linear in `log_duration` and matches the analysis model's log link; `round(exp(·)·duration − 0.5)` returns integer counts (design choice; van Buuren 2018 discusses imputing transformed variables).
- The imputation model must contain all analysis-model variables (utensil, time of day, duration, cluster) and should include auxiliary variables related to the outcome or to missingness (van Buuren 2018, §6.2; White, Royston & Wood 2011). The signal gesture rate measures the same behaviour and is a strong auxiliary; it is set to missing in meals that are not `analysis_ok` and is itself imputed by PMM.
- Number of imputations: m ≥ 100 × FMI is a common rule of thumb (White et al. 2011); m = 50 (plan) covers FMI up to 0.5. With 84/159 ≈ 53 % missing outcomes, FMI may exceed 0.5; the notebook reports FMI per term.
- Pooling: Rubin's (1987) rules, with the small-sample degrees of freedom of Barnard & Rubin (1999) using complete-data df = n − p. Multi-parameter (omnibus) test: D1 statistic of Li, Raghunathan & Rubin (1991) with an F reference distribution.
- `mice::pool()` relies on `broom`/`broom.mixed` tidiers for `glmmTMB` fits; implementing Rubin's rules directly on `fixef()`/`vcov()` avoids that dependency and keeps the formulas visible (implementation choice).

## Conclusion / decision
- Imputation: `mice(method = "pmm")` on `lrate = log((intake_count + 0.5)/duration_min)`, predictors `utensil`, `tod_c`, `log_duration`, `participant` (factor → fixed-effect dummies) and auxiliary `aux_sig = log((n_gestures + 0.5)/duration_min)` (NA unless `analysis_ok`; imputed by PMM). 2026-12-05: the auxiliary is computed in R from `n_gestures / duration_min`; the dropped stage-01 column `gesture_rate_peak_pm` is not used. Calibration participants keep their auxiliary value (it is only a predictor of the diary-based primary, which keeps them). m = 50, maxit = 20, seed = step seed. Diagnostics: trace plots and observed-vs-imputed distributions.
- Imputed counts are not treated as rounded; rounding treatments apply only to observed reports.
- Pooling: Rubin's rules + Barnard–Rubin df (`rq1_pool()` in `R/headline.R`); omnibus test D1 (`rq1_d1()`).
- Deviation (logged in STEP.md): the plan's "2l-aware" option is replaced by cluster fixed-effect dummies, because there are only 11 clusters, the count 2l methods are not on CRAN, and the dummy approach is conservative for the variance component.

## Sources
- van Buuren S, Groothuis-Oudshoorn K (2011). mice: Multivariate Imputation by Chained Equations in R. *J Stat Softw* 45(3):1–67. doi:10.18637/jss.v045.i03
- van Buuren S (2018). *Flexible Imputation of Missing Data*, 2nd ed. CRC Press. https://stefvanbuuren.name/fimd/
- Morris TP, White IR, Royston P (2014). Tuning multiple imputation by predictive mean matching and local residual draws. *BMC Med Res Methodol* 14:75. doi:10.1186/1471-2288-14-75
- Lüdtke O, Robitzsch A, Grund S (2017). Multiple imputation of missing data in multilevel designs: a comparison of different strategies. *Psychological Methods* 22(1):141–165. doi:10.1037/met0000096
- Andridge RR (2011). Quantifying the impact of fixed effects modeling of clusters in multiple imputation for cluster randomized trials. *Biometrical Journal* 53(1):57–74. doi:10.1002/bimj.201000140
- Kleinke K, Reinecke J (2013). Multiple imputation of incomplete zero-inflated count data. *Statistica Neerlandica* 67(3):311–336. doi:10.1111/stan.12009 (countimp; not used)
- White IR, Royston P, Wood AM (2011). Multiple imputation using chained equations: issues and guidance for practice. *Stat Med* 30(4):377–399. doi:10.1002/sim.4067
- Rubin DB (1987). *Multiple Imputation for Nonresponse in Surveys*. Wiley.
- Barnard J, Rubin DB (1999). Small-sample degrees of freedom with multiple imputation. *Biometrika* 86(4):948–955. doi:10.1093/biomet/86.4.948
- Li KH, Raghunathan TE, Rubin DB (1991). Large-sample significance levels from multiply imputed data using moment-based statistics and an F reference distribution. *JASA* 86(416):1065–1073. doi:10.1080/01621459.1991.10475152
