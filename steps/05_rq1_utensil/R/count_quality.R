# steps/05_rq1_utensil/R/count_quality.R
#
# RQ1 count-quality pre-step (wimid_pipeline_plan.md §7, Stage 05): the parts of
# the former RQ2 (diary reliability) that RQ1 depends on, because its primary
# outcome is the diary intake count.
#   (1) missingness GLMM on all 159 meals
#       count_missing ~ utensil + log_duration + tod_block + (1 | participant)
#   (2) rounding check on the counted meals: share of multiples of 5 and 10,
#       chi-square test of last-digit uniformity (count_last_digit)
#   (3) decision rules -> rq1_count_decisions.json
#       missing_mechanism: "MCAR-plausible" | "MAR-use-imputation"
#       rounded_counts:    "treat-as-exact" | "down-weight" | "interval-censor"
# Ported from the former step 04 (git 0ff2c9b: steps/04_rq2_diary/R/headline.R).
# Not ported (dropped from scope): heaping of start times, onset/offset latency,
# reactivity, agreement with the signal, outlier detection.
#
# Sourced by 05_rq1_utensil.ipynb AFTER R/headline.R (uses rq1_as_lgl,
# rq1_with_seed, rq1_converged, RQ1_UTENSIL_LEVELS, RQ1_TOD_LEVELS). Not used by
# step 07: the decisions are fixed once and read from the JSON by
# headline_fit_rq1(). Pure functions: nothing here writes files.
# Research: research/missingness-model.md, research/heaping-indices.md,
#           research/count-quality-decision-rules.md, research/rounding-agreement.md

RQ1_CQ_ALPHA     <- 0.05     # decision threshold (research/count-quality-decision-rules.md)
RQ1_CQ_MC_B      <- 10000L   # Monte-Carlo replicates for the last-digit chi-square p-value
RQ1_CQ_TOD_MIN_N <- 5L       # tod_block levels with fewer meals are merged (missingness GLMM)

# ---------------------------------------------------------------------------
# utilities
# ---------------------------------------------------------------------------

rq1_cq_wald <- function(fit, exponentiate = FALSE) {
  cf <- glmmTMB::fixef(fit)$cond
  se <- sqrt(diag(as.matrix(stats::vcov(fit)$cond)))[names(cf)]
  q <- stats::qnorm(0.975)
  out <- data.frame(term = names(cf), estimate = unname(cf), se = unname(se),
                    ci_low = unname(cf - q * se), ci_high = unname(cf + q * se),
                    p_value = unname(2 * stats::pnorm(-abs(cf / se))),
                    stringsAsFactors = FALSE)
  if (exponentiate) out[c("estimate", "ci_low", "ci_high")] <- exp(out[c("estimate", "ci_low", "ci_high")])
  rownames(out) <- NULL
  out
}

