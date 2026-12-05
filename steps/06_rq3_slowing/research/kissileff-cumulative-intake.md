# How to fit per-meal Kissileff cumulative-intake curves to gesture data?

**Date:** 2026-12-02 · **Step:** 06_rq3_slowing · **Status:** answered

## Question
The plan asks for "per-meal Kissileff fits". The original method uses cumulative grams from a weighing scale (Universal Eating Monitor); we have gesture timestamps. What is fitted, with which parameterisation, and how is it summarised across meals?

## Findings
- Kissileff, Thornton & Becker (1982) showed that cumulative intake over a meal is well described by a quadratic *y = a + b·t + c·t²*. *b* is the initial eating rate and *c* the change in rate (deceleration when *c* < 0); the instantaneous rate is *b + 2ct*.
- Many later studies drop the intercept, because intake is 0 at meal start (*y = b·t + c·t²*), and classify eaters as decelerated (negative *c*) or linear (Westerterp-Plantenga 2000, review; Zandian et al. 2009).
- Bite counts are an accepted intake proxy in meal microstructure, including wrist-motion bite counters (Dong et al. 2012). The cumulative count of detected gestures (gesture *i* gives *C = i*) is the gesture analogue of the cumulative intake curve. WIMID defines an intake as a hand-to-mouth gesture (README).
- Raw *c* (gestures/min²) scales with meal length and size, so it is not comparable across meals. Normalising time by meal duration (τ = t/D) and count by the meal total (C/N) gives a dimensionless *c′* (with b′ + c′ ≈ 1).
- Points on a cumulative curve are serially dependent, so per-meal OLS standard errors are too small. Inference should be on the between-meal distribution of coefficients (two-stage approach).

## Conclusion / decision
- Per meal with ≥ 10 gestures: (1) through the origin, *C = b·t + c·t²* (t in min), primary raw coefficients; (2) free intercept; (3) normalised *C/N = b′τ + c′τ²*.
- Descriptive label per meal: decelerated / accelerated if the quadratic improves AIC over the linear-through-origin fit by more than 2 and *c′* < 0 / > 0; otherwise linear.
- Across meals: distribution of *c* and *c′* (median, IQR, share negative); Gaussian LMM `c′ ~ 1 + (1|participant)` for the mean deceleration, and `c′ ~ log_duration_c + utensil + (1|participant)`. Per-meal SEs are not used.
- The 10-gesture floor is a pragmatic guard against unstable quadratics; it is written to `run_info.json`.

## Sources
- Kissileff HR, Thornton J, Becker E (1982). A quadratic equation adequately describes the cumulative food intake curve in man. *Appetite* 3(3):255–272. doi:10.1016/S0195-6663(82)80022-6
- Kissileff HR, Klingsberg G, Van Itallie TB (1980). Universal eating monitor for continuous recording of solid or liquid consumption in man. *Am J Physiol* 238(1):R14–R22.
- Westerterp-Plantenga MS (2000). Eating behavior in humans, characterized by cumulative food intake curves: a review. *Neurosci Biobehav Rev* 24(2):239–248. doi:10.1016/S0149-7634(99)00076-7
- Zandian M, Ioakimidis I, Bergh C, Södersten P (2009). Decelerated and linear eaters: effect of eating rate on food intake and satiety. *Physiol Behav* 96(2):270–275. doi:10.1016/j.physbeh.2008.10.011
- Dong Y, Hoover A, Scisco J, Muth E (2012). A new method for measuring meal intake in humans via automated wrist motion tracking. *Appl Psychophysiol Biofeedback* 37(3):205–215. doi:10.1007/s10484-012-9194-1
- WIMID README (project root `README.md`), definition of a dietary intake.
- Note: references are cited from the author's knowledge; DOIs were not re-checked online in this session (unverified).
