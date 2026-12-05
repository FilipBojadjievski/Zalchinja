# Are rounded diary counts less accurate than exact ones, judged against the signal?

**Date:** 2026-12-02 · **Step:** 04_rq2_diary · **Status:** answered

## Question
If participants rounded counts to multiples of 5, those counts may be cruder estimates (a guess rounded off) rather than exact tallies that happen to end in 0/5. The plan asks for "rounded vs non-rounded agreement with the signal" to decide how RQ3/RQ5 treat rounded counts. The comparison metric, model and sample must be chosen.

## Findings
- **No gold standard.** The signal gesture count (`n_gestures`) is itself an error-prone measure; it is used as a common reference against which the two groups of diary counts are compared. Any constant bias of the signal cancels in the rounded-vs-exact contrast; only error that differs between groups is detected.
- **Log ratio as the agreement metric.** For positive counts whose error scales with magnitude, Bland & Altman recommend analysing differences on the log scale, where the difference is a ratio (Bland & Altman 1999, §"log transformation"). |log(signal/diary)| is a scale-free absolute error; its mean is comparable across meals of different length. Its signed version measures bias.
- **Clustering.** Several meals per participant: repeated-measures agreement requires accounting for the participant (Bland & Altman 2007). A Gaussian LMM with a participant random intercept estimates the rounded-minus-exact difference within the pooled sample while respecting clustering.
- **Calibration overlap.** `PEAK_PROM_DEG` was chosen in step 02 to minimise the median absolute log ratio on the calibration participants' counted meals (plan §5.3). That makes the log ratio of calibration meals optimistically small, but it affects rounded and exact counts of those participants alike; the contrast is therefore kept on all `analysis_ok` meals (larger n) and the non-calibration subset is reported as a sensitivity row.
- **Inverse-MSE weighting.** If rounded counts carry extra error, a weight proportional to 1/error variance is the standard efficient weighting (weighted least squares; e.g. Carroll et al. 2006 on measurement error). The ratio MSE_exact / MSE_rounded of the log ratio (capped at 1) gives a simple relative weight for rounded counts.

## Conclusion / decision
- Sample: counted, `analysis_ok` meals with ≥ 1 detected gesture and a defined `rounded_count`; meals with 0 gestures are excluded because the log ratio is undefined (reported in the n).
- Models (glmmTMB, Gaussian, ML): `abs_log_ratio ~ rounded + (1 | participant)` (headline `agree_rounded_abslog_diff`, Wald CI/p) and `log_ratio ~ rounded + (1 | participant)` (bias).
- Sensitivity: the same on non-calibration participants (`agree_rounded_abslog_diff_noncalib`).
- `down_weight_factor` = min(1, MSE_exact / MSE_rounded) is written to `rq2_decisions.json` for use when the decision is `down-weight`.
- With `prominence = "plus2.5"` (step 09) the signal count is `n_gestures_prom_plus`.

## Sources
- Bland, J. M., & Altman, D. G. (1999). Measuring agreement in method comparison studies. *Stat Methods Med Res* 8(2), 135–160. doi:10.1177/096228029900800204
- Bland, J. M., & Altman, D. G. (2007). Agreement between methods of measurement with multiple observations per individual. *J Biopharm Stat* 17(4), 571–582. doi:10.1080/10543400701329422
- Carroll, R. J., Ruppert, D., Stefanski, L. A., & Crainiceanu, C. M. (2006). *Measurement Error in Nonlinear Models*, 2nd ed. Chapman & Hall/CRC.
- Brooks, M. E., et al. (2017). glmmTMB. *The R Journal* 9(2), 378–400. doi:10.32614/RJ-2017-066
- `wimid_pipeline_plan.md` §5 step 3 (prominence calibration on diary counts).

Note: bibliographic details are given from the agent's knowledge and were not re-checked online in this session.
