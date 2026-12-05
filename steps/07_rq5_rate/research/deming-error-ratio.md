# Which Deming error-variance ratio for signal vs diary rate?

**Date:** 2026-12-02 · **Step:** 07_rq5_rate · **Status:** answered

## Question
OLS of signal rate on diary rate attenuates the slope because the diary rate is itself measured with error (Cornbleet & Gochman 1979). Deming regression needs the ratio of the two methods' error variances. Neither method has replicates here. Which ratio, and on which scale?

## Findings
- Deming regression assumes y = α + βτ + ε, x = τ + δ, with the error-variance ratio known. With δ_r = Var(ε)/Var(δ) the closed-form slope is β = [s_yy − δ_r s_xx + √((s_yy − δ_r s_xx)² + 4 δ_r s_xy²)] / (2 s_xy), intercept α = ȳ − β x̄ (Cornbleet & Gochman 1979; Linnet 1993).
- The ratio should come from replicate measurements; without them, a ratio of 1 (orthogonal regression on equal-error scales) is the usual default, and the slope is sensitive to a wrong ratio when the correlation is low (Linnet 1993).
- On the log scale, errors of a counting method are roughly proportional, so error variances become comparable across the range; Linnet (1990) handles proportional errors with weighted Deming, and the log transformation is a simpler alternative.
- `mcr::mcreg(x, y, method.reg = "Deming", error.ratio = r)`: `error.ratio` is the ratio between the squared measurement errors of the reference (x) and test (y) methods, i.e. r = Var(δ)/Var(ε) = 1/δ_r (mcr documentation). `mcr` CIs (jackknife/bootstrap) assume independent pairs.
- The diary count has its own error sources (miscounting, rounding to 5; RQ2) and the signal has detection error; there is no evidence that one dominates.

## Conclusion / decision
- Primary: Deming regression of log signal rate (y) on log diary rate (x) with ratio 1; sensitivity with error.ratio ∈ {0.5, 2}. Raw-scale Deming with ratio 1 is secondary.
- Point estimate cross-checked against `mcr::mcreg(..., method.reg = "Deming", error.ratio = r)`; CIs from the participant-cluster bootstrap of the closed-form slope and intercept.
- Interpretation: slope 1 means a constant ratio (purely multiplicative bias); slope < 1 means the signal compresses rate differences between meals.

## Sources
- Cornbleet PJ, Gochman N. Incorrect least-squares regression coefficients in method-comparison analysis. *Clin Chem* 1979;25(3):432–438.
- Linnet K. Estimation of the linear relationship between the measurements of two methods with proportional errors. *Stat Med* 1990;9(12):1463–1473. doi:10.1002/sim.4780091210
- Linnet K. Evaluation of regression procedures for methods comparison studies. *Clin Chem* 1993;39(3):424–432.
- Manuilova E, Schuetzenmeister A, Model F. mcr: Method Comparison Regression. R package (CRAN), function `mcreg`.
- Note: references not re-checked online in this session (unverified DOIs).
