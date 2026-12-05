# steps/06_rq3_slowing/R/headline.R
#
# RQ3 (within-meal slowing; former RQ6): headline models, shared by 06_rq3_slowing.ipynb and step 07.
# Contract: steps/INTERFACES.md ("Refit functions for step 07").
#
#   load_inputs_rq3(root)                    -> named list of input tables (+ config hash check)
#   headline_fit_rq3(data, variant = list()) -> data.frame in the headline-estimate format
#
# Variant keys (all optional; defaults = primary analysis):
#   exclude_participant   = NULL | "P03"          leave-one-participant-out
#   exclude_low_agreement = FALSE | TRUE           drop low_agreement meals and meal-level sensitivity exclusions
#   prominence            = "frozen" | "plus2.5"   ("minus2.5" -> NA rows: needs a stage-01 rerun)
#   bout_gap_s            = NULL | number          NULL = BOUT_GAP_S of config_frozen.json; bouts are rebuilt
#   missing, rounded      = RQ1-only keys: any non-default value -> NA rows with a note
#   tail                  = NULL | list(frac = 0.1) | list(sec = 120)   (step-internal tail-exclusion sensitivity)
#
# Helpers used by the notebook: prepare_rq3(), fit_phase_nb_rq3(), fit_hazard_nb_rq3(), rq3_phase_contrasts(),
# rq3_coef_contrast(), rq3_converged(), rq3_bout_components(), rq3_decomposition_pairs(), rq3_decomposition_lmm().
#
# All functions are pure (no file writing, no global state). Packages: arrow, jsonlite, digest, glmmTMB.

RQ3_MIN_DURATION_MIN <- 5
RQ3_PHASE_LEVELS <- c("early", "middle", "late")
RQ3_Z <- stats::qnorm(0.975)

# ---------------------------------------------------------------------------------------------
# Loading
# ---------------------------------------------------------------------------------------------

.rq3_read_csv_opt <- function(path) {
  if (file.exists(path)) utils::read.csv(path, stringsAsFactors = FALSE) else NULL
}

check_config_hash_rq3 <- function(root) {
  cfg <- file.path(root, "config", "config_frozen.json")
  ref <- file.path(root, "steps", "02_calibration", "outputs", "config_frozen.sha256")
  if (!file.exists(cfg)) stop("missing ", cfg)
  if (!file.exists(ref)) stop("missing ", ref)
  got <- tolower(digest::digest(cfg, algo = "sha256", file = TRUE))
  want <- tolower(trimws(readLines(ref, warn = FALSE)[1]))
  if (!identical(got, want)) {
    stop("config_frozen.json hash mismatch: got ", got, ", expected ", want)
  }
  got
}

load_inputs_rq3 <- function(root) {
  sha <- check_config_hash_rq3(root)
  d03 <- file.path(root, "steps", "03_derived_tables", "outputs")
  rd <- function(f) as.data.frame(arrow::read_parquet(file.path(d03, f)))
  list(
    meals        = rd("meals_analysis.parquet"),
    gi           = rd("gesture_intervals.parquet"),
    bouts        = rd("bouts.parquet"),
    bouts_phase  = rd("bouts_phase.parquet"),
    bins         = rd("rq3_bins.parquet"),
    utensil_bias = .rq3_read_csv_opt(file.path(root, "steps", "04_rq2_signal", "outputs", "rq2_utensil_bias.csv")),
    exclusions   = .rq3_read_csv_opt(file.path(root, "steps", "01g_gate1_data_qc", "outputs", "exclusions.csv")),
    config       = jsonlite::fromJSON(file.path(root, "config", "config_frozen.json"), simplifyVector = TRUE),
    config_sha256 = sha
  )
}

# ---------------------------------------------------------------------------------------------
# Variant handling and data preparation
# ---------------------------------------------------------------------------------------------

