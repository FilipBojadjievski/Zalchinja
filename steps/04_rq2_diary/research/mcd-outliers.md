# How should multivariate outlier meals be flagged (MCD)?

**Date:** 2026-12-02 · **Step:** 04_rq2_diary · **Status:** answered

## Question
The plan asks for univariate outlier flags (stage-01 robust-z flags) plus multivariate flags by the minimum covariance determinant (MCD) on log count, log duration and log rate. The variable set, the MCD tuning (subset size) and the cut-off must be fixed, and the result written to `rq2_outliers.csv` for steps 06–09.

## Findings
- **MCD** (Rousseeuw 1984) estimates location and scatter from the h-subset of observations with the smallest covariance determinant; robust Mahalanobis distances based on it expose outliers that the classical covariance would mask. FAST-MCD (Rousseeuw & Van Driessen 1999) is the standard algorithm; `robustbase::covMcd` implements it with a consistency and small-sample correction and a reweighting step (documentation of `covMcd`).
- **Subset size.** `alpha` = h/n. α = 0.5 gives the maximal breakdown point (≈ 50 %) but low efficiency; α = 0.75 is the commonly recommended compromise (breakdown ≈ 25 %, better efficiency) when fewer than a quarter of the observations are expected to be outliers (Hubert & Debruyne 2010; Hubert, Debruyne & Rousseeuw 2018).
- **Cut-off.** For approximately normal data the squared robust distances of regular observations are approximately χ²_p; the 0.975 quantile is the conventional flagging threshold (Rousseeuw & Van Zomeren 1990; Hubert & Debruyne 2010).
- **Singular design.** log rate = log(count / duration) = log count − log duration exactly, so the 3 × 3 covariance of (log count, log duration, log rate) has rank 2 and its determinant is 0: the MCD objective is degenerate and `covMcd` reports singularity. The Mahalanobis distance in the 2-dimensional subspace spanned by (log count, log duration) contains all the information of the three variables (the third is a linear function of the first two), so dropping log rate loses nothing.
- **Randomness.** FAST-MCD draws random initial subsets (`nsamp`), so the seed must be fixed for reproducibility (`covMcd` docs).
- **Univariate flags available from stage 01:** `out_duration_min` (7 meals), `out_rate_per_min` (3), `out_intake_count` (2) in `diary_clean` (pandas check, 2026-12-02).

## Conclusion / decision
- `out_univariate` = `out_duration_min | out_rate_per_min | out_intake_count` (NA → FALSE).
- `out_mcd`: reweighted MCD from `robustbase::covMcd(X, alpha = 0.75)` on X = (log intake_count, log duration_min) of counted meals, seed `RQ2_SEED`; flagged if robust d² > χ²₂(0.975) = 7.38. Uncounted meals are not evaluable and get `out_mcd = FALSE` (`mcd_evaluable = FALSE` in `rq2_outliers_detail.csv`).
- `out_any` = `out_univariate | out_mcd`. These flags define the "exclude RQ2 outliers" variant of step 09; they do not exclude meals from the primary analyses.
- Deviation from the plan's variable list (log rate dropped) logged in `STEP.md`.

## Sources
- Rousseeuw, P. J. (1984). Least median of squares regression. *JASA* 79(388), 871–880. doi:10.1080/01621459.1984.10477105
- Rousseeuw, P. J., & Van Driessen, K. (1999). A fast algorithm for the minimum covariance determinant estimator. *Technometrics* 41(3), 212–223. doi:10.1080/00401706.1999.10485670
- Rousseeuw, P. J., & Van Zomeren, B. C. (1990). Unmasking multivariate outliers and leverage points. *JASA* 85(411), 633–639. doi:10.1080/01621459.1990.10474920
- Hubert, M., & Debruyne, M. (2010). Minimum covariance determinant. *WIREs Computational Statistics* 2(1), 36–43. doi:10.1002/wics.61
- Hubert, M., Debruyne, M., & Rousseeuw, P. J. (2018). Minimum covariance determinant and extensions. *WIREs Computational Statistics* 10(3), e1421. doi:10.1002/wics.1421
- Maechler, M., et al. `robustbase`: Basic Robust Statistics, R package, CRAN (`covMcd` documentation).

Note: bibliographic details are given from the agent's knowledge and were not re-checked online in this session.
