# Step 03: Derived analysis tables

**Plan section:** wimid_pipeline_plan.md §6
**Status:** not started (notebook written, not run)
**Inputs:**
- `wimid_preprocessed/diary_clean.parquet`, `meals_signal.parquet`, `gestures.parquet`, `windows.parquet`, `config.json` (stage 01, rerun with the frozen config)
- `config/config_frozen.json` (reads `PEAK_PROM_DEG`, `BOUT_GAP_S`, `CALIB_PARTICIPANTS`, `TZ`), with its SHA-256 checked against `steps/02_calibration/outputs/config_frozen.sha256`
- `steps/01g_gate1_data_qc/outputs/exclusions.csv`

**Outputs** (all in `outputs/`, columns as in `steps/INTERFACES.md`):
- `meals_analysis.parquet` (159 rows)
- `gesture_intervals.parquet` (1 row per in-meal gesture)
- `bouts.parquet` (1 row per bout), `bouts_phase.parquet` (1 row per meal × phase, 3 × 159 rows)
- `windows_analysis.parquet` (633 037 rows, all `windows` columns + 4 new ones)
- `rq3_bins.parquet` (1 row per meal × 30-s bin; formerly `rq6_bins.parquet`)
- `check_pure_eating_no_meal.csv` (only if check 3 finds violations)
- `run_info.json`, `session_info.txt`, `derived_tables_summary.md`

Notebook: `03_derived_tables.ipynb` (Python, kernel `python3`). Seed: 20260303 (first code cell; nothing in this step is random, the seed is set only for the reproducibility rule). Writes nothing outside `outputs/`, and nothing to `config/`.

## Goal
Add the columns that the stage 01 tables do not contain yet but the analyses need: a per-meal analysis table for RQ1 (calibration flag, `analysis_ok`, rounding flag, log duration, person-mean utensil shares and within-person deviations, `n_gestures_prom_plus`), a per-gesture table within meals for RQ3 (normalised time, meal thirds, inter-gesture intervals with censoring, bouts), bout tables per bout and per meal × phase for RQ3, a window table with utensil, contrast set and time-of-day block for RQ2, and a 30-s bin table for the RQ3 hazard model.

RQ IDs follow the 2026-12-05 renumbering: RQ1 = utensil effect (former RQ3), RQ2 = signal signature (former RQ4), RQ3 = within-meal slowing (former RQ6); see `steps/INTERFACES.md`.

## Checks / gate criteria
Plan checks (§6):
- [ ] `meals_analysis` has exactly 159 rows — result: pending (not run)
- [ ] gesture counts in `gesture_intervals` equal `meals_signal.n_gestures` meal by meal (hard stop on any mismatch) — result: pending (not run)
- [ ] every `windows_analysis` window with `eating & pure` has a `meal_id` (violations printed and saved; stop only if more than 0.1 % of pure eating windows) — result: pending (not run)

Own sanity checks:
- [ ] config hash matches `config_frozen.sha256` — result: pending (not run)
- [ ] stage 01 was run with the frozen config (every key of `wimid_preprocessed/config.json` equals `config_frozen.json`; min gesture prominence ≥ `PEAK_PROM_DEG`) — result: pending (not run)
- [ ] `diary_clean` and `meals_signal` have the same 159 `meal_id`s and agree on the shared columns — result: pending (not run)
- [ ] `gesture_intervals`: `t_norm` in [0, 1], `igi_s` ≥ 0, exactly one censored row per meal with gestures — result: pending (not run)
- [ ] interval selection vs `gestures.meal_id`: number of gestures that differ (overlapping/touching meals) — result: pending (not run)
- [ ] `bouts`: per-meal sum of `n_gestures` equals the meal's gesture count — result: pending (not run)
- [ ] `bouts_phase`: 3 rows per meal; per-meal sum of `n_gestures` equals the meal's gesture count; `time_in_bouts_share` in [0, 1]; per-meal sum of `time_in_bouts_s` equals sum of bout durations — result: pending (not run)
- [ ] `rq3_bins`: per-meal sum of `exposure_s` equals meal duration; per-meal sum of `n_gestures` equals the meal's gesture count — result: pending (not run)
- [ ] `windows_analysis` keeps all 633 037 rows; `utensil` non-missing only for eating windows with a `meal_id` — result: pending (not run)
- [ ] within-person deviations `w_*` sum to 0 within each participant — result: pending (not run)

