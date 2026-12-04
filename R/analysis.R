# =============================================================================
# Project 3: Customer Segmentation, Retention Modeling & Marketing Allocation
# Data: dunnhumby "The Complete Journey" (completejourney R package)
#
# Run from the project root:   Rscript R/analysis.R
# The Quarto report (report.qmd) sources this file, so you normally just render.
# =============================================================================

suppressPackageStartupMessages({
  library(completejourney)
  library(tidyverse)
  library(cluster)     # silhouette()
  library(factoextra)  # PCA helpers
  library(car)         # vif()
  library(pROC)        # ROC / AUC
  # mclust::adjustedRandIndex() used below (not attached: it masks purrr::map)
  library(scales)
})

set.seed(167)
dir.create("data", showWarnings = FALSE)
dir.create("outputs", showWarnings = FALSE)
theme_set(theme_minimal(base_size = 12) +
            theme(plot.title = element_text(face = "bold"),
                  panel.grid.minor = element_blank()))

# ---- Settings you might change ------------------------------------------------
CUTOFF      <- as.Date("2017-10-01")   # feature period: Jan 1 - Sep 30
HOLDOUT_END <- as.Date("2017-12-31")   # holdout period: Oct 1 - Dec 31
BUDGET      <- 1e6
K           <- 4      # number of clusters -- justify with k_diag (Section 4)
MANUAL_LABELS <- NULL # e.g. c("1" = "Core Loyal", "2" = "Deal-Driven Growth", ...)

# Business assumptions for the budget model. These are ASSUMPTIONS, not data.
# The Monte Carlo section varies them to show how robust the allocation is.
ASSUMP <- list(
  margin      = 0.25, # gross margin on incremental revenue
  save_rate   = 0.30, # max share of would-be churners a campaign can retain
  base_growth = 0.06, # max % spend lift for an average-responsiveness customer
  half_sat    = 150   # $ per customer at which ~63% of max lift is reached
)
FLOOR_PCT <- 0.05     # every segment gets at least 5% (no segment gets $0)

# =============================================================================
# 1. LOAD DATA
# =============================================================================
# transactions_sample is only ~75k random rows, so "retained" would be mostly
# sampling noise. Download the full data once and cache it locally.
tx_path <- "data/transactions.rds"
if (file.exists(tx_path)) {
  trans_raw <- readRDS(tx_path)
} else {
  trans_raw <- get_transactions()
  saveRDS(trans_raw, tx_path)
}

products              <- completejourney::products
demographics          <- completejourney::demographics
campaigns             <- completejourney::campaigns
campaign_descriptions <- completejourney::campaign_descriptions
coupon_redemptions    <- completejourney::coupon_redemptions

trans <- trans_raw %>%
  filter(quantity > 0, sales_value > 0) %>%           # drop returns / zero rows
  mutate(date = as.Date(transaction_timestamp),
         disc = abs(retail_disc) + abs(coupon_disc) + abs(coupon_match_disc)) %>%
  left_join(products %>% select(product_id, department, brand, product_category),
            by = "product_id")

feat_tx <- trans %>% filter(date <  CUTOFF)
hold_tx <- trans %>% filter(date >= CUTOFF, date <= HOLDOUT_END)

# =============================================================================
# 2. CUSTOMER-LEVEL FEATURES (one row per household, feature period only)
# =============================================================================
fresh_depts <- c("PRODUCE", "MEAT", "MEAT-PCKGD", "SEAFOOD", "SEAFOOD-PCKGD", "DELI")

cust <- feat_tx %>%
  group_by(household_id) %>%
  summarise(
    recency             = as.numeric(CUTOFF - max(date)),
    frequency           = n_distinct(basket_id),
    monetary            = sum(sales_value),
    avg_basket          = monetary / frequency,
    product_diversity   = n_distinct(product_id),
    category_count      = n_distinct(product_category, na.rm = TRUE),
    dept_count          = n_distinct(department, na.rm = TRUE),
    active_weeks        = n_distinct(week),
    n_stores            = n_distinct(store_id),
    private_share       = sum(sales_value[brand %in% "Private"]) / monetary,
    discount_rate       = sum(disc) / (monetary + sum(disc)),
    coupon_basket_share = n_distinct(basket_id[coupon_disc != 0]) / frequency,
    fresh_share         = sum(sales_value[department %in% fresh_depts]) / monetary,
    q3_share            = sum(sales_value[date >= as.Date("2017-07-01")]) / monetary,
    .groups = "drop"
  )

