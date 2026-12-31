# KPI definitions

Unless stated otherwise, KPIs cover live intervals that have a published summary. An interval is excluded as a test if either the requirement file or the summary file marks it as Test. Archive and 2026 publications are reported separately.

**Conversion:** MWh = MW × 0.5. All published intervals are half-hours. Times refer to Europe/London local time.

| ID | KPI | Formula | Grain | Owner | Interpretation |
|---|---|---|---|---|---|
| K01 | Required volume | Sum of Service Requirement MW × 0.5 | Interval, month, segment | Procurement Manager | Published requirement; not necessarily a firm purchase commitment. |
| K02 | Offered volume | Sum of bid MW × 0.5 across accepted and rejected bids | Bid, provider, interval | Procurement Manager | In the 2026 bid file, the column called DFS Procured MW contains the bid volume for both accepted and rejected bids. |
| K03 | Procured volume | Sum of accepted bid MW × 0.5 | Interval, provider | Procurement Manager | Reconciles to the published interval summary. |
| K04 | No-bid rate | Intervals without published bid records / intervals | Interval | Provider Engagement Manager | Measures absence of a published response. |
| K05 | No-award rate | Intervals with procured MWh = 0 / intervals | Interval | Procurement Manager | Includes intervals with rejected bids and intervals without bids. |
| K06 | Requirement coverage | Total procured MWh / total required MWh | Interval | Procurement Manager | Descriptive; do not treat as a contractual service level. |
| K07 | Volume acceptance | Total procured MWh / total offered MWh | Bid | Procurement Manager | A separate bid-count acceptance rate counts accepted bids / all bids. |
| K08 | Awarded cost | Sum of accepted bid MW × 0.5 × utilisation price | Interval, provider | Finance | Matches published awarded cost within rounding tolerance. |
| K09 | Weighted awarded price | Total awarded cost / total procured MWh | Interval | Procurement Manager | GBP per MWh; never average unweighted bid prices for this KPI. |
| K10 | Delivery ratio | Sum of settled MWh / sum of procured MWh, over intervals with published settlement | Interval | Settlement Manager | Negative and above-award settlement values are retained as published. |
| K11 | Gross shortfall | Sum of max(procured MWh − settled MWh, 0), over settled intervals | Interval | Settlement Manager | Over-delivery does not offset under-delivery elsewhere. |
| K12 | Settled cost ratio | Sum of settled cost / sum of awarded cost, over the same settled intervals | Interval | Finance | Compare like-for-like intervals. |
| K13 | Unpublished settlement value | Sum of awarded cost where settlement fields are blank | Interval, month | Finance / Data Analyst | Indicates unpublished data, not necessarily late payment. |
| K14 | Provider concentration | Share of procured MWh for the largest providers; HHI = sum of squared percentage shares | Provider | Procurement Manager | HHI ranges up to 10,000. |
| K15 | Review capture | Gross shortfall in selected intervals / gross shortfall in all eligible review intervals | Review batch | Settlement Manager | Retrospective measure for allocating review capacity. |

## Proposed monitoring targets

These are proposed operating targets for the first two quarters of a reporting pilot, to be confirmed with stakeholders.

| Measure | Proposed target |
|---|---|
| Critical reconciliation failures reaching the dashboard | 0 |
| Opened review cases closed within 10 working days | At least 90% |
| Review cases with a documented outcome and reason code | 100% |
| Duplicate workflow cases | 0 |
| Upward-event no-bid rate | Reduce relative to the September-November 2026 baseline; agree the numeric target after provider interviews |

Balancing indicators: awarded price, number of bidding providers and delivery ratio should be reviewed together, so that increasing procured volume alone does not hide poor delivery or higher prices.
