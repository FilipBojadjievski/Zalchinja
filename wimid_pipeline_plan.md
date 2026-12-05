# WIMID data evaluation pipeline plan

**Project:** Залчиња · **Data:** WIMID v1.0 (11 participants, ~528 h, 159 meals, 75 with intake counts)
**Starts from:** `wimid_preprocessing.ipynb` (stage 1) · **Companion:** `wimid_research_details.md` (hypotheses, models, interpretation)

This plan takes the preprocessed tables through quality gates, threshold calibration and one analysis stage per research question. Each stage has fixed inputs, outputs, and a check that must pass before the next stage runs.

### Scope and research questions

The pipeline covers three research questions. They were RQ3, RQ4 and RQ6 in earlier versions of this plan and of `wimid_research_details.md`, and have been renumbered:

| RQ | Topic | Former ID | Primary outcome |
|---|---|---|---|
| **RQ1** | Utensil effect on intake count | RQ3 | Diary intake count per meal (offset: duration) |
| **RQ2** | Signal signature of eating | RQ4 | 15-s window features, eating vs non-eating |
| **RQ3** | Within-meal slowing | RQ6 | Gesture rate and inter-gesture intervals across the meal |

The former RQ2 (diary reliability) and RQ5 (rate estimation) are **out of scope**. Two parts of the former RQ2 are still needed because RQ1's primary outcome is the diary count: the missingness model and the rounding check. They now run as a pre-step inside the RQ1 stage (§7, stage 05). Heaping of meal start times, onset/offset latency, reactivity and multivariate outlier detection are dropped.

---

## 1. Pipeline at a glance

```mermaid
flowchart TD
    A[WIMID raw<br/>IMU CSVs + food_diary.csv] --> B[01 Preprocessing<br/>wimid_preprocessing.ipynb]
    B --> C{Gate 1<br/>Data QC}
    C -->|pass| D[02 Calibration subset<br/>freeze thresholds]
    C -->|fail| B
    D --> E{Gate 2<br/>Thresholds frozen}
    E --> F[03 Derived tables<br/>bouts, intervals, joins]
    F --> G2[04 RQ2 Signal signature]
    G2 --> G1[05 RQ1 Utensil effect<br/>incl. count-quality pre-step]
    G2 --> G3[06 RQ3 Within-meal slowing]
    F --> G1
    F --> G3
    G1 & G3 --> H[07 Robustness + reporting]
```

RQ2 runs first because its per-utensil detection recall (`rq2_utensil_bias.csv`) tells RQ1 and RQ3 whether signal-based outcomes need utensil-specific caveats or exclusions. Stage numbers therefore follow run order, not RQ number.

| Stage | Notebook | Language | Main inputs | Main outputs |
|---|---|---|---|---|
| 01 | `wimid_preprocessing.ipynb` (existing, trimmed, see §3) | Python | raw WIMID | `diary_clean`, `windows`, `gestures`, `meals_signal`, `stream25/`, QC files |
| 02 | `02_calibration.ipynb` | Python | `stream25/`, `gestures`, `windows` (calibration participants only) | `config_frozen.json`, calibration report |
| 03 | `03_derived_tables.ipynb` | Python | stage 01 tables + frozen config | `meals_analysis`, `gesture_intervals`, `bouts`, `rq3_bins`, `windows_analysis` |
| 04 | `04_rq2_signal.ipynb` | Python | `windows_analysis` | RQ2 effect sizes, classifier results, `rq2_utensil_bias.csv` |
| 05 | `05_rq1_utensil.Rmd` | R | `meals_analysis`, `rq2_utensil_bias.csv` | `rq1_count_decisions.json`, rate ratios, imputation results |
| 06 | `06_rq3_slowing.Rmd` | R | `gesture_intervals`, `bouts`, `rq3_bins`, `rq2_utensil_bias.csv` | phase models, GAMM, hazard models |
| 07 | `07_robustness.Rmd` | R | all model objects | leave-one-participant-out, sensitivity grid, final tables |

