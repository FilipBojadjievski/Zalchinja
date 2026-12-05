# How to handle the censored last interval and the end of the meal?

**Date:** 2026-12-02 · **Step:** 06_rq3_slowing · **Status:** answered

## Question
In `gesture_intervals` the last gesture's `igi_s` runs to Meal_end and is flagged `censored`: the next gesture, if any, is unobserved. Meal_end is self-reported, so the end of a meal may also contain non-eating time. Both can bias a "slowing" estimate. How are they handled?

## Findings
- The last interval is right-censored: the true gap is at least the observed one (Klein & Moeschberger 2003, ch. 3).
- Excluding censored intervals drops a long-gap observation that falls near the end of every meal, which biases late-meal IGIs downward. This works *against* finding slowing, so exclusion is conservative for the slowing hypothesis.
- Including the censored interval as if observed can go either way: the true gap is longer than recorded (bias down), but the interval to a self-reported Meal_end may contain post-meal time (bias up, mimicking slowing).
- In the count/hazard models (phase GLMM, PEM), censoring is handled correctly by construction: time without a gesture enters the exposure offset (Holford 1980). What remains is how the end of exposure is defined (self-reported Meal_end), which motivates tail trimming.
- WIMID's diary gives Meal_start and Meal_end as reported by participants (README). The end gap (Meal_end − last gesture) equals the censored last `igi_s` of each meal in `gesture_intervals`; step 03 no longer writes a separate `offset_latency_s` column (dropped with the former RQ2, 2026-12-05 rework).

## Conclusion / decision
- GAMM on log IGI: primary excludes censored intervals; sensitivity 1 includes them as if observed; sensitivity 2 excludes them and also drops intervals ending in the last 10 % of the meal. Conclusions count as robust if all three agree in direction.
- Count/hazard headline models: sensitivity variants drop the last 10 % and the last 120 s of each meal (gestures and exposure). Meals with < 30 s left in the late phase are dropped from that variant (with D ≥ 5 min, a 120-s cut can remove most of a 100-s third). Implemented as the optional `tail` key of `headline_fit_rq3`.
- An explicit censored-likelihood model for gap times (frailty Cox/AFT) was not added: the PEM already uses censored time correctly and answers the same question.

## Sources
- Klein JP, Moeschberger ML (2003). *Survival Analysis: Techniques for Censored and Truncated Data*, 2nd ed. Springer.
- Holford TR (1980). The analysis of rates and of survivorship using log-linear models. *Biometrics* 36(2):299–305. doi:10.2307/2529982
- WIMID README (project root `README.md`), food diary description (Meal_start, Meal_end).
- Note: references are cited from the author's knowledge; not re-checked online in this session (unverified).
