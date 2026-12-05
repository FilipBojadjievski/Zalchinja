# How should rounding (heaping) of self-reported intake counts be measured and tested?

**Date:** 2026-12-02 (updated 2026-12-05) · **Step:** 05_rq1_utensil (count-quality pre-step) · **Status:** answered

> **2026-12-05 move note.** This file was written for the former step 04 (former RQ2, diary reliability; removed in the 2026-12-05 rework) and moved here, because the rounding check now runs as the count-quality pre-step of RQ1 (`wimid_pipeline_plan.md` §7, Stage 05). It was trimmed to what the pre-step uses: share of multiples of 5 and 10, and the χ² test of last-digit uniformity. The NB-reference χ² sensitivity test and the per-participant heaping table were dropped. Heaping of meal start times was never part of this file and is out of scope. Original: git commit `0ff2c9b`, `steps/04_rq2_diary/research/heaping-indices.md`.

## Question
Participants who counted their bites may have rounded to "nice" numbers. The plan (§7, Stage 05) asks for the share of counts that are multiples of 5 and 10 and a χ² test of last-digit uniformity (`count_last_digit`) on the 75 counted meals. Demographic heaping measures were built for ages; they must be adapted to bite counts (75 values, range 6–92, right-skewed), and one test must be chosen to drive the `rounded_counts` decision.

## Findings
- **Whipple's index** (demography) = 100 × (number reporting ages ending in 0 or 5 within 23–62) / (⅕ × total in 23–62). 100 = no preference, 500 = all reports on 0/5. The range is chosen so that every multiple of 5 sits in a full block of 5 consecutive values, which makes the expected share ≈ 1/5 under a locally smooth distribution (Shryock & Siegel 1976; Spoorenberg 2007).
- **Myers-type last-digit index** summarises the preference for each terminal digit 0–9 as ½ Σ_d |%_d − 10|, range 0 (no preference) to 90 (all reports on one digit) (Myers 1940; Shryock & Siegel 1976). Myers' blending over starting values is not possible with 75 values, so only the unblended form is used.
- **Bite counts differ from ages:** they start low (min 6) and are right-skewed, so a raw comparison with a uniform last-digit distribution is slightly biased toward low digits. Whipple-type blocks centred on each multiple cancel a local linear trend inside every block, so the block-based share test is less affected than the uniform last-digit χ².
- **Exact tests:** the number of multiples of 5 among n counts in complete blocks is Binomial(n, 1/5) under no heaping; a one-sided exact binomial test and a Clopper–Pearson CI follow directly (Clopper & Pearson 1934; `stats::binom.test`). The same holds for multiples of 10 with p = 1/10.
- **Monte-Carlo χ² p-values:** with n = 75 and 10 cells, expected counts are 7.5 per cell, so the χ² approximation may be poor; `stats::chisq.test(x, p = ..., simulate.p.value = TRUE, B = ...)` computes the p-value by simulation from the multinomial null, valid for any cell size (R documentation for `chisq.test`; Hope 1968 for Monte-Carlo tests).
- **Descriptive check (diary_clean, 2026-12-02):** 23/75 counted meals are multiples of 5 (expected ≈ 15), 9/75 multiples of 10 (expected ≈ 7.5).

## Conclusion / decision
Implemented in `R/count_quality.R::rq1_cq_rounding()`; written to `outputs/count_rounding.csv` (and the digit table to `outputs/count_last_digit.csv`).
- `share_mult5`: share of multiples of 5 among counts in blocks [5k − 2, 5k + 2], k ≥ 1 (all counts ≥ 3); exact one-sided binomial p vs 0.2; Clopper–Pearson CI for the share; Whipple-type index = 500 × share. **This test drives the `rounded_counts` decision** ([count-quality-decision-rules.md](count-quality-decision-rules.md)). The raw share over all counted meals (from the stage-01 flag `count_mult5`) is reported alongside.
- `share_mult10`: same for multiples of 10 with blocks [10k − 5, 10k + 4], k ≥ 1 (counts ≥ 5); descriptive.
- `last_digit_chisq_uniform`: χ² of `count_last_digit` vs uniform, Monte-Carlo p (B = 10 000, seed = step seed); the Myers-type index is reported with it. Descriptive (the uniform reference is biased for skewed counts, see Findings). If `count_last_digit` disagrees with `intake_count %% 10`, the notebook prints the number of disagreements.

## Sources
- Myers, R. J. (1940). Errors and bias in the reporting of ages in census data. *Transactions of the Actuarial Society of America* 41, 395–415.
- Shryock, H. S., & Siegel, J. S. (1976). *The Methods and Materials of Demography* (condensed ed. by E. G. Stockwell). Academic Press. (Whipple and Myers indices.)
- Spoorenberg, T. (2007). Quality of age reporting: extension and application of the modified Whipple's index. *Population* 62(4), 729–741.
- Clopper, C. J., & Pearson, E. S. (1934). The use of confidence or fiducial limits illustrated in the case of the binomial. *Biometrika* 26(4), 404–413. doi:10.1093/biomet/26.4.404
- Hope, A. C. A. (1968). A simplified Monte Carlo significance test procedure. *JRSS B* 30(3), 582–598.
- R Core Team, `stats::chisq.test` and `stats::binom.test` documentation, R 4.5.0.
- `wimid_pipeline_plan.md` §7, Stage 05 (2026-12-05 version).
- Dataset facts: `wimid_preprocessed/diary_clean.parquet` (pandas check, 2026-12-02).

Note: bibliographic details are given from the agent's knowledge and were not re-checked online.
