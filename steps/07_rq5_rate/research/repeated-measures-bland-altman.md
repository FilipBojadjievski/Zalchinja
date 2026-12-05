# How should Bland–Altman limits of agreement handle several meals per participant?

**Date:** 2026-12-02 · **Step:** 07_rq5_rate · **Status:** answered

## Question
RQ5 compares signal-based eating rate with diary rate on counted meals. Participants contribute very different numbers of meals (in the raw diary P05 has 39 of the 75 counted meals). The classical Bland–Altman LoA (bias ± 1.96 SD of differences) assume independent pairs. Which LoA method accounts for the clustering, and on which scale?

## Findings
- Classical LoA: bias = mean difference, LoA = bias ± 1.96 SD of differences, for independent pairs (Bland & Altman 1986).
- With several pairs per subject where the true value varies between pairs, Bland & Altman (2007, §5) split the variance of the differences into between-subject and within-subject components with a one-way ANOVA on the differences: σ²_w = MS_within, σ²_b = (MS_between − MS_within) / D with D = (n² − Σ m_i²) / ((k − 1) n) for k subjects with m_i pairs and n pairs in total (σ²_b set to 0 if negative). The SD for the LoA is √(σ²_b + σ²_w). Treating clustered differences as independent underestimates the SD when σ²_b > 0 (Bland & Altman 2007).
- The same quantities come from a random-intercept linear mixed model d_ij = μ + u_i + e_ij fitted with REML: bias = μ, LoA = μ ± 1.96 √(σ²_u + σ²_e) (Parker et al. 2016; Carstensen, Simpson & Gurrin 2008 give the general replicate-measurement model). The mixed model accepts observation weights (needed for the RQ2 "down-weight" decision). Note that the B&A 2007 bias is the plain mean of all differences, while the mixed-model μ is a GLS mean that weights participants more equally; the two can differ when participants have very unequal meal counts.
- Log scale: when the differences grow with the magnitude, Bland & Altman (1986; 1999 §3.1) recommend log-transforming both methods; the back-transformed bias and LoA are ratios (signal/diary). Eating-rate errors from gesture over- or under-detection are expected to be multiplicative, so the log scale fits better. Proportional bias is checked by regressing the difference on the mean (Bland & Altman 1999, §3.2).
- Bland & Altman (2007) give approximate CIs for the LoA; with clustering and unequal m_i a participant-cluster bootstrap is simpler and does not assume normal variance components (see cluster-bootstrap.md).

## Conclusion / decision
- `rq5_ba_rm()` in `R/headline.R` implements the B&A 2007 closed form (unweighted) and switches to the `lme4` random-intercept model when the weights are not all equal.
- The notebook also fits the mixed model for the unweighted case and compares the SDs and LoA (STEP.md check).
- Both scales are reported; headline bias/LoA are on the log scale, back-transformed to ratios. Raw-scale LoA are in `agreement.csv` and `fig_ba_raw.png`.
- CIs: participant-cluster percentile bootstrap.

## Sources
- Bland JM, Altman DG. Statistical methods for assessing agreement between two methods of clinical measurement. *Lancet* 1986;1(8476):307–310. doi:10.1016/S0140-6736(86)90837-8
- Bland JM, Altman DG. Measuring agreement in method comparison studies. *Stat Methods Med Res* 1999;8(2):135–160. doi:10.1177/096228029900800204
- Bland JM, Altman DG. Agreement between methods of measurement with multiple observations per individual. *J Biopharm Stat* 2007;17(4):571–582. doi:10.1080/10543400701329422
- Parker RA, Weir CJ, Rubio N, et al. Application of mixed effects limits of agreement in the presence of multiple sources of variability: exemplar from the comparison of several devices to measure respiratory rate in COPD patients. *PLoS ONE* 2016;11(12):e0168321. doi:10.1371/journal.pone.0168321
- Carstensen B, Simpson J, Gurrin LC. Statistical models for assessing agreement in method comparison studies with replicate measurements. *Int J Biostat* 2008;4(1):Article 16. doi:10.2202/1557-4679.1107
- Bates D, Mächler M, Bolker B, Walker S. Fitting linear mixed-effects models using lme4. *J Stat Softw* 2015;67(1):1–48. doi:10.18637/jss.v067.i01
- Note: references and DOIs are given from the literature as known to the author and were not re-checked online in this session (unverified DOIs).
