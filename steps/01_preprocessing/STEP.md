# Step 01: Preprocessing

**Plan section:** wimid_pipeline_plan.md §3
**Status:** done (first pass, default config); rerun with frozen config pending step 02
**Inputs:** `WIMID/WIMID/data/smartwatch_measurements/PXX/*.csv`, `WIMID/WIMID/data/food_diary/food_diary.csv`
**Outputs:** kept at their original locations (not moved, per CLAUDE.md):
- notebook: `wimid_preprocessing.ipynb` (project root)
- tables: `wimid_preprocessed/` (`diary_clean`, `windows`, `gestures`, `meals_signal` parquet, `stream25/PXX.parquet`, `qc_files.csv`, `qc_meal_label_agreement.csv`, `config.json`)

Column-level schema: `steps/INTERFACES.md`.

## Goal
Turn the raw WIMID IMU files and food diary into clean per-meal, per-window, per-gesture and 25 Hz tables, using the default parameters, so that Gate 1 and the calibration step have something to work on.

## Checks / gate criteria
- [x] Outputs exist: diary_clean 159 rows, meals_signal 159 rows, windows 633 037 rows, gestures 111 811 rows, stream25 for P01–P11 — checked 2026-12-02
- [ ] Gate 1 (separate step: `steps/01g_gate1_data_qc/`)

## Decisions and deviations
- 2026-12-02: notebook and outputs left in place instead of moving them under `steps/01_preprocessing/`, per CLAUDE.md.
- 2026-12-02: `config.json` is written to `wimid_preprocessed/config.json` (not `config/config.json` as the plan says), with values stored as strings. Downstream steps read it from there.
- 2026-12-02: the notebook's `DATA_ROOT = Path("WIMID/data")` does not match the unpacked layout `WIMID/WIMID/data/`; adjust before rerunning.
- 2026-12-02: the raw `food_diary.csv` names the participant column `Subject`, but the notebook reads `diary_raw["Subjects"]` (as the README says), so the saved notebook would raise a `KeyError` if rerun as-is. Fix before the rerun. Research: ../01g_gate1_data_qc/research/diary-participant-column.md
- Parameters are hardcoded constants; a rerun with `config/config_frozen.json` needs a cell that overrides them from that file (manual step after step 02).

## Research
- none yet
