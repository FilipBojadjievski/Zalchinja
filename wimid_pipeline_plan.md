# WIMID data evaluation pipeline plan

**Project:** Залчиња · **Data:** WIMID v1.0 (11 participants, ~528 h, 159 meals, 75 with intake counts)
**Starts from:** `wimid_preprocessing.ipynb` (stage 1) · **Companion:** `wimid_research_details.md` (hypotheses, models, interpretation)

This plan takes the preprocessed tables through quality gates, threshold calibration and one analysis stage per research question. Each stage has fixed inputs, outputs, and a check that must pass before the next stage runs.

---

## 1. Pipeline at a glance

```mermaid
flowchart TD
    A[WIMID raw<br/>IMU CSVs + food_diary.csv] --> B[01 Preprocessing<br/>wimid_preprocessing.ipynb]
    B --> C{Gate 1<br/>Data QC}
    C -->|pass| D[02 Calibration subset<br/>freeze thresholds]
    C -->|fail| B
    D --> E{Gate 2<br/>Thresholds frozen}
    E --> F[03 Derived tables<br/>bouts, latencies, joins]
    F --> G2[04 RQ2 Diary reliability]
    F --> G4[05 RQ4 Signal signature]
    G2 --> G3[06 RQ3 Utensil effect]
    G4 --> G3
    G2 --> G5[07 RQ5 Rate estimation]
    G4 --> G5
    F --> G6[08 RQ6 Within-meal slowing]
    G3 & G5 & G6 --> H[09 Robustness + reporting]
```

RQ2 and RQ4 run first because their results feed into later stages. RQ2 decides how to treat missing and rounded counts (used in RQ3 and RQ5). RQ4 shows whether detection is biased by utensil (used in RQ3, RQ5 and RQ6).

