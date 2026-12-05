# How to treat the interval after the last gesture of a meal

**Date:** 2026-12-02 · **Step:** 03_derived_tables · **Status:** answered

## Question
`gesture_intervals.igi_s` is the time to the next gesture. The last gesture of a meal has no next gesture inside the meal. Dropping that row biases interval-based slowing estimates (late, long intervals are the ones most often cut off); treating `meal_end - last gesture` as a complete interval biases them the other way. What should the table contain, and what about meals with 0 or 1 gestures?

## Findings
- A gap still open when observation stops is right-censored: only a lower bound of the true interval is known. Survival and hazard models keep such observations with an event indicator of 0 instead of discarding them (Kaplan & Meier 1958; Cox 1972).
- In the piecewise-exponential (Poisson) formulation of hazard models, censored time contributes exposure but no event (Holford 1980; Laird & Olivier 1981); `rq3_bins` (formerly `rq6_bins`) provides exactly that (see piecewise-exponential-bins.md).
- The meal end is the diary `Meal_end`; the WIMID README states that meal intervals correspond to the eating periods of the IMU `Label`, so `meal_end_ms` is the end of observation for the meal.

## Conclusion / decision
- For every gesture except the last: `igi_s = (t_{i+1} - t_i)/1000`, `censored = False`.
- For the last gesture of a meal: `igi_s = (meal_end_ms - t_last)/1000`, `censored = True`. If the last gesture is exactly at `meal_end_ms`, `igi_s = 0` and the row is still censored. Downstream, uncensored-only analyses (e.g. a GAMM on log IGI) drop `censored` rows; hazard models treat them as censored exposure.
- A meal with one gesture has one row, censored. A meal with 0 gestures has no `gesture_intervals` rows, zero counts in `bouts_phase`, and full exposure with zero events in `rq3_bins`. (On the current stage 01 outputs the minimum `n_gestures` is 5, so these branches only matter after reruns.)
- The interval from meal start to the first gesture is not an IGI. It was kept as `onset_latency_s` in `meals_analysis` until 2026-12-05 (see the update below).

### Update 2026-12-05
- `onset_latency_s` and `offset_latency_s` were removed from `meals_analysis` because they served only the former RQ2 (diary reliability), now out of scope (`wimid_pipeline_plan.md` scope section; `steps/INTERFACES.md`). The start-to-first-gesture interval is no longer stored; it can be recomputed from `gesture_intervals.t_rel_s` of the first gesture if needed.
- `rq6_bins.parquet` was renamed `rq3_bins.parquet` (within-meal slowing is now RQ3). The censoring rule itself is unchanged.

## Sources
- Kaplan EL, Meier P. Nonparametric estimation from incomplete observations. *JASA* 1958; 53(282): 457-481. (citation from memory: unverified)
- Cox DR. Regression models and life-tables. *J R Stat Soc B* 1972; 34(2): 187-220. (citation from memory: unverified)
- Holford TR. The analysis of rates and of survivorship using log-linear models. *Biometrics* 1980; 36(2): 299-305. (citation from memory: unverified)
- Laird N, Olivier D. Covariance analysis of censored survival data using log-linear analysis techniques. *JASA* 1981; 76(374): 231-240. (citation from memory: unverified)
- WIMID README (project root `README.md`, section "Relationship Between IMU Labels and Food Diary").
