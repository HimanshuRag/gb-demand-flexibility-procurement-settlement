-- Harmonise the archive (through March 2026) and 2026 publication schemas.
-- All six raw tables are loaded as VARCHAR columns by scripts/run_pipeline.py.
CREATE OR REPLACE MACRO parse_day(x) AS CAST(TRY_STRPTIME(REPLACE(TRIM(x), '-', '/'), '%d/%m/%Y') AS DATE);
CREATE OR REPLACE MACRO num(x) AS TRY_CAST(NULLIF(TRIM(x), '') AS DOUBLE);
CREATE OR REPLACE MACRO clock_minutes(x) AS
    TRY_CAST(SPLIT_PART(x, ':', 1) AS INTEGER) * 60 + TRY_CAST(SPLIT_PART(x, ':', 2) AS INTEGER);

CREATE OR REPLACE TABLE stg_requirements AS
SELECT
    'archive-' || STRFTIME(parse_day("Delivery Date"), '%Y%m%d') || '-' || REPLACE("From", ':', '') AS interval_id,
    'archive' AS regime, CAST(NULL AS VARCHAR) AS event_id,
    parse_day("Delivery Date") AS delivery_date, "From" AS from_local, "To" AS to_local,
    'Not published' AS direction, 'Not published' AS event_tag,
    "Service Requirement Type" AS requirement_type,
    num("Service Requirement MW") AS required_mw,
    num("Guaranteed Acceptance Price GBP per MWh") AS guaranteed_price,
    "Participant Bids Eligible" AS eligible_participants,
    "Delivery Date" LIKE '%-%' AS hyphenated_date
FROM raw_archive_requirements
UNION ALL
SELECT
    '2026-' || "Event ID" || '-' || REPLACE("From_UTC", ':', ''),
    '2026', "Event ID",
    parse_day("Delivery Date"), "From_Local", "To_Local",
    "Event Type", "Event Tag", "Service Requirement Type",
    num("Service Requirement MW"), num("Guaranteed Acceptance Price GBP per MWh"),
    "Participant Bids Eligible", "Delivery Date" LIKE '%-%'
FROM raw_2026_requirements;

CREATE OR REPLACE TABLE stg_summary AS
SELECT
    'archive-' || STRFTIME(parse_day("Delivery Date"), '%Y%m%d') || '-' || REPLACE("From", ':', '') AS interval_id,
    'archive' AS regime, parse_day("Delivery Date") AS delivery_date, "From" AS from_local,
    "Service Requirement Type" AS summary_type,
    num("Service Requirement MW") AS summary_required_mw,
    num("DFS Procured MW") AS procured_mw,
    num("DFS Provider Bids Accepted Total Cost GBP") AS awarded_cost_gbp,
    num("Settled Volume MW") AS settled_mw,
    num("Settled Cost GBP") AS settled_cost_gbp
FROM raw_archive_summary
UNION ALL
SELECT
    '2026-' || "Event ID" || '-' || REPLACE("From_UTC", ':', ''),
    '2026', parse_day("Delivery Date"), "From_Local",
    "Service Requirement Type", num("Service Requirement MW"), num("DFS Procured MW"),
    num("DFS Provider Bids Accepted Total Cost GBP"), num("Settled Volume MW"), num("Settled Cost GBP")
FROM raw_2026_summary;

CREATE OR REPLACE TABLE stg_bids AS
WITH united AS (
    SELECT
        'archive-' || STRFTIME(parse_day("Delivery Date"), '%Y%m%d') || '-' || REPLACE("From", ':', '') AS interval_id,
        'archive' AS regime, parse_day("Delivery Date") AS delivery_date, "From" AS from_local,
        "Service Requirement Type" AS bid_type,
        TRIM("Registered DFS Participant") AS provider_published,
        "DFS Unit ID" AS unit_id, CAST(NULL AS VARCHAR) AS zone,
        num("DFS Volume MW") AS bid_mw,
        num("Utilisation Price GBP per MWh") AS price_gbp_mwh,
        "Status" AS status, _source_row
    FROM raw_archive_bids
    UNION ALL
    SELECT
        '2026-' || "Event ID" || '-' || REPLACE("From_UTC", ':', ''),
        '2026', parse_day("Delivery Date"), "From_Local",
        "Service Requirement Type", TRIM("Registered DFS Participant"),
        "DFS Unit ID", "Zone", num("DFS Procured MW"),
        num("Utilisation Price GBP per MWh"), "Status", _source_row
    FROM raw_2026_bids
)
SELECT *,
    UPPER(provider_published) AS provider,
    regime || '-' || CAST(_source_row AS VARCHAR) AS bid_id,
    bid_mw * 0.5 AS bid_mwh,
    CASE WHEN status = 'Accepted' THEN bid_mw * 0.5 ELSE 0 END AS awarded_mwh,
    CASE WHEN status = 'Accepted' THEN bid_mw * 0.5 * price_gbp_mwh ELSE 0 END AS awarded_cost_gbp
FROM united;

