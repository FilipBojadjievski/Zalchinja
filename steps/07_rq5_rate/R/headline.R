# steps/07_rq5_rate/R/headline.R
# RQ5 (rate estimation): headline models, shared by 07_rq5_rate.ipynb and step 09.
#
# Public interface (steps/INTERFACES.md):
#   load_inputs_rq5(root)                       -> named list of inputs
#   headline_fit_rq5(data, variant = list())    -> data.frame in headline-estimate format
# Helper functions are prefixed `rq5_` so step 09 can source several headline.R files.
# All functions are pure: no file writing; the RNG state of the caller is restored.
#
# Packages used here: arrow, jsonlite, digest, lme4 (only for weighted LoA).
# Methods and sources: steps/07_rq5_rate/research/*.md

# ---------------------------------------------------------------------------
# small utilities
# ---------------------------------------------------------------------------

rq5_or <- function(a, b) if (is.null(a)) b else a

# robust logical conversion (pandas writes "True"/"False" in CSVs)
rq5_lgl <- function(x) {
  if (is.logical(x)) return(x)
  if (is.numeric(x)) return(x != 0)
  x <- tolower(trimws(as.character(x)))
  out <- rep(NA, length(x))
  out[x %in% c("true", "t", "1", "yes")] <- TRUE
  out[x %in% c("false", "f", "0", "no")] <- FALSE
  out
}

# evaluate expr with a fixed seed, then restore the caller's RNG state
rq5_with_seed <- function(seed, expr) {
  genv <- globalenv()
  had <- exists(".Random.seed", envir = genv, inherits = FALSE)
  old <- if (had) get(".Random.seed", envir = genv, inherits = FALSE) else NULL
  on.exit({
    if (had) {
      assign(".Random.seed", old, envir = genv)
    } else if (exists(".Random.seed", envir = genv, inherits = FALSE)) {
      rm(".Random.seed", envir = genv)
    }
  }, add = TRUE)
  set.seed(seed)
  force(expr)
}

# ---------------------------------------------------------------------------
# inputs
# ---------------------------------------------------------------------------

# SHA-256 of config/config_frozen.json must equal steps/02_calibration/outputs/config_frozen.sha256
rq5_config_check <- function(root) {
  cfg <- file.path(root, "config", "config_frozen.json")
  sha <- file.path(root, "steps", "02_calibration", "outputs", "config_frozen.sha256")
  if (!file.exists(cfg)) stop("config hash check: missing ", cfg)
  if (!file.exists(sha)) stop("config hash check: missing ", sha)
  got <- tolower(digest::digest(file = cfg, algo = "sha256", serialize = FALSE))
  want <- tolower(trimws(readLines(sha, warn = FALSE)[1]))
  if (!identical(got, want)) {
    stop("config_frozen.json hash mismatch: file ", got, " vs recorded ", want)
  }
  got
}

load_inputs_rq5 <- function(root) {
  sha <- rq5_config_check(root)
  p_meals <- file.path(root, "steps", "03_derived_tables", "outputs", "meals_analysis.parquet")
  p_dec   <- file.path(root, "steps", "04_rq2_diary", "outputs", "rq2_decisions.json")
  p_out   <- file.path(root, "steps", "04_rq2_diary", "outputs", "rq2_outliers.csv")
  p_bias  <- file.path(root, "steps", "05_rq4_signal", "outputs", "rq4_utensil_bias.csv")
  p_excl  <- file.path(root, "steps", "01g_gate1_data_qc", "outputs", "exclusions.csv")
  for (p in c(p_meals, p_dec, p_out)) if (!file.exists(p)) stop("missing input: ", p)

  meals <- as.data.frame(arrow::read_parquet(p_meals))
  for (cc in names(meals)) if (is.factor(meals[[cc]]) && cc != "tod_block") meals[[cc]] <- as.character(meals[[cc]])
  meals$participant <- as.character(meals$participant)
  meals$meal_id <- as.character(meals$meal_id)

  dec <- jsonlite::read_json(p_dec, simplifyVector = TRUE)

  outl <- utils::read.csv(p_out, stringsAsFactors = FALSE)
  outl$meal_id <- as.character(outl$meal_id)
  outl$out_any <- rq5_lgl(outl$out_any)

  ubias <- NULL
  if (file.exists(p_bias)) {
    ubias <- utils::read.csv(p_bias, stringsAsFactors = FALSE)
    ubias$bias_flag <- rq5_lgl(ubias$bias_flag)
  } else {
    warning("rq4_utensil_bias.csv not found: utensil caveats unavailable")
  }

  excl <- NULL
  if (file.exists(p_excl)) {
    excl <- utils::read.csv(p_excl, stringsAsFactors = FALSE)
    excl$unit_id <- as.character(excl$unit_id)
  }

  list(meals = meals, rq2_decisions = dec, rq2_outliers = outl,
       rq4_utensil_bias = ubias, exclusions = excl, config_sha256 = sha)
}

