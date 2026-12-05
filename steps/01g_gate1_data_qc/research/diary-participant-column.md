# What is the participant column called in the raw food_diary.csv?

**Date:** 2026-12-02 · **Step:** 01g_gate1_data_qc · **Status:** answered

## Question
Check 1.9 re-derives the intake-type tokens from the raw diary and compares the resulting utensil flags with `diary_clean.parquet` row by row, which needs the participant column. The README and `wimid_preprocessing.ipynb` both use `Subjects`.

## Findings
- WIMID README, "CSV Columns (food_diary.csv)": lists `Subjects` (`WIMID/WIMID/README.md`, l. 74).
- `wimid_preprocessing.ipynb` cell 4 reads `diary_raw["Subjects"]`.
- The actual header of `WIMID/WIMID/data/food_diary/food_diary.csv` (pandas, 2026-12-02) is `['Subject', 'Meal_start', 'Meal_end', 'Intake_count', 'Intake_type']`, 159 rows.
- `Intake_type` values present (2026-12-02): H 69, F 42, H-F 16, S 9, H-S 7, S-H 7, S-Chopsticks 3, F-S 2, S-F 1, H-F-S 1, F-H 1, H-S-F 1; no missing values. With the stage 01 tokenizer (upper-case, split on `-` with optional spaces) every token is in `TYPE_MAP` = {H, F, S, CHOPSTICKS}.

## Conclusion / decision
The gate notebook accepts either `Subject` or `Subjects`. The stage 01 notebook as saved would fail with a `KeyError` on the current raw file, so `diary_clean.parquet` must have been produced by a locally patched run; this is a reproducibility issue for step 01, reported to the coordinator (not fixed here: step 01 is outside this folder).

## Sources
- WIMID v1.0 README (`WIMID/WIMID/README.md`), WIMID Zenodo record.
- `wimid_preprocessing.ipynb`, cell 4 (this project).
- Pandas header read of `food_diary.csv`, 2026-12-02.