-- One row per published requirement interval. Bids are aggregated before joining.
CREATE OR REPLACE TABLE fact_interval_all AS
WITH bid_agg AS (
    SELECT interval_id, COUNT(*) AS bids,
           COUNT(DISTINCT provider) AS bidding_providers,
           COUNT(DISTINCT provider) FILTER (WHERE status = 'Accepted') AS awarded_providers,
           COUNT(*) FILTER (WHERE status = 'Accepted') AS accepted_bids,
           SUM(bid_mwh) AS offered_mwh,
           SUM(awarded_mwh) AS bid_awarded_mwh,
           SUM(awarded_cost_gbp) AS bid_awarded_cost_gbp
    FROM stg_bids GROUP BY interval_id
), joined AS (
    SELECT r.*,
        s.interval_id IS NOT NULL AS has_summary,
        s.summary_type,
        (r.requirement_type = 'Test' OR COALESCE(s.summary_type, '') = 'Test') AS is_test,
        s.procured_mw * 0.5 AS procured_mwh,
        s.awarded_cost_gbp,
        s.settled_mw * 0.5 AS settled_mwh,
        s.settled_cost_gbp,
        COALESCE(b.bids, 0) AS bids,
        COALESCE(b.bidding_providers, 0) AS bidding_providers,
        COALESCE(b.awarded_providers, 0) AS awarded_providers,
        COALESCE(b.accepted_bids, 0) AS accepted_bids,
        COALESCE(b.offered_mwh, 0) AS offered_mwh,
        COALESCE(b.bid_awarded_mwh, 0) AS bid_awarded_mwh,
        COALESCE(b.bid_awarded_cost_gbp, 0) AS bid_awarded_cost_gbp
    FROM stg_requirements r
    LEFT JOIN stg_summary s USING (interval_id)
    LEFT JOIN bid_agg b USING (interval_id)
)
SELECT * EXCLUDE (eligible_participants),
    CASE WHEN COALESCE(TRIM(eligible_participants), '') = '' THEN 0 ELSE LEN(STRING_SPLIT(eligible_participants, ',')) END AS eligible_participant_count,
    STRFTIME(delivery_date, '%Y-%m') AS month,
    required_mw * 0.5 AS required_mwh,
    (settled_mwh IS NOT NULL AND settled_cost_gbp IS NOT NULL) AS has_settlement,
    CASE WHEN settled_mwh IS NOT NULL THEN GREATEST(procured_mwh - settled_mwh, 0) END AS shortfall_mwh,
    CASE
        WHEN requirement_type = 'Test' OR COALESCE(summary_type, '') = 'Test' THEN 'Excluded test'
        WHEN summary_type IS NULL THEN 'Summary missing'
        WHEN settled_mwh IS NULL OR settled_cost_gbp IS NULL THEN 'Settlement not published'
        WHEN procured_mwh = 0 THEN 'Settled: no award'
        ELSE 'Settled: awarded'
    END AS settlement_status
FROM joined;

CREATE OR REPLACE TABLE fact_interval AS
SELECT * FROM fact_interval_all WHERE NOT is_test;

CREATE OR REPLACE TABLE fact_bid AS
SELECT b.*, i.delivery_date AS interval_date, i.month, i.direction, i.event_tag, i.event_id
FROM stg_bids b JOIN fact_interval i USING (interval_id);

