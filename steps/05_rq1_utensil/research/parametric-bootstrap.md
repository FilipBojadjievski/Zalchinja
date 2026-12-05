# Parametric bootstrap CIs for the utensil rate ratios

**Date:** 2026-12-02 · **Step:** 05_rq1_utensil (former step 06, former RQ3; renumbered 2026-12-05) · **Status:** answered (one package detail to confirm after install)

## Question
Wald CIs from a GLMM with 11 clusters and 75 meals may be too narrow, especially for the sparse spoon level. The plan asks for a parametric bootstrap. How is it done with glmmTMB, and which interval is used?

## Findings
- Parametric bootstrap for mixed models: simulate new responses from the fitted model (including new random effects), refit the model to each simulated data set, and use the distribution of the refitted estimates (Davison & Hinkley 1997, §2.2; implemented for lme4 as `bootMer(type = "parametric")`, Bates et al. 2015).
- `glmmTMB` has a `simulate()` method. **To confirm on the installed version:** it simulates new random effects from their estimated distribution by default (unconditional simulation), which is what the parametric bootstrap needs (glmmTMB reference manual, `simulate.glmmTMB`).
- Percentile intervals are transformation-respecting, so they are the same on the log and the ratio scale (Efron & Tibshirani 1993, ch. 13). B = 999 makes the 2.5 % / 97.5 % order statistics fall on integer ranks (Davison & Hinkley 1997, §5.2).
- Failed or non-converged refits must be counted and reported, since dropping them can bias the interval (lme4 `bootMer` documentation discusses failed refits).

## Conclusion / decision
- `rq1_param_boot()` in `R/headline.R`: `simulate(fit, nsim = B)` under the step seed, refit the same formula/family/weights, keep converged refits (convergence code 0 and positive-definite Hessian), percentile 95 % CI of `exp(β)`. Default B = 999 (`B_BOOT` in the notebook).
- Bootstrapped model: complete-case NB2 with the count-quality rounding decision if it is `treat-as-exact` or `down-weight`; with `interval-censor` the complete-case treat-as-exact model is bootstrapped, because the coarse-data MI would need B × m_coarse refits. Also when the primary is MI, the complete-case model is bootstrapped (logged in STEP.md). The failure share is reported; > 5 % is flagged.

## Sources
- Davison AC, Hinkley DV (1997). *Bootstrap Methods and their Application*. Cambridge University Press.
- Efron B, Tibshirani RJ (1993). *An Introduction to the Bootstrap*. Chapman & Hall.
- Bates D, Mächler M, Bolker B, Walker S (2015). Fitting linear mixed-effects models using lme4. *J Stat Softw* 67(1):1–48. doi:10.18637/jss.v067.i01
- glmmTMB reference manual, `simulate.glmmTMB` (https://CRAN.R-project.org/package=glmmTMB)
