# Step 05: RQ1, utensil effect on intake rate (incl. count-quality pre-step)

**Plan section:** wimid_pipeline_plan.md §7 (Stage 05)
**Status:** not started (notebook written, not run)
**Inputs:**
- `steps/03_derived_tables/outputs/meals_analysis.parquet` (159 meals; columns selected explicitly, see `RQ1_MEAL_COLS_*` in `R/headline.R`)
- `steps/04_rq2_signal/outputs/rq2_utensil_bias.csv` (per-utensil detection recall; caveats for signal-count models; optional, warning if absent)
- `steps/01g_gate1_data_qc/outputs/exclusions.csv` (meal/participant exclusions; optional)
- `config/config_frozen.json` + `steps/02_calibration/outputs/config_frozen.sha256` (hash check, stops on mismatch)
- own `outputs/rq1_count_decisions.json` (written by the pre-step in section 2; read back by the outcome models and by step 07)

**Outputs** (all in `outputs/`):
- Count-quality pre-step: `rq1_count_decisions.json` (`missing_mechanism`, `rounded_counts`, `evidence`, `seed`), `count_missingness.csv` (missingness GLMM: odds ratios, LRTs, participant ICC), `count_rounding.csv` (shares of multiples of 5 and 10 with binomial tests, last-digit χ² vs uniform), `count_last_digit.csv` (digit table), `fit_missingness.rds`, figures `fig_dharma_missingness.png`, `fig_count_last_digit.png`
- `rate_ratios.csv` (wide: one row per contrast, one column per model variant), `rate_ratios_long.csv` (numeric, one row per model × term)
- `headline_estimates.csv` (INTERFACES.md format, `rq = "RQ1"`, estimate_id prefix `rq1_`)
- `model_comparison.csv` (AIC/BIC of NB2, NB1, Poisson), `dharma_tests.csv`, `tod_collapse_map.csv`, `bootstrap_draws.csv`
- figures `fig_dharma_*.png`, `fig_mi_*.png`, `fig_duration_by_utensil.png`, `fig_rate_ratios.png`, `fig_brms_ppcheck.png`
- model objects `fit_*.rds`, `mice_mids.rds`, `brms_fit.rds`
- `run_info.json` (incl. seed), `session_info.txt`

Notebook: `05_rq1_utensil.ipynb` (IRkernel). Code: `R/headline.R` (sourced by the notebook and by step 07) and `R/count_quality.R` (pre-step; notebook only).
Refit contract for step 07 (INTERFACES.md): `load_inputs_rq1(root)`, `headline_fit_rq1(data, variant = list())`; variant keys `exclude_participant`, `missing` (`primary`|`cc`|`mi`), `rounded` (NULL|`treat-as-exact`|`down-weight`|`interval-censor`), `exclude_low_agreement`, `prominence` (`frozen`|`plus2.5`; other values → NA rows), `bout_gap_s` (does not apply: any non-NULL value → NA rows with a note). Step-05-only keys: `family`, `m`, `m_coarse`, `down_weight`, `tod_min_n`, `seed`. All objects carry the `rq1_`/`RQ1_` prefix.

## Goal
Estimate how the eating utensil (hand / fork / mixed / spoon; reference = hand) changes the intake rate (intakes per minute), using a negative-binomial GLMM of the meal's diary intake count with log meal duration as offset and a participant random intercept, adjusted for (collapsed) time of day.
**Pre-step (count quality):** a missingness GLMM on all 159 meals (`count_missing ~ utensil + log_duration + tod_block + (1 | participant)`) and a rounding check on the 75 counted meals (shares of multiples of 5 and 10, χ² test of last-digit uniformity) set `missing_mechanism` and `rounded_counts` in `rq1_count_decisions.json`.
Primary data: the 75 counted meals (complete cases) or all 159 meals with multiple imputation, as decided by `missing_mechanism`; rounded counts are handled per `rounded_counts`. Calibration participants are kept.
Secondary: the same model with the signal gesture count (`n_gestures`) of all `analysis_ok`, non-calibration meals, with utensil-bias caveats from RQ2 (`rq2_utensil_bias.csv`).
Supporting analyses: family comparison and DHARMa diagnostics, within–between decomposition of utensil use, a duration model, a stacked diary/signal model, parametric-bootstrap CIs and a Bayesian (brms) fit.

