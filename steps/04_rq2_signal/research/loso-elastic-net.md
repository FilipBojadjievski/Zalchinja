# How to build and evaluate the eating-window classifier without optimistic bias?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged.

## Question
The plan asks for a "nested-LOSO elastic net (ROC-AUC, PR-AUC, Brier, calibration)". How should the folds, tuning, preprocessing, class imbalance and calibration metrics be set up?

## Findings
- **Nesting.** Choosing hyperparameters on the same CV used to report performance biases the estimate upwards; an inner CV for tuning inside each outer training fold removes this bias (Varma & Simon 2006; Cawley & Talbot 2010).
- **Subject-wise splits.** Outer leave-one-subject-out matches the use case of a new wearer (Saeb et al. 2017). The inner folds must also split by participant (`sklearn.model_selection.GroupKFold`), or the tuning favours models that memorise individuals.
- **Elastic net.** The penalty combines L1 (selection) and L2 (grouping of correlated predictors) (Zou & Hastie 2005). Many of the 18 features are correlated (several are movement-energy measures), which suits the elastic net. In scikit-learn, `LogisticRegression(solver="saga", l1_ratio=…, C=…)` fits it; before 1.8 it also needs `penalty="elasticnet"`, and from 1.8 `penalty` is deprecated and `l1_ratio` alone sets the mix (scikit-learn 1.8 changelog; to be confirmed against the installed version, so the notebook checks the signature).
- **Preprocessing inside the pipeline.** Imputation and scaling must be fitted on training folds only, otherwise held-out information leaks (Hastie, Tibshirani & Friedman 2009, §7.10.2). A `Pipeline(SimpleImputer → PowerTransformer → LogisticRegression)` passed to `GridSearchCV` does this.
- **Imbalance and calibration.** Sub-sampling the majority class shifts the logistic intercept by log(sampling ratio); weighting the sampled cases by their inverse sampling fraction (or correcting the intercept) restores calibrated probabilities (King & Zeng 2001, "prior correction" and "weighting").
- **Metrics.** ROC-AUC measures discrimination and does not depend on prevalence. PR-AUC (here: average precision, `sklearn.metrics.average_precision_score`) is more informative under imbalance (Saito & Rehmsmeier 2015). The Brier score is the mean squared error of the probabilities (Brier 1950). The calibration slope is the coefficient of logit(p̂) in a logistic recalibration model, and the calibration intercept (calibration-in-the-large) is the intercept with logit(p̂) as an offset (Cox 1958; Van Calster et al. 2019). Ideal values are slope 1 and intercept 0.

## Conclusion / decision
- Outer loop: LOSO over the participants in the contrast set. Inner loop: `GroupKFold(5)` over the training participants, grid C ∈ {0.001, 0.01, 0.1, 1, 10} × l1_ratio ∈ {0.1, 0.5, 0.9}, scoring = ROC-AUC, `solver="saga"`, `max_iter=3000`, `tol=1e-3`.
- Features: 17 (all except `roll_mean`; feature-quality.md). Pipeline: `SimpleImputer(median, add_indicator=True)` (adds missing indicators for `ipi_*`) → `PowerTransformer(yeo-johnson, standardize=True)` → elastic-net logistic regression.
- Training data: thinned windows (window-overlap-autocorrelation.md); non-eating windows capped at 3000 per training participant (seeded). Non-eating windows get weight w = (N_non / N_eat in thinned training data) / (n_non / n_eat after capping), eating windows weight 1, normalised to mean 1, so the weighted prevalence equals the thinned-data prevalence.
- Held-out evaluation: all contrast windows of the held-out participant. Per participant: ROC-AUC, PR-AUC, Brier, calibration slope and intercept (statsmodels GLM binomial; p̂ clipped to [1e-6, 1 − 1e-6]), n windows. Summary: unweighted mean over participants with participant-bootstrap CI.
- Per-fold selected hyperparameters and coefficients are saved.
- Sensitivity variants (other than `primary`) refit the LOSO model with fixed hyperparameters, the modal (C, l1_ratio) from the primary run, for run time. This is listed as a deviation in STEP.md.

## Sources
- Varma S, Simon R. Bias in error estimation when using cross-validation for model selection. *BMC Bioinformatics* 2006;7:91. doi:10.1186/1471-2105-7-91
- Cawley GC, Talbot NLC. On over-fitting in model selection and subsequent selection bias in performance evaluation. *JMLR* 2010;11:2079–2107.
- Saeb S, et al. The need to approximate the use-case in clinical machine learning. *GigaScience* 2017;6(5):1–9. doi:10.1093/gigascience/gix019
- Zou H, Hastie T. Regularization and variable selection via the elastic net. *J R Stat Soc B* 2005;67(2):301–320. doi:10.1111/j.1467-9868.2005.00503.x
- Hastie T, Tibshirani R, Friedman J. *The Elements of Statistical Learning*, 2nd ed. Springer, 2009, §7.10.2.
- King G, Zeng L. Logistic regression in rare events data. *Political Analysis* 2001;9(2):137–163. doi:10.1093/oxfordjournals.pan.a004868
- Saito T, Rehmsmeier M. The precision-recall plot is more informative than the ROC plot when evaluating binary classifiers on imbalanced datasets. *PLoS ONE* 2015;10(3):e0118432. doi:10.1371/journal.pone.0118432
- Brier GW. Verification of forecasts expressed in terms of probability. *Mon Weather Rev* 1950;78(1):1–3.
- Cox DR. Two further applications of a model for binary regression. *Biometrika* 1958;45(3–4):562–565.
- Van Calster B, McLernon DJ, van Smeden M, Wynants L, Steyerberg EW. Calibration: the Achilles heel of predictive analytics. *BMC Med* 2019;17:230. doi:10.1186/s12916-019-1466-7
- scikit-learn documentation: `LogisticRegression`, `GridSearchCV`, `GroupKFold`, `average_precision_score` (not yet installed in `.venv`).
- Note: citations are from memory; not re-checked online in this session (unverified). The scikit-learn 1.8 `penalty` deprecation is also unverified, which is why the notebook checks the signature at run time.
