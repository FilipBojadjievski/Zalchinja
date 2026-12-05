# Step 07: Robustness and reporting

**Plan section:** wimid_pipeline_plan.md §8 "Stage 07: Robustness and reporting"
**Status:** not started (notebook written, not run)
**Inputs:**
- `config/config_frozen.json`, `steps/02_calibration/outputs/config_frozen.sha256` (hash check; `BOUT_GAP_S` for the bout-gap variants)
- `wimid_preprocessed/config.json` (stage-01 defaults, for the config deviation check)
- `steps/05_rq1_utensil/R/headline.R`, `steps/06_rq3_slowing/R/headline.R` (refit functions `load_inputs_rq1()`/`headline_fit_rq1()` and `load_inputs_rq3()`/`headline_fit_rq3()`; contract in `steps/INTERFACES.md`)
- `steps/05_rq1_utensil/outputs/rq1_count_decisions.json` (primary missing-data and rounding handling, used to label the grid)
- `steps/{04_rq2_signal,05_rq1_utensil,06_rq3_slowing}/outputs/headline_estimates.csv`
- `steps/04_rq2_signal/outputs/rq2_sensitivity.csv`, `steps/04_rq2_signal/outputs/effect_sizes.csv`
- `steps/*/STEP.md` (decisions logs, collected into the deviations log)

**Outputs** (all in `outputs/`):
- `lopo_estimates.csv` (long: one row per RQ × estimate × left-out participant), `lopo_summary.csv`, `fig_lopo_forest.png`
- `sensitivity_grid.csv` (formatted wide table), `sensitivity_grid_long.csv` (numeric long table), `sensitivity_grid.md`
- `multiplicity_holm.csv`, `multiplicity_bh_rq2.csv`
- `deviations_log.md`, `config_diff.csv`
- `final_table_rq1.csv/.md`, `final_table_rq2.csv/.md`, `final_table_rq3.csv/.md`
- `refit_log.csv` (every refit: status, warnings, seconds), `refit_failures.csv`, `refit_consistency.csv`
- `run_info.json`, `session_info.txt`

Notebook: `07_robustness.ipynb` (R kernel, IRkernel). Seed: 20260909 (first code cell). Writes nothing outside `outputs/`.

## Goal
Check how much the headline results of RQ1 (utensil effect), RQ2 (signal signature) and RQ3 (within-meal slowing) depend on single participants and on analysis choices, correct for multiple testing, record every deviation from the plan and from `config_frozen.json`, and produce the final tables. Concretely: (1) refit every headline model 11 times leaving one participant out and plot the range of each estimate (RQ2 LOPO read from step 04); (2) build the sensitivity grid with the variants primary; complete cases vs imputation (RQ1); rounded counts treated as exact vs the chosen handling (RQ1); pure windows only (RQ2); prominence ±2.5° (RQ1 secondary, RQ3; −2.5° not computed); bout gap ±10 s (RQ3); exclude low-agreement meals; (3) Holm across the confirmatory tests of RQ1–RQ3 and Benjamini–Hochberg across the RQ2 features; (4) deviations log; (5) final tables, one per RQ plus the sensitivity grid.

## Checks / gate criteria
- [ ] `config_frozen.json` hash matches `steps/02_calibration/outputs/config_frozen.sha256` — result: (not run)
- [ ] Both `headline.R` files (steps 05, 06) found and sourced, `load_inputs_rq1/rq3` and `headline_fit_rq1/rq3` defined — result: (not run)
- [ ] Primary refit (`variant = list()`) reproduces each R step's `headline_estimates.csv` (max abs difference < 1e-6, or explained by Monte Carlo error for MI/bootstrap) — result: (not run)
- [ ] LOPO: 11 refits per R step, failures listed in `refit_failures.csv`; RQ2 `lopo_*` rows present in `rq2_sensitivity.csv` — result: (not run)
- [ ] Sensitivity grid complete; cells that cannot be computed or do not apply carry a note — result: (not run)
- [ ] Holm applied to all confirmatory rows (RQ1–RQ3) with a p-value; BH recomputed for RQ2 features and matches step 04's `p_bh` — result: (not run)
- [ ] Deviations log rendered, config differences listed — result: (not run)

