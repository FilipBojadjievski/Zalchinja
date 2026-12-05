# Person-mean centering of utensil indicators

**Date:** 2026-12-02 · **Step:** 03_derived_tables · **Status:** answered

## Question
Stage 06 (RQ3) at the time of writing, now stage 05 (RQ1, former RQ3; renumbered 2026-12-05), fits a within-between model of utensil effects. Step 03 provides `p_*` (person means of `uses_*`) and `w_*` (deviations from them). Over which meals should the person mean be taken, and how are the indicators coded?

## Findings
- In multilevel models, splitting a level-1 predictor into its cluster mean and the deviation from it (centering within cluster) separates the within-person from the between-person effect; the uncentered predictor estimates a blend of the two when they differ (Enders & Tofighi 2007; Bell & Jones 2015, "within-between" random-effects model).
- The cluster mean describes the person, so we compute it from all of that person's observed predictor values, not only meals with an observed outcome; otherwise the between component would change with the outcome's missingness pattern (84 of 159 meals have no diary count). This argument is our own reasoning, not a quoted recommendation from the sources.
- `uses_hand/fork/spoon/chopsticks` are booleans in `diary_clean`, and a meal can use several (`utensil = mixed`), so the four indicators are not mutually exclusive.

## Conclusion / decision
`p_x` = mean of `uses_x` (as 0/1) over **all** diary meals of the participant; `w_x = uses_x - p_x`. All four utensil types are provided; the utensil stage (now stage 05, RQ1) chooses the reference coding. Check: `w_x` sums to 0 within each participant.

## Sources
- Enders CK, Tofighi D. Centering predictor variables in cross-sectional multilevel models: a new look at an old issue. *Psychological Methods* 2007; 12(2): 121-138. (citation from memory: unverified)
- Bell A, Jones K. Explaining fixed effects: random effects modeling of time-series cross-sectional and panel data. *Political Science Research and Methods* 2015; 3(1): 133-153. (citation from memory: unverified)
