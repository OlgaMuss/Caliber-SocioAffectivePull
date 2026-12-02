# CALIBER Wave 2 analysis as a plain R script. GENERATED from CALIBER_Wave2_2_Analysis.ipynb: do not edit by hand,
# change the notebook and regenerate. Run from the "2- Wave 2" folder:  Rscript CALIBER_Wave2_2_Analysis.R
T1_CSV <- "Results/T1_long_analysis.csv"; T2_CSV <- "Results/T2_long_analysis.csv"; SR_CSV <- "Results/T2_long_selfref.csv"; OUT_DIR_R <- "Results"; INSTALL_R_PACKAGES <- FALSE

cat("\n######## CELL 2\n")

# 1. R setup — check packages (installation optional) & load T1

pkgs <- c("irr", "dplyr", "tidyr", "ggplot2")
to_install <- pkgs[!sapply(pkgs, function(p) nzchar(system.file(package = p)))]
if (length(to_install)) {
  if (isTRUE(as.logical(INSTALL_R_PACKAGES)[1])) {
    install.packages(to_install, repos="https://cloud.r-project.org")
  } else {
    stop("Missing R package(s): ", paste(to_install, collapse=", "),
         ".\nInstall them once from a terminal, e.g.\n  conda install -n caliber_analysis -c conda-forge ",
         paste0("r-", tolower(to_install), collapse=" "),
         "\nor set INSTALL_R_PACKAGES = True in the first cell and re-run.")
  }
}

suppressPackageStartupMessages({
  library(irr); library(dplyr); library(tidyr); library(ggplot2)
})

OUT_DIR <- OUT_DIR_R

# Figure helpers: short display names (long names were cut off in panel titles) and one saving function
# with a white background (ggsave kept the transparent background of theme_minimal for some figures).
SHORT_NAMES <- c("Asserted certainty (reversed epistemic humility)" = "Asserted certainty")
short_name  <- function(x) { x <- as.character(x); ifelse(x %in% names(SHORT_NAMES), SHORT_NAMES[x], x) }
wrap_name   <- function(x, width = 22) sapply(as.character(x), function(s) paste(strwrap(s, width), collapse = "\n"))
# Totals (2026-12-01): append a recomputed total row when writing a table; the table in memory is unchanged.
TOTAL_DIM <- "TOTAL (all behaviors)"; TOTAL_CTX <- "TOTAL (all contexts)"; TOTAL_LVL <- "TOTAL (all levels)"
TOTAL_CAT <- "TOTAL (all categories)"
write_with_total <- function(df, total, file) {
  out <- dplyr::bind_rows(df, total)
  write.csv(out, file.path(OUT_DIR, file), row.names = FALSE)
  invisible(out)
}
save_fig    <- function(p, file, width, height) ggsave(file.path(OUT_DIR, file), p, width = width, height = height, dpi = 150, bg = "white")
t1 <- read.csv(T1_CSV, stringsAsFactors = FALSE)
cat("T1 rows:", nrow(t1), "\n")
cat("Participants:", paste(unique(t1$participant_id), collapse=", "), "\n")
T1_RESOLVED <- all(t1$choice_resolved %in% c("True", "TRUE", TRUE))
N_DIMS      <- n_distinct(t1$dimension)
GATE_MIN    <- ceiling(0.75 * N_DIMS)          # Wave 1 gate was 12/16
F1_OK       <- function(f, thr = 0.60) is.na(f) | f >= thr   # NA only when options are unresolved
if (!T1_RESOLVED) cat("\n!! Task 1 answer options are NOT resolved: precision, F1, empirical kappa and",
                      "confusion matrices are skipped / NA (see note at the top).\n\n")
cat("Dimensions:",  paste(sort(unique(t1$dimension)), collapse=", "), "\n")

cat("\n######## CELL 4\n")
# 2.1 Inter-rater agreement — overall (common set)

common_items <- unique(t1$item_id[t1$set_type == 'common'])
cat("Common-set items:", length(common_items), "| Participants:", n_distinct(t1$participant_id), "\n\n")

# Each survey item shows 8 randomly-drawn dimensions out of 18 as response options.
# Uniform P_e = 1/8 is the correct chance-agreement baseline.
K_CHOICES <- 8L

kappa_stats <- function(df, k_choices = K_CHOICES) {
  wide <- df %>%
    select(item_id, participant_id, selected_dimension) %>%
    pivot_wider(names_from = participant_id, values_from = selected_dimension,
                values_fn = first) %>%
    select(-item_id)
  wide <- wide[complete.cases(wide), , drop = FALSE]
  if (nrow(wide) < 2 || ncol(wide) < 2) return(NULL)
  m <- ncol(wide); N <- nrow(wide)

  # P_o: observed pairwise agreement (do.call always gives N x K matrix)
  cats    <- sort(unique(unlist(wide)))
  cnt_mat <- do.call(rbind, lapply(seq_len(N), function(i)
               sapply(cats, function(c) sum(wide[i,] == c, na.rm=TRUE))))
  if (!is.matrix(cnt_mat)) cnt_mat <- matrix(cnt_mat, nrow=N)
  P_oi <- apply(cnt_mat, 1, function(n) sum(n*(n-1))) / (m*(m-1))
  P_o  <- mean(P_oi)

  # P_e uniform: correct baseline given k equally-available response options
  P_e_uniform   <- 1 / k_choices
  kappa_uniform <- (P_o - P_e_uniform) / (1 - P_e_uniform)

  # P_e empirical: standard Fleiss (kept for reference only)
  pj              <- colSums(cnt_mat) / (N * m)
  P_e_empirical   <- sum(pj^2)
  kappa_empirical <- if (P_e_empirical < 1) (P_o - P_e_empirical) / (1 - P_e_empirical) else NA_real_

  kf          <- tryCatch(kappam.fleiss(wide), error = function(e) NULL)
  pct_unanimous <- mean(apply(wide, 1, function(r) length(unique(r)) == 1)) * 100
  pct_correct <- mean(df$selected_dimension == df$dimension, na.rm = TRUE) * 100

  list(kappa_uniform   = round(kappa_uniform,   3),
       P_o             = round(P_o,             3),
       P_e_uniform     = round(P_e_uniform,     3),
       kappa_empirical = round(kappa_empirical, 3),
       P_e_empirical   = round(P_e_empirical,   3),
       z               = if(!is.null(kf)) kf$statistic else NA_real_,
       p               = if(!is.null(kf)) kf$p.value   else NA_real_,
       pct_unanimous   = pct_unanimous,
       pct_correct     = pct_correct,
       n_items         = nrow(wide),
       n_raters        = ncol(wide))
}

kappa_interp <- function(k) {
  if (is.nan(k) || is.na(k)) return("Perfect agree (unanimous)")
  if (k < 0)    return("Poor (worse than chance)")
  if (k < 0.20) return("Slight")
  if (k < 0.40) return("Fair")
  if (k < 0.60) return("Moderate")
  if (k < 0.80) return("Substantial")
  return("Almost perfect")
}

res <- kappa_stats(t1 %>% filter(item_id %in% common_items))
res_total <- res    # overall result, used for the TOTAL rows of 2.2 and 2.2b
# Headline: free-marginal multirater kappa (Brennan & Prediger 1981; Randolph 2005), chance = 1/K_CHOICES,
# because each item offered a fixed set of 8 options. Fleiss' kappa (chance from pooled label shares over all
# 18 behaviors) is reported alongside for comparison. [DECISION 2026-11-17]
cat(sprintf("Free-marginal κ (chance = 1/%d) = %.3f  |  Fleiss' κ = %.3f\n",
    K_CHOICES, res$kappa_uniform, res$kappa_empirical))
cat(sprintf("  P_o = %.3f  |  P_e uniform = %.3f  |  P_e empirical = %.3f\n",
    res$P_o, res$P_e_uniform, res$P_e_empirical))
cat(sprintf("  %%exact (unanimous) = %.0f%%  |  %%correct = %.0f%%  (items=%d, raters=%d)\n",
    res$pct_unanimous, res$pct_correct, res$n_items, res$n_raters))
cat(sprintf("Interpretation: %s\n", kappa_interp(res$kappa_uniform)))

cat("\n######## CELL 5\n")
# 2.2 Fleiss' κ per dimension

dims <- sort(unique(t1$dimension))
kappa_by_dim <- do.call(rbind, lapply(dims, function(dim) {
  res <- kappa_stats(t1 %>% filter(dimension == dim, item_id %in% common_items))
  if (is.null(res)) return(NULL)
  data.frame(dimension=dim,
             kappa_uniform=res$kappa_uniform,
             P_o=res$P_o, P_e_uniform=res$P_e_uniform,
             kappa_empirical=res$kappa_empirical, P_e_empirical=res$P_e_empirical,
             pct_correct=round(res$pct_correct,1),
             pct_unanimous=round(res$pct_unanimous,1),
             n_items=res$n_items, stringsAsFactors=FALSE)
}))
kappa_by_dim <- kappa_by_dim %>%
  mutate(rater_agreement = sapply(kappa_uniform, kappa_interp)) %>%
  arrange(desc(kappa_uniform))
options(width=200)
print(kappa_by_dim[,c("dimension","kappa_uniform","P_o","pct_correct","pct_unanimous","n_items","rater_agreement")],
      row.names=FALSE, digits=3)
tot_kappa <- data.frame(kappa_uniform=res_total$kappa_uniform, P_o=res_total$P_o, P_e_uniform=res_total$P_e_uniform,
                        kappa_empirical=res_total$kappa_empirical, P_e_empirical=res_total$P_e_empirical,
                        pct_correct=round(res_total$pct_correct,1), pct_unanimous=round(res_total$pct_unanimous,1),
                        n_items=res_total$n_items, rater_agreement=kappa_interp(res_total$kappa_uniform))
write_with_total(kappa_by_dim, cbind(dimension=TOTAL_DIM, tot_kappa), "T1_kappa_by_dimension.csv")
cat("Exported: T1_kappa_by_dimension.csv (+ TOTAL row)\n")

cat("\n######## CELL 6\n")
# 2.2b Fleiss' κ per context

