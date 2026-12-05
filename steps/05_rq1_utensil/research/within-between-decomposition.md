# How to separate within-person from between-person utensil effects?

**Date:** 2026-12-02 · **Step:** 05_rq1_utensil (former step 06, former RQ3; renumbered 2026-12-05) · **Status:** answered

## Question
The utensil coefficient of a random-intercept model mixes two comparisons: meals of the *same* person with different utensils (within) and *different* people who habitually use different utensils (between). Only the within comparison is protected against person-level confounding (e.g. fast eaters who mostly eat by hand). How should the plan's "within–between model" be specified with the `p_*` / `w_*` columns?

## Findings
- Mundlak (1978) showed that adding the cluster means of a time-varying covariate to a random-effects model yields the fixed-effects (within) estimate for that covariate.
- The equivalent within–between ("hybrid") form enters the cluster-mean-centred covariate (`x − x̄_j`) and the cluster mean (`x̄_j`) as separate predictors; the coefficient of the centred term is the within effect and the coefficient of the mean is the between effect (Enders & Tofighi 2007; Bell & Jones 2015).
- The centring uses the cluster means of the data the model is fitted on; if the means come from a larger sample, the centred term keeps non-zero cluster means in the analysed subset and part of the between variation leaks into the "within" coefficient (follows from the definitions in Enders & Tofighi 2007).
- The utensil variable is a 4-level category derived from non-exclusive use indicators (`uses_hand`, `uses_fork`, `uses_spoon`, `uses_chopsticks`; INTERFACES.md). Decomposing each indicator gives a person-level share (`p_*`) and a meal-level deviation (`w_*`), as built in step 03.
- Between-person coefficients rest on 11 clusters, so they are imprecise (design fact).

## Conclusion / decision
- Fit `y ~ ws_hand + ws_fork + ws_spoon [+ ws_chopsticks] + ps_hand + ps_fork + ps_spoon [+ ps_chopsticks] + tod_c + offset(log_duration) + (1 | participant)` (NB2), where `ps_*` = person mean of `uses_*` in the analysis sample and `ws_*` = `uses_*` − `ps_*`.
- An indicator is included only if ≥ 3 meals use it and ≥ 3 do not.
- `exp(ws_*)` = within-person rate ratio for using vs not using that utensil in a meal (other indicators fixed); `exp(ps_*)` = between-person association per 100 % share.
- The step-03 columns `p_*` / `w_*` (centred on all 159 meals) are fitted in a second model as a check; they are reported but not used for conclusions.
- Fitted on the complete-case data (counted meals); supporting analysis, not headline.

## Sources
- Mundlak Y (1978). On the pooling of time series and cross section data. *Econometrica* 46(1):69–85. doi:10.2307/1913646
- Enders CK, Tofighi D (2007). Centering predictor variables in cross-sectional multilevel models: a new look at an old issue. *Psychological Methods* 12(2):121–138. doi:10.1037/1082-989X.12.2.121
- Bell A, Jones K (2015). Explaining fixed effects: random effects modeling of time-series cross-sectional and panel data. *Political Science Research and Methods* 3(1):133–153. doi:10.1017/psrm.2014.7
