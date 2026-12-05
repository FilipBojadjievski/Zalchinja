# How are rounded diary counts handled in the RQ5 agreement statistics?

**Date:** 2026-12-02 · **Step:** 07_rq5_rate · **Status:** answered

## Question
Step 04 (RQ2) writes `rounded_counts` ∈ {`treat-as-exact`, `down-weight`, `interval-censor`} to `rq2_decisions.json`. Counts that are multiples of 5 (`rounded_count`) may be rounded and carry extra error. How does each decision translate into the RQ5 statistics?

## Findings
- Rounding to the nearest multiple of 5 adds error on {−2,…,2}; if uniform, its variance is (5² − 1)/12 = 2 counts² (discrete uniform on m = 5 values). On the rate scale this is 2 / duration², small for long meals; but heaped counts may also be rough guesses, so the real extra error can be larger. Heaped values are a form of coarsened data (Heitjan & Rubin 1991).
- Coarsened (interval) data can be handled by imputing the exact value within the interval several times and combining the estimates (Heitjan & Rubin 1991). Drawing a fresh imputation in each bootstrap replicate propagates the imputation uncertainty into the CI.
- Weighted versions exist for the statistics used: weighted mean (bias), random-intercept LMM with prior weights (LoA; in `lme4::lmer` prior weights scale the residual variance by 1/w), weighted moments (CCC), weighted least squares (baseline), weighted MSE (skill). A weighted two-way ANOVA ICC has no standard form.

## Conclusion / decision
- `treat-as-exact`: all weights 1.
- `down-weight`: weight 0.5 for meals with `rounded_count == TRUE` (a convention, not estimated; overridden by variant key `rounded_weight`, or by `evidence$rounded_weight` in `rq2_decisions.json` if step 04 writes one). ICC(A,1) stays unweighted (noted in the output).
- `interval-censor`: each rounded count c is replaced by a uniform draw from {c−2,…,c+2} (lower bound 1); point estimates are averaged over 20 draws; each bootstrap replicate uses a fresh draw.
- The notebook reports all three treatments side by side plus "exclude rounded meals" (`rounding_sensitivity.csv`).
- The error model includes `rounded_count` as a covariate, which tests directly whether rounded meals disagree more.

## Sources
- Heitjan DF, Rubin DB. Ignorability and coarse data. *Ann Stat* 1991;19(4):2244–2253. doi:10.1214/aos/1176348396
- Bates D, Mächler M, Bolker B, Walker S. Fitting linear mixed-effects models using lme4. *J Stat Softw* 2015;67(1):1–48. doi:10.18637/jss.v067.i01 (prior weights in `lmer`).
- `steps/INTERFACES.md` (format of `rq2_decisions.json`).
- Note: DOIs not re-checked online in this session (unverified).
