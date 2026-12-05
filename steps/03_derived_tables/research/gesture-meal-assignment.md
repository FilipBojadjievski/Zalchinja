# Which gestures belong to a meal?

**Date:** 2026-12-02 · **Step:** 03_derived_tables · **Status:** answered

## Question
`gesture_intervals.parquet` needs the set of gestures inside each meal. Stage 01 offers two candidate rules: the `meal_id` column of `gestures.parquet`, and the selection used to compute `meals_signal.n_gestures`. Plan §6 requires the per-meal gesture counts in `gesture_intervals` to equal `meals_signal.n_gestures`, so the rule must be chosen to make that check meaningful.

## Findings
- `meals_signal.n_gestures` is computed in `wimid_preprocessing.ipynb` (function `meal_signal`) as the number of the participant's gestures with `meal_start_ms <= timestamp_ms <= meal_end_ms` (both ends inclusive). Source: notebook code cell 10.
- `gestures.meal_id` comes from `assign_meal()` (code cell 6): for each timestamp it takes the meal with the latest `meal_start_ms <= t` (`np.searchsorted(..., side="right") - 1`) and keeps it if `t <= meal_end_ms`. With overlapping meals a gesture gets only the later meal; with two meals that touch (`end_i == start_{i+1}`) a gesture exactly on the boundary goes to the later meal only, while the interval rule counts it in both. Source: same notebook; `numpy.searchsorted` docs.
- On the current stage 01 outputs (default config, inspected 2026-12-02): `diary_clean.flag_overlap_prev` is False for all 159 meals, and counting gestures by `gestures.meal_id` reproduces `meals_signal.n_gestures` for all 159 meals. So the two rules give the same result now, but they can diverge after a rerun or in boundary cases.
- `gestures.timestamp_ms` is float64 (841 of 111 811 values are non-integer ms); meal bounds are int64 ms. Comparisons in float64 are exact at these magnitudes (< 2^53).

## Conclusion / decision
Select in-meal gestures per meal with the interval rule `[meal_start_ms, meal_end_ms]` (inclusive), implemented with `np.searchsorted(ts, start, "left")` and `np.searchsorted(ts, end, "right")` on the participant's sorted gesture timestamps. This is the same rule as `meals_signal`, so check 2 tests the derivation code and not a difference between rules. A gesture on a shared boundary of two touching meals appears in both meals' rows. The notebook also reports how many selected gestures carry a different `gestures.meal_id` (expected 0 when no meals touch or overlap).

## Sources
- `wimid_preprocessing.ipynb` (project root), code cells 6 (`assign_meal`) and 10 (`meal_signal`), read 2026-12-02.
- NumPy documentation, `numpy.searchsorted`, https://numpy.org/doc/stable/reference/generated/numpy.searchsorted.html
- Stage 01 outputs in `wimid_preprocessed/` (inspected with pandas, 2026-12-02).
