# steps/05_rq1_utensil/R/headline.R
#
# RQ1 (utensil effect on intake rate; former RQ3): input loading, headline
# models and the helper functions used by 05_rq1_utensil.ipynb and by step 07
# (robustness).
#
# Contract (steps/INTERFACES.md):
#   load_inputs_rq1(root)                      -> named list of inputs
#   headline_fit_rq1(data, variant = list())   -> data.frame in headline format
# All functions and objects carry the rq1_ / RQ1_ prefix (step 07 also sources
# steps/06_rq3_slowing/R/headline.R into the same session).
# All functions are pure: they write no files. Functions that draw random
# numbers restore the caller's RNG state afterwards (rq1_with_seed()).
# The count-quality pre-step (missingness GLMM, rounding check, decisions) is in
# R/count_quality.R; it is sourced by the notebook only, not by step 07.
#
# Packages used here (called with ::, not attached): arrow, jsonlite, digest,
# glmmTMB, mice, stats, utils.
# Research behind the choices: steps/05_rq1_utensil/research/*.md

RQ1_SEED_DEFAULT   <- 20260306L
RQ1_UTENSIL_LEVELS <- c("hand", "fork", "mixed", "spoon")     # reference = hand
RQ1_TOD_LEVELS     <- c("morning", "midday", "afternoon", "evening", "night")
RQ1_HEADLINE_COLS  <- c("rq", "estimate_id", "description", "estimate", "ci_low",
                        "ci_high", "p_value", "scale", "confirmatory", "n_meals",
                        "n_participants", "note")
# Columns read from meals_analysis.parquet. Selected explicitly so that columns
# dropped in the 2026-12-05 rework (rate_per_min, rz_*, out_*, gesture_rate_*,
# onset/offset_latency_s) are never used, even if an older parquet has them.
RQ1_MEAL_COLS_REQUIRED <- c("meal_id", "participant", "utensil", "tod_block", "duration_min",
                            "intake_count", "count_missing", "count_last_digit",
                            "count_mult5", "count_mult10", "rounded_count", "analysis_ok",
                            "low_agreement", "is_calibration", "n_gestures")
RQ1_MEAL_COLS_OPTIONAL <- c("log_duration", "excluded_signal", "coverage", "label_agreement",
                            "n_gestures_prom_plus",
                            "uses_hand", "uses_fork", "uses_spoon", "uses_chopsticks",
                            "p_hand", "p_fork", "p_spoon", "p_chopsticks",
                            "w_hand", "w_fork", "w_spoon", "w_chopsticks")
RQ1_DECISIONS_FILE <- c("steps", "05_rq1_utensil", "outputs", "rq1_count_decisions.json")

# ---------------------------------------------------------------------------
# small utilities
# ---------------------------------------------------------------------------

rq1_as_lgl <- function(x) {
  if (is.logical(x)) return(x)
  if (is.numeric(x)) return(ifelse(is.na(x), NA, x != 0))
  s <- tolower(trimws(as.character(x)))
  out <- rep(NA, length(s))
  out[s %in% c("true", "t", "1", "yes")] <- TRUE
  out[s %in% c("false", "f", "0", "no")] <- FALSE
  out
}

rq1_sha256_file <- function(path) {
  tolower(digest::digest(file = path, algo = "sha256"))
}

# Run fun() under set.seed(seed) and restore the caller's RNG state afterwards.
rq1_with_seed <- function(seed, fun) {
  had_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit({
    if (had_seed) {
      assign(".Random.seed", old_seed, envir = globalenv())
    } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
      rm(".Random.seed", envir = globalenv())
    }
  }, add = TRUE)
  set.seed(seed)
  fun()
}

rq1_converged <- function(fit) {
  if (is.null(fit)) return(FALSE)
  ok_opt  <- isTRUE(fit$fit$convergence == 0)
  ok_hess <- isTRUE(fit$sdr$pdHess)
  ok_opt && ok_hess
}

# ---------------------------------------------------------------------------
# inputs
# ---------------------------------------------------------------------------

