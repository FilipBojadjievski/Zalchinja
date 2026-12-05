# How to decompose within-meal slowing into bout-time and within-bout components?

**Date:** 2026-12-02 · **Step:** 06_rq3_slowing · **Status:** answered (addendum 2026-12-05)

## Question
If the gesture rate falls from the first to the last third of a meal, is that because people spend less of the time in eating bouts (more or longer pauses), or because gestures come more slowly inside bouts? Step 03 provides `time_in_bouts_share` and `within_bout_rate_pm` per meal × phase.

## Findings
- Ingestive microstructure analysis routinely splits overall intake rate into bout (cluster) structure and within-bout (local) rate, which are taken to reflect different controls (Davis & Smith 1992 for licking). Bouts are defined by an interval criterion (Sibly et al. 1990; Tolkamp & Kyriazakis 1999); here the frozen `BOUT_GAP_S` from step 02.
- Algebra: with rate *r = n/D*, share *s = T_bouts/D* and within-bout rate *w = n_b/T_bouts*, *r = s · w · (n/n_b)*. Single-gesture bouts have zero duration and bouts can straddle phase boundaries, so *n/n_b* is generally not 1. Defining a residual *ρ = r/(s·w)* gives the exact identity log r = log s + log w + log ρ, so phase differences decompose additively on the log scale with no approximation.
- Taking the late-minus-early difference within each meal removes meal-level factors; a participant random intercept handles clustering of meals within people.
- The share of the total change explained by a component, mean(Δcomponent) / mean(Δtotal), is a ratio estimator. Its uncertainty is obtained by resampling top-level clusters (participants) (Davison & Hinkley 1997, on bootstrapping clustered data). The ratio is unstable if the total change is near zero; this must be checked when interpreting.

## Conclusion / decision
- Per meal × phase: log r, log s, log w, log ρ. Meals with zero gestures or no timed bout in either phase are dropped from that comparison (count reported).
- For late vs early and middle vs early: Gaussian LMM `Δcomponent ~ 1 + (1 | participant)` per component, giving the mean log ratio and its exp() with 95 % Wald CI; share of total = ratio of mean differences with a participant-cluster bootstrap percentile CI (B = 2000, seeded).
- "Driver" = component with the largest absolute share of the late-vs-early change (written to `run_info.json`). A descriptive table of bout structure by phase (bouts, median duration, gestures per bout, share of single-gesture bouts) accompanies it.
- The identity is checked numerically (max error < 1e-8).

## Addendum 2026-12-05: bout-gap sensitivity (± 10 s) and headline rows

**Question.** Plan §8 adds a "bout gap ± 10 s (RQ3)" column to the sensitivity grid, and INTERFACES.md adds the variant key `bout_gap_s` to `headline_fit_rq3`. Step 03 writes `bouts` / `bouts_phase` only at the frozen `BOUT_GAP_S`, and steps may not write into each other's folders. How can the variant be computed, and which headline estimates does it affect?

**Findings.**
- The bout criterion is a single interval threshold (`steps/03_derived_tables/research/bout-definition.md`; Sibly et al. 1990; Tolkamp & Kyriazakis 1999). The threshold sits at the valley of the log-interval distribution, so it is uncertain to within the width of that valley; varying it is the usual way to show that a bout-based conclusion does not hinge on one cut (Tolkamp & Kyriazakis 1999 discuss how the estimated criterion moves with the fitted interval model; unverified, from memory).
- `bouts_phase` depends on the gesture series only through `igi_s`, `censored`, `t_rel_s` and the gap (step-03 notebook, `build_bouts_phase`): within-bout intervals are those not censored with `igi_s < gap`, clipped to each meal third. So all inputs needed to rebuild it are in `gesture_intervals.parquet`, and a rebuild in R at the frozen gap can be checked against the step-03 table.
- The phase NB GLMM and the hazard model use gesture counts and exposure only: they do not depend on the gap. Only the decomposition components (time-in-bouts share, within-bout rate, residual) change with the gap. Without a decomposition row among the headline estimates, the bout-gap column of the sensitivity grid would be identical to the primary column by construction.
- Dropping gestures (prominence +2.5° variant) or truncating the meal (tail variants) changes the intervals between the remaining gestures. Reusing the step-03 `igi_s` there would treat a gap that now spans a dropped gesture as two short intervals.

**Decision.**
- `prepare_rq3()` rebuilds bout membership (`bout_id`: new bout at the first gesture of a meal and after any gesture with `igi_s ≥ gap`) and the `bouts` / `bouts_phase` tables in memory from `gesture_intervals`, with exactly the step-03 definitions. `gap = variant$bout_gap_s`, or `BOUT_GAP_S` from `config_frozen.json` when NULL. Nothing is written to disk.
- The notebook checks that the rebuild at the frozen gap reproduces step 03 (bout count, `n_gestures`, `phase_dur_s`, `time_in_bouts_s`, `within_bout_rate_pm`); the rebuilt tables are used throughout so that primary and variants share one code path.
- Under the prominence and tail variants, `igi_s` and `censored` are recomputed from the kept gestures (last kept gesture: interval to meal end or to the tail cut, censored).
- Two secondary headline rows carry the decomposition into the sensitivity grid: `rq3_bout_share_ratio_late_vs_early` and `rq3_within_bout_rate_ratio_late_vs_early` = exp(intercept) of the Gaussian LMM `Δcomponent ~ 1 + (1 | participant)` on paired late-minus-early log differences (the same model as the decomposition table). Not confirmatory. The share-of-total ratio estimator stays in the notebook only (its bootstrap is too slow for 11+ LOPO refits and it is unstable when the total change is near 0).
- The notebook's sensitivity table runs `bout_gap_s = BOUT_GAP_S − 10` and `+ 10`; step 07 can call the same variant key.

## Sources
- Davis JD, Smith GP (1992). Analysis of the microstructure of the rhythmic tongue movements of rats ingesting maltose and sucrose solutions. *Behav Neurosci* 106(1):217–228. doi:10.1037/0735-7044.106.1.217
- Sibly RM, Nott HMR, Fletcher DJ (1990). Splitting behaviour into bouts. *Anim Behav* 39(1):63–69.
- Tolkamp BJ, Kyriazakis I (1999). To split behaviour into bouts, log-transform the intervals. *Anim Behav* 57(4):807–817.
- Davison AC, Hinkley DV (1997). *Bootstrap Methods and Their Application*. Cambridge University Press.
- Note: references are cited from the author's knowledge; DOIs were not re-checked online in this session (unverified).
- `steps/03_derived_tables/03_derived_tables.ipynb` (`build_gesture_intervals`, `build_bouts`, `build_bouts_phase`) and `steps/03_derived_tables/research/bout-definition.md`; `steps/INTERFACES.md` (refit functions, `bout_gap_s`); `wimid_pipeline_plan.md` §8 item 2.