ctxs <- sort(unique(t1$context))
kappa_by_ctx <- do.call(rbind, lapply(ctxs, function(ctx) {
  res <- kappa_stats(t1 %>% filter(context==ctx, item_id %in% common_items))
  if (is.null(res)) return(NULL)
  data.frame(context=ctx,
             kappa_uniform=res$kappa_uniform,
             P_o=res$P_o, P_e_uniform=res$P_e_uniform,
             kappa_empirical=res$kappa_empirical,
             pct_correct=round(res$pct_correct,1),
             pct_unanimous=round(res$pct_unanimous,1),
             n_items=res$n_items, stringsAsFactors=FALSE)
}))
kappa_by_ctx <- kappa_by_ctx %>%
  mutate(rater_agreement = sapply(kappa_uniform, kappa_interp)) %>%
  arrange(desc(kappa_uniform))
#print(kappa_by_ctx, row.names=FALSE)
write_with_total(kappa_by_ctx, cbind(context=TOTAL_CTX, tot_kappa[, names(kappa_by_ctx)[-1]]), "T1_kappa_by_context.csv")
cat("Exported: T1_kappa_by_context.csv (+ TOTAL row)\n")
kappa_by_ctx

cat("\n######## CELL 7\n")
# 2.3 Per-dimension Accuracy, Precision, Recall, F1

perf <- t1 %>%
  group_by(dimension) %>%
  summarise(n_items=n(),
            n_correct=sum(is_correct=="True"|is_correct==TRUE, na.rm=TRUE),
            accuracy=round(n_correct/n_items, 10), .groups="drop")

all_dims <- sort(unique(t1$dimension))
prf_df <- do.call(rbind, lapply(all_dims, function(d) {
  tp <- sum(t1$dimension==d & t1$selected_dimension==d, na.rm=TRUE)
  fp <- sum(t1$dimension!=d & t1$selected_dimension==d, na.rm=TRUE)
  fn <- sum(t1$dimension==d & t1$selected_dimension!=d, na.rm=TRUE)
  prec   <- if(tp+fp>0) tp/(tp+fp) else NA
  recall <- if(tp+fn>0) tp/(tp+fn) else NA
  # rounded so that exact boundary values (e.g. F1 = 54/90 = 0.60) are not lost to floating-point error
  f1     <- if(!is.na(prec)&!is.na(recall)&(prec+recall)>0) round(2*prec*recall/(prec+recall), 10) else NA
  data.frame(dimension=d, precision=prec, recall=recall, f1=f1)
}))
if (!T1_RESOLVED) { prf_df$precision <- NA_real_; prf_df$f1 <- NA_real_ }
prf_df <- merge(perf[,c("dimension","accuracy")], prf_df, by="dimension") %>%
  mutate(status=case_when(is.na(f1)~"n/a (options unresolved)",f1>=0.80~"✓ Excellent",f1>=0.60~"✓ Good",f1>=0.40~"⚠ Review",TRUE~"✗ Revise")) %>%
  arrange(desc(f1))
options(width=200)
print(prf_df[,c("dimension","accuracy","precision","recall","f1","status")], row.names=FALSE, digits=3)
# TOTAL: pooled over all ratings; micro-averaged precision = recall = F1 = accuracy (one answer per rating)
tot_acc <- round(sum(t1$selected_dimension == t1$dimension, na.rm=TRUE) / nrow(t1), 10)
tot_prf <- data.frame(dimension=TOTAL_DIM, accuracy=tot_acc,
                      precision=if (T1_RESOLVED) tot_acc else NA_real_, recall=tot_acc,
                      f1=if (T1_RESOLVED) tot_acc else NA_real_)
tot_prf$status <- case_when(is.na(tot_prf$f1)~"n/a (options unresolved)", tot_prf$f1>=0.80~"✓ Excellent",
                            tot_prf$f1>=0.60~"✓ Good", tot_prf$f1>=0.40~"⚠ Review", TRUE~"✗ Revise")
write_with_total(prf_df, tot_prf, "T1_accuracy_precision_recall_f1.csv")
cat("Exported: T1_accuracy_precision_recall_f1.csv (+ TOTAL row)\n")


cat("\n######## CELL 8\n")
# 2.4 Confusion matrix (behaviors × behaviors)
if (T1_RESOLVED) withAutoprint({

OUT_DIR <- OUT_DIR_R

conf_mat <- table(Intended=t1$dimension, Identified=t1$selected_dimension)
conf_pct <- round(prop.table(conf_mat, margin=1)*100, 1)
print(conf_pct)

conf_df <- as.data.frame(conf_pct); names(conf_df) <- c("intended","identified","pct")
high <- conf_df %>% filter(intended!=identified, pct>15) %>% arrange(desc(pct))
cat("\nPairs with > 15% confusion:\n")
if(nrow(high)==0) cat("None.\n") else print(high, row.names=FALSE)

conf_wide <- cbind(intended_dimension=rownames(as.data.frame.matrix(conf_pct)), as.data.frame.matrix(conf_pct))
conf_counts <- as.data.frame(conf_mat); names(conf_counts) <- c("intended","identified","count")
conf_long <- merge(conf_df, conf_counts, by=c("intended","identified"))
conf_long <- conf_long[order(conf_long$intended, -conf_long$pct),]
# TOTAL row: share of ALL ratings that went to each identified behavior
tot_counts <- colSums(conf_mat)
tot_pct    <- round(tot_counts / sum(tot_counts) * 100, 1)
write_with_total(conf_wide, as.data.frame(c(list(intended_dimension=TOTAL_DIM), as.list(tot_pct)), check.names=FALSE),
                 "T1_confusion_matrix_pct.csv")
write_with_total(conf_long %>% mutate(across(c(intended, identified), as.character)),
                 data.frame(intended=TOTAL_DIM, identified=names(tot_pct), pct=as.numeric(tot_pct),
                            count=as.integer(tot_counts)), "T1_confusion_matrix_long.csv")
cat(sprintf("\nExported: T1_confusion_matrix_pct.csv (%d×%d), T1_confusion_matrix_long.csv (%d rows)\n",
    nrow(conf_wide), ncol(conf_wide)-1, nrow(conf_long)))
}, echo=FALSE) else {
  cat("Skipped: Task 1 answer options unresolved.\n")
  conf_long <- data.frame(intended=character(), identified=character(), pct=numeric(), count=integer())
}

cat("\n######## CELL 9\n")
# 2.4b Confusion Matrix Heatmap
if (T1_RESOLVED) withAutoprint({

# Readability (v2): short names, bigger canvas, numbers sized to the 18 x 18 grid, diagonal in bold,
# white text on dark cells, 0 % cells left empty
hm <- conf_df %>%
  mutate(intended = short_name(intended), identified = short_name(identified),
         diag = intended == identified,
         label = ifelse(pct >= 1, sprintf("%.0f", pct), ""))
lev <- sort(unique(hm$intended))
hm  <- hm %>% mutate(intended = factor(intended, levels = rev(lev)), identified = factor(identified, levels = lev))

p <- ggplot(hm, aes(x = identified, y = intended, fill = pct)) +
  geom_tile(color = "white", linewidth = 0.6) +
  geom_tile(data = subset(hm, diag), fill = NA, color = "#333333", linewidth = 0.6) +
  geom_text(aes(label = label, fontface = ifelse(diag, "bold", "plain"),
                color = ifelse(pct > 60, "white", "#111111")), size = 5.5) +
  scale_color_identity() +
  scale_fill_gradient(low = "#fff7ec", high = "#b30000", limits = c(0, 100), name = "% of answers") +
  scale_x_discrete(position = "top") +
  coord_fixed() +
  labs(title = "Task 1: which behavior raters identified",
       subtitle = "Row % of answers for each intended behavior; diagonal (outlined) = correct",
       x = "Identified behavior", y = "Intended behavior") +
  theme_minimal(base_size = 16) +
  theme(axis.text.x = element_text(angle = 45, hjust = 0, vjust = 0, size = 15),
        axis.text.y = element_text(size = 15),
        axis.title = element_text(size = 17, face = "bold"),
        plot.title = element_text(size = 24, face = "bold"),
        plot.subtitle = element_text(size = 16, color = "#444444"),
        plot.title.position = "plot",
        legend.position = "bottom", legend.key.width = unit(2.5, "cm"),
        plot.margin = margin(10, 90, 10, 10),   # room for the last rotated column label
        panel.grid = element_blank())

print(p)
save_fig(p, "T1_confusion_matrix_heatmap.png", width = 15, height = 15)
cat("\nExported: T1_confusion_matrix_heatmap.png\n")
}, echo=FALSE) else {
  cat("Skipped: Task 1 answer options unresolved.\n")
}

cat("\n######## CELL 10\n")
# 2.4c Confusion Between Categories
if (T1_RESOLVED) withAutoprint({

# Define dimension categories
# Categories are defined once, in the cleaning notebook (DIMS)
dim_cat      <- unique(t1[, c("dimension", "category")])
category_map <- setNames(dim_cat$category, dim_cat$dimension)

# Add category to t1 data
t1$intended_category <- category_map[as.character(t1$dimension)]
t1$identified_category <- category_map[as.character(t1$selected_dimension)]

# Create confusion matrix at category level
cat_conf_mat <- table(Intended=t1$intended_category, Identified=t1$identified_category)
cat_conf_pct <- round(prop.table(cat_conf_mat, margin=1)*100, 1)
print(cat_conf_pct)

cat_conf_df <- as.data.frame(cat_conf_pct)
names(cat_conf_df) <- c("intended", "identified", "pct")

# Create heatmap for category-level confusion
p_cat <- ggplot(cat_conf_df, aes(x=identified, y=intended, fill=pct)) +
  geom_tile(color="white", size=1.5) +
  geom_text(aes(label=sprintf("%.1f%%", pct)), size=10, color="black", fontface="bold") +
  scale_fill_gradient2(low="white", mid="#fee08b", high="#d73027",
                       midpoint=50, limits=c(0,100), name="%") +
  scale_x_discrete(position="bottom") +
  scale_y_discrete(limits=rev) +
  labs(title="Task 1: Category-Level Confusion Matrix",
       subtitle="Percentage of times dimensions from each category were identified as each category",
       x="Identified Category",
       y="Intended Category") +
  theme_minimal(base_size=12) +
  theme(
    axis.text.x=element_text(size=16, face="bold"),
    axis.text.y=element_text(size=16, face="bold"),
    axis.title=element_text(size=18, face="bold"),
    plot.title=element_text(size=24, face="bold"),
    plot.subtitle=element_text(size=14),
    legend.title=element_text(size=14),
    legend.text=element_text(size=12),
    panel.grid.major=element_blank(),
    panel.grid.minor=element_blank()
  )

print(p_cat)
save_fig(p_cat + theme(plot.title.position = "plot"), "T1_confusion_between_categories.png", width = 12, height = 10)
cat("\nExported: T1_confusion_between_categories.png\n")

# Export category confusion data
cat_conf_wide <- cbind(intended_category=rownames(as.data.frame.matrix(cat_conf_pct)), 
                       as.data.frame.matrix(cat_conf_pct))
cat_tot <- colSums(cat_conf_mat)
write_with_total(cat_conf_wide,
                 as.data.frame(c(list(intended_category=TOTAL_CAT), as.list(round(cat_tot/sum(cat_tot)*100, 1))), check.names=FALSE),
                 "T1_confusion_between_categories.csv")
cat("Exported: T1_confusion_between_categories.csv (+ TOTAL row)\n")
}, echo=FALSE) else {
  cat("Skipped: Task 1 answer options unresolved.\n")
}