# require_decisions = FALSE is used only by the notebook, which loads the inputs
# before its count-quality pre-step has written rq1_count_decisions.json.
load_inputs_rq1 <- function(root, check_config = TRUE, require_decisions = TRUE) {
  p <- function(...) file.path(root, ...)
  cfg_path <- p("config", "config_frozen.json")
  sha_path <- p("steps", "02_calibration", "outputs", "config_frozen.sha256")
  if (!file.exists(cfg_path)) stop("missing ", cfg_path)
  if (!file.exists(sha_path)) stop("missing ", sha_path)
  sha_obs <- rq1_sha256_file(cfg_path)
  sha_exp <- tolower(trimws(readLines(sha_path, warn = FALSE)[1]))
  if (check_config && !identical(sha_obs, sha_exp)) {
    stop("config_frozen.json SHA-256 mismatch: file ", sha_obs,
         " vs recorded ", sha_exp, ". Stop: thresholds changed after the freeze.")
  }

  meals_all <- as.data.frame(arrow::read_parquet(
    p("steps", "03_derived_tables", "outputs", "meals_analysis.parquet")))
  miss_cols <- setdiff(RQ1_MEAL_COLS_REQUIRED, names(meals_all))
  if (length(miss_cols)) stop("meals_analysis.parquet lacks columns: ", paste(miss_cols, collapse = ", "))
  meals <- meals_all[, c(RQ1_MEAL_COLS_REQUIRED,
                         intersect(RQ1_MEAL_COLS_OPTIONAL, names(meals_all))), drop = FALSE]

  dec_path <- do.call(p, as.list(RQ1_DECISIONS_FILE))
  decisions <- if (file.exists(dec_path)) {
    jsonlite::fromJSON(dec_path, simplifyVector = TRUE)
  } else if (require_decisions) {
    stop("missing ", dec_path, ": run the count-quality pre-step (05_rq1_utensil.ipynb, section 2) first")
  } else NULL

  bias_path <- p("steps", "04_rq2_signal", "outputs", "rq2_utensil_bias.csv")
  utensil_bias <- if (file.exists(bias_path)) {
    utils::read.csv(bias_path, stringsAsFactors = FALSE)
  } else {
    warning("rq2_utensil_bias.csv not found; signal-count models get no utensil caveats")
    NULL
  }
  excl_path <- p("steps", "01g_gate1_data_qc", "outputs", "exclusions.csv")
  exclusions <- if (file.exists(excl_path)) {
    utils::read.csv(excl_path, stringsAsFactors = FALSE)
  } else NULL

  list(meals = meals,
       decisions = decisions,
       utensil_bias = utensil_bias,
       exclusions = exclusions,
       config = jsonlite::fromJSON(cfg_path, simplifyVector = TRUE),
       config_sha256 = sha_obs)
}

# ---------------------------------------------------------------------------
# variant handling
# ---------------------------------------------------------------------------

rq1_defaults <- function() {
  list(exclude_participant   = NULL,
       missing               = "primary",   # primary | cc | mi
       rounded               = NULL,        # NULL = rq1_count_decisions.json
       exclude_low_agreement = FALSE,
       prominence            = "frozen",    # frozen | plus2.5 (minus2.5: not computed)
       bout_gap_s            = NULL,        # RQ3 only: any non-NULL value -> NA rows with a note
       # extra keys (step 05 only; defaults = primary analysis)
       family                = "nbinom2",
       m                     = 50L,         # imputations
       m_coarse              = 20L,         # coarse-data redraws (interval-censor, cc)
       down_weight           = 0.5,
       tod_min_n             = 20L,
       seed                  = RQ1_SEED_DEFAULT)
}

rq1_resolve_variant <- function(data, variant = list()) {
  d <- rq1_defaults()
  unknown <- setdiff(names(variant), names(d))
  if (length(unknown)) warning("unknown variant keys ignored: ", paste(unknown, collapse = ", "))
  v <- utils::modifyList(d, variant[intersect(names(variant), names(d))], keep.null = TRUE)

  if (is.null(data$decisions)) stop("data$decisions is NULL: rq1_count_decisions.json not loaded")
  mm <- data$decisions$missing_mechanism
  if (!mm %in% c("MCAR-plausible", "MAR-use-imputation")) stop("unknown missing_mechanism: ", mm)
  v$missing_resolved <- switch(v$missing,
    primary = if (mm == "MAR-use-imputation") "mi" else "cc",
    cc = "cc", mi = "mi",
    stop("variant$missing must be primary, cc or mi"))
  v$rounded_resolved <- if (is.null(v$rounded)) data$decisions$rounded_counts else v$rounded
  if (!v$rounded_resolved %in% c("treat-as-exact", "down-weight", "interval-censor"))
    stop("unknown rounded_counts: ", v$rounded_resolved)
  v
}

# Collapse adjacent tod_block levels until every level has >= min_n meals.
# Computed on all meals (before any variant filter) so the map is the same in
# every variant. Returns a named character vector: original level -> label.
rq1_tod_map <- function(tod, min_n = 20L) {
  tod <- as.character(tod)
  lev <- c(RQ1_TOD_LEVELS, setdiff(sort(unique(tod[!is.na(tod)])), RQ1_TOD_LEVELS))
  groups <- as.list(lev)
  n <- vapply(groups, function(g) sum(tod %in% g), numeric(1))
  keep <- n > 0
  groups <- groups[keep]
  n <- n[keep]
  while (length(groups) > 1 && min(n) < min_n) {
    i  <- which.min(n)
    nb <- c(i - 1, i + 1)
    nb <- nb[nb >= 1 & nb <= length(groups)]
    j  <- nb[which.min(n[nb])]
    a  <- min(i, j)
    b  <- max(i, j)
    groups[[a]] <- c(groups[[a]], groups[[b]])
    n[a] <- n[a] + n[b]
    groups <- groups[-b]
    n <- n[-b]
  }
  map <- character(0)
  for (g in groups) map[g] <- paste(g, collapse = "+")
  map
}

