# Step 04: RQ2 diary reliability

**Plan section:** wimid_pipeline_plan.md §7 "Stage 04"
**Status:** not started (notebook written, not run)
**Inputs:**
- `steps/03_derived_tables/outputs/meals_analysis.parquet` (159 meals; schema in `steps/INTERFACES.md`)
- `config/config_frozen.json` + `steps/02_calibration/outputs/config_frozen.sha256` (hash check only)

**Outputs** (all in `outputs/`):
- `rq2_decisions.json` — `missing_mechanism`, `rounded_counts`, `evidence`, `seed` (read by steps 06, 07, 09)
- `rq2_outliers.csv` — meal_id, participant, out_univariate, out_mcd, out_any (read by steps 06, 07, 08, 09)
- `headline_estimates.csv` — headline-estimate format of `steps/INTERFACES.md` (+ `note` column)
- tables: `missingness_or.csv`, `missingness_lrt.csv`, `missingness_by_participant.csv`, `heaping_indices.csv`, `last_digit_table.csv`, `heaping_by_participant.csv`, `agreement_rounded.csv`, `agreement_meals.csv`, `reactivity_rr.csv`, `latency_summary.csv`, `latency_models.csv`, `rq2_outliers_detail.csv`
- figures: `fig_missingness_by_participant.png`, `fig_last_digit.png`, `fig_agreement_rounded.png`, `fig_reactivity.png`, `fig_latency.png`, `fig_mcd.png`, `fig_dharma_missingness.png`, `fig_dharma_reactivity.png`
- model objects: `model_missingness.rds`, `model_agreement.rds`, `model_reactivity.rds`, `model_latency_onset.rds`, `model_latency_offset.rds`, `mcd_fit.rds`
- `run_info.json`, `session_info.txt`

**Code:**
- `04_rq2_diary.ipynb` (IRkernel) — runs the analysis top to bottom, writes all outputs.
- `R/headline.R` — pure functions (no file writes): `load_inputs_rq2(root)`, `headline_fit_rq2(data, variant = list())`, plus the component fitters the notebook calls. Sourced by step 09 for leave-one-participant-out and the sensitivity grid.

**R packages:** arrow, jsonlite, glmmTMB, robustbase, ggplot2, scales (ggplot2 dependency), DHARMa; IRkernel for the kernel. `digest` is only a fallback for the config hash if `tools::sha256sum` is missing (R < 4.5). Base: stats, utils, tools.

**Seed:** `RQ2_SEED = 20260404` (defined in `R/headline.R`, set in the notebook's first code cell; used for the Monte-Carlo χ² p-values).

## Goal
Assess how reliable the self-reported food diary is, and fix how later stages treat missing and rounded intake counts. Specifically: (1) model which meals lack an intake count (all 159 meals); (2) measure heaping of reported counts on multiples of 5/10 and test the last-digit distribution (75 counted meals); (3) check whether rounded counts agree worse with the signal-based gesture counts than exact counts; (4) test measurement reactivity (does counting change the eating gesture rate?); (5) summarise and model onset/offset latency between the diary meal bounds and the first/last detected gesture; (6) flag outlying meals (univariate stage-01 flags + robust multivariate MCD). The two decisions in `rq2_decisions.json` drive the primary analyses of RQ3 (step 06) and RQ5 (step 07).

## Checks / gate criteria
- [ ] Config hash matches `steps/02_calibration/outputs/config_frozen.sha256` — result: (not run)
- [ ] `meals_analysis` has 159 rows, 75 counted — result: (not run)
- [ ] Missingness GLMM converged (pdHess) — result: (not run)
- [ ] `headline_fit_rq2(data)` reproduces the notebook's headline table — result: (not run)
- [ ] `rq2_decisions.json` written with valid values — result: (not run)
- [ ] `rq2_outliers.csv` has 159 rows — result: (not run)

## Decisions and deviations
- 2026-12-02: notebook is `.ipynb` with IRkernel instead of the plan's `.Rmd`, because the project uses R notebooks throughout (logged by the coordinator in `steps/09_robustness/STEP.md`).
- 2026-12-02: `wimid_research_details.md` does not exist; model specifications, indices and decision rules were chosen here and documented in `research/`. Research: research/missingness-model.md, research/heaping-indices.md, research/rq2-decision-rules.md
- 2026-12-02: `tod_block` level `night` (1 meal) merged into `evening` (rule: levels with < 5 meals are merged into the preceding level), because a 1-meal level cannot be estimated in the GLMM. Research: research/missingness-model.md
- 2026-12-02: `study_day` and `meal_index` are z-standardised (over the 159 meals) before entering the GLMMs, for numerical stability; ORs are per 1 SD. Research: research/missingness-model.md
- 2026-12-02: MCD uses (log intake_count, log duration) only. log rate = log count − log duration is an exact linear combination, so the 3-variable covariance is singular; the 2-variable Mahalanobis distance carries the same information. Research: research/mcd-outliers.md
- 2026-12-02: reactivity is modelled as an NB GLMM on `n_gestures` with offset log(duration_min) (instead of an LMM on log rate) so zero-gesture meals are kept and the effect is a rate ratio; within-person effect isolated with the person mean of "counted" (Mundlak). Research: research/reactivity-latency-models.md
- 2026-12-02: agreement analysis uses all `analysis_ok` counted meals (calibration participants included) as primary, non-calibration meals as a reported sensitivity row. Research: research/rounding-agreement.md
- 2026-12-02: all mixed models fitted with `glmmTMB` (one package for binomial, NB and Gaussian), not `lme4`.
- 2026-12-02: confirmatory flags in `headline_estimates.csv` are provisional (4 estimates marked confirmatory), pending the confirmatory list that `wimid_research_details.md` should define. Research: research/rq2-decision-rules.md

All deviations above must also appear in `steps/09_robustness/STEP.md` (coordinator).

## Research
- [missingness-model](research/missingness-model.md) — binomial GLMM, joint LRT of covariates + LRT of participant variance; sparse `tod_block` levels merged.
- [heaping-indices](research/heaping-indices.md) — Whipple-type indices for 5 and 10 on centred ranges, exact binomial tests, Myers-type last-digit index, Monte-Carlo χ² against uniform and a smooth NB reference.
- [rounding-agreement](research/rounding-agreement.md) — |log(signal/diary)| compared rounded vs exact by Gaussian LMM.
- [reactivity-latency-models](research/reactivity-latency-models.md) — NB GLMM with offset and Mundlak term for reactivity; LMM on log(latency + 1).
- [mcd-outliers](research/mcd-outliers.md) — reweighted FAST-MCD (alpha = 0.75), cut-off χ²₂(0.975).
- [rq2-decision-rules](research/rq2-decision-rules.md) — explicit rules that map the evidence to `missing_mechanism` and `rounded_counts`.