# Marketing responsiveness: coupon redemptions from campaigns before the cutoff.
# This is the closest thing in the data to "does marketing move this customer?"
camps_before <- campaigns %>%
  left_join(campaign_descriptions, by = "campaign_id") %>%
  filter(start_date < CUTOFF)
received <- camps_before %>% count(household_id, name = "campaigns_received")
redeemed <- coupon_redemptions %>%
  filter(redemption_date < CUTOFF) %>%
  count(household_id, name = "coupons_redeemed")

holdout <- hold_tx %>%
  group_by(household_id) %>%
  summarise(holdout_spend = sum(sales_value), .groups = "drop")

cust <- cust %>%
  left_join(received, by = "household_id") %>%
  left_join(redeemed, by = "household_id") %>%
  left_join(holdout,  by = "household_id") %>%
  mutate(
    campaigns_received = replace_na(campaigns_received, 0),
    coupons_redeemed   = replace_na(coupons_redeemed, 0),
    redeemer           = as.integer(coupons_redeemed > 0),
    holdout_spend      = replace_na(holdout_spend, 0),
    retained           = as.integer(holdout_spend > 0),  # OUTCOME
    annual_value       = monetary * 12 / 9,               # annualized spend
    log_recency           = log1p(recency),
    log_frequency         = log(frequency),
    log_monetary          = log(monetary),
    log_avg_basket        = log(avg_basket),
    log_product_diversity = log(product_diversity)
  ) %>%
  left_join(demographics, by = "household_id")   # descriptive only (~1/3 have it)

data_summary <- tibble(
  households          = nrow(cust),
  transactions_feat   = nrow(feat_tx),
  transactions_hold   = nrow(hold_tx),
  retention_rate      = mean(cust$retained),
  pct_with_demo       = mean(!is.na(cust$income)),
  pct_redeemers       = mean(cust$redeemer),
  total_feat_revenue  = sum(cust$monetary),
  budget_vs_annual_rev = BUDGET / sum(cust$annual_value)
)

# Readable names for plots
var_labels <- c(
  log_recency = "Recency (log days)", log_frequency = "Trips (log)",
  log_monetary = "Spend (log $)", log_avg_basket = "Avg basket (log $)",
  log_product_diversity = "Distinct products (log)", dept_count = "Departments shopped",
  active_weeks = "Active weeks", private_share = "Private-label share",
  discount_rate = "Discount rate", coupon_basket_share = "Coupon-basket share",
  fresh_share = "Fresh share", q3_share = "Share of spend in Q3"
)

# =============================================================================
# 3. PCA
# =============================================================================
pca_vars <- names(var_labels)
pca <- prcomp(cust[pca_vars], center = TRUE, scale. = TRUE)

# Sign of a PC is arbitrary: orient PC1 so "higher = more spend"
if (pca$rotation["log_monetary", 1] < 0) {
  pca$rotation[, 1] <- -pca$rotation[, 1]
  pca$x[, 1]        <- -pca$x[, 1]
}

pca_var <- tibble(
  PC = factor(paste0("PC", seq_along(pca$sdev)), levels = paste0("PC", seq_along(pca$sdev))),
  variance = pca$sdev^2 / sum(pca$sdev^2),
  cumulative = cumsum(variance),
  eigenvalue = pca$sdev^2
)
n_pc <- max(3, min(5, which(pca_var$cumulative >= 0.75)[1]))

p_scree <- ggplot(pca_var, aes(PC, variance)) +
  geom_col(fill = "#4C78A8") +
  geom_line(aes(y = cumulative, group = 1), colour = "#E45756") +
  geom_point(aes(y = cumulative), colour = "#E45756") +
  geom_hline(yintercept = 0.75, linetype = "dashed", colour = "grey50") +
  geom_vline(xintercept = n_pc + 0.5, linetype = "dotted") +
  scale_y_continuous(labels = percent) +
  labs(title = "How much customer behavior each component explains",
       subtitle = sprintf("Bars = individual PC, red line = cumulative. Keeping %d PCs (%.0f%% of variance)",
                          n_pc, 100 * pca_var$cumulative[n_pc]),
       x = NULL, y = "Share of variance")