# Keep only terms that are estimable in d (>= 2 levels / non-zero variance).
rq1_cq_usable_terms <- function(d, terms) {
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

rq1_cq_formula <- function(response, terms, re = "(1 | participant)") {
  rhs <- c(if (length(terms)) terms else "1", re)
  stats::as.formula(paste(response, "~", paste(rhs, collapse = " + ")))
}

# Merge tod_block levels with < min_n meals into the preceding level (the first
# level merges into the next one). Mapping is kept in attr "merged".
# (Former step 04 rule; differs from the tod_c map of the outcome models.)
rq1_cq_collapse_tod <- function(x, min_n = RQ1_CQ_TOD_MIN_N) {
  x <- droplevels(factor(as.character(x), levels = RQ1_TOD_LEVELS))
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

# All meals (no gate-1 or variant filters: the plan fits the missingness model
# on all 159 meals).
rq1_cq_prepare <- function(meals) {
  d <- meals
  d$participant <- factor(as.character(d$participant))
  cm <- rq1_as_lgl(d$count_missing)
  cm[is.na(cm)] <- is.na(d$intake_count[is.na(cm)])
  d$count_missing_i <- as.integer(cm)
  d$counted <- !cm
  d$utensil <- droplevels(factor(as.character(d$utensil), levels = RQ1_UTENSIL_LEVELS))
  tod <- rq1_cq_collapse_tod(d$tod_block)
  d$tod2 <- tod
  attr(d, "tod_merged") <- attr(tod, "merged")
  if (!"log_duration" %in% names(d)) d$log_duration <- log(d$duration_min)
  d$log_duration <- as.numeric(d$log_duration)
  d
}

# ---------------------------------------------------------------------------
# (1) missingness GLMM (all meals)
# ---------------------------------------------------------------------------

rq1_cq_fit_missingness <- function(d) {
  cand <- c("utensil", "log_duration", "tod2")
  terms <- rq1_cq_usable_terms(d, cand)
  f_full <- rq1_cq_formula("count_missing_i", terms)
  f_null <- rq1_cq_formula("count_missing_i", character())
  full <- glmmTMB::glmmTMB(f_full, data = d, family = stats::binomial())
  null <- glmmTMB::glmmTMB(f_null, data = d, family = stats::binomial())
  glm_fixed <- stats::glm(rq1_cq_formula("count_missing_i", terms, re = NULL), data = d,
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
  # per-term LRTs (drop one term at a time; descriptive)
  term_lrt <- do.call(rbind, lapply(terms, function(t) {
    red <- glmmTMB::glmmTMB(rq1_cq_formula("count_missing_i", setdiff(terms, t)), data = d,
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
       formula = f_full, or_table = rq1_cq_wald(full, exponentiate = TRUE), lrt = lrt,
       lr_fixed = lr_fixed, df_fixed = df_fixed, p_fixed = p_fixed,
       lr_re = lr_re, p_re = p_re, sigma2_participant = sigma2,
       icc_latent = sigma2 / (sigma2 + pi^2 / 3),
       converged = rq1_converged(full), n = nrow(d), n_missing = sum(d$count_missing_i),
       n_participants = length(unique(as.character(d$participant))),
       tod_merged = attr(d, "tod_merged"))
}

# Long table for outputs/count_missingness.csv.
rq1_cq_missingness_table <- function(miss) {
  or <- miss$or_table
  a <- data.frame(section = "odds_ratio", term = or$term, estimate = or$estimate,
                  ci_low = or$ci_low, ci_high = or$ci_high, statistic = NA_real_, df = NA_real_,
                  p_value = or$p_value, stringsAsFactors = FALSE)
  b <- data.frame(section = "lrt", term = miss$lrt$term, estimate = NA_real_,
                  ci_low = NA_real_, ci_high = NA_real_, statistic = miss$lrt$lr_chisq,
                  df = miss$lrt$df, p_value = miss$lrt$p_value, stringsAsFactors = FALSE)
  c_ <- data.frame(section = "variance", term = "participant ICC (latent scale)",
                   estimate = miss$icc_latent, ci_low = NA_real_, ci_high = NA_real_,
                   statistic = NA_real_, df = NA_real_, p_value = miss$p_re,
                   stringsAsFactors = FALSE)
  out <- rbind(a, b, c_)
  out$n_meals <- miss$n
  out$n_missing <- miss$n_missing
  out$n_participants <- miss$n_participants
  out$converged <- miss$converged
  out$formula <- paste(deparse(miss$formula), collapse = " ")
  out$tod_merged <- paste(miss$tod_merged, collapse = ",")
  out
}

# ---------------------------------------------------------------------------
# (2) rounding check (counted meals)
# ---------------------------------------------------------------------------

# Whipple-type share of multiples of `base`: counts are grouped into blocks of
# `base` consecutive integers centred on each multiple (k >= 1), so every block
# holds exactly one multiple; under local smoothness the expected share is 1/base.
rq1_cq_whipple <- function(x, base) {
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
             ci_low = ci[1], ci_high = ci[2], p_value = bt$p.value)
}

rq1_cq_rounding <- function(d, B = RQ1_CQ_MC_B, seed = RQ1_SEED_DEFAULT) {
  c_ <- d[d$counted & !is.na(d$intake_count), , drop = FALSE]
  x <- round(as.numeric(c_$intake_count))
  digit_col <- suppressWarnings(as.integer(c_$count_last_digit))
  digit_mismatch <- sum(!is.na(digit_col) & digit_col != x %% 10)
  digit_col[is.na(digit_col)] <- (x %% 10)[is.na(digit_col)]
  digit <- factor(digit_col, levels = 0:9)
  obs <- as.numeric(table(digit))
  n <- sum(obs)
  pct <- 100 * obs / n
  myers <- 0.5 * sum(abs(pct - 10))
  chisq <- rq1_with_seed(seed, function() suppressWarnings(
    stats::chisq.test(obs, p = rep(0.1, 10), simulate.p.value = TRUE, B = B)))
  w5 <- rq1_cq_whipple(x, 5)
  w10 <- rq1_cq_whipple(x, 10)
  # cross-check with the stage-01 flags (raw shares over all counted meals)
  m5 <- rq1_as_lgl(c_$count_mult5)
  m10 <- rq1_as_lgl(c_$count_mult10)
  digit_table <- data.frame(last_digit = 0:9, observed = obs, observed_pct = pct,
                            expected_uniform = n * 0.1)
  list(whipple5 = w5, whipple10 = w10, chisq_uniform = chisq, myers = myers,
       digit_table = digit_table, n = n,
       n_participants = length(unique(as.character(c_$participant))),
       raw_share_mult5 = mean(m5, na.rm = TRUE), raw_share_mult10 = mean(m10, na.rm = TRUE),
       digit_mismatch = digit_mismatch, B = B, seed = seed)
}

# Table for outputs/count_rounding.csv.
rq1_cq_rounding_table <- function(rnd) {
  wrow <- function(w, id, raw) {
    data.frame(check = id, n = w$n_in_range, n_hits = w$n_multiples, share = w$share,
               expected_share = w$expected_share, raw_share_all_counted = raw,
               index = w$index, ci_low = w$ci_low, ci_high = w$ci_high,
               statistic = NA_real_, df = NA_real_, p_value = w$p_value,
               test = sprintf("one-sided exact binomial vs %.2f (Whipple-type blocks); CI = Clopper-Pearson for the share",
                              w$expected_share),
               stringsAsFactors = FALSE)
  }
  ch <- rnd$chisq_uniform
  rbind(
    wrow(rnd$whipple5, "share_mult5", rnd$raw_share_mult5),
    wrow(rnd$whipple10, "share_mult10", rnd$raw_share_mult10),
    data.frame(check = "last_digit_chisq_uniform", n = rnd$n, n_hits = NA_real_, share = NA_real_,
               expected_share = 0.1, raw_share_all_counted = NA_real_,
               index = rnd$myers, ci_low = NA_real_, ci_high = NA_real_,
               statistic = unname(ch$statistic), df = 9, p_value = ch$p.value,
               test = sprintf("chi-square vs uniform last digit (count_last_digit), Monte-Carlo p, B = %d, seed = %d; index = Myers-type 0.5*sum|pct_d - 10|",
                              rnd$B, rnd$seed),
               stringsAsFactors = FALSE))
}

# ---------------------------------------------------------------------------
# (3) decision rules (research/count-quality-decision-rules.md)
# ---------------------------------------------------------------------------

rq1_cq_decide <- function(miss, rnd, alpha = RQ1_CQ_ALPHA, seed = RQ1_SEED_DEFAULT) {
  p_fixed <- miss$p_fixed
  p_re <- miss$p_re
  mcar_rejected <- !isTRUE(miss$converged) || is.na(p_fixed) || is.na(p_re) ||
    p_fixed < alpha || p_re < alpha
  missing_mechanism <- if (mcar_rejected) "MAR-use-imputation" else "MCAR-plausible"
  heaping_detected <- isTRUE(rnd$whipple5$p_value < alpha)
  rounded_counts <- if (heaping_detected) "interval-censor" else "treat-as-exact"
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
    rounding = list(
      share_mult5 = rnd$whipple5$share, share_mult5_p = rnd$whipple5$p_value,
      share_mult10 = rnd$whipple10$share, share_mult10_p = rnd$whipple10$p_value,
      lastdigit_chisq_uniform = unname(rnd$chisq_uniform$statistic),
      lastdigit_chisq_uniform_p = rnd$chisq_uniform$p.value,
      myers_lastdigit = rnd$myers, n_counted = rnd$n,
      heaping_detected = heaping_detected, interval_halfwidth = 2,
      rule = "treat-as-exact if no heaping (one-sided exact binomial test of the multiple-of-5 share vs 0.2 in Whipple-type blocks, p >= alpha); interval-censor (rounding interval [c-2, c+2], [c-5, c+4] for multiples of 10) if heaping. down-weight is not selected by the rule (the former signal-agreement test was dropped); it stays available as a step-07 variant"))
  list(missing_mechanism = missing_mechanism, rounded_counts = rounded_counts,
       evidence = evidence, seed = as.integer(seed))
}

# Runs (1)-(3) on the meals table. Returns the components plus the two CSV tables.
rq1_cq_run <- function(meals, seed = RQ1_SEED_DEFAULT, B = RQ1_CQ_MC_B, alpha = RQ1_CQ_ALPHA) {
  d <- rq1_cq_prepare(meals)
  miss <- rq1_cq_fit_missingness(d)
  rnd <- rq1_cq_rounding(d, B = B, seed = seed)
  dec <- rq1_cq_decide(miss, rnd, alpha = alpha, seed = seed)
  list(data = d, missingness = miss, rounding = rnd, decisions = dec,
       missingness_table = rq1_cq_missingness_table(miss),
       rounding_table = rq1_cq_rounding_table(rnd))
}
