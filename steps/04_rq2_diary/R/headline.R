# Step 04 (RQ2, diary reliability): headline models.
#
# Sourced by steps/04_rq2_diary/04_rq2_diary.ipynb and by step 09 (robustness).
# Pure functions: nothing here writes files. RNG state is restored after every
# seeded call (rq2_with_seed), so sourcing/calling does not disturb the caller.
#
# Public interface (steps/INTERFACES.md):
#   load_inputs_rq2(root)                     -> list(meals, outliers)
#   headline_fit_rq2(data, variant = list())  -> data.frame (headline-estimate format + note)
#
# Component functions used by the notebook (same code path as the headline):
#   rq2_apply_variant, rq2_prepare, rq2_fit_missingness, rq2_heaping,
#   rq2_fit_agreement, rq2_fit_reactivity, rq2_fit_latency, rq2_outliers,
#   rq2_decide, rq2_headline_table, rq2_run_all
#
# Packages: glmmTMB (all mixed models), robustbase (covMcd), arrow (read_parquet).
# Method choices are documented in steps/04_rq2_diary/research/*.md.

RQ2_SEED <- 20260404L
RQ2_MC_B <- 10000L                 # Monte-Carlo replicates for chi-square p-values
RQ2_ALPHA <- 0.05                  # decision threshold (research/rq2-decision-rules.md)
RQ2_MIN_LEVEL_N <- 5L              # tod_block levels with fewer meals are merged
RQ2_MCD_ALPHA <- 0.75              # MCD subset fraction h/n (research/mcd-outliers.md)
RQ2_MCD_QUANTILE <- 0.975          # chi-square cut-off quantile for robust distances
RQ2_UTENSIL_LEVELS <- c("hand", "fork", "mixed", "spoon")
RQ2_TOD_LEVELS <- c("morning", "midday", "afternoon", "evening", "night")

RQ2_HEADLINE_COLS <- c("rq", "estimate_id", "description", "estimate", "ci_low",
                       "ci_high", "p_value", "scale", "confirmatory", "n_meals",
                       "n_participants", "note")

# ---------------------------------------------------------------------------
# Utilities
# ---------------------------------------------------------------------------

rq2_find_root <- function(start = getwd()) {
  d <- normalizePath(start, winslash = "/", mustWork = TRUE)
  repeat {
    if (file.exists(file.path(d, "CLAUDE.md"))) return(d)
    parent <- dirname(d)
    if (identical(parent, d)) stop("CLAUDE.md not found above ", start)
    d <- parent
  }
}

rq2_as_lgl <- function(x) {
  if (is.logical(x)) return(x)
  if (is.numeric(x)) return(ifelse(is.na(x), NA, x != 0))
  s <- toupper(trimws(as.character(x)))
  out <- rep(NA, length(s))
  out[s %in% c("TRUE", "T", "1", "YES")] <- TRUE
  out[s %in% c("FALSE", "F", "0", "NO")] <- FALSE
  out
}

rq2_false_if_na <- function(x) { x <- rq2_as_lgl(x); x[is.na(x)] <- FALSE; x }

# Evaluate expr with a fixed seed and restore the caller's RNG state afterwards.
rq2_with_seed <- function(seed, expr) {
  had <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  old <- if (had) get(".Random.seed", envir = globalenv(), inherits = FALSE) else NULL
  on.exit({
    if (had) assign(".Random.seed", old, envir = globalenv())
    else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE))
      rm(".Random.seed", envir = globalenv())
  }, add = TRUE)
  set.seed(seed)
  expr
}

# Wald table for the conditional fixed effects of a glmmTMB fit.
rq2_wald <- function(fit, exponentiate = FALSE) {
  cf <- glmmTMB::fixef(fit)$cond
  se <- sqrt(diag(stats::vcov(fit)$cond))
  q <- stats::qnorm(0.975)
  out <- data.frame(term = names(cf), estimate = unname(cf), se = unname(se),
                    ci_low = unname(cf - q * se), ci_high = unname(cf + q * se),
                    p_value = unname(2 * stats::pnorm(-abs(cf / se))),
                    stringsAsFactors = FALSE)
  if (exponentiate) out[c("estimate", "ci_low", "ci_high")] <- exp(out[c("estimate", "ci_low", "ci_high")])
  rownames(out) <- NULL
  out
}

rq2_converged <- function(fit) {
  isTRUE(fit$fit$convergence == 0) && isTRUE(fit$sdr$pdHess)
}

# Keep only terms that are estimable in d (>= 2 levels / non-zero variance).
rq2_usable_terms <- function(d, terms) {
  ok <- vapply(terms, function(t) {
    x <- d[[t]]
    if (is.null(x)) return(FALSE)
    if (is.factor(x)) return(nlevels(droplevels(x)) >= 2)
    if (is.logical(x)) return(length(unique(stats::na.omit(x))) >= 2)
    v <- stats::var(x, na.rm = TRUE)
    is.finite(v) && v > 0
  }, logical(1))
  terms[ok]
}

rq2_formula <- function(response, terms, re = "(1 | participant)", offset = NULL) {
  rhs <- c(if (length(terms)) terms else "1", offset, re)
  stats::as.formula(paste(response, "~", paste(rhs, collapse = " + ")))
}

