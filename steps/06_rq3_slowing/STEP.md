# Step 06: RQ3 within-meal slowing

**Plan section:** wimid_pipeline_plan.md §7 "Stage 06: RQ3, within-meal slowing" (former RQ6, former step 08)
**Status:** not started (notebook written, not run)
**Inputs:**
- `steps/03_derived_tables/outputs/meals_analysis.parquet`, `gesture_intervals.parquet`, `bouts.parquet`, `bouts_phase.parquet`, `rq3_bins.parquet`
- `steps/04_rq2_signal/outputs/rq2_utensil_bias.csv` (RQ2 detection recall per utensil: utensil moderator interpretation, caveats, sensitivity exclusion)
- `steps/01g_gate1_data_qc/outputs/exclusions.csv` (variant `exclude_low_agreement` only; optional)
- `config/config_frozen.json` (+ hash check against `steps/02_calibration/outputs/config_frozen.sha256`; `BOUT_GAP_S` for the bout tables, `PEAK_PROM_DEG` for the prominence variant)

**Outputs** (all in `outputs/`; the plan's `results/rq3/`):
- `phase_rate_ratios.csv` — phase rate ratios (middle/late vs early, late vs middle) for every phase-model variant
- `headline_estimates.csv` — INTERFACES.md headline format, `rq = "RQ3"`, estimate_id prefix `rq3_`
- `fig_dharma_phase_nb.png` (DHARMa residuals of the primary phase model)
- `kissileff_coefficients.csv`, `kissileff_summary.csv`, `kissileff_mixed_model.csv`, `fig_kissileff_quadratic.png`
- `gamm_log_igi_curve.csv`, `gamm_log_igi_contrasts.csv`, `fig_gamm_log_igi.png` (GAMM curve figure), `fig_gamm_log_igi_participants.png`
- `hazard_estimates.csv`, `hazard_curve.csv`, `fig_hazard_curve.png`
- `bout_decomposition.csv` (decomposition table), `bout_decomposition_meals.csv`, `bout_structure_by_phase.csv`
- `moderators.csv` (utensil rows carry `utensil_recall`, `utensil_bias_flag`, `detection_bias_caveat`), `sensitivity.csv` (tail exclusion 10 % / 120 s, prominence +2.5°, bout gap ± 10 s, detection-biased utensils excluded, random slopes), `utensil_caveats.csv`, `diagnostics.csv`
- `models/*.rds` (phase GLMMs, phase moderator models, Kissileff coefficient models, GAMMs, hazard GLMMs and hazard GAM)
- `run_info.json` (includes seed and `bout_gap_s`), `session_info.txt`

Code: `06_rq3_slowing.ipynb` (IRkernel) sources `R/headline.R`, which holds `load_inputs_rq3(root)` and `headline_fit_rq3(data, variant = list())` for step 07.
Variant keys of `headline_fit_rq3`: `exclude_participant`, `exclude_low_agreement`, `prominence` (`"frozen"` | `"plus2.5"`; `"minus2.5"` → NA rows), `bout_gap_s` (NULL = `BOUT_GAP_S`), `missing` / `rounded` (RQ1-only: non-default → NA rows with a note), and the step-internal `tail`.
Headline rows: `rq3_phase_rr_late_vs_early` (confirmatory), `rq3_phase_rr_middle_vs_early`, `rq3_hazard_rr_end_vs_start`, `rq3_bout_share_ratio_late_vs_early`, `rq3_within_bout_rate_ratio_late_vs_early`.

## Goal
Test whether the eating (wrist-gesture) rate slows within a meal. Using all `analysis_ok`, non-calibration meals of at least 5 min, fit a phase NB GLMM (gesture counts per meal third with a log-duration offset), per-meal Kissileff quadratic fits of the cumulative gesture curve, a GAMM on log inter-gesture intervals, and a piecewise-exponential (binned NB) hazard model. Then decompose any slowing into "less time spent in bouts" versus "slower eating within bouts", and check moderators (utensil, read against the RQ2 detection recall in `rq2_utensil_bias.csv`; duration; time of day) and sensitivity to excluding the end of each meal.

## Checks / gate criteria
- [ ] Config hash matches `steps/02_calibration/outputs/config_frozen.sha256` — result: (not run)
- [ ] Gesture counts in `gesture_intervals` match `bouts_phase.n_gestures` per meal × phase — result: (not run)
- [ ] Bout tables rebuilt in `R/headline.R` at the frozen `BOUT_GAP_S` reproduce step-03 `bouts` / `bouts_phase` (bout count equal, `time_in_bouts_s` and `within_bout_rate_pm` equal up to rounding) — result: (not run)
- [ ] Bin recount from `gesture_intervals` matches `rq3_bins.n_gestures` — result: (not run)
- [ ] Phase NB GLMM converges (positive-definite Hessian); DHARMa dispersion / zero-inflation tests reported — result: (not run)
- [ ] Random phase slope by participant: converged? used as sensitivity only — result: (not run)
- [ ] GAMM `gam.check` basis dimension adequate (k-index), residual AR(1) handled — result: (not run)
- [ ] Decomposition identity log r = log share + log within-bout rate + log residual holds to 1e-8 — result: (not run)
- [ ] `headline_fit_rq3()` reproduces the notebook's phase model and decomposition LMM — result: (not run)
- [ ] Headline: late-vs-early rate ratio (95% CI) — result: (not run)
- [ ] Headline: hazard rate ratio meal end vs start (95% CI) — result: (not run)
- [ ] Utensil moderator read against `rq2_utensil_bias.csv` (flagged utensils listed) — result: (not run)

## Decisions and deviations
- 2026-12-02: format is an R Jupyter notebook (`.ipynb`, IRkernel) instead of the plan's `.Rmd`, per `steps/INTERFACES.md` (deviation logged by the coordinator in `steps/07_robustness/STEP.md`).
- 2026-12-02: `wimid_research_details.md` does not exist, so the model specifications below were chosen here and documented in `research/`. The confirmatory estimate is the late-vs-early phase rate ratio; all other estimates are secondary/descriptive.
- 2026-12-02: primary phase model uses random intercepts `(1 | participant/meal_id)`; the random phase slope by participant is fitted as a sensitivity and used only if it converges, so that leave-one-participant-out refits in step 07 use a stable model. Research: research/phase-nb-glmm.md
- 2026-12-02: Kissileff fits are on cumulative gesture count (not grams) and are constrained through the origin (no intake at t = 0); a free-intercept fit and a duration-normalised fit are reported too. Research: research/kissileff-cumulative-intake.md
- 2026-12-02: GAMM uses `mgcv::bam` with an AR(1) residual within meal; the censored last interval of each meal is excluded in the primary fit and included in a sensitivity fit. Research: research/gamm-log-igi.md, research/end-of-meal-censoring.md
- 2026-12-02: hazard model = piecewise-exponential model on 30-s bins with NB2 family (gamma frailty for overdispersion), linear in `bin_mid_t_norm` for the headline and a penalised smooth for the curve. Research: research/piecewise-exponential-hazard.md
- 2026-12-02: bout decomposition is an exact three-term log identity (time-in-bouts share, within-bout rate, residual for gestures outside timed bouts) on paired late-minus-early differences per meal, with a participant-cluster bootstrap. Research: research/bout-decomposition.md
- 2026-12-02: tail-exclusion sensitivity drops gestures and exposure after D − 0.1·D and after D − 120 s; meals whose late phase would keep < 30 s are dropped from that variant. Research: research/end-of-meal-censoring.md
- 2026-12-02: `headline_fit_rq3` returns an extra `note` column; `exclude_low_agreement` drops `low_agreement` meals and meal-level `applies_to = sensitivity` exclusions (may be identical to primary because `analysis_ok` already requires agreement ≥ 0.95). Extra optional variant key `tail` (`list(frac = 0.1)` or `list(sec = 120)`) is used by the notebook.
- 2026-12-05: renumbered to the narrowed plan: step 08 → 06, RQ6 → RQ3 (folder `06_rq3_slowing`, notebook `06_rq3_slowing.ipynb`, functions `load_inputs_rq3` / `headline_fit_rq3` and all helpers/constants `rq3_` / `RQ3_`, `rq = "RQ3"`, estimate_id prefix `rq3_`), input `rq3_bins.parquet` (was `rq6_bins.parquet`), robustness step 09 → 07, because the plan now covers only RQ1–RQ3 and INTERFACES.md fixes the new IDs.
- 2026-12-05: utensil detection bias is read from `steps/04_rq2_signal/outputs/rq2_utensil_bias.csv` (was the former RQ4 file in step 05), because the signal step is now step 04 / RQ2.
- 2026-12-05: removed the `exclude_rq2_outliers` variant and the `rq2_outliers.csv` input, because the former RQ2 (diary reliability, outlier detection) is out of scope (INTERFACES.md).
- 2026-12-05: `missing` and `rounded` variant keys are accepted but any non-default value now returns NA rows with a note (previously `missing` returned the primary estimates with a note), because INTERFACES.md requires NA rows for variants that do not apply; RQ3 uses no diary counts.
- 2026-12-05: added variant `bout_gap_s` (NULL = `BOUT_GAP_S` of `config_frozen.json`) for the plan §8 bout-gap ± 10 s sensitivity. `prepare_rq3()` now always rebuilds bout membership and the `bouts` / `bouts_phase` tables from `gesture_intervals` with the step-03 definitions (new bout when the previous gesture's `igi_s` ≥ gap), in memory; the notebook checks that the rebuild reproduces step 03 at the frozen gap. Under the prominence +2.5° and tail variants, inter-gesture intervals are recomputed after dropping gestures (previously the prominence variant kept the step-03 intervals). Research: research/bout-decomposition.md
- 2026-12-05: added two secondary (non-confirmatory) headline rows, `rq3_bout_share_ratio_late_vs_early` and `rq3_within_bout_rate_ratio_late_vs_early` (Gaussian LMM on paired log differences), because the phase and hazard rows do not depend on the bout gap, so without them the plan's bout-gap ± 10 s variant would not change any headline estimate. Research: research/bout-decomposition.md
- 2026-12-05: the utensil moderator rows are joined with RQ2 recall (`utensil_recall`, `utensil_bias_flag`) from `rq2_utensil_bias.csv`, per plan §7 ("utensil, read against `rq2_utensil_bias.csv`").
- 2026-12-05: no dropped stage-01 columns are used (`gesture_rate_peak_pm`, `gesture_rate_spec_pm`, `rate_per_min`, `onset_latency_s`, `offset_latency_s`, `rz_*`, `out_*`); columns are selected explicitly.

## Research
- [phase-nb-glmm](research/phase-nb-glmm.md) — NB2 GLMM with log phase-duration offset, random intercepts primary, random phase slope as sensitivity.
- [kissileff-cumulative-intake](research/kissileff-cumulative-intake.md) — quadratic cumulative-intake curve; negative quadratic term = deceleration.
- [gamm-log-igi](research/gamm-log-igi.md) — `bam` with factor-smooth participant curves, meal random intercept, AR(1) residuals.
- [piecewise-exponential-hazard](research/piecewise-exponential-hazard.md) — binned counts with log-exposure offset are a piecewise-exponential hazard model.
- [bout-decomposition](research/bout-decomposition.md) — exact additive log-rate decomposition into bout share, within-bout rate and residual; bout-gap ± 10 s variant rebuilds bouts in memory and is reported through two secondary headline rows.
- [end-of-meal-censoring](research/end-of-meal-censoring.md) — last interval is right-censored by Meal_end; exclusion primary, inclusion and tail-trim as sensitivities.
- Cross-step: [steps/03_derived_tables/research/bout-definition.md](../03_derived_tables/research/bout-definition.md) — bout criterion and per-phase bout measures (reused unchanged by the in-memory rebuild).
