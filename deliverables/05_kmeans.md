# Deliverable 5: K-Means Clustering

Full analysis: [report §5](https://nprodhuturi.github.io/customer-segmentation-retention/report.html)
Data: `outputs/k_diagnostics.csv`, `outputs/kmeans_cluster_sizes.csv`

## Diagnostics by k

| k | Total WSS | Avg. silhouette | Stability (ARI) | Smallest cluster |
|---|---|---|---|---|
| 2 | 16,195 | 0.318 | 0.982 | 38.1% |
| 3 | 14,016 | 0.214 | 0.952 | 17.3% |
| **4** | **12,843** | **0.208** | **0.842** | **10.6%** |
| 5 | 11,756 | 0.209 | 0.924 | 9.1% |
| 6 | 10,967 | 0.196 | 0.704 | 6.7% |

## Choice of k = 4
- **k = 2** has the best silhouette but only separates heavy from light shoppers, which is too coarse to plan marketing around.
- **k = 3 to 5:** silhouette is nearly flat (~0.21), so moving to k = 4 costs little in fit and adds a distinct, actionable segment.
- **k = 4** keeps stability above 0.8 and the smallest cluster at about 11% of households, large enough to target.
- **k = 6** drops stability to 0.70 and shrinks the smallest cluster to 7%.
- The WSS curve has no sharp elbow, so the choice rests on silhouette, stability, cluster size, and whether each cluster maps to a different marketing action.

## Cluster sizes (k = 4)

| Cluster | Segment | Households | % of households |
|---|---|---|---|
| 1 | Core Loyal | 994 | 40.6% |
| 2 | Deal-Driven Growth | 926 | 37.9% |
| 3 | At-Risk / Fading | 266 | 10.9% |
| 4 | Light / Top-Up | 260 | 10.6% |
| | **Total** | **2,446** | **100%** |