rq2_row <- function(estimate_id, description, estimate = NA_real_, ci_low = NA_real_,
                    ci_high = NA_real_, p_value = NA_real_, scale = NA_character_,
                    confirmatory = FALSE, n_meals = NA_integer_,
                    n_participants = NA_integer_, note = "") {
  data.frame(rq = "RQ2", estimate_id = estimate_id, description = description,
             estimate = as.numeric(estimate), ci_low = as.numeric(ci_low),
             ci_high = as.numeric(ci_high), p_value = as.numeric(p_value),
             scale = scale, confirmatory = confirmatory,
             n_meals = as.integer(n_meals), n_participants = as.integer(n_participants),
             note = note, stringsAsFactors = FALSE)
}

rq2_n_part <- function(d) length(unique(as.character(d$participant)))

# ---------------------------------------------------------------------------
# Inputs, variants, preparation
# ---------------------------------------------------------------------------

load_inputs_rq2 <- function(root) {
  meals_path <- file.path(root, "steps", "03_derived_tables", "outputs", "meals_analysis.parquet")
  if (!file.exists(meals_path)) stop("missing input: ", meals_path)
  meals <- as.data.frame(arrow::read_parquet(meals_path))
  out_path <- file.path(root, "steps", "04_rq2_diary", "outputs", "rq2_outliers.csv")
  outliers <- if (file.exists(out_path)) {
    o <- utils::read.csv(out_path, stringsAsFactors = FALSE)
    for (cc in c("out_univariate", "out_mcd", "out_any")) o[[cc]] <- rq2_as_lgl(o[[cc]])
    o
  } else NULL
  list(meals = meals, outliers = outliers)
}

rq2_default_variant <- function() {
  list(exclude_participant = NULL, exclude_rq2_outliers = FALSE, missing = "primary",
       exclude_low_agreement = FALSE, prominence = "frozen")
}

# Applies the subset-type variants; returns list(meals, variant, gesture_col, note, skip).
rq2_apply_variant <- function(data, variant = list()) {
  v <- utils::modifyList(rq2_default_variant(), variant)
  m <- data$meals
  notes <- character()
  skip <- FALSE
  if (!is.null(v$exclude_participant)) {
    m <- m[!(as.character(m$participant) %in% v$exclude_participant), , drop = FALSE]
    notes <- c(notes, paste0("excluded participant(s) ", paste(v$exclude_participant, collapse = ",")))
  }
  if (isTRUE(v$exclude_rq2_outliers)) {
    if (is.null(data$outliers)) {
      skip <- TRUE
      notes <- c(notes, "rq2_outliers.csv not available; run step 04 first")
    } else {
      drop_ids <- data$outliers$meal_id[rq2_false_if_na(data$outliers$out_any)]
      m <- m[!(m$meal_id %in% drop_ids), , drop = FALSE]
      notes <- c(notes, paste0("excluded ", length(drop_ids), " RQ2 outlier meals"))
    }
  }
  if (isTRUE(v$exclude_low_agreement)) {
    m <- m[!rq2_false_if_na(m$low_agreement), , drop = FALSE]
    notes <- c(notes, "excluded low-agreement meals")
  }
  if (!identical(v$missing, "primary")) {
    notes <- c(notes, paste0("missing='", v$missing, "' not applicable to RQ2 (RQ2 sets the missing-data decision); estimates equal the primary analysis on this subset"))
  }
  gcol <- switch(as.character(v$prominence),
                 frozen = "n_gestures",
                 plus2.5 = "n_gestures_prom_plus",
                 { skip <- TRUE
                   notes <- c(notes, paste0("prominence='", v$prominence, "' not computed (requires rerunning stage 01)"))
                   "n_gestures" })
  if (identical(v$prominence, "plus2.5")) notes <- c(notes, "signal counts use n_gestures_prom_plus")
  list(meals = m, variant = v, gesture_col = gcol, note = paste(notes, collapse = "; "), skip = skip)
}

# Merge tod_block levels with < RQ2_MIN_LEVEL_N meals into the preceding level
# (the first level merges into the next one). Mapping is kept in attr "merged".
rq2_collapse_tod <- function(x, min_n = RQ2_MIN_LEVEL_N) {
  x <- droplevels(factor(as.character(x), levels = RQ2_TOD_LEVELS))
  merged <- character()
  repeat {
    tab <- table(x)
    if (length(tab) <= 2) break
    small <- names(tab)[tab < min_n]
    if (!length(small)) break
    s <- small[length(small)]
    levs <- levels(x)
    i <- match(s, levs)
    target <- if (i > 1) levs[i - 1] else levs[i + 1]
    x[x == s] <- target
    x <- droplevels(x)
    merged <- c(merged, paste0(s, "->", target))
  }
  attr(x, "merged") <- merged
  x
}

