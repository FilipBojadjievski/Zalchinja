# What baseline and which skill score show that the signal adds information beyond meal duration?

**Date:** 2026-12-02 · **Step:** 07_rq5_rate · **Status:** answered

## Question
Intake count grows with meal duration, so any count estimate correlates with the diary count even if it knows nothing about rate (the plan warns about this in §5 step 3). The plan asks for a duration-only baseline and a skill score. Which baseline, which loss and which scale?

## Findings
- An MSE skill score SS = 1 − MSE_forecast / MSE_reference measures the improvement over a reference forecast: SS = 1 is perfect, 0 is no better than the reference, < 0 is worse (Murphy 1988). The reference must be a fair competitor that uses only information available without the method under test.
- The duration-only reference predicts the count from duration alone, i.e. it assumes everyone eats at the population rate (possibly with a duration trend). The signal forecast predicts count = signal rate × duration; on the log-rate scale it is log(signal rate) vs the baseline's predicted log rate.
- The reference must be fitted out-of-sample, otherwise its in-sample fit favours it. Leave-one-participant-out (LOPO) fitting matches the use case (a new user with no diary) and respects clustering (Stone 1974 on cross-validation; Roberts et al. 2017 on blocking CV by group for dependent data).
- Count-scale MSE is dominated by long meals; log-rate MSE weights every meal's relative error equally and matches the calibration criterion (median absolute log ratio, plan §5 step 3).
- The signal forecast uses no diary information from the analysis set (its threshold was fixed on the calibration participants, who are excluded here), so it is out-of-sample by construction.

## Conclusion / decision
- Baselines, fitted LOPO with (weighted) OLS:
  - log scale: log(count) ~ log(duration); predicted log rate = prediction − log(duration);
  - count scale: count ~ duration (with intercept).
- Skill scores: SS_log = 1 − Σ w (log r_sig − log r_diary)² / Σ w (log r̂_base − log r_diary)²; SS_count = 1 − Σ w (r_sig · dur − count)² / Σ w (ĉ_base − count)². Weights w follow the RQ2 rounding decision.
- Primary (and the only confirmatory RQ5 estimate): SS_log for the peak method. Inference: participant-cluster bootstrap percentile CI and a one-sided bootstrap p = (1 + #{SS* ≤ 0}) / (B + 1) for H0: SS ≤ 0. Holm correction across confirmatory tests is applied in step 09.
- Also reported for the spectral method and for the personally calibrated peak rate.

## Sources
- Murphy AH. Skill scores based on the mean square error and their relationships to the correlation coefficient. *Mon Weather Rev* 1988;116(12):2417–2424. doi:10.1175/1520-0493(1988)116<2417:SSBOTM>2.0.CO;2
- Stone M. Cross-validatory choice and assessment of statistical predictions. *J R Stat Soc B* 1974;36(2):111–147. doi:10.1111/j.2517-6161.1974.tb00994.x
- Roberts DR, Bahn V, Ciuti S, et al. Cross-validation strategies for data with temporal, spatial, hierarchical, or phylogenetic structure. *Ecography* 2017;40(8):913–929. doi:10.1111/ecog.02881
- wimid_pipeline_plan.md §5 step 3 and §7 Stage 07.
- Note: DOIs not re-checked online in this session (unverified).
