# When does a failed Gate 1 check stop the pipeline, and which analyses does each exclusion apply to?

**Date:** 2026-12-02 · **Step:** 01g_gate1_data_qc · **Status:** answered

## Question
Plan §4 says Gate 1 "must pass before any analysis", but its "If it fails" column mixes two kinds of action: some stop the pipeline (1.1 "Stop", 1.2 "Investigate the offset before anything else", 1.9 "Add them to TYPE_MAP and rerun stage 01"), others are handled by flagging or excluding units (1.3 "drop the file", 1.6 "Flag the meal", 1.7 "Exclude from signal analyses", 1.8 "Fix or exclude, and record it"). A single PASS/FAIL would either block the pipeline on failures that the plan itself resolves by exclusion, or hide real failures. The notebook must also not stop on a failed check. `steps/INTERFACES.md` fixes the `exclusions.csv` format (`applies_to` ∈ all / signal / diary / sensitivity) but not which value each check uses.

## Findings
- Plan §4 table, column "If it fails" (quoted above), and §5 step 7 ("rerun the Gate 1 checks" after the freeze).
- `steps/INTERFACES.md`: `applies_to = signal` = exclude from signal analyses only (example: coverage < 0.8); `sensitivity` = kept in the primary analysis, dropped in the "exclude low-agreement meals" variant. Step 03 sets `excluded_signal` from rows with applies_to in {all, signal}.
- Plan §8 item 2 lists "exclude low-agreement meals" as a sensitivity variant, which matches 1.6 → `sensitivity`.
- Plan §4 row 1.7: "Exclude from signal analyses (keep for diary-only RQ2)" → `signal`.
- Update 2026-12-05 (scope rework): the quote above is the plan text before the rework, where "RQ2" meant the former RQ2 (diary reliability, now out of scope). The plan now reads "Exclude from signal analyses (RQ1 secondary, RQ2 window labels, RQ3); keep for the diary-based RQ1 primary analysis", and `steps/INTERFACES.md` defines `signal` the same way. The `applies_to` value is unchanged.

## Conclusion / decision
1. `gate1_checks.csv` keeps the plan's criterion literally in `passed` (strict).
2. Each check also has an internal *blocking* flag: a failure is **blocking** when the plan's action cannot be completed inside the gate (stop, investigate the clock, rescale units, or rerun stage 01), and **non-blocking** when the action is completed in the gate by writing an exclusion row or by confirming the units.
3. The report shows `Overall: PASS|FAIL` (strict, any failed check → FAIL) and `Gate decision: PROCEED|STOP` (STOP if any blocking failure). A check that raises an error is recorded as failed and blocking.
4. Per check:

| Check | Failure blocking? | Exclusion written | applies_to |
|---|---|---|---|
| 1.1 totals | yes | — | — |
| 1.2 meal without IMU overlap / timestamps not epoch ms | yes | meal | signal |
| 1.3 irregular sampling | no | file | all |
| 1.4 gravity outside 0.95–1.05 g | only if units are not g (median outside 0.5–2 g) | — (files listed in `gate1_file_checks.csv`) | — |
| 1.5 gyro p99 outside 10–500 deg/s | yes (rad/s or broken file; rescale/rerun stage 01) | — | — |
| 1.6 meal with label agreement < 0.95 or missing | no | meal | sensitivity |
| 1.6 participant with eating outside meals above threshold | no | participant | sensitivity |
| 1.7 coverage < 0.8 or missing | no | meal | signal |
| 1.8 non-positive duration / overlap with previous meal | no | meal | all |
| 1.8 unparseable count | no | meal | diary |
| 1.8 duplicated meal_id | yes | — | — |
| 1.9 unknown token or re-derived flags ≠ diary_clean | yes (rerun stage 01) | — | — |

1.3 file exclusions can be applied downstream because stage 01 `segment` ids are `PID|<file stem>|k`.
1.8 overlap: the later meal (the one carrying `flag_overlap_prev`) is excluded, as it cannot be assigned unambiguously.

**Note 2026-12-05:** after the scope rework (RQ1 = utensil effect, RQ2 = signal signature, RQ3 = within-meal slowing) the table above still holds. `signal` exclusions drop a meal from RQ1 secondary, RQ2 and RQ3 and keep it in the diary-based RQ1 primary analysis; `diary` exclusions (unparseable count) affect the RQ1 primary analysis and its count-quality pre-step. No check used the columns dropped from stage 01 (`start_minute`, `start_on_00_30`, `rz_*`, `out_*`, `rate_per_min`, `gesture_rate_*`).

## Sources
- `wimid_pipeline_plan.md` §4, §5, §8 (this project; re-read after the 2026-12-05 rework).
- `steps/INTERFACES.md`, sections "01g_gate1_data_qc" and "03_derived_tables" (this project).
- `wimid_preprocessed/stream25/P11.parquet`, `segment` value `P11|P11_session01|0` (pandas check, 2026-12-02).