rq2_prepare <- function(meals) {
  d <- meals
  d$participant <- factor(as.character(d$participant))
  d$counted <- !rq2_as_lgl(d$count_missing)
  d$missing <- as.integer(!d$counted)
  d$counted_i <- as.integer(d$counted)
  d$utensil <- droplevels(factor(as.character(d$utensil), levels = RQ2_UTENSIL_LEVELS))
  tod <- rq2_collapse_tod(d$tod_block)
  d$tod2 <- tod
  attr(d, "tod_merged") <- attr(tod, "merged")
  d$study_day_z <- as.numeric(scale(d$study_day))
  d$meal_index_z <- as.numeric(scale(d$meal_index))
  if (is.null(d$log_duration)) d$log_duration <- log(d$duration_min)
  d$analysis_ok <- rq2_false_if_na(d$analysis_ok)
  d$is_calibration <- rq2_false_if_na(d$is_calibration)
  d$low_agreement <- rq2_false_if_na(d$low_agreement)
  d$rounded <- rq2_as_lgl(d$rounded_count)
  d$rounded[!d$counted] <- NA
  d
}

# ---------------------------------------------------------------------------
# (1) Missingness GLMM (all meals)
# ---------------------------------------------------------------------------

rq2_fit_missingness <- function(d) {
  cand <- c("utensil", "log_duration", "tod2", "study_day_z", "meal_index_z")
  terms <- rq2_usable_terms(d, cand)
  f_full <- rq2_formula("missing", terms)
  f_null <- rq2_formula("missing", character())
  full <- glmmTMB::glmmTMB(f_full, data = d, family = stats::binomial())
  null <- glmmTMB::glmmTMB(f_null, data = d, family = stats::binomial())
  glm_fixed <- stats::glm(rq2_formula("missing", terms, re = NULL), data = d,
                          family = stats::binomial())
  ll_full <- as.numeric(stats::logLik(full))
  df_full <- attr(stats::logLik(full), "df")
  # joint LRT of all fixed covariates (participant intercept kept in both models)
  lr_fixed <- 2 * (ll_full - as.numeric(stats::logLik(null)))
  df_fixed <- df_full - attr(stats::logLik(null), "df")
  p_fixed <- stats::pchisq(lr_fixed, df_fixed, lower.tail = FALSE)
  # LRT of the participant variance (boundary: 50:50 mixture of chi2_0 and chi2_1)
  lr_re <- max(0, 2 * (ll_full - as.numeric(stats::logLik(glm_fixed))))
  p_re <- 0.5 * stats::pchisq(lr_re, 1, lower.tail = FALSE)
  # per-term LRTs (drop one term at a time)
  term_lrt <- do.call(rbind, lapply(terms, function(t) {
    red <- glmmTMB::glmmTMB(rq2_formula("missing", setdiff(terms, t)), data = d,
                            family = stats::binomial())
    lr <- 2 * (ll_full - as.numeric(stats::logLik(red)))
    df <- df_full - attr(stats::logLik(red), "df")
    data.frame(term = t, lr_chisq = lr, df = df,
               p_value = stats::pchisq(lr, df, lower.tail = FALSE), stringsAsFactors = FALSE)
  }))
  lrt <- rbind(
    data.frame(term = "all fixed covariates (joint)", lr_chisq = lr_fixed, df = df_fixed,
               p_value = p_fixed, stringsAsFactors = FALSE),
    term_lrt,
    data.frame(term = "participant variance (boundary LRT)", lr_chisq = lr_re, df = 1,
               p_value = p_re, stringsAsFactors = FALSE))
  sigma2 <- as.numeric(glmmTMB::VarCorr(full)$cond$participant[1, 1])
  list(model = full, null_model = null, glm_fixed = glm_fixed, terms = terms,
       formula = f_full, or_table = rq2_wald(full, exponentiate = TRUE), lrt = lrt,
       lr_fixed = lr_fixed, df_fixed = df_fixed, p_fixed = p_fixed,
       lr_re = lr_re, p_re = p_re, sigma2_participant = sigma2,
       icc_latent = sigma2 / (sigma2 + pi^2 / 3),
       converged = rq2_converged(full), n = nrow(d), n_missing = sum(d$missing),
       n_participants = rq2_n_part(d),
       tod_merged = attr(d, "tod_merged"))
}

# ---------------------------------------------------------------------------
# (2) Heaping indices and last-digit tests (counted meals)
# ---------------------------------------------------------------------------

# Whipple-type index for multiples of `base`: counts are grouped into blocks of
# `base` consecutive integers centred on each multiple (k >= 1), so every block
# holds exactly one multiple; under local smoothness the expected share is 1/base.
rq2_whipple <- function(x, base) {
  x <- x[is.finite(x)]
  half <- floor(base / 2)
  k <- floor((x + half) / base)
  xin <- x[k >= 1]
  n <- length(xin)
  hits <- sum(xin %% base == 0)
  if (n == 0) return(data.frame(base = base, n_in_range = 0, n_multiples = 0, share = NA,
                                expected_share = 1 / base, index = NA, ci_low = NA,
                                ci_high = NA, p_value = NA))
  bt <- stats::binom.test(hits, n, p = 1 / base, alternative = "greater")
  ci <- stats::binom.test(hits, n, p = 1 / base)$conf.int   # two-sided Clopper-Pearson
  data.frame(base = base, n_in_range = n, n_multiples = hits, share = hits / n,
             expected_share = 1 / base, index = 100 * base * hits / n,
             ci_low = 100 * base * ci[1], ci_high = 100 * base * ci[2],
             p_value = bt$p.value)
}

