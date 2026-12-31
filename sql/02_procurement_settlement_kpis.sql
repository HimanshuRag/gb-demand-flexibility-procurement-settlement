-- Procurement and settlement KPIs. Live intervals with a published summary only.
-- Test intervals are already excluded from fact_interval and fact_bid.
CREATE OR REPLACE TABLE base_interval AS SELECT * FROM fact_interval WHERE has_summary;

CREATE OR REPLACE TABLE kpi_by_regime AS
SELECT regime, MIN(delivery_date) AS first_date, MAX(delivery_date) AS last_date, 
    COUNT(*) AS intervals,
    COUNT(DISTINCT delivery_date) AS delivery_days,
    COUNT(*) FILTER (WHERE bids = 0) AS no_bid_intervals,
    COUNT(*) FILTER (WHERE procured_mwh = 0) AS no_award_intervals,
    SUM(required_mwh) AS required_mwh,
    SUM(offered_mwh) AS offered_mwh,
    SUM(procured_mwh) AS procured_mwh,
    SUM(awarded_cost_gbp) AS awarded_cost_gbp,
    SUM(bids) AS bids,
    SUM(accepted_bids) AS accepted_bids,
    100.0 * COUNT(*) FILTER (WHERE bids = 0) / COUNT(*) AS no_bid_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(required_mwh), 0) AS requirement_coverage_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(offered_mwh), 0) AS offered_awarded_pct,
    SUM(awarded_cost_gbp) / NULLIF(SUM(procured_mwh), 0) AS awarded_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0) AS awarded_intervals,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND has_settlement) AS settled_awarded_intervals,
    COALESCE(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS procured_mwh_settled,
    SUM(settled_mwh) FILTER (WHERE has_settlement) AS settled_mwh,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS awarded_cost_settled_gbp,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement) AS settled_cost_gbp,
    SUM(shortfall_mwh) FILTER (WHERE has_settlement) AS shortfall_mwh,
    100.0 * SUM(settled_mwh) FILTER (WHERE has_settlement)
        / NULLIF(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS delivery_pct,
    100.0 * SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS settled_cost_pct,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(settled_mwh) FILTER (WHERE has_settlement), 0) AS settled_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND NOT has_settlement) AS unpublished_awarded_intervals,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE NOT has_settlement), 0) AS unpublished_awarded_cost_gbp
FROM base_interval GROUP BY regime ORDER BY regime;

CREATE OR REPLACE TABLE kpi_by_segment AS
SELECT direction, event_tag, 
    COUNT(*) AS intervals,
    COUNT(DISTINCT delivery_date) AS delivery_days,
    COUNT(*) FILTER (WHERE bids = 0) AS no_bid_intervals,
    COUNT(*) FILTER (WHERE procured_mwh = 0) AS no_award_intervals,
    SUM(required_mwh) AS required_mwh,
    SUM(offered_mwh) AS offered_mwh,
    SUM(procured_mwh) AS procured_mwh,
    SUM(awarded_cost_gbp) AS awarded_cost_gbp,
    SUM(bids) AS bids,
    SUM(accepted_bids) AS accepted_bids,
    100.0 * COUNT(*) FILTER (WHERE bids = 0) / COUNT(*) AS no_bid_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(required_mwh), 0) AS requirement_coverage_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(offered_mwh), 0) AS offered_awarded_pct,
    SUM(awarded_cost_gbp) / NULLIF(SUM(procured_mwh), 0) AS awarded_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0) AS awarded_intervals,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND has_settlement) AS settled_awarded_intervals,
    COALESCE(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS procured_mwh_settled,
    SUM(settled_mwh) FILTER (WHERE has_settlement) AS settled_mwh,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS awarded_cost_settled_gbp,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement) AS settled_cost_gbp,
    SUM(shortfall_mwh) FILTER (WHERE has_settlement) AS shortfall_mwh,
    100.0 * SUM(settled_mwh) FILTER (WHERE has_settlement)
        / NULLIF(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS delivery_pct,
    100.0 * SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS settled_cost_pct,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(settled_mwh) FILTER (WHERE has_settlement), 0) AS settled_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND NOT has_settlement) AS unpublished_awarded_intervals,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE NOT has_settlement), 0) AS unpublished_awarded_cost_gbp
