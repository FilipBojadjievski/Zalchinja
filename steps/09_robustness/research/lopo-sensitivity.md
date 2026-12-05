# How to run leave-one-participant-out and the sensitivity grid

**Date:** 2026-12-02 · **Step:** 09_robustness · **Status:** answered

## Question
Plan §8.1–8.2: refit every headline model 11 times leaving one participant out, plot the range of each estimate, and tabulate the headline estimates under a fixed set of analysis variants. With only 11 participants, one person can drive a pooled estimate. We need to decide how to refit, what to report, and how to keep the runs reproducible and fast.

## Findings
- **Influence of clusters.** In clustered data the unit of influence is the cluster, not the observation. Deleting one cluster at a time and refitting is the standard case-deletion diagnostic for mixed models, the cluster-level analogue of DFBETAS and Cook's distance (Van der Meer, te Grotenhuis & Pelzer 2010; Nieuwenhuis, te Grotenhuis & Pelzer 2012). With 11 participants each carries on average about 9 % of the meals, so LOPO is cheap and informative.
- **What to report.** Case-deletion results are shown as the re-estimated parameters next to the full-data estimate, and summarised by whether conclusions change, e.g. a sign change or loss of significance (Nieuwenhuis et al. 2012). The CIs of the LOPO fits are not a CI for the full-data estimate; the range is a descriptive robustness statement.
- **Sensitivity analyses.** A sensitivity analysis repeats the primary analysis under alternative, pre-specified assumptions (missing-data handling, outlier rules, inclusion criteria) and reports whether the conclusions hold (Thabane et al. 2013).
- **Missing data.** Complete cases vs multiple imputation is the standard pair for checking the MCAR vs MAR assumption (Sterne et al. 2009). Step 04's `rq2_decisions.json` chooses which is primary.
- **Implementation (R).** On Windows, `parallel::mclapply` cannot fork; a PSOCK cluster (`parallel::makeCluster`) is needed, and each worker must load code and data itself (R 4.5.0, package `parallel` documentation and vignette). Seeding each task with a fixed seed derived from its index makes results independent of scheduling and of sequential vs parallel execution.

## Conclusion / decision
- Refits go through each R step's `headline_fit_<rqN>(data, variant)` (contract in `steps/INTERFACES.md`), so every variant uses exactly the code of the primary analysis. RQ4 (Python) is read from `steps/05_rq4_signal/outputs/rq4_sensitivity.csv`.
- LOPO: `variant = list(exclude_participant = p)` for every participant found in the step's inputs (expected P01–P11). Calibration participants are still dropped in turn; for RQ5/RQ6 that refit equals the primary one, which is visible in the plot.
- Reported per estimate: primary estimate, LOPO min and max, the participant giving each, number of failed refits, and two flags: `crosses_null` (some LOPO estimate lies on the other side of the null: 1 for ratio scales, 0 for differences, 0.5 for AUC) and `ci_covers_null_any` (some LOPO CI includes the null).
- Grid variants: primary; `exclude_rq2_outliers = TRUE`; `missing = "cc"`; `missing = "mi"`; pure windows only (RQ4 file); `prominence = "plus2.5"`; prominence −2.5° reported as "requires stage-01 rerun"; `exclude_low_agreement = TRUE`. RQ4's `all_windows` variant is added as an extra column because the file provides it.
- Each refit is wrapped in `tryCatch`; errors and warnings go to `refit_failures.csv`. Task i uses `set.seed(SEED + i)`.

## Sources
- Nieuwenhuis R, te Grotenhuis M, Pelzer B. influence.ME: tools for detecting influential data in mixed effects models. *The R Journal*. 2012;4(2):38–47. https://doi.org/10.32614/RJ-2012-011
- Van der Meer T, te Grotenhuis M, Pelzer B. Influential cases in multilevel modeling: a methodological comment. *American Sociological Review*. 2010;75(1):173–178. https://doi.org/10.1177/0003122409359166
- Thabane L, Mbuagbaw L, Zhang S, et al. A tutorial on sensitivity analyses in clinical trials: the what, why, when and how. *BMC Medical Research Methodology*. 2013;13:92. https://doi.org/10.1186/1471-2288-13-92
- Sterne JAC, White IR, Carlin JB, et al. Multiple imputation for missing data in epidemiological and clinical research: potential and pitfalls. *BMJ*. 2009;338:b2393. https://doi.org/10.1136/bmj.b2393
- R Core Team. Package `parallel` documentation and vignette, R 4.5.0.