# Zero-truncated negative-binomial (method of moments) last-digit reference.
rq2_nb_digit_ref <- function(x, xmax = 2000) {
  mu <- mean(x); v <- stats::var(x)
  grid <- 1:xmax
  pr <- if (is.finite(v) && v > mu) stats::dnbinom(grid, size = mu^2 / (v - mu), mu = mu)
        else stats::dpois(grid, mu)
  p <- tapply(pr, grid %% 10, sum)
  p <- p[as.character(0:9)]
  as.numeric(p / sum(p))
}

rq2_heaping <- function(d, B = RQ2_MC_B, seed = RQ2_SEED) {
  c_ <- d[d$counted & !is.na(d$intake_count), , drop = FALSE]
  x <- round(c_$intake_count)
  digit <- factor(x %% 10, levels = 0:9)
  obs <- as.numeric(table(digit))
  n <- sum(obs)
  pct <- 100 * obs / n
  myers <- 0.5 * sum(abs(pct - 10))
  p_ref <- rq2_nb_digit_ref(x)
  tests <- rq2_with_seed(seed, list(
    uniform = suppressWarnings(stats::chisq.test(obs, p = rep(0.1, 10), simulate.p.value = TRUE, B = B)),
    nb_ref = suppressWarnings(stats::chisq.test(obs, p = p_ref, simulate.p.value = TRUE, B = B))))
  w5 <- rq2_whipple(x, 5); w10 <- rq2_whipple(x, 10)
  digit_table <- data.frame(last_digit = 0:9, observed = obs, observed_pct = pct,
                            expected_uniform = n * 0.1, expected_nb = n * p_ref)
  by_part <- do.call(rbind, lapply(split(x, droplevels(c_$participant)), function(xx)
    data.frame(n_counted = length(xx), n_mult5 = sum(xx %% 5 == 0),
               share_mult5 = mean(xx %% 5 == 0), n_mult10 = sum(xx %% 10 == 0),
               share_mult10 = mean(xx %% 10 == 0))))
  by_part <- cbind(participant = rownames(by_part), by_part, stringsAsFactors = FALSE)
  rownames(by_part) <- NULL
  indices <- rbind(
    data.frame(index = "whipple5", estimate = w5$index, ci_low = w5$ci_low, ci_high = w5$ci_high,
               p_value = w5$p_value, n = w5$n_in_range,
               detail = sprintf("%d/%d multiples of 5 (expected share 0.20); exact binomial, one-sided", w5$n_multiples, w5$n_in_range)),
    data.frame(index = "whipple10", estimate = w10$index, ci_low = w10$ci_low, ci_high = w10$ci_high,
               p_value = w10$p_value, n = w10$n_in_range,
               detail = sprintf("%d/%d multiples of 10 (expected share 0.10); exact binomial, one-sided", w10$n_multiples, w10$n_in_range)),
    data.frame(index = "myers_lastdigit", estimate = myers, ci_low = NA, ci_high = NA,
               p_value = tests$uniform$p.value, n = n,
               detail = sprintf("0.5*sum|pct_d - 10|; Monte-Carlo chi2 vs uniform, X2 = %.2f, B = %d", unname(tests$uniform$statistic), B)),
    data.frame(index = "lastdigit_chisq_nb_ref", estimate = unname(tests$nb_ref$statistic), ci_low = NA, ci_high = NA,
               p_value = tests$nb_ref$p.value, n = n,
               detail = sprintf("Monte-Carlo chi2 vs zero-truncated NB last-digit reference, B = %d", B)))
  list(indices = indices, digit_table = digit_table, by_participant = by_part,
       whipple5 = w5, whipple10 = w10, myers = myers, chisq_uniform = tests$uniform,
       chisq_nb = tests$nb_ref, n = n, n_participants = rq2_n_part(c_), B = B, seed = seed)
}

# ---------------------------------------------------------------------------
# (3) Rounded vs exact counts: agreement with signal gesture counts
# ---------------------------------------------------------------------------

rq2_agreement_data <- function(d, gesture_col = "n_gestures", exclude_calibration = FALSE) {
  a <- d[d$counted & d$analysis_ok & !is.na(d$rounded) & !is.na(d[[gesture_col]]) &
           d[[gesture_col]] > 0 & d$intake_count > 0, , drop = FALSE]
  if (exclude_calibration) a <- a[!a$is_calibration, , drop = FALSE]
  a$signal_count <- a[[gesture_col]]
  a$log_ratio <- log(a$signal_count / a$intake_count)
  a$abs_log_ratio <- abs(a$log_ratio)
  a$participant <- droplevels(a$participant)
  a
}