# ---------------------------------------------------------------------------
# analysis set
# ---------------------------------------------------------------------------

rq5_default_variant <- function() {
  list(exclude_participant = NULL, exclude_rq2_outliers = FALSE, missing = "primary",
       exclude_low_agreement = FALSE, prominence = "frozen",
       # RQ5-specific optional keys
       rounded = NULL,          # NULL = follow rq2_decisions.json; or "treat-as-exact" | "down-weight" | "interval-censor" | "exclude-rounded"
       rounded_weight = NULL,   # weight for rounded meals under "down-weight" (default 0.5)
       exclude_utensils = NULL, # e.g. utensils flagged in rq4_utensil_bias.csv
       n_boot = 1000, n_draws = 20, seed = 20260707)
}

rq5_merge_variant <- function(variant) {
  v <- rq5_default_variant()
  for (k in names(variant)) v[k] <- list(variant[[k]])
  v
}

# returns list(df, rounding, rounded_weight, notes)
rq5_prepare <- function(data, variant = list()) {
  v <- rq5_merge_variant(variant)
  m <- data$meals
  notes <- character(0)

  count_missing <- rq5_lgl(m$count_missing)
  count_missing[is.na(count_missing)] <- TRUE
  counted <- !count_missing & !is.na(m$intake_count) & m$intake_count > 0
  keep <- counted & rq5_lgl(m$analysis_ok) %in% TRUE & !(rq5_lgl(m$is_calibration) %in% TRUE) &
    is.finite(m$duration_min) & m$duration_min > 0

  if (!is.null(v$exclude_participant)) keep <- keep & !(m$participant %in% v$exclude_participant)

  if (isTRUE(v$exclude_rq2_outliers)) {
    o <- data$rq2_outliers
    bad <- o$meal_id[o$out_any %in% TRUE]
    keep <- keep & !(m$meal_id %in% bad)
  }

  if (isTRUE(v$exclude_low_agreement)) {
    keep <- keep & !(rq5_lgl(m$low_agreement) %in% TRUE)
    ex <- data$exclusions
    if (!is.null(ex)) {
      sens <- ex[ex$applies_to == "sensitivity", , drop = FALSE]
      keep <- keep & !(m$meal_id %in% sens$unit_id[sens$unit_type == "meal"]) &
        !(m$participant %in% sens$unit_id[sens$unit_type == "participant"])
    } else {
      notes <- c(notes, "exclusions.csv absent: only low_agreement used")
    }
  }

  if (!is.null(v$exclude_utensils)) keep <- keep & !(m$utensil %in% v$exclude_utensils)

  rate_peak <- m$gesture_rate_peak_pm
  if (identical(v$prominence, "plus2.5")) {
    if (!"n_gestures_prom_plus" %in% names(m)) stop("n_gestures_prom_plus missing in meals_analysis")
    rate_peak <- m$n_gestures_prom_plus / m$duration_min
    notes <- c(notes, "peak rate = n_gestures_prom_plus / duration_min (prominence +2.5 deg)")
  } else if (!identical(v$prominence, "frozen")) {
    stop("prominence variant not computable here: ", v$prominence)
  }

  rounded <- rq5_lgl(m$rounded_count)
  rounded[is.na(rounded)] <- FALSE

  rounding <- rq5_or(v$rounded, rq5_or(data$rq2_decisions$rounded_counts, "treat-as-exact"))
  rounding <- as.character(rounding)[1]
  if (!rounding %in% c("treat-as-exact", "down-weight", "interval-censor", "exclude-rounded")) {
    stop("unknown rounded-count treatment: ", rounding)
  }
  if (rounding == "exclude-rounded") keep <- keep & !rounded

  rw <- rq5_or(v$rounded_weight, rq5_or(data$rq2_decisions$evidence$rounded_weight, 0.5))
  rw <- as.numeric(rw)[1]

  df <- data.frame(
    meal_id = m$meal_id, participant = m$participant,
    duration_min = m$duration_min, count = as.numeric(m$intake_count),
    rounded = rounded, utensil = as.character(m$utensil),
    rate_peak = rate_peak, rate_spec = m$gesture_rate_spec_pm,
    stringsAsFactors = FALSE
  )[keep, , drop = FALSE]
  rownames(df) <- NULL
  df$log_duration <- log(df$duration_min)
  df$w <- if (rounding == "down-weight") ifelse(df$rounded, rw, 1) else rep(1, nrow(df))
  df$cluster <- df$participant  # relabelled in bootstrap replicates
  df$group <- df$participant    # original participant (for LOPO)

  list(df = df, rounding = rounding, rounded_weight = rw, notes = notes, variant = v)
}