.rq3_variant <- function(variant) {
  defaults <- list(exclude_participant = NULL, exclude_low_agreement = FALSE, prominence = "frozen",
                   bout_gap_s = NULL, missing = "primary", rounded = NULL, tail = NULL)
  unknown <- setdiff(names(variant), names(defaults))
  if (length(unknown)) stop("unknown variant key(s): ", paste(unknown, collapse = ", "))
  v <- defaults
  for (k in names(variant)) v[k] <- list(variant[[k]])
  if (!v$prominence %in% c("frozen", "plus2.5", "minus2.5")) stop("variant$prominence must be frozen, plus2.5 or minus2.5")
  if (!is.null(v$bout_gap_s) &&
      !(is.numeric(v$bout_gap_s) && length(v$bout_gap_s) == 1 && is.finite(v$bout_gap_s) && v$bout_gap_s > 0)) {
    stop("variant$bout_gap_s must be NULL or one positive number (seconds)")
  }
  v
}

# Variant keys of the contract that do not apply to RQ3 (no diary counts used): NA rows with a note.
.rq3_not_applicable <- function(v) {
  na <- character(0)
  if (!identical(v$missing, "primary")) na <- c(na, paste0("missing = ", v$missing))
  if (!is.null(v$rounded)) na <- c(na, paste0("rounded = ", v$rounded))
  if (length(na)) paste0("variant not applicable to RQ3 (no diary counts used): ", paste(na, collapse = ", "),
                         "; not computed") else NULL
}

.rq3_bout_gap <- function(data, v) {
  if (!is.null(v$bout_gap_s)) return(as.numeric(v$bout_gap_s))
  g <- suppressWarnings(as.numeric(data$config$BOUT_GAP_S))
  if (length(g) != 1 || !is.finite(g)) stop("BOUT_GAP_S missing from config_frozen.json")
  g
}

.rq3_tail_cut <- function(D_s, tail) {
  if (is.null(tail)) return(rep(0, length(D_s)))
  if (!is.null(tail$frac)) return(D_s * tail$frac)
  if (!is.null(tail$sec)) return(rep(tail$sec, length(D_s)))
  stop("variant$tail must be NULL, list(frac = <0-1>) or list(sec = <seconds>)")
}

# Meals in the RQ3 sample: analysis_ok, not calibration, duration >= 5 min, plus variant filters.
.rq3_select_meals <- function(data, v) {
  m <- data$meals
  keep <- (m$analysis_ok %in% TRUE) & !(m$is_calibration %in% TRUE) &
    !is.na(m$duration_min) & m$duration_min >= RQ3_MIN_DURATION_MIN
  notes <- character(0)
  if (!is.null(v$exclude_participant)) {
    keep <- keep & !(as.character(m$participant) %in% v$exclude_participant)
    notes <- c(notes, paste0("excluded participant(s) ", paste(v$exclude_participant, collapse = ",")))
  }
  if (isTRUE(v$exclude_low_agreement)) {
    keep <- keep & !(m$low_agreement %in% TRUE)
    ex <- data$exclusions
    if (!is.null(ex)) {
      ids <- as.character(ex$unit_id[ex$unit_type == "meal" & ex$applies_to == "sensitivity"])
      keep <- keep & !(as.character(m$meal_id) %in% ids)
    }
    notes <- c(notes, "low-agreement / sensitivity-flagged meals excluded (analysis_ok already requires agreement >= 0.95)")
  }
  m <- m[keep, , drop = FALSE]
  m$meal_id <- as.character(m$meal_id)
  m$participant <- as.character(m$participant)
  list(meals = m, notes = notes)
}

# Recompute igi_s / censored from the gesture times of one gesture set (sorted by meal, time).
# end_s: per-row meal end (s from meal start). The last kept gesture of a meal gets igi = end - t, censored.
.rq3_recompute_igi <- function(g, end_s) {
  n <- nrow(g)
  if (!n) return(g)
  mid <- g$meal_id
  is_last <- c(mid[-1] != mid[-n], TRUE)
  nxt <- c(g$timestamp_ms[-1], NA_real_)
  g$igi_s <- ifelse(is_last, end_s - g$t_rel_s, (nxt - g$timestamp_ms) / 1000)
  g$censored <- is_last
  g
}

