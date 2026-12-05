# How do we check the axis convention (pitch sign, roll gyroscope axis)?

**Date:** 2026-12-02 · **Step:** 02_calibration · **Status:** answered (method); result pending the notebook run

## Question
Stage 01 assumes (a) `pitch = degrees(arctan2(-gx, sqrt(gy² + gz²)))` on the 1 Hz low-passed accelerometer rises when the hand moves to the mouth, so intake gestures are pitch **maxima**, and (b) `ROLL_GYRO_AXIS = "Gyro_x"` is the axis along the forearm, so its angular velocity is wrist roll. Plan §5.2 asks us to confirm both on the calibration meals and fix them if they are wrong.

## Findings
- The WIMID README states only that the IMU is a smartwatch on the dominant hand, with axes `Acc_x/y/z` and `Gyro_x/y/z` in g and deg/s. It does not document the axis orientation relative to the forearm. Source: WIMID README v1.0.
- On common smartwatch platforms (e.g. Android sensor coordinate system) the x axis runs along the short edge of the screen. For a watch worn on the wrist, that is roughly along the forearm. **Unverified for the specific watch used in WIMID**: the device model and the axis mapping are not stated in the README. Source: Android developer docs, "Sensor coordinate system".
- Hand-to-mouth gestures in free-living eating are mostly forearm elevation (pitch) combined with wrist roll (pronation/supination). Dong et al. (2012/2014) used the roll angular velocity about the forearm axis for bite counting. Source: Dong, Hoover, Scisco & Muth, "A new method for measuring meal intake in humans via automated wrist motion tracking", *Appl Psychophysiol Biofeedback* 37:205–215 (2012). Exact threshold details are not re-checked here.
- The stage-01 roll angle `arctan2(gy, gz)` (gravity components) is a rotation about the accelerometer x axis. This is consistent with `Gyro_x` being the roll axis, provided the accelerometer and gyroscope share a frame (assumed, not documented).

## Conclusion / decision
Checks implemented in `02_calibration.ipynb` §2:
1. **Roll axis:** gyro low-passed at the stage-01 `GYRO_LP_HZ` with the stage-01 FIR (`firwin(NUMTAPS)`, zero-phase). Per-axis RMS (deg/s) during eating samples (`Label == 1` inside calibration meals) and during non-eating peri-meal samples. The recommended axis is the one with the largest eating RMS. Output: `outputs/gyro_axis_energy.csv`, `fig_gyro_axis_energy.png`.
2. **Pitch sign:** peaks are detected on `+pitch` and on `-pitch` with the stage-01 settings, and each is compared with the diary counts on counted calibration meals (median |log ratio|). The orientation whose count is closer to the diary count is recommended. Plots of pitch with detected peaks plus all three gyro axes are drawn for one example meal per calibration participant (`fig_axis_convention_*.png`).
3. Both are **recommendations**: the frozen values stay at the stage-01 defaults (`Gyro_x`, sign +1) unless `ROLL_GYRO_AXIS_OVERRIDE` / `PITCH_SIGN_OVERRIDE` are set at the top of the notebook after a human has looked at the plots. The reason is that axis mapping is a physical fact best confirmed visually, and an automatic switch driven by a few meals could be spurious.

## Sources
- WIMID README v1.0 (this project, `README.md`); WIMID Zenodo record (cite per licence; DOI not given in the README).
- Stankoski, S., Jordan, M., Gjoreski, H., Luštrek, M. (2021). Smartwatch-Based Eating Detection: Data Selection for Machine Learning from Imbalanced Data with Imperfect Labels. *Sensors*, 21(5), 1902. https://doi.org/10.3390/s21051902 (volume/article number not re-verified in this session)
- Dong, Y., Hoover, A., Scisco, J., Muth, E. (2012). *Applied Psychophysiology and Biofeedback*, 37(3), 205–215. https://doi.org/10.1007/s10484-012-9194-1 (not re-verified in this session)
- Android Developers, "Sensors overview – sensor coordinate system", https://developer.android.com/guide/topics/sensors/sensors_overview (not verified to apply to the WIMID device)
