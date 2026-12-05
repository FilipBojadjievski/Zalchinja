# Step 01: Preprocessing

**Plan section:** wimid_pipeline_plan.md §3
**Status:** in progress. First pass (default config) done 2026-12-02; notebook trimmed to the RQ1–RQ3 scope on 2026-12-05 but **not rerun** yet, so the files in `wimid_preprocessed/` still contain the dropped columns. Rerun with frozen config pending step 02.
**Inputs:** `WIMID/WIMID/data/smartwatch_measurements/PXX/*.csv`, `WIMID/WIMID/data/food_diary/food_diary.csv`
**Outputs:** kept at their original locations (not moved, per CLAUDE.md):
- notebook: `wimid_preprocessing.ipynb` (project root)
- tables: `wimid_preprocessed/` (`diary_clean`, `windows`, `gestures`, `meals_signal` parquet, `stream25/PXX.parquet`, `qc_files.csv`, `qc_meal_label_agreement.csv`, `config.json`)

Column-level schema: `steps/INTERFACES.md`.

## Goal
Turn the raw WIMID IMU files and food diary into clean per-meal, per-window, per-gesture and 25 Hz tables, using the default parameters, so that Gate 1 and the calibration step have something to work on. Since the 2026-12-05 rework the outputs serve RQ1 (utensil effect: `diary_clean`, plus `gestures`/`meals_signal` for the secondary analysis), RQ2 (signal signature: `windows`) and RQ3 (within-meal slowing: `gestures`, `meals_signal`, `stream25`).

## Checks / gate criteria
- [x] Outputs exist: diary_clean 159 rows, meals_signal 159 rows, windows 633 037 rows, gestures 111 811 rows, stream25 for P01–P11 — checked 2026-12-02
- [x] Notebook trimmed to the plan §3 scope (dropped columns no longer written; `count_last_digit`, `count_mult5`, `count_mult10`, all `flag_*` kept) — 2026-12-05, validated statically (nbformat validation and `ast.parse` of every code cell), not executed
- [ ] Rerun so that `wimid_preprocessed/` matches the trimmed notebook (diary_clean and meals_signal without the dropped columns; all other values unchanged)
- [ ] Gate 1 (separate step: `steps/01g_gate1_data_qc/`)

## Decisions and deviations
- 2026-12-02: notebook and outputs left in place instead of moving them under `steps/01_preprocessing/`, per CLAUDE.md.
- 2026-12-02: `config.json` is written to `wimid_preprocessed/config.json` (not `config/config.json` as the plan says), with values stored as strings. Downstream steps read it from there.
- 2026-12-02: the notebook's `DATA_ROOT = Path("WIMID/data")` does not match the unpacked layout `WIMID/WIMID/data/`; adjust before rerunning. (2026-12-05: the current notebook already uses `./WIMID/WIMID/data`.)
- 2026-12-02: the raw `food_diary.csv` names the participant column `Subject`, but the notebook reads `diary_raw["Subjects"]` (as the README says), so the saved notebook would raise a `KeyError` if rerun as-is. Fix before the rerun. Research: ../01g_gate1_data_qc/research/diary-participant-column.md (2026-12-05: the current notebook already reads `diary_raw["Subject"]`.)
- Parameters are hardcoded constants; a rerun with `config/config_frozen.json` needs a cell that overrides them from that file (manual step after step 02).
- 2026-12-05: notebook trimmed for the narrowed scope (plan §3 "Changes to the existing notebook"), because the columns served only the former RQ2 (diary reliability) and former RQ5 (rate estimation), which are out of scope:
  - `diary_clean` no longer has `start_minute`, `start_on_00_30`, `rate_per_min`, `rz_duration_min`, `rz_rate_per_min`, `rz_intake_count`, `out_duration_min`, `out_rate_per_min`, `out_intake_count`. The `robust_z` helper was removed.
  - `flag_rate_implausible` is still computed, now inline as `(intake_count / duration_min) > RATE_MAX_PER_MIN`; same values as before (NaN count → False).
  - `meals_signal` no longer has `rate_per_min`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm`. The spectral-rate code (Welch on the longest in-meal piece) was removed because it fed only `gesture_rate_spec_pm`.
  - `ROBUST_Z` stays in the config cell and `config.json` for compatibility (`steps/INTERFACES.md`), marked unused.
  - Kept: `count_last_digit`, `count_mult5`, `count_mult10` (RQ1 rounding check), `dur_whole_5min` and every `flag_*`.
  - The second visual-check panel (section 8) plotted diary vs signal rates; it now plots diary intake count vs `n_gestures` per meal. It is a plot only, not a saved output.
  - Stale saved outputs of the two changed cells (meals_signal preview, visual-check figures) were cleared; other saved outputs are from the 2026-12-02 run.
  - Markdown and comments renamed to the new RQ IDs (RQ1 utensil, RQ2 signal, RQ3 slowing). No other computation changed.
- 2026-12-05: until the rerun, `wimid_preprocessed/diary_clean.parquet` and `meals_signal.parquet` still contain the dropped columns; downstream steps must select columns explicitly and not use them (`steps/INTERFACES.md`).

## Research
- [diary-participant-column](../01g_gate1_data_qc/research/diary-participant-column.md) — raw `food_diary.csv` uses `Subject`, not `Subjects` as the README says (research lives in step 01g).
- No research was needed for the 2026-12-05 trim: it follows plan §3 directly.