# Bout membership (INTERFACES.md rule): a new bout starts at the first gesture of a meal and after any
# gesture whose igi_s >= gap_s. bout_id = "<meal_id>|<k>".
.rq3_assign_bouts <- function(g, gap_s) {
  n <- nrow(g)
  if (!n) { g$bout_id <- character(0); return(g) }
  mid <- g$meal_id
  is_first <- c(TRUE, mid[-1] != mid[-n])
  prev_igi <- c(NA_real_, g$igi_s[-n])
  new_bout <- is_first | (!is.na(prev_igi) & prev_igi >= gap_s)
  k <- stats::ave(as.integer(new_bout), mid, FUN = cumsum)
  g$bout_id <- paste0(mid, "|", k)
  g
}

.rq3_gestures <- function(data, meals, v, gap_s) {
  gi <- data$gi
  gi$meal_id <- as.character(gi$meal_id)
  gi$participant <- as.character(gi$participant)
  gi <- gi[gi$meal_id %in% meals$meal_id, , drop = FALSE]
  gi <- gi[order(gi$meal_id, gi$timestamp_ms), , drop = FALSE]
  if (identical(v$prominence, "plus2.5")) {
    thr <- as.numeric(data$config$PEAK_PROM_DEG) + 2.5
    if (length(thr) != 1 || !is.finite(thr)) stop("PEAK_PROM_DEG missing from config_frozen.json")
    gi <- gi[gi$prominence_deg >= thr, , drop = FALSE]
    # dropping gestures changes the intervals between the remaining ones
    gi <- .rq3_recompute_igi(gi, (meals$duration_min * 60)[match(gi$meal_id, meals$meal_id)])
  }
  gi$phase <- as.integer(gi$phase)
  gi <- .rq3_assign_bouts(gi, gap_s)
  rownames(gi) <- NULL
  gi
}

# One row per meal x phase: n_gestures counted from gesture_intervals, phase_dur_s = D/3
# (late phase shortened by the tail cut, gestures after D - cut dropped).
.rq3_phase_table <- function(meals, gi, tail = NULL, min_late_s = 30) {
  D <- meals$duration_min * 60
  cut <- .rq3_tail_cut(D, tail)
  idx <- rep(seq_len(nrow(meals)), each = 3)
  ph <- data.frame(meal_id = meals$meal_id[idx], participant = meals$participant[idx],
                   phase = rep(1:3, times = nrow(meals)), stringsAsFactors = FALSE)
  ph$phase_dur_s <- (D / 3)[idx] - ifelse(ph$phase == 3, cut[idx], 0)
  end_g <- (D - cut)[match(gi$meal_id, meals$meal_id)]
  g <- if (is.null(tail)) gi else gi[gi$t_rel_s < end_g, , drop = FALSE]
  cnt <- table(paste(g$meal_id, g$phase, sep = "|"))
  n <- as.integer(cnt[paste(ph$meal_id, ph$phase, sep = "|")])
  ph$n_gestures <- ifelse(is.na(n), 0L, n)
  if (!is.null(tail)) {
    short <- unique(ph$meal_id[ph$phase == 3 & ph$phase_dur_s < min_late_s])
    ph <- ph[!ph$meal_id %in% short, , drop = FALSE]
  }
  ph$phase_label <- factor(RQ3_PHASE_LEVELS[ph$phase], levels = RQ3_PHASE_LEVELS)
  mi <- match(ph$meal_id, meals$meal_id)
  ph$utensil <- as.character(meals$utensil[mi])
  ph$duration_min <- meals$duration_min[mi]
  ph$log_duration <- log(meals$duration_min[mi])
  ph$tod_block <- as.character(meals$tod_block[mi])
  ph
}

