# How to model inter-gesture intervals over meal time with a GAMM?

**Date:** 2026-12-02 · **Step:** 08_rq6_slowing · **Status:** answered

## Question
Specify the GAMM on log inter-gesture interval (IGI): smooth structure for participant curves, meal effects, residual autocorrelation and fitting method, and how to extract a population curve and a late-vs-early contrast.

## Findings
- IGIs are positive and right-skewed. Bout-analysis work log-transforms intervals before modelling (Sibly et al. 1990; Tolkamp & Kyriazakis 1999). The log-IGI distribution is typically bimodal (within-bout vs between-bout gaps), so a Gaussian GAMM models the mean of log IGI (the log geometric-mean IGI), not each mode.
- Factor-smooth interactions (`bs = "fs"`, `m = 1` so that deviations are penalised towards flatness) give each participant a random smooth deviation from the population curve ("model GS" in Pedersen et al. 2019; recommended for subject curves by Baayen et al. 2017).
- `s(meal_id, bs = "re")` is an i.i.d. Gaussian random intercept per meal (Wood 2017, §7.7).
- Consecutive IGIs within a meal are autocorrelated. `mgcv::bam` supports an AR(1) residual process given `rho` and an `AR.start` vector marking the first observation of each series. ρ is commonly set to the lag-1 autocorrelation of residuals from a ρ = 0 fit (Baayen et al. 2017; `?bam`).
- `bam(method = "fREML", discrete = TRUE)` is the efficient fit for large data (Wood, Goude & Shaw 2015; Wood et al. 2017).
- Basis-dimension adequacy is checked with `k.check()` (k-index; `mgcv` docs).
- Population curves exclude random terms at prediction (`predict(..., exclude = ...)`); contrasts between two time points use the linear-predictor matrix (`type = "lpmatrix"`) and the posterior covariance `vcov()` (Wood 2017, §6.10).

## Conclusion / decision
- Model: `log(igi_s) ~ s(t_norm, k = 10) + s(t_norm, participant, bs = "fs", m = 1, k = 5) + s(meal_id, bs = "re")`, `bam(method = "fREML", discrete = TRUE)`, AR(1) within meal, ρ = within-meal lag-1 residual autocorrelation of the ρ = 0 fit.
- Reported: population curve (geometric-mean IGI with 95 % CI) over t_norm, participant curves, and IGI ratios at t_norm 5/6 vs 1/6 (phase midpoints) and 0.9 vs 0.1.
- IGIs ≤ 0 or non-finite are dropped (count printed). Censored last interval: see `end-of-meal-censoring.md` (excluded in primary; included, and tail-trimmed, as sensitivities).

## Sources
- Wood SN (2017). *Generalized Additive Models: An Introduction with R*, 2nd ed. CRC Press.
- Wood SN, Goude Y, Shaw S (2015). Generalized additive models for large data sets. *J R Stat Soc C* 64(1):139–155. doi:10.1111/rssc.12068
- Wood SN, Li Z, Shaddick G, Augustin NH (2017). Generalized additive models for gigadata: modelling the UK black smoke network daily data. *JASA* 112(519):1199–1210. doi:10.1080/01621459.2016.1195744
- Pedersen EJ, Miller DL, Simpson GL, Ross N (2019). Hierarchical generalized additive models in ecology: an introduction with mgcv. *PeerJ* 7:e6876. doi:10.7717/peerj.6876
- Baayen RH, Vasishth S, Kliegl R, Bates D (2017). The cave of shadows: Addressing the human factor with generalized additive mixed models. *J Mem Lang* 94:206–234. doi:10.1016/j.jml.2016.11.006
- Sibly RM, Nott HMR, Fletcher DJ (1990). Splitting behaviour into bouts. *Anim Behav* 39(1):63–69.
- Tolkamp BJ, Kyriazakis I (1999). To split behaviour into bouts, log-transform the intervals. *Anim Behav* 57(4):807–817.
- `mgcv` package documentation: `?bam` (`rho`, `AR.start`, `discrete`), `?smooth.construct.fs.smooth.spec`, `?k.check`.
- Note: references are cited from the author's knowledge; DOIs were not re-checked online in this session (unverified).