# counts used in one evaluation: exact, or one draw within [c-2, c+2] for rounded meals
rq5_draw_counts <- function(df, rounding) {
  cnt <- df$count
  if (rounding == "interval-censor") {
    idx <- which(df$rounded)
    if (length(idx)) {
      cnt[idx] <- pmax(1, cnt[idx] + sample(-2:2, length(idx), replace = TRUE))
    }
  }
  cnt
}

# ---------------------------------------------------------------------------
# statistics
# ---------------------------------------------------------------------------

# Repeated-measures Bland-Altman (Bland & Altman 2007, true value varies);
# weighted case: random-intercept LMM (lme4) with prior weights.
rq5_ba_rm <- function(d, cluster, w = NULL) {
  na_out <- c(bias = NA_real_, sd_total = NA_real_, sd_between = NA_real_,
              sd_within = NA_real_, loa_low = NA_real_, loa_high = NA_real_)
  if (is.null(w)) w <- rep(1, length(d))
  ok <- is.finite(d) & !is.na(cluster) & is.finite(w) & w > 0
  d <- d[ok]; cluster <- cluster[ok]; w <- w[ok]
  n <- length(d)
  cl <- factor(cluster)
  k <- nlevels(cl)
  if (n < 3 || k < 2) return(na_out)

  if (all(w == w[1])) {
    mi <- as.vector(table(cl))
    means <- as.vector(tapply(d, cl, mean))
    grand <- mean(d)
    msb <- sum(mi * (means - grand)^2) / (k - 1)
    if (n > k) {
      msw <- sum((d - means[as.integer(cl)])^2) / (n - k)
      dfac <- (n^2 - sum(mi^2)) / ((k - 1) * n)
      s2b <- max(0, (msb - msw) / dfac)
      s2w <- msw
    } else {
      # one pair per cluster: no within-cluster information, classical SD
      s2b <- NA_real_
      s2w <- NA_real_
    }
    bias <- grand
    sd_t <- if (n > k) sqrt(s2b + s2w) else stats::sd(d)
  } else {
    dd <- data.frame(d = d, cl = cl, w = w / max(w))
    fit <- suppressMessages(suppressWarnings(
      lme4::lmer(d ~ 1 + (1 | cl), data = dd, weights = w, REML = TRUE)))
    vc <- as.data.frame(lme4::VarCorr(fit))
    s2b <- vc$vcov[vc$grp == "cl"]
    s2w <- stats::sigma(fit)^2   # residual variance for a weight-1 (exact) meal
    bias <- unname(lme4::fixef(fit)[1])
    sd_t <- sqrt(s2b + s2w)
  }
  c(bias = bias, sd_total = sd_t, sd_between = sqrt(s2b), sd_within = sqrt(s2w),
    loa_low = bias - 1.96 * sd_t, loa_high = bias + 1.96 * sd_t)
}

# ICC(A,1): two-way, absolute agreement, single measure (McGraw & Wong 1996)
rq5_icc_a1 <- function(x, y) {
  ok <- is.finite(x) & is.finite(y)
  X <- cbind(x[ok], y[ok])
  n <- nrow(X); k <- 2
  if (n < 3) return(NA_real_)
  gm <- mean(X)
  rm <- rowMeans(X); cm <- colMeans(X)
  msr <- k * sum((rm - gm)^2) / (n - 1)
  msc <- n * sum((cm - gm)^2) / (k - 1)
  resid <- X - matrix(rm, n, k) - matrix(cm, n, k, byrow = TRUE) + gm
  mse <- sum(resid^2) / ((n - 1) * (k - 1))
  (msr - mse) / (msr + (k - 1) * mse + (k / n) * (msc - mse))
}

