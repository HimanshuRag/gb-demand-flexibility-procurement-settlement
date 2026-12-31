-- Review prioritisation and proposed worklists. Thresholds are proposals for this case study.

-- Retrospective review comparison: July-September 2026 settled, awarded live intervals.
-- Two selection rules use only information available at award time; hindsight is an upper benchmark.
CREATE OR REPLACE TABLE review_holdout AS
SELECT * FROM base_interval
WHERE regime='2026' AND delivery_date BETWEEN DATE '2026-07-01' AND DATE '2026-09-30'
  AND procured_mwh>0 AND has_settlement;

CREATE OR REPLACE TABLE kpi_review_evaluation AS
WITH ranked AS (
 SELECT *,
  ROW_NUMBER() OVER(ORDER BY procured_mwh DESC, interval_id) AS volume_rank,
  ROW_NUMBER() OVER(ORDER BY awarded_cost_gbp DESC, interval_id) AS cost_rank,
  ROW_NUMBER() OVER(ORDER BY shortfall_mwh DESC, interval_id) AS shortfall_rank,
  ROW_NUMBER() OVER(ORDER BY settled_mwh / procured_mwh ASC, interval_id) AS ratio_rank
 FROM review_holdout
), candidates AS (
 SELECT 'Largest procured volume' AS strategy, volume_rank AS rank_no, * FROM ranked
 UNION ALL SELECT 'Largest awarded cost', cost_rank, * FROM ranked
 UNION ALL SELECT 'Lowest delivery ratio', ratio_rank, * FROM ranked
 UNION ALL SELECT 'Largest gross shortfall', shortfall_rank, * FROM ranked
), capacities AS (SELECT UNNEST([25,50,100]) AS review_capacity)
SELECT c.strategy, k.review_capacity,
 COUNT(*) AS reviewed_intervals,
 SUM(c.shortfall_mwh) AS captured_shortfall_mwh,
 100.0*SUM(c.shortfall_mwh)/(SELECT SUM(shortfall_mwh) FROM review_holdout) AS captured_shortfall_pct,
 SUM(c.procured_mwh) AS reviewed_procured_mwh
FROM candidates c CROSS JOIN capacities k
WHERE c.rank_no <= k.review_capacity
GROUP BY c.strategy,k.review_capacity
ORDER BY k.review_capacity,c.strategy;

-- Learn delivery by time band on April-June, then compare with July-September.
CREATE OR REPLACE TABLE kpi_delivery_persistence AS
WITH x AS (
 SELECT CASE WHEN delivery_date < DATE '2026-07-01' THEN '1 Apr-Jun 2026' ELSE '2 Jul-Sep 2026' END AS period,
   CASE WHEN clock_minutes(from_local)<16*60 THEN '11:00-15:59'
        WHEN clock_minutes(from_local)<20*60 THEN '16:00-19:59'
        ELSE '20:00 onwards' END AS time_band,
   *
 FROM base_interval
 WHERE regime='2026' AND direction='Downwards' AND event_tag='Energy'
   AND delivery_date < DATE '2026-10-01' AND procured_mwh>0 AND has_settlement
)
SELECT time_band,period,COUNT(*) AS intervals,
 SUM(procured_mwh) AS procured_mwh,SUM(settled_mwh) AS settled_mwh,
 100.0*SUM(settled_mwh)/NULLIF(SUM(procured_mwh),0) AS delivery_pct,
 SUM(shortfall_mwh) AS shortfall_mwh
FROM x GROUP BY time_band,period ORDER BY time_band,period;

-- Latest published settled quarter: top 50 downward energy intervals by gross shortfall.
CREATE OR REPLACE TABLE proposed_settlement_worklist AS
SELECT ROW_NUMBER() OVER(ORDER BY shortfall_mwh DESC,interval_id) AS priority,
 interval_id,event_id,delivery_date,from_local,to_local,direction,event_tag,
 procured_mwh,settled_mwh,shortfall_mwh,
 100.0*settled_mwh/procured_mwh AS delivery_pct,
 awarded_cost_gbp,settled_cost_gbp,
 bidding_providers,awarded_providers,
 'Review baseline, metering and provider evidence' AS proposed_action
FROM review_holdout
WHERE direction='Downwards' AND event_tag='Energy'
QUALIFY ROW_NUMBER() OVER(ORDER BY shortfall_mwh DESC,interval_id) <= 50
ORDER BY priority;

-- Latest complete quarter for outreach: October-December is partial, so use September-November 2026.
CREATE OR REPLACE TABLE proposed_market_worklist AS
WITH x AS (
 SELECT direction,event_tag,
   CASE WHEN clock_minutes(from_local)<16*60 THEN '11:00-15:59'
        WHEN clock_minutes(from_local)<20*60 THEN '16:00-19:59'
        ELSE '20:00 onwards' END AS time_band,
   COUNT(*) AS intervals,
   COUNT(*) FILTER(WHERE bids=0) AS no_bid_intervals,
   COUNT(*) FILTER(WHERE procured_mwh=0) AS no_award_intervals,
   COUNT(*) FILTER(WHERE bidding_providers=1) AS single_provider_intervals,
   SUM(procured_mwh) AS procured_mwh,
   SUM(offered_mwh) AS offered_mwh,
   AVG(bidding_providers) AS avg_bidding_providers
 FROM base_interval
 WHERE regime='2026' AND delivery_date BETWEEN DATE '2026-09-01' AND DATE '2026-11-30'
 GROUP BY 1,2,3
)
SELECT ROW_NUMBER() OVER(ORDER BY no_award_intervals DESC,direction,event_tag,time_band) AS priority,
 *,
 100.0*no_award_intervals/intervals AS no_award_pct,
 CASE
   WHEN 1.0*no_bid_intervals/intervals >= 0.20 THEN 'Recruit providers for this direction and time'
   WHEN 1.0*no_award_intervals/intervals >= 0.50 THEN 'Review unawarded bids, prices and zonal eligibility'
   ELSE 'Monitor participation and delivery'
 END AS proposed_action
FROM x ORDER BY priority;