**Why two languages:** preprocessing and window features are Python (already written). Mixed models with negative-binomial families, imputation pooling, GAMMs and Bayesian GLMMs are much more mature in R (`glmmTMB`, `mice`, `mgcv`, `brms`, `DHARMa`). The hand-off format is Parquet, which R reads with `arrow::read_parquet()`. A Python-only route is possible (`statsmodels`, `bambi`, `pygam`) but has weaker NB-GLMM and diagnostics support.

---

## 2. Folder layout

```text
zalchinja/
├── WIMID/                         # raw release, read-only
├── config/
│   ├── config.json                # written by stage 01 (all parameters, as run)
│   └── config_frozen.json         # written by stage 02 (thresholds locked)
├── wimid_preprocessed/            # stage 01 outputs (do not edit by hand)
│   ├── diary_clean.parquet
│   ├── windows.parquet
│   ├── gestures.parquet
│   ├── meals_signal.parquet
│   ├── stream25/PXX.parquet
│   ├── qc_files.csv
│   └── qc_meal_label_agreement.csv
├── derived/                       # stage 03 outputs
├── results/
│   ├── rq1/ rq2/ rq3/             # tables (.csv), figures (.png/.pdf), model objects (.rds)
│   └── robustness/
├── notebooks/                     # 01–07
├── requirements.txt               # Python
└── renv.lock                      # R (renv::snapshot())
```

Rule: each stage only reads from earlier stages' folders and writes to its own. Nothing is edited by hand downstream of `WIMID/`.

---

## 3. Stage 01: Preprocessing (existing notebook, trimmed)

Implemented in `wimid_preprocessing.ipynb`. With the narrower scope, the outputs and their key columns are:

| File | Grain | Key columns | Used by |
|---|---|---|---|
| `diary_clean.parquet` | 1 row per meal (159) | `meal_id`, `participant`, `meal_start_ms`, `meal_end_ms`, `duration_min`, `intake_count`, `count_missing`, `count_unparseable`, `utensil`, `uses_hand/fork/spoon/chopsticks`, `n_types`, `tod_block`, `study_day`, `meal_index`, `count_last_digit`, `count_mult5`, `count_mult10`, `flag_*` | RQ1, joins for RQ2/RQ3 |
| `windows.parquet` | 1 row per 15-s window (3-s step) | `participant`, `segment`, `t_start_ms`, `label_frac`, `eating`, `pure`, `sedentary`, `meal_id`, and the window features (`pitch_mean`, `pitch_sd`, `roll_mean`, `roll_sd`, `gestures_per_min`, `ipi_mean_s`, `ipi_cv`, `acf_lag_s`, `acf_height`, `dom_freq_hz`, `band_power_frac`, `spec_entropy`, `gyro_rms_dps`, `accbp_energy`, `acc_dyn_sd_g`, `still_frac`, `roll_amount_deg`, `roll_active_frac`) | RQ2 |
| `gestures.parquet` | 1 row per detected pitch peak | `participant`, `segment`, `timestamp_ms`, `prominence_deg`, `pitch_deg`, `meal_id` | RQ1 (secondary), RQ3 |
| `meals_signal.parquet` | 1 row per meal | `meal_id`, `coverage`, `label_agreement`, `n_gestures` + diary fields | RQ1 (secondary), RQ3, Gate 1 |
| `stream25/PXX.parquet` | 25 Hz samples | `timestamp_ms`, `segment`, `pitch_deg`, `roll_deg`, `gyro_roll_dps`, `gyro_mag_dps`, `label` | Calibration, RQ3 checks |
| `qc_files.csv` | 1 row per IMU file | `hours`, `dt_median_ms`, `share_dt_not_10ms`, `n_gaps`, `gap_hours`, `eating_share`, `acc_norm_median_g`, `gyro_abs_p99_dps` | Gate 1 |

**Changes to the existing notebook** (only things that served the dropped RQs; nothing RQ1–RQ3 need is removed):