## Checks / gate criteria
- [ ] Config hash matches `config_frozen.sha256` — result: (not run)
- [ ] 159 meals loaded; counted meals = 75 — result: (not run)
- [ ] Missingness GLMM converged (code 0, positive-definite Hessian; otherwise the rule defaults to `MAR-use-imputation`) — result: (not run)
- [ ] `rq1_count_decisions.json` written with valid values and read back identically — result: (not run)
- [ ] `count_last_digit` agrees with `intake_count %% 10` for all counted meals — result: (not run)
- [ ] Primary NB2 GLMM converged (convergence code 0, positive-definite Hessian) — result: (not run)
- [ ] DHARMa: no significant dispersion or zero-inflation problem in the primary model (p > 0.05) — result: (not run)
- [ ] MI: all m fits converged; FMI reported per term — result: (not run)
- [ ] Signal sample contains no calibration participant and only `analysis_ok` meals — result: (not run)
- [ ] Bootstrap: share of failed refits < 5% — result: (not run)
- [ ] brms: all R-hat < 1.01, bulk ESS > 400, no divergent transitions — result: (not run)
- [ ] Spoon contrast reported with sparse-data caveat (spoon = 9 meals in total) — result: (not run)

## Decisions and deviations
- 2026-12-02: notebook is `.ipynb` with IRkernel instead of the plan's `.Rmd`, per INTERFACES.md (logged centrally in `steps/07_robustness/STEP.md` by the coordinator).
- 2026-12-02: `wimid_research_details.md` does not exist; model specifications were chosen here and documented in `research/`. Research: research/nb-glmm-offset.md
- 2026-12-02: time of day enters as a collapsed factor `tod_c`: adjacent `tod_block` levels are merged (smallest first, into its smaller neighbour) until every level has ≥ 20 meals; the map is computed once on all 159 meals so it is the same in every variant. Research: research/nb-glmm-offset.md
- 2026-12-02: primary family nbinom2 (NB with quadratic variance); nbinom1 and Poisson are fitted for comparison only. Research: research/nb-glmm-offset.md
- 2026-12-02: multiple imputation uses `mice` predictive mean matching on the log intake rate, with participant as fixed-effect dummies (not a 2l method) and the signal gesture rate as auxiliary variable; m = 50, pooled with Rubin's rules (Barnard–Rubin df), omnibus test by D1. Research: research/multilevel-imputation.md
- 2026-12-02: `interval-censor` for rounded counts is approximated in the frequentist models by coarse-data multiple imputation (Heitjan & Rubin 1990): each rounded count is redrawn uniformly within its rounding interval; exact interval censoring is used only in the brms fit. `down-weight` uses likelihood weight 0.5 for rounded counts. Research: research/rounded-count-handling.md
- 2026-12-02: within–between model uses person means recomputed in the analysis sample (`ps_*`, `ws_*`), because the step-03 `p_*`/`w_*` columns are centred on all 159 meals and are not exactly centred within the 75 counted meals; the step-03 version is fitted as a check. Research: research/within-between-decomposition.md
- 2026-12-02: parametric bootstrap is done on the complete-case NB2 model (also when the primary is MI), because bootstrapping the full MI procedure (B × m refits) is too costly. Research: research/parametric-bootstrap.md
- 2026-12-02: headline rows: fork and mixed vs hand are marked confirmatory; spoon vs hand is reported but not confirmatory (9 meals in total); the omnibus utensil test and the signal-count rate ratios are supporting rows. To revisit if a confirmatory-test list is written.
- 2026-12-05: step renumbered from `06_rq3_utensil` (former RQ3) to `05_rq1_utensil` (RQ1), per the narrowed plan. Notebook renamed to `05_rq1_utensil.ipynb`; all functions/objects renamed `rq3_*`/`RQ3_*` → `rq1_*`/`RQ1_*` (`load_inputs_rq1`, `headline_fit_rq1`), `rq = "RQ1"`, estimate_id prefix `rq1_`, so the file can be sourced together with step 06's `rq3_*` file.
- 2026-12-05: new count-quality pre-step (plan §7) as section 2 of the notebook, code in `R/count_quality.R` (prefix `rq1_cq_`), ported from the removed former RQ2 step (git `0ff2c9b`). Only the missingness GLMM, the rounding check and the decision rules were ported; heaping of start times, onset/offset latency, reactivity, agreement with the signal and outlier detection were not. Research: research/count-quality-decision-rules.md
- 2026-12-05: missingness GLMM follows the new plan formula `count_missing ~ utensil + log_duration + tod_block + (1 | participant)`; the former step's model also had z-scored `study_day` and `meal_index`, which were dropped. Deviation from the plan formula: `tod_block` levels with < 5 meals are merged into the preceding level (`night` has 1 meal → `evening`), as in the former step, because a 1-meal level is not estimable. Research: research/missingness-model.md
- 2026-12-05: `rounded_counts` rule reduced to one stage: heaping of multiples of 5 (one-sided exact binomial vs 0.2, Whipple-type blocks, p < 0.05) → `interval-censor`, else `treat-as-exact`. The former second stage (rounded vs exact agreement with the signal → `down-weight`) was dropped with the former RQ2, so `down-weight` is no longer selected by data; it remains a variant. The last-digit χ² (Monte-Carlo p, B = 10 000) and the multiple-of-10 share are reported but do not drive the decision. Research: research/heaping-indices.md, research/rounding-agreement.md
- 2026-12-05: inputs re-pointed: decisions from own `outputs/rq1_count_decisions.json` (was `steps/04_rq2_diary/outputs/rq2_decisions.json`); utensil bias from `steps/04_rq2_signal/outputs/rq2_utensil_bias.csv` (was `steps/05_rq4_signal/outputs/rq4_utensil_bias.csv`). `load_inputs_rq1()` has an extra argument `require_decisions = TRUE`; the notebook calls it with `FALSE` before the pre-step has written the file.
- 2026-12-05: variant `exclude_rq2_outliers` and the `rq2_outliers.csv` input removed (former RQ2 dropped). Variant `bout_gap_s` added to the accepted keys; it does not apply to RQ1, so any non-NULL value returns NA rows with a note (INTERFACES.md rule for non-applicable variants).
- 2026-12-05: `meals_analysis` columns are selected explicitly (`RQ1_MEAL_COLS_REQUIRED/OPTIONAL`), so the dropped columns (`rate_per_min`, `gesture_rate_peak_pm`, `gesture_rate_spec_pm`, `rz_*`, `out_*`, `onset_latency_s`, `offset_latency_s`) are never used. The MI auxiliary signal rate was already computed in R as `log((n_gestures + 0.5) / duration_min)` and not from `gesture_rate_peak_pm`; this is now documented. Research: research/multilevel-imputation.md
- 2026-12-05: secondary signal-count model and the stacked diary/signal model now use `analysis_ok` **non-calibration** meals (plan §7). Before, they used all `analysis_ok` meals including the calibration participants (the 2026-12-02 entry "calibration participants are kept in RQ3" applied this to the whole step; it now holds for the diary-based primary only). The MI auxiliary keeps calibration participants' signal rate, because it only predicts missing diary counts in the primary analysis, which keeps them. Research: research/rounding-agreement.md (calibration overlap)
- 2026-12-05: the count-quality decisions are computed once on all meals and are not recomputed inside step-07 variants (e.g. leave-one-participant-out); `missing`/`rounded` variants override them explicitly. Research: research/count-quality-decision-rules.md