cat("\n######## CELL 11\n")
# 2.4d Accuracy by Context

# Calculate accuracy by context
ctx_acc <- t1 %>%
  group_by(context) %>%
  summarise(n=n(), 
            n_correct=sum(is_correct=="True"|is_correct==TRUE, na.rm=TRUE),
            accuracy=n_correct/n, 
            .groups="drop") %>%
  arrange(desc(accuracy))

# Create bar chart
p_ctx_acc <- ggplot(ctx_acc, aes(x=reorder(context, -accuracy), y=accuracy*100)) +
  geom_bar(stat="identity", fill="#3288bd", width=0.7) +
  geom_text(aes(label=sprintf("%.1f%%", accuracy*100)), 
            vjust=-0.3, size=10, fontface="bold") +
  scale_y_continuous(limits=c(0, 105), breaks=seq(0, 100, 20), expand=c(0,0)) +
  labs(title="Task 1: recognition accuracy by context",
       subtitle="% of correct behavior identifications per context and sensitivity level",
       x="Context-sensitivity",
       y="Accuracy (%)") +
  theme_minimal(base_size=14) +
  theme(
    axis.text.x=element_text(size=20, face="bold", angle=45, hjust=1, vjust=1),
    axis.text.y=element_text(size=18),
    axis.title.x=element_text(size=24, face="bold", margin=margin(t=15)),
    axis.title.y=element_text(size=20, face="bold", margin=margin(r=15)),
    plot.title=element_text(size=30, face="bold"),
    plot.subtitle=element_text(size=22, color="#444444"),
    plot.title.position="plot",
    panel.grid.major.x=element_blank(),
    panel.grid.minor=element_blank()
  )

print(p_ctx_acc)
save_fig(p_ctx_acc, "T1_accuracy_by_context.png", width = 12, height = 10)
cat("\nExported: T1_accuracy_by_context.png\n")

cat("\n######## CELL 12\n")
# 2.5 Context effects on dimension recognition: 6 conditions (EXPLORATORY: not in the method file)

ctx_overall <- t1 %>%
  group_by(context) %>%
  summarise(n=n(), n_correct=sum(is_correct=="True"|is_correct==TRUE, na.rm=TRUE),
            accuracy=n_correct/n, .groups="drop") %>%
  arrange(desc(accuracy))
print(ctx_overall, row.names=FALSE)

cont_table <- table(context=t1$context, correct=t1$is_correct=="True"|t1$is_correct==TRUE)
chi_result <- chisq.test(cont_table)
print(chi_result)

if (chi_result$p.value < 0.10) {
  ctxs_vec <- sort(unique(t1$context))
  pairs_mat <- combn(ctxs_vec, 2)
  pair_list <- apply(pairs_mat, 2, function(p) {
    sub <- t1 %>% filter(context %in% p)
    ct  <- table(context=sub$context, correct=sub$is_correct=="True"|sub$is_correct==TRUE)
    if(nrow(ct)<2) return(NULL)
    chi <- tryCatch(chisq.test(ct), error=function(e) NULL)
    if(is.null(chi)) return(NULL)
    data.frame(ctx1=p[1], ctx2=p[2], chi_sq=chi$statistic, p_raw=chi$p.value)
  })
  pair_df <- do.call(rbind, Filter(Negate(is.null), pair_list))
  pair_df$p_bonf <- p.adjust(pair_df$p_raw, method="bonferroni")
  pair_df$sig    <- ifelse(pair_df$p_bonf<.05, "*", "")
  cat("\nBonferroni pairwise comparisons:\n")
  print(pair_df %>% arrange(p_bonf), row.names=FALSE, digits=4)
}

cat("\n######## CELL 13\n")
# 2.6 Per-context descriptive statistics (grouped by main context)

cat("\n=== DESCRIPTIVE STATISTICS PER CONTEXT ===\n\n")

# Parse context into main context and sensitivity level
t1_parsed <- t1 %>%
  mutate(
    main_context = case_when(
      grepl("Educational", context) ~ "Educational",
      grepl("Emotional", context) ~ "Emotional",
      grepl("Entertainment", context) ~ "Entertainment",
      TRUE ~ "Other"
    ),
    sensitivity = case_when(
      grepl("-Low", context) ~ "Low",
      grepl("-High", context) ~ "High",
      TRUE ~ "Unknown"
    )
  )

# Statistics by main context and sensitivity
ctx_by_sensitivity <- t1_parsed %>%
  group_by(main_context, sensitivity) %>%
  summarise(
    n = n(),
    n_correct = sum(is_correct=="True"|is_correct==TRUE, na.rm=TRUE),
    accuracy = n_correct/n,
    accuracy_pct = round(accuracy*100, 1),
    se = sqrt((accuracy*(1-accuracy))/n),
    ci_lower = pmax(0, accuracy - 1.96*se),
    ci_upper = pmin(1, accuracy + 1.96*se),
    .groups="drop"
  ) %>%
  arrange(main_context, sensitivity)

cat("Accuracy by Context Type and Sensitivity Level:\n")
print(ctx_by_sensitivity %>% 
      mutate(ci_range = sprintf("[%.1f%%, %.1f%%]", ci_lower*100, ci_upper*100)) %>%
      select(main_context, sensitivity, n, n_correct, accuracy_pct, ci_range),
      row.names=FALSE)

# Summary by main context (collapsed across sensitivity)
cat("\n\nSummary by Main Context (across sensitivity levels):\n")
ctx_summary <- t1_parsed %>%
  group_by(main_context) %>%
  summarise(
    n_total = n(),
    n_correct = sum(is_correct=="True"|is_correct==TRUE, na.rm=TRUE),
    accuracy = n_correct/n_total,
    accuracy_pct = round(accuracy*100, 1),
    .groups="drop"
  ) %>%
  arrange(desc(accuracy))
print(ctx_summary, row.names=FALSE)

# Sensitivity effect within each context
cat("\n\nSensitivity Effect (High - Low) within each Context:\n")
sensitivity_effect <- ctx_by_sensitivity %>%
  select(main_context, sensitivity, accuracy_pct) %>%
  pivot_wider(names_from=sensitivity, values_from=accuracy_pct) %>%
  mutate(
    diff_high_minus_low = High - Low,
    direction = ifelse(diff_high_minus_low < 0, "↓ Lower accuracy in High", "↑ Higher accuracy in High")
  )
print(sensitivity_effect, row.names=FALSE)

# Rater performance by main context
cat("\n\nRater Performance by Main Context:\n")
ctx_rater <- t1_parsed %>%
  group_by(main_context, participant_id) %>%
  summarise(n=n(), 
            n_correct=sum(is_correct=="True"|is_correct==TRUE, na.rm=TRUE),
            accuracy=n_correct/n, .groups="drop") %>%
  group_by(main_context) %>%
  summarise(
    n_raters = n_distinct(participant_id),
    mean_acc = mean(accuracy),
    sd_acc = sd(accuracy),
    min_acc = min(accuracy),
    max_acc = max(accuracy),
    .groups="drop"
  ) %>%
  arrange(desc(mean_acc))
print(ctx_rater, row.names=FALSE, digits=3)

# Validation threshold check by context-sensitivity combination
cat("\n\nValidation Threshold Check (≥60% accuracy):\n")
threshold_check <- ctx_by_sensitivity %>%
  mutate(
    status = case_when(
      accuracy >= 0.70 ~ "✓ Good",
      accuracy >= 0.60 ~ "✓ Acceptable",
      TRUE ~ "✗ Below threshold"
    )
  ) %>%
  select(main_context, sensitivity, accuracy_pct, status)
print(threshold_check, row.names=FALSE)

# Chi-square test for main context effect
cat("\n\n=== CHI-SQUARE TEST: MAIN CONTEXT EFFECT ===\n")
cont_table_ctx <- table(main_context=t1_parsed$main_context, 
                         correct=t1_parsed$is_correct=="True"|t1_parsed$is_correct==TRUE)
chi_ctx <- chisq.test(cont_table_ctx)
print(chi_ctx)

# Bonferroni pairwise comparisons for main context
if (chi_ctx$p.value < 0.10) {
  cat("\nBonferroni pairwise comparisons (Main Context):\n")
  ctxs_main <- sort(unique(t1_parsed$main_context))
  pairs_ctx <- combn(ctxs_main, 2)
  pair_list_ctx <- apply(pairs_ctx, 2, function(p) {
    sub <- t1_parsed %>% filter(main_context %in% p)
    ct  <- table(main_context=sub$main_context, 
                 correct=sub$is_correct=="True"|sub$is_correct==TRUE)
    if(nrow(ct)<2) return(NULL)
    chi <- tryCatch(chisq.test(ct), error=function(e) NULL)
    if(is.null(chi)) return(NULL)
    data.frame(ctx1=p[1], ctx2=p[2], chi_sq=chi$statistic, p_raw=chi$p.value)
  })
  pair_df_ctx <- do.call(rbind, Filter(Negate(is.null), pair_list_ctx))
  pair_df_ctx$p_bonf <- p.adjust(pair_df_ctx$p_raw, method="bonferroni")
  pair_df_ctx$sig    <- ifelse(pair_df_ctx$p_bonf<.05, "*", "")
  print(pair_df_ctx %>% arrange(p_bonf), row.names=FALSE, digits=4)
} else {
  cat("\nNo significant main context effect (p >= .10), skipping pairwise comparisons.\n")
}