- Drop the start-time heaping columns `start_minute` and `start_on_00_30` (former RQ2 only).
- Drop the univariate outlier columns `rz_*` and `out_*` (former RQ2 only). Implausible counts are still caught by the `flag_*` integrity checks.
- Drop `rate_per_min`, `gesture_rate_peak_pm` and `gesture_rate_spec_pm` from `diary_clean` / `meals_signal` (former RQ5 rate agreement). RQ1 models counts with a duration offset and does not need precomputed rates.
- Keep `count_last_digit`, `count_mult5` and `count_mult10`: the RQ1 rounding check uses them.

Until the notebook is updated, the extra columns are harmless; downstream stages must not use them.

**Run:** first pass with the default config, so stage 02 has something to calibrate on.

---

## 4. Gate 1: Data QC (must pass before any analysis)

Run at the end of stage 01, or as the first cells of stage 02. Record every exclusion in `results/exclusions.csv`, with one row per excluded unit and the reason.

| # | Check | Source | Pass criterion | If it fails |
|---|---|---|---|---|
| 1.1 | Totals match README | `diary_clean`, `qc_files` | 11 participants, 159 meals, 75 counted, ~528 h | Stop; check the download and parsing |
| 1.2 | Timestamps are epoch ms in the same clock for IMU and diary | `diary_clean`, `stream25` | every diary meal overlaps IMU data | Investigate the offset before anything else |
| 1.3 | Sampling regular | `qc_files.share_dt_not_10ms` | < 1% per file | Check the interpolation; drop the file if it's broken |
| 1.4 | Gravity sane | `qc_files.acc_norm_median_g` | 0.95–1.05 g | Check units; rescale if in m/s² |
| 1.5 | Gyroscope units | `qc_files.gyro_abs_p99_dps` | roughly 20–300 deg/s | If ~0.3–5, it's rad/s: multiply by 57.3 |
| 1.6 | Label vs diary agree | `qc_meal_label_agreement.csv` | ≥ 95% label = 1 inside every meal; ~0 h eating outside diary meals | Flag the meal; decide whether to exclude it in the sensitivity grid |
| 1.7 | Meal coverage | `meals_signal.coverage` | ≥ 0.8 for signal-based analyses | Exclude from signal analyses (RQ1 secondary, RQ2 window labels, RQ3); keep for the diary-based RQ1 primary analysis |
| 1.8 | Diary integrity | `diary_clean.flag_overlap_prev`, `flag_nonpositive_dur`, `count_unparseable` | none | Fix or exclude, and record it |
| 1.9 | Unknown intake-type tokens | stage 01 printout | none | Add them to `TYPE_MAP` and rerun stage 01 |

**Gate output:** `results/gate1_report.md` (one table with pass/fail per check) and `results/exclusions.csv`.

---

## 5. Stage 02: Calibration subset and threshold freeze

**Purpose:** set the `CHECK` parameters once, on data that the confirmatory analyses won't reuse for those decisions, then lock them.

1. **Choose the calibration subset.** Pick 2 participants at random (fixed seed, recorded), or the first 20% of each participant's meals. The second option keeps all 11 people in the analysis but costs some meals. Recommended: 2 random participants, reported as excluded from the signal-based confirmatory estimates (RQ1 secondary, RQ3). The diary-based RQ1 primary analysis keeps them, because calibration does not touch diary counts' use as an outcome.
2. **Axis convention.** On calibration meals, plot pitch and all three gyroscope axes. Confirm that pitch rises at hand-to-mouth movements, and that `ROLL_GYRO_AXIS` has the largest rotation during eating. Fix the sign or axis if not.
3. **Peak prominence (`PEAK_PROM_DEG`).** Run a grid of 5–20° in 2.5° steps. For each value, compare the gesture count with the diary count on the calibration meals that have counts. Pick the value that minimises the median absolute log ratio. Don't pick on correlation, which rewards duration rather than rate. This drives gesture detection for RQ1 (secondary) and all of RQ3.
4. **Gyroscope cutoff (`GYRO_LP_HZ`).** Compare 3, 5 and 8 Hz on the roll features. Keep 5 Hz unless results differ materially.
5. **Sedentary threshold (`SEDENTARY_ACC_SD_G`).** Find the trough of the log `acc_dyn_sd_g` histogram for non-eating windows. This defines RQ2's primary contrast set.
6. **Bout gap (for RQ3).** Plot the log inter-gesture interval histogram within meals. Set the gap at the valley between within-bout intervals and pauses; 30 s is the default.
7. **Rerun stage 01** with the frozen values (`config_frozen.json`), then rerun the Gate 1 checks.

