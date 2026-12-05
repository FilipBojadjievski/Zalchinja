# Step 06: RQ3, utensil effect on intake rate

**Plan section:** wimid_pipeline_plan.md §7 (Stage 06)
**Status:** not started (notebook written, not run)
**Inputs:**
- `steps/03_derived_tables/outputs/meals_analysis.parquet` (159 meals)
- `steps/04_rq2_diary/outputs/rq2_decisions.json` (`missing_mechanism`, `rounded_counts`)
- `steps/04_rq2_diary/outputs/rq2_outliers.csv` (variant `exclude_rq2_outliers`)
- `steps/05_rq4_signal/outputs/rq4_utensil_bias.csv` (caveats for signal-count models)
- `steps/01g_gate1_data_qc/outputs/exclusions.csv` (meal/participant exclusions; optional)
- `config/config_frozen.json` + `steps/02_calibration/outputs/config_frozen.sha256` (hash check, stops on mismatch)

**Outputs** (all in `outputs/`):
- `rate_ratios.csv` (wide: one row per contrast, one column per model variant), `rate_ratios_long.csv` (numeric, one row per model × term)
- `headline_estimates.csv` (INTERFACES.md format + `note`)
- `model_comparison.csv` (AIC/BIC of NB2, NB1, Poisson), `dharma_tests.csv`, `tod_collapse_map.csv`, `bootstrap_draws.csv`
- figures `fig_dharma_*.png`, `fig_mi_*.png`, `fig_rate_ratios.png`, `fig_brms_ppcheck.png`
- model objects `fit_*.rds`, `mice_mids.rds`, `brms_fit.rds`
- `run_info.json`, `session_info.txt`

Notebook: `06_rq3_utensil.ipynb` (IRkernel). Headline models for step 09: `R/headline.R` (`load_inputs_rq3(root)`, `headline_fit_rq3(data, variant)`).

## Goal
Estimate how the eating utensil (hand / fork / mixed / spoon; reference = hand) changes the intake rate (intakes per minute), using a negative-binomial GLMM of the meal's intake count with log meal duration as offset and a participant random intercept, adjusted for (collapsed) time of day.
Primary data: the 75 counted meals (complete cases) or all 159 meals with multiple imputation, as decided by RQ2 (`missing_mechanism`); rounded counts are handled as RQ2 decided (`rounded_counts`).
Secondary: the same model with the signal gesture count (`n_gestures`) of all `analysis_ok` meals, with utensil-bias caveats from RQ4.
Supporting analyses: family comparison and DHARMa diagnostics, within–between decomposition of utensil use, a duration model, a stacked diary/signal model, parametric-bootstrap CIs and a Bayesian (brms) fit.

## Checks / gate criteria
- [ ] Config hash matches `config_frozen.sha256` — result: (not run)
- [ ] 159 meals loaded; counted meals = 75 — result: (not run)
- [ ] Primary NB2 GLMM converged (convergence code 0, positive-definite Hessian) — result: (not run)
- [ ] DHARMa: no significant dispersion or zero-inflation problem in the primary model (p > 0.05) — result: (not run)
- [ ] MI: all m fits converged; FMI reported per term — result: (not run)
- [ ] Bootstrap: share of failed refits < 5% — result: (not run)
- [ ] brms: all R-hat < 1.01, bulk ESS > 400, no divergent transitions — result: (not run)
- [ ] Spoon contrast reported with sparse-data caveat (spoon = 9 meals in total) — result: (not run)

## Decisions and deviations
- 2026-12-02: notebook is `.ipynb` with IRkernel instead of the plan's `.Rmd`, per INTERFACES.md (logged centrally in `steps/09_robustness/STEP.md` by the coordinator).
- 2026-12-02: `wimid_research_details.md` does not exist; model specifications were chosen here and documented in `research/`. Research: research/nb-glmm-offset.md
- 2026-12-02: time of day enters as a collapsed factor `tod_c`: adjacent `tod_block` levels are merged (smallest first, into its smaller neighbour) until every level has ≥ 20 meals; the map is computed once on all 159 meals so it is the same in every variant. Research: research/nb-glmm-offset.md
- 2026-12-02: primary family nbinom2 (NB with quadratic variance); nbinom1 and Poisson are fitted for comparison only. Research: research/nb-glmm-offset.md
- 2026-12-02: multiple imputation uses `mice` predictive mean matching on the log intake rate, with participant as fixed-effect dummies (not a 2l method) and the signal gesture rate as auxiliary variable; m = 50, pooled with Rubin's rules (Barnard–Rubin df), omnibus test by D1. Research: research/multilevel-imputation.md
- 2026-12-02: `interval-censor` for rounded counts is approximated in the frequentist models by coarse-data multiple imputation (Heitjan & Rubin 1990): each rounded count is redrawn uniformly within its rounding interval; exact interval censoring is used only in the brms fit. `down-weight` uses likelihood weight 0.5 for rounded counts. Research: research/rounded-count-handling.md
- 2026-12-02: within–between model uses person means recomputed in the analysis sample (`ps_*`, `ws_*`), because the step-03 `p_*`/`w_*` columns are centred on all 159 meals and are not exactly centred within the 75 counted meals; the step-03 version is fitted as a check. Research: research/within-between-decomposition.md
- 2026-12-02: parametric bootstrap is done on the complete-case NB2 model (also when the primary is MI), because bootstrapping the full MI procedure (B × m refits) is too costly. Research: research/parametric-bootstrap.md
- 2026-12-02: calibration participants are kept in RQ3 (the plan excludes them only from RQ5/RQ6 confirmatory estimates).
- 2026-12-02: headline rows: fork and mixed vs hand are marked confirmatory; spoon vs hand is reported but not confirmatory (9 meals in total); the omnibus utensil test and the signal-count rate ratios are supporting rows. To revisit if a confirmatory-test list is written.

## Research
- [nb-glmm-offset](research/nb-glmm-offset.md) — NB2 GLMM with log-duration offset and participant intercept (glmmTMB); NB1/Poisson compared by AIC; DHARMa simulation residuals for checks.
- [within-between-decomposition](research/within-between-decomposition.md) — person-mean centring (Mundlak / within–between) separates within-person utensil effects from between-person differences.
- [multilevel-imputation](research/multilevel-imputation.md) — PMM with cluster fixed-effect dummies, m = 50, Rubin's rules + Barnard–Rubin df, D1 for the omnibus test.
- [rounded-count-handling](research/rounded-count-handling.md) — treat-as-exact / likelihood down-weighting / coarse-data MI (frequentist) and interval censoring (brms).
- [parametric-bootstrap](research/parametric-bootstrap.md) — simulate-and-refit percentile CIs from the fitted glmmTMB model.
- [brms-priors](research/brms-priors.md) — weakly-informative priors on the log-rate scale; sampler settings and checks.
