# How to decompose within-meal slowing into bout-time and within-bout components?

**Date:** 2026-12-02 · **Step:** 08_rq6_slowing · **Status:** answered

## Question
If the gesture rate falls from the first to the last third of a meal, is that because people spend less of the time in eating bouts (more or longer pauses), or because gestures come more slowly inside bouts? Step 03 provides `time_in_bouts_share` and `within_bout_rate_pm` per meal × phase.

## Findings
- Ingestive microstructure analysis routinely splits overall intake rate into bout (cluster) structure and within-bout (local) rate, which are taken to reflect different controls (Davis & Smith 1992 for licking). Bouts are defined by an interval criterion (Sibly et al. 1990; Tolkamp & Kyriazakis 1999); here the frozen `BOUT_GAP_S` from step 02.
- Algebra: with rate *r = n/D*, share *s = T_bouts/D* and within-bout rate *w = n_b/T_bouts*, *r = s · w · (n/n_b)*. Single-gesture bouts have zero duration and bouts can straddle phase boundaries, so *n/n_b* is generally not 1. Defining a residual *ρ = r/(s·w)* gives the exact identity log r = log s + log w + log ρ, so phase differences decompose additively on the log scale with no approximation.
- Taking the late-minus-early difference within each meal removes meal-level factors; a participant random intercept handles clustering of meals within people.
- The share of the total change explained by a component, mean(Δcomponent) / mean(Δtotal), is a ratio estimator. Its uncertainty is obtained by resampling top-level clusters (participants) (Davison & Hinkley 1997, on bootstrapping clustered data). The ratio is unstable if the total change is near zero; this must be checked when interpreting.

## Conclusion / decision
- Per meal × phase: log r, log s, log w, log ρ. Meals with zero gestures or no timed bout in either phase are dropped from that comparison (count reported).
- For late vs early and middle vs early: Gaussian LMM `Δcomponent ~ 1 + (1 | participant)` per component, giving the mean log ratio and its exp() with 95 % Wald CI; share of total = ratio of mean differences with a participant-cluster bootstrap percentile CI (B = 2000, seeded).
- "Driver" = component with the largest absolute share of the late-vs-early change (written to `run_info.json`). A descriptive table of bout structure by phase (bouts, median duration, gestures per bout, share of single-gesture bouts) accompanies it.
- The identity is checked numerically (max error < 1e-8).

## Sources
- Davis JD, Smith GP (1992). Analysis of the microstructure of the rhythmic tongue movements of rats ingesting maltose and sucrose solutions. *Behav Neurosci* 106(1):217–228. doi:10.1037/0735-7044.106.1.217
- Sibly RM, Nott HMR, Fletcher DJ (1990). Splitting behaviour into bouts. *Anim Behav* 39(1):63–69.
- Tolkamp BJ, Kyriazakis I (1999). To split behaviour into bouts, log-transform the intervals. *Anim Behav* 57(4):807–817.
- Davison AC, Hinkley DV (1997). *Bootstrap Methods and Their Application*. Cambridge University Press.
- Note: references are cited from the author's knowledge; DOIs were not re-checked online in this session (unverified).
