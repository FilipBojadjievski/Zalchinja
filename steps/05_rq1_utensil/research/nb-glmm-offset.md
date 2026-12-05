# Which count model estimates the utensil effect on intake rate?

**Date:** 2026-12-02 · **Step:** 05_rq1_utensil (former step 06, former RQ3; renumbered 2026-12-05) · **Status:** answered

## Question
RQ1 (former RQ3) asks whether the eating utensil changes the intake *rate*. The outcome is a per-meal count (diary intake count; secondary: signal gesture count), meals are nested in 11 participants, and meals differ in duration. Which model family, offset, random-effects structure and covariates should the primary model use, and how is it checked?

## Findings
- A count model with `offset(log(duration))` models the expected count as `duration × rate`, so `exp(β)` for a covariate is a **rate ratio** (intakes per minute) rather than a count ratio (Cameron & Trivedi 2013, ch. 3; Gelman & Hill 2007, §6.2).
- Intake counts per meal are typically over-dispersed relative to Poisson. The negative binomial has two common parameterisations: NB2 with `Var = μ + μ²/θ` and NB1 with `Var = φμ` (Hilbe 2011; Cameron & Trivedi 2013, §3.3). `glmmTMB` provides both as `nbinom2()` and `nbinom1()` and fits GLMMs with them by Laplace approximation via TMB (Brooks et al. 2017).
- Repeated meals of the same person are correlated; a participant random intercept `(1 | participant)` accounts for between-person rate differences. With 11 clusters, random slopes for a 4-level factor cannot be estimated reliably, so only the intercept is random (design constraint, not from a source).
- Non-nested families (NB2, NB1, Poisson) fitted by maximum likelihood to the same data can be compared by AIC (Brooks et al. 2017 compare families this way in their worked examples).
- Residual checks for GLMMs: Pearson residuals are hard to interpret for counts. DHARMa builds scaled (quantile) residuals from simulations of the fitted model, which are uniform under a correct model, and provides tests for dispersion and zero inflation (Hartig, DHARMa vignette; based on the randomized quantile residuals of Dunn & Smyth 1996).
- Time of day can confound the utensil effect (e.g. hand meals as snacks, fork meals at dinner). `tod_block` has 5 levels; with 75 counted meals some levels are sparse. Collapsing sparse adjacent levels by a rule fixed before looking at the outcome avoids near-empty cells (design choice). The rule is computed on all 159 meals, so it does not depend on the counts and is identical in every variant.

## Conclusion / decision
- Primary: `glmmTMB(intake_count ~ utensil + tod_c + offset(log_duration) + (1 | participant), family = nbinom2)`, reference utensil = hand. Rate ratios = `exp(β)` with Wald 95 % CIs.
- `tod_c`: adjacent `tod_block` levels merged (smallest level first, into its smaller neighbour) until every level has ≥ 20 of the 159 meals; the map is written to `outputs/tod_collapse_map.csv`.
- NB1 and Poisson are fitted on the same data and compared by AIC/BIC (`outputs/model_comparison.csv`). The primary family stays NB2 unless DHARMa shows a clear misfit, which would then be logged as a deviation.
- Diagnostics: DHARMa `simulateResiduals(n = 1000)`, `testDispersion`, `testZeroInflation`, QQ / residual-vs-predicted plot, residuals by utensil and by `tod_c`.
- Also fitted: the same model without offset (count ratio per meal), to show how much of the effect is rate and how much is duration.
- The omnibus utensil test is a multivariate Wald test of the 3 utensil coefficients, so that the same test exists under MI (D1, see multilevel-imputation.md).

## Sources
- Brooks ME, Kristensen K, van Benthem KJ, Magnusson A, Berg CW, Nielsen A, Skaug HJ, Mächler M, Bolker BM (2017). glmmTMB balances speed and flexibility among packages for zero-inflated generalized linear mixed modeling. *The R Journal* 9(2):378–400. doi:10.32614/RJ-2017-066
- Hilbe JM (2011). *Negative Binomial Regression*, 2nd ed. Cambridge University Press.
- Cameron AC, Trivedi PK (2013). *Regression Analysis of Count Data*, 2nd ed. Cambridge University Press.
- Gelman A, Hill J (2007). *Data Analysis Using Regression and Multilevel/Hierarchical Models*. Cambridge University Press.
- Hartig F. DHARMa: Residual Diagnostics for Hierarchical (Multi-Level / Mixed) Regression Models. R package and vignette, CRAN: https://CRAN.R-project.org/package=DHARMa
- Dunn PK, Smyth GK (1996). Randomized quantile residuals. *J Comput Graph Stat* 5(3):236–244. doi:10.1080/10618600.1996.10474708