## Decisions and deviations
- 2026-12-02: notebook is `.ipynb` with IRkernel instead of `.Rmd`, because the user asked for ipynb notebooks. See Deviations log.
- 2026-12-02 (updated 2026-12-05): LOPO and sensitivity refits call each R step's `headline_fit_rq1()` / `headline_fit_rq3()` (from `R/headline.R`) instead of reading saved `.rds` model objects, so that every variant is fitted by exactly the same code as the primary analysis. Research: research/lopo-sensitivity.md
- 2026-12-02: each refit is seeded with `SEED + 1000 × RQ index + task index`, so sequential and parallel runs give the same numbers. Parallel runs use a base-R `parallel` PSOCK cluster (works on Windows); each worker sources the `headline.R` files and loads the inputs once.
- 2026-12-02 (updated 2026-12-05): Holm family = all rows with `confirmatory == TRUE` in the `headline_estimates.csv` of steps 04–06 (RQ1–RQ3), because `wimid_research_details.md`, which should list the confirmatory tests, does not exist. BH is applied within each RQ2 contrast across features. Research: research/multiplicity-holm-bh.md
- 2026-12-02 (updated 2026-12-05): RQ2 (Python step 04, formerly RQ4 in step 05) is not refit here; its LOPO and pure-window variants are read from `steps/04_rq2_signal/outputs/rq2_sensitivity.csv`.
- 2026-12-02: prominence −2.5° is reported as "not computed (requires stage-01 rerun)" (gestures below the frozen prominence are not stored), per `steps/INTERFACES.md`.
- 2026-12-05: scope rework. Refits cover only `rq1` (step 05) and `rq3` (step 06); the former RQ2 diary and RQ5 rate handling, the `exclude_rq2_outliers` grid variant, the GRRAS checklist (`grras_checklist.md`) and `research/grras-reporting.md` were removed (GRRAS applied only to the dropped agreement RQs). Final tables are `final_table_rq1/rq2/rq3` plus the sensitivity grid.
- 2026-12-05: each grid variant is refitted only for the R RQs it applies to (missing / rounded: RQ1; prominence +2.5°, exclude low-agreement: RQ1 and RQ3; bout gap: RQ3); other cells read "n/a (… only)". The contract would return NA rows anyway; skipping them saves refits. Research: research/lopo-sensitivity.md
- 2026-12-05: "rounded counts treated as exact vs the chosen handling" is one column, `rounded = "treat-as-exact"`, compared with the primary column (which uses the handling chosen in `rq1_count_decisions.json`). If the chosen handling is itself treat-as-exact, the column repeats the primary analysis; `sensitivity_grid.md` states the chosen handling.
- 2026-12-05: bout-gap variants are `bout_gap_s = BOUT_GAP_S − 10` and `BOUT_GAP_S + 10`, with `BOUT_GAP_S` read from `config/config_frozen.json`; the −10 s variant is dropped (with a warning) if it would be ≤ 0 s.
- 2026-12-05: the "exclude low-agreement meals" variant is not available for RQ2, because the contract's `rq2_sensitivity.csv` has only `primary`, `pure_only`, `all_windows` and `lopo_<PXX>`; those cells read "not provided by step 04". Any extra variant step 04 adds to the file under a grid label is picked up automatically.
- 2026-12-05: the RQ2 final table adds a line with the number of features with BH-adjusted p ≤ 0.05 per contrast, so the BH result is part of the RQ2 table.

## Deviations log

This is the project's deviations log (CLAUDE.md: every deviation from `wimid_pipeline_plan.md` or from `config/config_frozen.json` is listed here). Format: `- YYYY-MM-DD · step · deviation — reason`. Step numbers are the current ones (after the 2026-12-05 rework); where an entry predates the rework, the former number is given as "(former NN)". The notebook renders this section into `outputs/deviations_log.md`, together with an automatic comparison of `config/config_frozen.json` against the stage-01 defaults.

Step mapping of the 2026-12-05 rework: former 04 (RQ2 diary) → removed, missingness + rounding moved into 05; former 05 (RQ4 signal) → 04 (RQ2); former 06 (RQ3 utensil) → 05 (RQ1); former 07 (RQ5 rate) → removed; former 08 (RQ6 slowing) → 06 (RQ3); former 09 (robustness) → 07.

