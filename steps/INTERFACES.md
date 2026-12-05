# Pipeline interface contract

Fixed file names, columns and conventions shared by all step notebooks, so each notebook can be written independently and still fit the others.
Source of truth for *what* each step does: `wimid_pipeline_plan.md`. This file only fixes *how the steps connect*.

## General conventions

- **Project root discovery.** Every notebook starts by walking up from the working directory until it finds `CLAUDE.md`, and uses that as `ROOT`. All paths below are relative to `ROOT`.
- **Language / kernel.** Python steps use kernel `python3` (venv `.venv/`). R steps are `.ipynb` with the IRkernel (`"kernelspec": {"name": "ir", "display_name": "R", "language": "R"}`); the plan's `.Rmd` format was replaced by R notebooks (deviation logged in `steps/09_robustness/STEP.md`). R packages are installed by `setup_r_env.R` at the project root.
- **Seed.** One seed per step, set in the first code cell. Every step writes `outputs/run_info.json` = `{step, seed, run_utc, config_frozen_sha256, ...}` and `outputs/session_info.txt` (`pip freeze` for Python, `sessionInfo()` for R).
- **Config hash check.** Every step after 02 computes the SHA-256 of the bytes of `config/config_frozen.json` and stops with an error if it differs from the hex string in `steps/02_calibration/outputs/config_frozen.sha256`. (Steps 01g and 02 run before the freeze and skip this check if the file is absent.)
- **Never read CSVs with shell tools**; notebooks read them with pandas / `readr`/`arrow`. Raw IMU CSVs are large: always use `usecols=`/`nrows=` or read per-file.
- **Exchange format.** Tables: Parquet (Python `pyarrow`, R `arrow::read_parquet`). Small tables meant for humans: CSV. Decisions: JSON. R model objects: `.rds`.
- **Raw data location.** The raw release is unpacked at `WIMID/WIMID/data/` (`smartwatch_measurements/PXX/PXX_sessionNN.csv`, `food_diary/food_diary.csv`). Read-only.

## Stage 01 outputs (existing, `wimid_preprocessed/`)

| File | Rows | Columns |
|---|---|---|
| `diary_clean.parquet` | 159 | participant, meal_start_ms, meal_end_ms, intake_count_raw, intake_count, count_missing, count_unparseable, uses_hand, uses_fork, uses_spoon, uses_chopsticks, n_types, utensil (hand 69 / fork 42 / mixed 39 / spoon 9), duration_min, start_local, start_hour, tod_block (ordered: night, morning, midday, afternoon, evening), study_day, meal_index, meal_id, count_last_digit, count_mult5, count_mult10, start_minute, start_on_00_30, dur_whole_5min, rate_per_min, flag_dur_implausible, flag_rate_implausible, flag_nonpositive_dur, rz_duration_min, out_duration_min, rz_rate_per_min, out_rate_per_min, rz_intake_count, out_intake_count, prev_end_ms, flag_overlap_prev |
| `windows.parquet` | 633 037 | participant, segment, t_start_ms, t_end_ms, label_frac, accbp_energy, acc_dyn_sd_g, gyro_rms_dps, still_frac, roll_amount_deg, roll_active_frac, pitch_mean, pitch_sd, roll_mean, roll_sd, dom_freq_hz, band_power_frac, spec_entropy, acf_lag_s, acf_height, gestures_per_min, ipi_mean_s, ipi_cv, eating, pure, sedentary, meal_id |
| `gestures.parquet` | 111 811 | participant, segment, timestamp_ms, prominence_deg, pitch_deg, meal_id |
| `meals_signal.parquet` | 159 | meal_id, participant, utensil, duration_min, intake_count, rate_per_min, tod_block, study_day, coverage, label_agreement, n_gestures, gesture_rate_peak_pm, gesture_rate_spec_pm |
| `stream25/PXX.parquet` | 25 Hz | participant, segment, timestamp_ms, pitch_deg, roll_deg, gyro_roll_dps, gyro_mag_dps, label |
| `qc_files.csv` | 1/IMU file | participant, file, n, hours, dt_median_ms, share_dt_not_10ms, n_gaps, gap_hours, eating_share, acc_norm_median_g, gyro_abs_p99_dps |
| `qc_meal_label_agreement.csv` | 159 | meal_id, participant, coverage, label_agreement |
| `config.json` | — | stage-01 parameters as **strings** (e.g. `"10.0"`, `"(5.0, 10.0)"`): FS, DECIM, FS_LOW, NUMTAPS, ACC_LP_HZ, ACC_BP_HZ, GYRO_LP_HZ, GAP_MS, MIN_SEG_S, ROLL_GYRO_AXIS, TZ, PEAK_PROM_DEG, PEAK_MIN_GAP_S, GEST_BAND_HZ, ROLL_ACTIVE_DPS, STILL_DPS, WIN_S, STEP_S, WIN_CHUNK, EAT_FRAC, ACF_LAG_S, SEDENTARY_ACC_SD_G, DUR_MIN_MIN, DUR_MAX_MIN, RATE_MAX_PER_MIN, ROBUST_Z |

