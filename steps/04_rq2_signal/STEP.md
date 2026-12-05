# Step 04: RQ2 signal signature

**Plan section:** wimid_pipeline_plan.md §7 "Stage 04: RQ2, signal signature"
**Status:** not started (notebook written, not run)
**Inputs:**
- `steps/03_derived_tables/outputs/windows_analysis.parquet` (needed columns only: participant, segment, t_start_ms, label_frac, eating, pure, sedentary, meal_id, utensil, contrast_set, is_calibration + the 18 window features)
- `steps/03_derived_tables/outputs/meals_analysis.parquet` (`meal_id`, `participant`, `excluded_signal`, `low_agreement`)
- `steps/01g_gate1_data_qc/outputs/exclusions.csv` (optional; `applies_to` in `all`/`signal`)
- `config/config_frozen.json` + `steps/02_calibration/outputs/config_frozen.sha256` (hash check; `EAT_FRAC`, `WIN_S`, `STEP_S`, `CALIB_PARTICIPANTS`)

None of the columns dropped in the 2026-12-05 rework (`rate_per_min`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm`, `onset_latency_s`, `offset_latency_s`, `rz_*`, `out_*`) is read; all columns are selected explicitly. `gestures_per_min` is a window feature and is kept.

**Outputs** (all in `outputs/`; the plan's `results/rq2/` is replaced by this folder per CLAUDE.md):
- `effect_sizes.csv` (INTERFACES columns; `contrast` = `eating_vs_noneat_sedentary` (primary) or `eating_vs_noneat_all` (secondary))
- `effect_sizes_by_participant.csv`, `lmm_random_slopes.csv`, `pca_loadings.csv`, `pca_explained_variance.csv`
- `classifier_loso.csv` (INTERFACES columns), `classifier_loso_detail.csv` (+ threshold, recall, specificity, prevalence), `classifier_loso_sensitivity.csv`, `classifier_hyperparameters.csv`, `classifier_coefficients.csv`, `loso_predictions.parquet`
- `rq2_utensil_bias.csv` (INTERFACES columns; one row per utensil plus a `pooled` reference row with `bias_flag = False`; read by RQ1 in step 05 and RQ3 in step 06), `rq2_utensil_recall_by_participant.csv`, `rq2_feature_utensil.csv`
- `rq2_sensitivity.csv` (read by step 07), `headline_estimates.csv` (`rq = "RQ2"`, estimate_id prefix `rq2_`, with the `note` column)
- `fig_effect_sizes.png`, `fig_lmm_slopes.png`, `fig_pca.png`, `fig_roc_loso.png`, `fig_calibration.png`, `fig_utensil_recall.png`, `fig_lopo_dz.png`
- `run_info.json`, `session_info.txt`

Notebook: `04_rq2_signal.ipynb` (Python, kernel `python3`). Needs `scikit-learn` and `statsmodels`, which are not yet in `requirements.txt`.

## Goal
Describe how eating windows differ from non-eating sedentary windows on the 18 window features computed in stage 01, with participant as the unit of inference: per-participant means → paired d_z and probability of superiority A with participant-level (cluster) bootstrap CIs, Wilcoxon p-values and Benjamini–Hochberg correction; linear mixed models with random slopes; PCA of the feature space; and a nested leave-one-subject-out (LOSO) elastic-net classifier evaluated for discrimination (ROC-AUC, PR-AUC), accuracy (Brier) and calibration. Finally, check whether detection is biased by utensil (per-utensil recall of eating windows at a threshold fixed on training folds). RQ1 (step 05) and RQ3 (step 06) read `rq2_utensil_bias.csv` to decide whether signal-based outcomes need utensil-specific caveats or exclusions; this is why RQ2 runs first.

## Checks / gate criteria
- [ ] Config hash matches `config_frozen.sha256` — result: (not run)
- [ ] Every eating window in the contrast set has a `meal_id` and a `utensil` — result: (not run)
- [ ] All 11 participants have ≥ 20 eating and ≥ 20 non-eating windows in the primary contrast — result: (not run)
- [ ] All MixedLM fits converged (else reported with `converged = False` and random-intercept fallback) — result: (not run)
- [ ] Every LOSO fold has both classes in the held-out participant — result: (not run)
- [ ] `rq2_utensil_bias.csv` written with `bias_flag` per utensil — result: (not run)

## Decisions and deviations
Items marked **(dev)** are deviations from the plan; they must also be listed in `steps/07_robustness/STEP.md` (the plan's deviations log) by the coordinator (this step may not write there).

- 2026-12-05: **Renumbering.** Step folder `steps/05_rq4_signal/` → `steps/04_rq2_signal/`, notebook `05_rq4_signal.ipynb` → `04_rq2_signal.ipynb`, RQ4 → RQ2 (plan scope rework: RQ1 = former RQ3, RQ2 = former RQ4, RQ3 = former RQ6; former RQ2 and RQ5 dropped). Output files `rq4_utensil_bias.csv`, `rq4_sensitivity.csv`, `rq4_utensil_recall_by_participant.csv`, `rq4_feature_utensil.csv` → `rq2_*`; headline `rq = "RQ2"` and all estimate_ids `rq4_*` → `rq2_*`; robustness step is now `07_robustness` (was `09_robustness`). Consumers of the utensil bias table are now RQ1 (step 05) and RQ3 (step 06), previously steps 06–08. No analysis logic changed. Research files got a dated note instead of being rewritten.
- 2026-12-05: `headline_estimates.csv` now has the `note` column required by `steps/INTERFACES.md` (recall rows carry `bias_flag=…`).
- 2026-12-05: checked that the notebook uses none of the stage-01/03 columns dropped in the rework; it reads `windows_analysis.parquet` with an explicit column list, per `steps/INTERFACES.md`.
- 2026-12-02 **(dev)**: Outputs go to `steps/04_rq2_signal/outputs/` instead of `results/rq2/`, per CLAUDE.md Rule 1.
- 2026-12-02 **(dev)**: 18 features, not 20: `windows.parquet` holds 18 feature columns (the plan's §3 list also has 18 names). Feature list is fixed in the notebook. Research: research/feature-quality.md
- 2026-12-02 **(dev)**: `roll_mean` is excluded from PCA and the classifier: it is the mean of an integrated gyro angle that drifts without bound (|roll_mean| > 180° in 84 % of windows, min −176 296°), so its level reflects time since segment start, not wrist posture. It is kept in the univariate effect sizes, flagged. Research: research/feature-quality.md
- 2026-12-02 **(dev)**: `ipi_mean_s`, `ipi_cv` (undefined when a window has < 2 gestures; 74 % missing in eating windows) are excluded from PCA; in the classifier they are median-imputed with missing indicators; in effect sizes and LMMs they use available windows only. A pre-check showed only 4–19 sedentary windows per participant with a defined `ipi_cv`, so their primary-contrast effect sizes are expected to be NaN, and BH then covers the remaining features. Research: research/feature-quality.md
- 2026-12-02 **(dev)**: A secondary contrast, eating vs all pure non-eating windows (`noneat_sedentary` + `noneat_other`), is reported next to the primary one, because the sedentary group is selected by `acc_dyn_sd_g < SEDENTARY_ACC_SD_G`; contrasts on `acc_dyn_sd_g` and correlated movement features are partly true by construction. Research: research/feature-quality.md
- 2026-12-02: A is defined as the mean over participants of the within-participant Vargha–Delaney A (eating vs non-eating windows of the same person); d_z on participant mean differences. Research: research/effect-size-dz-and-A.md
- 2026-12-02: CIs: participant (cluster) percentile bootstrap, B = 2000; p-values: exact Wilcoxon signed-rank on participant mean differences; BH across the 18 features within each contrast. Research: research/cluster-bootstrap.md
- 2026-12-02 **(dev)**: LMMs (random intercept + random slope for `eating` by participant) are fitted on thinned windows (every 5th window = non-overlapping) with at most 1000 windows per class per participant, to keep statsmodels MixedLM tractable and reduce autocorrelation. Research: research/window-overlap-autocorrelation.md, research/lmm-random-slopes.md
- 2026-12-02 **(dev)**: Classifier trained on thinned (non-overlapping) windows with non-eating windows capped at 3000 per training participant, reweighted so the training prevalence matches the thinned data (prior correction); evaluated on all windows of the held-out participant. Research: research/loso-elastic-net.md, research/window-overlap-autocorrelation.md
- 2026-12-02: Classification threshold per outer fold = Youden-J optimum on inner out-of-fold predictions of the training participants (never on the held-out participant). Research: research/utensil-bias-recall.md
- 2026-12-02 **(dev)**: Sensitivity variants other than `primary` refit the LOSO classifier with fixed hyperparameters (the modal (C, l1_ratio) of the primary nested run), not a full nested search, for run time. Research: research/loso-elastic-net.md
- 2026-12-02 **(dev)**, updated 2026-12-05: Extra sensitivity variants beyond the INTERFACES list: `noneat_all`, `no_calibration` (calibration participants are kept in the primary RQ2 analysis, since the plan excludes them only from the signal-based confirmatory estimates of RQ1 secondary and RQ3), `exclude_low_agreement`. `pure_only` is identical to `primary` (the primary contrast already uses pure windows) and is written as a copy so step 07's grid is complete.
- 2026-12-02 **(dev)**: `wimid_research_details.md` did not exist when the notebook was written, so the confirmatory set is chosen here: (1) mean LOSO ROC-AUC > 0.5 (Wilcoxon on per-participant AUCs), (2) d_z of `gestures_per_min` (hand-to-mouth gesture rate is the feature tied to the definition of an intake). All other RQ2 estimates are exploratory/BH-controlled. (2026-12-05: the file is still absent; if it is written later and lists confirmatory tests for the former RQ4, this choice must be reconciled with it.)

## Research
All files below were written 2026-12-02 for the former step 05 (RQ4) and carry a 2026-12-05 renumbering note.
- [effect-size-dz-and-A](research/effect-size-dz-and-A.md) — d_z on participant mean differences; A = mean within-participant Vargha–Delaney A.
- [cluster-bootstrap](research/cluster-bootstrap.md) — resample participants (B = 2000, percentile CI); exact Wilcoxon p; BH across features; small-cluster undercoverage caveat.
- [window-overlap-autocorrelation](research/window-overlap-autocorrelation.md) — 15 s/3 s windows overlap 80 %; inference at participant level, thinning to every 5th window for model fitting.
- [lmm-random-slopes](research/lmm-random-slopes.md) — maximal (random-slope) model per feature, statsmodels MixedLM, REML, fallback to random intercept on non-convergence.
- [pca-feature-structure](research/pca-feature-structure.md) — Yeo–Johnson + standardised window-level PCA on 15 features; loadings + biplot.
- [loso-elastic-net](research/loso-elastic-net.md) — nested LOSO, inner GroupKFold(5) over C × l1_ratio, preprocessing inside the pipeline, prior-corrected weights, calibration slope/intercept.
- [utensil-bias-recall](research/utensil-bias-recall.md) — per-utensil recall at training-fold Youden threshold, participant-bootstrap CI, bias flag rule; feature × utensil MixedLMs; consumers are RQ1 and RQ3.
- [feature-quality](research/feature-quality.md) — 18 features; `roll_mean` drift; `ipi_*` missingness; sedentary-selection circularity.
