# Deliverable 7: Logistic Regression for Future Return

Full analysis: [report §7](https://nprodhuturi.github.io/customer-segmentation-retention/report.html)
Data: `outputs/logistic_model_comparison.csv`, `outputs/logistic_test_metrics.csv`, `outputs/logistic_performance_by_segment.csv`, `outputs/logistic_vif.csv`, `outputs/customer_scores.csv`

## Prediction question
Given what we know at the end of September, what is the probability that a household makes at least one purchase in October–December?
`retained = 1` if the household purchased in the holdout period, `0` otherwise. 94.2% of households returned, so the outcome is heavily imbalanced.

## Setup
- 75/25 train/test split, stratified by outcome (seed fixed for reproducibility).
- Four candidate models compared with 5-fold cross-validated AUC on the **training set only**.
- The test set was used **once**, for the final evaluation.

## Model comparison

| Model | Terms | AIC | CV AUC (train) | Test AUC |
|---|---|---|---|---|
| M1 Full behavioral | 10 | 582.2 | 0.868 | 0.879 |
| **M2 Parsimonious RFM+ (final)** | **5** | **572.9** | **0.880** | **0.879** |
| M3 PCA scores | 5 | 578.3 | 0.881 | 0.866 |
| M4 Parsimonious + segment | 8 | 577.4 | 0.877 | 0.877 |

M2 was chosen: its CV AUC is within 0.005 of the best, it has the lowest AIC, and it uses the fewest terms. Strongest signals: days since last trip, shopping frequency, and spending decline over the summer.

## Held-out test performance
**Test AUC: 0.879.** Calibration: across deciles of predicted probability, predicted and observed return rates differ by at most 2.2 points, so the probabilities can be used directly as likelihoods in the budget model.

| Cutoff rule | Cutoff | Accuracy | Sensitivity | Specificity | Precision | NPV |
|---|---|---|---|---|---|---|
| Default | 0.50 | 94.3% | 99.0% | 19.4% | 95.2% | 53.8% |
| **Youden-optimal** | **0.96** | **74.5%** | **73.6%** | **88.9%** | **99.1%** | **17.4%** |
| Base rate | 0.94 | 81.0% | 81.1% | 80.6% | 98.5% | 21.0% |

**Confusion matrix at the Youden cutoff (0.96), test set:**

| | Actually returned | Didn't return |
|---|---|---|
| **Predicted return** | 424 | 4 |
| **Predicted no return** | 152 | 32 |

**Why the cutoff matters:** predicting "everyone returns" already gets 94% accuracy and finds zero churners. At 0.50 the model catches only 19% of non-returners. For marketing, the costly mistake is missing a churner, so a higher cutoff is better: at 0.96 it catches 89% of non-returners (32 of 36). The budget model uses the probabilities themselves rather than a yes/no cutoff.

## What the model is worth in business terms
On the test set, **the lowest-scored 20% of households contain 75% of the customers who didn't return**. The model works as a churn detector, and those low scorers are mostly At-Risk / Fading and Light / Top-Up households, which is where the win-back test and low-cost nurture budget go.

## Performance by segment (test set)

| Segment | Test n | Actual return | Mean predicted | AUC |
|---|---|---|---|---|
| Core Loyal | 234 | 99.6% | 99.2% | 0.845 |
| Deal-Driven Growth | 241 | 97.1% | 96.3% | 0.760 |
| At-Risk / Fading | 64 | 76.6% | 69.8% | 0.684 |
| Light / Top-Up | 73 | 82.2% | 91.1% | 0.819 |

- The model ranks **worst in At-Risk / Fading (AUC 0.68)**, the segment where predicting churn matters most. That's a reason to fund that segment as a measured test rather than trust the scores alone.
- It **overpredicts Light / Top-Up** (91% predicted vs. 82% actual), so these customers are slightly riskier than the model suggests.
- Core Loyal's AUC is based on only one non-returner in the test set, so it isn't reliable.

## Which customers are most likely to return?
Core Loyal households (99.2% predicted): recent, frequent, steady shoppers. That's exactly why they get recognition rather than discounts, since they'd likely return without any marketing.

## PCA scores, clusters, and multicollinearity

| Variable | VIF (full model M1) |
|---|---|
| log spend | 11.3 |
| log distinct products | 10.6 |
| log trips | 9.2 |
| active weeks | 6.6 |
| log recency | 2.5 |
| Q3 spend share | 1.6 |
| discount rate, redeemer, private-label share, fresh share | 1.1–1.2 |

- **Multicollinearity is real:** spend and product breadth have VIFs above 10, and trips is close. Individual coefficients are unstable, though predictions are fine.
- `avg_basket` was dropped entirely: log(spend) = log(trips) + log(avg basket) exactly, which is perfect collinearity.
- **PCA scores (M3)** remove the collinearity, since the components are uncorrelated, but the model doesn't improve (test AUC 0.866) and is harder to explain.
- **Adding segments (M4)** barely changes performance (CV AUC 0.877 vs. 0.880). Recency, frequency and trend already contain what the segments know. Segments are still useful for *action*, because campaigns target segments, not coefficients.
