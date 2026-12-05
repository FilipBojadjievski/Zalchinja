# Step 09: Robustness and reporting

**Plan section:** wimid_pipeline_plan.md §8
**Status:** not started (notebook written, not run)
**Inputs:**
- `config/config_frozen.json`, `steps/02_calibration/outputs/config_frozen.sha256` (hash check)
- `wimid_preprocessed/config.json` (stage-01 defaults, for the config deviation check)
- `steps/{04_rq2_diary,06_rq3_utensil,07_rq5_rate,08_rq6_slowing}/R/headline.R` (refit functions `load_inputs_<rqN>()`, `headline_fit_<rqN>()`; contract in `steps/INTERFACES.md`)
- `steps/{04_rq2_diary,05_rq4_signal,06_rq3_utensil,07_rq5_rate,08_rq6_slowing}/outputs/headline_estimates.csv`
- `steps/05_rq4_signal/outputs/rq4_sensitivity.csv`, `steps/05_rq4_signal/outputs/effect_sizes.csv`
- `steps/*/STEP.md` (decisions logs, collected into the deviations log)

**Outputs** (all in `outputs/`):
- `lopo_estimates.csv` (long: one row per RQ × estimate × left-out participant), `lopo_summary.csv`, `fig_lopo_forest.png`
- `sensitivity_grid.csv` (formatted wide table), `sensitivity_grid_long.csv` (numeric long table), `sensitivity_grid.md`
- `multiplicity_holm.csv`, `multiplicity_bh_rq4.csv`
- `deviations_log.md`, `config_diff.csv`
- `final_table_rq2.csv/.md`, `final_table_rq3.csv/.md`, `final_table_rq4.csv/.md`, `final_table_rq5.csv/.md`, `final_table_rq6.csv/.md`
- `grras_checklist.md` (template for RQ2/RQ5)
- `refit_log.csv` (every refit: status, warnings, seconds), `refit_failures.csv`, `refit_consistency.csv`
- `run_info.json`, `session_info.txt`

Notebook: `09_robustness.ipynb` (R kernel, IRkernel). Seed: 20260909 (first code cell). Writes nothing outside `outputs/`.

## Goal
Check how much the headline results of RQ2–RQ6 depend on single participants and on analysis choices, correct for multiple testing, record every deviation from the plan and from `config_frozen.json`, and produce the final per-RQ tables. Concretely: (1) refit every headline model 11 times leaving one participant out and plot the range of each estimate; (2) build the sensitivity grid (primary; exclude RQ2 outliers; complete cases vs imputation; pure windows only; prominence ±2.5°; exclude low-agreement meals); (3) Holm across confirmatory tests and Benjamini–Hochberg across RQ4 features; (4) deviations log; (5) final tables, plus a GRRAS checklist for the RQ2/RQ5 agreement reporting.

## Checks / gate criteria
- [ ] `config_frozen.json` hash matches `steps/02_calibration/outputs/config_frozen.sha256` — result: (not run)
- [ ] All four `headline.R` files found and sourced — result: (not run)
- [ ] Primary refit (`variant = list()`) reproduces each step's `headline_estimates.csv` (max abs difference < 1e-6, or explained by Monte Carlo error for MI/bootstrap) — result: (not run)
- [ ] LOPO: 11 refits per R step, failures listed in `refit_failures.csv` — result: (not run)
- [ ] Sensitivity grid complete; cells that cannot be computed carry a note — result: (not run)
- [ ] Holm applied to all confirmatory rows with a p-value; BH recomputed for RQ4 features and matches step 05's `p_bh` — result: (not run)
- [ ] Deviations log rendered, config differences listed — result: (not run)