# Chi-square test for sensitivity effect
cat("\n\n=== CHI-SQUARE TEST: SENSITIVITY EFFECT ===\n")
cont_table_sens <- table(sensitivity=t1_parsed$sensitivity, 
                          correct=t1_parsed$is_correct=="True"|t1_parsed$is_correct==TRUE)
chi_sens <- chisq.test(cont_table_sens)
print(chi_sens)

# Calculate effect sizes
cat("\n\n=== EFFECT SIZES ===\n")
# Cramér's V for main context
n_total <- sum(cont_table_ctx)
cramers_v_ctx <- sqrt(chi_ctx$statistic / (n_total * (min(dim(cont_table_ctx)) - 1)))
cat(sprintf("Main Context - Cramér's V: %.3f\n", cramers_v_ctx))

# Cramér's V for sensitivity
cramers_v_sens <- sqrt(chi_sens$statistic / (n_total * (min(dim(cont_table_sens)) - 1)))
cat(sprintf("Sensitivity - Cramér's V: %.3f\n", cramers_v_sens))

cat("\n######## CELL 15\n")
# 3.0 Load T2 data

t2 <- read.csv(T2_CSV, stringsAsFactors=FALSE, colClasses=c(participant_id="character", item_id="character"))
cat("T2 rows:", nrow(t2), "\n")
# v2.1: Wave 2 + Wave 2.1 pooled (column survey); the two panels rated different items
print(t2 %>% group_by(survey) %>%
        summarise(raters=n_distinct(participant_id), rows=n(), items=n_distinct(item_id),
                  common_items=n_distinct(item_id[set_type=="common"]),
                  confidence_missing=sum(is.na(confidence)), .groups="drop"))
stopifnot(!any(duplicated(t2[, c("participant_id", "item_id")])))
cat("Participants:", paste(unique(t2$participant_id), collapse=", "), "\n")
dims2 <- sort(unique(t2$dimension))

cat("\n######## CELL 16\n")
# 3.1 Krippendorff's α per dimension (ordinal, §3.5.2.1)
# v2.1: missing ratings allowed (Wave 2 and Wave 2.1 panels rated different items). Items need >= 2 ratings.
# Identical to the complete-case version whenever every rater rated every item (the 14 established behaviors).

common_items2 <- unique(t2$item_id[t2$set_type=='common'])
cat("T2 common-set items:", length(common_items2), "| Participants:", n_distinct(t2$participant_id), "\n")

level_wide <- function(d) {
  wide <- d %>%
    select(item_id, participant_id, selected_level) %>%
    pivot_wider(names_from=participant_id, values_from=selected_level, values_fn=first) %>%
    select(-item_id)
  wide[rowSums(!is.na(wide)) >= 2, colSums(!is.na(wide)) > 0, drop=FALSE]
}

wkappa_df <- do.call(rbind, lapply(dims2, function(dim) {
  wide <- level_wide(t2 %>% filter(dimension==dim, item_id %in% common_items2))
  if(nrow(wide)<2||ncol(wide)<2) return(NULL)
  ka <- tryCatch(kripp.alpha(t(as.matrix(wide)), method="ordinal"), error=function(e) NULL)
  data.frame(dimension=dim, kappaw=if(!is.null(ka)) round(ka$value, 10) else NA_real_,
             n_items=nrow(wide), n_raters=ncol(wide))
}))

all_wide  <- level_wide(t2 %>% filter(item_id %in% common_items2))
pooled_ka <- kripp.alpha(t(as.matrix(all_wide)), method="ordinal")
cat(sprintf("\nPooled Krippendorff's α = %.3f  (items=%d, raters=%d across both panels)\n",
    pooled_ka$value, nrow(all_wide), ncol(all_wide)))

# v2.1: the same alpha within each panel, for reference (Wave 2 alone = the value reported on 2026-11-17)
ka_by_survey <- do.call(rbind, lapply(sort(unique(t2$survey)), function(s) {
  w <- level_wide(t2 %>% filter(survey==s, item_id %in% common_items2))
  data.frame(survey=s, alpha=round(kripp.alpha(t(as.matrix(w)), method="ordinal")$value, 10),
             n_items=nrow(w), n_raters=ncol(w))
}))
print(ka_by_survey, row.names=FALSE)

wkappa_df <- wkappa_df %>%
  mutate(rater_agreement = sapply(kappaw, kappa_interp)) %>%
  arrange(desc(kappaw))
print(wkappa_df, row.names=FALSE)
tot_wk <- data.frame(dimension=TOTAL_DIM, kappaw=round(pooled_ka$value, 10), n_items=nrow(all_wide),
                     n_raters=ncol(all_wide), rater_agreement=kappa_interp(pooled_ka$value))
write_with_total(wkappa_df, tot_wk, "T2_kappaw.csv")

cat("\n######## CELL 17\n")
# 3.2 Agreement statistics: perfect, within-1, MAD, CV

agree_by_dim <- t2 %>%
  group_by(dimension, true_level) %>%
  summarise(pct_exact=mean(selected_level==true_level, na.rm=TRUE),
            pct_within1=mean(abs(selected_level-true_level)<=1, na.rm=TRUE),
            mad=mean(abs(selected_level-true_level), na.rm=TRUE),
            mean_sel=mean(selected_level, na.rm=TRUE),
            sd_sel=sd(selected_level, na.rm=TRUE), .groups="drop") %>%
  group_by(dimension) %>%
  summarise(perfect=mean(pct_exact,na.rm=TRUE), within1=mean(pct_within1,na.rm=TRUE),
            mad=mean(mad,na.rm=TRUE), sd_rating=mean(sd_sel,na.rm=TRUE), .groups="drop") %>%
  mutate(status=case_when(
    perfect>=0.60&within1>=0.90~"✓ Clear", perfect>=0.45&within1>=0.80~"✓ Good",
    perfect>=0.35&within1>=0.70~"⚠ Review", TRUE~"✗ Revise")) %>%
  arrange(desc(perfect))
print(agree_by_dim, row.names=FALSE, digits=2)
# TOTAL: same two-step computation (per true level, then mean over levels) on all ratings
tot_agree <- t2 %>%
  group_by(true_level) %>%
  summarise(pct_exact=mean(selected_level==true_level, na.rm=TRUE),
            pct_within1=mean(abs(selected_level-true_level)<=1, na.rm=TRUE),
            mad=mean(abs(selected_level-true_level), na.rm=TRUE),
            sd_sel=sd(selected_level, na.rm=TRUE), .groups="drop") %>%
  summarise(perfect=mean(pct_exact,na.rm=TRUE), within1=mean(pct_within1,na.rm=TRUE),
            mad=mean(mad,na.rm=TRUE), sd_rating=mean(sd_sel,na.rm=TRUE)) %>%
  mutate(dimension=TOTAL_DIM, status=case_when(
    perfect>=0.60&within1>=0.90~"✓ Clear", perfect>=0.45&within1>=0.80~"✓ Good",
    perfect>=0.35&within1>=0.70~"⚠ Review", TRUE~"✗ Revise"), .before=1)
write_with_total(agree_by_dim, tot_agree, "T2_agree_by_dim.csv")

cat("\n######## CELL 18\n")
# 3.2b Task 2: Key Metrics by Dimension

# Merge kappa and agreement data
t2_metrics <- wkappa_df %>%
  left_join(agree_by_dim, by="dimension") %>%
  arrange(desc(kappaw))

# Readability (v2): one value label per behavior (alpha, on the bar); exact and within-1 agreement as
# points with a legend instead of lines with a label on every point; alpha bands named correctly;
# 0.60 threshold drawn; short names; white background.
t2_metrics <- t2_metrics %>%
  mutate(alpha_band = cut(kappaw, breaks = c(-Inf, 0.40, 0.60, 0.80, Inf), right = FALSE,
                          labels = c("Poor (< .40)", "Moderate (.40-.60)", "Substantial (.60-.80)", "Almost perfect (>= .80)")),
         label = short_name(dimension))
t2_metrics$label <- factor(t2_metrics$label, levels = t2_metrics$label[order(-t2_metrics$kappaw)])
pts <- bind_rows(t2_metrics %>% transmute(label, value = perfect * 100, measure = "Exact level"),
                 t2_metrics %>% transmute(label, value = within1 * 100, measure = "Within 1 level"))

p_t2 <- ggplot(t2_metrics, aes(x = label)) +
  geom_col(aes(y = kappaw * 100, fill = alpha_band), width = 0.7) +
  geom_text(aes(y = 3, label = sprintf("%.2f", kappaw)), vjust = 0, size = 5.5, fontface = "bold", color = "#111111") +
  geom_hline(yintercept = 60, linetype = "dashed", color = "#555555", linewidth = 0.6) +
  geom_point(data = pts, aes(y = value, shape = measure, color = measure), size = 4.5, stroke = 1.2) +
  scale_fill_manual(values = c("Poor (< .40)" = "#fdae61", "Moderate (.40-.60)" = "#fee08b",
                               "Substantial (.60-.80)" = "#a6d96a", "Almost perfect (>= .80)" = "#1a9850"),
                    drop = FALSE, name = "Krippendorff's α (bars)") +
  scale_shape_manual(values = c("Exact level" = 16, "Within 1 level" = 5), name = "Agreement with intended level (%)") +
  scale_color_manual(values = c("Exact level" = "#08306b", "Within 1 level" = "#2171b5"), name = "Agreement with intended level (%)") +
  scale_x_discrete(labels = function(x) wrap_name(x, 22)) +
  scale_y_continuous(limits = c(0, 102), breaks = seq(0, 100, 20), expand = c(0, 0)) +
  labs(title = "Task 2: level identification by behavior",
       subtitle = "Bars: Krippendorff's α × 100 (value at the base). Points: % of ratings at the exact intended level, and within one level. Dashed line: 0.60 threshold for α",
       x = NULL, y = "α × 100  /  % of ratings") +
  theme_minimal(base_size = 16) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 15),
        axis.text.y = element_text(size = 15),
        axis.title.y = element_text(size = 16, face = "bold"),
        plot.title = element_text(size = 24, face = "bold"),
        plot.subtitle = element_text(size = 15, color = "#444444"),
        plot.title.position = "plot",
        legend.position = "top", legend.box = "vertical", legend.justification = "left",
        legend.title = element_text(size = 14, face = "bold"), legend.text = element_text(size = 14),
        plot.margin = margin(10, 10, 10, 30),   # room for the first rotated label
        panel.grid.major.x = element_blank(), panel.grid.minor = element_blank())

