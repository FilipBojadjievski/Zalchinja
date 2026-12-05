# How should heaping of self-reported intake counts be measured and tested?

**Date:** 2026-12-02 · **Step:** 04_rq2_diary · **Status:** answered

## Question
Participants who counted their bites may have rounded to "nice" numbers. The plan asks for heaping indices (share of multiples of 5/10 vs expected; a Whipple/Myers-type index) and a χ² test of the last digit with a Monte-Carlo p-value. Demographic heaping indices were built for ages; they must be adapted to bite counts (75 values, range 6–92, right-skewed).

## Findings
- **Whipple's index** (demography) = 100 × (number reporting ages ending in 0 or 5 within 23–62) / (⅕ × total in 23–62). 100 = no preference, 500 = all reports on 0/5. The range 23–62 is chosen so that every multiple of 5 sits in a full block of 5 consecutive values, which makes the expected share ≈ 1/5 under a locally smooth distribution (Shryock & Siegel 1976; United Nations demographic manuals; Spoorenberg 2007).
- **Myers' blended index** measures the preference for each terminal digit 0–9; it blends counts from different starting ages to remove the bias that a declining distribution gives to low digits; the summary is ½ Σ_d |%_d − 10|, range 0 (no preference) to 90 (all reports on one digit) (Myers 1940; Shryock & Siegel 1976).
- **Bite counts differ from ages:** they start low (min 6) and are right-skewed, so a raw comparison with a uniform last-digit distribution is slightly biased toward low digits. Two mitigations: (a) Whipple-type blocks centred on each multiple, so a local linear trend cancels inside every block; (b) a second last-digit reference computed from a smooth fitted distribution (here a zero-truncated negative binomial, method-of-moments fit) instead of the uniform one.
- **Exact tests:** the number of multiples of 5 among n counts in complete blocks is Binomial(n, 1/5) under no heaping; a one-sided exact binomial test and a Clopper–Pearson CI (scaled by 100 × 5) follow directly (Clopper & Pearson 1934; `stats::binom.test`).
- **Monte-Carlo χ² p-values:** with n = 75 and 10 cells, expected counts are 7.5 per cell (and smaller under the NB reference for some digits), so the χ² approximation may be poor; `stats::chisq.test(x, p = ..., simulate.p.value = TRUE, B = ...)` computes the p-value by simulation from the multinomial null, valid for any cell size (R documentation for `chisq.test`; Hope 1968 for Monte-Carlo tests).
- **Descriptive check (diary_clean, 2026-12-02):** 23/75 counted meals are multiples of 5 (expected ≈ 15), 9/75 multiples of 10 (expected ≈ 7.5).

## Conclusion / decision
- `heap_whipple5`: 100 × 5 × share of multiples of 5 among counts in blocks [5k − 2, 5k + 2], k ≥ 1 (all counts ≥ 3); exact one-sided binomial p vs 0.2; CI = Clopper–Pearson × 500. **This test drives the heaping part of the `rounded_counts` decision** ([rq2-decision-rules.md](rq2-decision-rules.md)).
- `heap_whipple10`: same for multiples of 10 with blocks [10k − 5, 10k + 4], k ≥ 1 (counts ≥ 5).
- `heap_myers_lastdigit`: unblended Myers-type index ½ Σ|%_d − 10| (blending is not possible with 75 values; documented as "Myers-type"), p from the Monte-Carlo χ² vs uniform (B = 10 000, seed `RQ2_SEED`).
- Sensitivity: Monte-Carlo χ² vs the zero-truncated NB last-digit reference.
- Per-participant shares of multiples of 5/10 are reported descriptively (`heaping_by_participant.csv`).

## Sources
- Myers, R. J. (1940). Errors and bias in the reporting of ages in census data. *Transactions of the Actuarial Society of America* 41, 395–415.
- Shryock, H. S., & Siegel, J. S. (1976). *The Methods and Materials of Demography* (condensed ed. by E. G. Stockwell). Academic Press. (Whipple and Myers indices.)
- Spoorenberg, T. (2007). Quality of age reporting: extension and application of the modified Whipple's index. *Population* 62(4), 729–741.
- Clopper, C. J., & Pearson, E. S. (1934). The use of confidence or fiducial limits illustrated in the case of the binomial. *Biometrika* 26(4), 404–413. doi:10.1093/biomet/26.4.404
- Hope, A. C. A. (1968). A simplified Monte Carlo significance test procedure. *JRSS B* 30(3), 582–598.
- R Core Team, `stats::chisq.test` and `stats::binom.test` documentation, R 4.5.0.
- Dataset facts: `wimid_preprocessed/diary_clean.parquet` (pandas check, 2026-12-02).

Note: bibliographic details are given from the agent's knowledge and were not re-checked online in this session.
