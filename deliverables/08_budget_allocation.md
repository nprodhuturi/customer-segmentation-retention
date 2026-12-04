# Deliverable 8: $1 Million Marketing Allocation

Full analysis: [report §2](https://nprodhuturi.github.io/customer-segmentation-retention/report.html)
Data: `outputs/budget_table.csv`

## Allocation table

| Segment | Customers | Predicted return rate | Value measure (avg. annual spend) | Marketing action | Allocation | % of budget | Justification |
|---|---:|---:|---:|---|---:|---:|---|
| Core Loyal | 994 | 99.3% | $3,526 | Loyalty recognition, personalized offers, early access; no blanket discounts | $650,000 | 65% | Holds 77% of value; protect it with recognition, not discounts they don't need |
| Deal-Driven Growth | 926 | 96.5% | $993 | Targeted coupons in adjacent categories; cross-sell fresh and private label | $250,000 | 25% | Proven coupon response and room to grow baskets: best return per dollar |
| At-Risk / Fading | 266 | 70.3% | $193 | Triggered win-back offer; A/B test two offer levels | $50,000 | 5% | Most churn to prevent, but response unproven: fund as a test |
| Light / Top-Up | 260 | 90.8% | $216 | Automated email/app reminders and digital coupons | $50,000 | 5% | Low value per household: cheap automated contact only |
| **Total** | **2,446** | | | | **$1,000,000** | **100%** | |

## Justification
- **Core Loyal ($650K):** holds 77% of customer value, so losing even a small share of it costs more than any other segment could gain. They are already 99% likely to return, so the money funds recognition and personalized offers, not discounts that would subsidize purchases they'd make anyway.
- **Deal-Driven Growth ($250K):** proven coupon responsiveness and room to grow basket size make this the highest marginal return per dollar.
- **At-Risk / Fading ($50K):** the most churn to prevent, but no evidence yet that marketing brings these customers back. The budget funds a controlled test of two offer levels before committing more.
- **Light / Top-Up ($50K):** low value per household, so cheap automated reminders keep them engaged without expensive outreach.

## Why not spend the most on the highest predicted return?
Customers who are almost certain to return would mostly buy anyway. Marketing money should go where it changes behavior, which is why Core Loyal's budget is aimed at protecting value rather than discounting.

## Compared with alternatives
| Strategy | Modeled incremental gross profit |
|---|---|
| **This plan** | **~$120K** |
| Chase likely returners | ~$120K |
| Split by headcount | ~$115K |
| Split evenly | ~$101K |

This plan matches "chase likely returners" on modeled profit but keeps at least 5% in every segment, which funds the win-back test and keeps the lower-value segments engaged.

## Why not an equal split?
$250K per segment would put five times more money into At-Risk and Light shoppers, who together hold about 2% of value, and underfund the segments where the value and the response to marketing are.

## Assumptions
- Past spending and coupon redemption predict how each segment will respond to future marketing.
- Profit is modeled with an assumed 25% gross margin.
- Response to marketing is estimated from historical redemption and holdout comparisons, not a live experiment.

## How success is measured and tested
Each segment has a KPI measured against a holdout group that receives no marketing (see `outputs/budget_table.csv`), so results show what the spend *caused*, not just what happened.