# Filter meals per variant and add the derived model columns.
rq1_prepare <- function(data, v) {
  m <- data$meals
  m$meal_id     <- as.character(m$meal_id)
  m$participant <- as.character(m$participant)

  map <- rq1_tod_map(data$meals$tod_block, v$tod_min_n)
  m$tod_c <- factor(unname(map[as.character(m$tod_block)]), levels = unique(unname(map)))
  m$utensil <- factor(as.character(m$utensil), levels = RQ1_UTENSIL_LEVELS)
  if (!"log_duration" %in% names(m)) m$log_duration <- log(m$duration_min)
  m$log_duration <- suppressWarnings(as.numeric(m$log_duration))

  for (col in c("analysis_ok", "low_agreement", "rounded_count", "count_mult10",
                "excluded_signal", "is_calibration", "uses_hand", "uses_fork", "uses_spoon", "uses_chopsticks")) {
    if (col %in% names(m)) m[[col]] <- rq1_as_lgl(m[[col]])
  }
  if (!"count_mult10" %in% names(m)) m$count_mult10 <- NA

  # Gate-1 exclusions (diary analyses drop applies_to all/diary)
  m$excluded_diary   <- FALSE
  m$sensitivity_excl <- FALSE
  ex <- data$exclusions
  if (!is.null(ex) && nrow(ex) > 0) {
    ut <- as.character(ex$unit_type)
    id <- as.character(ex$unit_id)
    ap <- as.character(ex$applies_to)
    drop <- ap %in% c("all", "diary")
    m$excluded_diary <- m$meal_id %in% id[ut == "meal" & drop] |
                        m$participant %in% id[ut == "participant" & drop]
    m$sensitivity_excl <- m$meal_id %in% id[ut == "meal" & ap == "sensitivity"] |
                          m$participant %in% id[ut == "participant" & ap == "sensitivity"]
  }
  m <- m[!m$excluded_diary & is.finite(m$log_duration) & !is.na(m$utensil) & !is.na(m$tod_c),
         , drop = FALSE]

  if (!is.null(v$exclude_participant)) {
    m <- m[!m$participant %in% v$exclude_participant, , drop = FALSE]
  }
  if (isTRUE(v$exclude_low_agreement)) {
    m <- m[!(m$low_agreement %in% TRUE) & !m$sensitivity_excl, , drop = FALSE]
  }

  m$sig_count <- if (identical(v$prominence, "plus2.5")) m$n_gestures_prom_plus else m$n_gestures
  m$sig_count <- as.integer(round(as.numeric(m$sig_count)))
  m$y_obs   <- as.integer(round(as.numeric(m$intake_count)))
  m$counted <- !is.na(m$y_obs)
  m$participant <- factor(m$participant)
  m$lik_wt <- 1
  rownames(m) <- NULL
  m
}

# Right-hand side: utensil (+ tod_c if it still has >1 level in d).
rq1_rhs <- function(d, extra = NULL) {
  if (nlevels(droplevels(d$utensil)) < 2) stop("utensil has < 2 levels in the data")
  terms <- c("utensil", extra)
  if (nlevels(droplevels(d$tod_c)) > 1) terms <- c(terms, "tod_c")
  paste(terms, collapse = " + ")
}

rq1_drop_levels <- function(d) {
  d$utensil <- droplevels(d$utensil)
  if ("hand" %in% levels(d$utensil)) d$utensil <- stats::relevel(d$utensil, ref = "hand")
  d$tod_c <- droplevels(d$tod_c)
  d$participant <- droplevels(d$participant)
  d
}

# ---------------------------------------------------------------------------
# rounded counts
# ---------------------------------------------------------------------------

# Rounding interval [lo, hi]: multiples of 10 -> nearest 10 (c-5..c+4),
# other multiples of 5 -> nearest 5 (c-2..c+2). Zero counts are not rounded.
rq1_round_interval <- function(y, rounded, mult10) {
  r   <- (rounded %in% TRUE) & !is.na(y) & y > 0
  r10 <- r & (mult10 %in% TRUE)
  r5  <- r & !r10
  lo <- y
  hi <- y
  lo[r5]  <- y[r5] - 2L
  hi[r5]  <- y[r5] + 2L
  lo[r10] <- y[r10] - 5L
  hi[r10] <- y[r10] + 4L
  lo <- pmax(lo, 0L)
  list(lo = lo, hi = hi, rounded = r)
}

rq1_is_rounded <- function(d) {
  imputed <- if ("imputed" %in% names(d)) d$imputed else rep(FALSE, nrow(d))
  (d$rounded_count %in% TRUE) & !imputed & !is.na(d$y) & d$y > 0
}

# One coarse-data redraw: each observed rounded count drawn uniformly from its interval.
rq1_coarsen_draw <- function(d) {
  r <- rq1_is_rounded(d)
  iv <- rq1_round_interval(d$y, r, d$count_mult10)
  idx <- which(iv$rounded)
  if (length(idx)) {
    width <- iv$hi[idx] - iv$lo[idx] + 1L
    d$y[idx] <- as.integer(iv$lo[idx] + floor(stats::runif(length(idx)) * width))
  }
  d
}

rq1_set_weights <- function(d, rounded_mode, down_weight = 0.5) {
  d$lik_wt <- 1
  if (identical(rounded_mode, "down-weight")) d$lik_wt[rq1_is_rounded(d)] <- down_weight
  d
}

# ---------------------------------------------------------------------------
# model fitting
# ---------------------------------------------------------------------------

