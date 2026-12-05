# Step 01g: Gate 1, data QC

**Plan section:** wimid_pipeline_plan.md §4
**Status:** not started (notebook written, not run)
**Inputs:**
- `wimid_preprocessed/diary_clean.parquet`, `meals_signal.parquet`, `qc_files.csv`, `qc_meal_label_agreement.csv`, `stream25/PXX.parquet` (columns `timestamp_ms`, `label` only)
- `WIMID/WIMID/data/food_diary/food_diary.csv` (raw diary, for check 1.9 and the row count in 1.1)
- `WIMID/WIMID/data/smartwatch_measurements/` (folder listing only, for 1.1)
- `wimid_preprocessing.ipynb` (source code only: `TYPE_MAP` is parsed from it for 1.9; a copy is hard-coded as fallback)
- `config/config_frozen.json` if it exists (only its SHA-256 is recorded; no hash check, this gate runs before the freeze)

**Outputs** (`outputs/`):
- `gate1_checks.csv` — check_id, description, value, criterion, passed, action (format in `steps/INTERFACES.md`)
- `gate1_report.md` — same table, overall PASS/FAIL line, blocking-failure line, exclusion summary
- `exclusions.csv` — unit_type, unit_id, check_id, reason, applies_to (the plan's `results/exclusions.csv`)
- `gate1_file_checks.csv` — per IMU file values and flags for 1.3–1.5
- `gate1_meal_checks.csv` — per meal IMU overlap (1.2), label agreement (1.6), coverage (1.7), diary flags (1.8)
- `gate1_eating_outside_meals.csv` — per participant labelled eating time inside / outside diary meals (1.6)
- `run_info.json` — step, seed, run_utc, config_frozen_sha256, overall result, input hashes
- `session_info.txt` — `pip freeze`

Notebook: `01g_gate1_data_qc.ipynb`. Seed: 20261202 (no random draws in this step; recorded for the contract).

## Goal
Check that the stage 01 tables are complete and physically sane before any calibration or analysis: totals match the README, IMU and diary share one epoch-ms clock, sampling is regular, accelerometer and gyroscope units are right, the `Label` column agrees with the diary, meals are covered by IMU data, the diary has no integrity problems and every intake-type token is known. Every excluded unit is recorded in `outputs/exclusions.csv` with the reason. The gate is rerun after stage 01 is rerun with `config_frozen.json` (plan §5 step 7).

## Checks / gate criteria
- [ ] 1.1 Totals match README: 11 participants, 159 meals, 75 counted, ~528 h (±1 %) — result: pending (not run)
- [ ] 1.2 Timestamps are epoch ms in one clock; every diary meal overlaps IMU data (stream25) — result: pending (not run)
- [ ] 1.3 Sampling regular: `share_dt_not_10ms` < 1 % per file — result: pending (not run)
- [ ] 1.4 Gravity sane: `acc_norm_median_g` in 0.95–1.05 g per file — result: pending (not run)
- [ ] 1.5 Gyroscope units: `gyro_abs_p99_dps` roughly 20–300 deg/s (tolerant bounds 10–500) — result: pending (not run)
- [ ] 1.6 Label vs diary: label agreement ≥ 0.95 in every meal; labelled eating outside diary meals ≤ max(60 s, 1 % of in-meal labelled eating) per participant — result: pending (not run)
- [ ] 1.7 Meal coverage ≥ 0.8 (else excluded from the signal-based analyses: RQ1 secondary, RQ2 window labels, RQ3; kept for the diary-based RQ1 primary) — result: pending (not run)
- [ ] 1.8 Diary integrity: no `flag_overlap_prev`, `flag_nonpositive_dur`, `count_unparseable`; unique `meal_id` — result: pending (not run)
- [ ] 1.9 No unknown intake-type tokens (re-derived from raw `Intake_type`), and re-derived utensil flags match `diary_clean` — result: pending (not run)

Pre-run inspection (2026-12-02, short pandas summaries, not the notebook run): 1.4 is expected to FAIL strictly (25/127 files have median |acc| 1.050–1.070 g; units are clearly g), 1.5 is expected to pass with one file (P09_session03, p99 = 318 deg/s) above the nominal 300; all other checks look like they will pass (eating outside meals = 0 h, coverage ≥ 0.999, agreement = 1.0).

## Decisions and deviations
- 2026-12-02: outputs written to `steps/01g_gate1_data_qc/outputs/` instead of the plan's `results/gate1_report.md` and `results/exclusions.csv`, per CLAUDE.md Rule 1 and `steps/INTERFACES.md`.
- 2026-12-02: the gate is a separate step folder, not "the end of stage 01 / first cells of stage 02" (plan §4), per CLAUDE.md Rule 1.
- 2026-12-02: "~528 h" operationalised as ±1 % of 528 h; "roughly 20–300 deg/s" as hard bounds 10–500 deg/s (files outside 20–300 listed); "~0 h eating outside diary meals" as ≤ max(60 s, 1 % of in-meal labelled eating) per participant. Research: research/gate1-tolerances.md
- 2026-12-02: 1.4 keeps the plan's strict 0.95–1.05 g criterion (no "roughly" in the plan), so `passed` can be False; a separate units test (median |acc| in 0.5–2 g) decides whether that failure is blocking. Research: research/gate1-tolerances.md
- 2026-12-02: the report has two verdicts: **Overall** (strict: PASS only if every check passes) and **gate decision** (PROCEED if every failure is resolved by the plan's own in-gate action, i.e. an exclusion recorded or units confirmed; STOP otherwise). Research: research/gate-blocking-rule.md
- 2026-12-02: exclusion `applies_to` per check: 1.2 no overlap → signal; 1.3 broken file → all; 1.6 low agreement meal / participant with eating outside meals → sensitivity; 1.7 coverage < 0.8 → signal (RQ1 secondary, RQ2, RQ3; kept in the diary-based RQ1 primary); 1.8 non-positive duration or overlap → all, unparseable count → diary. Research: research/gate-blocking-rule.md
- 2026-12-02: 1.9 re-derives the tokens from the raw diary instead of reading the stage 01 printout (which is not saved), with the same `TYPE_MAP` and tokenizer as `wimid_preprocessing.ipynb`. The raw diary's participant column is `Subject` (README says `Subjects`); both names are accepted. Research: research/diary-participant-column.md
- 2026-12-05: scope rework (plan now covers RQ1 utensil effect, RQ2 signal signature, RQ3 within-meal slowing; former RQ2 diary reliability and RQ5 rate estimation dropped). Check 1.7 text and action updated: coverage exclusions (`applies_to = signal`) apply to RQ1 secondary, RQ2 and RQ3 and keep the meal for the diary-based RQ1 primary analysis (previously worded as "kept for diary-only RQ2"). No check logic, threshold or `applies_to` value changed. No check uses the columns dropped from stage 01 (`start_minute`, `start_on_00_30`, `rz_*`, `out_*`, `rate_per_min`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm`). Deviations are copied to `steps/07_robustness/STEP.md` (formerly step 09). Research: research/gate-blocking-rule.md (dated note added)

## Research
- [gate1-tolerances](research/gate1-tolerances.md) — numeric thresholds for the "~"/"roughly" criteria (hours ±1 %, gyro 10–500 deg/s, outside-meal eating ≤ max(60 s, 1 %)) and why 1.4 stays strict.
- [gate-blocking-rule](research/gate-blocking-rule.md) — strict overall PASS/FAIL plus a PROCEED/STOP decision based on whether the plan's "if it fails" action can be completed inside the gate; `applies_to` per check (unchanged by the 2026-12-05 scope rework).
- [diary-participant-column](research/diary-participant-column.md) — raw `food_diary.csv` uses `Subject`, not `Subjects` as the README says.