## Decisions and deviations
- 2026-12-02: notebook is `.ipynb` with IRkernel instead of `09_robustness.Rmd`, because the user asked for ipynb notebooks. See Deviations log.
- 2026-12-02: LOPO and sensitivity refits call each R step's `headline_fit_<rqN>()` (from `R/headline.R`) instead of reading saved `.rds` model objects, so that every variant is fitted by exactly the same code as the primary analysis. Research: research/lopo-sensitivity.md
- 2026-12-02: each refit is seeded with `SEED + task index`, so sequential and parallel runs give the same numbers. Parallel runs use a base-R `parallel` PSOCK cluster (works on Windows); each worker sources the `headline.R` files and loads the inputs once.
- 2026-12-02: Holm family = all rows with `confirmatory == TRUE` in the steps' `headline_estimates.csv` (because `wimid_research_details.md`, which should list the confirmatory tests, does not exist). BH is applied within each RQ4 contrast across features. Research: research/multiplicity-holm-bh.md
- 2026-12-02: RQ4 (Python step 05) is not refit here; its LOPO and pure-window variants are read from `rq4_sensitivity.csv`.
- 2026-12-02: prominence −2.5° is reported as "requires stage-01 rerun" (gestures below the frozen prominence are not stored), per `steps/INTERFACES.md`.

## Deviations log

This is the project's deviations log (CLAUDE.md: every deviation from `wimid_pipeline_plan.md` or from `config/config_frozen.json` is listed here). Format: `- YYYY-MM-DD · step · deviation — reason`. The notebook renders this section into `outputs/deviations_log.md`, together with an automatic comparison of `config/config_frozen.json` against the stage-01 defaults.

### Pipeline-wide
- 2026-12-02 · 04, 06, 07, 08, 09 · Analysis notebooks are `.ipynb` with the R kernel (IRkernel) instead of `.Rmd` — the user asked for ipynb notebooks; the R code is unchanged in substance.
- 2026-12-02 · all · Outputs go to each step's `steps/NN_<slug>/outputs/` instead of `results/rqN/` (and `derived/`, `results/robustness/`) — CLAUDE.md Rule 1 (one folder per step).
- 2026-12-02 · 01g · Gate 1 is its own step and notebook (`steps/01g_gate1_data_qc/`) instead of the end of stage 01 or the start of stage 02 — CLAUDE.md Rule 1.
- 2026-12-02 · 01 · Stage 01 writes `wimid_preprocessed/config.json` with string-valued parameters, not `config/config.json` — existing notebook left unchanged per CLAUDE.md; step 02 writes `config/config_frozen.json` with proper JSON types.
- 2026-12-02 · 04–09 · `wimid_research_details.md` (referenced by the plan for model specifications and the list of confirmatory tests) does not exist; model specifications were chosen per step and documented in each step's `research/` folder, and the confirmatory set is the `confirmatory == TRUE` rows of the steps' `headline_estimates.csv`.
- 2026-12-02 · 03 · The plan's `bouts` table is split into `bouts.parquet` (one row per bout) and `bouts_phase.parquet` (one row per meal × phase), because the two have different grains.