print(p_t2)
save_fig(p_t2, "T2_metrics_by_dimension.png", width = 16, height = 10)
cat("\nExported: T2_metrics_by_dimension.png\n")

cat("\n######## CELL 19\n")
# 3.3 Per-dimension 5×5 confusion heatmaps

library(ggplot2)

all_cm <- do.call(rbind, lapply(dims2, function(dim) {
  sub <- t2 %>% filter(dimension==dim, !is.na(true_level), !is.na(selected_level))
  if(nrow(sub)==0) return(NULL)
  cm <- table(true_level     = factor(sub$true_level,     levels=1:5),
              selected_level = factor(sub$selected_level, levels=1:5))
  df <- as.data.frame(prop.table(cm, margin=1)*100)
  df$dimension <- short_name(dim)
  df
}))

# integer copies for diagonal check, then ordered factors for axis display
all_cm$tl_int     <- as.integer(as.character(all_cm$true_level))
all_cm$sl_int     <- as.integer(as.character(all_cm$selected_level))
all_cm$is_correct <- all_cm$tl_int == all_cm$sl_int
all_cm$true_level     <- factor(all_cm$tl_int, levels=rev(1:5))
all_cm$selected_level <- factor(all_cm$sl_int, levels=1:5)

p <- ggplot(all_cm, aes(x=selected_level, y=true_level, fill=Freq)) +
  geom_tile(color="white", linewidth=0.5) +
  geom_tile(data=subset(all_cm, is_correct), color="#111111", linewidth=1.2, fill=NA) +
  geom_text(aes(label=ifelse(round(Freq)>0, sprintf("%.0f%%", round(Freq)), "")),
            size=6, fontface="bold",
            color=ifelse(all_cm$Freq>55, "white", "#111111")) +
  scale_fill_gradient2(low="#eef5fc", mid="#4292c6", high="#08306b",
                       midpoint=50, limits=c(0,100), name="Row %") +
  scale_x_discrete(name="Selected Level", labels=1:5) +
  scale_y_discrete(name="True Level",     labels=rev(1:5)) +
  # scales = "free": level labels on every panel (all panels have levels 1-5)
  facet_wrap(~dimension, ncol=4, scales="free", labeller = labeller(dimension = function(x) wrap_name(x, 28))) +
  theme_minimal(base_size=11) +
  theme(
    strip.text    = element_text(size=20, face="bold"),
    axis.text     = element_text(size=20),
    axis.title    = element_text(size=20, face="bold"),
    panel.grid    = element_blank(),
    panel.spacing = unit(0.8, "lines"),
    legend.title  = element_text(size=20),
    legend.text   = element_text(size=18),
    plot.title    = element_text(size=30, face="bold"),
    plot.subtitle = element_text(size=25)
  ) +
  theme(plot.title.position = "plot", legend.position = "bottom", legend.key.width = unit(2.5, "cm")) +
  labs(title    = "Task 2: level identification by behavior (row %)",
       subtitle = "Rows: intended level. Columns: level selected by raters. Outlined cells: correct level")

save_fig(p, "T2_confusion_heatmaps.png", width = 20, height = 22)
out_png <- file.path(OUT_DIR, "T2_confusion_heatmaps.png")
cat("Saved:", out_png, "\n")
print(p)

cat("\n######## CELL 20\n")
# 3.3b Adjacent vs non-adjacent confusion rates (§3.5.2.2)

adj_rates <- t2 %>%
  filter(!is.na(true_level), !is.na(selected_level)) %>%
  mutate(err=abs(selected_level-true_level),
         type=case_when(err==0~"correct",err==1~"adjacent",TRUE~"non_adjacent")) %>%
  group_by(dimension, true_level) %>%
  summarise(n=n(), pct_correct=mean(type=="correct")*100,
            pct_adj=mean(type=="adjacent")*100,
            pct_non_adj=mean(type=="non_adjacent")*100, .groups="drop")

adj_overall <- t2 %>%
  filter(!is.na(true_level), !is.na(selected_level)) %>%
  mutate(err=abs(selected_level-true_level),
         type=case_when(err==0~"correct",err==1~"adjacent",TRUE~"non_adjacent")) %>%
  group_by(true_level) %>%
  summarise(n=n(), pct_correct=mean(type=="correct")*100,
            pct_adj=mean(type=="adjacent")*100,
            pct_non_adj=mean(type=="non_adjacent")*100, .groups="drop")

cat("Pooled adjacent/non-adjacent confusion by true level:\n")
print(adj_overall, row.names=FALSE, digits=3)

flagged <- adj_rates %>% filter(pct_non_adj>10)
cat(sprintf("\nCells with non-adjacent > 10%%: %d\n", nrow(flagged)))
if(nrow(flagged)>0) print(flagged %>% arrange(desc(pct_non_adj)) %>% head(15), row.names=FALSE, digits=3)

# TOTAL rows: all behaviors per true level (= adj_overall), then all behaviors and all levels (true_level empty)
adj_all <- t2 %>% filter(!is.na(true_level), !is.na(selected_level)) %>%
  mutate(err=abs(selected_level-true_level)) %>%
  summarise(n=n(), pct_correct=mean(err==0)*100, pct_adj=mean(err==1)*100, pct_non_adj=mean(err>1)*100)
write_with_total(adj_rates,
                 bind_rows(adj_overall %>% mutate(dimension=TOTAL_DIM, .before=1),
                           adj_all %>% mutate(dimension=paste(TOTAL_DIM, "/", TOTAL_LVL), true_level=NA, .before=1)),
                 "T2_adjacent_confusion_rates.csv")
cat("Exported: T2_adjacent_confusion_rates.csv (+ TOTAL rows)\n")


cat("\n######## CELL 21\n")
# 3.4 Level accuracy + systematic bias

level_acc <- t2 %>%
  filter(!is.na(true_level)) %>%
  group_by(dimension, true_level) %>%
  summarise(n=n(),
            accuracy=mean(selected_level==true_level, na.rm=TRUE),
            mean_error=mean(selected_level-true_level, na.rm=TRUE), .groups="drop") %>%
  mutate(bias=ifelse(mean_error>0.5,"over-estimated",ifelse(mean_error<(-0.5),"under-estimated","well-calibrated")))
print(level_acc, row.names=FALSE, digits=2)

overall_level <- t2 %>%
  filter(!is.na(true_level)) %>%
  group_by(true_level) %>%
  summarise(accuracy=mean(selected_level==true_level, na.rm=TRUE), n=n(), .groups="drop")
cat("\nOverall accuracy per true level:\n")
print(overall_level, row.names=FALSE, digits=2)

bias_lab <- function(e) ifelse(e>0.5,"over-estimated",ifelse(e<(-0.5),"under-estimated","well-calibrated"))
t2_lv    <- t2 %>% filter(!is.na(true_level))
tot_lvl  <- t2_lv %>% group_by(true_level) %>%
  summarise(n=n(), accuracy=mean(selected_level==true_level, na.rm=TRUE),
            mean_error=mean(selected_level-true_level, na.rm=TRUE), .groups="drop") %>%
  mutate(dimension=TOTAL_DIM, bias=bias_lab(mean_error), .before=1)
tot_all  <- t2_lv %>% summarise(n=n(), accuracy=mean(selected_level==true_level, na.rm=TRUE),
                                mean_error=mean(selected_level-true_level, na.rm=TRUE)) %>%
  mutate(dimension=paste(TOTAL_DIM, "/", TOTAL_LVL), true_level=NA, bias=bias_lab(mean_error), .before=1)
write_with_total(level_acc, bind_rows(tot_lvl, tot_all), "T2_level_accuracy_bias.csv")
write_with_total(overall_level %>% mutate(true_level=as.character(true_level)),
                 data.frame(true_level=TOTAL_LVL, accuracy=tot_all$accuracy, n=tot_all$n), "T2_overall_accuracy_by_level.csv")

t2_cm   <- table(true_level=factor(t2$true_level[!is.na(t2$true_level)],levels=1:5),
                 selected_level=factor(t2$selected_level[!is.na(t2$true_level)],levels=1:5))
t2_pct  <- round(prop.table(t2_cm, margin=1)*100, 1)
t2_wide <- cbind(true_level=rownames(as.data.frame.matrix(t2_pct)), as.data.frame.matrix(t2_pct))
t2_long <- merge(as.data.frame(t2_pct), as.data.frame(t2_cm), by=c("true_level","selected_level"))
names(t2_long) <- c("true_level","selected_level","pct","count")
t2_tot <- colSums(t2_cm)
write_with_total(t2_wide, as.data.frame(c(list(true_level=TOTAL_LVL), as.list(round(t2_tot/sum(t2_tot)*100, 1))), check.names=FALSE),
                 "T2_confusion_matrix_pct.csv")
write_with_total(t2_long %>% mutate(across(c(true_level, selected_level), as.character)),
                 data.frame(true_level=TOTAL_LVL, selected_level=names(t2_tot), pct=round(as.numeric(t2_tot)/sum(t2_tot)*100, 1),
                            count=as.integer(t2_tot)), "T2_confusion_matrix_long.csv")
cat("Exported: T2_level_accuracy_bias.csv, T2_confusion_matrix_pct.csv, T2_confusion_matrix_long.csv\n")

cat("\n######## CELL 22\n")
# 3.5 Level functioning analysis (§3.5.2.3)

# 1. Level usage + chi-square
usage <- t2 %>% filter(!is.na(selected_level)) %>%
  count(selected_level=factor(selected_level,1:5)) %>% mutate(pct=round(n/sum(n)*100,1))
chi_u <- chisq.test(usage$n, p=rep(0.2,5))
cat(sprintf("χ²(%d)=%.2f, p=%.4f — %s\n", chi_u$parameter, chi_u$statistic, chi_u$p.value,
    ifelse(chi_u$p.value<.05,"Unbalanced ⚠","Balanced ✓")))
print(usage, row.names=FALSE)

usage_dim <- do.call(rbind, lapply(dims2, function(dim) {
  u <- t2 %>% filter(dimension==dim,!is.na(selected_level)) %>%
    count(selected_level=factor(selected_level,1:5),.drop=FALSE) %>%
    mutate(selected_level=as.integer(as.character(selected_level)))
  chi <- tryCatch(chisq.test(u$n, p=rep(0.2,5)), error=function(e) NULL)
  data.frame(dimension=dim,
             chi_sq=if(!is.null(chi)) round(chi$statistic,2) else NA,
             p_value=if(!is.null(chi)) round(chi$p.value,4) else NA,
             cv_usage=round(sd(u$n/sum(u$n))/(1/5),3))
}))
cat("\nPer-dimension usage χ²:\n")
print(usage_dim %>% arrange(desc(chi_sq)), row.names=FALSE)

