# Set up the R environment for the R-kernel notebooks (steps 04, 06, 07, 08, 09).
# Run once from the project root:
#   "C:\Program Files\R\R-4.5.0\bin\Rscript.exe" setup_r_env.R
# Then register the kernel for Jupyter (the venv's jupyter must be on PATH, or run
# from an activated .venv):  IRkernel::installspec(name = "ir", displayname = "R")
# brms also needs a C++ toolchain: on Windows install Rtools45 (https://cran.r-project.org/bin/windows/Rtools/).

options(repos = c(CRAN = "https://cloud.r-project.org"))

if (!requireNamespace("renv", quietly = TRUE)) install.packages("renv")
if (!file.exists("renv.lock")) renv::init(bare = TRUE, restart = FALSE)

pkgs <- c(
  # kernel
  "IRkernel",
  # I/O and utilities (all steps)
  "arrow", "jsonlite", "digest", "dplyr", "ggplot2", "scales",
  # mixed models and diagnostics (04, 06, 07, 08)
  "glmmTMB", "lme4", "lmerTest", "DHARMa", "mgcv",
  # step-specific
  "robustbase",   # 04: MCD outliers
  "mice",         # 06: multiple imputation
  "brms",         # 06: Bayesian GLMM (needs Rtools + rstan)
  "irr", "mcr"    # 07: ICC check, Deming regression
)

renv::install(pkgs)
renv::snapshot(packages = pkgs, prompt = FALSE)

IRkernel::installspec(name = "ir", displayname = "R")
cat("Done. Installed:", paste(pkgs, collapse = ", "), "\n")