### Pipeline-wide
- 2026-12-05 · all · Scope narrowed to former RQ3/RQ4/RQ6, renumbered RQ1/RQ2/RQ3; steps renumbered by run order (04 RQ2, 05 RQ1, 06 RQ3, 07 robustness); former RQ2 missingness + rounding moved into RQ1 pre-step; former RQ2/RQ5 steps removed.
- 2026-12-02 · 05, 06, 07 (former 04, 06, 07, 08, 09) · Analysis notebooks are `.ipynb` with the R kernel (IRkernel) instead of `.Rmd` — the user asked for ipynb notebooks; the R code is unchanged in substance.
- 2026-12-02 · all · Outputs go to each step's `steps/NN_<slug>/outputs/` instead of `results/rqN/` (and `derived/`, `results/robustness/`) — CLAUDE.md Rule 1 (one folder per step).
- 2026-12-02 · 01g · Gate 1 is its own step and notebook (`steps/01g_gate1_data_qc/`) instead of the end of stage 01 or the start of stage 02 — CLAUDE.md Rule 1.
- 2026-12-02 · 01 · Stage 01 writes `wimid_preprocessed/config.json` with string-valued parameters, not `config/config.json` — existing notebook left unchanged per CLAUDE.md; step 02 writes `config/config_frozen.json` with proper JSON types.
- 2026-12-02 · 04–07 (former 04–09) · `wimid_research_details.md` (referenced by the plan for model specifications and the list of confirmatory tests) does not exist; model specifications were chosen per step and documented in each step's `research/` folder, and the confirmatory set is the `confirmatory == TRUE` rows of the steps' `headline_estimates.csv`.
- 2026-12-02 · 03 · The plan's `bouts` table is split into `bouts.parquet` (one row per bout) and `bouts_phase.parquet` (one row per meal × phase), because the two have different grains.

### From other steps
<!-- DEVIATIONS FROM OTHER STEPS: add entries below this line, one bullet each, same format. -->
<!-- Coordinator: append entries reported by steps 01g–06 here. Do not remove this marker. -->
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
- 2026-12-02 · former 04 (RQ2 diary) · Sparse `tod_block` levels merged (night → evening); `study_day`/`meal_index` z-scored; MCD on (log count, log duration) only, because log rate is collinear with them. — **obsolete 2026-12-05 (step removed in scope rework)**; the missingness model now runs in the step-05 count-quality pre-step, which logs its own choices.
- 2026-12-02 · former 04 (RQ2 diary) · Reactivity modelled as an NB GLMM on `n_gestures` with an offset and a Mundlak term, instead of a model on log rate; latency models on log(latency + 1 s); all mixed models fitted with glmmTMB. — **obsolete 2026-12-05 (step removed in scope rework)**.
- 2026-12-02 · 05 (former 04) · Count-quality decision rules (`rq1_count_decisions.json`, formerly `rq2_decisions.json`) fixed in `steps/05_rq1_utensil/research/count-quality-decision-rules.md` (formerly `rq2-decision-rules.md` in the removed diary step), α = 0.05. (The former RQ2 confirmatory flags it also covered are obsolete.) Updated 2026-12-05: the rounding rule now has one stage (multiple-of-5 share test → `interval-censor` or `treat-as-exact`); the signal-agreement stage was dropped with the former RQ2, so `down-weight` is never chosen by the data and exists only as a sensitivity variant.
- 2026-12-02 · 04 (former 05) · 18 window features, not 20 (the table has 18); `roll_mean` left out of PCA and the classifier (integrated-angle drift); `ipi_mean_s`/`ipi_cv` imputed with missing indicators.
- 2026-12-02 · 04 (former 05) · Secondary contrast added (eating vs all non-eating), because the sedentary set is defined by `acc_dyn_sd_g`, which makes the primary contrast partly circular on movement features.
- 2026-12-02 · 04 (former 05) · LMMs and the classifier fitted on every 5th window (no overlap), with per-participant caps and reweighting; sensitivity refits use fixed hyperparameters — run time and autocorrelation.
- 2026-12-02 · 04 (former 05) · Confirmatory set chosen: mean held-out AUC > 0.5 and d_z of `gestures_per_min`; `rq2_utensil_bias.csv` (formerly `rq4_utensil_bias.csv`) has an extra `pooled` row.
- 2026-12-02 · 05 (former 06) · Imputation uses mice PMM with participant fixed-effect dummies, not a 2l method (11 clusters; count 2l methods not on CRAN); interval censoring approximated by redrawing within the rounding interval in glmmTMB (true censoring only in brms).
- 2026-12-02 · 05 (former 06) · `tod_block` collapsed to blocks of ≥ 20 meals; bootstrap and brms fits use complete cases even when imputation is primary; within–between person means recomputed in the analysis sample.
- 2026-12-02 · 05 (former 06) · Confirmatory: fork vs hand and mixed vs hand; spoon (9 meals) is exploratory.
- 2026-12-02 · former 07 (RQ5 rate) · RQ5 is always complete-case (agreement needs an observed count); under "down-weight" rounded meals get weight 0.5 and the ICC stays unweighted; under "interval-censor" counts are redrawn within c ± 2. — **obsolete 2026-12-05 (step removed in scope rework)**.
- 2026-12-02 · former 07 (RQ5 rate) · `exclude_low_agreement` variant also drops gate-1 `sensitivity` exclusions, because `analysis_ok` already removes low-agreement meals; only `rq5_peak_skill_lograte` is confirmatory. — **obsolete 2026-12-05 (step removed in scope rework)**; the "low_agreement meals / sensitivity exclusions" meaning of `exclude_low_agreement` is now part of the `steps/INTERFACES.md` contract for steps 05 and 06.
- 2026-12-02 · 06 (former 08) · Primary phase and hazard models use random intercepts only; random slopes are a sensitivity — few participants, and the LOPO refits need a stable model.
- 2026-12-02 · 06 (former 08) · Kissileff fits use cumulative gesture counts (not grams), need ≥ 10 gestures and are forced through the origin; tail variants drop meals with < 30 s left in the late third; only late-vs-early rate ratio is confirmatory.
- 2026-12-02 · 04–06 (former 04–08) · `headline_estimates.csv` and `headline_fit_rq1/rq3()` carry an extra `note` column beyond INTERFACES.md. — resolved 2026-12-05: the headline-estimate format in `steps/INTERFACES.md` now includes `note`.

