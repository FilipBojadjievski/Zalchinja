# Which ICC form and which concordance statistic for signal vs diary rate?

**Date:** 2026-12-02 · **Step:** 07_rq5_rate · **Status:** answered

## Question
The plan asks for "ICC(A,1) and CCC with bootstrap CIs". Which ICC model, how to compute it, and on which scale?

## Findings
- McGraw & Wong (1996) define ICC(A,1) for the two-way model (subjects × raters), absolute agreement, single measure: ICC(A,1) = (MS_R − MS_E) / (MS_R + (k − 1) MS_E + (k/n)(MS_C − MS_E)), with MS_R for rows (subjects = meals), MS_C for columns (raters = methods), MS_E residual, k raters, n subjects. It penalises systematic differences between methods, which a consistency ICC ignores. Shrout & Fleiss (1979) call the random-raters version ICC(2,1); the point-estimate formula is the same for fixed and random raters (McGraw & Wong 1996).
- Koo & Li (2016) recommend the two-way, absolute-agreement, single-measure form when the question is whether different methods give the same value, and stress that the chosen form must be reported (also GRRAS item 9, Kottner et al. 2011).
- `irr::icc(ratings, model = "twoway", type = "agreement", unit = "single")` computes the same statistic, with an F-based CI that assumes independent subjects.
- Lin's CCC (Lin 1989): ρ_c = 2 s_xy / (s_x² + s_y² + (x̄ − ȳ)²) with moments using denominator n. It equals Pearson r times a bias-correction factor C_b. For two methods ICC(A,1) and CCC are numerically close (Carrasco & Jover 2003 show the CCC is an ICC under a two-way variance-components model).
- Both statistics depend on the between-meal spread of true rates: a homogeneous sample gives low values even with small absolute error. They are reported next to the LoA, not instead of them (Bland & Altman 1999).
- Meals are clustered in participants; the F-based and Lin's asymptotic CIs ignore this. A participant-cluster bootstrap is used (cluster-bootstrap.md).

## Conclusion / decision
- ICC(A,1) is computed in closed form (`rq5_icc_a1()`), meals as subjects and {diary, signal} as k = 2 raters; the notebook checks it against `irr::icc`.
- CCC is computed in closed form (`rq5_ccc()`), with optional weights (weighted moments) for the "down-weight" rounding decision. ICC stays unweighted (noted in the output).
- Headline scale: raw rate (intakes/min), because ICC/CCC are interpreted on the measurement scale; log-scale values are in `agreement.csv`.
- CIs: participant-cluster percentile bootstrap.

## Sources
- McGraw KO, Wong SP. Forming inferences about some intraclass correlation coefficients. *Psychol Methods* 1996;1(1):30–46. doi:10.1037/1082-989X.1.1.30
- Shrout PE, Fleiss JL. Intraclass correlations: uses in assessing rater reliability. *Psychol Bull* 1979;86(2):420–428. doi:10.1037/0033-2909.86.2.420
- Koo TK, Li MY. A guideline of selecting and reporting intraclass correlation coefficients for reliability research. *J Chiropr Med* 2016;15(2):155–163. doi:10.1016/j.jcm.2016.02.012
- Lin LI-K. A concordance correlation coefficient to evaluate reproducibility. *Biometrics* 1989;45(1):255–268. doi:10.2307/2532051
- Carrasco JL, Jover L. Estimating the generalized concordance correlation coefficient through variance components. *Biometrics* 2003;59(4):849–858. doi:10.1111/j.0006-341X.2003.00099.x
- Bland JM, Altman DG. Measuring agreement in method comparison studies. *Stat Methods Med Res* 1999;8(2):135–160. doi:10.1177/096228029900800204
- Kottner J, Audigé L, Brorson S, et al. Guidelines for Reporting Reliability and Agreement Studies (GRRAS) were proposed. *J Clin Epidemiol* 2011;64(1):96–106. doi:10.1016/j.jclinepi.2010.03.002
- Gamer M, Lemon J, Fellows I, Singh P. irr: Various Coefficients of Interrater Reliability and Agreement. R package (CRAN), function `icc`.
- Note: DOIs not re-checked online in this session (unverified).
