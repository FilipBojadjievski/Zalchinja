# How to get confidence intervals when meals are clustered in few participants?

**Date:** 2026-12-02 · **Step:** 07_rq5_rate · **Status:** answered

## Question
After removing the calibration participants, the RQ5 set has roughly 6–9 participants with very unequal meal counts. How should CIs for bias, LoA, ICC, CCC, skill and Deming slope be computed?

## Findings
- For two-stage (clustered) data, resampling whole clusters with replacement and keeping all units in a drawn cluster captures the within-cluster correlation; resampling single units ignores it (Davison & Hinkley 1997, §3.8; Field & Welsh 2007).
- With few clusters the cluster bootstrap is approximate and percentile intervals can be too narrow (Field & Welsh 2007; Cameron, Gelbach & Miller 2008 for the analogous problem with clustered regression errors). Results must be read with that in mind.
- When a participant is drawn more than once, each copy must be treated as a separate cluster (new ID); otherwise the copies merge into one larger cluster and the variance components are wrong.
- Statistics that need ≥ 2 clusters (B&A variance components) or a variance > 0 can fail on a replicate; such replicates are dropped and their share reported.

## Conclusion / decision
- `rq5_boot()` in `R/headline.R` resamples participants with replacement, relabels copies, recomputes every statistic and returns percentile 95% CIs (B = 2000 in the notebook, default 1000 in `headline_fit_rq5`, variant key `n_boot`). For the LOPO baseline inside a replicate, all copies of the held-out original participant are left out together, so no copy of the test participant is in the training set.
- The share of failed replicates is reported; CIs are labelled approximate because of the small number of clusters.
- The seed is fixed per call with a local RNG state that is restored afterwards, so `headline_fit_rq5` is reproducible and does not change the caller's RNG stream.

## Sources
- Davison AC, Hinkley DV. *Bootstrap Methods and Their Application*. Cambridge University Press, 1997, §3.8.
- Field CA, Welsh AH. Bootstrapping clustered data. *J R Stat Soc B* 2007;69(3):369–390. doi:10.1111/j.1467-9868.2007.00593.x
- Cameron AC, Gelbach JB, Miller DL. Bootstrap-based improvements for inference with clustered errors. *Rev Econ Stat* 2008;90(3):414–427. doi:10.1162/rest.90.3.414
- Note: DOIs not re-checked online in this session (unverified).