# One row per meal x 30-s bin: exposure (truncated by tail cut) and gesture counts recounted
# from gesture_intervals (so that the prominence and tail variants use the same code path).
.rq3_bin_table <- function(meals, gi, bins, tail = NULL) {
  b <- bins
  b$meal_id <- as.character(b$meal_id)
  b$participant <- as.character(b$participant)
  b <- b[b$meal_id %in% meals$meal_id,
         c("meal_id", "participant", "bin_idx", "bin_start_s", "exposure_s", "bin_mid_t_norm"), drop = FALSE]
  D_m <- meals$duration_min * 60
  end_m <- D_m - .rq3_tail_cut(D_m, tail)
  end_b <- end_m[match(b$meal_id, meals$meal_id)]
  b$exposure_s <- pmin(b$exposure_s, end_b - b$bin_start_s)
  b <- b[b$exposure_s > 0, , drop = FALSE]
  if (!is.null(tail)) {
    D_b <- D_m[match(b$meal_id, meals$meal_id)]
    b$bin_mid_t_norm <- (b$bin_start_s + b$exposure_s / 2) / D_b
  }
  b <- b[order(b$meal_id, b$bin_start_s), , drop = FALSE]
  end_g <- end_m[match(gi$meal_id, meals$meal_id)]
  g <- gi[if (is.null(tail)) rep(TRUE, nrow(gi)) else gi$t_rel_s < end_g, , drop = FALSE]
  b$n_gestures <- 0L
  rows_by_meal <- split(seq_len(nrow(b)), b$meal_id)
  t_by_meal <- split(g$t_rel_s, g$meal_id)
  for (mid in names(rows_by_meal)) {
    rows <- rows_by_meal[[mid]]
    t <- t_by_meal[[mid]]
    if (length(t)) {
      k <- findInterval(t, b$bin_start_s[rows])
      k <- k[k >= 1]
      b$n_gestures[rows] <- tabulate(k, nbins = length(rows))
    }
  }
  mi <- match(b$meal_id, meals$meal_id)
  b$utensil <- as.character(meals$utensil[mi])
  b$duration_min <- meals$duration_min[mi]
  b
}