rq2_fit_agreement <- function(d, gesture_col = "n_gestures", exclude_calibration = FALSE) {
  a <- rq2_agreement_data(d, gesture_col, exclude_calibration)
  n_r <- sum(a$rounded); n_e <- sum(!a$rounded)
  res <- list(data = a, n = nrow(a), n_participants = rq2_n_part(a), n_rounded = n_r,
              n_exact = n_e, ok = FALSE)
  if (n_r < 3 || n_e < 3 || nlevels(a$participant) < 2) {
    res$note <- sprintf("too few meals (rounded %d, exact %d)", n_r, n_e)
    return(res)
  }
  fit_abs <- glmmTMB::glmmTMB(abs_log_ratio ~ rounded + (1 | participant), data = a)
  fit_sgn <- glmmTMB::glmmTMB(log_ratio ~ rounded + (1 | participant), data = a)
  w_abs <- rq2_wald(fit_abs); w_sgn <- rq2_wald(fit_sgn)
  mse_e <- mean(a$log_ratio[!a$rounded]^2); mse_r <- mean(a$log_ratio[a$rounded]^2)
  desc <- do.call(rbind, lapply(c(FALSE, TRUE), function(r) {
    s <- a[a$rounded == r, ]
    data.frame(rounded = r, n_meals = nrow(s), n_participants = rq2_n_part(s),
               mean_log_ratio = mean(s$log_ratio), median_abs_log_ratio = stats::median(s$abs_log_ratio),
               mean_abs_log_ratio = mean(s$abs_log_ratio), rmse_log_ratio = sqrt(mean(s$log_ratio^2)))
  }))
  utils::modifyList(res, list(
    ok = TRUE, model_abs = fit_abs, model_signed = fit_sgn,
    diff_abs = w_abs[w_abs$term == "roundedTRUE", ], diff_signed = w_sgn[w_sgn$term == "roundedTRUE", ],
    mse_exact = mse_e, mse_rounded = mse_r,
    down_weight_factor = min(1, mse_e / mse_r), descriptives = desc,
    converged = rq2_converged(fit_abs) && rq2_converged(fit_sgn), note = ""))
}

# ---------------------------------------------------------------------------
# (4) Reactivity: signal gesture rate, counted vs uncounted meals
# ---------------------------------------------------------------------------

rq2_fit_reactivity <- function(d, gesture_col = "n_gestures") {
  r <- d[d$analysis_ok & !is.na(d[[gesture_col]]) & d$duration_min > 0, , drop = FALSE]
  r$participant <- droplevels(r$participant)
  r$y <- r[[gesture_col]]
  r$p_counted <- stats::ave(r$counted_i, r$participant)   # Mundlak person mean
  both <- tapply(r$counted_i, r$participant, function(z) length(unique(z)) == 2)
  res <- list(data = r, n = nrow(r), n_participants = rq2_n_part(r),
              n_participants_both = sum(both), n_counted = sum(r$counted), ok = FALSE)
  if (sum(r$counted) < 3 || sum(!r$counted) < 3 || sum(both) < 2) {
    res$note <- "too few counted/uncounted meals or participants with both"
    return(res)
  }
  terms <- c("counted_i", rq2_usable_terms(r, c("p_counted", "utensil", "tod2")))
  f <- rq2_formula("y", terms, offset = "offset(log_duration)")
  fit <- glmmTMB::glmmTMB(f, data = r, family = glmmTMB::nbinom2())
  w <- rq2_wald(fit, exponentiate = TRUE)
  utils::modifyList(res, list(ok = TRUE, model = fit, formula = f, rr_table = w,
                              rr = w[w$term == "counted_i", ], converged = rq2_converged(fit),
                              note = ""))
}

# ---------------------------------------------------------------------------
# (5) Onset / offset latency
# ---------------------------------------------------------------------------

rq2_latency_summary <- function(d) {
  l <- d[d$analysis_ok, , drop = FALSE]
  q <- function(x) stats::quantile(x, c(0.25, 0.5, 0.75, 0.9), na.rm = TRUE, names = FALSE)
  rows <- list()
  for (which in c("onset", "offset")) {
    col <- paste0(which, "_latency_s")
    groups <- list(all = rep(TRUE, nrow(l)), counted = l$counted, uncounted = !l$counted)
    for (g in names(groups)) {
      x <- l[[col]][groups[[g]]]
      qq <- q(x)
      rows[[length(rows) + 1]] <- data.frame(
        latency = which, group = g, n_meals = sum(!is.na(x)),
        n_negative = sum(x < 0, na.rm = TRUE), p25_s = qq[1], median_s = qq[2],
        p75_s = qq[3], p90_s = qq[4], mean_s = mean(x, na.rm = TRUE))
    }
  }
  do.call(rbind, rows)
}

rq2_fit_latency <- function(d, which = c("onset", "offset")) {
  which <- match.arg(which)
  col <- paste0(which, "_latency_s")
  l <- d[d$analysis_ok & !is.na(d[[col]]), , drop = FALSE]
  l$participant <- droplevels(l$participant)
  l$y <- log1p(pmax(l[[col]], 0))
  res <- list(which = which, n = nrow(l), n_participants = rq2_n_part(l), ok = FALSE)
  if (sum(l$counted) < 3 || sum(!l$counted) < 3 || nlevels(l$participant) < 2) {
    res$note <- "too few counted/uncounted meals"
    return(res)
  }
  terms <- c("counted_i", rq2_usable_terms(l, c("utensil", "log_duration")))
  f <- rq2_formula("y", terms)
  fit <- glmmTMB::glmmTMB(f, data = l)
  w <- rq2_wald(fit, exponentiate = TRUE)
  utils::modifyList(res, list(ok = TRUE, model = fit, formula = f, ratio_table = w,
                              ratio = w[w$term == "counted_i", ],
                              converged = rq2_converged(fit), note = ""))
}

