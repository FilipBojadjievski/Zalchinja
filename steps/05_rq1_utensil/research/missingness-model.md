# How should the missingness of diary intake counts be modelled and tested?

**Date:** 2026-12-02 (updated 2026-12-05) · **Step:** 05_rq1_utensil (count-quality pre-step) · **Status:** answered

> **2026-12-05 move note.** This file was written for the former step 04 (former RQ2, diary reliability; removed in the 2026-12-05 rework) and moved here, because the missingness model now runs as the count-quality pre-step of RQ1 (`wimid_pipeline_plan.md` §7, Stage 05). The model formula was aligned with the new plan (study day and meal index removed, see "Conclusion"). The original version is in git commit `0ff2c9b` (`steps/04_rq2_diary/research/missingness-model.md`).

## Question
84 of 159 meals have no intake count (`count_missing`). The RQ1 primary analysis needs to know whether a complete-case analysis is defensible (missing completely at random, MCAR) or whether missingness depends on observed data (MAR), in which case multiple imputation should be the primary analysis. The plan (§7, Stage 05) specifies a binomial GLMM `count_missing ~ utensil + log_duration + tod_block + (1 | participant)` on all 159 meals; the test, the handling of sparse factor levels and the decision gate are chosen here.

## Findings
- **Missing-data mechanisms.** Rubin (1976) defines MCAR as missingness independent of both observed and unobserved data, and MAR as missingness that depends only on observed data. Under MAR, likelihood-based or multiple-imputation analyses that condition on the observed predictors of missingness are valid; complete-case analysis is in general valid only under MCAR (or when missingness depends only on covariates of the analysis model) (Rubin 1976; Little & Rubin 2019, ch. 1–3).
- **Testing MCAR against observed data.** MCAR can be refuted (not proven) by showing that missingness is associated with observed variables; Little (1988) gives an omnibus test on the means; a logistic regression of the missingness indicator on observed covariates is the common regression-based alternative (Little & Rubin 2019). With clustered data (meals within participants) the regression must account for clustering, hence a GLMM with a participant random intercept.
- **The participant is itself an observed variable.** In this dataset missingness is strongly person-dependent (descriptive check of `diary_clean`, 2026-12-02: P01, P03, P11 counted every meal; P07 counted none; P05 missed 4/43; P10 missed 14/15). Missingness that varies by participant violates MCAR in Rubin's sense, so the test must include the participant variance, not only the fixed covariates.
- **LRT for a variance component on the boundary.** Testing σ² = 0 puts the parameter on the boundary of its space; the null distribution of the LR statistic is a 50:50 mixture of χ²₀ and χ²₁ (Self & Liang 1987), so p = ½·P(χ²₁ > LR).
- **Latent-scale ICC for a logistic GLMM** = σ²ᵤ / (σ²ᵤ + π²/3), using the variance of the standard logistic distribution as the level-1 variance (Nakagawa, Johnson & Schielzeth 2017).
- **Sparse factor levels.** `tod_block` has 1 meal in `night` (descriptive check of `diary_clean`, 2026-12-02); a coefficient for a 1-observation level is not estimable in practice (quasi-separation: the level's fitted probability goes to 0 or 1). Merging sparse categories with an adjacent, substantively similar category is the standard remedy (Agresti 2013, general guidance on sparse data / separation). `night` is adjacent in time to `evening`.
- **Software.** `glmmTMB` fits binomial GLMMs by Laplace-approximated ML via TMB (Brooks et al. 2017). `fit$sdr$pdHess` indicates a positive-definite Hessian (usable SEs); `fit$fit$convergence == 0` indicates optimiser convergence (glmmTMB documentation, "troubleshooting" vignette).
- **Residual diagnostics.** DHARMa simulates scaled (quantile) residuals for GLMMs, including glmmTMB fits (Hartig, DHARMa package documentation).

## Conclusion / decision
- Model (`R/count_quality.R::rq1_cq_fit_missingness()`): `count_missing_i ~ utensil + log_duration + tod2 + (1 | participant)`, binomial, `glmmTMB`, on all 159 meals (no gate-1 or variant filters). `tod2` = `tod_block` with levels of < 5 meals merged into the preceding level (`night → evening`). Terms with no variation are dropped automatically.
- **2026-12-05 change:** the former step 04 model also had `study_day_z` and `meal_index_z` (z-scored study day and meal index). They were removed so the model matches the new plan formula exactly. Consequence: the joint LRT has two fewer degrees of freedom and cannot detect missingness that drifts over the study period; the participant-variance LRT, which carries most of the evidence (see the descriptive check above), is unchanged.
- Tests: (a) joint LRT of all fixed covariates against `count_missing_i ~ 1 + (1 | participant)`; (b) per-term drop-one LRTs (descriptive); (c) boundary LRT of the participant variance (GLMM vs GLM with the same fixed effects). ORs with Wald 95% CIs. All written to `outputs/count_missingness.csv`.
- These feed the `missing_mechanism` rule in [count-quality-decision-rules.md](count-quality-decision-rules.md).
- Diagnostics: DHARMa residual plot saved as `outputs/fig_dharma_missingness.png`.

## Sources
- Rubin, D. B. (1976). Inference and missing data. *Biometrika* 63(3), 581–592. doi:10.1093/biomet/63.3.581
- Little, R. J. A. (1988). A test of missing completely at random for multivariate data with missing values. *JASA* 83(404), 1198–1202. doi:10.1080/01621459.1988.10478722
- Little, R. J. A., & Rubin, D. B. (2019). *Statistical Analysis with Missing Data*, 3rd ed. Wiley.
- Self, S. G., & Liang, K.-Y. (1987). Asymptotic properties of maximum likelihood estimators and likelihood ratio tests under nonstandard conditions. *JASA* 82(398), 605–610. doi:10.1080/01621459.1987.10478472
- Nakagawa, S., Johnson, P. C. D., & Schielzeth, H. (2017). The coefficient of determination R² and intra-class correlation coefficient from generalized linear mixed-effects models revisited and expanded. *J R Soc Interface* 14, 20170213. doi:10.1098/rsif.2017.0213
- Agresti, A. (2013). *Categorical Data Analysis*, 3rd ed. Wiley.
- Brooks, M. E., et al. (2017). glmmTMB balances speed and flexibility among packages for zero-inflated generalized linear mixed modeling. *The R Journal* 9(2), 378–400. doi:10.32614/RJ-2017-066
- Hartig, F. DHARMa: Residual Diagnostics for Hierarchical (Multi-Level / Mixed) Regression Models. R package, CRAN.
- `wimid_pipeline_plan.md` §7, Stage 05 (2026-12-05 version).
- Dataset facts: `wimid_preprocessed/diary_clean.parquet` (descriptive check with pandas, 2026-12-02).

Note: bibliographic details are given from the agent's knowledge and were not re-checked online.
