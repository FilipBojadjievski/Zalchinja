# How to handle overlapping, autocorrelated windows (15 s windows, 3 s step)?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged.

## Question
Stage 01 computes features on 15-s windows every 3 s (`WIN_S, STEP_S = 15, 3` in `wimid_preprocessing.ipynb`). Consecutive `t_start_ms` within a segment differ by 3000 ms in 632 910 of 633 037 rows (inspected 2026-12-02). Adjacent windows share 80 % of their samples. How should this enter the effect sizes, the mixed models and the classifier?

## Findings
- Overlapping windows are not independent observations. Neighbouring windows share data, so window-level tests overstate the effective sample size, and window-level CV leaks information if windows of the same recording land in both train and test folds. Dehghani et al. (2019) show that overlapping windows inflate subject-dependent CV accuracy in inertial activity recognition, but not subject-independent CV.
- Splitting by subject (leave-one-subject-out) approximates use on a new person; record-wise splitting overestimates accuracy (Saeb et al. 2017).
- A grid with step = window length gives non-overlapping windows. With WIN_S / STEP_S = 5 this means keeping every 5th window in each segment. Consecutive non-overlapping windows are still autocorrelated (behaviour persists), so participant-level inference is still needed.

## Conclusion / decision
- **Effect sizes:** computed from participant means and within-participant A; inference is over participants only (cluster-bootstrap.md). Overlap affects the precision of each participant's mean, not its bias, so all windows are used for the participant summaries.
- **Thinning:** a `thin` flag marks windows with k mod 5 = 0, where k = round((t_start_ms − first t_start_ms of the segment) / (STEP_S · 1000)), computed per `segment`; the 5 is ceil(WIN_S / STEP_S) from `config_frozen.json`. Thinned windows are used to fit the LMMs, the PCA and the classifier.
- **Classifier evaluation:** LOSO in the outer loop and GroupKFold by participant in the inner loop, so no participant is ever on both sides. Held-out metrics use all windows of the held-out participant (point estimates are not biased by overlap); their uncertainty is taken over participants.
- **LMMs:** fitted on thinned windows, at most 1000 per class per participant. The random slope absorbs between-person heterogeneity, but residual within-person autocorrelation is not modelled, so LMM p-values are descriptive. The confirmatory p-values come from participant-level tests.

## Sources
- Saeb S, Lonini L, Jayaraman A, Mohr DC, Kording KP. The need to approximate the use-case in clinical machine learning. *GigaScience* 2017;6(5):1–9. doi:10.1093/gigascience/gix019
- Dehghani A, Sarbishei O, Glatard T, Shihab E. A quantitative comparison of overlapping and non-overlapping sliding windows for human activity recognition using inertial sensors. *Sensors* 2019;19(22):5026. doi:10.3390/s19225026
- `wimid_preprocessing.ipynb` and `wimid_preprocessed/windows.parquet` (inspected 2026-12-02).
- Note: citations are from memory; the DOIs were not re-checked online in this session (unverified).