## Research
- [count-quality-decision-rules](research/count-quality-decision-rules.md) — pre-registered rules: MCAR-plausible only if both missingness LRTs have p ≥ 0.05 (and the GLMM converged); heaping of multiples of 5 → interval-censor, else treat-as-exact.
- [missingness-model](research/missingness-model.md) — binomial GLMM with participant intercept on all 159 meals; joint LRT of covariates plus boundary LRT of the participant variance.
- [heaping-indices](research/heaping-indices.md) — Whipple-type block shares of multiples of 5/10 with exact binomial tests; Monte-Carlo χ² of last-digit uniformity.
- [rounding-agreement](research/rounding-agreement.md) — signal-agreement test of rounded counts dropped with the former RQ2; consequence: down-weight is only a variant.
- [nb-glmm-offset](research/nb-glmm-offset.md) — NB2 GLMM with log-duration offset and participant intercept (glmmTMB); NB1/Poisson compared by AIC; DHARMa simulation residuals for checks.
- [within-between-decomposition](research/within-between-decomposition.md) — person-mean centring (Mundlak / within–between) separates within-person utensil effects from between-person differences.
- [multilevel-imputation](research/multilevel-imputation.md) — PMM with cluster fixed-effect dummies, m = 50, Rubin's rules + Barnard–Rubin df, D1 for the omnibus test.
- [rounded-count-handling](research/rounded-count-handling.md) — treat-as-exact / likelihood down-weighting / coarse-data MI (frequentist) and interval censoring (brms).
- [parametric-bootstrap](research/parametric-bootstrap.md) — simulate-and-refit percentile CIs from the fitted glmmTMB model.
- [brms-priors](research/brms-priors.md) — weakly-informative priors on the log-rate scale; sampler settings and checks.