# 2. Monotonicity
monoton <- t2 %>% filter(!is.na(true_level),!is.na(selected_level)) %>%
  group_by(dimension,true_level) %>%
  summarise(mean_sel=mean(selected_level), .groups="drop")
mono_summary <- monoton %>% group_by(dimension) %>% arrange(true_level) %>%
  summarise(is_monotonic=all(diff(mean_sel)>0), min_sep=round(min(diff(mean_sel)),3), .groups="drop") %>%
  mutate(status=case_when(is_monotonic&min_sep>=0.5~"✓ Good separation",
                          is_monotonic~"⚠ Weak separation",TRUE~"✗ Non-monotonic"))
cat("\nLevel separation & monotonicity:\n")
print(mono_summary %>% arrange(desc(is_monotonic),desc(min_sep)), row.names=FALSE)

jt_res <- do.call(rbind, lapply(dims2, function(dim) {
  sub <- t2 %>% filter(dimension==dim,!is.na(true_level),!is.na(selected_level))
  ct  <- suppressWarnings(tryCatch(cor.test(sub$true_level,sub$selected_level,method="spearman"),
                                   error=function(e) NULL))
  data.frame(dimension=dim, rho=if(!is.null(ct)) round(ct$estimate,3) else NA,
             p=if(!is.null(ct)) round(ct$p.value,4) else NA)
}))
jt_res$sig <- ifelse(!is.na(jt_res$p)&jt_res$p<.05,"*","")
cat("\nSpearman ρ (true_level ~ selected_level):\n")
print(jt_res %>% arrange(desc(rho)), row.names=FALSE)

# 3. Confidence by level
conf_by_level <- t2 %>% filter(!is.na(true_level),!is.na(confidence)) %>%
  group_by(true_level) %>%
  summarise(mean_conf=round(mean(confidence),2), n=n(), .groups="drop")
cat("\nConfidence by designed level:\n")
print(conf_by_level, row.names=FALSE)
ca_df <- t2 %>% filter(!is.na(confidence)) %>%
  mutate(correct_num=as.numeric(is_correct=="True"|is_correct==TRUE))
ct_ca <- suppressWarnings(cor.test(ca_df$confidence, ca_df$correct_num, method="spearman"))
cat(sprintf("Spearman ρ (confidence~accuracy)=%.3f, p=%.4f %s\n",
    ct_ca$estimate, ct_ca$p.value, ifelse(ct_ca$p.value<.05,"— significant ✓","— not significant")))

# TOTALS: usage test on all ratings (chi_u above); monotonicity of the mean selected level over all behaviors;
# mean confidence over all levels (Wave 2 ratings only: Wave 2.1 had no confidence question)
tot_usage <- data.frame(dimension=TOTAL_DIM, chi_sq=round(unname(chi_u$statistic),2), p_value=round(chi_u$p.value,4),
                        cv_usage=round(sd(usage$n/sum(usage$n))/(1/5),3))
tot_mono  <- t2 %>% filter(!is.na(true_level),!is.na(selected_level)) %>% group_by(true_level) %>%
  summarise(mean_sel=mean(selected_level), .groups="drop") %>% arrange(true_level) %>%
  summarise(is_monotonic=all(diff(mean_sel)>0), min_sep=round(min(diff(mean_sel)),3)) %>%
  mutate(dimension=TOTAL_DIM, status=case_when(is_monotonic&min_sep>=0.5~"✓ Good separation",
                                               is_monotonic~"⚠ Weak separation",TRUE~"✗ Non-monotonic"), .before=1)
tot_conf  <- t2 %>% filter(!is.na(true_level),!is.na(confidence)) %>%
  summarise(true_level=TOTAL_LVL, mean_conf=round(mean(confidence),2), n=n())
write_with_total(usage_dim,    tot_usage, "T2_level_usage_chisq.csv")
write_with_total(mono_summary, tot_mono,  "T2_monotonicity_summary.csv")
write_with_total(conf_by_level %>% mutate(true_level=as.character(true_level)), tot_conf, "T2_confidence_by_level.csv")
cat("Exported: T2_level_usage_chisq.csv, T2_monotonicity_summary.csv, T2_confidence_by_level.csv (+ TOTAL rows)\n")

cat("\n######## CELL 24\n")
# 3.6 Self-reference: nominal statistics (EXPLORATORY: not in the method file)

SR_CATS <- c("A", "B", "C", "D")
sr <- read.csv(SR_CSV, stringsAsFactors=FALSE, colClasses=c(participant_id="character", item_id="character"))
sr <- sr %>% mutate(true_category     = factor(true_category,     levels=SR_CATS),
                    selected_category = factor(selected_category, levels=SR_CATS),
                    correct           = as.character(true_category) == as.character(selected_category))
stopifnot(!anyNA(sr$true_category), !anyNA(sr$selected_category))
cat(sprintf("Self-reference: %d ratings | %d raters | %d items | %d contexts\n",
    nrow(sr), n_distinct(sr$participant_id), n_distinct(sr$item_id), n_distinct(sr$context)))
cat(sprintf("Accuracy: %.1f%% (chance = 25%%)\n\n", 100*mean(sr$correct)))

# Recall (by true category) and precision (by selected category)
sr_recall    <- sr %>% group_by(category=true_category) %>% summarise(n=n(), recall=mean(correct), .groups="drop")
sr_precision <- sr %>% group_by(category=selected_category, .drop=FALSE) %>%
  summarise(n_selected=n(), precision=ifelse(n()>0, mean(correct), NA_real_), .groups="drop")
sr_cat <- sr_recall %>% left_join(sr_precision, by="category") %>%
  mutate(f1 = ifelse(recall+precision>0, 2*recall*precision/(recall+precision), NA_real_))
print(sr_cat, row.names=FALSE, digits=3)

# Confusion matrix (% of each true category)
sr_cm  <- table(true=sr$true_category, selected=sr$selected_category)
sr_pct <- round(prop.table(sr_cm, margin=1)*100, 1)
cat("\nConfusion (% of true category):\n"); print(sr_pct)

# Accuracy by context
sr_ctx <- sr %>% group_by(context) %>% summarise(n=n(), accuracy=mean(correct), .groups="drop") %>% arrange(desc(accuracy))
cat("\nAccuracy by context:\n"); print(sr_ctx, row.names=FALSE, digits=3)

# Agreement on the common set: Fleiss' kappa and nominal Krippendorff's alpha
sr_wide <- sr %>% filter(set_type=="common") %>%
  select(item_id, participant_id, selected_category) %>%
  mutate(selected_category=as.character(selected_category)) %>%
  pivot_wider(names_from=participant_id, values_from=selected_category) %>% select(-item_id)
sr_wide  <- sr_wide[complete.cases(sr_wide),,drop=FALSE]
sr_fleiss <- kappam.fleiss(sr_wide)
sr_num    <- t(sapply(sr_wide, function(x) match(x, SR_CATS)))
sr_alpha  <- kripp.alpha(sr_num, method="nominal")
cat(sprintf("\nCommon set: %d items x %d raters | Fleiss' kappa = %.3f | nominal Krippendorff's alpha = %.3f\n",
    nrow(sr_wide), ncol(sr_wide), sr_fleiss$value, sr_alpha$value))

sr_summary <- data.frame(n_ratings=nrow(sr), n_raters=n_distinct(sr$participant_id), n_items=n_distinct(sr$item_id),
                         accuracy=mean(sr$correct), fleiss_kappa=sr_fleiss$value, kripp_alpha_nominal=sr_alpha$value,
                         n_common_items=nrow(sr_wide))
write.csv(sr_summary, file.path(OUT_DIR, "T2_selfref_summary.csv"),     row.names=FALSE)
sr_acc <- mean(sr$correct)   # TOTAL: micro-averaged recall = precision = F1 = accuracy
write_with_total(sr_cat %>% mutate(category=as.character(category)),
                 data.frame(category=TOTAL_CAT, n=nrow(sr), recall=sr_acc, n_selected=nrow(sr), precision=sr_acc, f1=sr_acc),
                 "T2_selfref_by_category.csv")
sr_tot <- colSums(sr_cm)
write_with_total(as.data.frame(sr_pct) %>% mutate(across(c(true, selected), as.character)),
                 data.frame(true=TOTAL_CAT, selected=names(sr_tot), Freq=round(as.numeric(sr_tot)/sum(sr_tot)*100, 1)),
                 "T2_selfref_confusion_pct.csv")
write_with_total(sr_ctx, data.frame(context=TOTAL_CTX, n=nrow(sr), accuracy=sr_acc), "T2_selfref_by_context.csv")
cat("Exported: T2_selfref_summary.csv (overall, one row), T2_selfref_by_category.csv, T2_selfref_confusion_pct.csv, T2_selfref_by_context.csv (+ TOTAL rows)\n")

cat("\n######## CELL 26\n")
# 4.1 Dimension Difficulty Index (§3.5.3) (EXPLORATORY: not in the technical method file)
# DI = (1 − T1 accuracy) × (1 − T2 Krippendorff's α)

diff_index <- merge(prf_df[,c("dimension","accuracy","precision","recall","f1")],
                    wkappa_df[,c("dimension","kappaw")], by="dimension", all=TRUE) %>%
  mutate(
    di = (1-accuracy)*(1-pmax(kappaw,0,na.rm=TRUE)),
    t1_status = case_when(is.na(f1)~"n/a (options unresolved)",f1>=0.80~"✓ Excellent",f1>=0.60~"✓ Good",f1>=0.40~"⚠ Review",TRUE~"✗ Revise"),
    t2_status = case_when(kappaw>=0.60~"✓ Good",kappaw>=0.40~"⚠ Moderate",TRUE~"✗ Revise"),
    overall   = case_when(di<0.10~"PASS",di<0.25~"MARGINAL",TRUE~"FAIL – major revision")
  ) %>%
  arrange(di)

cat("DI = (1−T1_acc) × (1−T2_α)  |  <0.10: Easy | 0.10–0.25: Moderate | >0.25: Difficult\n\n")
options(width=200)
print(diff_index[,c("dimension","accuracy","f1","kappaw","di","t1_status","t2_status","overall")],
      row.names=FALSE, digits=3)
