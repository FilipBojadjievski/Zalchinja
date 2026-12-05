# How should Gate 1's approximate criteria ("~528 h", "roughly 20–300 deg/s", "~0 h outside meals", 0.95–1.05 g) be turned into numeric pass rules?

**Date:** 2026-12-02 · **Step:** 01g_gate1_data_qc · **Status:** answered

## Question
Plan §4 states several criteria loosely ("~528 h", "roughly 20–300 deg/s", "~0 h eating outside diary meals"). A notebook needs exact numbers. `wimid_research_details.md`, which the plan defers to, does not exist, so the thresholds are chosen here. Separately, pre-run inspection showed that check 1.4 (0.95–1.05 g) fails for some files, so the question is whether to widen it.

## Findings
- **Hours.** The README says the data "comprise approximately 528 hours of recordings" (WIMID README, l. 6). Stage 01 computes `qc_files.hours` per file as last − first timestamp; on 2026-12-02 the sum over 127 files was 528.01 h, with `gap_hours` = 0 for every file (pandas summary of `wimid_preprocessed/qc_files.csv`). The README rounds to whole hours, so any parsing that loses or duplicates a file shifts the total by ≥ 0.11 h (shortest file 0.115 h) and usually by hours (median file 3.2 h).
- **Gyroscope.** The plan's failure mode is rad/s data, which would give p99 ≈ 0.3–5 (plan §4, row 1.5): 1 rad/s = 57.2958 deg/s. On 2026-12-02 per-file `gyro_abs_p99_dps` ranged 74.1–318.4 deg/s; one file (P09_session03, 3.7 h) is above 300. A unit error moves values by a factor of ~57, so any bound well away from both 5 and 300 separates the two cases.
- **Accelerometer.** Per-file `acc_norm_median_g` ranged 0.969–1.070 g; 25 of 127 files lie above 1.05 (max 1.070), none below 0.95. Data in m/s² would give ≈ 9.81 (1 g = 9.80665 m/s², standard gravity, BIPM SI Brochure 9th ed.). A 5–7 % excess over 1 g is the size of a consumer-sensor offset/sensitivity error, not a unit error; accelerometer auto-calibration methods exist precisely because free-living wrist devices show such deviations from 1 g at rest (van Hees et al. 2014; not re-read for this note, cited from memory, **unverified**).
- **Effect on stage 01 features.** Stage 01 computes pitch = atan2(−gx, √(gy²+gz²)) and roll = atan2(gy, gz) from the low-passed acceleration (`wimid_preprocessing.ipynb`, `process_segment`). A common scale factor on all three axes cancels in these ratios; an axis-specific offset does not and biases angles slightly (an offset of 0.05 g on one axis tilts the angle by up to atan(0.05) ≈ 2.9°). Gesture detection uses peak *prominence* (relative pitch change), which is even less affected.
- **Eating outside diary meals.** The README says `Meal_start`/`Meal_end` "correspond to eating periods indicated by the Label column" (WIMID README, l. 96–100), so the ideal value is exactly 0 h. Stage 01's 25 Hz stream keeps every 4th 100 Hz sample (`DECIM = 4`), so one stream25 sample = 40 ms and a boundary mismatch of one sample per meal edge is ≤ 2 × 159 × 40 ms ≈ 13 s in total. On 2026-12-02 the measured outside-meal eating time was 0.000 h for all 11 participants (in-meal labelled eating 20.95 h in total, 0.25–4.78 h per participant).
- **Coverage / agreement** criteria (0.8, 0.95) are exact numbers in the plan and are used as written.

## Conclusion / decision
- **1.1 hours:** pass if |Σ hours − 528| / 528 ≤ 1 % (522.7–533.3 h). This tolerates the README's rounding and small differences in how duration is measured, and fails if a whole typical file is lost.
- **1.4:** keep the plan's strict 0.95–1.05 g (the plan does not say "roughly"), so `passed` is False when any file is outside. A separate units test (every file's median |acc| in 0.5–2 g) decides whether the failure is blocking: if units are g, the failure is recorded as a sensor offset, the files are listed in `gate1_file_checks.csv`, no rescale and no exclusion. If any file is outside 0.5–2 g, units are suspect and the gate is blocking (rescale in stage 01 and rerun).
- **1.5:** "roughly 20–300" becomes hard bounds 10–500 deg/s (a factor ≈ 2 / 1.7 outside the nominal range, still ≥ 2× above the rad/s ceiling of 5). Files outside the nominal 20–300 are listed in the check's `value` text but do not fail it. A file < 10 deg/s is reported as suspected rad/s.
- **1.6 outside meals:** per participant, labelled eating time outside every diary meal ≤ max(60 s, 1 % of that participant's in-meal labelled eating time). The 60 s floor covers boundary rounding (≈ 13 s worst case for the whole dataset, see above) with margin; the 1 % term scales with how much a participant eats. A participant above the threshold gets an exclusion row (unit_type `participant`, applies_to `sensitivity`).
- These numbers are listed as deviations/operationalisations in `STEP.md` and must be copied to `steps/07_robustness/STEP.md` (the robustness step was step 09 before the 2026-12-05 rework).

## Sources
- WIMID v1.0 README (`WIMID/WIMID/README.md`), Zenodo record of the WIMID dataset; Stankoski et al. (2021), *Sensors*.
- `wimid_pipeline_plan.md` §4 (this project).
- `wimid_preprocessing.ipynb`, cells 2 (constants), 6 (`qc_file`, `process_segment`), 12 (outside-meal eating) (this project).
- Pandas summaries of `wimid_preprocessed/qc_files.csv`, `qc_meal_label_agreement.csv` and `stream25/PXX.parquet` run on 2026-12-02 (short scripts, not saved).
- BIPM, *The International System of Units (SI)*, 9th ed., 2019 (standard acceleration of gravity 9.80665 m/s²).
- van Hees V.T. et al., "Autocalibration of accelerometer data for free-living physical activity assessment using local gravity and temperature: an evaluation on four continents", *J Appl Physiol* 117(7): 738–744, 2014, doi:10.1152/japplphysiol.00421.2014 (**unverified**: cited from memory).