### From other steps
<!-- DEVIATIONS FROM OTHER STEPS: add entries below this line, one bullet each, same format. -->
<!-- Coordinator: append entries reported by steps 01g–08 here. Do not remove this marker. -->
- 2026-12-02 · 01 · Saved `wimid_preprocessing.ipynb` reads diary column `Subjects` but the raw file has `Subject`, and `DATA_ROOT` points to `WIMID/data` instead of `WIMID/WIMID/data` — both must be fixed before the stage-01 rerun.
- 2026-12-02 · 01g · 1.1 "~528 h" read as ±1 %; 1.5 "roughly 20–300 deg/s" read as hard bounds of 10–500; 1.6 "~0 h outside meals" read as ≤ max(60 s, 1 % of in-meal eating) per participant — the plan gives no tolerances.
- 2026-12-02 · 01g · 1.4 keeps the strict 0.95–1.05 g limit but blocks only if a units test (0.5–2 g) fails — 25 of 127 files read 1.05–1.07 g, a sensor offset rather than a unit error.
- 2026-12-02 · 01g · Report gives a strict PASS/FAIL plus a PROCEED/STOP decision, and assigns each check an `applies_to` scope — the plan mixes stop actions with exclusions.
- 2026-12-02 · 01g · 1.9 re-derives intake-type tokens from the raw diary instead of the stage-01 printout — that printout is not saved.
- 2026-12-02 · 02 · Calibration pair drawn from a restricted list (each with ≥ 1 counted meal, pair holds 6–25 % of counted meals) instead of a plain random draw — P05 holds 39 of 75 counted meals.
- 2026-12-02 · 02 · Axis and pitch sign suggested by code but frozen at stage-01 defaults unless a human sets an override; `PITCH_SIGN` key added to `config_frozen.json` — the axis mapping needs a visual check.
- 2026-12-02 · 02 · Prominence criterion uses (count + 0.5) and breaks ties toward 10°; "materially different" gyro cutoff = gain ≥ 0.05 in roll-feature AUC; sedentary and bout-gap thresholds from KDE valleys with plausibility ranges and default fallbacks; gyro comparison uses raw data within meals ± 10 min — the plan leaves these undefined.
- 2026-12-02 · 03 · In-meal gestures selected by time interval (as `meals_signal` does) rather than `gestures.meal_id` — so the plan's check 2 compares like with like.
- 2026-12-02 · 03 · 30-s bins, +2.5° prominence offset and the 0.8 / 0.95 / 0.1 % limits are notebook constants, not in `config_frozen.json`; `time_in_bouts_s` capped at phase length (floating-point rounding).
- 2026-12-02 · 04 · Sparse `tod_block` levels merged (night → evening); `study_day`/`meal_index` z-scored; MCD on (log count, log duration) only, because log rate is collinear with them.
- 2026-12-02 · 04 · Reactivity modelled as an NB GLMM on `n_gestures` with an offset and a Mundlak term, instead of a model on log rate; latency models on log(latency + 1 s); all mixed models fitted with glmmTMB.
- 2026-12-02 · 04 · `rq2_decisions.json` decision rules fixed in `research/rq2-decision-rules.md` (α = 0.05); confirmatory flags are provisional.
- 2026-12-02 · 05 · 18 window features, not 20 (the table has 18); `roll_mean` left out of PCA and the classifier (integrated-angle drift); `ipi_mean_s`/`ipi_cv` imputed with missing indicators.
- 2026-12-02 · 05 · Secondary contrast added (eating vs all non-eating), because the sedentary set is defined by `acc_dyn_sd_g`, which makes the primary contrast partly circular on movement features.
- 2026-12-02 · 05 · LMMs and the classifier fitted on every 5th window (no overlap), with per-participant caps and reweighting; sensitivity refits use fixed hyperparameters — run time and autocorrelation.
- 2026-12-02 · 05 · Confirmatory set chosen: mean held-out AUC > 0.5 and d_z of `gestures_per_min`; `rq4_utensil_bias.csv` has an extra `pooled` row.
- 2026-12-02 · 06 · Imputation uses mice PMM with participant fixed-effect dummies, not a 2l method (11 clusters; count 2l methods not on CRAN); interval censoring approximated by redrawing within the rounding interval in glmmTMB (true censoring only in brms).
- 2026-12-02 · 06 · `tod_block` collapsed to blocks of ≥ 20 meals; bootstrap and brms fits use complete cases even when imputation is primary; within–between person means recomputed in the analysis sample.
- 2026-12-02 · 06 · Confirmatory: fork vs hand and mixed vs hand; spoon (9 meals) is exploratory.
- 2026-12-02 · 07 · RQ5 is always complete-case (agreement needs an observed count); under "down-weight" rounded meals get weight 0.5 and the ICC stays unweighted; under "interval-censor" counts are redrawn within c ± 2.
- 2026-12-02 · 07 · `exclude_low_agreement` variant also drops gate-1 `sensitivity` exclusions, because `analysis_ok` already removes low-agreement meals; only `rq5_peak_skill_lograte` is confirmatory.
- 2026-12-02 · 08 · Primary phase and hazard models use random intercepts only; random slopes are a sensitivity — few participants, and the LOPO refits need a stable model.
- 2026-12-02 · 08 · Kissileff fits use cumulative gesture counts (not grams), need ≥ 10 gestures and are forced through the origin; tail variants drop meals with < 30 s left in the late third; only late-vs-early rate ratio is confirmatory.
- 2026-12-02 · 04–08 · `headline_estimates.csv` and `headline_fit_*()` carry an extra `note` column beyond INTERFACES.md.

