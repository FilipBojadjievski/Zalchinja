# Set up the R environment for the R-kernel notebooks:
#   step 05 (RQ1 utensil effect), step 06 (RQ3 within-meal slowing), step 07 (robustness).
# Run once from the project root:
#   "C:\Program Files\R\R-4.5.0\bin\Rscript.exe" setup_r_env.R
# This installs the packages with renv, writes renv.lock and registers the Jupyter kernel "ir"
# (the venv's jupyter must be on PATH, or run from an activated .venv).
# brms also needs a C++ toolchain: on Windows install Rtools45 (https://cran.r-project.org/bin/windows/Rtools/).

options(repos = c(CRAN = "https://cloud.r-project.org"))

if (!requireNamespace("renv", quietly = TRUE)) install.packages("renv")
if (!file.exists("renv.lock")) renv::init(bare = TRUE, restart = FALSE)

pkgs <- c(
  # kernel
  "IRkernel",
  # I/O and utilities (05, 06, 07)
  "arrow", "jsonlite", "digest", "dplyr", "ggplot2",
  # mixed models and diagnostics (05, 06)
  "glmmTMB", "DHARMa",
  # step-specific
  "mice",         # 05: multiple imputation
  "brms",         # 05: Bayesian GLMM (needs Rtools; installs rstan)
  "mgcv"          # 06: GAMM on log inter-gesture intervals
)

renv::install(pkgs)
renv::snapshot(packages = pkgs, prompt = FALSE)

IRkernel::installspec(name = "ir", displayname = "R")
cat("Done. Installed:", paste(pkgs, collapse = ", "), "\n")
