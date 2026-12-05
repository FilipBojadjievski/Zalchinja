# Which explicit rules turn the RQ2 evidence into `rq2_decisions.json`?

**Date:** 2026-12-02 · **Step:** 04_rq2_diary · **Status:** answered (rules fixed before the first run)

## Question
`rq2_decisions.json` carries two decisions to steps 06 (RQ3) and 07 (RQ5): `missing_mechanism` ∈ {`MCAR-plausible`, `MAR-use-imputation`} and `rounded_counts` ∈ {`treat-as-exact`, `down-weight`, `interval-censor`}. The plan does not define how the evidence maps onto these values, and `wimid_research_details.md` (meant to list the confirmatory tests) does not exist. Rules must be fixed in advance so the decision is not chosen after seeing downstream results.

## Findings
- **MCAR cannot be proven, only refuted** (Little 1988; Little & Rubin 2019). A pre-specified test of association between missingness and observed data is the usual gate. Because missingness that depends on the participant is already a departure from MCAR (Rubin 1976), the participant variance must be part of the gate (see [missingness-model.md](missingness-model.md)). Multiple imputation conditional on the observed predictors remains valid under MCAR, so erring toward imputation costs efficiency at most, whereas complete cases under MAR can be biased (Sterne et al. 2009; van Buuren 2018) — hence non-convergence also defaults to imputation.
- **Rounded (heaped) data are coarsened data.** Heitjan & Rubin (1991) show that inference treating a coarsened value as a known interval is valid when coarsening is "at random"; Heitjan & Rubin (1990) treat age heaping this way. A count reported as a multiple of 5 because of rounding is known only to lie within ±2 of the report (rounding to the nearest 5), so interval censoring at [c − 2, c + 2] is the principled treatment once heaping is shown.
- **If rounded counts are also noisier** than the rounding interval alone implies (e.g. guessed totals), interval-censoring at ±2 understates their error; down-weighting by relative precision (inverse-MSE weights, see [rounding-agreement.md](rounding-agreement.md)) is the simpler robust treatment.
- **No heaping** → the share of multiples of 5 is consistent with chance and rounding cannot be distinguished from exact counts ending in 0/5; treating counts as exact is then appropriate.
- **α = 0.05, unadjusted**: these are pre-specified decision gates for the analysis pipeline, not reported confirmatory hypotheses; they are not part of the Holm family of step 09.

## Conclusion / decision
Implemented in `R/headline.R::rq2_decide()`; α = `RQ2_ALPHA` = 0.05.

1. **missing_mechanism**
   - `MCAR-plausible` if the missingness GLMM converged (optimiser code 0 and positive-definite Hessian) **and** the joint LRT of the fixed covariates has p ≥ α **and** the boundary LRT of the participant variance has p ≥ α;
   - otherwise `MAR-use-imputation` (also when a p-value is NA or the model did not converge).
2. **rounded_counts**
   - `heaping_detected` = one-sided exact binomial test of the share of multiples of 5 (Whipple-type blocks) against 0.2 has p < α;
   - `rounded_less_accurate` = the LMM difference in mean |log(signal/diary)|, rounded − exact, is > 0 with Wald p < α (primary agreement sample);
   - no heaping → `treat-as-exact`; heaping and not `rounded_less_accurate` (including when the agreement model could not be fitted) → `interval-censor` (half-width 2); heaping and `rounded_less_accurate` → `down-weight` with weight `down_weight_factor` for rounded counts.
3. `evidence` in the JSON records every statistic used, the rule text, the merged `tod_block` levels and the seed.

**Provisional confirmatory estimates** (flag `confirmatory = TRUE` in `headline_estimates.csv`, pending the list `wimid_research_details.md` should give): `miss_lrt_covariates`, `heap_whipple5`, `agree_rounded_abslog_diff`, `react_rate_ratio`. All others are exploratory/descriptive.

## Sources
- Rubin, D. B. (1976). Inference and missing data. *Biometrika* 63(3), 581–592. doi:10.1093/biomet/63.3.581
- Little, R. J. A. (1988). A test of missing completely at random for multivariate data with missing values. *JASA* 83(404), 1198–1202.
- Little, R. J. A., & Rubin, D. B. (2019). *Statistical Analysis with Missing Data*, 3rd ed. Wiley.
- Sterne, J. A. C., et al. (2009). Multiple imputation for missing data in epidemiological and clinical research: potential and pitfalls. *BMJ* 338, b2393. doi:10.1136/bmj.b2393
- van Buuren, S. (2018). *Flexible Imputation of Missing Data*, 2nd ed. CRC Press. https://stefvanbuuren.name/fimd/
- Heitjan, D. F., & Rubin, D. B. (1990). Inference from coarse data via multiple imputation with application to age heaping. *JASA* 85(410), 304–314. doi:10.1080/01621459.1990.10476202
- Heitjan, D. F., & Rubin, D. B. (1991). Ignorability and coarse data. *Annals of Statistics* 19(4), 2244–2253. doi:10.1214/aos/1176348396

Note: bibliographic details are given from the agent's knowledge and were not re-checked online in this session.