## How to run the pipeline

Run from the project root, in this order. Each notebook must run top to bottom in a clean kernel. Notebook file names for steps 01g–08 follow the `steps/NN_<slug>/NN_<slug>.ipynb` convention; adjust if a step names its notebook differently.

| Order | Step | Command |
|---|---|---|
| 1 | 01 preprocessing (default config) | `jupyter nbconvert --to notebook --execute --inplace wimid_preprocessing.ipynb` |
| 2 | 01g Gate 1 | `jupyter nbconvert --to notebook --execute --inplace steps/01g_gate1_data_qc/01g_gate1_data_qc.ipynb` |
| 3 | 02 calibration + freeze | `jupyter nbconvert --to notebook --execute --inplace steps/02_calibration/02_calibration.ipynb` |
| 4 | 01 rerun with frozen values (manual override of the constants, see `steps/02_calibration/STEP.md`) | `jupyter nbconvert --to notebook --execute --inplace wimid_preprocessing.ipynb` |
| 5 | 01g Gate 1 recheck | `jupyter nbconvert --to notebook --execute --inplace steps/01g_gate1_data_qc/01g_gate1_data_qc.ipynb` |
| 6 | 03 derived tables | `jupyter nbconvert --to notebook --execute --inplace steps/03_derived_tables/03_derived_tables.ipynb` |
| 7 | 04 RQ2 diary (R) | `jupyter nbconvert --to notebook --execute --inplace steps/04_rq2_diary/04_rq2_diary.ipynb` |
| 8 | 05 RQ4 signal | `jupyter nbconvert --to notebook --execute --inplace steps/05_rq4_signal/05_rq4_signal.ipynb` |
| 9 | 06 RQ3 utensil (R) | `jupyter nbconvert --to notebook --execute --inplace steps/06_rq3_utensil/06_rq3_utensil.ipynb` |
| 10 | 07 RQ5 rate (R) | `jupyter nbconvert --to notebook --execute --inplace steps/07_rq5_rate/07_rq5_rate.ipynb` |
| 11 | 08 RQ6 slowing (R) | `jupyter nbconvert --to notebook --execute --inplace steps/08_rq6_slowing/08_rq6_slowing.ipynb` |
| 12 | 09 robustness (R) | `jupyter nbconvert --to notebook --execute --inplace steps/09_robustness/09_robustness.ipynb` |

Long-running R notebooks may need `--ExecutePreprocessor.timeout=-1` (no cell timeout). Step 09 options are set in its first code cell: `RUN_LOPO` (TRUE/FALSE), `PARALLEL` (TRUE/FALSE) and `N_WORKERS`.

R packages needed by step 09 itself: `jsonlite`, `ggplot2` (plus base `parallel`, `tools`, `stats`, `utils`). The sourced `headline.R` files need their own steps' packages.

## Research
- [lopo-sensitivity](research/lopo-sensitivity.md) — LOPO and sensitivity variants are refits through each step's `headline_fit_<rqN>()`; report the range of estimates and whether any refit crosses the null.
- [multiplicity-holm-bh](research/multiplicity-holm-bh.md) — Holm (FWER) across the confirmatory tests; Benjamini–Hochberg (FDR) within each RQ4 contrast across features; both via `stats::p.adjust`.
- [grras-reporting](research/grras-reporting.md) — GRRAS (Kottner et al. 2011) 15-item checklist used as the template for RQ2/RQ5 agreement reporting.

Data: WIMID v1.0, CC BY 4.0 — cite the WIMID Zenodo record and Stankoski, Jordan, Gjoreski & Luštrek (2021), *Sensors*.