FROM base_interval WHERE regime = '2026'
GROUP BY direction, event_tag ORDER BY direction, event_tag;

CREATE OR REPLACE TABLE kpi_by_month AS
SELECT regime, month, 
    COUNT(*) AS intervals,
    COUNT(DISTINCT delivery_date) AS delivery_days,
    COUNT(*) FILTER (WHERE bids = 0) AS no_bid_intervals,
    COUNT(*) FILTER (WHERE procured_mwh = 0) AS no_award_intervals,
    SUM(required_mwh) AS required_mwh,
    SUM(offered_mwh) AS offered_mwh,
    SUM(procured_mwh) AS procured_mwh,
    SUM(awarded_cost_gbp) AS awarded_cost_gbp,
    SUM(bids) AS bids,
    SUM(accepted_bids) AS accepted_bids,
    100.0 * COUNT(*) FILTER (WHERE bids = 0) / COUNT(*) AS no_bid_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(required_mwh), 0) AS requirement_coverage_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(offered_mwh), 0) AS offered_awarded_pct,
    SUM(awarded_cost_gbp) / NULLIF(SUM(procured_mwh), 0) AS awarded_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0) AS awarded_intervals,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND has_settlement) AS settled_awarded_intervals,
    COALESCE(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS procured_mwh_settled,
    SUM(settled_mwh) FILTER (WHERE has_settlement) AS settled_mwh,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS awarded_cost_settled_gbp,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement) AS settled_cost_gbp,
    SUM(shortfall_mwh) FILTER (WHERE has_settlement) AS shortfall_mwh,
    100.0 * SUM(settled_mwh) FILTER (WHERE has_settlement)
        / NULLIF(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS delivery_pct,
    100.0 * SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS settled_cost_pct,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(settled_mwh) FILTER (WHERE has_settlement), 0) AS settled_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND NOT has_settlement) AS unpublished_awarded_intervals,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE NOT has_settlement), 0) AS unpublished_awarded_cost_gbp
FROM base_interval GROUP BY regime, month ORDER BY month, regime;

-- Fixed local-time bands make the daily staffing and outreach discussion easier.
CREATE OR REPLACE TABLE kpi_by_hour AS
SELECT direction,
    CASE
      WHEN clock_minutes(from_local) < 16*60 THEN '11:00-15:59'
      WHEN clock_minutes(from_local) < 20*60 THEN '16:00-19:59'
      ELSE '20:00 onwards'
    END AS time_band,
    MIN(from_local) AS first_time, 
    COUNT(*) AS intervals,
    COUNT(DISTINCT delivery_date) AS delivery_days,
    COUNT(*) FILTER (WHERE bids = 0) AS no_bid_intervals,
    COUNT(*) FILTER (WHERE procured_mwh = 0) AS no_award_intervals,
    SUM(required_mwh) AS required_mwh,
    SUM(offered_mwh) AS offered_mwh,
    SUM(procured_mwh) AS procured_mwh,
    SUM(awarded_cost_gbp) AS awarded_cost_gbp,
    SUM(bids) AS bids,
    SUM(accepted_bids) AS accepted_bids,
    100.0 * COUNT(*) FILTER (WHERE bids = 0) / COUNT(*) AS no_bid_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(required_mwh), 0) AS requirement_coverage_pct,
    100.0 * SUM(procured_mwh) / NULLIF(SUM(offered_mwh), 0) AS offered_awarded_pct,
    SUM(awarded_cost_gbp) / NULLIF(SUM(procured_mwh), 0) AS awarded_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0) AS awarded_intervals,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND has_settlement) AS settled_awarded_intervals,
    COALESCE(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS procured_mwh_settled,
    SUM(settled_mwh) FILTER (WHERE has_settlement) AS settled_mwh,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS awarded_cost_settled_gbp,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement) AS settled_cost_gbp,
    SUM(shortfall_mwh) FILTER (WHERE has_settlement) AS shortfall_mwh,
    100.0 * SUM(settled_mwh) FILTER (WHERE has_settlement)
        / NULLIF(SUM(procured_mwh) FILTER (WHERE has_settlement), 0) AS delivery_pct,
    100.0 * SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(awarded_cost_gbp) FILTER (WHERE has_settlement), 0) AS settled_cost_pct,
    SUM(settled_cost_gbp) FILTER (WHERE has_settlement)
        / NULLIF(SUM(settled_mwh) FILTER (WHERE has_settlement), 0) AS settled_gbp_per_mwh,
    COUNT(*) FILTER (WHERE procured_mwh > 0 AND NOT has_settlement) AS unpublished_awarded_intervals,
    COALESCE(SUM(awarded_cost_gbp) FILTER (WHERE NOT has_settlement), 0) AS unpublished_awarded_cost_gbp
