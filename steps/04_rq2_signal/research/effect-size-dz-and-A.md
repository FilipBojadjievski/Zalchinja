# Which effect sizes describe the eating vs non-eating feature contrast?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged.

## Question
The plan asks for "d_z and A" per feature. Windows are nested in 11 participants and every participant contributes both eating and non-eating windows, so the design is paired at participant level. Which exact definitions should be used, and at which level?

## Findings
- d_z is the standardised mean of paired differences, d_z = mean(D) / SD(D), where D_i is the within-pair difference. It is the effect size for a paired t-test or within-subject design (Lakens 2013, eq. 6; Cohen 1988). It is not comparable to a between-groups d and must be labelled d_z.
- With n = 11, d_z is biased upwards by roughly a factor 1/(1 − 3/(4(n−1) − 1)) ≈ 1/0.92 (Hedges' small-sample correction, applied to d_z as g_z in Lakens 2013).
- The Vargha–Delaney A statistic is the probability that a random observation from group 1 exceeds one from group 2, with ties counted as 1/2: A = P(X > Y) + 0.5 P(X = Y) = U / (n1 n2), where U is the Mann–Whitney statistic (Vargha & Delaney 2000). It generalises McGraw & Wong's (1992) common-language effect size to non-normal and ordinal data. A = 0.5 means no effect; Vargha & Delaney give 0.56 / 0.64 / 0.71 as "small / medium / large".
- A is rank-based, so it is invariant to monotone transforms and robust to heavy tails. This matters here because e.g. `accbp_energy` and `roll_amount_deg` are strongly skewed (feature-quality.md).
- Computing A by pooling all windows across participants would mix within- and between-person variation, and P02 and P05 contribute 58 % of all windows (`windows.parquet`, inspected 2026-12-02). A within-participant A averaged over participants keeps the comparison inside each person and gives every participant equal weight; its uncertainty comes from the participant bootstrap (cluster-bootstrap.md).

## Conclusion / decision
- Per participant i and feature f: m_eat,i and m_non,i are the means over that participant's windows (NaN windows dropped); D_i = m_eat,i − m_non,i; d_z = mean(D) / SD(D) with ddof = 1.
- A_i = U_i / (n_eat,i · n_non,i), from average ranks of that participant's windows; A = mean_i A_i.
- A participant enters a feature only with ≥ 20 non-missing windows in each class.
- Both are reported with participant-bootstrap CIs. d_z is reported uncorrected (the column name is fixed by `steps/INTERFACES.md`); the small-sample bias is stated in the notebook.

## Sources
- Lakens D. Calculating and reporting effect sizes to facilitate cumulative science: a practical primer for t-tests and ANOVAs. *Front Psychol* 2013;4:863. doi:10.3389/fpsyg.2013.00863
- Cohen J. *Statistical Power Analysis for the Behavioral Sciences*, 2nd ed. Erlbaum, 1988.
- Vargha A, Delaney HD. A critique and improvement of the CL common language effect size statistics of McGraw and Wong. *J Educ Behav Stat* 2000;25(2):101–132. doi:10.3102/10769986025002101
- McGraw KO, Wong SP. A common language effect size statistic. *Psychol Bull* 1992;111(2):361–365. doi:10.1037/0033-2909.111.2.361
- Note: citations are from memory; the DOIs were not re-checked online in this session (unverified).