loadings <- as_tibble(pca$rotation[, 1:n_pc], rownames = "variable") %>%
  pivot_longer(-variable, names_to = "PC", values_to = "loading") %>%
  mutate(label = var_labels[variable])

p_loadings <- ggplot(loadings, aes(PC, fct_reorder(label, loading * (PC == "PC1"), .fun = sum),
                                   fill = loading)) +
  geom_tile(colour = "white") +
  geom_text(aes(label = sprintf("%.2f", loading)), size = 3.3) +
  scale_fill_gradient2(low = "#B2182B", mid = "white", high = "#2166AC", limits = c(-1, 1)) +
  labs(title = "PCA loadings: what each component is made of",
       subtitle = "Blue = moves with the component, red = moves against it", x = NULL, y = NULL)

# Top loadings per PC (used to write interpretations)
top_loadings <- loadings %>%
  group_by(PC) %>% slice_max(abs(loading), n = 4) %>%
  summarise(top = paste0(label, " (", sprintf("%+.2f", loading), ")", collapse = "; "),
            .groups = "drop")

cust <- bind_cols(cust, as_tibble(pca$x[, 1:n_pc]))
pc_scores <- pca$x[, 1:n_pc]

# =============================================================================
# 4. K-MEANS: choose k with several diagnostics
# =============================================================================
nearest_center <- function(X, C) {
  d <- sapply(seq_len(nrow(C)), function(j) rowSums(sweep(X, 2, C[j, ])^2))
  max.col(-d, ties.method = "first")
}
pc_dist <- dist(pc_scores)

k_diag <- map_dfr(2:6, function(k) {
  set.seed(167)
  fit <- kmeans(pc_scores, centers = k, nstart = 50, iter.max = 100)
  sil <- mean(silhouette(fit$cluster, pc_dist)[, "sil_width"])
  # Stability: refit on 20 random 80% subsamples, compare to full fit (ARI; 1 = identical)
  ari <- map_dbl(1:20, function(b) {
    idx <- sample(nrow(pc_scores), floor(0.8 * nrow(pc_scores)))
    fb  <- kmeans(pc_scores[idx, ], centers = k, nstart = 10, iter.max = 100)
    mclust::adjustedRandIndex(fit$cluster, nearest_center(pc_scores, fb$centers))
  })
  tibble(k = k, total_wss = fit$tot.withinss, avg_silhouette = sil,
         stability_ari = mean(ari), smallest_cluster_pct = min(table(fit$cluster)) / nrow(pc_scores))
})

p_kdiag <- k_diag %>%
  select(k, `Within-cluster SS (elbow)` = total_wss, `Avg silhouette` = avg_silhouette,
         `Stability (ARI)` = stability_ari, `Smallest cluster share` = smallest_cluster_pct) %>%
  pivot_longer(-k) %>%
  ggplot(aes(k, value)) +
  geom_line(colour = "#4C78A8") + geom_point(size = 2.5, colour = "#4C78A8") +
  geom_vline(xintercept = K, linetype = "dashed", colour = "#E45756") +
  facet_wrap(~name, scales = "free_y") +
  labs(title = "Choosing k: four diagnostics side by side",
       subtitle = sprintf("Dashed line = chosen k = %d", K), x = "k", y = NULL)

set.seed(167)
km <- kmeans(pc_scores, centers = K, nstart = 100, iter.max = 100)

# Renumber clusters so cluster 1 = highest median spend (stable across reruns)
cl_order <- tibble(cl = km$cluster, m = cust$monetary) %>%
  group_by(cl) %>% summarise(m = median(m)) %>% arrange(desc(m)) %>% pull(cl)
cust$cluster <- match(km$cluster, cl_order)

# =============================================================================
# 5. CLUSTER PROFILES -> BUSINESS SEGMENTS
# =============================================================================
profile <- cust %>%
  group_by(cluster) %>%
  summarise(
    customers = n(), pct = n() / nrow(cust),
    recency = median(recency), frequency = median(frequency),
    monetary = median(monetary), avg_basket = median(avg_basket),
    product_diversity = median(product_diversity), dept_count = median(dept_count),
    discount_rate = median(discount_rate), coupon_basket_share = median(coupon_basket_share),
    private_share = median(private_share), fresh_share = median(fresh_share),
    q3_share = median(q3_share), redeemer_rate = mean(redeemer),
    return_rate = mean(retained),
    across(starts_with("PC"), mean),
    .groups = "drop"
  )