# Bout tables rebuilt from one gesture set, with the step-03 definitions (INTERFACES.md):
#   bouts:       one row per bout (span first-to-last gesture; phase of the bout midpoint)
#   bouts_phase: one row per meal x phase; within-bout intervals (not censored, igi < gap) are clipped
#                to the phase window -> time_in_bouts_s, time_in_bouts_share, within_bout_rate_pm.
# g must already be truncated at the tail cut (if any) with igi recomputed; ph = .rq3_phase_table() output.
.rq3_bout_tables <- function(meals, g, ph, gap_s, end_s_meal) {
  D <- meals$duration_min * 60
  # bouts
  if (nrow(g)) {
    first <- !duplicated(g$bout_id)
    bo <- data.frame(meal_id = g$meal_id[first], participant = g$participant[first], bout_id = g$bout_id[first],
                     stringsAsFactors = FALSE)
    bo$start_ms <- as.numeric(tapply(g$timestamp_ms, g$bout_id, min)[bo$bout_id])
    bo$end_ms <- as.numeric(tapply(g$timestamp_ms, g$bout_id, max)[bo$bout_id])
    bo$duration_s <- (bo$end_ms - bo$start_ms) / 1000
    bo$n_gestures <- as.integer(table(g$bout_id)[bo$bout_id])
    t_start <- as.numeric(tapply(g$t_rel_s, g$bout_id, min)[bo$bout_id])
    D_b <- D[match(bo$meal_id, meals$meal_id)]
    k <- ifelse(D_b > 0, floor(3 * (t_start + bo$duration_s / 2) / D_b), 0)
    bo$phase <- as.integer(pmin(pmax(k, 0), 2) + 1)
  } else {
    bo <- data.frame(meal_id = character(0), participant = character(0), bout_id = character(0),
                     start_ms = numeric(0), end_ms = numeric(0), duration_s = numeric(0),
                     n_gestures = integer(0), phase = integer(0))
  }
  # bouts_phase
  bp <- ph[, c("meal_id", "participant", "phase", "phase_label", "phase_dur_s", "n_gestures")]
  bp$phase_label <- as.character(bp$phase_label)
  wb <- g[!(g$censored %in% TRUE) & g$igi_s < gap_s, , drop = FALSE]
  key_bp <- paste(bp$meal_id, bp$phase, sep = "|")
  ov_sum <- stats::setNames(rep(0, nrow(bp)), key_bp)
  fr_sum <- ov_sum
  if (nrow(wb)) {
    D_w <- D[match(wb$meal_id, meals$meal_id)]
    E_w <- end_s_meal[match(wb$meal_id, meals$meal_id)]
    t0 <- wb$t_rel_s
    t1 <- t0 + wb$igi_s
    for (p in 1:3) {
      p0 <- (p - 1) * D_w / 3
      p1 <- pmin(p * D_w / 3, E_w)
      ov <- pmax(pmin(t1, p1) - pmax(t0, p0), 0)
      fr <- ifelse(wb$igi_s > 0, ov / wb$igi_s, 0)
      key <- paste(wb$meal_id, p, sep = "|")
      s_ov <- tapply(ov, key, sum)
      s_fr <- tapply(fr, key, sum)
      hit <- intersect(names(s_ov), key_bp)
      ov_sum[hit] <- ov_sum[hit] + s_ov[hit]
      fr_sum[hit] <- fr_sum[hit] + s_fr[hit]
    }
  }
  bp$time_in_bouts_s <- pmin(unname(ov_sum[key_bp]), bp$phase_dur_s)
  bp$time_in_bouts_share <- ifelse(bp$phase_dur_s > 0, bp$time_in_bouts_s / bp$phase_dur_s, NA_real_)
  bp$within_bout_rate_pm <- ifelse(bp$time_in_bouts_s > 0, 60 * unname(fr_sum[key_bp]) / bp$time_in_bouts_s, NA_real_)
  rownames(bp) <- NULL
  list(bouts = bo, bouts_phase = bp)
}

# Everything the models need, for one variant.
prepare_rq3 <- function(data, variant = list()) {
  v <- .rq3_variant(variant)
  gap_s <- .rq3_bout_gap(data, v)
  sel <- .rq3_select_meals(data, v)
  gi <- .rq3_gestures(data, sel$meals, v, gap_s)
  phase <- .rq3_phase_table(sel$meals, gi, v$tail)
  # tail variants may drop meals with too little late-phase time left: keep the same meals everywhere
  meals <- sel$meals[sel$meals$meal_id %in% phase$meal_id, , drop = FALSE]
  gi <- gi[gi$meal_id %in% meals$meal_id, , drop = FALSE]

  # gesture set for the bout tables: truncated at the tail cut (intervals and bouts recomputed)
  D <- meals$duration_min * 60
  end_s <- D - .rq3_tail_cut(D, v$tail)
  g_b <- gi
  if (!is.null(v$tail)) {
    g_b <- g_b[g_b$t_rel_s < end_s[match(g_b$meal_id, meals$meal_id)], , drop = FALSE]
    g_b <- .rq3_recompute_igi(g_b, end_s[match(g_b$meal_id, meals$meal_id)])
    g_b <- .rq3_assign_bouts(g_b, gap_s)
  }
  bt <- .rq3_bout_tables(meals, g_b, phase, gap_s, end_s)

  notes <- sel$notes
  if (!is.null(v$bout_gap_s)) notes <- c(notes, sprintf("bout gap %.1f s (bouts rebuilt from gesture_intervals)", gap_s))
  list(variant = v, notes = notes, gap_s = gap_s, meals = meals, gi = gi, phase = phase,
       bins = .rq3_bin_table(meals, gi, data$bins, v$tail),
       bouts = bt$bouts, bouts_phase = bt$bouts_phase)
}