# ---------------------------------------------------------------------------
# (6) Outlier flags: univariate (stage 01) + multivariate MCD
# ---------------------------------------------------------------------------

rq2_outliers <- function(d, mcd_alpha = RQ2_MCD_ALPHA, quantile = RQ2_MCD_QUANTILE,
                         seed = RQ2_SEED) {
  flag_cols <- c("out_duration_min", "out_rate_per_min", "out_intake_count")
  uni <- Reduce(`|`, lapply(flag_cols, function(cc) rq2_false_if_na(d[[cc]])))
  idx <- d$counted & !is.na(d$intake_count) & d$intake_count > 0 & d$duration_min > 0
  X <- cbind(log_count = log(d$intake_count[idx]), log_duration = log(d$duration_min[idx]))
  md2 <- rep(NA_real_, nrow(d))
  out_mcd <- rep(FALSE, nrow(d))
  cutoff <- stats::qchisq(quantile, df = ncol(X))
  mcd <- NULL
  if (sum(idx) >= 10) {
    mcd <- rq2_with_seed(seed, robustbase::covMcd(X, alpha = mcd_alpha))
    md2[idx] <- stats::mahalanobis(X, mcd$center, mcd$cov)
    out_mcd[idx] <- md2[idx] > cutoff
  }
  flags <- data.frame(meal_id = d$meal_id, participant = as.character(d$participant),
                      out_univariate = uni, out_mcd = out_mcd, out_any = uni | out_mcd,
                      stringsAsFactors = FALSE)
  detail <- cbind(flags,
                  data.frame(counted = d$counted, mcd_evaluable = idx,
                             out_duration_min = rq2_false_if_na(d$out_duration_min),
                             out_rate_per_min = rq2_false_if_na(d$out_rate_per_min),
                             out_intake_count = rq2_false_if_na(d$out_intake_count),
                             robust_d2 = md2, cutoff_d2 = cutoff))
  list(flags = flags, detail = detail, mcd = mcd, X = X, cutoff = cutoff,
       n_evaluable = sum(idx))
}

# ---------------------------------------------------------------------------
# Decisions (research/rq2-decision-rules.md)
# ---------------------------------------------------------------------------

rq2_decide <- function(miss, heap, agree, alpha = RQ2_ALPHA) {
  p_fixed <- miss$p_fixed; p_re <- miss$p_re
  mcar_rejected <- !isTRUE(miss$converged) || is.na(p_fixed) || is.na(p_re) ||
    p_fixed < alpha || p_re < alpha
  missing_mechanism <- if (mcar_rejected) "MAR-use-imputation" else "MCAR-plausible"
  heaping_detected <- isTRUE(heap$whipple5$p_value < alpha)
  rounded_worse <- isTRUE(agree$ok) && isTRUE(agree$diff_abs$p_value < alpha) &&
    isTRUE(agree$diff_abs$estimate > 0)
  rounded_counts <- if (!heaping_detected) "treat-as-exact" else if (rounded_worse) "down-weight" else "interval-censor"
  evidence <- list(
    alpha = alpha,
    missingness = list(
      lrt_fixed_chisq = miss$lr_fixed, lrt_fixed_df = miss$df_fixed, lrt_fixed_p = p_fixed,
      lrt_participant_chisq = miss$lr_re, lrt_participant_p = p_re,
      icc_latent = miss$icc_latent, converged = miss$converged,
      n_meals = miss$n, n_missing = miss$n_missing,
      formula = paste(deparse(miss$formula), collapse = " "),
      tod_merged = as.list(miss$tod_merged),
      rule = "MCAR-plausible only if the GLMM converged and both the joint LRT of the fixed covariates and the boundary LRT of the participant variance have p >= alpha; otherwise MAR-use-imputation"),
    heaping = list(
      whipple5 = heap$whipple5$index, whipple5_p = heap$whipple5$p_value,
      share_mult5 = heap$whipple5$share, whipple10 = heap$whipple10$index,
      whipple10_p = heap$whipple10$p_value, myers_lastdigit = heap$myers,
      lastdigit_chisq_uniform_p = heap$chisq_uniform$p.value,
      lastdigit_chisq_nb_p = heap$chisq_nb$p.value, n_counted = heap$n,
      heaping_detected = heaping_detected),
    rounding_agreement = list(
      computed = isTRUE(agree$ok),
      n_meals = agree$n, n_rounded = agree$n_rounded, n_exact = agree$n_exact,
      diff_abs_log_ratio = if (isTRUE(agree$ok)) agree$diff_abs$estimate else NA,
      diff_ci = if (isTRUE(agree$ok)) c(agree$diff_abs$ci_low, agree$diff_abs$ci_high) else NA,
      diff_p = if (isTRUE(agree$ok)) agree$diff_abs$p_value else NA,
      rounded_less_accurate = rounded_worse,
      down_weight_factor = if (isTRUE(agree$ok)) agree$down_weight_factor else NA,
      interval_halfwidth = 2,
      rule = "treat-as-exact if no heaping (one-sided exact binomial test of the multiple-of-5 share vs 0.2, p >= alpha); interval-censor ([c-2, c+2] for rounded counts) if heaping but rounded counts are not significantly less accurate; down-weight (weight = down_weight_factor for rounded counts) if heaping and the rounded-minus-exact difference in |log(signal/diary)| is > 0 with p < alpha"))
  list(missing_mechanism = missing_mechanism, rounded_counts = rounded_counts,
       evidence = evidence)
}

