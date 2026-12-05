# Step 07: RQ5, rate estimation

**Plan section:** wimid_pipeline_plan.md §7 "Stage 07: RQ5, rate estimation"
**Status:** not started (notebook written, not run)
**Inputs:**
- `steps/03_derived_tables/outputs/meals_analysis.parquet` (159 meals; uses `intake_count`, `count_missing`, `duration_min`, `log_duration`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm`, `n_gestures`, `n_gestures_prom_plus`, `utensil`, `rounded_count`, `analysis_ok`, `is_calibration`, `low_agreement`, `participant`, `meal_id`)
- `steps/04_rq2_diary/outputs/rq2_decisions.json` (`rounded_counts`, `missing_mechanism`)
- `steps/04_rq2_diary/outputs/rq2_outliers.csv` (`out_any`, for the `exclude_rq2_outliers` variant)
- `steps/05_rq4_signal/outputs/rq4_utensil_bias.csv` (per-utensil recall and `bias_flag`, for caveats)
- `steps/01g_gate1_data_qc/outputs/exclusions.csv` (optional; only rows with `applies_to = sensitivity`, for the `exclude_low_agreement` variant)
- `config/config_frozen.json` + `steps/02_calibration/outputs/config_frozen.sha256` (hash check; the step stops on mismatch)

**Outputs** (all in `outputs/`):
- `agreement.csv`: one row per method × scale × statistic (bias, LoA, ICC(A,1), CCC, Deming, proportional bias), with cluster-bootstrap CIs
- `skill_scores.csv`: skill scores (log-rate and count) for peak, spectral and personally calibrated signal, with CIs
- `analysis_flow.csv`, `deming.csv`, `personal_calibration.csv`, `error_model.csv`, `rounding_sensitivity.csv`, `utensil_caveats.csv`, `utensil_sensitivity.csv`, `prominence_variant.csv`
- `headline_estimates.csv` (INTERFACES headline format, + `note` column)
- figures: `fig_scatter_rates.png`, `fig_ba_raw.png`, `fig_ba_log.png`, `fig_skill.png`, `fig_deming.png`, `fig_personal_calibration.png`
- model objects: `rq5_models.rds` (error model fits, LoA mixed models, bootstrap draws), `rq5_analysis_data.rds`
- `run_info.json`, `session_info.txt`
- code: `R/headline.R` (`load_inputs_rq5(root)`, `headline_fit_rq5(data, variant)`) is sourced by the notebook and by step 09

Notebook: `07_rq5_rate.ipynb` (IRkernel), not `07_rq5_rate.Rmd` as in the plan (see decisions).

## Goal
Decide how well the wrist signal estimates eating rate (intakes per minute) at the meal level. Compare the peak-based rate (`gesture_rate_peak_pm`) and the spectral rate (`gesture_rate_spec_pm`) with the diary rate (`intake_count / duration_min`) on counted, `analysis_ok`, non-calibration meals. Report repeated-measures Bland–Altman bias and limits of agreement on raw and log scales, ICC(A,1) and Lin's CCC with participant-cluster bootstrap CIs, a skill score against a duration-only baseline, Deming regression, the gain from a leave-one-meal-out personal calibration, and an error model that asks whether the error depends on utensil, meal duration or a rounded diary count.

## Checks / gate criteria
- [ ] Config hash matches `steps/02_calibration/outputs/config_frozen.sha256` — result: _
- [ ] Analysis set = counted & `analysis_ok` & `!is_calibration` & signal rate > 0 — result: n meals _, n participants _
- [ ] Meals per participant reported (the raw diary has 39 of 75 counted meals from P05, so clustering matters) — result: _
- [ ] Closed-form repeated-measures LoA (Bland & Altman 2007) agree with the mixed-model LoA (`lme4`) to 2 decimals — result: _
- [ ] Own ICC(A,1) agrees with `irr::icc(model="twoway", type="agreement", unit="single")` — result: _
- [ ] Bootstrap: share of failed replicates < 5% — result: _
- [ ] Rounded-count handling follows `rq2_decisions.json$rounded_counts` — result: _
- [ ] Utensils flagged in `rq4_utensil_bias.csv` are listed as caveats, with a sensitivity that drops them — result: _
- [ ] Headline skill score (peak, log rate) with 95% CI — result: _
- [ ] Notebook runs top to bottom in a clean kernel — result: _

### GRRAS reporting checklist (Kottner et al. 2011)
- [ ] 1 Title/abstract: identify the study as an agreement study (signal vs diary rate)
- [ ] 2 Background: name the measured construct (eating rate, intakes/min) and why agreement is needed
- [ ] 3 Subject population: free-living adults in WIMID, counted meals; sampling as in the release
- [ ] 4 Rater/method population: two signal methods (peak, spectral) against one self-reported reference (diary)
- [ ] 5 Sample size rationale: none a priori (fixed dataset); n meals / n participants reported, CI width shown
- [ ] 6 Sampling method: all eligible meals (counted, analysis_ok, non-calibration)
- [ ] 7 Measurement/rating process: diary self-count; peak detection with frozen `PEAK_PROM_DEG`; spectral dominant frequency (Welch, 60-s segments; frequency resolution floor noted)
- [ ] 8 Independence of measurements: methods are blind to each other (diary written by participant, signal computed afterwards)
- [ ] 9 Statistical analysis: RM Bland–Altman, ICC(A,1) two-way absolute agreement single measure, Lin's CCC, participant-cluster bootstrap, skill score, Deming
- [ ] 10 Number of subjects/meals and of measurements per subject; dropouts/exclusions with reasons
- [ ] 11 Sample characteristics (duration, utensil mix, rates)
- [ ] 12 Estimates with CIs (bias, LoA, ICC, CCC, skill)
- [ ] 13 Discussion of practical relevance of the agreement (is the LoA width usable?)
- [ ] 14 Auxiliary material: tables and code in `outputs/` and `R/`
- [ ] 15 Report clustering (repeated meals per person) and the scale (raw vs log) for every statistic

## Decisions and deviations
- 2026-12-02: notebook is `07_rq5_rate.ipynb` with the IRkernel instead of `07_rq5_rate.Rmd`, because the project uses notebooks for every step (INTERFACES.md). Deviation logged by the coordinator in `steps/09_robustness/STEP.md`.
- 2026-12-02: `wimid_research_details.md` does not exist; methods below were chosen here and are documented in `research/`.
- 2026-12-02: repeated-measures LoA use the Bland & Altman (2007) one-way variance-components method (true value varies), checked against a random-intercept mixed model; log scale is the headline scale for bias/LoA (multiplicative error). Research: research/repeated-measures-bland-altman.md
- 2026-12-02: ICC(A,1) (two-way, absolute agreement, single measure, methods as fixed "raters") and Lin's CCC are computed on the raw rate scale (headline) and log scale (secondary). CIs: participant-cluster percentile bootstrap, B = 2000 in the notebook, 1000 in `headline_fit_rq5` (variant key `n_boot`). Research: research/icc-ccc-choice.md, research/cluster-bootstrap.md
- 2026-12-02: skill score = 1 − MSE(signal) / MSE(baseline), headline on log rate (primary) and on counts (secondary); baseline = leave-one-participant-out OLS of log count on log duration (log scale) and of count on duration (count scale). Confirmatory: only the peak log-rate skill score, one-sided bootstrap p for skill ≤ 0. Research: research/skill-score-baseline.md
- 2026-12-02: Deming regression on the log scale with error-variance ratio 1 (no replicate data to estimate it), sensitivity at 0.5 and 2. Research: research/deming-error-ratio.md
- 2026-12-02: personal calibration is leave-one-meal-out within participant; primary = multiplicative rescaling (log-scale offset), secondary = linear rescaling on the raw scale (needs ≥ 3 other meals); participants with no other counted meal fall back to a LOPO population factor. Research: research/personal-calibration.md
- 2026-12-02: rounded diary counts follow `rq2_decisions.json`: `treat-as-exact` → weight 1; `down-weight` → weight 0.5 for `rounded_count` meals (weighted bias, mixed-model LoA, CCC, skill; ICC unweighted); `interval-censor` → counts drawn uniformly from {c−2,…,c+2}, point estimates averaged over 20 draws, one fresh draw per bootstrap replicate. All three are reported in `rounding_sensitivity.csv`. Research: research/rounded-count-handling.md
- 2026-12-02: the `missing` variant does not apply: agreement needs an observed diary count, so RQ5 is complete-case whatever `missing_mechanism` says; `missing = "mi"` returns NA rows with a note.
- 2026-12-02: `exclude_low_agreement` is already implied by `analysis_ok` (label_agreement ≥ 0.95); the variant additionally drops meals listed in gate-1 `exclusions.csv` with `applies_to = sensitivity`.
- 2026-12-02: meals with a non-positive or missing signal rate are dropped per method (needed for the log scale); the number dropped is printed.

## Research
- [repeated-measures-bland-altman](research/repeated-measures-bland-altman.md) — B&A 2007 variance-components LoA (closed form), mixed-model check; log scale is headline.
- [icc-ccc-choice](research/icc-ccc-choice.md) — ICC(A,1) per McGraw & Wong 1996 and Lin's CCC 1989; both reported, raw scale headline.
- [cluster-bootstrap](research/cluster-bootstrap.md) — resample participants (Field & Welsh 2007); percentile CIs; few clusters make CIs approximate.
- [skill-score-baseline](research/skill-score-baseline.md) — MSE skill score (Murphy 1988) vs LOPO duration-only regression; log-rate primary.
- [deming-error-ratio](research/deming-error-ratio.md) — λ = 1 on the log scale, sensitivity 0.5/2; mcr package.
- [personal-calibration](research/personal-calibration.md) — LOMO multiplicative rescaling within participant.
- [rounded-count-handling](research/rounded-count-handling.md) — how the three RQ2 rounding decisions are applied.