| Stage | Notebook | Language | Main inputs | Main outputs |
|---|---|---|---|---|
| 01 | `01_preprocessing.ipynb` (existing) | Python | raw WIMID | `diary_clean`, `windows`, `gestures`, `meals_signal`, `stream25/`, QC files |
| 02 | `02_calibration.ipynb` | Python | `stream25/`, `gestures`, `windows` (calibration participants only) | `config_frozen.json`, calibration report |
| 03 | `03_derived_tables.ipynb` | Python | stage 01 tables + frozen config | `meals_analysis`, `bouts`, `gesture_intervals`, `windows_analysis` |
| 04 | `04_rq2_diary.Rmd` | R | `meals_analysis` | RQ2 tables/figures, `rq2_decisions.json` |
| 05 | `05_rq4_signal.ipynb` | Python | `windows_analysis` | RQ4 effect sizes, classifier results |
| 06 | `06_rq3_utensil.Rmd` | R | `meals_analysis`, RQ2 decisions | rate ratios, imputation results |
| 07 | `07_rq5_rate.Rmd` | R | `meals_analysis`, RQ2 decisions | agreement statistics, skill score |
| 08 | `08_rq6_slowing.Rmd` | R | `gesture_intervals`, `bouts` | phase models, GAMM, hazard models |
| 09 | `09_robustness.Rmd` | R | all model objects | leave-one-participant-out, sensitivity grid, final tables |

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
│   ├── rq2/ rq3/ rq4/ rq5/ rq6/   # tables (.csv), figures (.png/.pdf), model objects (.rds)
│   └── robustness/
├── notebooks/                     # 01–09
├── requirements.txt               # Python
└── renv.lock                      # R (renv::snapshot())
```

Rule: each stage only reads from earlier stages' folders and writes to its own. Nothing is edited by hand downstream of `WIMID/`.

---

## 3. Stage 01: Preprocessing (existing notebook)

Already implemented in `wimid_preprocessing.ipynb`. For reference, the outputs and their key columns are:

| File | Grain | Key columns |
|---|---|---|
| `diary_clean.parquet` | 1 row per meal (159) | `meal_id`, `participant`, `meal_start_ms`, `meal_end_ms`, `duration_min`, `intake_count`, `count_missing`, `utensil`, `uses_hand/fork/spoon/chopsticks`, `n_types`, `tod_block`, `study_day`, `meal_index`, `count_last_digit`, `count_mult5`, `count_mult10`, `start_minute`, `start_on_00_30`, `rate_per_min`, `flag_*`, `rz_*`, `out_*` |
| `windows.parquet` | 1 row per 15-s window (3-s step) | `participant`, `segment`, `t_start_ms`, `label_frac`, `eating`, `pure`, `sedentary`, `meal_id`, and 20 features (`pitch_mean`, `pitch_sd`, `roll_mean`, `roll_sd`, `gestures_per_min`, `ipi_mean_s`, `ipi_cv`, `acf_lag_s`, `acf_height`, `dom_freq_hz`, `band_power_frac`, `spec_entropy`, `gyro_rms_dps`, `accbp_energy`, `acc_dyn_sd_g`, `still_frac`, `roll_amount_deg`, `roll_active_frac`) |
| `gestures.parquet` | 1 row per detected pitch peak | `participant`, `segment`, `timestamp_ms`, `prominence_deg`, `pitch_deg`, `meal_id` |
| `meals_signal.parquet` | 1 row per meal | `meal_id`, `coverage`, `label_agreement`, `n_gestures`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm` + diary fields |
| `stream25/PXX.parquet` | 25 Hz samples | `timestamp_ms`, `segment`, `pitch_deg`, `roll_deg`, `gyro_roll_dps`, `gyro_mag_dps`, `label` |
| `qc_files.csv` | 1 row per IMU file | `hours`, `dt_median_ms`, `share_dt_not_10ms`, `n_gaps`, `gap_hours`, `eating_share`, `acc_norm_median_g`, `gyro_abs_p99_dps` |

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
| 1.7 | Meal coverage | `meals_signal.coverage` | ≥ 0.8 for signal-based analyses | Exclude from signal analyses (keep for diary-only RQ2) |
| 1.8 | Diary integrity | `diary_clean.flag_overlap_prev`, `flag_nonpositive_dur`, `count_unparseable` | none | Fix or exclude, and record it |
| 1.9 | Unknown intake-type tokens | stage 01 printout | none | Add them to `TYPE_MAP` and rerun stage 01 |

**Gate output:** `results/gate1_report.md` (one table with pass/fail per check) and `results/exclusions.csv`.

---

## 5. Stage 02: Calibration subset and threshold freeze

**Purpose:** set the `CHECK` parameters once, on data that the confirmatory analyses won't reuse for those decisions, then lock them.

1. **Choose the calibration subset.** Pick 2 participants at random (fixed seed, recorded), or the first 20% of each participant's meals. The second option keeps all 11 people in the analysis but costs some meals. Recommended: 2 random participants, reported as excluded from the RQ5/RQ6 confirmatory estimates.
2. **Axis convention.** On calibration meals, plot pitch and all three gyroscope axes. Confirm that pitch rises at hand-to-mouth movements, and that `ROLL_GYRO_AXIS` has the largest rotation during eating. Fix the sign or axis if not.
3. **Peak prominence (`PEAK_PROM_DEG`).** Run a grid of 5–20° in 2.5° steps. For each value, compare the gesture count with the diary count on the calibration meals that have counts. Pick the value that minimises the median absolute log ratio. Don't pick on correlation, which rewards duration rather than rate.
4. **Gyroscope cutoff (`GYRO_LP_HZ`).** Compare 3, 5 and 8 Hz on the roll features. Keep 5 Hz unless results differ materially.
5. **Sedentary threshold (`SEDENTARY_ACC_SD_G`).** Find the trough of the log `acc_dyn_sd_g` histogram for non-eating windows.
6. **Bout gap (for RQ6).** Plot the log inter-gesture interval histogram within meals. Set the gap at the valley between within-bout intervals and pauses; 30 s is the default.
7. **Rerun stage 01** with the frozen values (`config_frozen.json`), then rerun the Gate 1 checks.