# Lin's CCC (Lin 1989), optional weights (weighted moments, denominator sum(w))
rq5_ccc <- function(x, y, w = NULL) {
  if (is.null(w)) w <- rep(1, length(x))
  ok <- is.finite(x) & is.finite(y) & is.finite(w) & w > 0
  x <- x[ok]; y <- y[ok]; w <- w[ok] / sum(w[ok])
  if (length(x) < 3) return(NA_real_)
  mx <- sum(w * x); my <- sum(w * y)
  sxx <- sum(w * (x - mx)^2); syy <- sum(w * (y - my)^2); sxy <- sum(w * (x - mx) * (y - my))
  2 * sxy / (sxx + syy + (mx - my)^2)
}

# Deming regression of y (test) on x (reference); error_ratio follows mcr:
# Var(error x) / Var(error y). Closed form (Linnet 1993).
rq5_deming <- function(x, y, error_ratio = 1) {
  ok <- is.finite(x) & is.finite(y)
  x <- x[ok]; y <- y[ok]
  if (length(x) < 3) return(c(intercept = NA_real_, slope = NA_real_))
  dr <- 1 / error_ratio
  sxx <- stats::var(x); syy <- stats::var(y); sxy <- stats::cov(x, y)
  if (!is.finite(sxy) || sxy == 0) return(c(intercept = NA_real_, slope = NA_real_))
  b <- (syy - dr * sxx + sqrt((syy - dr * sxx)^2 + 4 * dr * sxy^2)) / (2 * sxy)
  c(intercept = mean(y) - b * mean(x), slope = b)
}

# leave-one-participant-out weighted OLS prediction of y from x
rq5_lopo_pred <- function(y, x, group, w) {
  pred <- rep(NA_real_, length(y))
  for (g in unique(group)) {
    te <- group == g
    tr <- !te & is.finite(y) & is.finite(x)
    if (sum(tr) < 3 || stats::var(x[tr]) == 0) next
    fit <- stats::lm.wfit(cbind(1, x[tr]), y[tr], w[tr])
    cf <- fit$coefficients
    pred[te] <- cf[1] + cf[2] * x[te]
  }
  pred
}

# MSE skill score 1 - MSE_signal / MSE_baseline (Murphy 1988), weighted
rq5_skill <- function(e_sig, e_base, w) {
  ok <- is.finite(e_sig) & is.finite(e_base) & is.finite(w)
  if (sum(ok) < 3) return(NA_real_)
  den <- sum(w[ok] * e_base[ok]^2)
  if (den <= 0) return(NA_real_)
  1 - sum(w[ok] * e_sig[ok]^2) / den
}

# duration-only baselines, LOPO: returns predicted log rate and predicted count
rq5_baseline <- function(df, cnt) {
  w <- df$w
  pl <- rq5_lopo_pred(log(cnt), df$log_duration, df$group, w)
  pc <- rq5_lopo_pred(cnt, df$duration_min, df$group, w)
  list(log_rate = pl - df$log_duration, count = pc)
}

# all statistics for one data set and one set of counts -> named numeric vector
rq5_stats <- function(df, cnt, methods = c("peak", "spec")) {
  r_d <- cnt / df$duration_min
  base <- rq5_baseline(df, cnt)
  out <- c()
  for (meth in methods) {
    r_s <- df[[paste0("rate_", meth)]]
    ok <- is.finite(r_s) & r_s > 0 & is.finite(r_d) & r_d > 0
    w <- df$w[ok]; cl <- df$cluster[ok]
    xs <- r_s[ok]; xd <- r_d[ok]
    ba_raw <- rq5_ba_rm(xs - xd, cl, w)
    ba_log <- rq5_ba_rm(log(xs) - log(xd), cl, w)
    mean_raw <- (xs + xd) / 2; mean_log <- (log(xs) + log(xd)) / 2
    pb_raw <- if (sum(ok) >= 3) unname(stats::coef(stats::lm.wfit(cbind(1, mean_raw), xs - xd, w))[2]) else NA_real_
    pb_log <- if (sum(ok) >= 3) unname(stats::coef(stats::lm.wfit(cbind(1, mean_log), log(xs) - log(xd), w))[2]) else NA_real_
    dem <- rq5_deming(log(xd), log(xs), 1)
    sk_log <- rq5_skill(log(xs) - log(xd), base$log_rate[ok] - log(xd), w)
    sk_cnt <- rq5_skill(xs * df$duration_min[ok] - cnt[ok], base$count[ok] - cnt[ok], w)
    v <- c(
      n_meals = sum(ok), n_participants = length(unique(df$group[ok])),
      raw_bias = ba_raw[["bias"]], raw_sd_total = ba_raw[["sd_total"]],
      raw_sd_between = ba_raw[["sd_between"]], raw_sd_within = ba_raw[["sd_within"]],
      raw_loa_low = ba_raw[["loa_low"]], raw_loa_high = ba_raw[["loa_high"]],
      log_bias = ba_log[["bias"]], log_sd_total = ba_log[["sd_total"]],
      log_sd_between = ba_log[["sd_between"]], log_sd_within = ba_log[["sd_within"]],
      log_loa_low = ba_log[["loa_low"]], log_loa_high = ba_log[["loa_high"]],
      raw_propbias_slope = pb_raw, log_propbias_slope = pb_log,
      raw_icc_a1 = rq5_icc_a1(xd, xs), log_icc_a1 = rq5_icc_a1(log(xd), log(xs)),
      raw_ccc = rq5_ccc(xd, xs, w), log_ccc = rq5_ccc(log(xd), log(xs), w),
      log_deming_intercept = dem[["intercept"]], log_deming_slope = dem[["slope"]],
      skill_lograte = sk_log, skill_count = sk_cnt,
      mae_log = sum(w * abs(log(xs) - log(xd))) / sum(w)
    )
    names(v) <- paste(meth, names(v), sep = ".")
    out <- c(out, v)
  }
  out
}

