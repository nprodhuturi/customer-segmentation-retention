# Deliverable 6: Segmentation Table

Full analysis: [report §6](https://nprodhuturi.github.io/customer-segmentation-retention/report.html)
Data: `outputs/segment_table.csv`

## From clusters to business segments
K-means groups households by behavioral similarity; it does not say what to do with them. Each cluster was turned into a business segment by profiling its value, likelihood of returning, and response to past marketing, then assigning a goal and a marketing action.

## Segment table

**Profile** (recency, frequency, and spend are medians over the January–September feature period)

| Cluster | Segment | Households | % | Median recency (days) | Median transactions | Median spend | Return rate (actual) | Predicted return | Coupon redeemers |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Core Loyal** | 994 | 40.6% | 3 | 69 | $2,199 | 99.5% | 99.3% | 27.7% |
| 2 | **Deal-Driven Growth** | 926 | 37.9% | 10 | 24 | $639 | 96.5% | 96.5% | 4.4% |
| 3 | **At-Risk / Fading** | 266 | 10.9% | 86 | 6 | $130 | 72.6% | 70.3% | 0% |
| 4 | **Light / Top-Up** | 260 | 10.6% | 14 | 7.5 | $129 | 87.7% | 90.8% | 0% |

**Value and action**

| Segment | Avg. annual value | Share of value | Goal | Marketing action | KPI |
|---|---|---|---|---|---|
| **Core Loyal** | $3,526 | 77.3% | Protect | Loyalty recognition, personalized offers, early access; avoid blanket discounts | Spend/household vs. holdout |
| **Deal-Driven Growth** | $993 | 20.3% | Grow | Targeted coupons in adjacent categories; cross-sell fresh and private label | Incremental spend/household; coupon ROI |
| **At-Risk / Fading** | $193 | 1.1% | Win back | Triggered win-back offer after inactivity; A/B test two offer levels | Reactivation rate vs. holdout |
| **Light / Top-Up** | $216 | 1.2% | Low-cost nurture | Automated email/app reminders and digital coupons | Trips per month; basket size |

PCA profile: each segment's average PC1 (engagement) and PC2 scores are in the profile table in [report §6](https://nprodhuturi.github.io/customer-segmentation-retention/report.html), and the segment map in §5 plots every household on PC1 vs. PC2. See [Deliverable 4](04_pca.md) for what each component means.

## Evidence behind each label
- **Core Loyal:** highest value per household by far and nearly certain to return, so the goal is protecting that value, not buying purchases they'd make anyway.
- **Deal-Driven Growth:** mid value with a proven response to coupons and room to grow basket size, the highest marginal return per marketing dollar.
- **At-Risk / Fading:** last purchase a median of 86 days before the end of the feature period, the lowest predicted return (70%), and the most churn to prevent, but no coupon redemption history, so response is uncertain.
- **Light / Top-Up:** shopped recently (median 14 days) but rarely (about 7 trips in 9 months) and spends little, so they're likely to return but low value; cheap automated contact fits the size of the opportunity.

**Most valuable segment:** Core Loyal. **Most growth opportunity:** Deal-Driven Growth.