FROM base_interval WHERE regime = '2026'
GROUP BY 1, 2 ORDER BY direction, first_time;

CREATE OR REPLACE TABLE kpi_competition AS
SELECT direction, bidding_providers,
       COUNT(*) AS intervals,
       SUM(required_mwh) AS required_mwh,
       SUM(procured_mwh) AS procured_mwh,
       SUM(awarded_cost_gbp) AS awarded_cost_gbp,
       100.0 * SUM(procured_mwh) / SUM(required_mwh) AS requirement_coverage_pct,
       SUM(awarded_cost_gbp) / NULLIF(SUM(procured_mwh), 0) AS awarded_gbp_per_mwh
FROM base_interval WHERE regime = '2026'
GROUP BY direction, bidding_providers ORDER BY direction, bidding_providers;

CREATE OR REPLACE TABLE kpi_price_bands AS
SELECT f.direction, band_order,
 CASE band_order WHEN 1 THEN 'Up to 100' WHEN 2 THEN 'Over 100 to 200' WHEN 3 THEN 'Over 200 to 300'
      WHEN 4 THEN 'Over 300 to 500' ELSE 'Over 500' END AS price_band_gbp_mwh,
 COUNT(*) AS bids,
 COUNT(*) FILTER (WHERE status='Accepted') AS accepted_bids,
 100.0 * COUNT(*) FILTER (WHERE status='Accepted') / COUNT(*) AS bid_acceptance_pct,
 SUM(bid_mwh) AS offered_mwh,
 SUM(f.awarded_mwh) AS awarded_mwh,
 100.0 * SUM(f.awarded_mwh) / NULLIF(SUM(bid_mwh),0) AS volume_acceptance_pct,
 SUM(f.awarded_cost_gbp) AS awarded_cost_gbp,
 COUNT(DISTINCT f.interval_id) AS intervals
FROM (
 SELECT b.direction, b.interval_id, b.price_gbp_mwh, b.status, b.bid_mwh, b.awarded_mwh, b.awarded_cost_gbp,
   CASE WHEN b.price_gbp_mwh <= 100 THEN 1 WHEN b.price_gbp_mwh <= 200 THEN 2
        WHEN b.price_gbp_mwh <= 300 THEN 3 WHEN b.price_gbp_mwh <= 500 THEN 4 ELSE 5 END AS band_order
 FROM fact_bid b JOIN base_interval i USING(interval_id)
 WHERE b.regime='2026'
) f
GROUP BY 1,2,3 ORDER BY 1,2;