**Gate 2 output:** `config_frozen.json` (with a hash recorded in the report), `results/calibration_report.md` (plots and the chosen values). After this point, any threshold change must be listed in the robustness stage as a deviation.

---

## 6. Stage 03: Derived analysis tables

Columns that the stage 01 tables don't contain yet, but the analyses need.

| Output | Built from | New columns | Used by |
|---|---|---|---|
| `meals_analysis.parquet` | `diary_clean` ⋈ `meals_signal` | `is_calibration`, `analysis_ok` (coverage ≥ 0.8 and label agreement ≥ 0.95), `onset_latency_s` (first gesture − Meal_start), `offset_latency_s` (Meal_end − last gesture), `rounded_count` (= `count_mult5`), `log_duration`, person-mean utensil shares (`p_fork`, `p_spoon`, …) and within-person deviations | RQ2, RQ3, RQ5 |
| `gesture_intervals.parquet` | `gestures` (within meals) ⋈ `diary_clean` | `t_norm` (0–1 within meal), `phase` (thirds), `igi_s` (time to the next gesture), `censored` (last interval cut off by Meal_end), `bout_id` | RQ6 |
| `bouts.parquet` | `gesture_intervals` | per bout: `start`, `end`, `n_gestures`, `phase`; per meal and phase: `time_in_bouts_share`, `within_bout_rate` | RQ6 |
| `windows_analysis.parquet` | `windows` ⋈ `diary_clean` (on `meal_id`) | `utensil` for eating windows; `contrast_set` = eating / non-eating sedentary / non-eating other; `tod_block` from `t_start_ms` | RQ4 |
| `rq6_bins.parquet` | `gestures` | per meal, 30-s bins: `n_gestures`, `exposure_s`, `bin_mid_t_norm` | RQ6 hazard model |

**Checks:**
- `meals_analysis` has exactly 159 rows.
- The gesture counts in `gesture_intervals` match `meals_signal.n_gestures` meal by meal.
- In `windows_analysis`, every eating window with `pure == True` has a `meal_id`.

---

## 7. Analysis stages (04–08)

The full specifications are in `wimid_research_details.md`. Here only the run order, inputs and expected outputs are listed.

### Stage 04: RQ2, diary reliability (`04_rq2_diary.Rmd`)
- **Data:** all 159 meals (missingness model); the 75 counted meals (heaping, outliers, agreement with signal counts).
- **Steps:** missingness GLMM → heaping indices and χ² last-digit test → rounded vs non-rounded agreement with the signal → reactivity (counted vs uncounted signal rate) → onset/offset latency → outlier flags (univariate and MCD).
- **Outputs:** `results/rq2/*.csv`, figures, and **`rq2_decisions.json`**, which carries two decisions forward:
  - `missing_mechanism`: `"MCAR-plausible"` or `"MAR-use-imputation"`, which decides whether RQ3/RQ5 use complete cases or multiple imputation as the primary analysis;
  - `rounded_counts`: `"treat-as-exact"`, `"down-weight"` or `"interval-censor"`.

### Stage 05: RQ4, signal signature (`05_rq4_signal.ipynb`)
- **Data:** `windows_analysis`, primary contrast eating vs non-eating sedentary, pure windows.
- **Steps:** per-participant means → d_z and A with cluster-bootstrap CIs → LMMs with random slopes → PCA → nested-LOSO elastic net (ROC-AUC, PR-AUC, Brier, calibration) → feature × utensil models.
- **Outputs:** `results/rq4/effect_sizes.csv`, `classifier_loso.csv`, figures, and **`rq4_utensil_bias.csv`** (per-utensil detection recall), which RQ3/RQ5/RQ6 read to decide whether signal outcomes need utensil-specific caveats or exclusions.

