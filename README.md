# Where Should the Next $1M Go?
### Customer segmentation, retention modeling & marketing allocation — dunnhumby *The Complete Journey*

**Start here → [`brief.html`](brief.html)**: a one-page marketing brief with an interactive budget simulator.
**Full analysis → [`report.html`](report.html)**: methods, diagnostics and the reasoning behind each decision.

## The question
A retail company has **$1,000,000** to spend on marketing. Which customers should get it, and how much? Should the money go to the customers most likely to come back, or to those whose behavior marketing can actually change?

## Approach
| Step | Method | Output |
|---|---|---|
| 1. Customer table | Aggregate Jan–Sep 2017 transactions to one row per household (12 behavioral features + campaign responsiveness) | `cust` |
| 2. Behavior dimensions | PCA on standardized, log-transformed features | engagement, deal-seeking and trend axes |
| 3. Segments | k-means on PC scores; k chosen with elbow, silhouette, stability (ARI on 80% subsamples) and minimum cluster size | 4 labeled segments |
| 4. Retention model | Logistic regression for P(purchase in Oct–Dec); 4 specifications compared with 5-fold CV; one held-out test set | AUC, calibration, gains, per-segment performance |
| 5. Allocation | Diminishing-returns response curves → marginal-return optimizer with a 5% floor per segment; 300-run Monte Carlo stress test | $1M budget table |
| 6. Causal test | Randomized 80/20 holdout per segment, with minimum detectable effect | experiment plan |

## Rubric deliverables: where to find each one
| Required deliverable | Location | Beyond the minimum |
|---|---|---|
| 1. Quarto report (HTML) | `report.qmd` → `report.html` | Executive-summary-first structure; self-contained HTML |
| 2. R script / project | `R/analysis.R` (+ `.Rproj`) | One reproducible pipeline that both reports source; cached data; fixed seeds |
| 3. README | this file | Deliverables map, reproduction steps, git structure |
| 4. PCA (variance + loadings) | Report §4 | Loadings heatmap, auto-oriented PC1, top-loading table |
| 5. K-means (choice of k, sizes, diagnostics) | Report §5 | Four diagnostics side by side, including **bootstrap stability (ARI)** |
| 6. Segmentation table | Report §6 | Segment fingerprint heatmap, PCA map, persona cards |
| 7. Logistic regression on held-out data | Report §7 | Model comparison by CV, ROC + calibration, **gains chart**, odds ratios, 3 cutoff rules, per-segment AUC, VIF / PCA multicollinearity discussion |
| 8. $1M allocation table + justification | Report §2, `brief.html` | **Strategy comparison** (equal vs. size vs. chase-probability vs. optimized), **Monte Carlo robustness**, **experiment design with MDE**, **interactive simulator** |
| Guiding questions 1–10 | Report Appendix A | Answered with live numbers from the analysis |

## Repository structure
```
.
├── README.md
├── brief.qmd / brief.html     # One-page marketing brief + interactive simulator (no external JS)
├── report.qmd / report.html   # Full report (sources R/analysis.R)
├── custom.scss                # Shared theme (works offline, no web fonts required)
├── R/
│   └── analysis.R             # Full pipeline: data → features → PCA → k-means → logistic → allocation
├── data/                      # Cached transactions (git-ignored, re-downloadable)
└── outputs/                   # Generated CSVs: customer scores, budget table, k diagnostics
```

## How to reproduce
1. Install R (≥ 4.2) and RStudio (which includes Quarto), then run:
   ```r
   install.packages(c("completejourney", "tidyverse", "cluster", "factoextra",
                      "car", "pROC", "mclust", "scales", "knitr", "rmarkdown", "jsonlite"))
   ```
2. Open the project in RStudio and render:
   ```bash
   quarto render report.qmd
   quarto render brief.qmd
   ```
   or run only the pipeline with `Rscript R/analysis.R`. The first run downloads the full transaction file with `completejourney::get_transactions()` and caches it in `data/`.
3. Settings such as the cutoff date, `K`, segment labels and budget assumptions are at the top of `R/analysis.R`.

## Key assumptions
- The budget model's margin, save rate, growth rate and saturation are **assumptions**. The Monte Carlo section shows that the *ranking* of segments is robust to them, even though exact dollar amounts are not.
- Past coupon redemption is used as a stand-in for marketing responsiveness.
- Demographics (available for about a third of households) describe segments but don't define them, which avoids targeting on protected attributes.

## Git workflow
<!-- Edit to match what you actually did -->
- `main` holds the working, rendered version; commits follow the pipeline stages (data → PCA/k-means → model → allocation → reports).
- `data/` is git-ignored because the raw data is large and can be downloaded again.

## Data
dunnhumby, *The Complete Journey*, via the `completejourney` R package (Boehmke & Greenwell). About 2,500 households' 2017 transactions, products, demographics, campaigns and coupon redemptions.
