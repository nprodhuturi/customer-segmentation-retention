# Deliverable 7: Logistic Regression for Future Return

Full analysis: [report §7](https://nprodhuturi.github.io/customer-segmentation-retention/report.html)
Data: `outputs/customer_scores.csv`, `outputs/logistic_test_metrics.csv`

## Prediction question
Given what we know at the end of September, what is the probability that a household makes at least one purchase in October–December?
`retained = 1` if the household purchased in the holdout period, `0` otherwise. 94.2% of households returned, so the outcome is heavily imbalanced.

## Model
Predictors: January–September behavior features. The strongest signals are days since last trip (recency), shopping frequency, and spending decline over the summer. [check full predictor list in report §7]
Train/test split: [fill in from report: e.g. 75/25 stratified by `retained`]

## Held-out test performance
[fill in from report §7: ROC-AUC, confusion matrix, sensitivity, specificity, precision, at the chosen cutoff]

## Ranking and cutoff analysis (all 2,446 households)
These numbers use the scores in `outputs/customer_scores.csv`, which cover training and test households together, so they describe the model's ranking overall rather than replacing the held-out results above.

**ROC-AUC (all households): 0.885**

| Cutoff | Accuracy | Sensitivity (returners caught) | Specificity (non-returners caught) | Precision |
|---|---|---|---|---|
| 0.50 | 94.3% | 99.0% | 19.0% | 95.2% |
| 0.80 | 92.6% | 95.3% | 49.3% | 96.8% |
| 0.90 | 88.1% | 89.1% | 71.1% | 98.0% |
| 0.95 | 79.5% | 79.3% | 82.4% | 98.7% |

**Why the cutoff matters:** with 94% of households returning, a model that predicts "everyone returns" gets 94% accuracy and finds no churners. At the default 0.5 cutoff, the model catches only 19% of non-returners. The business goal is spotting who might *not* come back, so a higher cutoff (around 0.90) is more useful: it flags 71% of non-returners while still correctly identifying 89% of returners.

## Performance by segment

| Segment | Households | Non-returners | AUC within segment |
|---|---|---|---|
| Core Loyal | 994 | 5 | 0.68 |
| Deal-Driven Growth | 926 | 32 | 0.72 |
| At-Risk / Fading | 266 | 73 | 0.73 |
| Light / Top-Up | 260 | 32 | 0.77 |

The overall AUC (0.885) is much higher than any single segment's, because most of the model's power comes from telling segments apart, mainly through recency and frequency. Within a segment, ranking is weaker. Core Loyal has only 5 non-returners, so its AUC is unreliable.

## What the model is worth in business terms
The model works as a churn detector. The **lowest-scored 20% of households contain 79% of all non-returners** (112 of 142), and the lowest-scored 10% contain 58%. Those households are mostly At-Risk / Fading and Light / Top-Up, which is where the win-back test and low-cost nurture budget go.

## Which customers are most likely to return?
Core Loyal households (99.3% predicted): recent, frequent, high-spending shoppers. That's exactly why they get recognition rather than discounts: they'd likely return without any marketing.

## Adding PCA scores or clusters to the model
[fill in from report §6.3: did adding PC scores or cluster membership improve AUC? Multicollinearity check, e.g. VIFs: frequency, monetary, and PC1 are likely highly correlated]
