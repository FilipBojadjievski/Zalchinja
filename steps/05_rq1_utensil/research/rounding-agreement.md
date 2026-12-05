# Is a rounded-vs-exact agreement test against the signal still needed to choose the rounded-count treatment?

**Date:** 2026-12-02 (updated 2026-12-05) · **Step:** 05_rq1_utensil (count-quality pre-step) · **Status:** answered (no; analysis dropped)

> **2026-12-05 move note.** This file was written for the former step 04 (former RQ2, diary reliability; removed in the 2026-12-05 rework), where it specified an LMM of |log(signal/diary)| for rounded vs exact counts that chose between `down-weight` and `interval-censor`. The new plan drops "agreement with signal" together with the former RQ2 (`wimid_pipeline_plan.md` scope section and §7, Stage 05). The file was moved here and trimmed to the part that still matters for the pre-step: why the analysis is gone and what that changes in the decision rule. The full original (method, sample, inverse-MSE weight) is in git commit `0ff2c9b`, `steps/04_rq2_diary/research/rounding-agreement.md`.

## Question
In the former step, if rounded counts were found to be less accurate than exact ones (judged against the signal gesture count), the decision was `down-weight`; otherwise `interval-censor`. With that analysis out of scope, how should `rounded_counts` be decided, and what happens to `down-weight`?

## Findings
- **Scope.** The 2026-12-05 plan keeps only the missingness model and the rounding check (shares of multiples of 5/10, last-digit χ²) from the former RQ2; agreement with the signal is listed as dropped (`wimid_pipeline_plan.md`, scope section).
- **What the dropped test detected.** The signal count served as a common, error-prone reference: any constant signal bias cancels in the rounded-vs-exact contrast, so only extra error of rounded counts beyond the rounding interval was detectable (Bland & Altman 1999, log-ratio agreement; Bland & Altman 2007, repeated measures). Without it, there is no evidence that rounded counts are noisier than their rounding interval.
- **Interval censoring is the default treatment of coarsened data** when coarsening is at random (Heitjan & Rubin 1991); it needs no extra-error assumption.
- **Calibration overlap** (from the former file, still relevant to RQ1's secondary analyses): `PEAK_PROM_DEG` was chosen in step 02 to minimise the median |log(gesture/diary)| on calibration participants' counted meals (plan §5.3), so any diary-vs-signal comparison is optimistic on calibration meals. RQ1's signal-based analyses therefore exclude calibration participants (plan §7).

## Conclusion / decision
- No agreement test is run. `rounded_counts` follows a one-stage rule: heaping → `interval-censor`, no heaping → `treat-as-exact` ([count-quality-decision-rules.md](count-quality-decision-rules.md)).
- `down-weight` stays available only as an explicit variant (`rounded = "down-weight"`, fixed likelihood weight 0.5 from [rounded-count-handling.md](rounded-count-handling.md)); the data-driven `down_weight_factor` of the former step is no longer computed.
- The stacked diary/signal model of the outcome analysis still reports how the signal sees the utensil effect relative to the diary, but it does not feed the count decisions.

## Sources
- Bland, J. M., & Altman, D. G. (1999). Measuring agreement in method comparison studies. *Stat Methods Med Res* 8(2), 135–160. doi:10.1177/096228029900800204
- Bland, J. M., & Altman, D. G. (2007). Agreement between methods of measurement with multiple observations per individual. *J Biopharm Stat* 17(4), 571–582. doi:10.1080/10543400701329422
- Heitjan, D. F., & Rubin, D. B. (1991). Ignorability and coarse data. *Annals of Statistics* 19(4), 2244–2253. doi:10.1214/aos/1176348396
- `wimid_pipeline_plan.md` scope section, §5 step 3 and §7 Stage 05 (2026-12-05 version).

Note: bibliographic details are given from the agent's knowledge and were not re-checked online.
