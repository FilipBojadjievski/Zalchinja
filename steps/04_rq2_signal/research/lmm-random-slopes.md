# Which mixed model per feature, and how to fit it in Python?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged.

## Question
The plan asks for "LMMs with random slopes". Which specification, estimator and fallback should be used?

## Findings
- For confirmatory tests of a within-unit effect, the random-effects structure should include a by-unit random slope for that effect. Leaving it out inflates the Type I error when the effect varies between units (Barr et al. 2013). Here this is `feature ~ eating + (1 + eating | participant)`.
- statsmodels `MixedLM` (`smf.mixedlm(formula, data, groups=..., re_formula="~eating")`) fits linear mixed models with a correlated random intercept and slope by (RE)ML. `fit(reml=True, method=[...])` tries the listed optimisers in turn; the result has a `converged` attribute; non-convergence and boundary fits raise `ConvergenceWarning` (statsmodels docs, "Linear Mixed Effects Models").
- With 11 groups the random-slope variance is weakly identified. When the maximal model fails, simplifying the random effects is the usual fallback (Barr et al. 2013; Matuschek et al. 2017 argue for parsimonious models).

## Conclusion / decision
- Response: the feature z-scored on the fitting subsample, so the `eating` coefficient is in pooled-SD units. Data: thinned windows, at most 1000 per class per participant (window-overlap-autocorrelation.md).
- Fit by REML with `method=["lbfgs", "powell"]`; record `converged` and any warnings. If the fit fails or does not converge, refit with a random intercept only and record `re_structure = "intercept"`.
- Report per feature: fixed slope, SE, 95 % Wald CI, p, random-slope SD, n windows, n participants, in `lmm_random_slopes.csv`.

## Sources
- Barr DJ, Levy R, Scheepers C, Tily HJ. Random effects structure for confirmatory hypothesis testing: keep it maximal. *J Mem Lang* 2013;68(3):255–278. doi:10.1016/j.jml.2012.11.001
- Matuschek H, Kliegl R, Vasishth S, Baayen H, Bates D. Balancing Type I error and power in linear mixed models. *J Mem Lang* 2017;94:305–315. doi:10.1016/j.jml.2017.01.001
- statsmodels documentation, "Linear Mixed Effects Models" (`statsmodels.regression.mixed_linear_model.MixedLM`), 0.14 series. statsmodels is not yet installed in `.venv`.
- Note: citations are from memory; not re-checked online in this session (unverified).