# ---------------------------------------------------------------------------------------------
# Models
# ---------------------------------------------------------------------------------------------

.rq3_fit_safely <- function(fun) {
  warns <- character(0)
  res <- withCallingHandlers(
    tryCatch(fun(), error = function(e) e),
    warning = function(w) {
      warns <<- c(warns, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  if (inherits(res, "error")) {
    return(list(fit = NULL, error = conditionMessage(res), warnings = warns))
  }
  list(fit = res, error = NA_character_, warnings = warns)
}

rq3_converged <- function(fit) {
  !is.null(fit) && isTRUE(fit$sdr$pdHess) && is.finite(as.numeric(stats::logLik(fit)))
}

# Phase NB GLMM: counts per meal x phase, log phase duration (min) offset.
# slope = TRUE adds a random phase effect by participant (sensitivity model).
fit_phase_nb_rq3 <- function(ph, slope = FALSE, family = glmmTMB::nbinom2()) {
  ph$participant <- factor(ph$participant)
  ph$meal_id <- factor(ph$meal_id)
  f <- if (slope) {
    n_gestures ~ phase_label + offset(log(phase_dur_s / 60)) +
      (1 + phase_label | participant) + (1 | participant:meal_id)
  } else {
    n_gestures ~ phase_label + offset(log(phase_dur_s / 60)) + (1 | participant / meal_id)
  }
  .rq3_fit_safely(function() glmmTMB::glmmTMB(f, data = ph, family = family))
}

# Piecewise-exponential hazard: counts per 30-s bin, log exposure (min) offset, linear in t_norm.
# slope = TRUE adds random t_norm slopes by participant and by meal (sensitivity model).
fit_hazard_nb_rq3 <- function(bt, slope = FALSE, family = glmmTMB::nbinom2()) {
  bt$participant <- factor(bt$participant)
  bt$meal_id <- factor(bt$meal_id)
  f <- if (slope) {
    n_gestures ~ bin_mid_t_norm + offset(log(exposure_s / 60)) +
      (1 + bin_mid_t_norm | participant) + (1 + bin_mid_t_norm | participant:meal_id)
  } else {
    n_gestures ~ bin_mid_t_norm + offset(log(exposure_s / 60)) + (1 | participant / meal_id)
  }
  .rq3_fit_safely(function() glmmTMB::glmmTMB(f, data = bt, family = family))
}

# Wald contrast of conditional fixed effects, exponentiated. L: named weights over fixef names.
rq3_coef_contrast <- function(fit, L, name) {
  b <- glmmTMB::fixef(fit)$cond
  V <- as.matrix(stats::vcov(fit)$cond)
  if (!all(names(L) %in% names(b))) stop("coefficient(s) not in model: ", paste(setdiff(names(L), names(b)), collapse = ", "))
  l <- stats::setNames(rep(0, length(b)), names(b))
  l[names(L)] <- L
  est <- sum(l * b)
  se <- sqrt(drop(t(l) %*% V[names(b), names(b)] %*% l))
  data.frame(contrast = name, log_estimate = est, se = se, estimate = exp(est),
             ci_low = exp(est - RQ3_Z * se), ci_high = exp(est + RQ3_Z * se),
             p_value = 2 * stats::pnorm(-abs(est / se)), stringsAsFactors = FALSE)
}

rq3_phase_contrasts <- function(fit) {
  rbind(
    rq3_coef_contrast(fit, c(phase_labelmiddle = 1), "middle_vs_early"),
    rq3_coef_contrast(fit, c(phase_labellate = 1), "late_vs_early"),
    rq3_coef_contrast(fit, c(phase_labellate = 1, phase_labelmiddle = -1), "late_vs_middle")
  )
}

# ---------------------------------------------------------------------------------------------
# Bout decomposition: log r = log share + log within-bout rate + log residual (exact identity)
# ---------------------------------------------------------------------------------------------

rq3_bout_components <- function(bp) {
  d <- bp
  d$rate_pm <- d$n_gestures / (d$phase_dur_s / 60)
  d$share <- d$time_in_bouts_share
  d$wbr <- d$within_bout_rate_pm
  d$resid <- d$rate_pm / (d$share * d$wbr)
  d$valid <- d$n_gestures > 0 & is.finite(d$share) & d$share > 0 & is.finite(d$wbr) & d$wbr > 0
  d$l_rate <- log(d$rate_pm)
  d$l_share <- log(d$share)
  d$l_wbr <- log(d$wbr)
  d$l_resid <- log(d$resid)
  d
}

# Paired per-meal log differences (late vs early, middle vs early). Meals with no gestures or no timed
# bout in either phase of a comparison are dropped from that comparison.
rq3_decomposition_pairs <- function(bp) {
  d <- rq3_bout_components(bp)
  pair_diff <- function(p_to, p_from) {
    a <- d[d$phase == p_to & d$valid, ]
    b <- d[d$phase == p_from & d$valid, ]
    m <- merge(a, b, by = c("meal_id", "participant"), suffixes = c("_to", "_from"))
    data.frame(meal_id = m$meal_id, participant = m$participant,
               comparison = rep(paste0(RQ3_PHASE_LEVELS[p_to], "_vs_", RQ3_PHASE_LEVELS[p_from]), nrow(m)),
               d_total = m$l_rate_to - m$l_rate_from, d_share = m$l_share_to - m$l_share_from,
               d_wbr = m$l_wbr_to - m$l_wbr_from, d_resid = m$l_resid_to - m$l_resid_from,
               stringsAsFactors = FALSE)
  }
  rbind(pair_diff(3, 1), pair_diff(2, 1))
}

# Gaussian LMM of one paired log difference: col ~ 1 + (1 | participant). Returns the fit wrapper.
rq3_decomposition_lmm <- function(dec, col) {
  dec$participant_f <- factor(dec$participant)
  f <- stats::as.formula(paste(col, "~ 1 + (1 | participant_f)"))
  .rq3_fit_safely(function() glmmTMB::glmmTMB(f, data = dec, family = stats::gaussian()))
}

# ---------------------------------------------------------------------------------------------
# Headline
# ---------------------------------------------------------------------------------------------

.rq3_headline_template <- function() {
  data.frame(
    rq = "RQ3",
    estimate_id = c("rq3_phase_rr_late_vs_early", "rq3_phase_rr_middle_vs_early", "rq3_hazard_rr_end_vs_start",
                    "rq3_bout_share_ratio_late_vs_early", "rq3_within_bout_rate_ratio_late_vs_early"),
    description = c(
      "Gesture rate ratio, last vs first third of meal (phase NB2 GLMM, log phase-duration offset, (1|participant/meal))",
      "Gesture rate ratio, middle vs first third of meal (phase NB2 GLMM)",
      "Gesture hazard ratio per unit t_norm, meal end vs start (piecewise-exponential NB2 GLMM on 30-s bins)",
      "Bout decomposition: ratio of time-in-bouts share, last vs first third (Gaussian LMM on paired log differences, (1|participant))",
      "Bout decomposition: within-bout gesture rate ratio, last vs first third (Gaussian LMM on paired log differences, (1|participant))"),
    estimate = NA_real_, ci_low = NA_real_, ci_high = NA_real_, p_value = NA_real_,
    scale = "ratio", confirmatory = c(TRUE, FALSE, FALSE, FALSE, FALSE),
    n_meals = NA_integer_, n_participants = NA_integer_, note = "",
    stringsAsFactors = FALSE)
}

.rq3_fail_note <- function(what, fw) {
  paste0(what, " did not converge: ", if (is.na(fw$error)) "non-PD Hessian" else fw$error)
}

headline_fit_rq3 <- function(data, variant = list()) {
  out <- .rq3_headline_template()
  v <- .rq3_variant(variant)
  na_note <- .rq3_not_applicable(v)
  if (!is.null(na_note)) {
    out$note <- na_note
    return(out)
  }
  if (identical(v$prominence, "minus2.5")) {
    out$note <- "prominence -2.5 deg requires rerunning stage 01; not computed"
    return(out)
  }
  prep <- prepare_rq3(data, variant)
  base_note <- paste(prep$notes, collapse = "; ")

  # phase NB GLMM
  fp <- fit_phase_nb_rq3(prep$phase)
  rows_phase <- c("rq3_phase_rr_late_vs_early", "rq3_phase_rr_middle_vs_early")
  out$n_meals[out$estimate_id %in% rows_phase] <- length(unique(prep$phase$meal_id))
  out$n_participants[out$estimate_id %in% rows_phase] <- length(unique(prep$phase$participant))
  if (rq3_converged(fp$fit)) {
    ct <- rq3_phase_contrasts(fp$fit)
    for (pair in list(c("rq3_phase_rr_late_vs_early", "late_vs_early"),
                      c("rq3_phase_rr_middle_vs_early", "middle_vs_early"))) {
      i <- out$estimate_id == pair[1]
      j <- ct$contrast == pair[2]
      out[i, c("estimate", "ci_low", "ci_high", "p_value")] <- ct[j, c("estimate", "ci_low", "ci_high", "p_value")]
    }
    out$note[out$estimate_id %in% rows_phase] <- base_note
  } else {
    out$note[out$estimate_id %in% rows_phase] <- .rq3_fail_note("phase model", fp)
  }

  # piecewise-exponential hazard
  fh <- fit_hazard_nb_rq3(prep$bins)
  i <- out$estimate_id == "rq3_hazard_rr_end_vs_start"
  out$n_meals[i] <- length(unique(prep$bins$meal_id))
  out$n_participants[i] <- length(unique(prep$bins$participant))
  if (rq3_converged(fh$fit)) {
    ch <- rq3_coef_contrast(fh$fit, c(bin_mid_t_norm = 1), "end_vs_start")
    out[i, c("estimate", "ci_low", "ci_high", "p_value")] <- ch[, c("estimate", "ci_low", "ci_high", "p_value")]
    out$note[i] <- base_note
  } else {
    out$note[i] <- .rq3_fail_note("hazard model", fh)
  }

  # bout decomposition (late vs early): share and within-bout-rate components
  dec <- rq3_decomposition_pairs(prep$bouts_phase)
  dec <- dec[dec$comparison == "late_vs_early", , drop = FALSE]
  gap_note <- sprintf("bout gap %.1f s", prep$gap_s)
  for (pair in list(c("rq3_bout_share_ratio_late_vs_early", "d_share"),
                    c("rq3_within_bout_rate_ratio_late_vs_early", "d_wbr"))) {
    i <- out$estimate_id == pair[1]
    out$n_meals[i] <- length(unique(dec$meal_id))
    out$n_participants[i] <- length(unique(dec$participant))
    if (nrow(dec) < 3 || length(unique(dec$participant)) < 2) {
      out$note[i] <- "too few meals with timed bouts in both thirds; not computed"
      next
    }
    fd <- rq3_decomposition_lmm(dec, pair[2])
    if (rq3_converged(fd$fit)) {
      cd <- rq3_coef_contrast(fd$fit, c("(Intercept)" = 1), pair[2])
      out[i, c("estimate", "ci_low", "ci_high", "p_value")] <- cd[, c("estimate", "ci_low", "ci_high", "p_value")]
      out$note[i] <- paste(c(base_note[nzchar(base_note)], if (is.null(v$bout_gap_s)) gap_note), collapse = "; ")
    } else {
      out$note[i] <- .rq3_fail_note("decomposition LMM", fd)
    }
  }
  out
}
