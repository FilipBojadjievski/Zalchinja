# How should measurement reactivity and onset/offset latency be modelled?

**Date:** 2026-12-02 · **Step:** 04_rq2_diary · **Status:** answered

## Question
(a) Reactivity: does the act of counting bites change how fast people eat? Counted and uncounted meals can be compared on the signal gesture rate, which is measured the same way in both. (b) Latency: how far are the diary meal bounds from the first/last detected gesture, and does it differ when the participant was counting? The model forms must be chosen.

## Findings
- **Measurement reactivity** is the change in behaviour caused by measuring it; self-monitoring (e.g. counting) is a known source (French & Sutton 2010). Bite counting is used as an intervention to slow eating, which makes a reactivity effect plausible in this direction.
- **Count outcome with exposure.** Gesture counts per meal with different durations are modelled as counts with an offset log(duration): the coefficient is a log rate ratio, and meals with 0 gestures are kept (unlike a model on log rate). Overdispersion relative to Poisson is expected; the negative binomial (NB2, variance μ + μ²/θ) is the standard choice (Hilbe 2011), fitted as a GLMM in `glmmTMB` (`family = nbinom2`) (Brooks et al. 2017).
- **Within- vs between-person effects.** Participants differ both in how often they counted and in their eating rate; a random-intercept model mixes the two effects unless the person mean of the predictor is added (Mundlak 1978; Bell & Jones 2015). Including `p_counted` (share of a person's analysed meals that were counted) makes the coefficient of `counted` the within-person effect, which is the reactivity estimand. Only participants with both counted and uncounted meals inform it; their number is reported.
- **Confounding by meal type.** Counted and uncounted meals may differ in utensil and time of day, both of which affect gesture rate; these are adjusted for.
- **Latency outcomes** are non-negative and right-skewed (seconds); a log(latency + 1 s) transform with a Gaussian LMM gives ratios of geometric means of (latency + 1). This is a standard variance-stabilising choice for skewed positive durations; the +1 s keeps exact zeros. Negative values (if any; first gesture before the diary start cannot occur by construction of in-meal gestures) are clipped at 0 and counted in the summary.
- **Diagnostics:** DHARMa simulated residuals for the NB GLMM (Hartig, DHARMa docs).

## Conclusion / decision
- Reactivity (headline `react_rate_ratio`, `analysis_ok` meals): `n_gestures ~ counted_i + p_counted + utensil + tod2 + offset(log_duration) + (1 | participant)`, NB2, glmmTMB; RR = exp(β_counted) with Wald CI. `log_duration` is log(duration_min), so rates are per minute. Under `prominence = "plus2.5"` the outcome is `n_gestures_prom_plus`.
- Latency: quantile summaries (all / counted / uncounted) and LMMs `log1p(latency_s) ~ counted_i + utensil + log_duration + (1 | participant)` for onset and offset separately (headlines `latency_onset_ratio`, `latency_offset_ratio`, exploratory).
- This replaces an LMM on log rate (deviation logged in `STEP.md`).

## Sources
- French, D. P., & Sutton, S. (2010). Reactivity of measurement in health psychology: how much of a problem is it? What can be done about it? *Br J Health Psychol* 15(3), 453–468. doi:10.1348/135910710X492341
- Hilbe, J. M. (2011). *Negative Binomial Regression*, 2nd ed. Cambridge University Press.
- Mundlak, Y. (1978). On the pooling of time series and cross section data. *Econometrica* 46(1), 69–85. doi:10.2307/1913646
- Bell, A., & Jones, K. (2015). Explaining fixed effects: random effects modeling of time-series cross-sectional and panel data. *Political Science Research and Methods* 3(1), 133–153. doi:10.1017/psrm.2014.7
- Brooks, M. E., et al. (2017). glmmTMB. *The R Journal* 9(2), 378–400. doi:10.32614/RJ-2017-066
- Hartig, F. DHARMa R package documentation, CRAN.

Note: bibliographic details are given from the agent's knowledge and were not re-checked online in this session.
