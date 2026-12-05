# How to implement the count-quality decision on rounded (heaped) intake counts?

**Date:** 2026-12-02 · **Step:** 05_rq1_utensil (former step 06, former RQ3; renumbered 2026-12-05) · **Status:** answered (one implementation detail unverified, see Findings)

## Question
The count-quality pre-step (section 2 of the notebook, `R/count_quality.R`) writes `rounded_counts` ∈ {`treat-as-exact`, `down-weight`, `interval-censor`} to `rq1_count_decisions.json`. Counts that are multiples of 5 (`rounded_count` = `count_mult5`) are suspected to be rounded. How is each option implemented with glmmTMB (which has no censored NB family) and with brms?

## Findings
- Heaping (rounding to multiples of 5 or 10) is a form of *coarse data*: the true value is only known to lie in an interval. Heitjan & Rubin (1990) proposed multiple imputation of the true value within the coarsening interval, analysing each completed data set and pooling with Rubin's rules; Heitjan & Rubin (1991) give the conditions ("coarsened at random") under which the coarsening mechanism can be ignored.
- Treating a coarsened value as interval-censored is the likelihood equivalent: its contribution is `P(L ≤ Y ≤ U)` (Heitjan & Rubin 1991). brms supports interval censoring for families with a CDF, including `negbinomial`, via the addition term `y | cens(censored, y2)` (Bürkner 2017; brms reference manual, `brmsformula`, "Additional response information").
- **Unverified:** for interval censoring brms appears to code the likelihood as `log_diff_exp(lcdf(y2), lcdf(y))`, i.e. `P(y < Y ≤ y2)` for a discrete outcome, so the lower bound passed must be `L − 1`. This is my reading of brms' generated Stan code and must be checked on the installed version; the notebook prints the `make_stancode()` lines that contain `lcdf` for this check.
- glmmTMB's `weights` argument multiplies each observation's log-likelihood contribution ("weights, as in glm"; glmmTMB reference manual, `glmmTMB()`). Down-weighting rounded reports reduces their influence; standard errors are then model-based and approximate. No primary source prescribes a weight value; 0.5 is a sensitivity choice, not an estimate.
- Rounding interval (design choice): a multiple of 10 is taken as rounded to the nearest 10 (`[c−5, c+4]`), any other multiple of 5 as rounded to the nearest 5 (`[c−2, c+2]`); zero counts are not treated as rounded. Every multiple of 5 is treated as rounded although some are exact, which widens the uncertainty (conservative).
- A uniform distribution inside the interval is the simplest coarsening model; Heitjan & Rubin (1990) model the rounding probability explicitly, which needs more data than 75 meals provide (design choice).

## Conclusion / decision
- `treat-as-exact`: no change.
- `down-weight`: glmmTMB likelihood weight `w = 0.5` (variant key `down_weight`) for rounded counts, 1 otherwise; brms uses `| weights(lik_wt)`.
- `interval-censor`: frequentist models use coarse-data MI — `m_coarse = 20` redraws (complete cases) or one redraw per imputed data set (MI); each rounded count is drawn uniformly from its interval; Rubin's rules pool the fits. The brms fit uses exact interval censoring, `cens("interval")` with `y = L − 1`, `y2 = U`.
- The rate-ratio table reports all three treatments side by side whatever the count-quality pre-step decided; the headline uses the count-quality decision.

## Sources
- Heitjan DF, Rubin DB (1990). Inference from coarse data via multiple imputation with application to age heaping. *JASA* 85(410):304–314. doi:10.1080/01621459.1990.10476202
- Heitjan DF, Rubin DB (1991). Ignorability and coarse data. *Annals of Statistics* 19(4):2244–2253. doi:10.1214/aos/1176348396
- Bürkner P-C (2017). brms: An R package for Bayesian multilevel models using Stan. *J Stat Softw* 80(1):1–28. doi:10.18637/jss.v080.i01; brms reference manual, `brmsformula` (https://CRAN.R-project.org/package=brms)
- glmmTMB reference manual, `glmmTMB()`, argument `weights` (https://CRAN.R-project.org/package=glmmTMB)