# Suggested labels from the profile (rule-based). CHECK these against the
# profile table and override with MANUAL_LABELS if your clusters differ.
suggest_labels <- function(p) {
  lab <- rep(NA_character_, nrow(p))
  pick <- function(score, name) {
    open <- which(is.na(lab))
    if (length(open) > 0) lab[open[which.max(score[open])]] <<- name
  }
  pick(p$monetary, "Core Loyal")
  pick(rank(p$recency) + rank(-p$q3_share) + rank(-p$return_rate), "At-Risk / Fading")
  pick(rank(p$discount_rate) + rank(p$coupon_basket_share) + rank(p$redeemer_rate), "Deal-Driven Growth")
  open <- which(is.na(lab))
  lab[open] <- if (length(open) == 1) "Light / Top-Up" else paste("Light / Top-Up", seq_along(open))
  lab
}
seg_labels <- if (is.null(MANUAL_LABELS)) suggest_labels(profile) else unname(MANUAL_LABELS[as.character(profile$cluster)])
profile$segment <- seg_labels
cust$segment <- factor(seg_labels[cust$cluster], levels = seg_labels)

seg_colors <- setNames(c("#4C78A8", "#F58518", "#E45756", "#54A24B", "#B279A2", "#9D755D")[seq_len(K)], seg_labels)

# Playbook: strategy per segment type (edit wording to match YOUR evidence)
playbook <- tribble(
  ~segment,             ~goal,              ~action,                                                                 ~kpi,                                      ~why,
  "Core Loyal",         "Protect",          "Loyalty recognition, personalized offers, early access; avoid blanket discounts", "Spend/household vs. holdout group",      "Highest value at stake, but already very likely to return: fund recognition, not discounts that subsidize purchases they would make anyway",
  "Deal-Driven Growth", "Grow",             "Targeted coupons in adjacent categories; cross-sell fresh and private label",      "Incremental spend/household; coupon ROI", "Mid value with proven coupon responsiveness and room to grow basket size: the highest marginal return per dollar",
  "At-Risk / Fading",   "Win back",         "Triggered win-back offer after inactivity; A/B test two offer levels",            "Reactivation rate vs. holdout",           "Lowest predicted return and the most churn to prevent; funded as a measured test because win-back response is uncertain",
  "Light / Top-Up",     "Low-cost nurture", "Automated email/app reminders and digital coupons",                                "Trips per month; basket size",            "Lower value per household; cheap automated contact keeps them engaged without expensive outreach"
)
playbook_for <- function(seg) {
  base <- sub(" [0-9]+$", "", seg)
  row <- playbook[match(base, playbook$segment), ]
  row$segment <- seg
  row
}
seg_playbook <- map_dfr(seg_labels, playbook_for)

# Demographic profile by segment (descriptive only: ~1/3 of households have demographics)
mode_of <- function(x) { x <- x[!is.na(x)]; if (!length(x)) NA_character_ else names(sort(table(as.character(x)), decreasing = TRUE))[1] }
size_num <- function(x) suppressWarnings(as.numeric(sub("\\+", "", as.character(x))))
demo_cols <- intersect(c("age", "income", "household_size", "kids_count", "home_ownership", "marital_status"), names(cust))
demo_profile <- cust %>%
  group_by(segment) %>%
  summarise(
    with_demographics = sum(!is.na(income)),
    pct_with_demographics = mean(!is.na(income)),
    median_household_size = if ("household_size" %in% demo_cols) median(size_num(household_size), na.rm = TRUE) else NA_real_,
    pct_with_kids = if ("kids_count" %in% demo_cols) mean(size_num(kids_count) > 0, na.rm = TRUE) else NA_real_,
    most_common_age = if ("age" %in% demo_cols) mode_of(age) else NA_character_,
    most_common_income = mode_of(income),
    .groups = "drop"
  )
# Does family size relate to spend? (households with demographics only)
size_spend <- cust %>%
  filter(!is.na(household_size)) %>%
  group_by(household_size) %>%
  summarise(households = n(), median_annual_spend = median(annual_value),
            return_rate = mean(retained), .groups = "drop")