# ---------------------------------------------------------------------------
# Headline table
# ---------------------------------------------------------------------------

rq2_headline_table <- function(d, miss, heap, agree, agree_nc, react, lat_on, lat_off,
                               outl, note = "") {
  nt <- function(extra) paste(c(note[nzchar(note)], extra[nzchar(extra)]), collapse = "; ")
  rows <- list()
  add <- function(x) rows[[length(rows) + 1]] <<- x
  # missingness
  if (!is.null(miss$error)) {
    for (id in c("miss_lrt_covariates", "miss_or_log_duration", "miss_icc_participant"))
      add(rq2_row(id, "missingness GLMM", note = nt(miss$error)))
  } else {
    conv <- if (miss$converged) "" else "GLMM not converged (pdHess FALSE)"
    add(rq2_row("miss_lrt_covariates",
                "Missingness GLMM: joint LRT of utensil, log duration, time of day, study day, meal index (LR chi-square)",
                miss$lr_fixed, p_value = miss$p_fixed, scale = "chisq", confirmatory = TRUE,
                n_meals = miss$n, n_participants = miss$n_participants,
                note = nt(c(paste0("df = ", miss$df_fixed), conv))))
    o <- miss$or_table[miss$or_table$term == "log_duration", ]
    add(rq2_row("miss_or_log_duration", "Missingness GLMM: odds ratio of a missing count per unit log meal duration",
                if (nrow(o)) o$estimate else NA, if (nrow(o)) o$ci_low else NA,
                if (nrow(o)) o$ci_high else NA, if (nrow(o)) o$p_value else NA,
                scale = "odds_ratio", n_meals = miss$n, n_participants = miss$n_participants,
                note = nt(conv)))
    add(rq2_row("miss_icc_participant", "Missingness GLMM: latent-scale ICC of participant (p = boundary LRT of the variance)",
                miss$icc_latent, p_value = miss$p_re, scale = "icc", n_meals = miss$n,
                n_participants = miss$n_participants, note = nt(conv)))
  }
  # heaping
  if (!is.null(heap$error)) {
    for (id in c("heap_whipple5", "heap_whipple10", "heap_myers_lastdigit"))
      add(rq2_row(id, "heaping", note = nt(heap$error)))
  } else {
    add(rq2_row("heap_whipple5", "Whipple-type heaping index for multiples of 5 (100 = no heaping, 500 = all)",
                heap$whipple5$index, heap$whipple5$ci_low, heap$whipple5$ci_high, heap$whipple5$p_value,
                scale = "index", confirmatory = TRUE, n_meals = heap$whipple5$n_in_range,
                n_participants = heap$n_participants, note = nt("p: one-sided exact binomial vs share 0.2")))
    add(rq2_row("heap_whipple10", "Whipple-type heaping index for multiples of 10 (100 = no heaping, 1000 = all)",
                heap$whipple10$index, heap$whipple10$ci_low, heap$whipple10$ci_high, heap$whipple10$p_value,
                scale = "index", n_meals = heap$whipple10$n_in_range,
                n_participants = heap$n_participants, note = nt("p: one-sided exact binomial vs share 0.1")))
    add(rq2_row("heap_myers_lastdigit", "Myers-type last-digit index (0 = uniform digits, 90 = one digit)",
                heap$myers, p_value = heap$chisq_uniform$p.value, scale = "index",
                n_meals = heap$n, n_participants = heap$n_participants,
                note = nt(sprintf("p: Monte-Carlo chi-square vs uniform, B = %d", heap$B))))
  }
  # agreement
  for (ag in list(list(x = agree, id = "agree_rounded_abslog_diff", conf = TRUE, lab = ""),
                  list(x = agree_nc, id = "agree_rounded_abslog_diff_noncalib", conf = FALSE,
                       lab = " (non-calibration participants)"))) {
    a <- ag$x
    desc <- paste0("Difference in mean |log(signal/diary count)|, rounded minus exact counts (LMM)", ag$lab)
    if (!isTRUE(a$ok)) {
      add(rq2_row(ag$id, desc, scale = "difference", confirmatory = ag$conf,
                  n_meals = a$n, n_participants = a$n_participants,
                  note = nt(if (!is.null(a$error)) a$error else a$note)))
    } else {
      add(rq2_row(ag$id, desc, a$diff_abs$estimate, a$diff_abs$ci_low, a$diff_abs$ci_high,
                  a$diff_abs$p_value, scale = "difference", confirmatory = ag$conf,
                  n_meals = a$n, n_participants = a$n_participants,
                  note = nt(c(sprintf("rounded %d, exact %d", a$n_rounded, a$n_exact),
                              if (a$converged) "" else "not converged"))))
    }
  }
  # reactivity
  desc <- "Reactivity: signal gesture rate ratio, counted vs uncounted meals (within-person, NB GLMM)"
  if (!isTRUE(react$ok)) {
    add(rq2_row("react_rate_ratio", desc, scale = "ratio", confirmatory = TRUE,
                n_meals = react$n, n_participants = react$n_participants,
                note = nt(if (!is.null(react$error)) react$error else react$note)))
  } else {
    add(rq2_row("react_rate_ratio", desc, react$rr$estimate, react$rr$ci_low, react$rr$ci_high,
                react$rr$p_value, scale = "ratio", confirmatory = TRUE, n_meals = react$n,
                n_participants = react$n_participants,
                note = nt(c(sprintf("%d participants with both meal types", react$n_participants_both),
                            if (react$converged) "" else "not converged"))))
  }
  # latency
  for (lt in list(lat_on, lat_off)) {
    id <- paste0("latency_", lt$which, "_ratio")
    desc <- sprintf("%s latency: ratio of geometric mean (latency + 1 s), counted vs uncounted (LMM)",
                    if (lt$which == "onset") "Onset" else "Offset")
    if (!isTRUE(lt$ok)) {
      add(rq2_row(id, desc, scale = "ratio", n_meals = lt$n, n_participants = lt$n_participants,
                  note = nt(if (!is.null(lt$error)) lt$error else lt$note)))
    } else {
      add(rq2_row(id, desc, lt$ratio$estimate, lt$ratio$ci_low, lt$ratio$ci_high, lt$ratio$p_value,
                  scale = "ratio", n_meals = lt$n, n_participants = lt$n_participants,
                  note = nt(if (lt$converged) "" else "not converged")))
    }
  }
  # outliers
  if (!is.null(outl$error)) {
    add(rq2_row("outlier_share_any", "Share of meals flagged as outliers", scale = "probability",
                note = nt(outl$error)))
  } else {
    k <- sum(outl$flags$out_any); n <- nrow(outl$flags)
    ci <- if (n > 0) stats::binom.test(k, n)$conf.int else c(NA, NA)
    add(rq2_row("outlier_share_any", "Share of meals flagged as outliers (univariate stage-01 flags or MCD)",
                k / n, ci[1], ci[2], scale = "probability", n_meals = n,
                n_participants = rq2_n_part(d),
                note = nt(sprintf("univariate %d, MCD %d (of %d evaluable)", sum(outl$flags$out_univariate),
                                  sum(outl$flags$out_mcd), outl$n_evaluable))))
  }
  out <- do.call(rbind, rows)
  out[, RQ2_HEADLINE_COLS]
}