**Gate 2 output:** `config_frozen.json` (with a hash recorded in the report), `results/calibration_report.md` (plots and the chosen values). After this point, any threshold change must be listed in the robustness stage as a deviation.

---

## 6. Stage 03: Derived analysis tables

Columns that the stage 01 tables don't contain yet, but the analyses need.

| Output | Built from | New columns | Used by |
|---|---|---|---|
| `meals_analysis.parquet` | `diary_clean` ⋈ `meals_signal` | `is_calibration`, `analysis_ok` (coverage ≥ 0.8 and label agreement ≥ 0.95), `rounded_count` (= `count_mult5`), `log_duration`, person-mean utensil shares (`p_fork`, `p_spoon`, …) and within-person deviations | RQ1; meal flags (`analysis_ok`, `is_calibration`) also RQ2, RQ3 |
| `windows_analysis.parquet` | `windows` ⋈ `diary_clean` (on `meal_id`) | `utensil` for eating windows; `contrast_set` = eating / non-eating sedentary / non-eating other; `tod_block` from `t_start_ms` | RQ2 |
| `gesture_intervals.parquet` | `gestures` (within meals) ⋈ `diary_clean` | `t_norm` (0–1 within meal), `phase` (thirds), `igi_s` (time to the next gesture), `censored` (last interval cut off by Meal_end), `bout_id` | RQ3 |
| `bouts.parquet` | `gesture_intervals` | per bout: `start`, `end`, `n_gestures`, `phase`; per meal and phase: `time_in_bouts_share`, `within_bout_rate` | RQ3 |
| `rq3_bins.parquet` | `gestures` | per meal, 30-s bins: `n_gestures`, `exposure_s`, `bin_mid_t_norm` | RQ3 hazard model |

**Checks:**
- `meals_analysis` has exactly 159 rows.
- The gesture counts in `gesture_intervals` match `meals_signal.n_gestures` meal by meal.
- In `windows_analysis`, every eating window with `pure == True` has a `meal_id`.

---

## 7. Analysis stages (04–06)

The full specifications are in `wimid_research_details.md` (under the former IDs: RQ1 = old RQ3, RQ2 = old RQ4, RQ3 = old RQ6). Here only the run order, inputs and expected outputs are listed.

### Stage 04: RQ2, signal signature (`04_rq2_signal.ipynb`)
- **Data:** `windows_analysis`, primary contrast eating vs non-eating sedentary, pure windows.
- **Steps:** per-participant means → d_z and A with cluster-bootstrap CIs → LMMs with random slopes → PCA → nested-LOSO elastic net (ROC-AUC, PR-AUC, Brier, calibration) → feature × utensil models.
- **Outputs:** `results/rq2/effect_sizes.csv`, `classifier_loso.csv`, figures, and **`rq2_utensil_bias.csv`** (per-utensil detection recall), which RQ1 and RQ3 read to decide whether signal outcomes need utensil-specific caveats or exclusions.