## Decisions and deviations
- 2026-12-02: in-meal gestures are selected per meal as the participant's gestures with `meal_start_ms ≤ timestamp_ms ≤ meal_end_ms` (the rule `meals_signal.n_gestures` uses), not via `gestures.meal_id`, so that check 2 compares like with like; a gesture on the boundary of two touching meals is counted in both. Research: research/gesture-meal-assignment.md
- 2026-12-02: a bout is a maximal run of gestures whose consecutive intervals are < `BOUT_GAP_S`; single-gesture bouts are kept (duration 0). Bout time and the within-bout rate per phase are computed by clipping each within-bout interval to the phase, not by assigning whole bouts to a phase. `bout_id` index `k` starts at 1. Research: research/bout-definition.md
- 2026-12-02: phase overlaps are computed in ms relative to meal start, and `time_in_bouts_s` is capped at `phase_dur_s`, because epoch-ms rounding (~1e-9 relative) otherwise pushed `time_in_bouts_share` just above 1 in a dry test. Research: research/bout-definition.md
- 2026-12-02: the last interval of each meal runs from the last gesture to `meal_end_ms` and is flagged `censored`; meals with 0 gestures contribute no `gesture_intervals` rows but do get `bouts_phase` rows (counts 0) and `rq6_bins` (now `rq3_bins`) rows. Research: research/censoring-last-interval.md
- 2026-12-02: `rq6_bins` (now `rq3_bins`) uses 30-s bins from meal start computed in integer milliseconds; the last bin has `exposure_s` = remaining time; a gesture exactly at `meal_end_ms` goes into the last bin. Research: research/piecewise-exponential-bins.md
- 2026-12-02: onset/offset latencies are defined for every meal with ≥ 1 gesture (with one gesture both use the same gesture) and NA only with 0 gestures. Interpretation of INTERFACES.md, which does not say. *(Superseded 2026-12-05: the latency columns were removed, see below.)*
- 2026-12-02: person means `p_*` are taken over all of a participant's diary meals (159), not only `analysis_ok` ones; `w_* = uses_* − p_*`. Research: research/within-person-centering.md
- 2026-12-02: `excluded_signal` maps gate-1 exclusions to meals by unit type: participant → all their meals; meal → that meal; file → meals with any window or gesture from a segment of that file (segment id `PXX|<file stem>|k`); window-level exclusions are not mapped to meals (printed only).
- 2026-12-02: `windows_analysis.tod_block` uses the stage 01 cut points `[0, 5, 10.5, 15, 18, 24)` h on `hour + minute/60` of `t_start_ms` in `TZ`, with the same ordered categories as `diary_clean.tod_block` (`night, morning, midday, afternoon, evening`; INTERFACES.md lists them in a different order, the stored category order follows stage 01).
- 2026-12-02: `low_agreement` and `analysis_ok` treat a missing `label_agreement`/`coverage` as failing (`analysis_ok = False`, `low_agreement = True`).
- 2026-12-02: the notebook stops if `wimid_preprocessed/config.json` differs from `config_frozen.json` (stage 01 not yet rerun with frozen values, plan §5.7). Set `ALLOW_STALE_STAGE01 = True` only for a dry run; that run must be logged as a deviation.
- 2026-12-05: scope narrowed to RQ1–RQ3 and RQs renumbered (plan scope section and §6, `steps/INTERFACES.md`). `meals_analysis` no longer has `onset_latency_s` and `offset_latency_s` (former RQ2 only) nor `gesture_rate_peak_pm` and `gesture_rate_spec_pm` (former RQ5 only); `rate_per_min` is not carried either. The notebook no longer computes the latencies. Research: research/censoring-last-interval.md (update 2026-12-05)
- 2026-12-05: `diary_clean` and `meals_signal` are read with explicit column lists (`DIARY_COLS`, `MSIG_COLS` = the INTERFACES.md stage-01 columns), and `meals_analysis` columns are `DIARY_COLS + coverage, label_agreement, n_gestures + new columns`. The current `wimid_preprocessed/` parquets (written before the rework) still contain the dropped columns (`start_minute`, `start_on_00_30`, `rate_per_min`, `rz_*`, `out_*`, `gesture_rate_*_pm`; checked 2026-12-05), and with the explicit selection they never reach the outputs. Check S5 (shared columns agree) now compares only the explicitly read shared columns.
- 2026-12-05: `rq6_bins.parquet` renamed `rq3_bins.parquet` (and `RQ6_BIN_S`/`RQ6_COLS`/`build_rq6_bins` → `RQ3_*`/`build_rq3_bins` in the notebook); content unchanged. "Used by" is now RQ1 (`meals_analysis`), RQ2 (`windows_analysis`) and RQ3 (gesture, bout and bin tables). Research: research/piecewise-exponential-bins.md (update 2026-12-05)
- 2026-12-05: references to the robustness step changed from `steps/09_robustness/` to `steps/07_robustness/` (folder renamed by the rework); research notes updated with dated notes on the new IDs (bout-definition, censoring-last-interval, piecewise-exponential-bins, within-person-centering).

## Research
- [gesture-meal-assignment](research/gesture-meal-assignment.md) — select gestures by `[meal_start, meal_end]` interval, as `meals_signal` does.
- [bout-definition](research/bout-definition.md) — gap-criterion bouts with `BOUT_GAP_S`; per-phase bout time and within-bout rate by clipping intervals.
- [censoring-last-interval](research/censoring-last-interval.md) — last gesture-to-meal-end interval is right-censored, kept with `censored = True`; latency columns dropped 2026-12-05.
- [piecewise-exponential-bins](research/piecewise-exponential-bins.md) — 30-s bins with exposure offset; short last bin keeps its true exposure (`rq3_bins`, formerly `rq6_bins`).
- [within-person-centering](research/within-person-centering.md) — person-mean centering of utensil indicators for the RQ1 within–between model.