rq1_family <- function(family) {
  switch(family,
         nbinom2  = glmmTMB::nbinom2(),
         nbinom1  = glmmTMB::nbinom1(),
         poisson  = stats::poisson(),
         gaussian = stats::gaussian(),
         stop("unknown family: ", family))
}

# Generic GLMM: response ~ rhs [+ offset(log_duration)] + re, likelihood weights lik_wt.
rq1_fit_glmm <- function(d, response = "y", rhs = "utensil + tod_c", family = "nbinom2",
                         offset = TRUE, use_weights = FALSE, re = "(1 | participant)",
                         dispformula = ~1) {
  f <- stats::as.formula(paste(response, "~", rhs,
                               if (offset) "+ offset(log_duration)" else "",
                               "+", re))
  if (!use_weights || !"lik_wt" %in% names(d)) d$lik_wt <- 1
  glmmTMB::glmmTMB(f, data = d, family = rq1_family(family),
                   weights = lik_wt, dispformula = dispformula)
}

rq1_safe_fit <- function(...) {
  tryCatch(rq1_fit_glmm(...), error = function(e) {
    structure(list(error = conditionMessage(e)), class = "rq1_failed_fit")
  })
}

rq1_coefs <- function(fit) {
  b <- glmmTMB::fixef(fit)$cond
  V <- as.matrix(stats::vcov(fit)$cond)
  list(b = b, V = V[names(b), names(b), drop = FALSE])
}

# Wald / t table on the log scale -> ratio scale.
rq1_term_table <- function(term, log_est, se, df = Inf, level = 0.95) {
  df <- rep_len(df, length(log_est))
  crit <- stats::qt(1 - (1 - level) / 2, df)
  data.frame(term = term, log_est = unname(log_est), se = unname(se), df = unname(df),
             estimate = exp(unname(log_est)),
             ci_low   = exp(unname(log_est - crit * se)),
             ci_high  = exp(unname(log_est + crit * se)),
             p_value  = unname(2 * stats::pt(-abs(log_est / se), df)),
             stringsAsFactors = FALSE)
}

# Rubin's rules with Barnard-Rubin small-sample df (per coefficient).
rq1_pool <- function(coefs, dfcom = Inf) {
  nm <- names(coefs[[1]]$b)
  Q <- do.call(rbind, lapply(coefs, function(cf) cf$b[nm]))
  U <- do.call(rbind, lapply(coefs, function(cf) diag(cf$V)[nm]))
  m <- nrow(Q)
  if (m == 1) {
    return(data.frame(term = nm, log_est = Q[1, ], se = sqrt(U[1, ]), df = Inf, fmi = 0,
                      stringsAsFactors = FALSE))
  }
  qbar <- colMeans(Q)
  ubar <- colMeans(U)
  bvar <- apply(Q, 2, stats::var)
  tvar <- ubar + (1 + 1 / m) * bvar
  lambda <- ifelse(tvar > 0, (1 + 1 / m) * bvar / tvar, 0)
  df_old <- ifelse(lambda > 0, (m - 1) / lambda^2, Inf)
  df_obs <- if (is.finite(dfcom)) (dfcom + 1) / (dfcom + 3) * dfcom * (1 - lambda) else rep(Inf, length(nm))
  df <- ifelse(is.finite(df_old) & is.finite(df_obs), df_old * df_obs / (df_old + df_obs),
               pmin(df_old, df_obs))
  data.frame(term = nm, log_est = qbar, se = sqrt(tvar), df = df, fmi = lambda,
             stringsAsFactors = FALSE)
}

# Multivariate test of coefficients idx: Wald chi2 (m = 1) or D1 (Li, Raghunathan & Rubin 1991).
rq1_d1 <- function(coefs, idx) {
  k <- length(idx)
  m <- length(coefs)
  if (k == 0) return(list(stat = NA_real_, df1 = NA_real_, df2 = NA_real_, p = NA_real_, type = "none"))
  Q <- matrix(sapply(coefs, function(cf) cf$b[idx]), nrow = k)
  qbar <- rowMeans(Q)
  ubar <- Reduce(`+`, lapply(coefs, function(cf) cf$V[idx, idx, drop = FALSE])) / m
  if (m == 1) {
    stat <- as.numeric(t(qbar) %*% solve(ubar) %*% qbar)
    return(list(stat = stat, df1 = k, df2 = Inf,
                p = stats::pchisq(stat, k, lower.tail = FALSE), type = "wald_chisq"))
  }
  dev <- Q - qbar
  bmat <- dev %*% t(dev) / (m - 1)
  r <- (1 + 1 / m) * sum(diag(bmat %*% solve(ubar))) / k
  tmat <- (1 + r) * ubar
  d1 <- as.numeric(t(qbar) %*% solve(tmat) %*% qbar) / k
  tt <- k * (m - 1)
  v <- if (tt > 4) 4 + (tt - 4) * (1 + (1 - 2 / tt) / r)^2 else tt * (1 + 1 / k) * (1 + 1 / r)^2 / 2
  list(stat = d1, df1 = k, df2 = v, p = stats::pf(d1, k, v, lower.tail = FALSE), type = "D1_F")
}

