# Does a per-person rescaling of the signal rate improve agreement, and how to test it without leakage?

**Date:** 2026-12-02 · **Step:** 07_rq5_rate · **Status:** answered

## Question
Wrist-motion intake counters may have person-specific counting error (unverified context: Scisco et al. 2014 report that bite counts track intake in free living, with between-person variation). If a user logs a few meals with counts, a person-specific correction could reduce the error. How should it be estimated and evaluated?

## Findings
- Counted meals per participant in the raw diary (checked with pandas on `wimid_preprocessed/diary_clean.parquet`, 2026-12-02): P05 39, P02 10, P06 8, P09 6, P04 3, P01/P03/P08/P11 2, P10 1, P07 0. A per-person slope + intercept needs several meals; a single multiplicative factor needs one.
- A multiplicative factor is the natural model when the error is a constant ratio (see repeated-measures-bland-altman.md): log r_cal = log r_sig + mean over the person's other meals of (log r_diary − log r_sig).
- Evaluating on the meals used for fitting overstates the gain; leave-one-meal-out (LOMO) within person estimates the out-of-sample error (Stone 1974).
- Comparators: (a) uncalibrated signal, (b) population calibration fitted LOPO (one factor from the other participants), (c) personal calibration. The difference between (b) and (c) isolates the value of personal data.

## Conclusion / decision
- Primary personal calibration: LOMO multiplicative factor (log-scale offset) from the person's other counted meals; if the person has no other counted meal, fall back to the LOPO population factor (such meals are counted and reported).
- Secondary: LOMO linear rescaling r_cal = a + b · r_sig on the raw scale when the person has ≥ 3 other meals, else the multiplicative factor. Calibrated rates ≤ 0 are floored at 0.1 intakes/min for the log scale (count reported).
- Reported for (a), (b), (c) and the linear variant: median absolute log ratio, RMSE on log rate, log bias, and the log-rate skill score vs the duration-only baseline with participant-cluster bootstrap CIs.
- Caveat: participants with ≤ 2 counted meals contribute almost no information; any gain is driven by the few participants with many meals.

## Sources
- Scisco JL, Muth ER, Hoover AW. Examining the utility of a bite-count-based measure of eating activity in free-living human beings. *J Acad Nutr Diet* 2014;114(3):464–469. doi:10.1016/j.jand.2013.09.017 (unverified: cited from memory as background only; it does not drive the method choice)
- Stone M. Cross-validatory choice and assessment of statistical predictions. *J R Stat Soc B* 1974;36(2):111–147. doi:10.1111/j.2517-6161.1974.tb00994.x
- WIMID food diary (Zenodo record; Stankoski et al. 2021, *Sensors*), via `wimid_preprocessed/diary_clean.parquet`.
