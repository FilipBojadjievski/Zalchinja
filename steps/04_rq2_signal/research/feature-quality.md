# Are all window features usable as they are for RQ2?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged.

## Question
Before computing effect sizes and models, check the feature columns of `windows.parquet` (which step 03 copies into `windows_analysis.parquet`): how many there are, their missingness and range, and whether the contrast groups are defined using any of them.

## Findings
All numbers come from short pandas summaries of `wimid_preprocessed/windows.parquet` (633 037 rows) and from the code of `wimid_preprocessing.ipynb`, run on 2026-12-02.
- **18 features, not 20.** The feature columns are `accbp_energy, acc_dyn_sd_g, gyro_rms_dps, still_frac, roll_amount_deg, roll_active_frac, pitch_mean, pitch_sd, roll_mean, roll_sd, dom_freq_hz, band_power_frac, spec_entropy, acf_lag_s, acf_height, gestures_per_min, ipi_mean_s, ipi_cv`. The plan's §3 list also names these 18.
- **Missingness.** All features are complete except `ipi_mean_s` and `ipi_cv`: 86.4 % missing overall and 73.9 % in pure eating windows. They are undefined when a window holds fewer than 2 detected gestures (stage-01 code sets them to NaN in that case), so missingness is informative (no gestures).
- **`ipi_*` hardly exist in sedentary windows.** A pre-check on stage-01 data (P01, P03, P11, contrast set rebuilt from `eating`, `pure`, `label_frac`, `sedentary`) found only 4–19 non-eating sedentary windows with a defined `ipi_cv` per participant, against 134–219 eating windows. With the 20-window minimum per class, these features will have NaN effect sizes in the primary contrast for most or all participants.
- **`roll_mean` drifts.** Range −176 296° to 7 325°, |roll_mean| > 180° in 83.7 % of windows; per-participant medians range from −897° to 839°. The roll angle is integrated from the roll-axis gyroscope, so the integration error accumulates over a segment. Its level reflects time since segment start and the gyro bias, not wrist posture. `roll_sd` and `roll_amount_deg` are within-window and are not affected in the same way.
- **The sedentary group is defined on a feature.** Stage 01 sets `sedentary = acc_dyn_sd_g < SEDENTARY_ACC_SD_G` (0.05 g by default). So the primary contrast (eating vs non-eating sedentary) compares eating windows with non-eating windows *selected* for low `acc_dyn_sd_g`. The contrast on `acc_dyn_sd_g`, and on features correlated with it (`accbp_energy`, `gyro_rms_dps`, `still_frac`, …), is partly true by construction.
- **Skew.** `accbp_energy` (mean 0.004, max 0.82), `roll_amount_deg` (mean 219, max 3937) and `roll_sd` (max 1450) have heavy right tails.
- **Class sizes.** Pure eating windows per participant range from 296 (P11) to 5 559 (P02). Non-eating sedentary windows range from 4 130 (P11) to 144 375 (P02).

## Conclusion / decision
- Fixed list of 18 features in the notebook, asserted against the table.
- `roll_mean`: kept in the univariate effect sizes but flagged as drift-affected in the notebook; excluded from PCA and the classifier (it would let the model learn time since segment start).
- `ipi_mean_s`, `ipi_cv`: effect sizes and LMMs on available windows (conditional on ≥ 2 gestures); excluded from PCA; median-imputed with missing indicators in the classifier. Their primary-contrast d_z and A are expected to be NaN (fewer than 3 participants with ≥ 20 windows per class). In that case BH runs over the features with a defined test, and the headline count says how many those are. Lowering the minimum was rejected: a contrast based on a handful of atypical sedentary windows with gestures would not be meaningful.
- A secondary contrast, eating vs all pure non-eating windows (`noneat_sedentary` + `noneat_other`), is reported next to the primary one to show how much of the movement-feature effect is due to the sedentary selection.
- Skewed features: rank-based A and Yeo–Johnson transforms in PCA and the classifier; d_z uses participant means, which are less affected by heavy tails than single windows.

## Sources
- `wimid_preprocessing.ipynb` (stage-01 code: `sedentary`, `pure`, `eating`, `ipi_*` definitions), read 2026-12-02.
- `wimid_preprocessed/windows.parquet`, summarised with pandas 3.1.1 on 2026-12-02.
- `wimid_pipeline_plan.md` §3 (feature list).
