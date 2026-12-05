# How should the missingness of diary intake counts be modelled and tested?

**Date:** 2026-12-02 · **Step:** 04_rq2_diary · **Status:** answered

## Question
84 of 159 meals have no intake count (`count_missing`). Steps 06 and 07 need to know whether a complete-case analysis is defensible (missing completely at random, MCAR) or whether missingness depends on observed data (MAR), in which case multiple imputation should be the primary analysis. The plan specifies a binomial GLMM `count_missing ~ utensil + log duration + tod_block + study_day + meal_index + (1|participant)`; `wimid_research_details.md` (which should give the full specification) does not exist, so the test, the handling of sparse factor levels and the scaling of covariates are chosen here.

## Findings
- **Missing-data mechanisms.** Rubin (1976) defines MCAR as missingness independent of both observed and unobserved data, and MAR as missingness that depends only on observed data. Under MAR, likelihood-based or multiple-imputation analyses that condition on the observed predictors of missingness are valid; complete-case analysis is in general valid only under MCAR (or when missingness depends only on covariates of the analysis model) (Rubin 1976; Little & Rubin 2019, ch. 1–3).
- **Testing MCAR against observed data.** MCAR can be refuted (not proven) by showing that missingness is associated with observed variables; Little (1988) gives an omnibus test on the means; a logistic regression of the missingness indicator on observed covariates is the common regression-based alternative (Little & Rubin 2019). With clustered data (meals within participants) the regression must account for clustering, hence a GLMM with a participant random intercept.
- **The participant is itself an observed variable.** In this dataset missingness is strongly person-dependent (descriptive check of `diary_clean`: P01, P03, P11 counted every meal; P07 counted none; P05 missed 4/43; P10 missed 14/15). Missingness that varies by participant violates MCAR in Rubin's sense, so the test must include the participant variance, not only the fixed covariates.
- **LRT for a variance component on the boundary.** Testing σ² = 0 puts the parameter on the boundary of its space; the null distribution of the LR statistic is a 50:50 mixture of χ²₀ and χ²₁ (Self & Liang 1987), so p = ½·P(χ²₁ > LR).
- **Latent-scale ICC for a logistic GLMM** = σ²ᵤ / (σ²ᵤ + π²/3), using the variance of the standard logistic distribution as the level-1 variance (Nakagawa, Johnson & Schielzeth 2017).
- **Sparse factor levels.** `tod_block` has 1 meal in `night` (descriptive check of `diary_clean`); a coefficient for a 1-observation level is not estimable in practice (quasi-separation: the level's fitted probability goes to 0 or 1). Merging sparse categories with an adjacent, substantively similar category is the standard remedy (Agresti 2013, §6.5 on sparse data / separation, general guidance). `night` is adjacent in time to `evening`.
- **Scaling.** `study_day` ranges 1–180 and `meal_index` 1–43; centring and scaling continuous predictors improves convergence of GLMM optimisers and makes ORs per 1 SD comparable (Bolker et al. 2009, practical guidance; glmmTMB/lme4 convergence advice).
- **Software.** `glmmTMB` fits binomial, negative-binomial and Gaussian GLMMs by Laplace-approximated ML via TMB (Brooks et al. 2017). `fit$sdr$pdHess` indicates a positive-definite Hessian (usable SEs); `fit$fit$convergence == 0` indicates optimiser convergence (glmmTMB documentation, "troubleshooting" vignette).
- **Residual diagnostics.** DHARMa simulates scaled (quantile) residuals for GLMMs, including glmmTMB fits (Hartig, DHARMa package documentation).

## Conclusion / decision
- Model: `missing ~ utensil + log_duration + tod2 + study_day_z + meal_index_z + (1 | participant)`, binomial, `glmmTMB`; `tod2` = `tod_block` with levels of < 5 meals merged into the preceding level (`night → evening`); `study_day`, `meal_index` z-scored over the analysed meals. Terms with no variation in a subset (e.g. in leave-one-participant-out) are dropped automatically.
- Tests: (a) joint LRT of all fixed covariates against `missing ~ 1 + (1|participant)`; (b) per-term drop-one LRTs (descriptive); (c) boundary LRT of the participant variance (GLMM vs GLM with the same fixed effects). ORs with Wald 95% CIs.
- These feed the `missing_mechanism` rule in [rq2-decision-rules.md](rq2-decision-rules.md).
- Diagnostics: DHARMa residual plot saved as `fig_dharma_missingness.png`.

## Sources
- Rubin, D. B. (1976). Inference and missing data. *Biometrika* 63(3), 581–592. doi:10.1093/biomet/63.3.581
- Little, R. J. A. (1988). A test of missing completely at random for multivariate data with missing values. *JASA* 83(404), 1198–1202. doi:10.1080/01621459.1988.10478722
- Little, R. J. A., & Rubin, D. B. (2019). *Statistical Analysis with Missing Data*, 3rd ed. Wiley.
- Self, S. G., & Liang, K.-Y. (1987). Asymptotic properties of maximum likelihood estimators and likelihood ratio tests under nonstandard conditions. *JASA* 82(398), 605–610. doi:10.1080/01621459.1987.10478472
- Nakagawa, S., Johnson, P. C. D., & Schielzeth, H. (2017). The coefficient of determination R² and intra-class correlation coefficient from generalized linear mixed-effects models revisited and expanded. *J R Soc Interface* 14, 20170213. doi:10.1098/rsif.2017.0213
- Agresti, A. (2013). *Categorical Data Analysis*, 3rd ed. Wiley.
- Bolker, B. M., et al. (2009). Generalized linear mixed models: a practical guide for ecology and evolution. *Trends Ecol Evol* 24(3), 127–135. doi:10.1016/j.tree.2008.10.008
- Brooks, M. E., et al. (2017). glmmTMB balances speed and flexibility among packages for zero-inflated generalized linear mixed modeling. *The R Journal* 9(2), 378–400. doi:10.32614/RJ-2017-066
- Hartig, F. DHARMa: Residual Diagnostics for Hierarchical (Multi-Level / Mixed) Regression Models. R package, CRAN.
- Dataset facts: `wimid_preprocessed/diary_clean.parquet` (descriptive check with pandas, 2026-12-02).

Note: bibliographic details are given from the agent's knowledge and were not re-checked online in this session.
