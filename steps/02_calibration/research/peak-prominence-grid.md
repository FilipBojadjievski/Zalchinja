# How is the pitch-peak prominence (`PEAK_PROM_DEG`) calibrated?

**Date:** 2026-12-02 · **Step:** 02_calibration · **Status:** answered (method); value pending the notebook run

## Question
Stage 01 detects intake gestures as pitch peaks with `scipy.signal.find_peaks(pitch, prominence=PEAK_PROM_DEG, distance=int(PEAK_MIN_GAP_S * FS_LOW))` on each continuous segment of the 25 Hz stream. The default of 10° is marked `CHECK`. Plan §5.3: grid 5–20° in 2.5° steps, and pick the value that minimises the median absolute log ratio of gesture count to diary count on counted calibration meals (not correlation).

## Findings
- `find_peaks` evaluates its conditions in a fixed order: height, threshold, **distance**, then **prominence**, width. The distance filter keeps the highest peaks first. Prominence is computed for each remaining peak against the **whole input signal**, not just a window around the meal. Source: SciPy docs, `scipy.signal.find_peaks` and `peak_prominences` (SciPy 1.18).
- Consequence: to reproduce stage 01 exactly, peaks must be detected on the **whole segment** (all rows of `stream25/PXX.parquet` with the same `segment`, in stored order), not on the meal crop. Only afterwards are peaks counted inside `[meal_start_ms, meal_end_ms]` (both ends inclusive, as in stage-01 `meal_signal`). `stream25` stores exactly the decimated `pitch_deg` (float32) that stage 01 passed to `find_peaks`, so the re-detection is bit-identical. The notebook asserts that the counts at the stage-01 prominence equal `meals_signal.n_gestures`.
- Why a log ratio rather than correlation: the count of gestures and diary count both scale with meal duration. A correlation across meals is therefore dominated by duration and can be high even when the detector over- or under-counts by a constant factor. The plan states the same reason. |log(g/c)| is symmetric for over- and under-counting (×2 and ×0.5 give the same loss), and the median is robust to the occasional meal with a gross miscount.
- Zero counts: at high prominence a meal could have g = 0, which makes log undefined. Adding 0.5 to both counts is a standard continuity correction for log ratios of counts (Haldane–Anscombe style). At typical counts (median diary count ≈ 25–35) its effect is negligible.

## Conclusion / decision
- Grid: `np.arange(5, 20 + 1e-9, 2.5)` = 5, 7.5, 10, 12.5, 15, 17.5, 20.
- For each value: re-detect on every segment of each calibration participant, count gestures per counted calibration meal. Meals must pass the signal QC: coverage ≥ 0.8, label agreement ≥ 0.95, and no Gate-1 meal exclusion with `applies_to` in {all, signal}.
- Loss = median over meals of |log((g + 0.5)/(c + 0.5))|. Ties (within 1e-9) are broken toward the stage-01 default (10°).
- Also reported: median signed log ratio (bias), the number of meals, and the per-participant loss (`outputs/prominence_grid.csv`, `prominence_grid_per_meal.csv`, `fig_prominence_grid.png`).
- Step 09 uses ±2.5° around the frozen value as a sensitivity variant (plan §8).

## Sources
- SciPy 1.18 documentation, `scipy.signal.find_peaks`, https://docs.scipy.org/doc/scipy/reference/generated/scipy.signal.find_peaks.html ("The order of the conditions…" note); `scipy.signal.peak_prominences`, https://docs.scipy.org/doc/scipy/reference/generated/scipy.signal.peak_prominences.html
- `wimid_preprocessing.ipynb` (this project), functions `detect_gestures` and `meal_signal`.
- `wimid_pipeline_plan.md` §5.3.
- Continuity correction: Anscombe, F. J. (1956). On estimating binomial response relations. *Biometrika* 43, 461–464 (cited for the +0.5 convention; applicability to this ratio is our choice).