# Heatmap: how each segment differs from the average customer (z-scores)
heat_vars <- c(recency = "Days since last trip", frequency = "Trips", monetary = "Spend",
               avg_basket = "Avg basket", product_diversity = "Product breadth",
               discount_rate = "Discount rate", coupon_basket_share = "Coupon use",
               private_share = "Private label", fresh_share = "Fresh share",
               q3_share = "Q3 share (trend)", redeemer = "Campaign redeemer", retained = "Returned")
seg_heat <- cust %>%
  mutate(across(all_of(names(heat_vars)), ~ (.x - mean(.x)) / sd(.x))) %>%
  group_by(segment) %>%
  summarise(across(all_of(names(heat_vars)), mean), .groups = "drop") %>%
  pivot_longer(-segment) %>%
  mutate(name = factor(heat_vars[name], levels = rev(heat_vars)))

p_seg_heat <- ggplot(seg_heat, aes(segment, name, fill = value)) +
  geom_tile(colour = "white") +
  geom_text(aes(label = sprintf("%+.1f", value)), size = 3.3) +
  scale_fill_gradient2(low = "#B2182B", mid = "white", high = "#2166AC",
                       limits = c(-1.5, 1.5), oob = squish, name = "SDs from\naverage") +
  labs(title = "Segment fingerprints", subtitle = "Mean z-score of each behavior by segment",
       x = NULL, y = NULL) +
  theme(axis.text.x = element_text(face = "bold"))

centroids <- cust %>% group_by(segment) %>% summarise(PC1 = mean(PC1), PC2 = mean(PC2))
p_seg_map <- ggplot(cust, aes(PC1, PC2, colour = segment)) +
  geom_point(alpha = 0.35, size = 1.2) +
  geom_label(data = centroids, aes(label = segment), fontface = "bold",
             show.legend = FALSE, alpha = 0.9) +
  scale_colour_manual(values = seg_colors) +
  labs(title = "Customer map: segments in PCA space",
       x = "PC1", y = "PC2", colour = NULL) +
  theme(legend.position = "bottom")

# =============================================================================
# 6. LOGISTIC REGRESSION: P(return in holdout)
# =============================================================================
set.seed(167)
train_ids <- cust %>% group_by(retained) %>% slice_sample(prop = 0.75) %>% pull(household_id)
train <- cust %>% filter(household_id %in% train_ids)
test  <- cust %>% filter(!household_id %in% train_ids)

# NOTE: log_avg_basket is left out on purpose: log(monetary) = log(frequency) +
# log(avg_basket) exactly, so including all three is perfect multicollinearity.
rhs_full <- c("log_recency", "log_frequency", "log_monetary",
              "log_product_diversity", "active_weeks", "discount_rate",
              "private_share", "fresh_share", "q3_share", "redeemer")
formulas <- list(
  "M1 Full behavioral"     = reformulate(rhs_full, "retained"),
  "M2 Parsimonious RFM+"   = reformulate(c("log_recency", "log_frequency", "log_monetary",
                                           "q3_share", "discount_rate"), "retained"),
  "M3 PCA scores"          = reformulate(paste0("PC", 1:n_pc), "retained"),
  "M4 Parsimonious + segment" = reformulate(c("log_recency", "log_frequency", "log_monetary",
                                              "q3_share", "discount_rate", "segment"), "retained")
)

safe_auc <- function(y, p) {
  if (length(unique(y)) < 2) return(NA_real_)
  as.numeric(auc(roc(y, p, quiet = TRUE)))
}

# 5-fold CV on TRAIN to pick the model (test set is only touched once)
set.seed(167)
folds <- sample(rep(1:5, length.out = nrow(train)))
cv_auc <- function(f) {
  mean(map_dbl(1:5, function(i) {
    m <- suppressWarnings(glm(f, data = train[folds != i, ], family = binomial))
    safe_auc(train$retained[folds == i], predict(m, train[folds == i, ], type = "response"))
  }), na.rm = TRUE)
}
fits <- map(formulas, ~ suppressWarnings(glm(.x, data = train, family = binomial)))
model_compare <- tibble(
  model    = names(formulas),
  n_terms  = map_int(fits, ~ length(coef(.x)) - 1),
  AIC      = map_dbl(fits, AIC),
  cv_auc   = map_dbl(formulas, cv_auc),
  test_auc = map_dbl(fits, ~ safe_auc(test$retained, predict(.x, test, type = "response")))
)