rq2_empty_headline <- function(note) {
  ids <- c("miss_lrt_covariates", "miss_or_log_duration", "miss_icc_participant",
           "heap_whipple5", "heap_whipple10", "heap_myers_lastdigit",
           "agree_rounded_abslog_diff", "agree_rounded_abslog_diff_noncalib",
           "react_rate_ratio", "latency_onset_ratio", "latency_offset_ratio",
           "outlier_share_any")
  conf <- ids %in% c("miss_lrt_covariates", "heap_whipple5", "agree_rounded_abslog_diff", "react_rate_ratio")
  out <- do.call(rbind, lapply(seq_along(ids), function(i)
    rq2_row(ids[i], "not computed", confirmatory = conf[i], note = note)))
  out[, RQ2_HEADLINE_COLS]
}

# Run every component; errors in one component become NA rows with a note.
rq2_run_all <- function(data, variant = list()) {
  av <- rq2_apply_variant(data, variant)
  if (av$skip) return(list(headline = rq2_empty_headline(av$note), variant = av))
  d <- rq2_prepare(av$meals)
  safe <- function(expr) tryCatch(expr, error = function(e) list(error = conditionMessage(e), ok = FALSE))
  miss <- safe(rq2_fit_missingness(d))
  heap <- safe(rq2_heaping(d))
  agree <- safe(rq2_fit_agreement(d, av$gesture_col))
  agree_nc <- safe(rq2_fit_agreement(d, av$gesture_col, exclude_calibration = TRUE))
  react <- safe(rq2_fit_reactivity(d, av$gesture_col))
  lat_on <- safe(rq2_fit_latency(d, "onset")); if (is.null(lat_on$which)) lat_on$which <- "onset"
  lat_off <- safe(rq2_fit_latency(d, "offset")); if (is.null(lat_off$which)) lat_off$which <- "offset"
  outl <- safe(rq2_outliers(d))
  headline <- rq2_headline_table(d, miss, heap, agree, agree_nc, react, lat_on, lat_off, outl,
                                 note = av$note)
  list(data = d, variant = av, missingness = miss, heaping = heap, agreement = agree,
       agreement_noncalib = agree_nc, reactivity = react, latency_onset = lat_on,
       latency_offset = lat_off, outliers = outl, headline = headline)
}

headline_fit_rq2 <- function(data, variant = list()) {
  rq2_run_all(data, variant)$headline
}
