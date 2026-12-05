# How do we find the "trough" / "valley" for the sedentary threshold and the bout gap?

**Date:** 2026-12-02 · **Step:** 02_calibration · **Status:** answered (method); values pending the notebook run

## Question
Plan §5.5 sets `SEDENTARY_ACC_SD_G` at the trough of the log `acc_dyn_sd_g` histogram for non-eating windows (default 0.05 g). Plan §5.6 sets `BOUT_GAP_S` at the valley of the log inter-gesture-interval (IGI) histogram within meals, between within-bout intervals and pauses (default 30 s). `wimid_research_details.md` does not exist, so a reproducible, code-driven valley rule is needed.

## Findings
- **Log-frequency method for bouts.** For behaviour that comes in bouts, the intervals mix short within-bout and long between-bout intervals. On a log axis this mixture shows two modes. The bout criterion is placed at the dip between them (Sibly, Nott & Fletcher 1990), which improves on log-survivorship analysis (Slater & Lester 1982). This is the plan's approach for `BOUT_GAP_S`.
- **Two-state activity data.** Dynamic acceleration in non-eating time mixes sedentary (sensor noise level) and active states that differ by orders of magnitude. The log transform makes both roughly symmetric, so the trough between them is a natural threshold. This is the same idea as Otsu-type histogram thresholding. Background; not verified on WIMID beyond the stage-01 diagnostic plot.
- **Histogram vs KDE.** Raw histogram minima depend on bin width and edges. A Gaussian kernel density estimate with a fixed rule-of-thumb bandwidth (Scott's rule, the SciPy `gaussian_kde` default) gives one smooth curve whose local maxima and minima are well defined. Source: SciPy docs `scipy.stats.gaussian_kde`; Scott (1992).
- **Spurious modes.** Small wiggles in the density can be counted as modes. Requiring a minimum prominence for modes (here 5% of the maximum density, via `scipy.signal.find_peaks(prominence=...)`) suppresses them. Source: SciPy docs `find_peaks`.
- **Zero values.** `acc_dyn_sd_g` can be exactly 0, e.g. for flat stretches. Stage 01 plotted `log10(x + 1e-4)`, and we follow that offset.
- **IGI lower bound.** IGIs cannot be shorter than `PEAK_MIN_GAP_S` (2 s) because of the `distance` constraint, so the left edge of the IGI distribution is truncated.

## Conclusion / decision
Shared helper `find_valley(values_log10, kind)` in the notebook:
1. Gaussian KDE (Scott bandwidth) on log10 values, evaluated on 512 grid points spanning the 0.5–99.5th percentiles. For large inputs it uses a random subsample of ≤ 200 000 values drawn with the step seed.
2. Modes = `find_peaks(density, prominence = 0.05 · max density)`.
3. Sedentary (`kind="two_highest"`): the valley is the minimum density between the two highest modes. Bout gap (`kind="right_of_main"`): the valley is the minimum between the highest mode (within-bout) and the nearest mode to its right (pauses).
4. Plausibility ranges: sedentary threshold within [0.005, 0.3] g; bout gap within [8, 120] s, i.e. above 4× `PEAK_MIN_GAP_S`. If there is no second mode or the valley falls outside the range, the default is kept (0.05 g / 30 s) and the notebook prints why.
5. Non-eating windows for §5.5 are those with `label_frac == 0` in `windows.parquet` (calibration participants only). The IGIs for §5.6 come from gestures re-detected at the **chosen** `PEAK_PROM_DEG`, taken as consecutive gestures inside the same calibration meal (meals passing signal QC).
6. Rounding: sedentary threshold to 4 decimals (g); bout gap to the nearest 1 s.

## Sources
- Sibly, R. M., Nott, H. M. R., Fletcher, D. J. (1990). Splitting behaviour into bouts. *Animal Behaviour* 39(1), 63–69. https://doi.org/10.1016/S0003-3472(05)80726-2 (not re-verified in this session)
- Slater, P. J. B., Lester, N. P. (1982). Minimising errors in splitting behaviour into bouts. *Behaviour* 79(2–4), 153–161.
- Otsu, N. (1979). A threshold selection method from gray-level histograms. *IEEE Trans Syst Man Cybern* 9(1), 62–66.
- Scott, D. W. (1992). *Multivariate Density Estimation*. Wiley.
- SciPy 1.18 docs: `scipy.stats.gaussian_kde` (default `bw_method="scott"`), `scipy.signal.find_peaks`, https://docs.scipy.org/doc/scipy/reference/
- `wimid_pipeline_plan.md` §5.5–5.6; `wimid_preprocessing.ipynb` diagnostic cell (log10(acc_dyn_sd_g + 1e-4)).
