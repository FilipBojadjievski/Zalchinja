# How to define eating bouts from gesture times, and per-phase bout measures

**Date:** 2026-12-02 · **Step:** 03_derived_tables · **Status:** answered

## Question
RQ3 (former RQ6; renumbered 2026-12-05) decomposes within-meal slowing into "fewer/shorter bouts" vs "slower eating within bouts". Step 03 must build `bouts.parquet` and the per-meal × phase table `bouts_phase.parquet` (`time_in_bouts_s`, `time_in_bouts_share`, `within_bout_rate_pm`). We need (a) the bout criterion, (b) how to treat single-gesture bouts, (c) how to split bout time across meal thirds.

## Findings
- Splitting behaviour into bouts with a single inter-event-interval criterion is the standard approach in ethology: intervals shorter than the criterion are within-bout, longer ones separate bouts. The criterion is usually set at the break between two interval populations, on a log-survivorship plot or a histogram of log intervals (Sibly, Nott & Fletcher 1990; Tolkamp & Kyriazakis 1999, who recommend log-transforming the intervals). Plan §5.6 follows this: `BOUT_GAP_S` is set at the valley of the log inter-gesture-interval histogram (default 30 s) in step 02.
- In ingestive microstructure, licks are grouped into bursts/clusters by a pause criterion, and the number of bursts and the rate within bursts are analysed separately (Davis & Smith 1992; Spector, Klumpp & Kaplan 1998). The same decomposition is applied here to hand-to-mouth gestures.
- Wrist-motion bite counting treats each detected wrist-roll/hand-to-mouth gesture as an intake event (Dong et al. 2012), so the gesture series is the event series that bouts are built from.
- `steps/INTERFACES.md` fixes the rule: `bout_id = <meal_id>|<k>`, new bout when the interval from the previous gesture is >= `BOUT_GAP_S`; `bouts` has `start_ms, end_ms, duration_s, n_gestures, phase` (phase of the bout midpoint).

## Conclusion / decision
- **Criterion:** consecutive gestures with `igi_s < BOUT_GAP_S` are in the same bout; `igi_s >= BOUT_GAP_S` starts a new bout. `k` counts from 1 within each meal. The censored last interval (to meal end) never starts a bout.
- **Single-gesture bouts are kept** (INTERFACES assigns a `bout_id` to every gesture): `start_ms = end_ms`, `duration_s = 0`. Downstream analyses can filter on `n_gestures >= 2`. Keeping them makes the per-meal sum of `bouts.n_gestures` equal the meal's gesture count.
- **Bout span** = first to last gesture of the bout, `duration_s = (end_ms - start_ms)/1000`, which equals the sum of its within-bout intervals.
- **Per-phase bout time:** each within-bout interval `[t_i, t_{i+1}]` is clipped to the phase interval; `time_in_bouts_s` is the sum of the clipped lengths, so a bout that crosses a third boundary is split between phases and `time_in_bouts_share = time_in_bouts_s / phase_dur_s` stays in [0, 1].
- **Within-bout rate:** `within_bout_rate_pm = 60 * sum(clipped_i / igi_i) / time_in_bouts_s`, i.e. the number of within-bout gesture cycles (allocated to phases in proportion to time) per minute of bout time. For a bout fully inside one phase this is `60 * (n_gestures - 1) / duration_s`, the usual within-burst rate. NA when `time_in_bouts_s = 0`.
- `bouts_phase.n_gestures` counts all gestures (in single- or multi-gesture bouts) whose own `phase` is that third, so it sums to the meal's gesture count.

## Sources
- Sibly RM, Nott HMR, Fletcher DJ. Splitting behaviour into bouts. *Animal Behaviour* 1990; 39(1): 63-69. (citation from memory, not re-checked in this session: unverified)
- Tolkamp BJ, Kyriazakis I. To split behaviour into bouts, log-transform the intervals. *Animal Behaviour* 1999; 57(4): 807-817. (citation from memory: unverified)
- Davis JD, Smith GP. Analysis of the microstructure of the rhythmic tongue movements of rats ingesting maltose and sucrose solutions. *Behavioral Neuroscience* 1992; 106(1): 217-228. (citation from memory: unverified)
- Spector AC, Klumpp PA, Kaplan JM. Analytical issues in the evaluation of food deprivation and sucrose concentration effects on the microstructure of licking behavior in the rat. *Behavioral Neuroscience* 1998; 112(3): 678-694. (citation from memory: unverified)
- Dong Y, Hoover A, Scisco J, Muth E. A new method for measuring meal intake in humans via automated wrist motion tracking. *Applied Psychophysiology and Biofeedback* 2012; 37(3): 205-215. (citation from memory: unverified)
- `wimid_pipeline_plan.md` §5.6 and §6; `steps/INTERFACES.md` (03_derived_tables section).