# point estimate: average over n_draws count draws for interval-censor, else one pass
rq5_point <- function(prep, n_draws = 20, methods = c("peak", "spec")) {
  df <- prep$df
  if (prep$rounding == "interval-censor" && any(df$rounded)) {
    draws <- sapply(seq_len(n_draws), function(i) rq5_stats(df, rq5_draw_counts(df, "interval-censor"), methods))
    rowMeans(draws, na.rm = TRUE)
  } else {
    rq5_stats(df, df$count, methods)
  }
}

# participant-cluster bootstrap (copies relabelled; LOPO leaves out the original participant)
# stat_fun(df_b) -> named numeric vector. Returns matrix B x stats.
rq5_boot <- function(df, stat_fun, B = 1000) {
  pids <- unique(df$participant)
  idx_list <- split(seq_len(nrow(df)), factor(df$participant, levels = pids))
  template <- stat_fun(df)
  res <- matrix(NA_real_, nrow = B, ncol = length(template), dimnames = list(NULL, names(template)))
  for (b in seq_len(B)) {
    draw <- sample(pids, length(pids), replace = TRUE)
    rows <- unlist(idx_list[draw], use.names = FALSE)
    df_b <- df[rows, , drop = FALSE]
    df_b$cluster <- rep(paste0("c", seq_along(draw)), lengths(idx_list[draw]))
    df_b$group <- df$participant[rows]
    val <- tryCatch(stat_fun(df_b), error = function(e) rep(NA_real_, length(template)))
    if (length(val) == length(template)) res[b, ] <- val
  }
  res
}

rq5_ci <- function(boot, level = 0.95) {
  a <- (1 - level) / 2
  t(apply(boot, 2, function(z) {
    z <- z[is.finite(z)]
    if (length(z) < 10) return(c(ci_low = NA_real_, ci_high = NA_real_, n_ok = length(z)))
    c(ci_low = unname(stats::quantile(z, a)), ci_high = unname(stats::quantile(z, 1 - a)), n_ok = length(z))
  }))
}

# full fit: point estimates + bootstrap draws (used by the notebook and the headline)
rq5_fit <- function(prep, n_boot = 1000, n_draws = 20, seed = 20260707, methods = c("peak", "spec")) {
  rq5_with_seed(seed, {
    pt <- rq5_point(prep, n_draws, methods)
    rounding <- prep$rounding
    bt <- rq5_boot(prep$df, function(d) rq5_stats(d, rq5_draw_counts(d, rounding), methods), B = n_boot)
    list(point = pt, boot = bt, ci = rq5_ci(bt), rounding = rounding, n_boot = n_boot)
  })
}

# ---------------------------------------------------------------------------
# headline
# ---------------------------------------------------------------------------

