# Power BI dashboard specification

The pipeline exports four CSV files to [outputs/bi](../outputs/bi). A Power BI report file is not included; this document specifies how to build one.

## Data model

| Table | Grain | Key |
|---|---|---|
| bi_dim_date | One calendar day | delivery_date |
| bi_dim_provider | One provider within a publication regime | provider_key |
| bi_fact_interval | One live requirement interval with a published summary | interval_id |
| bi_fact_bid | One published bid record on an included interval | bid_id |

Relationships, all one-to-many and single direction:

- bi_dim_date[delivery_date] → bi_fact_interval[delivery_date]
- bi_fact_interval[interval_id] → bi_fact_bid[interval_id]
- bi_dim_provider[provider_key] → bi_fact_bid[provider_key]

Do not sum interval-level costs from the bid table and the interval table together. Settlement is only available per interval. The provider filter therefore affects bid and award measures only; disable or clearly label interval settlement visuals when a provider filter is active. Do not enable bidirectional filtering.

## DAX measures

```DAX
Procured MWh = SUM ( bi_fact_interval[procured_mwh] )
Awarded Cost = SUM ( bi_fact_interval[awarded_cost_gbp] )

Weighted Awarded Price =
DIVIDE ( [Awarded Cost], [Procured MWh] )

No-bid Rate =
DIVIDE (
    CALCULATE ( COUNTROWS ( bi_fact_interval ), bi_fact_interval[bids] = 0 ),
    COUNTROWS ( bi_fact_interval )
)

Settled Delivery Ratio =
VAR SettledIntervals =
    CALCULATETABLE (
        bi_fact_interval,
        KEEPFILTERS ( bi_fact_interval[has_settlement] = TRUE () )
    )
RETURN
DIVIDE (
    SUMX ( SettledIntervals, bi_fact_interval[settled_mwh] ),
    SUMX ( SettledIntervals, bi_fact_interval[procured_mwh] )
)

Gross Shortfall MWh = SUM ( bi_fact_interval[shortfall_mwh] )

Unpublished Settlement Value =
CALCULATE (
    SUM ( bi_fact_interval[awarded_cost_gbp] ),
    KEEPFILTERS ( bi_fact_interval[has_settlement] = FALSE () )
)

Provider Awarded MWh = SUM ( bi_fact_bid[awarded_mwh] )
Provider Bid Acceptance =
DIVIDE (
    CALCULATE ( COUNTROWS ( bi_fact_bid ), bi_fact_bid[status] = "Accepted" ),
    COUNTROWS ( bi_fact_bid )
)
```

## Pages

| Page | Audience | Content | Interactions |
|---|---|---|---|
| 1. Executive overview | Procurement Manager, Finance Controller | Procured MWh, awarded cost, delivery ratio, no-bid rate, unpublished settlement value; monthly trend | Mandatory single-select publication regime; date and direction filters |
| 2. Market participation | Provider Engagement Manager | Direction and event-tag matrix, time-band chart, zone chart, market worklist | Drill through to intervals |
| 3. Providers and prices | Procurement Manager | Provider ranking, concentration, price bands, accepted and rejected bids | Provider and zone filters affect bid measures |
| 4. Settlement review | Settlement Manager | Procured versus settled volume, gross shortfall, ranked review intervals | Drill through to interval detail |
| 5. Data quality and completeness | Data Analyst, Finance Controller | Unpublished settlement by month, data-quality checks imported as a separate table | Snapshot identifier and reconciliation status |

## Tableau notes

Use the same extracts. Relate bi_fact_interval to bi_dim_date and bi_fact_bid using the keys above. Define delivery as SUM([settled_mwh]) / SUM of procured volume restricted to settled intervals; a row-level calculated field can return procured volume only when has_settlement is true. Provider measures should use bid-table fields. Avoid blending provider-level bids back into interval settlement.

## Access and design

- Use consistent colours for archive and 2026, and label unpublished settlement as "Not published".
- Apply Power BI row-level or workspace permissions if operational case notes are added later. The current extracts contain public company names only.
- Format energy with one decimal place and currency in GBP. Provide accessible chart titles and do not rely on colour alone.