CREATE OR REPLACE TABLE kpi_providers AS
WITH p AS (
 SELECT b.regime, b.provider,
   COUNT(*) AS bids,
   COUNT(*) FILTER (WHERE b.status='Accepted') AS accepted_bids,
   COUNT(DISTINCT b.interval_id) AS bidding_intervals,
   COUNT(DISTINCT b.unit_id) AS units,
   SUM(b.bid_mwh) AS offered_mwh,
   SUM(b.awarded_mwh) AS awarded_mwh,
   SUM(b.awarded_cost_gbp) AS awarded_cost_gbp
 FROM fact_bid b JOIN base_interval i USING(interval_id)
 GROUP BY 1,2
), ranked AS (
 SELECT *,
 ROW_NUMBER() OVER (PARTITION BY regime ORDER BY awarded_mwh DESC, provider) AS provider_rank,
 100.0*accepted_bids/bids AS bid_acceptance_pct,
 100.0*awarded_mwh/NULLIF(offered_mwh,0) AS volume_acceptance_pct,
 awarded_cost_gbp/NULLIF(awarded_mwh,0) AS awarded_gbp_per_mwh,
 100.0*awarded_mwh/NULLIF(SUM(awarded_mwh) OVER(PARTITION BY regime),0) AS awarded_share_pct
 FROM p
)
SELECT *, SUM(awarded_share_pct) OVER(PARTITION BY regime ORDER BY provider_rank ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_share_pct
FROM ranked ORDER BY regime, provider_rank;

CREATE OR REPLACE TABLE kpi_zones AS
SELECT i.event_tag, CAST(b.zone AS INTEGER) AS zone,
 COUNT(*) AS bids,
 COUNT(DISTINCT b.provider) AS bidding_providers,
 COUNT(DISTINCT b.interval_id) AS bidding_intervals,
 SUM(b.bid_mwh) AS offered_mwh,
 SUM(b.awarded_mwh) AS awarded_mwh,
 SUM(b.awarded_cost_gbp) AS awarded_cost_gbp,
 SUM(b.awarded_cost_gbp)/NULLIF(SUM(b.awarded_mwh),0) AS awarded_gbp_per_mwh
FROM fact_bid b JOIN base_interval i USING(interval_id)
WHERE b.regime='2026'
GROUP BY 1,2 ORDER BY 1,2;

CREATE OR REPLACE TABLE kpi_settlement_backlog AS
SELECT regime, month,
 COUNT(*) AS unpublished_awarded_intervals,
 MIN(delivery_date) AS first_date, MAX(delivery_date) AS last_date,
 SUM(procured_mwh) AS procured_mwh,
 SUM(awarded_cost_gbp) AS awarded_cost_gbp
FROM base_interval
WHERE procured_mwh>0 AND NOT has_settlement
GROUP BY 1,2 ORDER BY 2;

-- Sensitivity: remove exact duplicate published rows, keeping the first occurrence.
CREATE OR REPLACE TABLE duplicate_sensitivity AS
WITH duplicate_ids AS (
 SELECT 'archive-' || CAST(_source_row AS VARCHAR) AS bid_id
 FROM (
   SELECT _source_row, ROW_NUMBER() OVER (
      PARTITION BY "Delivery Date", "Registered DFS Participant", "DFS Unit ID", "DFS Volume MW", "From", "To",
        "Service Requirement Type", "Utilisation Price GBP per MWh", "Status",
        "North Scotland", "South and Central Scotland", "North East England", "North West England", "Yorkshire",
        "East Midlands", "West Midlands", "London", "East England", "South East England", "South West England",
        "Southern England", "North Wales Merseyside and Cheshire", "South Wales", "Other", "Total"
      ORDER BY _source_row) AS copy_no
   FROM raw_archive_bids
 ) WHERE copy_no > 1
), live AS (
 SELECT b.* FROM fact_bid b SEMI JOIN base_interval i USING(interval_id)
)
SELECT 'Retained published rows' AS scenario, COUNT(*) AS bids, SUM(bid_mwh) AS offered_mwh,
       SUM(awarded_mwh) AS awarded_mwh, SUM(awarded_cost_gbp) AS awarded_cost_gbp
FROM live
UNION ALL
SELECT 'Removed exact duplicate copies', COUNT(*), SUM(bid_mwh), SUM(awarded_mwh), SUM(awarded_cost_gbp)
FROM live ANTI JOIN duplicate_ids USING(bid_id);