rq5_headline_spec <- function() {
  data.frame(
    stat = c("raw_icc_a1", "raw_ccc", "log_bias", "log_loa_low", "log_loa_high", "skill_lograte", "skill_count"),
    suffix = c("icc_a1_raw", "ccc_raw", "log_bias_ratio", "loa_low_ratio", "loa_high_ratio", "skill_lograte", "skill_count"),
    desc = c("ICC(A,1) two-way absolute agreement single measure, signal vs diary rate (intakes/min)",
             "Lin's CCC, signal vs diary rate (intakes/min)",
             "Bias, signal/diary rate ratio (exp of mean log difference)",
             "Lower 95% limit of agreement, ratio scale (repeated-measures B&A 2007)",
             "Upper 95% limit of agreement, ratio scale (repeated-measures B&A 2007)",
             "Skill score 1 - MSE/MSE_baseline on log rate vs LOPO duration-only baseline",
             "Skill score 1 - MSE/MSE_baseline on intake count vs LOPO duration-only baseline"),
    scale = c("icc", "ccc", "ratio", "ratio", "ratio", "skill", "skill"),
    expo = c(FALSE, FALSE, TRUE, TRUE, TRUE, FALSE, FALSE),
    stringsAsFactors = FALSE
  )
}

rq5_na_headline <- function(note) {
  sp <- rq5_headline_spec()
  rows <- list()
  for (meth in c("peak", "spec")) {
    rows[[meth]] <- data.frame(
      rq = "RQ5", estimate_id = paste0("rq5_", meth, "_", sp$suffix),
      description = paste0(sp$desc, " [", meth, "]"),
      estimate = NA_real_, ci_low = NA_real_, ci_high = NA_real_, p_value = NA_real_,
      scale = sp$scale, confirmatory = (meth == "peak" & sp$suffix == "skill_lograte"),
      n_meals = NA_integer_, n_participants = NA_integer_, note = note,
      stringsAsFactors = FALSE)
  }
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

headline_fit_rq5 <- function(data, variant = list()) {
  v <- rq5_merge_variant(variant)
  if (identical(v$missing, "mi")) {
    return(rq5_na_headline("not computed: agreement needs observed diary counts; RQ5 is complete-case by design"))
  }
  if (!v$prominence %in% c("frozen", "plus2.5")) {
    return(rq5_na_headline(paste0("not computed: prominence ", v$prominence, " requires rerunning stage 01")))
  }
  prep <- rq5_prepare(data, v)
  if (nrow(prep$df) < 5 || length(unique(prep$df$participant)) < 2) {
    return(rq5_na_headline("not computed: fewer than 5 meals or 2 participants in the analysis set"))
  }
  fit <- rq5_fit(prep, n_boot = v$n_boot, n_draws = v$n_draws, seed = v$seed)
  sp <- rq5_headline_spec()
  B <- nrow(fit$boot)

  note_base <- paste0("rounded_counts=", prep$rounding,
                      if (prep$rounding == "down-weight") paste0(" (w=", prep$rounded_weight, "; ICC unweighted)") else "",
                      "; cluster bootstrap B=", B, " (few clusters: approximate)")
  if (length(prep$notes)) note_base <- paste(c(note_base, prep$notes), collapse = "; ")

  rows <- list()
  for (meth in c("peak", "spec")) {
    for (i in seq_len(nrow(sp))) {
      key <- paste(meth, sp$stat[i], sep = ".")
      est <- fit$point[[key]]
      ci <- fit$ci[key, ]
      bz <- fit$boot[, key]; bz <- bz[is.finite(bz)]
      p <- NA_real_
      if (sp$stat[i] == "skill_lograte" || sp$stat[i] == "skill_count") {
        p <- (1 + sum(bz <= 0)) / (length(bz) + 1)          # one-sided, H0: skill <= 0
      } else if (sp$stat[i] == "log_bias") {
        p <- min(1, 2 * min((1 + sum(bz <= 0)), (1 + sum(bz >= 0))) / (length(bz) + 1))  # two-sided
      }
      tr <- if (sp$expo[i]) exp else identity
      rows[[key]] <- data.frame(
        rq = "RQ5", estimate_id = paste0("rq5_", meth, "_", sp$suffix[i]),
        description = paste0(sp$desc[i], " [", meth, "]"),
        estimate = tr(est), ci_low = tr(ci[["ci_low"]]), ci_high = tr(ci[["ci_high"]]),
        p_value = p, scale = sp$scale[i],
        confirmatory = (meth == "peak" && sp$stat[i] == "skill_lograte"),
        n_meals = as.integer(fit$point[[paste0(meth, ".n_meals")]]),
        n_participants = as.integer(fit$point[[paste0(meth, ".n_participants")]]),
        note = paste0(note_base, "; failed replicates=", B - ci[["n_ok"]]),
        stringsAsFactors = FALSE)
    }
  }
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}