Note: `stream25` holds only the roll-axis gyro; the 3-axis gyro check in step 02 must read raw IMU CSVs (per file, `usecols=`).
Stage 01 constants are hardcoded in `wimid_preprocessing.ipynb`; rerunning it with frozen values is a manual step (see `steps/02_calibration/STEP.md`).

## 01g_gate1_data_qc → `steps/01g_gate1_data_qc/outputs/`

- `gate1_checks.csv`: check_id (`1.1`…`1.9`), description, value, criterion, passed (bool), action.
- `gate1_report.md`: the same table in Markdown plus an overall PASS/FAIL line.
- `exclusions.csv` (the plan's `results/exclusions.csv`): unit_type (`participant`|`file`|`meal`|`window`), unit_id, check_id, reason, applies_to (`all`|`signal`|`diary`|`sensitivity`).
  - `applies_to = signal`: exclude from signal analyses only (e.g. coverage < 0.8). `sensitivity`: kept in primary, dropped in the "exclude low-agreement meals" variant.

## 02_calibration → `config/` and `steps/02_calibration/outputs/`

- `config/config_frozen.json`: every key of `wimid_preprocessed/config.json`, **as proper JSON numbers / lists / strings** (not stringified tuples), with calibrated values overwritten, plus `BOUT_GAP_S` (number, default 30), `CALIB_PARTICIPANTS` (list of IDs), `CALIB_SEED` (int). Written with `json.dump(..., indent=2, sort_keys=True)` + trailing newline.
- `outputs/config_frozen.sha256`: lowercase hex SHA-256 of the exact bytes of `config/config_frozen.json`, single line.
- `outputs/calibration_subset.json`: `{seed, participants, method}`.
- `outputs/calibration_report.md`, `outputs/prominence_grid.csv`, figures `outputs/fig_*.png`.

## 03_derived_tables → `steps/03_derived_tables/outputs/`

- `meals_analysis.parquet` (159 rows): all `diary_clean` columns + coverage, label_agreement, n_gestures, gesture_rate_peak_pm, gesture_rate_spec_pm, plus:
  is_calibration (participant in CALIB_PARTICIPANTS), excluded_signal (any gate-1 exclusion with applies_to in all/signal), low_agreement (label_agreement < 0.95), analysis_ok (coverage ≥ 0.8 & label_agreement ≥ 0.95 & not excluded_signal), onset_latency_s, offset_latency_s, rounded_count (= count_mult5; NA when count missing), log_duration (log of duration_min), p_hand, p_fork, p_spoon, p_chopsticks (person means of uses_*), w_hand, w_fork, w_spoon, w_chopsticks (uses_* − person mean), n_gestures_prom_plus (gesture count with prominence ≥ PEAK_PROM_DEG + 2.5).
- `gesture_intervals.parquet` (1 row per in-meal gesture): meal_id, participant, timestamp_ms, prominence_deg, t_rel_s (from meal start), t_norm (0–1), phase (int 1/2/3 = thirds of meal duration), phase_label (`early`/`middle`/`late`), igi_s (to next gesture; for the last gesture, to meal end), censored (True for the last gesture), bout_id (`<meal_id>|<k>`; new bout when igi of previous ≥ BOUT_GAP_S).
- `bouts.parquet` (1 row per bout): meal_id, participant, bout_id, start_ms, end_ms, duration_s, n_gestures, phase (phase of bout midpoint).
- `bouts_phase.parquet` (1 row per meal × phase): meal_id, participant, phase, phase_label, phase_dur_s, n_gestures, time_in_bouts_s, time_in_bouts_share, within_bout_rate_pm.
- `windows_analysis.parquet`: all `windows` columns + utensil (eating windows with meal_id, else NA), contrast_set (`eating` | `noneat_sedentary` | `noneat_other`; `eating` = eating & pure; non-eating = label_frac == 0 split by `sedentary`; other windows NA), tod_block (from t_start_ms, Europe/Ljubljana, same cut points as stage 01), is_calibration.
- `rq6_bins.parquet` (1 row per meal × 30-s bin): meal_id, participant, bin_idx, bin_start_s, exposure_s (last bin may be shorter), n_gestures, bin_mid_t_norm, utensil, duration_min.

## 04_rq2_diary (R) → `steps/04_rq2_diary/outputs/`

- `rq2_decisions.json`: `{"missing_mechanism": "MCAR-plausible"|"MAR-use-imputation", "rounded_counts": "treat-as-exact"|"down-weight"|"interval-censor", "evidence": {...}, "seed": int}`.
- `rq2_outliers.csv`: meal_id, participant, out_univariate (lgl), out_mcd (lgl), out_any (lgl).
- `headline_estimates.csv` (format below), other tables/figures freely named.

## 05_rq4_signal (Python) → `steps/05_rq4_signal/outputs/`

- `effect_sizes.csv`: feature, d_z, d_z_ci_low, d_z_ci_high, A, A_ci_low, A_ci_high, p_value, p_bh, n_participants, contrast.
- `classifier_loso.csv`: held_out_participant, roc_auc, pr_auc, brier, calibration_slope, calibration_intercept, n_windows.
- `rq4_utensil_bias.csv`: utensil, recall, recall_ci_low, recall_ci_high, n_windows, n_participants, bias_flag (bool; True if recall CI excludes the pooled recall or recall < 0.8 × pooled).
- `rq4_sensitivity.csv`: variant (`primary`|`pure_only`|`all_windows`|`lopo_<PXX>`), estimate_id, estimate, ci_low, ci_high — read by step 09.
- `headline_estimates.csv` (format below).

## Headline-estimate format (steps 04–08)

`headline_estimates.csv`: rq, estimate_id, description, estimate, ci_low, ci_high, p_value, scale (`ratio`|`difference`|`probability`|`auc`|…), confirmatory (bool), n_meals, n_participants.

## Refit functions for step 09 (R steps 04, 06, 07, 08)

Each R step keeps its headline models in `steps/NN_<slug>/R/headline.R`, sourced by its own notebook **and** by step 09. It defines one function:

```r
headline_fit_<rqN>(data, variant = list())   # e.g. headline_fit_rq3
# data: named list of the tables the step loads (as tibbles/data.frames), built by load_inputs_<rqN>(root)
# variant keys (all optional, defaults = primary analysis):
#   exclude_participant = NULL | "P03"   (leave-one-participant-out)
#   exclude_rq2_outliers = FALSE         (drop meals with out_any in rq2_outliers.csv)
#   missing = "primary" | "cc" | "mi"    (primary follows rq2_decisions.json)
#   exclude_low_agreement = FALSE        (drop low_agreement meals / sensitivity exclusions)
#   prominence = "frozen" | "plus2.5"    (use n_gestures_prom_plus / filter gestures by prominence)
# returns a data.frame in the headline-estimate format (no file writing)
load_inputs_<rqN>(root)                  # reads the step's inputs, returns the named list
```

Variants that cannot be computed in a step return NA rows with a `note`. Prominence −2.5° requires rerunning stage 01 and is reported as not computed.