### Entries from the 2026-12-05 rework (per step)
<!-- REWORK 2026-12-05: coordinator appends the other agents' deviations below, one bullet each, same format. -->
- 2026-12-05 · 07 · Grid variants are refitted only for the R RQs they apply to; "rounded counts as exact" is a single column compared with the primary (chosen handling); bout gap = `BOUT_GAP_S` ± 10 s from `config_frozen.json` — the plan names the comparisons but not how to lay them out.
- 2026-12-05 · 07 · "Exclude low-agreement meals" for RQ2 is read from step 04's `exclude_low_agreement` rows of `rq2_sensitivity.csv` (mapped to the grid column `excl_low_agreement`); step 04's extra variants `noneat_all` and `no_calibration` are listed in INTERFACES.md but not shown in the grid.
- 2026-12-05 · 07 · GRRAS checklist removed from the final reporting — it applied only to the dropped agreement RQs (former RQ2/RQ5).
- 2026-12-05 · 01 · Stage 01 trimmed (no `start_minute`, `start_on_00_30`, `rate_per_min`, `rz_*`, `out_*`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm`; `flag_rate_implausible` computed inline) but **not rerun**: `wimid_preprocessed/` still holds the dropped columns until the next run; downstream steps select columns explicitly.
- 2026-12-05 · 01 · Visual-check plot of diary vs signal rate replaced by diary count vs `n_gestures` per meal (the rate columns no longer exist); two stale saved cell outputs cleared.
- 2026-12-05 · 01g · Check 1.7 wording: signal exclusions apply to RQ1 secondary, RQ2 and RQ3; the diary-based RQ1 primary keeps the meals. No check logic changed.
- 2026-12-05 · 02 · Calibration participants are excluded from signal-based confirmatory estimates (RQ1 secondary, RQ3) and kept in the RQ1 primary and in RQ2 (was: excluded from former RQ5/RQ6). Method, seed and thresholds unchanged.
- 2026-12-05 · 02, 03 · Stage-01 tables are read with explicit column lists (INTERFACES.md), so the stale columns in the existing parquets are never used.
- 2026-12-05 · 03 · `onset_latency_s`, `offset_latency_s`, `rate_per_min`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm` removed from `meals_analysis`; `rq6_bins.parquet` renamed `rq3_bins.parquet` (same content).
- 2026-12-05 · 04 · Renumbered (former 05, RQ4 → RQ2); `rq4_*` outputs and estimate IDs became `rq2_*`; `headline_estimates.csv` gained the `note` column. No analysis logic changed.
- 2026-12-05 · 05 · Renumbered (former 06, RQ3 → RQ1); all R names prefixed `rq1_`; `exclude_rq2_outliers` variant and `rq2_outliers` input removed; `bout_gap_s` and non-applicable `prominence` values return NA rows with a note.
- 2026-12-05 · 05 · Count-quality pre-step added (from the removed diary step): missingness GLMM `count_missing ~ utensil + log_duration + tod_block + (1|participant)` as in the plan — the old model's z-scored `study_day`/`meal_index` were dropped, so drift over the study is no longer tested; `tod_block` levels < 5 meals merged (night → evening).
- 2026-12-05 · 05 · Rounding decision is a single stage (multiple-of-5 share > 0.2, one-sided exact binomial, α = 0.05 → `interval-censor`, else `treat-as-exact`); last-digit χ² and multiple-of-10 share reported only; NB-reference χ² and per-participant rounding table not ported. Decisions are computed once on all meals and not recomputed inside step-07 variants.
- 2026-12-05 · 05 · Secondary signal-count and stacked models now exclude calibration participants (plan §7); the MI auxiliary signal rate `log((n_gestures + 0.5)/duration_min)` keeps them, because it is only a predictor in the diary-based primary.
- 2026-12-05 · 05 · `load_inputs_rq1()` has an extra argument `require_decisions` (default TRUE), because the notebook loads inputs before the pre-step writes `rq1_count_decisions.json`. Backward-compatible with the contract.
- 2026-12-05 · 06 · Renumbered (former 08, RQ6 → RQ3); all R names prefixed `rq3_`; `rq3_bins.parquet` input; `exclude_rq2_outliers` removed; non-default `missing`/`rounded` return NA rows with a note (previously primary estimates); unknown variant keys raise an error.
- 2026-12-05 · 06 · `bout_gap_s` variant added: bouts and `bouts_phase` are always rebuilt in memory from `gesture_intervals` (notebook checks the rebuild matches step 03 at the frozen gap); under prominence and tail variants `igi_s`/`censored` are recomputed after gestures are dropped (previously reused).
- 2026-12-05 · 06 · Two secondary headline rows added (`rq3_bout_share_ratio_late_vs_early`, `rq3_within_bout_rate_ratio_late_vs_early`; Gaussian LMM on paired log differences), because the phase and hazard rows do not depend on the bout gap. Non-confirmatory. Utensil moderator rows joined with RQ2 recall.

## How to run the pipeline

Run from the project root, in this order. Each notebook must run top to bottom in a clean kernel.

| Order | Step | Command |
|---|---|---|
| 1 | 01 preprocessing (default config) | `jupyter nbconvert --to notebook --execute --inplace wimid_preprocessing.ipynb` |
| 2 | 01g Gate 1 | `jupyter nbconvert --to notebook --execute --inplace steps/01g_gate1_data_qc/01g_gate1_data_qc.ipynb` |
| 3 | 02 calibration + freeze | `jupyter nbconvert --to notebook --execute --inplace steps/02_calibration/02_calibration.ipynb` |
| 4 | 01 rerun with frozen values (manual override of the constants, see `steps/02_calibration/STEP.md`) | `jupyter nbconvert --to notebook --execute --inplace wimid_preprocessing.ipynb` |
| 5 | 01g Gate 1 recheck | `jupyter nbconvert --to notebook --execute --inplace steps/01g_gate1_data_qc/01g_gate1_data_qc.ipynb` |
| 6 | 03 derived tables | `jupyter nbconvert --to notebook --execute --inplace steps/03_derived_tables/03_derived_tables.ipynb` |
| 7 | 04 RQ2 signal signature (Python) | `jupyter nbconvert --to notebook --execute --inplace steps/04_rq2_signal/04_rq2_signal.ipynb` |
| 8 | 05 RQ1 utensil effect, incl. count-quality pre-step (R) | `jupyter nbconvert --to notebook --execute --inplace steps/05_rq1_utensil/05_rq1_utensil.ipynb` |
| 9 | 06 RQ3 within-meal slowing (R) | `jupyter nbconvert --to notebook --execute --inplace steps/06_rq3_slowing/06_rq3_slowing.ipynb` |
| 10 | 07 robustness (R) | `jupyter nbconvert --to notebook --execute --inplace steps/07_robustness/07_robustness.ipynb` |

Long-running R notebooks may need `--ExecutePreprocessor.timeout=-1` (no cell timeout). Step 07 options are set in its first code cell: `RUN_LOPO` (TRUE/FALSE), `PARALLEL` (TRUE/FALSE) and `N_WORKERS`.

R packages needed by step 07 itself: `jsonlite`, `ggplot2` (plus base `parallel`, `tools`, `stats`, `utils`). The sourced `headline.R` files need their own steps' packages.

## Research
- [lopo-sensitivity](research/lopo-sensitivity.md) — LOPO and sensitivity variants are refits through `headline_fit_rq1()` / `headline_fit_rq3()`; RQ2 from `rq2_sensitivity.csv`; report the range of estimates and whether any refit crosses the null.
- [multiplicity-holm-bh](research/multiplicity-holm-bh.md) — Holm (FWER) across the confirmatory tests of RQ1–RQ3; Benjamini–Hochberg (FDR) within each RQ2 contrast across features; both via `stats::p.adjust`.

Data: WIMID v1.0, CC BY 4.0 — cite the WIMID Zenodo record and Stankoski, Jordan, Gjoreski & Luštrek (2021), *Sensors*.