# Final model: best CV AUC, preferring fewer terms if within 0.005
best_cv <- max(model_compare$cv_auc)
final_name <- model_compare %>% filter(cv_auc >= best_cv - 0.005) %>%
  arrange(n_terms) %>% slice(1) %>% pull(model)
final_fit <- fits[[final_name]]

test$p_return <- predict(final_fit, test, type = "response")
roc_final <- roc(test$retained, test$p_return, quiet = TRUE)
youden_cut <- as.numeric(coords(roc_final, "best", best.method = "youden", ret = "threshold")[[1]][1])

eval_at <- function(y, p, cut) {
  pred <- as.integer(p >= cut)
  tp <- sum(pred == 1 & y == 1); tn <- sum(pred == 0 & y == 0)
  fp <- sum(pred == 1 & y == 0); fn <- sum(pred == 0 & y == 1)
  tibble(cutoff = cut, accuracy = (tp + tn) / length(y),
         sensitivity = tp / (tp + fn), specificity = tn / (tn + fp),
         precision = tp / (tp + fp), npv = tn / (tn + fn))
}
cutoff_table <- bind_rows(
  eval_at(test$retained, test$p_return, 0.5) %>% mutate(rule = "Default 0.50"),
  eval_at(test$retained, test$p_return, youden_cut) %>% mutate(rule = "Youden-optimal"),
  eval_at(test$retained, test$p_return, mean(train$retained)) %>% mutate(rule = "Base rate")
) %>% relocate(rule)

conf_mat <- function(cut) {
  table(Predicted = factor(ifelse(test$p_return >= cut, "Return", "No return"), c("Return", "No return")),
        Actual    = factor(ifelse(test$retained == 1, "Return", "No return"), c("Return", "No return")))
}

roc_list <- map(fits, ~ roc(test$retained, predict(.x, test, type = "response"), quiet = TRUE))
p_roc <- ggroc(roc_list, legacy.axes = TRUE, linewidth = 0.9) +
  geom_abline(linetype = "dashed", colour = "grey60") +
  labs(title = "ROC curves on the held-out test set", colour = NULL,
       x = "False positive rate (1 - specificity)", y = "True positive rate (sensitivity)") +
  theme(legend.position = "bottom") + guides(colour = guide_legend(nrow = 2))

calib <- test %>%
  mutate(bin = ntile(p_return, 10)) %>%
  group_by(bin) %>%
  summarise(predicted = mean(p_return), observed = mean(retained), n = n(), .groups = "drop")
p_calib <- ggplot(calib, aes(predicted, observed)) +
  geom_abline(linetype = "dashed", colour = "grey60") +
  geom_line(colour = "#4C78A8") + geom_point(aes(size = n), colour = "#4C78A8") +
  coord_equal(xlim = range(c(calib$predicted, calib$observed)),
              ylim = range(c(calib$predicted, calib$observed))) +
  labs(title = "Calibration: predicted vs. actual return rate",
       subtitle = "Test set, grouped into deciles of predicted probability",
       x = "Mean predicted probability", y = "Observed return rate", size = "Customers")

# Gains chart: if we target customers from LEAST to MOST likely to return,
# how many of the eventual non-returners do we reach?
gains <- test %>%
  arrange(p_return) %>%
  mutate(pct_customers = row_number() / n(),
         pct_churners  = cumsum(1 - retained) / max(1, sum(1 - retained)))
gain_at_20 <- gains$pct_churners[which.min(abs(gains$pct_customers - 0.2))]
p_gains <- ggplot(gains, aes(pct_customers, pct_churners)) +
  geom_abline(linetype = "dashed", colour = "grey60") +
  geom_line(colour = "#E45756", linewidth = 1) +
  annotate("point", x = 0.2, y = gain_at_20, size = 3) +
  annotate("label", x = 0.2, y = gain_at_20, hjust = -0.1,
           label = sprintf("Lowest-probability 20%% of customers\ncontain %.0f%% of non-returners", 100 * gain_at_20)) +
  scale_x_continuous(labels = percent) + scale_y_continuous(labels = percent) +
  labs(title = "Gains chart: the model finds churners faster than random",
       x = "Share of customers contacted (lowest predicted return first)",
       y = "Share of non-returners reached")