tot_di <- tot_prf[, c("dimension","accuracy","precision","recall","f1")] %>%
  mutate(kappaw = tot_wk$kappaw,
         di = (1-accuracy)*(1-max(kappaw,0)),
         t1_status = tot_prf$status,
         t2_status = case_when(kappaw>=0.60~"✓ Good",kappaw>=0.40~"⚠ Moderate",TRUE~"✗ Revise"),
         overall   = case_when(di<0.10~"PASS",di<0.25~"MARGINAL",TRUE~"FAIL – major revision"))
write_with_total(diff_index, tot_di, "Dimension_Difficulty_Index.csv")
cat(sprintf("Exported Dimension_Difficulty_Index.csv (%d dimensions)\n", nrow(diff_index)))

cat("\n######## CELL 27\n")
# 4.2 Confidence calibration (EXPLORATORY)

if ("confidence" %in% names(t2) && any(!is.na(t2$confidence))) {
  conf_calib <- t2 %>%
    filter(!is.na(confidence),!is.na(true_level)) %>%
    mutate(correct=selected_level==true_level) %>%
    group_by(confidence) %>%
    summarise(n=n(), pct_correct=mean(correct,na.rm=TRUE), .groups="drop")
  print(conf_calib, row.names=FALSE, digits=2)
} else {
  cat("No confidence data found.\n")
}

cat("\n######## CELL 28\n")
# 4.3 Wave 2 Decision Matrix (§3.6) (EXPLORATORY: thresholds and gate not in the technical method file)

max_conf_per_dim <- conf_long %>%
  filter(intended!=identified) %>%
  group_by(intended) %>%
  summarise(max_conf_pct=max(pct), .groups="drop") %>%
  rename(dimension=intended)

decisions <- diff_index %>%
  left_join(max_conf_per_dim, by="dimension") %>%
  left_join(mono_summary[,c("dimension","is_monotonic","min_sep")], by="dimension") %>%
  mutate(
    t1_pass = accuracy>=0.60 & F1_OK(f1) & (is.na(max_conf_pct)|max_conf_pct<=30),
    t2_pass = !is.na(kappaw) & kappaw>=0.60 & (is.na(is_monotonic)|is_monotonic),
    t1_decision = case_when(t1_pass~"VALIDATED",accuracy>=0.60&F1_OK(f1)~"ACCEPTABLE",TRUE~"PROBLEMATIC"),
    t2_decision = case_when(t2_pass~"VALIDATED",!is.na(kappaw)&kappaw>=0.40~"MARGINAL",TRUE~"PROBLEMATIC"),
    t1_reason = case_when(
      t1_pass & is.na(f1) ~
        sprintf("accuracy=%.0f%% — accuracy threshold met (F1 / confusion not available: options unresolved)", accuracy*100),
      t1_pass ~
        sprintf("accuracy=%.0f%%, F1=%.2f, max_confusion=%.0f%% — all thresholds met",
                accuracy*100, f1, ifelse(is.na(max_conf_pct), 0, max_conf_pct)),
      !is.na(max_conf_pct) & max_conf_pct>30 & accuracy>=0.60 & F1_OK(f1) ~
        sprintf("accuracy=%.0f%%, F1=%.2f — OK, but %.0f%% of selections confused with another dimension",
                accuracy*100, f1, max_conf_pct),
      accuracy<0.60 & !is.na(f1) & f1<0.60 ~
        sprintf("low accuracy (%.0f%%) and low F1 (%.2f) — raters often missed or misidentified this dimension",
                accuracy*100, f1),
      accuracy<0.60 ~
        sprintf("low accuracy (%.0f%%) — raters often assigned items to the wrong dimension",
                accuracy*100),
      TRUE ~
        sprintf("low F1 (%.2f) — imbalance between precision (%.2f) and recall (%.2f)",
                f1, precision, recall)
    ),
    t2_reason = case_when(
      is.na(kappaw) ~
        "no Task 2 data available",
      t2_pass ~
        sprintf("\u03b1=%.2f (\u226560%%) and levels are monotonic — all thresholds met", kappaw),
      !is_monotonic & kappaw<0.40 ~
        sprintf("\u03b1=%.2f (below 0.40 threshold) AND level ordering is non-monotonic — both issues", kappaw),
      !is_monotonic ~
        sprintf("\u03b1=%.2f (agreement OK) but level ordering is non-monotonic — raters don't follow expected 1\u21925 progression", kappaw),
      kappaw<0.40 ~
        sprintf("\u03b1=%.2f — raters disagree too much on which level to assign (threshold: 0.40)", kappaw),
      TRUE ~
        sprintf("\u03b1=%.2f (0.40\u20130.60, marginal) — agreement exists but not strong enough to fully validate", kappaw)
    ),
    round2 = case_when(
      t1_decision=="VALIDATED"   & t2_decision=="VALIDATED"   ~ "✓ PROCEED",
      t1_decision=="PROBLEMATIC" | t2_decision=="PROBLEMATIC" ~ "✗ REVISE FIRST",
      TRUE                                                     ~ "⚠ PROCEED WITH CAUTION")
  ) %>%
  arrange(round2, di)

options(width=300)
print(decisions[,c("dimension","t1_decision","t1_reason","t2_decision","t2_reason","round2")], row.names=FALSE)

n_proc <- sum(decisions$round2=="✓ PROCEED")
n_caut <- sum(decisions$round2=="⚠ PROCEED WITH CAUTION")
n_rev  <- sum(decisions$round2=="✗ REVISE FIRST")
cat(sprintf("\nWave 2 Gate (threshold: ≥%d/%d):\n", GATE_MIN, N_DIMS))
cat(sprintf("  ✓ PROCEED:              %d/%d\n", n_proc, N_DIMS))
cat(sprintf("  ⚠ PROCEED WITH CAUTION: %d/%d\n", n_caut, N_DIMS))
cat(sprintf("  ✗ REVISE FIRST:         %d/%d\n", n_rev, N_DIMS))
cat(sprintf("  Gate: %s\n",
    ifelse((n_proc+n_caut)>=GATE_MIN,"PASSED — proceed to Round 2","NOT MET — further revision needed")))
# TOTAL row: overall figures (as in the Difficulty Index total); per-behavior decisions and reasons left empty;
# round2 = gate result
gate_txt <- sprintf("GATE %s: %d/%d proceed or caution (threshold %d)",
                    ifelse((n_proc+n_caut)>=GATE_MIN, "PASSED", "NOT MET"), n_proc+n_caut, N_DIMS, GATE_MIN)
write_with_total(decisions,
                 tot_di %>% mutate(max_conf_pct=NA_real_, is_monotonic=tot_mono$is_monotonic, min_sep=tot_mono$min_sep,
                                   round2=gate_txt),
                 "Wave2_Decision_Matrix.csv")
cat("Exported: Wave2_Decision_Matrix.csv (+ TOTAL row with the gate result)\n")

cat("\n######## CELL 31\n")
# 4.4 Combined per-dimension summary table

# Column legend (printed before table):
# Task 1 = annotators identify which DIMENSION a behaviour belongs to (1 of 18)
# Task 2 = annotators rate the INTENSITY LEVEL of a behaviour (scale 1-5)
cat("Column guide:\n")
cat("--- Task 1 (Dimension Identification) ---\n")
cat("  T1_rater_agreement        : free-marginal kappa (chance 1/8) — how much raters agree on the dimension\n")
cat("  T1_rater_agreement_label  : verbal label for kappa (Slight / Fair / Moderate / Substantial / Almost perfect)\n")
cat("  T1_pairwise_agreement     : fraction of rater pairs who chose the same dimension (0-1)\n")
cat("  T1_pct_rated_correct      : % of individual ratings that matched the intended dimension\n")
cat("  T1_pct_full_consensus     : % of items where ALL raters chose the same dimension\n")
cat("  T1_accuracy               : % of items correctly identified\n")
cat("  T1_precision              : of all times raters selected this dimension, how often it was correct\n")
cat("  T1_recall                 : of all items belonging to this dimension, how often raters identified it\n")
cat("  T1_F1_score               : harmonic mean of precision and recall\n")
cat("  T1_F1_quality             : verbal label for F1 (Excellent / Good / Review / Revise)\n")
cat("--- Task 2 (Level Identification) ---\n")
cat("  T2_rater_agreement        : Krippendorff alpha (ordinal) — how consistently raters assign levels\n")
cat("  T2_rater_agreement_label  : verbal label for alpha (Slight / Fair / Moderate / Substantial / Almost perfect)\n")
cat("  T2_n_raters               : number of raters who rated Task 2 items for this dimension\n")
cat("  T2_pct_exact_level        : % of ratings where the rater chose the exact correct level\n")
cat("  T2_pct_within_1_level     : % of ratings within ±1 of the correct level\n")
cat("  T2_mean_level_error       : average number of levels away from the correct answer\n")
cat("  T2_sd_rating              : standard deviation of selected levels (spread of rater choices)\n")
cat("  T2_agreement_quality      : verbal label for level agreement (Clear / Good / Review / Revise)\n")
cat("  T2_level_usage_chi2       : chi-square — are all 5 levels used equally often?\n")
cat("  T2_level_usage_p          : p-value for the level usage chi-square test\n")
cat("  T2_is_monotonic           : TRUE if mean selected level increases with each true level\n")
cat("  T2_level_separation       : minimum step between adjacent mean selected levels (higher = clearer)\n")
cat("  T2_monotonicity           : verdict on level ordering (Good separation / Weak separation / Non-monotonic)\n")
cat("--- Combined ---\n")
cat("  Difficulty_Index          : (1-T1_accuracy) x (1-T2_alpha); higher = harder to validate\n")
cat("  T1_quality / T2_quality   : overall performance label per task\n")
cat("  T1_decision / T2_decision : VALIDATED / ACCEPTABLE / MARGINAL / PROBLEMATIC per task\n")
cat("  T1_reason / T2_reason     : plain language explanation of why each decision was reached\n")
cat("  Round2_decision           : whether this dimension is ready for Round 2\n\n")