### Stage 06: RQ3, utensil effect (`06_rq3_utensil.Rmd`)
- **Data:** primary = 75 counted meals (or all 159 with imputation, per `rq2_decisions.json`); secondary = all `analysis_ok` meals with signal counts.
- **Steps:** NB GLMM with offset → DHARMa diagnostics → within–between model → duration model → imputation (`mice`, m = 50) → stacked diary/signal model → parametric bootstrap and `brms` fit.
- **Outputs:** rate-ratio table (all model variants side by side), diagnostic plots, `.rds` model objects.

### Stage 07: RQ5, rate estimation (`07_rq5_rate.Rmd`)
- **Data:** counted, `analysis_ok`, non-calibration meals.
- **Steps:** peak and spectral rates vs diary → repeated-measures Bland–Altman (raw and log) → ICC(A,1) and CCC with bootstrap CIs → duration-only baseline and skill score → Deming regression → personal calibration (leave-one-meal-out) → error model by utensil/duration/rounding.
- **Outputs:** agreement table, Bland–Altman plots, skill scores with CIs.

### Stage 08: RQ6, within-meal slowing (`08_rq6_slowing.Rmd`)
- **Data:** all `analysis_ok`, non-calibration meals ≥ 5 min.
- **Steps:** phase NB GLMM with offset → per-meal Kissileff fits → GAMM on log IGI → piecewise-exponential hazard model → bout decomposition → moderators and tail-exclusion sensitivity.
- **Outputs:** phase rate ratios, the GAMM curve figure, decomposition table.

---

## 8. Stage 09: Robustness and reporting

1. **Leave-one-participant-out:** refit every headline model 11 times and plot the range of each estimate.
2. **Sensitivity grid:** one table, with rows = headline estimates and columns = variants. The variants are: primary; exclude RQ2 outliers; complete cases vs imputation; pure windows only; prominence ±2.5°; exclude low-agreement meals.
3. **Multiplicity:** Holm across the confirmatory tests (listed in `wimid_research_details.md`), and Benjamini–Hochberg across the RQ4 features.
4. **Deviations log:** every change from this plan or from `config_frozen.json`, with the reason.
5. **Final tables:** one per RQ, plus the sensitivity grid. Use the GRRAS checklist ([Kottner et al. 2011, *J Clin Epidemiol* 64(1): 96–106](https://researchprofiles.ku.dk/en/publications/guidelines-for-reporting-reliability-and-agreement-studies-grras--4/)) for the RQ2/RQ5 agreement reporting.

---

## 9. Reproducibility rules

- **Environment:** `requirements.txt` (Python) and `renv.lock` (R) are committed. Record `sessionInfo()` and `pip freeze` in each results folder.
- **Seeds:** one seed per stage, set at the top and written to the outputs (calibration subset, bootstraps, imputation, cross-validation folds).
- **Config:** every stage reads `config_frozen.json` and fails if its hash doesn't match the one in the calibration report.
- **Runs:** each notebook runs top to bottom in a clean kernel (`jupyter nbconvert --execute`, `rmarkdown::render`). A `Makefile` or `run_all.sh` runs stages 01→09 in order.
- **Raw data:** `WIMID/` is read-only and never modified. Its licence (CC BY 4.0) requires citing the Zenodo record and Stankoski et al. (2021).

---

## 10. Checklist

- [ ] Stage 01 run with the default config
- [ ] Gate 1 passed; exclusions recorded
- [ ] Calibration subset drawn (seed recorded)
- [ ] Thresholds frozen; stage 01 rerun; Gate 1 rechecked
- [ ] Stage 03 derived tables built and checked
- [ ] RQ2 done; `rq2_decisions.json` written
- [ ] RQ4 done; `rq4_utensil_bias.csv` written
- [ ] RQ3, RQ5, RQ6 done
- [ ] Robustness stage done; deviations log complete
- [ ] Full pipeline reruns from scratch with identical results
