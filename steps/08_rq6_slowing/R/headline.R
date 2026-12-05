# steps/08_rq6_slowing/R/headline.R
#
# RQ6 (within-meal slowing): headline models, shared by 08_rq6_slowing.ipynb and step 09.
# Contract: steps/INTERFACES.md ("Refit functions for step 09").
#
#   load_inputs_rq6(root)                    -> named list of input tables (+ config hash check)
#   headline_fit_rq6(data, variant = list()) -> data.frame in the headline-estimate format
#
# Helpers used by the notebook: prepare_rq6(), fit_phase_nb_rq6(), fit_hazard_nb_rq6(),
# rq6_phase_contrasts(), rq6_coef_contrast(), rq6_converged().
#
# All functions are pure (no file writing, no global state). Packages: arrow, jsonlite, digest, glmmTMB.

RQ6_MIN_DURATION_MIN <- 5
RQ6_PHASE_LEVELS <- c("early", "middle", "late")
RQ6_Z <- stats::qnorm(0.975)

# ---------------------------------------------------------------------------------------------
# Loading
# ---------------------------------------------------------------------------------------------

.rq6_read_csv_opt <- function(path) {
  if (file.exists(path)) utils::read.csv(path, stringsAsFactors = FALSE) else NULL
}

check_config_hash_rq6 <- function(root) {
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

load_inputs_rq6 <- function(root) {
  sha <- check_config_hash_rq6(root)
  d03 <- file.path(root, "steps", "03_derived_tables", "outputs")
  rd <- function(f) as.data.frame(arrow::read_parquet(file.path(d03, f)))
  list(
    meals        = rd("meals_analysis.parquet"),
    gi           = rd("gesture_intervals.parquet"),
    bouts        = rd("bouts.parquet"),
    bouts_phase  = rd("bouts_phase.parquet"),
    bins         = rd("rq6_bins.parquet"),
    utensil_bias = .rq6_read_csv_opt(file.path(root, "steps", "05_rq4_signal", "outputs", "rq4_utensil_bias.csv")),
    rq2_outliers = .rq6_read_csv_opt(file.path(root, "steps", "04_rq2_diary", "outputs", "rq2_outliers.csv")),
    exclusions   = .rq6_read_csv_opt(file.path(root, "steps", "01g_gate1_data_qc", "outputs", "exclusions.csv")),
    config       = jsonlite::fromJSON(file.path(root, "config", "config_frozen.json"), simplifyVector = TRUE),
    config_sha256 = sha
  )
}

# ---------------------------------------------------------------------------------------------
# Variant handling and data preparation
# ---------------------------------------------------------------------------------------------

.rq6_variant <- function(variant) {
  defaults <- list(exclude_participant = NULL, exclude_rq2_outliers = FALSE, missing = "primary",
                   exclude_low_agreement = FALSE, prominence = "frozen", tail = NULL)
  unknown <- setdiff(names(variant), names(defaults))
  if (length(unknown)) stop("unknown variant key(s): ", paste(unknown, collapse = ", "))
  v <- defaults
  for (k in names(variant)) v[k] <- list(variant[[k]])
  if (!v$missing %in% c("primary", "cc", "mi")) stop("variant$missing must be primary, cc or mi")
  if (!v$prominence %in% c("frozen", "plus2.5", "minus2.5")) stop("variant$prominence must be frozen, plus2.5 or minus2.5")
  v
}

.rq6_tail_cut <- function(D_s, tail) {
  if (is.null(tail)) return(rep(0, length(D_s)))
  if (!is.null(tail$frac)) return(D_s * tail$frac)
  if (!is.null(tail$sec)) return(rep(tail$sec, length(D_s)))
  stop("variant$tail must be NULL, list(frac = <0-1>) or list(sec = <seconds>)")
}

# Meals in the RQ6 sample: analysis_ok, not calibration, duration >= 5 min, plus variant filters.
.rq6_select_meals <- function(data, v) {
  m <- data$meals
  keep <- (m$analysis_ok %in% TRUE) & !(m$is_calibration %in% TRUE) &
    !is.na(m$duration_min) & m$duration_min >= RQ6_MIN_DURATION_MIN
  notes <- character(0)
  fail <- NULL
  if (!is.null(v$exclude_participant)) {
    keep <- keep & !(as.character(m$participant) %in% v$exclude_participant)
    notes <- c(notes, paste0("excluded participant(s) ", paste(v$exclude_participant, collapse = ",")))
  }
  if (isTRUE(v$exclude_rq2_outliers)) {
    o <- data$rq2_outliers
    if (is.null(o)) {
      fail <- "rq2_outliers.csv not available"
    } else {
      out_ids <- as.character(o$meal_id[as.logical(o$out_any) %in% TRUE])
      keep <- keep & !(as.character(m$meal_id) %in% out_ids)
      notes <- c(notes, "RQ2 outlier meals (out_any) excluded")
    }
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
  if (v$missing != "primary") {
    notes <- c(notes, "missing-count variant not applicable to RQ6 (no diary counts used): primary sample")
  }
  m <- m[keep, , drop = FALSE]
  m$meal_id <- as.character(m$meal_id)
  m$participant <- as.character(m$participant)
  list(meals = m, notes = notes, fail = fail)
}

.rq6_gestures <- function(data, meal_ids, v) {
  gi <- data$gi
  gi$meal_id <- as.character(gi$meal_id)
  gi$participant <- as.character(gi$participant)
  gi <- gi[gi$meal_id %in% meal_ids, , drop = FALSE]
  if (identical(v$prominence, "plus2.5")) {
    thr <- as.numeric(data$config$PEAK_PROM_DEG) + 2.5
    if (!is.finite(thr)) stop("PEAK_PROM_DEG missing from config_frozen.json")
    gi <- gi[gi$prominence_deg >= thr, , drop = FALSE]
  }
  gi$phase <- as.integer(gi$phase)
  gi[order(gi$meal_id, gi$timestamp_ms), , drop = FALSE]
}

# One row per meal x phase: n_gestures counted from gesture_intervals, phase_dur_s = D/3
# (late phase shortened by the tail cut, gestures after D - cut dropped).
.rq6_phase_table <- function(meals, gi, tail = NULL, min_late_s = 30) {
  D <- meals$duration_min * 60
  cut <- .rq6_tail_cut(D, tail)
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
  ph$phase_label <- factor(RQ6_PHASE_LEVELS[ph$phase], levels = RQ6_PHASE_LEVELS)
  mi <- match(ph$meal_id, meals$meal_id)
  ph$utensil <- as.character(meals$utensil[mi])
  ph$duration_min <- meals$duration_min[mi]
  ph$log_duration <- log(meals$duration_min[mi])
  ph$tod_block <- as.character(meals$tod_block[mi])
  ph
}

# One row per meal x 30-s bin: exposure (truncated by tail cut) and gesture counts recounted
# from gesture_intervals (so that the prominence and tail variants use the same code path).
.rq6_bin_table <- function(meals, gi, bins, tail = NULL) {
  b <- bins
  b$meal_id <- as.character(b$meal_id)
  b$participant <- as.character(b$participant)
  b <- b[b$meal_id %in% meals$meal_id,
         c("meal_id", "participant", "bin_idx", "bin_start_s", "exposure_s", "bin_mid_t_norm"), drop = FALSE]
  D_m <- meals$duration_min * 60
  end_m <- D_m - .rq6_tail_cut(D_m, tail)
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

# Everything the models need, for one variant.
prepare_rq6 <- function(data, variant = list()) {
  v <- .rq6_variant(variant)
  sel <- .rq6_select_meals(data, v)
  if (!is.null(sel$fail)) return(list(variant = v, fail = sel$fail, notes = sel$notes))
  gi <- .rq6_gestures(data, sel$meals$meal_id, v)
  phase <- .rq6_phase_table(sel$meals, gi, v$tail)
  # tail variants may drop meals with too little late-phase time left: keep the same meals everywhere
  meals <- sel$meals[sel$meals$meal_id %in% phase$meal_id, , drop = FALSE]
  gi <- gi[gi$meal_id %in% meals$meal_id, , drop = FALSE]
  list(variant = v, fail = NULL, notes = sel$notes, meals = meals, gi = gi, phase = phase,
       bins = .rq6_bin_table(meals, gi, data$bins, v$tail))
}

# ---------------------------------------------------------------------------------------------
# Models
# ---------------------------------------------------------------------------------------------

.rq6_fit_safely <- function(fun) {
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

rq6_converged <- function(fit) {
  !is.null(fit) && isTRUE(fit$sdr$pdHess) && is.finite(as.numeric(stats::logLik(fit)))
}

# Phase NB GLMM: counts per meal x phase, log phase duration (min) offset.
# slope = TRUE adds a random phase effect by participant (sensitivity model).
fit_phase_nb_rq6 <- function(ph, slope = FALSE, family = glmmTMB::nbinom2()) {
  ph$participant <- factor(ph$participant)
  ph$meal_id <- factor(ph$meal_id)
  f <- if (slope) {
    n_gestures ~ phase_label + offset(log(phase_dur_s / 60)) +
      (1 + phase_label | participant) + (1 | participant:meal_id)
  } else {
    n_gestures ~ phase_label + offset(log(phase_dur_s / 60)) + (1 | participant / meal_id)
  }
  .rq6_fit_safely(function() glmmTMB::glmmTMB(f, data = ph, family = family))
}

# Piecewise-exponential hazard: counts per 30-s bin, log exposure (min) offset, linear in t_norm.
# slope = TRUE adds random t_norm slopes by participant and by meal (sensitivity model).
fit_hazard_nb_rq6 <- function(bt, slope = FALSE, family = glmmTMB::nbinom2()) {
  bt$participant <- factor(bt$participant)
  bt$meal_id <- factor(bt$meal_id)
  f <- if (slope) {
    n_gestures ~ bin_mid_t_norm + offset(log(exposure_s / 60)) +
      (1 + bin_mid_t_norm | participant) + (1 + bin_mid_t_norm | participant:meal_id)
  } else {
    n_gestures ~ bin_mid_t_norm + offset(log(exposure_s / 60)) + (1 | participant / meal_id)
  }
  .rq6_fit_safely(function() glmmTMB::glmmTMB(f, data = bt, family = family))
}

# Wald contrast of conditional fixed effects, exponentiated. L: named weights over fixef names.
rq6_coef_contrast <- function(fit, L, name) {
  b <- glmmTMB::fixef(fit)$cond
  V <- as.matrix(stats::vcov(fit)$cond)
  if (!all(names(L) %in% names(b))) stop("coefficient(s) not in model: ", paste(setdiff(names(L), names(b)), collapse = ", "))
  l <- stats::setNames(rep(0, length(b)), names(b))
  l[names(L)] <- L
  est <- sum(l * b)
  se <- sqrt(drop(t(l) %*% V[names(b), names(b)] %*% l))
  data.frame(contrast = name, log_estimate = est, se = se, estimate = exp(est),
             ci_low = exp(est - RQ6_Z * se), ci_high = exp(est + RQ6_Z * se),
             p_value = 2 * stats::pnorm(-abs(est / se)), stringsAsFactors = FALSE)
}

rq6_phase_contrasts <- function(fit) {
  rbind(
    rq6_coef_contrast(fit, c(phase_labelmiddle = 1), "middle_vs_early"),
    rq6_coef_contrast(fit, c(phase_labellate = 1), "late_vs_early"),
    rq6_coef_contrast(fit, c(phase_labellate = 1, phase_labelmiddle = -1), "late_vs_middle")
  )
}

# ---------------------------------------------------------------------------------------------
# Headline
# ---------------------------------------------------------------------------------------------

.rq6_headline_template <- function() {
  data.frame(
    rq = "RQ6",
    estimate_id = c("rq6_phase_rr_late_vs_early", "rq6_phase_rr_middle_vs_early", "rq6_hazard_rr_end_vs_start"),
    description = c(
      "Gesture rate ratio, last vs first third of meal (phase NB2 GLMM, log phase-duration offset, (1|participant/meal))",
      "Gesture rate ratio, middle vs first third of meal (phase NB2 GLMM)",
      "Gesture hazard ratio per unit t_norm, meal end vs start (piecewise-exponential NB2 GLMM on 30-s bins)"),
    estimate = NA_real_, ci_low = NA_real_, ci_high = NA_real_, p_value = NA_real_,
    scale = "ratio", confirmatory = c(TRUE, FALSE, FALSE),
    n_meals = NA_integer_, n_participants = NA_integer_, note = "",
    stringsAsFactors = FALSE)
}

headline_fit_rq6 <- function(data, variant = list()) {
  out <- .rq6_headline_template()
  v <- .rq6_variant(variant)
  if (identical(v$prominence, "minus2.5")) {
    out$note <- "prominence -2.5 deg requires rerunning stage 01; not computed"
    return(out)
  }
  prep <- prepare_rq6(data, variant)
  if (!is.null(prep$fail)) {
    out$note <- paste0("not computed: ", prep$fail)
    return(out)
  }
  base_note <- paste(prep$notes, collapse = "; ")

  fp <- fit_phase_nb_rq6(prep$phase)
  rows_phase <- c("rq6_phase_rr_late_vs_early", "rq6_phase_rr_middle_vs_early")
  out$n_meals[out$estimate_id %in% rows_phase] <- length(unique(prep$phase$meal_id))
  out$n_participants[out$estimate_id %in% rows_phase] <- length(unique(prep$phase$participant))
  if (rq6_converged(fp$fit)) {
    ct <- rq6_phase_contrasts(fp$fit)
    for (pair in list(c("rq6_phase_rr_late_vs_early", "late_vs_early"),
                      c("rq6_phase_rr_middle_vs_early", "middle_vs_early"))) {
      i <- out$estimate_id == pair[1]
      j <- ct$contrast == pair[2]
      out[i, c("estimate", "ci_low", "ci_high", "p_value")] <- ct[j, c("estimate", "ci_low", "ci_high", "p_value")]
    }
    out$note[out$estimate_id %in% rows_phase] <- base_note
  } else {
    out$note[out$estimate_id %in% rows_phase] <-
      paste0("phase model did not converge: ", if (is.na(fp$error)) "non-PD Hessian" else fp$error)
  }

  fh <- fit_hazard_nb_rq6(prep$bins)
  i <- out$estimate_id == "rq6_hazard_rr_end_vs_start"
  out$n_meals[i] <- length(unique(prep$bins$meal_id))
  out$n_participants[i] <- length(unique(prep$bins$participant))
  if (rq6_converged(fh$fit)) {
    ch <- rq6_coef_contrast(fh$fit, c(bin_mid_t_norm = 1), "end_vs_start")
    out[i, c("estimate", "ci_low", "ci_high", "p_value")] <- ch[, c("estimate", "ci_low", "ci_high", "p_value")]
    out$note[i] <- base_note
  } else {
    out$note[i] <- paste0("hazard model did not converge: ", if (is.na(fh$error)) "non-PD Hessian" else fh$error)
  }
  out
}