# ---------------------------------------------------------------------------
# multiple imputation of missing intake counts
# ---------------------------------------------------------------------------

# PMM on the log rate with participant fixed-effect dummies and the signal
# gesture rate as auxiliary variable (research/multilevel-imputation.md).
# The auxiliary rate is computed here as sig_count / duration_min (sig_count =
# n_gestures, or n_gestures_prom_plus for prominence = "plus2.5"); the dropped
# meals_signal column gesture_rate_peak_pm is not used. It is set to NA (and
# imputed) for meals that are not analysis_ok. Calibration participants keep
# their auxiliary value: it is only a predictor in the imputation model of the
# diary-based primary analysis, which keeps them.
rq1_impute <- function(d, m = 50L, seed = RQ1_SEED_DEFAULT, maxit = 20L) {
  lrate <- log((d$y_obs + 0.5) / d$duration_min)
  aux <- log((d$sig_count + 0.5) / d$duration_min)
  aux[!(d$analysis_ok %in% TRUE) | !is.finite(aux)] <- NA
  df <- data.frame(lrate = lrate,
                   utensil = droplevels(d$utensil),
                   tod_c = droplevels(d$tod_c),
                   log_duration = d$log_duration,
                   participant = droplevels(d$participant))
  if (any(!is.na(aux))) df$aux_sig <- aux
  meth <- mice::make.method(df)
  meth[] <- ""
  meth["lrate"] <- "pmm"
  if ("aux_sig" %in% names(df) && anyNA(df$aux_sig)) meth["aux_sig"] <- "pmm"
  pred <- mice::make.predictorMatrix(df)
  imp <- mice::mice(df, m = m, method = meth, predictorMatrix = pred, maxit = maxit,
                    seed = seed, printFlag = FALSE)
  miss <- is.na(d$y_obs)
  datasets <- lapply(seq_len(m), function(i) {
    ci <- mice::complete(imp, i)
    dd <- d
    dd$imputed <- miss
    yi <- pmax(0L, as.integer(round(exp(ci$lrate) * d$duration_min - 0.5)))
    dd$y <- d$y_obs
    dd$y[miss] <- yi[miss]
    dd
  })
  list(mids = imp, datasets = datasets)
}

# ---------------------------------------------------------------------------
# diary-count models (headline)
# ---------------------------------------------------------------------------

# Builds the analysis data set(s) for the resolved variant: complete cases or
# MI, combined with the rounded-count treatment. Returns list(datasets, imp, d_all).
rq1_build_datasets <- function(data, v) {
  d_all <- rq1_prepare(data, v)
  mode_round <- v$rounded_resolved
  rq1_with_seed(v$seed, function() {
    imp <- NULL
    if (v$missing_resolved == "mi") {
      imp <- rq1_impute(d_all, m = v$m, seed = v$seed)
      dsets <- imp$datasets
    } else {
      dcc <- d_all[d_all$counted, , drop = FALSE]
      dcc$y <- dcc$y_obs
      dcc$imputed <- FALSE
      dsets <- list(dcc)
    }
    dsets <- lapply(dsets, rq1_drop_levels)
    if (mode_round == "interval-censor") {
      if (length(dsets) == 1) dsets <- rep(dsets, v$m_coarse)
      dsets <- lapply(dsets, rq1_coarsen_draw)
    }
    dsets <- lapply(dsets, rq1_set_weights, rounded_mode = mode_round, down_weight = v$down_weight)
    list(datasets = dsets, imp = imp, d_all = d_all)
  })
}

# Fit one model to each data set and pool. Returns pooled coefficient table,
# omnibus utensil test, fits and bookkeeping.
rq1_fit_pooled <- function(dsets, rhs, family = "nbinom2", use_weights = FALSE,
                           offset = TRUE, response = "y", keep_fits = FALSE) {
  fits <- lapply(dsets, function(dd) rq1_safe_fit(dd, response, rhs, family,
                                                  offset = offset, use_weights = use_weights))
  ok <- vapply(fits, function(f) !inherits(f, "rq1_failed_fit") && rq1_converged(f), logical(1))
  notes <- character(0)
  if (!any(ok)) {
    errs <- unique(unlist(lapply(fits, function(f) if (inherits(f, "rq1_failed_fit")) f$error)))
    return(list(table = NULL, test = NULL, fits = if (keep_fits) fits else NULL, n_ok = 0L,
                n_fits = length(fits), notes = c("no converged fit", errs)))
  }
  if (!all(ok)) notes <- c(notes, sprintf("%d of %d fits not converged, dropped", sum(!ok), length(ok)))
  coefs <- lapply(fits[ok], rq1_coefs)
  n <- nrow(dsets[[1]])
  dfcom <- if (length(coefs) > 1) n - length(coefs[[1]]$b) else Inf
  pooled <- rq1_pool(coefs, dfcom = dfcom)
  tab <- cbind(rq1_term_table(pooled$term, pooled$log_est, pooled$se, pooled$df),
               fmi = pooled$fmi)
  ut_idx <- grep("^utensil", names(coefs[[1]]$b), value = TRUE)
  test <- rq1_d1(coefs, ut_idx)
  list(table = tab, test = test, fits = if (keep_fits) fits else NULL,
       n_ok = sum(ok), n_fits = length(fits), notes = notes)
}

