# How should the phase (meal-thirds) gesture-rate model be specified?

**Date:** 2026-12-02 · **Step:** 06_rq3_slowing · **Status:** answered

## Question
The plan asks for a "phase NB GLMM with offset" for RQ3 (former RQ6). We need the family, offset, random-effects structure and estimand, chosen so that step 07 can refit the same model 11+ times (leave-one-participant-out) without manual intervention.

## Findings
- Gesture counts per meal third are counts over an exposure time. A log-link count GLMM with `offset(log(exposure))` models the *rate*, and exp(β) of a phase term is a rate ratio (McCullagh & Nelder 1989, ch. 6).
- Bites/gestures cluster in bouts, so the variance exceeds the mean. The NB2 family (variance μ + μ²/θ) is the standard extension of the Poisson for overdispersed counts (Hilbe 2011). `glmmTMB` fits NB2 GLMMs by Laplace approximation with TMB (Brooks et al. 2017).
- Overdispersion and zero-inflation of the fitted model can be checked with simulation-based quantile residuals (DHARMa; Hartig, package documentation).
- Random-effects structure: Barr et al. (2013) argue for maximal structures (random slopes of within-cluster factors). Matuschek et al. (2017) show that maximal models lose power and often fail to converge when the data cannot support them, and recommend parsimonious models. With about 9 non-calibration participants, a 3 × 3 random phase covariance by participant is weakly identified.
- Each meal contributes three rows, so a meal random intercept (nested in participant) absorbs meal-level rate differences (hunger, food type) and makes the phase contrast a within-meal comparison.

## Conclusion / decision
- Primary (headline) model: `n_gestures ~ phase + offset(log(phase_dur_min)) + (1 | participant/meal_id)`, NB2, `glmmTMB`. Estimand: late-vs-early rate ratio (confirmatory); middle-vs-early (secondary); late-vs-middle by Wald contrast.
- Sensitivity: `(1 + phase | participant) + (1 | participant:meal_id)`, reported only if it converges (positive-definite Hessian). A Poisson fit is reported to show overdispersion.
- Convergence criterion: `fit$sdr$pdHess` is TRUE and the log-likelihood is finite. Non-convergence gives NA rows with a note (INTERFACES.md).
- Wald 95 % CIs on the log scale. With about 9 clusters these may be somewhat liberal; the LOPO range in step 07 helps to judge this.

## Sources
- Brooks ME, Kristensen K, van Benthem KJ, et al. (2017). glmmTMB balances speed and flexibility among packages for zero-inflated generalized linear mixed modeling. *The R Journal* 9(2):378–400. doi:10.32614/RJ-2017-066
- Barr DJ, Levy R, Scheepers C, Tily HJ (2013). Random effects structure for confirmatory hypothesis testing: Keep it maximal. *J Mem Lang* 68(3):255–278. doi:10.1016/j.jml.2012.11.001
- Matuschek H, Kliegl R, Vasishth S, Baayen H, Bates D (2017). Balancing Type I error and power in linear mixed models. *J Mem Lang* 94:305–315. doi:10.1016/j.jml.2017.01.001
- Hilbe JM (2011). *Negative Binomial Regression*, 2nd ed. Cambridge University Press.
- McCullagh P, Nelder JA (1989). *Generalized Linear Models*, 2nd ed. Chapman & Hall.
- Hartig F. DHARMa: Residual diagnostics for hierarchical (multi-level/mixed) regression models. R package, https://CRAN.R-project.org/package=DHARMa
- Note: references are cited from the author's knowledge; DOIs were not re-checked online in this session (unverified).
