# Which explicit rules turn the count-quality evidence into `rq1_count_decisions.json`?

**Date:** 2026-12-02 (updated 2026-12-05) · **Step:** 05_rq1_utensil (count-quality pre-step) · **Status:** answered (rules fixed before the first run)

> **2026-12-05 move note.** Moved and renamed from the former step 04 (former RQ2, diary reliability; removed in the 2026-12-05 rework): `steps/04_rq2_diary/research/rq2-decision-rules.md` (git commit `0ff2c9b`). The output file is now `rq1_count_decisions.json` of this step (was `rq2_decisions.json`). The `rounded_counts` rule lost its second stage (agreement of rounded vs exact counts with the signal), because that analysis was dropped with the former RQ2; see [rounding-agreement.md](rounding-agreement.md). The confirmatory-estimate list of the former RQ2 no longer applies: these are decision gates only.

## Question
`rq1_count_decisions.json` carries two decisions to the RQ1 outcome models (and, through `headline_fit_rq1()`, to step 07): `missing_mechanism` ∈ {`MCAR-plausible`, `MAR-use-imputation`} and `rounded_counts` ∈ {`treat-as-exact`, `down-weight`, `interval-censor`}. The plan (§7, Stage 05) names the evidence (missingness GLMM, rounding check) but not how it maps onto these values. Rules must be fixed in advance so the decision is not chosen after seeing the outcome-model results.

## Findings
- **MCAR cannot be proven, only refuted** (Little 1988; Little & Rubin 2019). A pre-specified test of association between missingness and observed data is the usual gate. Because missingness that depends on the participant is already a departure from MCAR (Rubin 1976), the participant variance must be part of the gate (see [missingness-model.md](missingness-model.md)). Multiple imputation conditional on the observed predictors remains valid under MCAR, so erring toward imputation costs efficiency at most, whereas complete cases under MAR can be biased (Sterne et al. 2009; van Buuren 2018); hence non-convergence also defaults to imputation.
- **Rounded (heaped) data are coarsened data.** Heitjan & Rubin (1991) show that inference treating a coarsened value as a known interval is valid when coarsening is "at random"; Heitjan & Rubin (1990) treat age heaping this way. A count reported as a multiple of 5 because of rounding is known only to lie within its rounding interval ([c − 2, c + 2] for rounding to the nearest 5), so interval censoring is the principled treatment once heaping is shown.
- **Down-weighting** is only preferable when rounded counts are also noisier than the rounding interval implies (e.g. guessed totals). The former step tested this against the signal gesture count; that test is out of scope since 2026-12-05, so there is no evidence that would select down-weighting. It stays available as a sensitivity variant (`rounded = "down-weight"`, likelihood weight 0.5; [rounded-count-handling.md](rounded-count-handling.md)).
- **No heaping** → the share of multiples of 5 is consistent with chance and rounding cannot be distinguished from exact counts ending in 0/5; treating counts as exact is then appropriate.
- **α = 0.05, unadjusted**: these are pre-specified decision gates for the analysis pipeline, not reported confirmatory hypotheses; they are not part of the Holm family of step 07.

## Conclusion / decision
Implemented in `R/count_quality.R::rq1_cq_decide()`; α = `RQ1_CQ_ALPHA` = 0.05.

1. **missing_mechanism** (unchanged from the former step)
   - `MCAR-plausible` if the missingness GLMM converged (optimiser code 0 and positive-definite Hessian) **and** the joint LRT of the fixed covariates has p ≥ α **and** the boundary LRT of the participant variance has p ≥ α;
   - otherwise `MAR-use-imputation` (also when a p-value is NA or the model did not converge).
2. **rounded_counts** (2026-12-05: one-stage rule)
   - `heaping_detected` = one-sided exact binomial test of the share of multiples of 5 (Whipple-type blocks) against 0.2 has p < α ([heaping-indices.md](heaping-indices.md));
   - no heaping → `treat-as-exact`; heaping → `interval-censor` (rounding intervals as in `rq1_round_interval()`: [c − 2, c + 2] for multiples of 5, [c − 5, c + 4] for multiples of 10).
   - `down-weight` is never selected by the rule.
3. The JSON has the INTERFACES.md shape `{missing_mechanism, rounded_counts, evidence, seed}`; `evidence` records every statistic used, the rule texts and the merged `tod_block` levels.
4. The decisions are computed once, on all meals, and are not recomputed inside step-07 variants (e.g. leave-one-participant-out); `missing = "cc"|"mi"` and `rounded = ...` variants override them explicitly.

## Sources
- Rubin, D. B. (1976). Inference and missing data. *Biometrika* 63(3), 581–592. doi:10.1093/biomet/63.3.581
- Little, R. J. A. (1988). A test of missing completely at random for multivariate data with missing values. *JASA* 83(404), 1198–1202.
- Little, R. J. A., & Rubin, D. B. (2019). *Statistical Analysis with Missing Data*, 3rd ed. Wiley.
- Sterne, J. A. C., et al. (2009). Multiple imputation for missing data in epidemiological and clinical research: potential and pitfalls. *BMJ* 338, b2393. doi:10.1136/bmj.b2393
- van Buuren, S. (2018). *Flexible Imputation of Missing Data*, 2nd ed. CRC Press. https://stefvanbuuren.name/fimd/
- Heitjan, D. F., & Rubin, D. B. (1990). Inference from coarse data via multiple imputation with application to age heaping. *JASA* 85(410), 304–314. doi:10.1080/01621459.1990.10476202
- Heitjan, D. F., & Rubin, D. B. (1991). Ignorability and coarse data. *Annals of Statistics* 19(4), 2244–2253. doi:10.1214/aos/1176348396
- `wimid_pipeline_plan.md` §7, Stage 05; `steps/INTERFACES.md` (05_rq1_utensil), 2026-12-05 versions.

Note: bibliographic details are given from the agent's knowledge and were not re-checked online.