rq1_n_note <- function(d, col = "utensil") {
  tb <- table(droplevels(d[[col]]))
  paste(sprintf("%s=%d", names(tb), as.integer(tb)), collapse = ", ")
}

# Rows for the three utensil contrasts (fork, mixed, spoon vs hand).
rq1_contrast_rows <- function(tab, id_prefix, desc_prefix, confirmatory, n_meals, n_part,
                              note_common = character(0), level_notes = list(), counts = NULL) {
  rows <- lapply(setdiff(RQ1_UTENSIL_LEVELS, "hand"), function(lv) {
    term <- paste0("utensil", lv)
    r <- if (!is.null(tab)) tab[tab$term == term, , drop = FALSE] else NULL
    nt <- c(note_common, level_notes[[lv]])
    n_lv <- if (!is.null(counts) && lv %in% names(counts)) counts[[lv]] else NA
    if (!is.na(n_lv) && n_lv < 10) nt <- c(nt, sprintf("sparse level: %s n=%d meals", lv, n_lv))
    if (is.null(r) || nrow(r) == 0) {
      nt <- c(nt, sprintf("%s not estimable (absent from data or fit failed)", lv))
      r <- data.frame(estimate = NA_real_, ci_low = NA_real_, ci_high = NA_real_, p_value = NA_real_)
    }
    data.frame(rq = "RQ1",
               estimate_id = paste0(id_prefix, lv, "_vs_hand"),
               description = sprintf("%s: rate ratio %s vs hand", desc_prefix, lv),
               estimate = r$estimate[1], ci_low = r$ci_low[1], ci_high = r$ci_high[1],
               p_value = r$p_value[1], scale = "ratio",
               confirmatory = confirmatory[[lv]],
               n_meals = n_meals, n_participants = n_part,
               note = paste(unique(nt), collapse = "; "),
               stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

rq1_na_rows <- function(note) {
  ids <- c(paste0("rq1_rr_", c("fork", "mixed", "spoon"), "_vs_hand"), "rq1_utensil_omnibus",
           paste0("rq1_sig_rr_", c("fork", "mixed", "spoon"), "_vs_hand"))
  data.frame(rq = "RQ1", estimate_id = ids, description = "not computed",
             estimate = NA_real_, ci_low = NA_real_, ci_high = NA_real_, p_value = NA_real_,
             scale = c(rep("ratio", 3), "test_statistic", rep("ratio", 3)),
             confirmatory = c(TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE),
             n_meals = NA_integer_, n_participants = NA_integer_, note = note,
             stringsAsFactors = FALSE)
}

# Primary diary-count model for a variant. Returns list(headline, table, test, built, fitres).
rq1_run_primary <- function(data, v, keep_fits = FALSE) {
  built <- rq1_build_datasets(data, v)
  dsets <- built$datasets
  d1 <- dsets[[1]]
  rhs <- rq1_rhs(d1)
  fr <- rq1_fit_pooled(dsets, rhs, family = v$family,
                       use_weights = v$rounded_resolved == "down-weight", keep_fits = keep_fits)
  n_meals <- nrow(d1)
  n_part <- nlevels(droplevels(d1$participant))
  counts <- as.list(table(d1$utensil))
  counted_counts <- as.list(table(d1$utensil[!d1$imputed]))
  label <- sprintf("NB GLMM (%s), %s, rounded=%s", v$family,
                   if (v$missing_resolved == "mi") sprintf("MI m=%d", v$m) else "complete cases",
                   v$rounded_resolved)
  note_common <- c(label, fr$notes)
  if (v$missing_resolved == "mi") {
    note_common <- c(note_common, sprintf("observed counts by utensil: %s",
                     paste(sprintf("%s=%s", names(counted_counts), unlist(counted_counts)), collapse = ", ")))
  }
  conf <- list(fork = TRUE, mixed = TRUE, spoon = FALSE)
  rows <- rq1_contrast_rows(fr$table, "rq1_rr_", "Diary intake rate", conf, n_meals, n_part,
                            note_common = note_common,
                            counts = if (v$missing_resolved == "mi") counted_counts else counts)
  tst <- fr$test
  omni <- data.frame(rq = "RQ1", estimate_id = "rq1_utensil_omnibus",
                     description = sprintf("Diary intake rate: omnibus utensil test (%s, df1=%s, df2=%s)",
                                           if (is.null(tst)) "NA" else tst$type,
                                           if (is.null(tst)) "NA" else format(tst$df1),
                                           if (is.null(tst)) "NA" else format(round(tst$df2, 1))),
                     estimate = if (is.null(tst)) NA_real_ else tst$stat,
                     ci_low = NA_real_, ci_high = NA_real_,
                     p_value = if (is.null(tst)) NA_real_ else tst$p,
                     scale = "test_statistic", confirmatory = FALSE,
                     n_meals = n_meals, n_participants = n_part,
                     note = paste(note_common, collapse = "; "), stringsAsFactors = FALSE)
  list(headline = rbind(rows, omni), table = fr$table, test = tst, built = built,
       fitres = fr, rhs = rhs, label = label)
}

# ---------------------------------------------------------------------------
# signal-count model (secondary)
# ---------------------------------------------------------------------------

# Signal-based sample (plan §7): analysis_ok meals of non-calibration
# participants with a signal count. Calibration participants are excluded
# because PEAK_PROM_DEG was tuned on their meals against the diary counts.
rq1_signal_mask <- function(d_all) {
  (d_all$analysis_ok %in% TRUE) & !(d_all$is_calibration %in% TRUE) & !is.na(d_all$sig_count)
}

rq1_signal_data <- function(d_all) {
  s <- d_all[rq1_signal_mask(d_all), , drop = FALSE]
  s$y <- s$sig_count
  s$imputed <- FALSE
  rq1_drop_levels(s)
}

rq1_bias_notes <- function(utensil_bias) {
  out <- list()
  if (is.null(utensil_bias) || !nrow(utensil_bias)) return(out)
  flag <- rq1_as_lgl(utensil_bias$bias_flag) %in% TRUE
  for (i in which(flag)) {
    u <- as.character(utensil_bias$utensil[i])
    out[[u]] <- sprintf("RQ2 detection bias flag for %s (recall %.2f [%.2f, %.2f])", u,
                        as.numeric(utensil_bias$recall[i]), as.numeric(utensil_bias$recall_ci_low[i]),
                        as.numeric(utensil_bias$recall_ci_high[i]))
  }
  out
}

rq1_run_signal <- function(data, v, keep_fits = FALSE) {
  d_all <- rq1_prepare(data, v)
  s <- rq1_signal_data(d_all)
  rhs <- rq1_rhs(s)
  fr <- rq1_fit_pooled(list(s), rhs, family = v$family, keep_fits = keep_fits)
  bias <- rq1_bias_notes(data$utensil_bias)
  common <- c(sprintf("NB GLMM (%s), signal gesture count (%s), analysis_ok non-calibration meals",
                      v$family, if (identical(v$prominence, "plus2.5")) "prominence +2.5 deg" else "frozen prominence"),
              fr$notes)
  if (!is.null(bias[["hand"]])) common <- c(common, paste("reference:", bias[["hand"]]))
  rows <- rq1_contrast_rows(fr$table, "rq1_sig_rr_", "Signal gesture rate",
                            list(fork = FALSE, mixed = FALSE, spoon = FALSE),
                            nrow(s), nlevels(droplevels(s$participant)),
                            note_common = common, level_notes = bias,
                            counts = as.list(table(s$utensil)))
  list(headline = rows, table = fr$table, data = s, fitres = fr, rhs = rhs)
}

# ---------------------------------------------------------------------------
# headline function (contract)
# ---------------------------------------------------------------------------

headline_fit_rq1 <- function(data, variant = list()) {
  if (!is.null(variant[["bout_gap_s"]])) {
    # INTERFACES.md: variants that do not apply return NA rows with a note.
    return(rq1_na_rows(sprintf("bout_gap_s=%s does not apply to RQ1 (RQ3 only); not computed",
                               format(variant[["bout_gap_s"]]))))
  }
  if (!is.null(variant$prominence) && !variant$prominence %in% c("frozen", "plus2.5")) {
    return(rq1_na_rows(sprintf("prominence=%s requires rerunning stage 01; not computed",
                               variant$prominence)))
  }
  v <- rq1_resolve_variant(data, variant)
  prim <- tryCatch(rq1_run_primary(data, v)$headline,
                   error = function(e) rq1_na_rows(paste("primary fit failed:", conditionMessage(e)))[1:4, ])
  sig <- tryCatch(rq1_run_signal(data, v)$headline,
                  error = function(e) rq1_na_rows(paste("signal fit failed:", conditionMessage(e)))[5:7, ])
  if (identical(v$prominence, "plus2.5")) {
    prim$note <- paste0(prim$note, "; prominence affects only the MI auxiliary variable here")
  }
  out <- rbind(prim, sig)
  rownames(out) <- NULL
  out[, RQ1_HEADLINE_COLS]
}

# ---------------------------------------------------------------------------
# supporting models used by the notebook
# ---------------------------------------------------------------------------

# Within-between (Mundlak) model on uses_* indicators.
rq1_fit_within_between <- function(d, family = "nbinom2", use_weights = FALSE, min_n = 3L,
                                   source = c("sample", "step03")) {
  source <- match.arg(source)
  types <- c("hand", "fork", "spoon", "chopsticks")
  keep <- character(0)
  for (t in types) {
    col <- paste0("uses_", t)
    if (!col %in% names(d)) next
    u <- as.numeric(rq1_as_lgl(d[[col]]) %in% TRUE)
    if (sum(u) >= min_n && sum(1 - u) >= min_n) {
      keep <- c(keep, t)
      if (source == "sample") {
        pm <- stats::ave(u, d$participant)
        d[[paste0("ps_", t)]] <- pm
        d[[paste0("ws_", t)]] <- u - pm
      }
    }
  }
  if (!length(keep)) stop("no uses_* indicator with enough variation")
  wp <- if (source == "sample") c("ws_", "ps_") else c("w_", "p_")
  terms <- c(paste0(wp[1], keep), paste0(wp[2], keep))
  if (source == "step03") {
    miss <- setdiff(terms, names(d))
    if (length(miss)) stop("missing step-03 columns: ", paste(miss, collapse = ", "))
  }
  if (nlevels(droplevels(d$tod_c)) > 1) terms <- c(terms, "tod_c")
  fit <- rq1_fit_glmm(d, "y", paste(terms, collapse = " + "), family, use_weights = use_weights)
  list(fit = fit, indicators = keep, data = d)
}

# Duration model: log duration ~ utensil + tod_c + (1|participant), Gaussian.
rq1_fit_duration <- function(d) {
  rq1_fit_glmm(d, "log_duration", rq1_rhs(d), family = "gaussian", offset = FALSE)
}

# Stacked diary/signal model: long format, source x utensil, meal random effect,
# source-specific dispersion. Only meals with both counts: counted and in the
# signal sample (analysis_ok, non-calibration; rq1_signal_mask()).
rq1_stack_data <- function(d_all) {
  b <- d_all[d_all$counted & rq1_signal_mask(d_all), , drop = FALSE]
  keep <- c("meal_id", "participant", "utensil", "tod_c", "log_duration")
  long <- rbind(data.frame(b[, keep], source = "diary", y = b$y_obs, stringsAsFactors = FALSE),
                data.frame(b[, keep], source = "signal", y = b$sig_count, stringsAsFactors = FALSE))
  long$source <- factor(long$source, levels = c("diary", "signal"))
  long$meal_id <- factor(long$meal_id)
  rq1_drop_levels(long)
}

rq1_fit_stacked <- function(long, family = "nbinom2") {
  rhs <- "source * utensil"
  if (nlevels(droplevels(long$tod_c)) > 1) rhs <- paste(rhs, "+ tod_c")
  rq1_fit_glmm(long, "y", rhs, family, re = "(1 | participant) + (1 | meal_id)",
               dispformula = ~ source)
}

# Linear combination w'b on the log scale -> ratio-scale row.
rq1_lincomb <- function(cf, w, term) {
  w <- w[names(w) %in% names(cf$b)]
  if (!length(w)) return(rq1_term_table(term, NA_real_, NA_real_))
  est <- sum(cf$b[names(w)] * w)
  se <- sqrt(as.numeric(t(w) %*% cf$V[names(w), names(w), drop = FALSE] %*% w))
  rq1_term_table(term, est, se)
}

rq1_stacked_table <- function(fit) {
  cf <- rq1_coefs(fit)
  levs <- setdiff(levels(fit$frame$utensil), "hand")
  out <- list()
  for (lv in levs) {
    u <- paste0("utensil", lv)
    ia <- paste0("sourcesignal:utensil", lv)
    out[[length(out) + 1]] <- rq1_lincomb(cf, stats::setNames(1, u), paste0("diary:", u))
    out[[length(out) + 1]] <- rq1_lincomb(cf, stats::setNames(c(1, 1), c(u, ia)), paste0("signal:", u))
    out[[length(out) + 1]] <- rq1_lincomb(cf, stats::setNames(1, ia), paste0("signal_vs_diary:", u))
  }
  do.call(rbind, out)
}

# Parametric bootstrap (simulate from the fit, refit, percentile CIs).
rq1_param_boot <- function(fit, d, rhs, family = "nbinom2", use_weights = FALSE,
                           B = 999L, seed = RQ1_SEED_DEFAULT, level = 0.95) {
  b0 <- glmmTMB::fixef(fit)$cond
  rq1_with_seed(seed, function() {
    sims <- stats::simulate(fit, nsim = B)
    est <- matrix(NA_real_, nrow = B, ncol = length(b0), dimnames = list(NULL, names(b0)))
    for (i in seq_len(B)) {
      db <- d
      db$y <- as.integer(sims[[i]])
      fb <- rq1_safe_fit(db, "y", rhs, family, use_weights = use_weights)
      if (!inherits(fb, "rq1_failed_fit") && rq1_converged(fb)) {
        bi <- glmmTMB::fixef(fb)$cond
        est[i, intersect(names(bi), names(b0))] <- bi[intersect(names(bi), names(b0))]
      }
    }
    ok <- stats::complete.cases(est)
    a <- (1 - level) / 2
    qs <- apply(est[ok, , drop = FALSE], 2, stats::quantile, probs = c(a, 1 - a), na.rm = TRUE)
    tab <- data.frame(term = names(b0), log_est = unname(b0), estimate = exp(unname(b0)),
                      ci_low = exp(qs[1, ]), ci_high = exp(qs[2, ]),
                      p_value = NA_real_, stringsAsFactors = FALSE)
    # two-sided bootstrap p for H0: beta = 0 (share of centred draws beyond |b0|)
    for (j in seq_along(b0)) {
      dj <- est[ok, j] - mean(est[ok, j])
      tab$p_value[j] <- (1 + sum(abs(dj) >= abs(b0[j]))) / (1 + sum(ok))
    }
    rownames(tab) <- NULL
    list(table = tab, draws = est, n_ok = sum(ok), B = B)
  })
}