seg_perf <- test %>%
  group_by(segment) %>%
  summarise(n_test = n(), actual_return = mean(retained), mean_predicted = mean(p_return),
            auc = safe_auc(retained, p_return), .groups = "drop")

or_table <- {
  ci <- suppressMessages(confint.default(final_fit))
  tibble(term = names(coef(final_fit)), odds_ratio = exp(coef(final_fit)),
         low = exp(ci[, 1]), high = exp(ci[, 2]),
         p_value = summary(final_fit)$coefficients[, 4]) %>%
    filter(term != "(Intercept)")
}
p_or <- ggplot(or_table, aes(odds_ratio, fct_reorder(term, odds_ratio))) +
  geom_vline(xintercept = 1, linetype = "dashed", colour = "grey60") +
  geom_errorbarh(aes(xmin = low, xmax = high), height = 0.2, colour = "grey40") +
  geom_point(size = 3, colour = "#4C78A8") +
  scale_x_log10() +
  labs(title = paste("What drives return? Odds ratios from", final_name),
       subtitle = "95% CI; right of 1 = more likely to return (per 1-unit increase)",
       x = "Odds ratio (log scale)", y = NULL)

vif_full <- tibble(variable = names(vif(fits[["M1 Full behavioral"]])),
                   VIF = as.numeric(vif(fits[["M1 Full behavioral"]]))) %>% arrange(desc(VIF))
pc_max_cor <- max(abs(cor(pc_scores)[upper.tri(cor(pc_scores))]))

# Score every customer for the allocation step
cust$p_return <- predict(final_fit, cust, type = "response")

# =============================================================================
# 7. BUDGET ALLOCATION
# =============================================================================
overall_redeem <- mean(cust$redeemer)
seg_econ <- cust %>%
  group_by(segment) %>%
  summarise(
    n = n(),
    p_return = mean(p_return),
    actual_return = mean(retained),
    median_annual_value = median(annual_value),  # must come before annual_value is overwritten by its mean
    annual_value = mean(annual_value),
    redeemer_rate = mean(redeemer),
    holdout_mean = mean(holdout_spend),
    holdout_sd = sd(holdout_spend),
    .groups = "drop"
  ) %>%
  mutate(resp_index = if (overall_redeem > 0) redeemer_rate / overall_redeem else 1,
         value_share = n * annual_value / sum(n * annual_value))

# Response curve with diminishing returns. Max incremental revenue per customer:
#   U = annual value x [ (1 - p_return) x save_rate      <- churn we could prevent
#                      +  base_growth x responsiveness ] <- spend we could grow
# Incremental revenue from spending S on a segment of n customers:
#   n x U x (1 - exp(-(S/n) / half_sat))
seg_U <- function(econ, a) econ$annual_value * ((1 - econ$p_return) * a$save_rate + a$base_growth * econ$resp_index)
inc_profit <- function(spend, econ, a) a$margin * econ$n * seg_U(econ, a) * (1 - exp(-(spend / econ$n) / a$half_sat))

optimize_alloc <- function(econ, a, budget = BUDGET, step = 5000, floor_pct = FLOOR_PCT) {
  alloc <- rep(budget * floor_pct, nrow(econ))
  remaining <- budget - sum(alloc)
  while (remaining >= step) {
    gain <- inc_profit(alloc + step, econ, a) - inc_profit(alloc, econ, a)
    j <- which.max(gain)
    alloc[j] <- alloc[j] + step
    remaining <- remaining - step
  }
  alloc
}
round_to <- function(x, unit = 25000, total = BUDGET) {
  r <- round(x / unit) * unit
  r[which.max(r)] <- r[which.max(r)] + (total - sum(r))
  r
}

opt_alloc <- optimize_alloc(seg_econ, ASSUMP)
strategies <- list(
  "Equal split"                   = rep(BUDGET / nrow(seg_econ), nrow(seg_econ)),
  "Proportional to size"          = BUDGET * seg_econ$n / sum(seg_econ$n),
  "Chase highest return prob."    = BUDGET * (seg_econ$n * seg_econ$p_return * seg_econ$annual_value) /
                                      sum(seg_econ$n * seg_econ$p_return * seg_econ$annual_value),
  "Recommended (optimized)"       = round_to(opt_alloc)
)
strategy_compare <- imap_dfr(strategies, ~ tibble(
  strategy = .y, incremental_profit = sum(inc_profit(.x, seg_econ, ASSUMP)))) %>%
  mutate(strategy = fct_reorder(strategy, incremental_profit))

