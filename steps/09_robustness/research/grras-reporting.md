# What should the RQ2/RQ5 agreement reporting contain?

**Date:** 2026-12-02 · **Step:** 09_robustness · **Status:** answered

## Question
Plan §8.5 asks for the GRRAS checklist to be used for the RQ2 (diary vs signal counts) and RQ5 (signal rate vs diary rate) agreement reporting. We need the item list to build `outputs/grras_checklist.md`.

## Findings
- GRRAS (Guidelines for Reporting Reliability and Agreement Studies) was developed by an expert group and has 15 items grouped by manuscript section: title/abstract (1), introduction (2–5), methods (6–10), results (11–13), discussion (14), auxiliary material (15) (Kottner et al. 2011, Table 1).
- Items, paraphrased from Kottner et al. 2011, Table 1 (**wording paraphrased from memory, unverified: check against the paper before submission**):
  1. Identify in title or abstract that inter-/intra-rater reliability or agreement was investigated.
  2. Name and describe the measurement device/instrument of interest.
  3. Specify the subject population of interest.
  4. Specify the rater population of interest (if applicable).
  5. Describe what is already known and give a rationale for the study.
  6. Explain how the sample size was chosen; state the number of raters, subjects/objects and replicate observations.
  7. Describe the sampling method.
  8. Describe the measurement/rating process (time interval between measurements, availability of information, blinding).
  9. State whether measurements/ratings were conducted independently.
  10. Describe the statistical analysis.
  11. State the actual numbers of raters, subjects/objects and replicate observations included.
  12. Describe the sample characteristics of raters and subjects.
  13. Report estimates of reliability and agreement including measures of statistical uncertainty.
  14. Discuss the practical relevance of the results.
  15. Provide detailed results if possible (e.g. online).
- GRRAS distinguishes reliability (ability to tell subjects apart, e.g. ICC) from agreement (closeness of scores, e.g. Bland–Altman limits) and asks for both to be named as such (Kottner et al. 2011).

## Conclusion / decision
`outputs/grras_checklist.md` is generated as a template with the 15 items and two columns (RQ2, RQ5) to be filled in with where each item is reported. "Raters" here are the two measurement methods (self-reported diary count, signal-detected gesture count/rate); subjects are meals nested in participants (replicate observations = several meals per participant).

## Sources
- Kottner J, Audigé L, Brorson S, Donner A, Gajewski BJ, Hróbjartsson A, Roberts C, Shoukri M, Streiner DL. Guidelines for Reporting Reliability and Agreement Studies (GRRAS) were proposed. *Journal of Clinical Epidemiology*. 2011;64(1):96–106. https://doi.org/10.1016/j.jclinepi.2010.03.002
