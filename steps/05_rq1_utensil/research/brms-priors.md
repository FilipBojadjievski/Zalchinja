# Priors and sampler settings for the Bayesian NB GLMM (brms)

**Date:** 2026-12-02 · **Step:** 05_rq1_utensil (former step 06, former RQ3; renumbered 2026-12-05) · **Status:** answered

## Question
The plan asks for a `brms` fit of the RQ1 model as a check on the frequentist estimates (small sample, 11 clusters, sparse spoon level). Which priors, and which convergence checks?

## Findings
- brms fits multilevel models in Stan with the `negbinomial` family (NB2, log link, shape parameter) and supports offsets, weights and censoring (Bürkner 2017, 2018).
- Weakly-informative priors regularise estimates in small samples without dominating the likelihood (Gelman et al. 2008; Stan prior choice recommendations). On the log-rate scale, normal(0, 1) puts 95 % prior mass on rate ratios between about 0.14 and 7.1.
- For group-level SDs, Gelman (2006) recommends proper weakly-informative priors (half-t family) rather than inverse-gamma priors with tiny parameters; an exponential prior is a proper, weakly-informative choice of the same kind (Stan prior choice recommendations).
- Intercept: with `offset(log_duration)` the intercept is a log rate per minute. Free-living intake rates are a few intakes per minute; the notebook prints the observed median diary rate (intake_count / duration_min; the dropped column `rate_per_min` is not used) for comparison (not yet checked on this data). student_t(3, 1, 1) is centred at e ≈ 2.7 intakes/min with a wide scale.
- Shape (NB dispersion): brms' default prior is gamma(0.01, 0.01) (as listed by `brms::get_prior`); kept and stated explicitly.
- Convergence: rank-normalised split R-hat < 1.01 and bulk/tail ESS > 400 (Vehtari et al. 2021); no divergent transitions.

## Conclusion / decision
- Priors: `b ~ normal(0, 1)`; `Intercept ~ student_t(3, 1, 1)`; `sd ~ exponential(2)` (prior mean 0.5 on the log-rate scale); `shape ~ gamma(0.01, 0.01)`.
- Model: same fixed and random effects as the primary model, fitted on the complete-case data (also when the frequentist primary is MI; labelled so in the table). Rounding treatment per the count-quality pre-step: `| weights(lik_wt)` for `down-weight`, `| cens(cens_type, y_hi)` for `interval-censor`.
- Sampler: 4 chains × 4000 iterations (1000 warm-up), `adapt_delta = 0.95`, seed = step seed. Reported: posterior median and 95 % equal-tailed interval of `exp(β)`, P(RR > 1), max R-hat, min bulk/tail ESS, number of divergences, `pp_check` plot.
- Guarded by `RUN_BRMS` (default TRUE).

## Sources
- Bürkner P-C (2017). brms: An R package for Bayesian multilevel models using Stan. *J Stat Softw* 80(1):1–28. doi:10.18637/jss.v080.i01
- Bürkner P-C (2018). Advanced Bayesian multilevel modeling with the R package brms. *The R Journal* 10(1):395–411. doi:10.32614/RJ-2018-017
- Gelman A (2006). Prior distributions for variance parameters in hierarchical models. *Bayesian Analysis* 1(3):515–534. doi:10.1214/06-BA117A
- Gelman A, Jakulin A, Pittau MG, Su Y-S (2008). A weakly informative default prior distribution for logistic and other regression models. *Annals of Applied Statistics* 2(4):1360–1383. doi:10.1214/08-AOAS191
- Vehtari A, Gelman A, Simpson D, Carpenter B, Bürkner P-C (2021). Rank-normalization, folding, and localization: an improved R-hat for assessing convergence of MCMC. *Bayesian Analysis* 16(2):667–718. doi:10.1214/20-BA1221
- Stan Development Team. Prior Choice Recommendations (wiki): https://github.com/stan-dev/stan/wiki/Prior-Choice-Recommendations