p_strategy <- ggplot(strategy_compare, aes(incremental_profit, strategy,
                                           fill = strategy == "Recommended (optimized)")) +
  geom_col(show.legend = FALSE) +
  geom_text(aes(label = dollar(incremental_profit, accuracy = 1000)), hjust = -0.1) +
  scale_fill_manual(values = c(`TRUE` = "#E45756", `FALSE` = "grey70")) +
  scale_x_continuous(labels = dollar, expand = expansion(mult = c(0, 0.2))) +
  labs(title = "Same $1M, different results",
       subtitle = "Modeled incremental gross profit by allocation strategy (under stated assumptions)",
       x = "Incremental gross profit", y = NULL)

recommended <- strategies[["Recommended (optimized)"]]
budget_table <- seg_econ %>%
  mutate(allocation = recommended, pct_budget = allocation / BUDGET,
         spend_per_customer = allocation / n,
         modeled_inc_profit = inc_profit(allocation, seg_econ, ASSUMP)) %>%
  left_join(seg_playbook, by = "segment")

# Monte Carlo: how sensitive is the allocation to our assumptions?
set.seed(167)
mc <- map_dfr(1:300, function(i) {
  a <- list(margin = ASSUMP$margin,
            save_rate = runif(1, 0.10, 0.50),
            base_growth = runif(1, 0.02, 0.12),
            half_sat = runif(1, 60, 300))
  tibble(draw = i, segment = seg_econ$segment, share = optimize_alloc(seg_econ, a) / BUDGET)
})
mc_summary <- mc %>% group_by(segment) %>%
  summarise(p10 = quantile(share, 0.1), median = median(share), p90 = quantile(share, 0.9), .groups = "drop")
p_mc <- ggplot(mc, aes(share, segment, fill = segment)) +
  geom_boxplot(alpha = 0.6, outlier.alpha = 0.2, show.legend = FALSE) +
  geom_point(data = budget_table, aes(pct_budget, segment), shape = 23, size = 4,
             fill = "black", inherit.aes = FALSE) +
  scale_fill_manual(values = seg_colors) +
  scale_x_continuous(labels = percent) +
  labs(title = "Is the allocation robust to our assumptions?",
       subtitle = "Optimal budget share across 300 random assumption sets; diamond = recommended",
       x = "Share of $1M", y = NULL)

# Experiment design: minimum detectable effect with a 20% randomized holdout
z <- qnorm(0.975) + qnorm(0.80)
experiment <- seg_econ %>%
  transmute(segment, n,
            treat = round(0.8 * n), control = n - treat,
            quarterly_spend_mean = holdout_mean, quarterly_spend_sd = holdout_sd,
            mde_dollars = z * holdout_sd * sqrt(1 / treat + 1 / control),
            mde_pct = mde_dollars / holdout_mean)

# Data for the interactive simulator in the report
sim_params <- budget_table %>%
  transmute(segment = as.character(segment), n, U = seg_U(seg_econ, ASSUMP),
            margin = ASSUMP$margin, h = ASSUMP$half_sat, recommended = allocation)

# Save key outputs
write_csv(cust %>% select(household_id, cluster, segment, p_return, retained, recency, frequency, monetary),
          "outputs/customer_scores.csv")
write_csv(budget_table, "outputs/budget_table.csv")
write_csv(k_diag, "outputs/k_diagnostics.csv")
write_csv(pca_var, "outputs/pca_explained_variance.csv")
write_csv(loadings %>% select(variable, label, PC, loading) %>%
            pivot_wider(names_from = PC, values_from = loading),
          "outputs/pca_loadings.csv")
write_csv(model_compare, "outputs/logistic_model_comparison.csv")
write_csv(cutoff_table, "outputs/logistic_test_metrics.csv")
write_csv(seg_perf, "outputs/logistic_performance_by_segment.csv")
write_csv(vif_full, "outputs/logistic_vif.csv")
message("Analysis complete. Final model: ", final_name,
        " | test AUC = ", round(as.numeric(auc(roc_final)), 3))