CREATE OR REPLACE TABLE dq_checks AS
WITH checks(check_name, severity, result, treatment) AS (
    VALUES
    ('duplicate requirement intervals', 'critical', (SELECT COUNT(*) - COUNT(DISTINCT interval_id) FROM stg_requirements), 'Stop if nonzero.'),
    ('duplicate summary intervals', 'critical', (SELECT COUNT(*) - COUNT(DISTINCT interval_id) FROM stg_summary), 'Stop if nonzero.'),
    ('invalid requirement date, time or volume', 'critical',
        (SELECT COUNT(*) FROM stg_requirements WHERE delivery_date IS NULL OR interval_id IS NULL OR required_mw IS NULL OR required_mw < 0
         OR clock_minutes(to_local) - clock_minutes(from_local) IS DISTINCT FROM 30), 'Every interval must be 30 minutes.'),
    ('invalid bid values or status', 'critical',
        (SELECT COUNT(*) FROM stg_bids WHERE delivery_date IS NULL OR bid_mw IS NULL OR bid_mw < 0 OR price_gbp_mwh IS NULL
         OR provider IS NULL OR status IS NULL OR status NOT IN ('Accepted','Rejected')), 'Stop if nonzero.'),
    ('summary rows without a requirement', 'critical',
        (SELECT COUNT(*) FROM stg_summary s ANTI JOIN stg_requirements r USING (interval_id)), 'Stop if nonzero.'),
    ('bids without a requirement', 'critical',
        (SELECT COUNT(*) FROM stg_bids b ANTI JOIN stg_requirements r USING (interval_id)), 'Stop if nonzero.'),
    ('bid dates or local times disagree with requirement', 'critical',
        (SELECT COUNT(*) FROM stg_bids b JOIN stg_requirements r USING (interval_id)
         WHERE b.delivery_date IS DISTINCT FROM r.delivery_date OR b.from_local IS DISTINCT FROM r.from_local), 'Stop if nonzero.'),
    ('summary dates, times or required volumes disagree', 'critical',
        (SELECT COUNT(*) FROM stg_summary s JOIN stg_requirements r USING (interval_id)
         WHERE s.delivery_date IS DISTINCT FROM r.delivery_date OR s.from_local IS DISTINCT FROM r.from_local
            OR s.summary_required_mw IS DISTINCT FROM r.required_mw), 'Stop if nonzero.'),
    ('awarded bid volume differs from summary', 'critical',
        (SELECT COUNT(*) FROM fact_interval_all WHERE has_summary AND ABS(procured_mwh - bid_awarded_mwh) > 0.001), 'Stop if difference exceeds 0.001 MWh.'),
    ('awarded bid cost differs from summary', 'critical',
        (SELECT COUNT(*) FROM fact_interval_all WHERE has_summary AND ABS(awarded_cost_gbp - bid_awarded_cost_gbp) > 0.011), 'Allow up to GBP 0.011 for published rounding.'),
    ('only one of two settlement fields missing', 'critical',
        (SELECT COUNT(*) FROM stg_summary WHERE (settled_mw IS NULL) <> (settled_cost_gbp IS NULL)), 'Stop if nonzero.'),
    ('duplicate bid identifiers', 'critical',
        (SELECT COUNT(*) - COUNT(DISTINCT bid_id) FROM stg_bids), 'Stop if nonzero.'),
    ('bid or summary type differs across bid and summary', 'critical',
        (SELECT COUNT(*) FROM stg_bids b JOIN stg_summary s USING (interval_id) WHERE b.bid_type IS DISTINCT FROM s.summary_type), 'Stop if nonzero.'),
    ('requirement dates written with hyphens', 'warning',
        (SELECT COUNT(*) FROM stg_requirements WHERE hyphenated_date), 'Parsed as day-month-year; retained.'),
    ('exact duplicate bid copies retained', 'warning',
        (SELECT COUNT(*) - (SELECT COUNT(*) FROM (SELECT DISTINCT * EXCLUDE (_source_row) FROM raw_archive_bids))
         FROM raw_archive_bids)
        + (SELECT COUNT(*) - (SELECT COUNT(*) FROM (SELECT DISTINCT * EXCLUDE (_source_row) FROM raw_2026_bids)) FROM raw_2026_bids),
        'Retained: the publisher provides no unique bid identifier. Sensitivity table shows the effect of removing them.'),
    ('requirements without a summary', 'warning',
        (SELECT COUNT(*) FROM fact_interval_all WHERE NOT has_summary), 'Kept in the warehouse; excluded from procurement and settlement KPI denominators; not treated as zero.'),
    ('bids on requirements without a summary', 'warning',
        (SELECT COUNT(*) FROM stg_bids b JOIN fact_interval_all i USING(interval_id) WHERE NOT i.has_summary), 'Excluded from live KPI fact tables together with the parent interval.'),
    ('test classification differs between requirement and summary', 'warning',
        (SELECT COUNT(*) FROM fact_interval_all WHERE has_summary AND requirement_type <> summary_type), 'Exclude the interval if either source marks it as Test.'),
    ('test intervals excluded', 'info',
        (SELECT COUNT(*) FROM fact_interval_all WHERE is_test), 'Excluded from all live KPIs.'),
    ('test bids excluded', 'info',
        (SELECT COUNT(*) FROM stg_bids b JOIN fact_interval_all i USING(interval_id) WHERE i.is_test), 'Excluded from all live KPIs.'),
    ('live intervals with no published bids', 'info',
        (SELECT COUNT(*) FROM fact_interval WHERE has_summary AND bids = 0), 'Retained as intervals with no published bidding response.'),
    ('live procured intervals with unpublished settlement', 'warning',
        (SELECT COUNT(*) FROM fact_interval WHERE procured_mwh > 0 AND NOT has_settlement), 'Excluded from delivery ratios; tracked separately by value and month.'),
    ('live procured intervals with negative settlement volume', 'warning',
        (SELECT COUNT(*) FROM fact_interval WHERE procured_mwh > 0 AND settled_mwh < 0), 'Retained as published; flagged for settlement review.'),
    ('live procured intervals settling above procured volume', 'info',
        (SELECT COUNT(*) FROM fact_interval WHERE procured_mwh > 0 AND settled_mwh > procured_mwh + 0.000001), 'Retained; over-delivery does not reduce the gross shortfall measure.'),
    ('archive bids whose regional breakdown differs', 'warning',
        (SELECT COUNT(*) FROM archive_region_check WHERE ABS(region_sum - total_mw) > 0.001 OR ABS(total_mw - bid_mw) > 0.001),
        'Use the main bid volume, which reconciles to accepted totals; do not use archive regional columns for KPIs.')
)
SELECT * FROM checks;
