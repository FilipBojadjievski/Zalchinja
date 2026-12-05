# Which gyroscope low-pass cutoff (`GYRO_LP_HZ`), and what counts as "materially different"?

**Date:** 2026-12-02 · **Step:** 02_calibration · **Status:** answered (method); result pending the notebook run

## Question
Stage 01 low-passes the gyroscope at 5 Hz (`GYRO_LP_HZ`, marked `CHECK`). Stankoski et al. (2021) low-pass the gyroscope but give no cutoff (stage-01 code comment). Plan §5.4: compare 3, 5 and 8 Hz on the roll features and keep 5 Hz unless the results differ materially. "Materially" must be defined before looking at the results.

## Findings
- The gyroscope cutoff affects only the gyro-derived window features in stage 01: `roll_amount_deg` (integrated |roll velocity|), `roll_active_frac` (share of samples with |roll velocity| > `ROLL_ACTIVE_DPS`), and also `gyro_rms_dps` and `still_frac` (gyro magnitude). Pitch, gestures and the accelerometer features do not depend on it. Source: `wimid_preprocessing.ipynb`, `process_segment` / `_window_chunk`.
- Intake gestures are slow movements (a few seconds per cycle, < 1 Hz fundamental). Most wrist-motion energy in daily activities lies below roughly 5 Hz, so a 3–8 Hz cutoff mainly changes how much tremor and impact noise is kept. That noise raises `roll_amount_deg` and the share above a fixed 10 deg/s threshold in **all** windows. Background only, not verified on WIMID; the notebook measures it.
- A cutoff matters for the analysis only if it changes how well the roll features separate eating from non-eating windows (the former RQ4 contrast, RQ2 since the 2026-12-05 renumbering). A level shift that applies to all windows does not matter. AUC (equivalently the Vargha–Delaney A, the probability that a random eating window has a higher value than a random non-eating window) is scale-free and invariant to monotone transformations, so it captures exactly this. Source: Vargha & Delaney (2000).
- Conventional effect-size thresholds for A: 0.56 small, 0.64 medium, 0.71 large (Vargha & Delaney 2000). A difference of 0.05 in A is about the gap between "negligible" and "small". It is a pre-set, deliberately moderate bar.

## Conclusion / decision
- Data: raw gyro of the calibration participants, cropped to each calibration meal ± 10 min. The data are cleaned and split into segments exactly as in stage-01 `load_imu` / `split_segments`, and filtered with the stage-01 `firwin(NUMTAPS, f, fs=FS)` zero-phase FIR at f ∈ {3, 5, 8} Hz. Windows of 15 s with a 3 s step are cut as in stage-01 `_window_chunk`.
- Features: `roll_amount_deg` and `roll_active_frac` (decision features). `gyro_rms_dps` is reported only.
- Contrast: pure eating windows (`label_frac == 1`) vs pure non-eating windows (`label_frac == 0`) in the same crops. These non-eating windows are peri-meal (±10 min), a harder contrast than full-day non-eating. That is acceptable, because the comparison is between cutoffs, not an absolute performance figure.
- Discrimination D = max(AUC, 1 − AUC), pooled over the calibration participants. The per-participant AUCs are reported too.
- **Material difference:** an alternative cutoff is adopted only if it raises the mean D of the two roll features by **≥ 0.05** over 5 Hz. If both alternatives qualify, the larger gain wins. Otherwise 5 Hz is kept. Also reported: the Spearman correlation of window values between each cutoff and 5 Hz, and the median relative change in eating windows.

## Sources
- Stankoski, S., Jordan, M., Gjoreski, H., Luštrek, M. (2021). Smartwatch-Based Eating Detection: Data Selection for Machine Learning from Imbalanced Data with Imperfect Labels. *Sensors* 21(5), 1902. https://doi.org/10.3390/s21051902 (no gyroscope cutoff stated, per the stage-01 notes; not re-verified in this session)
- Vargha, A., Delaney, H. D. (2000). A critique and improvement of the CL common language effect size statistics of McGraw and Wong. *J Educ Behav Stat* 25(2), 101–132. https://doi.org/10.3102/10769986025002101
- SciPy 1.18 docs, `scipy.signal.firwin`, `scipy.stats.mannwhitneyu` (U/(n1·n2) = AUC), https://docs.scipy.org/doc/scipy/reference/
- `wimid_preprocessing.ipynb` (this project).