combined <- kappa_by_dim %>%
  select(dimension,
         T1_rater_agreement        = kappa_uniform,
         T1_rater_agreement_label  = rater_agreement,
         T1_pairwise_agreement     = P_o,
         T1_pct_rated_correct      = pct_correct,
         T1_pct_full_consensus     = pct_unanimous) %>%
  left_join(
    prf_df %>% select(dimension,
                      T1_accuracy   = accuracy,
                      T1_precision  = precision,
                      T1_recall     = recall,
                      T1_F1_score   = f1,
                      T1_F1_quality = status),
    by = "dimension") %>%
  left_join(
    wkappa_df %>% select(dimension,
                         T2_rater_agreement       = kappaw,
                         T2_rater_agreement_label = rater_agreement,
                         T2_n_raters              = n_raters),
    by = "dimension") %>%
  left_join(
    agree_by_dim %>% select(dimension,
                            T2_pct_exact_level       = perfect,
                            T2_pct_within_1_level    = within1,
                            T2_mean_level_error      = mad,
                            T2_sd_rating             = sd_rating,
                            T2_agreement_quality     = status),
    by = "dimension") %>%
  left_join(
    usage_dim %>% select(dimension,
                         T2_level_usage_chi2 = chi_sq,
                         T2_level_usage_p    = p_value),
    by = "dimension") %>%
  left_join(
    mono_summary %>% select(dimension,
                            T2_is_monotonic     = is_monotonic,
                            T2_level_separation = min_sep,
                            T2_monotonicity     = status),
    by = "dimension") %>%
  left_join(
    diff_index %>% select(dimension,
                          Difficulty_Index = di,
                          T1_quality       = t1_status,
                          T2_quality       = t2_status),
    by = "dimension") %>%
  left_join(
    decisions %>% select(dimension,
                          T1_decision    = t1_decision,
                          T1_reason      = t1_reason,
                          T2_decision    = t2_decision,
                          T2_reason      = t2_reason,
                          Round2_decision = round2),
    by = "dimension") %>%
  mutate(across(where(is.numeric), \(x) round(x, 3))) %>%
  arrange(desc(T1_F1_score))

options(width = 220)
print(combined, row.names = FALSE)
tot_combined <- data.frame(
  dimension=TOTAL_DIM,
  T1_rater_agreement=tot_kappa$kappa_uniform, T1_rater_agreement_label=tot_kappa$rater_agreement,
  T1_pairwise_agreement=tot_kappa$P_o, T1_pct_rated_correct=tot_kappa$pct_correct, T1_pct_full_consensus=tot_kappa$pct_unanimous,
  T1_accuracy=tot_prf$accuracy, T1_precision=tot_prf$precision, T1_recall=tot_prf$recall, T1_F1_score=tot_prf$f1,
  T1_F1_quality=tot_prf$status,
  T2_rater_agreement=tot_wk$kappaw, T2_rater_agreement_label=tot_wk$rater_agreement, T2_n_raters=tot_wk$n_raters,
  T2_pct_exact_level=tot_agree$perfect, T2_pct_within_1_level=tot_agree$within1, T2_mean_level_error=tot_agree$mad,
  T2_sd_rating=tot_agree$sd_rating, T2_agreement_quality=tot_agree$status,
  T2_level_usage_chi2=tot_usage$chi_sq, T2_level_usage_p=tot_usage$p_value,
  T2_is_monotonic=tot_mono$is_monotonic, T2_level_separation=tot_mono$min_sep, T2_monotonicity=tot_mono$status,
  Difficulty_Index=tot_di$di, T1_quality=tot_di$t1_status, T2_quality=tot_di$t2_status,
  Round2_decision=gate_txt) %>%
  mutate(across(where(is.numeric), \(x) round(x, 3)))
write_with_total(combined, tot_combined, "Combined_Dimension_Summary.csv")
cat("Exported: Combined_Dimension_Summary.csv (+ TOTAL row)\n")


cat("\n######## CELL 33\n")
# 5.1 T1 summary — inter-rater agreement & dimension bands
cat("\n== Task 1: Dimension Identification ==\n")
cat(sprintf("Free-marginal κ (chance = 1/%d) = %.3f  |  Fleiss' κ = %.3f\n",
    K_CHOICES, res$kappa_uniform, res$kappa_empirical))
cat(sprintf("Raters: %d  |  Common-set items: %d\n\n", res$n_raters, res$n_items))

t1_bands <- kappa_by_dim %>%
  mutate(band = case_when(
    is.nan(kappa_uniform) & pct_unanimous == 100 ~ "Perfect / unanimous",
    kappa_uniform >= 0.60                     ~ "Substantial (\u03ba >=.60)",
    kappa_uniform >= 0.40                     ~ "Moderate   (.40-.60)",
    TRUE                                      ~ "Poor       (<.40)"
  )) %>%
  group_by(band) %>%
  summarise(n = n(), dimensions = paste(sort(dimension), collapse = ", "), .groups = "drop") %>%
  arrange(desc(n))
print(t1_bands, row.names = FALSE)
cat(sprintf("\nT1 mean accuracy (all items): %.0f%%\n",
    mean(prf_df$accuracy, na.rm = TRUE) * 100))

cat("\n######## CELL 34\n")
# 5.2 T2 summary — Krippendorff's \u03b1 & level functioning
cat("\n== Task 2: Level Identification ==\n")
cat(sprintf("Pooled Krippendorff's \u03b1 = %.3f  (items = %d, raters = %d across the Wave 2 and Wave 2.1 panels)\n",
    pooled_ka$value, nrow(all_wide), ncol(all_wide)))
print(ka_by_survey, row.names=FALSE); cat("\n")

t2_bands <- wkappa_df %>%
  mutate(band = case_when(
    kappaw >= 0.60 ~ "Substantial (\u03b1 >=.60)",
    kappaw >= 0.40 ~ "Moderate   (.40-.60)",
    TRUE           ~ "Poor       (<.40)"
  )) %>%
  group_by(band) %>%
  summarise(n = n(), dimensions = paste(sort(dimension), collapse = ", "), .groups = "drop") %>%
  arrange(desc(n))
print(t2_bands, row.names = FALSE)

non_mono <- mono_summary %>% filter(!is_monotonic) %>% pull(dimension)
if (length(non_mono) > 0) {
  cat(sprintf("\nNon-monotonic level ordering (%d dim): %s\n",
      length(non_mono), paste(non_mono, collapse = ", ")))
  cat("\nMean selected level by true level (non-monotonic dims):\n")
  mono_detail <- t2 %>%
    filter(dimension %in% non_mono, !is.na(true_level)) %>%
    group_by(dimension, true_level) %>%
    summarise(mean_sel = round(mean(selected_level, na.rm=TRUE), 2),
              n = n(), .groups = "drop") %>%
    pivot_wider(names_from = true_level, values_from = c(mean_sel, n),
                names_glue = "L{true_level}_{.value}")
  print(mono_detail, row.names = FALSE)
  cat("(Monotonic = mean_sel should increase from L1 to L5)\n")
} else {
  cat("\nAll dimensions show monotonic level ordering.\n")
}

cat("\n######## CELL 35\n")
# 5.3 Combined — Difficulty Index & Round 1 gate
cat("\n== Dimension Difficulty Index ==\n")
di_bands <- diff_index %>%
  group_by(overall) %>%
  summarise(n = n(), dimensions = paste(sort(dimension), collapse = ", "), .groups = "drop")
print(di_bands, row.names = FALSE)

cat(sprintf("\n== Wave 2 Gate (threshold: >=%d/%d) ==\n", GATE_MIN, N_DIMS))
cat(sprintf("  PROCEED:              %d/%d\n", n_proc, N_DIMS))
cat(sprintf("  PROCEED WITH CAUTION: %d/%d\n", n_caut, N_DIMS))
cat(sprintf("  REVISE FIRST:         %d/%d\n", n_rev, N_DIMS))
cat(sprintf("  Decision: %s\n\n",
    ifelse((n_proc + n_caut) >= GATE_MIN,
           "PASSED - proceed to Round 2",
           "NOT MET - further revision needed")))

cat("== Action items ==\n")

# Use decision matrix results directly for consistency with cell 4.3
t1_prob  <- decisions %>% filter(t1_decision == "PROBLEMATIC") %>% pull(dimension)
t1_acc   <- decisions %>% filter(t1_decision == "ACCEPTABLE")  %>% pull(dimension)
revise   <- decisions %>% filter(grepl("REVISE FIRST",     round2)) %>% pull(dimension)
caution  <- decisions %>% filter(grepl("PROCEED WITH CAUTION", round2)) %>% pull(dimension)
n_t1_raters <- res$n_raters

if (length(t1_prob) > 0) {
  cat(sprintf("  1a. T1: %d PROBLEMATIC dimension(s) (accuracy or F1 < 60%%) -> revise definitions\n",
      length(t1_prob)))
  cat(sprintf("      %s\n", paste(t1_prob, collapse = ", ")))
}
if (length(t1_acc) > 0) {
  cat(sprintf("  1b. T1: %d ACCEPTABLE dimension(s) (accuracy >= 60%% but not fully validated) -> monitor\n",
      length(t1_acc)))
  cat(sprintf("      %s\n", paste(t1_acc, collapse = ", ")))
}
if (length(revise) > 0) {
  cat(sprintf("  1c. Overall REVISE FIRST (%d dim): %s\n", length(revise), paste(revise, collapse=", ")))
}
if (length(caution) > 0) {
  cat(sprintf("  1d. Overall PROCEED WITH CAUTION (%d dim): %s\n", length(caution), paste(caution, collapse=", ")))
}

# T2
poor_t2 <- wkappa_df %>% filter(kappaw < 0.40) %>% pull(dimension)
if (length(poor_t2) > 0) {
  cat(sprintf("  2. T2: %d dimensions α < .40 -> revise level descriptions\n", length(poor_t2)))
  cat(sprintf("     %s\n", paste(poor_t2, collapse = ", ")))
} else {
  cat(sprintf("  2. T2: All %d dimensions meet α >= .40 threshold.\n", nrow(wkappa_df)))
}

if (length(non_mono) > 0)
  cat(sprintf("  3. T2: %d non-monotonic dimension(s) -> review level ordering: %s\n",
      length(non_mono), paste(non_mono, collapse = ", ")))

cat(sprintf("  4. Rater N: T1 has %d raters (target >=5-8); T2 has %d raters in total (%s; target >=8-10).\n",
    n_t1_raters, ncol(all_wide),
    paste(sprintf("%s: %d", ka_by_survey$survey, ka_by_survey$n_raters), collapse=", ")))
cat("  5. Round 2: re-run this notebook unchanged once new data arrives.\n")

cat("\n######## CELL 38\n")
sessionInfo()
