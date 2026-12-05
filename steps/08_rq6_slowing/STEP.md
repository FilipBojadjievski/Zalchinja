# Step 08: RQ6 within-meal slowing

**Plan section:** wimid_pipeline_plan.md §7 "Stage 08: RQ6, within-meal slowing"
**Status:** not started (notebook written, not run)
**Inputs:**
- `steps/03_derived_tables/outputs/meals_analysis.parquet`, `gesture_intervals.parquet`, `bouts.parquet`, `bouts_phase.parquet`, `rq6_bins.parquet`
- `steps/05_rq4_signal/outputs/rq4_utensil_bias.csv` (utensil caveats / sensitivity exclusion)
- `steps/04_rq2_diary/outputs/rq2_outliers.csv` (variant `exclude_rq2_outliers` only)
- `steps/01g_gate1_data_qc/outputs/exclusions.csv` (variant `exclude_low_agreement` only; optional)
- `config/config_frozen.json` (+ hash check against `steps/02_calibration/outputs/config_frozen.sha256`; `PEAK_PROM_DEG` for the prominence variant)

**Outputs** (all in `outputs/`):
- `phase_rate_ratios.csv` — phase rate ratios (middle/late vs early, late vs middle) for every phase-model variant
- `headline_estimates.csv` — INTERFACES.md headline format (+ `note` column)
- `fig_dharma_phase_nb.png` (DHARMa residuals of the primary phase model)
- `kissileff_coefficients.csv`, `kissileff_summary.csv`, `kissileff_mixed_model.csv`, `fig_kissileff_quadratic.png`
- `gamm_log_igi_curve.csv`, `gamm_log_igi_contrasts.csv`, `fig_gamm_log_igi.png` (GAMM curve figure), `fig_gamm_log_igi_participants.png`
- `hazard_estimates.csv`, `hazard_curve.csv`, `fig_hazard_curve.png`
- `bout_decomposition.csv` (decomposition table), `bout_decomposition_meals.csv`, `bout_structure_by_phase.csv`
- `moderators.csv`, `sensitivity.csv` (tail exclusion 10 % / 120 s, prominence +2.5°, detection-biased utensils excluded, random slopes), `utensil_caveats.csv`, `diagnostics.csv`
- `models/*.rds` (phase GLMMs, phase moderator models, Kissileff coefficient models, GAMMs, hazard GLMMs and hazard GAM)
- `run_info.json`, `session_info.txt`

Code: `08_rq6_slowing.ipynb` (IRkernel) sources `R/headline.R`, which holds `load_inputs_rq6(root)` and `headline_fit_rq6(data, variant = list())` for step 09.

## Goal
Test whether the eating (wrist-gesture) rate slows within a meal. Using all `analysis_ok`, non-calibration meals of at least 5 min, fit a phase NB GLMM (gesture counts per meal third with a log-duration offset), per-meal Kissileff quadratic fits of the cumulative gesture curve, a GAMM on log inter-gesture intervals, and a piecewise-exponential (binned Poisson/NB) hazard model. Then decompose any slowing into "less time spent in bouts" versus "slower eating within bouts", and check moderators (utensil, duration, time of day) and sensitivity to excluding the end of each meal.

## Checks / gate criteria
- [ ] Config hash matches `steps/02_calibration/outputs/config_frozen.sha256` — result: (not run)
- [ ] Gesture counts in `gesture_intervals` match `bouts_phase.n_gestures` per meal × phase — result: (not run)
- [ ] Phase NB GLMM converges (positive-definite Hessian); DHARMa dispersion / zero-inflation tests reported — result: (not run)
- [ ] Random phase slope by participant: converged? used as sensitivity only — result: (not run)
- [ ] GAMM `gam.check` basis dimension adequate (k-index), residual AR(1) handled — result: (not run)
- [ ] Decomposition identity log r = log share + log within-bout rate + log residual holds to 1e-8 — result: (not run)
- [ ] Headline: late-vs-early rate ratio (95% CI) — result: (not run)
- [ ] Headline: hazard rate ratio meal end vs start (95% CI) — result: (not run)

## Decisions and deviations
- 2026-12-02: format is an R Jupyter notebook (`.ipynb`, IRkernel) instead of `08_rq6_slowing.Rmd`, per `steps/INTERFACES.md` (deviation logged by the coordinator in `steps/09_robustness/STEP.md`).
- 2026-12-02: `wimid_research_details.md` does not exist, so the model specifications below were chosen here and documented in `research/`. The confirmatory estimate is the late-vs-early phase rate ratio; all other estimates are secondary/descriptive.
- 2026-12-02: primary phase model uses random intercepts `(1 | participant/meal_id)`; the random phase slope by participant is fitted as a sensitivity and used only if it converges, so that leave-one-participant-out refits in step 09 use a stable model. Research: research/phase-nb-glmm.md
- 2026-12-02: Kissileff fits are on cumulative gesture count (not grams) and are constrained through the origin (no intake at t = 0); a free-intercept fit and a duration-normalised fit are reported too. Research: research/kissileff-cumulative-intake.md
- 2026-12-02: GAMM uses `mgcv::bam` with an AR(1) residual within meal; the censored last interval of each meal is excluded in the primary fit and included in a sensitivity fit. Research: research/gamm-log-igi.md, research/end-of-meal-censoring.md
- 2026-12-02: hazard model = piecewise-exponential model on 30-s bins with NB2 family (gamma frailty for overdispersion), linear in `bin_mid_t_norm` for the headline and a penalised smooth for the curve. Research: research/piecewise-exponential-hazard.md
- 2026-12-02: bout decomposition is an exact three-term log identity (time-in-bouts share, within-bout rate, residual for gestures outside timed bouts) on paired late-minus-early differences per meal, with a participant-cluster bootstrap. Research: research/bout-decomposition.md
- 2026-12-02: tail-exclusion sensitivity drops gestures and exposure after D − 0.1·D and after D − 120 s; meals whose late phase would keep < 30 s are dropped from that variant. Research: research/end-of-meal-censoring.md
- 2026-12-02: `headline_fit_rq6` returns an extra `note` column; variant `missing` does not apply (RQ6 uses no diary counts) and returns primary estimates with a note; `exclude_low_agreement` drops `low_agreement` meals and meal-level `applies_to = sensitivity` exclusions (may be identical to primary because `analysis_ok` already requires agreement ≥ 0.95). Extra optional variant key `tail` (`list(frac = 0.1)` or `list(sec = 120)`) is used by the notebook.

## Research
- [phase-nb-glmm](research/phase-nb-glmm.md) — NB2 GLMM with log phase-duration offset, random intercepts primary, random phase slope as sensitivity.
- [kissileff-cumulative-intake](research/kissileff-cumulative-intake.md) — quadratic cumulative-intake curve; negative quadratic term = deceleration.
- [gamm-log-igi](research/gamm-log-igi.md) — `bam` with factor-smooth participant curves, meal random intercept, AR(1) residuals.
- [piecewise-exponential-hazard](research/piecewise-exponential-hazard.md) — binned counts with log-exposure offset are a piecewise-exponential hazard model.
- [bout-decomposition](research/bout-decomposition.md) — exact additive log-rate decomposition into bout share, within-bout rate and residual.
- [end-of-meal-censoring](research/end-of-meal-censoring.md) — last interval is right-censored by Meal_end; exclusion primary, inclusion and tail-trim as sensitivities.
