# Which participants form the calibration subset, and how are they drawn?

**Date:** 2026-12-02 · **Step:** 02_calibration · **Status:** answered

## Question
Plan §5.1 offers two options: 2 participants drawn at random with a fixed seed, or the first 20% of each participant's meals. The plan recommends the 2 random participants, who are then reported as excluded from the former RQ5/RQ6 confirmatory estimates (since 2026-12-05: the signal-based confirmatory estimates, RQ1 secondary and RQ3; see the update below). The question is how to make the random draw so that (a) calibration has enough counted meals to compare gesture counts with diary counts (needed for `PEAK_PROM_DEG`), and (b) the confirmatory analyses do not lose most of their data.

## Findings
- Counted meals per participant (from `wimid_preprocessed/diary_clean.parquet`, inspected 2026-12-02): P01 2, P02 10, P03 2, P04 3, P05 39, P06 8, P07 0, P08 2, P09 6, P10 1, P11 2. Total 75, which matches the WIMID README (75 meals with intake counts).
- P05 holds 39/75 = 52% of the counted meals. An unconstrained draw of 2 of 11 participants includes P05 with probability 2/11 ≈ 18%. That would remove more than half of the former RQ5 confirmatory data (former RQ5 is out of scope since 2026-12-05; see the update below).
- P07 has no counted meals, so it cannot contribute to the prominence criterion (plan §5.3 uses counted meals only).
- Pairs of two participants with 2 counted meals each (e.g. P01+P03) give only 4 counted meals. A median over 4 meals is a very noisy criterion.
- The "first 20% of meals" option would leave participants with 2 meals (P01, P03, P11) with 0 calibration meals (20% of 2 rounds down to 0). It also uses early meals, which may differ systematically from later ones (novelty/reactivity of counting). This is not verified on these data.

## Conclusion / decision
- Use the recommended option: 2 participants drawn at random with `CALIB_SEED = 2026` (`numpy.random.default_rng`).
- Eligible participants: ≥ 1 counted meal, and not fully excluded by Gate 1 (`exclusions.csv` rows with `unit_type == "participant"` and `applies_to == "all"`).
- Eligible pairs: combined counted meals ≥ 6 (`MIN_CALIB_COUNTED`) and ≤ 25% of all counted meals (`MAX_CALIB_COUNTED_SHARE`). With the current data this rules out every pair containing P05.
- One pair is drawn uniformly from the sorted list of eligible pairs. The method, constraints, pair list size, seed and result are written to `outputs/calibration_subset.json` and into `CALIB_PARTICIPANTS` / `CALIB_SEED` in `config/config_frozen.json`.
- This is a deviation from the plain random draw (logged in STEP.md and to be logged in the robustness step, now `steps/07_robustness/`).

### Update 2026-12-05 (scope narrowed to RQ1–RQ3)
- The plan was narrowed and renumbered (`wimid_pipeline_plan.md` scope table; `steps/INTERFACES.md`): RQ1 = utensil effect (former RQ3), RQ2 = signal signature (former RQ4), RQ3 = within-meal slowing (former RQ6). Former RQ2 and RQ5 are out of scope.
- Plan §5.1 now says: calibration participants are excluded from the **signal-based** confirmatory estimates (RQ1 secondary, RQ3) and **kept** in the diary-based RQ1 primary analysis.
- The P05 argument above changes form but still holds: P05 has 43 of 159 diary meals (27%; per-participant meal counts from `wimid_preprocessed/diary_clean.parquet`, inspected 2026-12-05), so drawing P05 would remove about a quarter of the meals from the signal-based RQ1 secondary and RQ3 estimates. The counted-meal constraints are also still needed for the prominence criterion (plan §5.3).
- Decision: the draw method, constraints and seed are unchanged. Only the reported exclusion scope changes (notebook text, `calibration_subset.json` note, calibration report).

## Sources
- WIMID README v1.0 (`README.md` in this project): 11 participants, 159 meals, 75 with intake counts.
- `wimid_pipeline_plan.md` §5.1 (this project).
- NumPy documentation, `numpy.random.default_rng` / `Generator.integers` (NumPy 2.x), https://numpy.org/doc/stable/reference/random/generator.html
