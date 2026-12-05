# Is a binned Poisson/NB model a valid hazard model for within-meal gesture timing?

**Date:** 2026-12-02 · **Step:** 08_rq6_slowing · **Status:** answered

## Question
The plan asks for a "piecewise-exponential hazard model". Step 03 provides gesture counts per 30-s bin with exposure (`rq6_bins`). How does this map to a hazard model, which family and random effects should be used, and what is the estimand?

## Findings
- For an event process whose hazard is constant within intervals, the likelihood is proportional to a Poisson likelihood for the event count in each interval with `offset(log(exposure))`. A log-linear Poisson model on the binned data is therefore the piecewise-exponential (PEM) hazard model (Holford 1980; Laird & Olivier 1981; Friedman 1982). The same holds for recurrent events counted per interval.
- Penalised smooths of time in the PEM give a smooth log-hazard (piecewise-exponential additive model, PAM; Bender, Groll & Scheipl 2018), fitted with `mgcv`.
- Gestures are recurrent events clustered in bouts. Extra-Poisson variation can be modelled with a gamma frailty, which turns the Poisson into a negative binomial (gamma–Poisson mixture; Hilbe 2011). Random intercepts for participant and meal act as shared frailties.
- The last bin of a meal is shorter; the log-exposure offset handles this directly.

## Conclusion / decision
- Headline hazard model: `n_gestures ~ bin_mid_t_norm + offset(log(exposure_min)) + (1 | participant/meal_id)`, NB2 (`glmmTMB`). exp(β) = hazard ratio between t_norm = 1 and t_norm = 0 (log-linear trend over the meal). Secondary (not confirmatory).
- Curve: `bam(n_gestures ~ s(bin_mid_t_norm, k = 10) + s(participant, bs = "re") + s(meal_id, bs = "re") + offset(log_expo_min), family = nb())`; population curve (random terms excluded) in gestures per minute.
- Sensitivities: Poisson family; random t_norm slopes by participant and meal (reported if converged); tail-trimmed exposure (see `end-of-meal-censoring.md`).
- Bin counts are recounted from `gesture_intervals`, so the prominence and tail variants share one code path, and are checked against `rq6_bins.n_gestures`.

## Sources
- Holford TR (1980). The analysis of rates and of survivorship using log-linear models. *Biometrics* 36(2):299–305. doi:10.2307/2529982
- Laird N, Olivier D (1981). Covariance analysis of censored survival data using log-linear analysis techniques. *JASA* 76(374):231–240. doi:10.1080/01621459.1981.10477634
- Friedman M (1982). Piecewise exponential models for survival data with covariates. *Ann Stat* 10(1):101–113. doi:10.1214/aos/1176345693
- Bender A, Groll A, Scheipl F (2018). A generalized additive model approach to time-to-event analysis. *Stat Model* 18(3–4):299–321. doi:10.1177/1471082X17748083
- Hilbe JM (2011). *Negative Binomial Regression*, 2nd ed. Cambridge University Press.
- Note: references are cited from the author's knowledge; DOIs were not re-checked online in this session (unverified).
