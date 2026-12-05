# How to run PCA on the window features?

**Date:** 2026-12-02 · **Step:** 04_rq2_signal · **Status:** answered

> **2026-12-05 note (renumbering):** this step was `05_rq4_signal` (former RQ4) and is now `04_rq2_signal` (RQ2) after the scope rework (`wimid_pipeline_plan.md`, `steps/INTERFACES.md`). IDs and file names below were updated to the new ones (`rq4_*` → `rq2_*`); the findings and dates are unchanged.

## Question
The plan asks for a PCA of the feature space. On which features, at which level, and with which scaling?

## Findings
- PCA on variables with different units must use standardised variables (correlation-matrix PCA); otherwise the variables with the largest variance dominate (Jolliffe & Cadima 2016, §2b).
- Several features are strongly skewed: `accbp_energy` has mean 0.004 and max 0.82, `roll_amount_deg` has mean 219 and max 3937 (`windows.parquet`, inspected 2026-12-02). PCA summarises linear correlation, which outliers distort. A Yeo–Johnson power transform reduces skew and handles zeros and negative values (Yeo & Johnson 2000; `sklearn.preprocessing.PowerTransformer`).
- A participant-level PCA would have 22 points (11 participants × 2 classes) for 15 variables. A window-level PCA on a balanced subsample is more stable and still shows class separation.

## Conclusion / decision
- Features: 15, i.e. all except `roll_mean` (drift) and `ipi_mean_s`, `ipi_cv` (74 % missing); see feature-quality.md.
- Data: the same thinned, capped subsample as the LMMs (at most 1000 windows per class per participant); Yeo–Johnson with standardisation; `sklearn.decomposition.PCA`.
- Outputs: explained-variance table, loadings for all components, scree plot and a PC1–PC2 biplot coloured by class, with participant mean scores per class overlaid so between-person structure is visible.
- The PCA is descriptive; no inference is drawn from it.

## Sources
- Jolliffe IT, Cadima J. Principal component analysis: a review and recent developments. *Phil Trans R Soc A* 2016;374:20150202. doi:10.1098/rsta.2015.0202
- Yeo I-K, Johnson RA. A new family of power transformations to improve normality or symmetry. *Biometrika* 2000;87(4):954–959. doi:10.1093/biomet/87.4.954
- scikit-learn documentation: `PowerTransformer`, `PCA`. scikit-learn is not yet installed in `.venv`.
- Note: citations are from memory; not re-checked online in this session (unverified).
