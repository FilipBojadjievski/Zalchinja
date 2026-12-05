# How to test whether eating-window detection is biased by utensil?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged. The consumers of `rq2_utensil_bias.csv` are now RQ1 (step 05) and RQ3 (step 06); before the rework they were steps 06–08 (former RQ3, RQ5, RQ6).

## Question
Steps 05 (RQ1) and 06 (RQ3) read `rq2_utensil_bias.csv` to decide whether signal-based outcomes need utensil caveats. How should per-utensil detection recall, its CI and the bias flag be defined, and how should the feature × utensil models look?

## Findings
- Recall (sensitivity) at a fixed threshold depends on the threshold; to avoid optimism, the threshold must come from training data only. Youden's J = sensitivity + specificity − 1 is a standard prevalence-free criterion for choosing it (Youden 1950).
- Choosing the threshold on in-sample training predictions is optimistic; out-of-fold predictions from an inner, subject-wise CV are an honest substitute (Varma & Simon 2006 make the same argument for any tuned quantity).
- Utensil is a meal-level attribute (`diary_clean.utensil`: hand 69 / fork 42 / mixed 39 / spoon 9 meals; `steps/INTERFACES.md`), and utensil use differs between participants. Window-level recall per utensil is therefore partly a between-participant comparison, and its uncertainty must be resampled at participant level (cluster-bootstrap.md). Spoon has only 9 meals, so its CI will be wide.
- The flag rule is fixed by INTERFACES: `bias_flag = True` if the utensil's recall CI excludes the pooled recall, or recall < 0.8 × pooled recall.

## Conclusion / decision
- In each outer LOSO fold: inner `GroupKFold(5)` out-of-fold predictions on the training participants (best hyperparameters) → threshold = argmax Youden J → applied to the held-out participant's eating windows.
- Per utensil: recall = Σ TP / Σ eating windows over held-out participants; CI = participant-bootstrap percentile (B = 2000; draws in which the utensil is absent are dropped); `n_windows`, `n_participants`; pooled recall over all eating windows; `bias_flag` per the INTERFACES rule.
- Also saved: per participant × utensil recall (`rq2_utensil_recall_by_participant.csv`), so readers can see whether a low recall comes from one person.
- Feature × utensil models: within eating windows (thinned), per feature `z ~ C(utensil, Treatment("hand")) + (1 | participant)` (statsmodels MixedLM, REML); joint Wald χ² test of the utensil terms; BH across the 18 features. Output `rq2_feature_utensil.csv`. Random utensil slopes are not identifiable with 11 participants, most of whom use only some utensils.

## Sources
- Youden WJ. Index for rating diagnostic tests. *Cancer* 1950;3(1):32–35. doi:10.1002/1097-0142(1950)3:1<32::AID-CNCR2820030106>3.0.CO;2-3
- Varma S, Simon R. Bias in error estimation when using cross-validation for model selection. *BMC Bioinformatics* 2006;7:91. doi:10.1186/1471-2105-7-91
- `steps/INTERFACES.md` (bias-flag rule; utensil counts from `diary_clean`).
- Benjamini Y, Hochberg Y. *J R Stat Soc B* 1995;57(1):289–300.
- Note: citations are from memory; not re-checked online in this session (unverified).
