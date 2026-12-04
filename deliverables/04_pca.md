# Deliverable 4: PCA (Principal Component Analysis)

Full analysis: [report §4](https://nprodhuturi.github.io/customer-segmentation-retention/report.html)
Data: `outputs/pca_explained_variance.csv`, `outputs/pca_loadings.csv`

## Setup
12 household behavior features from January–September (spend, trips, distinct products, active weeks, recency, average basket, discount rate, coupon-basket share, coupon redemption, private-label share, fresh share, and share of spend in Q3). Skewed features were log-transformed, and all 12 were standardized before PCA.

## Explained variance

| Component | Eigenvalue | Variance explained | Cumulative |
|---|---|---|---|
| PC1 | 5.04 | 42.0% | 42.0% |
| PC2 | 1.49 | 12.4% | 54.4% |
| PC3 | 1.25 | 10.4% | 64.8% |
| PC4 | 1.17 | 9.8% | 74.6% |
| PC5 | 1.03 | 8.6% | 83.2% |
| PC6 | 0.83 | 6.9% | 90.1% |

The first five components each have an eigenvalue above 1 and together explain 83% of the variance. Those five were kept for clustering.

## Strongest loadings

| Component | Strongest loadings |
|---|---|
| PC1 | Spend (+0.43), distinct products (+0.43), trips (+0.41), active weeks (+0.40) |
| PC2 | Avg. basket (−0.55), coupon-basket share (−0.49), private-label share (+0.34), fresh share (−0.32) |
| PC3 | Discount rate (+0.71), private-label share (+0.45), coupon-basket share (+0.39), avg. basket (−0.32) |
| PC4 | Share of spend in Q3 (−0.86), recency (+0.43), private-label share (+0.13), fresh share (−0.12) |
| PC5 | Fresh share (+0.85), coupon-basket share (−0.44), discount rate (+0.19), avg. basket (−0.13) |

## Interpretation
- **PC1 = overall engagement / size of wallet.** Spend, product breadth, trips and active weeks all load positively with nearly equal weight. A household high on PC1 does most of its shopping here. PC1 alone carries 42% of the variance, more than three times any other component.
- **PC2 = trip type: big stock-up vs. small budget top-up.** Large baskets, coupon use and fresh food pull one way; private label pulls the other.
- **PC3 = price sensitivity / deal-seeking.** Driven by discount rate, with private label and coupon use.
- **PC4 = fading activity.** A low share of spend in Q3 and longer recency: customers whose shopping dropped off over the summer, the At-Risk signal.
- **PC5 = fresh-food focus.**

## Why it matters
Spend, trips, products and active weeks are largely **one** underlying behavior (PC1). Clustering on the raw variables would count engagement four times, so k-means was run on the PC scores instead. The same redundancy shows up in the logistic regression as multicollinearity (see [Deliverable 7](07_logistic_regression.md)).
