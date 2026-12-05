# Step 02: Calibration subset and threshold freeze

**Plan section:** wimid_pipeline_plan.md §5 (Gate 2)
**Status:** not started (notebook written, not run)
**Inputs:**
- `wimid_preprocessed/config.json` (stage-01 parameters, stored as strings)
- `wimid_preprocessed/diary_clean.parquet`, `wimid_preprocessed/meals_signal.parquet`
- `wimid_preprocessed/stream25/PXX.parquet` (calibration participants only)
- `wimid_preprocessed/windows.parquet` (columns `participant`, `label_frac`, `acc_dyn_sd_g`; calibration participants only)
- raw IMU CSVs `WIMID/WIMID/data/smartwatch_measurements/PXX/*.csv` (calibration participants only, cropped to calibration meals ± 10 min; read in chunks with `usecols=`)
- `steps/01g_gate1_data_qc/outputs/exclusions.csv` (optional; used if present)

**Outputs:**
- `config/config_frozen.json` — **shared file in `config/`, written by this step** (every key of `wimid_preprocessed/config.json` as proper JSON types, calibrated values overwritten, plus `BOUT_GAP_S`, `CALIB_PARTICIPANTS`, `CALIB_SEED`, `PITCH_SIGN`)
- `outputs/config_frozen.sha256` — SHA-256 of the exact bytes of `config/config_frozen.json`
- `outputs/calibration_subset.json` — `{seed, participants, method, ...}`
- `outputs/calibration_report.md` — chosen values, justifications, hash, figure links (the plan's `results/calibration_report.md`)
- `outputs/prominence_grid.csv`, `outputs/prominence_grid_per_meal.csv`, `outputs/gyro_axis_energy.csv`, `outputs/gyro_cutoff_comparison.csv`
- `outputs/fig_axis_convention_*.png`, `outputs/fig_gyro_axis_energy.png`, `outputs/fig_prominence_grid.png`, `outputs/fig_gyro_cutoff.png`, `outputs/fig_sedentary_hist.png`, `outputs/fig_bout_gap_hist.png`
- `outputs/run_info.json`, `outputs/session_info.txt`

Notebook: `02_calibration.ipynb` (Python, kernel `python3`). Seed: `CALIB_SEED = 2026`, set in the first code cell.

## Goal
Set the stage-01 `CHECK` parameters once, on a calibration subset of participants that the confirmatory RQ5/RQ6 estimates will not reuse, and then lock them in `config/config_frozen.json` with a recorded hash. The parameters are the axis convention (`ROLL_GYRO_AXIS`, pitch sign), the pitch-peak prominence (`PEAK_PROM_DEG`), the gyroscope low-pass cutoff (`GYRO_LP_HZ`), the sedentary threshold (`SEDENTARY_ACC_SD_G`) and the RQ6 bout gap (`BOUT_GAP_S`). After this step, any threshold change must be logged as a deviation in `steps/09_robustness/STEP.md`.

## Checks / gate criteria
- [ ] Calibration subset drawn with a fixed, recorded seed — result: _pending run_
- [ ] Axis convention: pitch rises at hand-to-mouth, `ROLL_GYRO_AXIS` has the largest rotation energy during eating (human confirmation of the printed recommendation) — result: _pending run_
- [ ] Re-implemented detector reproduces stage-01 `meals_signal.n_gestures` at the stage-01 prominence for every calibration meal — result: _pending run_
- [ ] `PEAK_PROM_DEG` chosen by minimum median |log(gestures / diary count)| on the counted calibration meals — result: _pending run_
- [ ] `GYRO_LP_HZ` 3 / 5 / 8 Hz compared on roll features; 5 Hz kept unless materially different — result: _pending run_
- [ ] `SEDENTARY_ACC_SD_G` from the trough of the log `acc_dyn_sd_g` density (non-eating windows) — result: _pending run_
- [ ] `BOUT_GAP_S` from the valley of the log inter-gesture-interval density within calibration meals — result: _pending run_
- [ ] `config/config_frozen.json` written and its SHA-256 recorded in `outputs/config_frozen.sha256` and the report — result: _pending run_
- [ ] **Manual follow-up (plan §5 step 7):** stage 01 rerun with frozen values, then Gate 1 rerun — result: _not done_

### Manual follow-up after running this notebook (plan §5 step 7)
This step does **not** edit `wimid_preprocessing.ipynb`. After `02_calibration.ipynb` has run:
1. In `wimid_preprocessing.ipynb`, set `DATA_ROOT = Path("WIMID/WIMID/data")` (the current `WIMID/data` does not match the unpacked layout).
2. Add an override cell directly after the constants cell that reads `config/config_frozen.json` and overwrites the stage-01 constants from it (at least `PEAK_PROM_DEG`, `GYRO_LP_HZ`, `SEDENTARY_ACC_SD_G`, `ROLL_GYRO_AXIS`; tuples come back as JSON lists and must be converted back with `tuple(...)` for `ACC_BP_HZ`, `GEST_BAND_HZ`, `ACF_LAG_S`). The `_FIR` filters are built from the constants in a later cell, so the override must come before that cell. If `PITCH_SIGN` is `-1`, multiply `pitch` by -1 in `process_segment`. The constants cell rewrites `wimid_preprocessed/config.json`, so the override cell should rewrite it too, so that it records the values actually used.
3. Rerun `wimid_preprocessing.ipynb` top to bottom, then rerun Gate 1 (`steps/01g_gate1_data_qc/`).
4. Do not rerun this step after that: the frozen file is guarded against silent overwrite (`ALLOW_OVERWRITE_FROZEN`).

## Decisions and deviations
- 2026-12-02: calibration participants are drawn at random (seed 2026) from a **constrained list of pairs**: each participant must have ≥ 1 counted meal and must not be fully excluded by Gate 1, and the pair must hold between 6 counted meals and 25% of all counted meals. This keeps P05 (39 of 75 counted meals) out of the calibration set and leaves enough counted meals to calibrate. Deviation from the plain random draw. Research: research/calibration-subset-choice.md
- 2026-12-02: axis convention (`ROLL_GYRO_AXIS`, pitch sign) is recommended by code and kept at the stage-01 default unless the override variables `ROLL_GYRO_AXIS_OVERRIDE` / `PITCH_SIGN_OVERRIDE` are set after a human has looked at the plots. Research: research/axis-convention-check.md
- 2026-12-02: `PITCH_SIGN` (1 or -1) added to `config_frozen.json`. It is not a stage-01 key; it is added so a sign flip can be carried into the stage-01 rerun.
- 2026-12-02: the prominence criterion uses log((g + 0.5) / (c + 0.5)) (continuity correction for zero counts); ties are broken toward the stage-01 default of 10°. Research: research/peak-prominence-grid.md
- 2026-12-02: `GYRO_LP_HZ` is compared on raw gyro cropped to calibration meals ± 10 min, so the non-eating windows are peri-meal windows. "Materially different" means an alternative cutoff improves the mean eating vs non-eating discrimination (AUC) of the two roll features by ≥ 0.05. Research: research/gyro-cutoff-comparison.md
- 2026-12-02: the sedentary and bout-gap thresholds use a Gaussian KDE valley (Scott's bandwidth) on log10 values, with a fall-back to the default when no clear second mode or valley is found. Non-eating windows are those with `label_frac == 0` (stage 01's diagnostic plot used `~eating`). Research: research/histogram-valley-detection.md
- 2026-12-02: plan's `results/calibration_report.md` is written to `steps/02_calibration/outputs/calibration_report.md` (CLAUDE.md Rule 1).
- 2026-12-02: the notebook refuses to overwrite an existing `config/config_frozen.json` with different content unless `ALLOW_OVERWRITE_FROZEN = True`, because any change after the freeze is a deviation.

All deviations above must also be listed in `steps/09_robustness/STEP.md`.

## Research
- [calibration-subset-choice](research/calibration-subset-choice.md) — 2 random participants from a constrained pair list; seed recorded.
- [axis-convention-check](research/axis-convention-check.md) — per-axis gyro RMS during eating + a pitch-sign check against the diary counts; human confirms.
- [peak-prominence-grid](research/peak-prominence-grid.md) — exact re-implementation of the stage-01 `find_peaks` call; criterion median |log ratio|.
- [gyro-cutoff-comparison](research/gyro-cutoff-comparison.md) — material difference = ΔAUC ≥ 0.05 on the mean of the roll features.
- [histogram-valley-detection](research/histogram-valley-detection.md) — KDE on log scale; valley between modes (log-frequency method for bouts).
