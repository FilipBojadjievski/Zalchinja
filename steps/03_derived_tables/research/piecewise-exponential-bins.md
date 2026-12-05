# Binning meals into 30-s intervals for the RQ3 (former RQ6) hazard model

**Date:** 2026-12-02 · **Step:** 03_derived_tables · **Status:** answered

## Question
`rq6_bins.parquet` (renamed `rq3_bins.parquet` on 2026-12-05) feeds the piecewise-exponential hazard model of gesture occurrence over meal time (plan §7, stage 08 at the time; now stage 06, `steps/06_rq3_slowing/`). How should bins be cut, what exposure goes into the last (short) bin, and where does a gesture exactly on a bin edge or on `meal_end` go?

## Findings
- A piecewise-exponential model splits follow-up time into intervals with constant hazard and can be fitted as a Poisson GLM(M) on the event count per interval with `log(exposure)` as offset (Holford 1980; Laird & Olivier 1981; Friedman 1982). Exposure must be the time actually at risk in each interval, so a short final interval must carry its true, shorter exposure; padding it to the full width would bias the late hazard downwards.
- The 30-s bin width is fixed in `steps/INTERFACES.md`. It is not a key of `config_frozen.json`, so it is a constant in the notebook (`RQ6_BIN_S = 30`, renamed `RQ3_BIN_S` on 2026-12-05).
- Meal bounds are integer milliseconds (`diary_clean.meal_start_ms/meal_end_ms`, int64), so bin edges can be computed exactly in integer ms and floating-point error cannot create a spurious near-zero last bin.

## Conclusion / decision
- Bins start at meal start: `bin_idx = 0 ... n_bins-1`, `n_bins = ceil(dur_ms / 30000)` (integer arithmetic), `bin_start_s = 30 * bin_idx`, `exposure_s = min(30, dur_s - bin_start_s)`; so the exposures sum to the meal duration exactly.
- A gesture at relative time `t` goes to bin `floor(t_ms / 30000)`, clipped to the last bin so that a gesture exactly at `meal_end_ms` (allowed by the inclusive meal rule) is counted. Bins are otherwise left-closed, right-open.
- `bin_mid_t_norm = (bin_start_s + exposure_s/2) / dur_s`, the midpoint of the actual exposure, so a short last bin has its midpoint inside the meal.
- Every meal (all 159) gets bins; filtering to `analysis_ok`, non-calibration, >= 5 min meals happens in the slowing stage (stage 08 at the time; stage 06 since 2026-12-05). A zero-duration meal would get no bins (none exist: minimum duration 0.65 min).

### Update 2026-12-05
- Scope narrowed and RQs renumbered (`wimid_pipeline_plan.md`; `steps/INTERFACES.md`): within-meal slowing is now RQ3, run in stage 06. The output file is `rq3_bins.parquet` with the same columns; the binning rules above are unchanged.

## Sources
- Holford TR. The analysis of rates and of survivorship using log-linear models. *Biometrics* 1980; 36(2): 299-305. (citation from memory: unverified)
- Laird N, Olivier D. Covariance analysis of censored survival data using log-linear analysis techniques. *JASA* 1981; 76(374): 231-240. (citation from memory: unverified)
- Friedman M. Piecewise exponential models for survival data with covariates. *Annals of Statistics* 1982; 10(1): 101-113. (citation from memory: unverified)
- `steps/INTERFACES.md` (rq3_bins definition, formerly rq6_bins); `wimid_pipeline_plan.md` §6-7.