### Stage 05: RQ1, utensil effect (`05_rq1_utensil.Rmd`)
- **Pre-step: count quality** (replaces the parts of the former RQ2 that RQ1 depends on).
  - Missingness GLMM on all 159 meals: `count_missing ~ utensil + log_duration + tod_block + (1 | participant)`.
  - Rounding check on the 75 counted meals: share of counts that are multiples of 5 and 10, and a χ² test of last-digit uniformity (`count_last_digit`).
  - Writes **`rq1_count_decisions.json`** with two decisions:
    - `missing_mechanism`: `"MCAR-plausible"` or `"MAR-use-imputation"`, which decides whether the primary analysis uses complete cases or multiple imputation;
    - `rounded_counts`: `"treat-as-exact"`, `"down-weight"` or `"interval-censor"`.
- **Data:** primary = 75 counted meals (or all 159 with imputation, per `rq1_count_decisions.json`); secondary = all `analysis_ok`, non-calibration meals with signal counts.
- **Steps:** NB GLMM with offset → DHARMa diagnostics → within–between model → duration model → imputation (`mice`, m = 50) → stacked diary/signal model (signal arm interpreted with `rq2_utensil_bias.csv`) → parametric bootstrap and `brms` fit.
- **Outputs:** `results/rq1/` rate-ratio table (all model variants side by side), count-quality tables, diagnostic plots, `.rds` model objects.

### Stage 06: RQ3, within-meal slowing (`06_rq3_slowing.Rmd`)
- **Data:** all `analysis_ok`, non-calibration meals ≥ 5 min.
- **Steps:** phase NB GLMM with offset → per-meal Kissileff fits → GAMM on log IGI → piecewise-exponential hazard model → bout decomposition → moderators (including utensil, read against `rq2_utensil_bias.csv`) and tail-exclusion sensitivity.
- **Outputs:** `results/rq3/` phase rate ratios, the GAMM curve figure, decomposition table.

---

## 8. Stage 07: Robustness and reporting

1. **Leave-one-participant-out:** refit every headline model 11 times and plot the range of each estimate.
2. **Sensitivity grid:** one table, with rows = headline estimates and columns = variants. The variants are: primary; complete cases vs imputation (RQ1); rounded counts treated as exact vs the chosen handling (RQ1); pure windows only (RQ2); prominence ±2.5° (RQ1 secondary, RQ3); bout gap ±10 s (RQ3); exclude low-agreement meals.
3. **Multiplicity:** Holm across the confirmatory tests (listed in `wimid_research_details.md`), and Benjamini–Hochberg across the RQ2 features.
4. **Deviations log:** every change from this plan or from `config_frozen.json`, with the reason.
5. **Final tables:** one per RQ, plus the sensitivity grid.

---

## 9. Reproducibility rules

- **Environment:** `requirements.txt` (Python) and `renv.lock` (R) are committed. Record `sessionInfo()` and `pip freeze` in each results folder.
- **Seeds:** one seed per stage, set at the top and written to the outputs (calibration subset, bootstraps, imputation, cross-validation folds).
- **Config:** every stage reads `config_frozen.json` and fails if its hash doesn't match the one in the calibration report.
- **Runs:** each notebook runs top to bottom in a clean kernel (`jupyter nbconvert --execute`, `rmarkdown::render`). A `Makefile` or `run_all.sh` runs stages 01→07 in order.
- **Raw data:** `WIMID/` is read-only and never modified. Its licence (CC BY 4.0) requires citing the Zenodo record and Stankoski et al. (2021).

---

## 10. Checklist

- [ ] Stage 01 trimmed to the RQ1–RQ3 scope and run with the default config
- [ ] Gate 1 passed; exclusions recorded
- [ ] Calibration subset drawn (seed recorded)
- [ ] Thresholds frozen; stage 01 rerun; Gate 1 rechecked
- [ ] Stage 03 derived tables built and checked
- [ ] RQ2 done; `rq2_utensil_bias.csv` written
- [ ] RQ1 count-quality pre-step done; `rq1_count_decisions.json` written
- [ ] RQ1 and RQ3 done
- [ ] Robustness stage done; deviations log complete
- [ ] Full pipeline reruns from scratch with identical results
