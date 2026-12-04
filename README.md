# Customer Segmentation, Retention & $1M Marketing Allocation

Segmenting 2,446 retail households by purchase behavior, predicting who will return, and turning both into a $1 million marketing plan, built in R.

## View the project
- [Full report](https://nprodhuturi.github.io/customer-segmentation-retention/report.html)
- [Slide deck](https://nprodhuturi.github.io/customer-segmentation-retention/deck.html)

## Summary
Using a year of household-level retail transactions, I built customer-level behavior features from January–September and defined the outcome as whether each household purchased again in October–December. reduced them with PCA, clustered households with k-means, and translated the clusters into named business segments. A logistic regression model predicts which customers are likely to return, evaluated on held-out data. The final $1M budget allocation combines segment value, growth opportunity, and predicted return, because the highest predicted return is not the same as the best place to spend.

**Key results:**
- 2,446 households grouped into 4 business segments (k-means with k = 4)
- **Core Loyal** is the most valuable segment: 41% of households but 77% of customer value (~$3,500/year each)
- **Deal-Driven Growth** has the most growth opportunity: mid value (~$990/year), and the second-highest coupon redemption and response to marketing
- Logistic model: **test AUC 0.879**; on the test set, the lowest-scored 20% of households contain 75% of non-returners
- Largest budget line: **$650K (65%) to Core Loyal**, spent on loyalty recognition rather than discounts

## $1M allocation

| Segment | Households | Value share | Budget | Goal | Action |
|---|---|---|---|---|---|
| Core Loyal | 994 | 77% | $650K (65%) | Protect | Loyalty recognition, personalized offers, early access; no blanket discounts |
| Deal-Driven Growth | 926 | 20% | $250K (25%) | Grow | Targeted coupons in adjacent categories; cross-sell fresh and private label |
| At-Risk / Fading | 266 | 1% | $50K (5%) | Win back | Triggered win-back offer after inactivity; A/B test two offer levels |
| Light / Top-Up | 260 | 1% | $50K (5%) | Nurture | Automated email/app reminders and digital coupons |


## Key decisions
- **Why k = 4:** k = 2 scored best statistically (silhouette 0.32) but only splits customers into heavy vs. light, which is too coarse to plan marketing around. From k = 3 to 5, silhouette is nearly flat (~0.21), so going to 4 costs little in fit and adds a distinct, actionable segment. k = 4 keeps the smallest cluster at about 11% of households (big enough to target), while k = 6 drops cluster stability to 0.70 and shrinks the smallest cluster to 7%.
- **Core Loyal gets the most money, but not as discounts:** they have a 99% predicted return rate, so discounts would just subsidize purchases they'd make anyway. The budget protects the segment holding 77% of value through recognition and personalized offers.
- **Deal-Driven Growth gets the best return per dollar:** these customers already respond to coupons and have room to grow their baskets, so targeted coupons can change what they buy.
- **Tested against alternatives:** the plan earns about $120K in modeled incremental gross profit vs. $101K for an even split (+19%), and stays in a similar range across 300 randomized stress-test scenarios.
- **Why not an equal split:** $250K per segment would put five times more money into At-Risk and Light shoppers, who together hold about 2% of value. Equal spending isn't the same as fair or effective spending.
- **At-Risk is funded as a test, not a bet:** win-back response is uncertain (no coupon redemption history), so $50K funds a controlled experiment with two offer levels before committing more money.

## What the model is worth in business terms
The model works as a churn detector: on the held-out test set, the **lowest-scored 20% of households contain 75% of the customers who didn't return**. Those are mostly At-Risk / Fading and Light / Top-Up households, which is where the win-back test and low-cost nurture budget go.

## Deliverables

Each analysis deliverable has its own page in `deliverables/` with the key tables and interpretation, plus a link to the full report section.

| # | Deliverable | Page | Data | Report |
|---|---|---|---|---|
| 4 | PCA: explained variance and loading interpretation | [`04_pca.md`](deliverables/04_pca.md) | `outputs/pca_explained_variance.csv`, `outputs/pca_loadings.csv` | §4 |
| 5 | K-means: choice of k, cluster sizes, diagnostics | [`05_kmeans.md`](deliverables/05_kmeans.md) | `outputs/k_diagnostics.csv`, `outputs/kmeans_cluster_sizes.csv` | §5 |
| 6 | Segmentation table: labels, evidence, marketing actions | [`06_segmentation.md`](deliverables/06_segmentation.md) | `outputs/segment_table.csv` | §6 |
| 7 | Logistic regression: evaluation on held-out data | [`07_logistic_regression.md`](deliverables/07_logistic_regression.md) | `outputs/logistic_model_comparison.csv`, `outputs/logistic_test_metrics.csv`, `outputs/logistic_performance_by_segment.csv`, `outputs/logistic_vif.csv` | §7 |
| 8 | $1M marketing allocation table and justification | [`08_budget_allocation.md`](deliverables/08_budget_allocation.md) | `outputs/budget_table.csv` | §2 |

## Limitations & next steps
- **Assumptions:** past spending and coupon redemption predict how each segment will respond to future marketing; profit is modeled with an assumed 25% gross margin; a segment's response to marketing is estimated from historical redemption and holdout comparisons rather than a live experiment.
- **Data that would improve the decision:** product margins, campaign response history, customer acquisition costs
- **Next steps:** run the holdout tests for each segment to measure what the spending actually causes; add product margins so value is measured in profit; improve the model's ranking *within* segments (test AUC is only 0.68 for At-Risk / Fading vs. 0.879 overall).

## Repository structure
```
├── R/
│   ├── analysis.R        # full analysis: features, PCA, k-means, segments, logistic model, budget
│   ├── build_deck.R      # builds deck.html from analysis results
│   ├── deck.css          # slide styling
│   └── deck.js           # slide navigation
├── deliverables/          # one page per analysis deliverable (4–8)
│   ├── 04_pca.md
│   ├── 05_kmeans.md
│   ├── 06_segmentation.md
│   ├── 07_logistic_regression.md
│   └── 08_budget_allocation.md
├── outputs/
│   ├── pca_explained_variance.csv
│   ├── pca_loadings.csv
│   ├── k_diagnostics.csv         # WSS, silhouette, stability for each k
│   ├── kmeans_cluster_sizes.csv
│   ├── segment_table.csv
│   ├── logistic_model_comparison.csv
│   ├── logistic_test_metrics.csv
│   ├── logistic_performance_by_segment.csv
│   ├── logistic_vif.csv
│   ├── customer_scores.csv       # household cluster, segment, predicted return
│   └── budget_table.csv          # $1M allocation by segment
├── report.qmd / report.html  # Quarto report (source / rendered)
├── deck.html                 # slide presentation
├── custom.scss               # report theme
├── .gitignore
└── README.md
```

## How to reproduce
1. Clone the repo:
   `git clone https://github.com/nprodhuturi/customer-segmentation-retention.git`
2. Install [Quarto](https://quarto.org) and the R packages. The data comes from the `completejourney` R package, so there is nothing to download separately:
   ```r
   install.packages(c("completejourney", "tidyverse", "cluster", "factoextra", "car", "pROC", "scales", "jsonlite", "htmltools", "knitr", "rmarkdown"))
   ```
3. Run `R/analysis.R`. It builds the household features, runs PCA, k-means and the logistic model, and writes every file in `outputs/`.
4. Render the report: `quarto render report.qmd`
5. Build the slides: run `R/build_deck.R`

## Git structure
- Single `main` branch, with commits made at each stage of the analysis (features → PCA → clustering → modeling → budget → report).
- `.gitignore` excludes R and Quarto temporary files (`.Rhistory`, `.RData`, `.Rproj.user/`, `*_files/`, `.quarto/`). Raw data isn't stored in the repo because it loads from the `completejourney` package.
- `outputs/` holds only derived summary tables, so results can be checked without rerunning the analysis.
- The rendered HTML files are committed so GitHub Pages can serve them.
