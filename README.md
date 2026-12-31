# Great Britain Demand Flexibility: Procurement and Settlement Operations

Business analyst case study on Great Britain's Demand Flexibility Service (DFS), through which the National Energy System Operator (NESO) pays for changes in electricity use delivered by suppliers and aggregators. The project reconciles service requirements, provider bids and settlement summaries, identifies where the service attracts little response, and proposes a controlled review process for procurement and settlement teams.

**Author:** Himanshu Raghav ([GitHub: HimanshuRag](https://github.com/HimanshuRag)) · Business Analyst & Operations

## Data source and scope

- **Dataset:** [NESO Demand Flexibility Service](https://www.neso.energy/data-portal/demand-flexibility), downloaded on 31 December 2026. Six files contain **46,122** rows: requirements, bid records and interval summaries for the archive and for 2026.
- **Archive:** 29 November 2024 to 27 March 2026. **2026 publication:** 14 April to 29 December 2026. NESO expanded DFS on 9 April 2026 to include bi-directional and zonal procurement, so the two publications are reported separately ([NESO service description](https://www.neso.energy/industry-information/balancing-services/demand-flexibility-service-dfs)).
- **Licence:** [National Energy SO Open Data Licence v1.0](https://www.neso.energy/data-portal/ngeso-open-licence). Supported by National Energy SO Open Data. See [data attribution](data/reference/ATTRIBUTION.md).
- **Real data, nothing synthetic.** Every analytical figure comes from the downloaded files. The operating processes, review thresholds, targets and proposed pilot are case-study proposals, not NESO policy.
- **Download:** `python scripts/download_data.py`. Raw files are excluded from Git.

## Business problem

A flexibility procurement team publishes a requirement, collects bids from providers, accepts or rejects those bids, and later receives settlement figures. The team needs to know in which periods the market responds, whether awards are concentrated in a few providers, and which settled intervals deserve investigation because settled volume is well below the award. Combining the source files without checking their keys, test flags and missing settlement values gives misleading answers.

The primary audience is a hypothetical buyer-side flexibility operations team. An energy supplier participating as a provider could use the same reporting.

## Key findings

1. **Most procured 2026 flexibility was in downward energy events.** Of **25,521.8 MWh** procured across **2,506** live intervals in the 2026 files, downward energy events accounted for **96.84%**. Upward energy events received no published bids in **186 of 328** intervals (**56.71%**).
2. **Settled volume was less than half of awarded volume in settled 2026 intervals.** For the **710** awarded intervals with settlement, **5,744.9 MWh** settled against **12,712.1 MWh** procured: **45.19%**. The figure for the earlier archive was **64.72%**.
3. **A large share of awarded value has no published settlement.** From October to December 2026, **956** awarded intervals had no published settlement, representing **£3,237,980**, or **59.16%** of 2026 awarded cost. These values must remain unknown rather than being counted as zero delivery.
4. **Awards depend on a few providers.** Infinis Limited received **50.49%** of 2026 procured volume. The top three of **20** awarded providers received **91.55%**.
5. **Reviewing the largest absolute shortfalls captures more shortfall than reviewing the lowest ratios.** With capacity to review 50 of **463** settled awarded intervals in July-September 2026, ranking by gross shortfall captured **32.89%** of shortfall, against **14.91%** when ranking by the lowest delivery ratio.

## Procurement before and after the service change

| Measure | Archive to March 2026 | 2026 from April |
|---|---:|---:|
| Live intervals with a published summary | 1,130 | 2,506 |
| Days with at least one such interval | 190 | 202 |
| Published bid records | 9,920 | 28,609 |
| Intervals with no published bids | 12 (1.06%) | 353 (14.09%) |
| Intervals with no accepted volume | 339 | 840 |
| Offered volume (MWh) | 31,392.3 | 31,124.1 |
| Procured volume (MWh) | 13,491.8 | 25,521.8 |
| Accepted share of offered volume | 42.98% | 82.00% |
| Awarded cost | £2,300,442 | £5,473,439 |
| Awarded cost per procured MWh | £170.51 | £214.46 |
| Procured volume in settled intervals (MWh) | 13,490.8 | 12,712.1 |
| Settled volume (MWh) | 8,731.6 | 5,744.9 |
| Delivery ratio, settled intervals only | 64.72% | 45.19% |
| Settled cost | £1,588,177 | £1,081,975 |

Power values (MW) are converted to energy by multiplying by 0.5 hours; every published interval lasts 30 minutes. Displayed values round halfway cases up (away from zero). Ratios divide sums of numerators by sums of denominators.

![Monthly procurement](outputs/charts/01_monthly_procurement.svg)

Procured volume was **4.23%** of the published required volume in 2026. This ratio is descriptive only: NESO operates DFS partly as an in-merit tool, so the published requirement is not treated here as a contractual obligation to buy the full amount.

![Monthly delivery](outputs/charts/02_monthly_delivery.svg)

The difference between the two publications is not a controlled before-and-after comparison. The service design, directions, provider population and settlement coverage all changed. Almost all settled 2026 volume comes from downward energy events.

## Participation by direction, time and zone

| 2026 segment | Intervals | No published bids | Offered MWh | Procured MWh | Awarded cost | Awarded £/MWh |
|---|---:|---:|---:|---:|---:|---:|
| Downwards / Energy | 1,520 | 7.63% | 29,558.8 | 24,716.2 | £5,281,812 | £213.70 |
| Downwards / System | 152 | 5.26% | 689.7 | 632.4 | £180,242 | £285.01 |
| Upwards / Energy | 328 | 56.71% | 148.7 | 2.3 | £62 | £27.75 |
| Upwards / System | 506 | 8.50% | 727.0 | 170.9 | £11,322 | £66.25 |

![Direction and participation](outputs/charts/03_direction_and_participation.svg)

Direction and event tag retain NESO's published labels. The archive does not publish these fields.

Among 2026 System-tagged intervals, Zone 12 received the largest awarded volume: **632.4 MWh**, or **78.73%** of **803.3 MWh**. All zone-level results are in [kpi_zones.csv](outputs/tables/kpi_zones.csv).

## Provider concentration

| Provider | 2026 procured MWh | Share | Accepted share of provider's offered volume | Awarded £/MWh |
|---|---:|---:|---:|---:|
| INFINIS LIMITED | 12,885.7 | 50.49% | 89.09% | £202.27 |
| OCTOPUS ENERGY LIMITED | 7,917.5 | 31.02% | 75.94% | £233.49 |
| HILDEBRAND TECHNOLOGY LIMITED | 2,563.3 | 10.04% | 84.68% | £208.50 |
| EQUIWATT LIMITED | 591.9 | 2.32% | 65.42% | £223.82 |
| ENGIE POWER LIMITED | 524.2 | 2.05% | 82.44% | £238.37 |

![Provider concentration](outputs/charts/04_provider_concentration.svg)

The Herfindahl-Hirschman index, the sum of squared percentage shares, was **3,626** in 2026 and **4,043** in the archive. Concentration eased slightly but remained high. Provider names are trimmed and upper-cased; no corporate groups are inferred.

## Settlement and review priorities

| Local start time | Period | Settled awarded intervals | Procured MWh | Settled MWh | Delivery ratio |
|---|---:|---:|---:|---:|---:|
| 11:00-15:59 | Apr-Jun 2026 | 1 | 2.2 | -1.34 | -62.33% |
| 16:00-19:59 | Apr-Jun 2026 | 149 | 2,816.1 | 992.42 | 35.24% |
| 16:00-19:59 | Jul-Sep 2026 | 274 | 6,281.7 | 3,451.35 | 54.94% |
| 20:00 onwards | Apr-Jun 2026 | 87 | 1,162.3 | 357.48 | 30.76% |
| 20:00 onwards | Jul-Sep 2026 | 189 | 2,449.4 | 944.79 | 38.57% |

![Delivery by time](outputs/charts/06_delivery_by_time.svg)

This table covers downward energy events with published settlement. In both periods, intervals starting at 20:00 or later had a lower delivery ratio than those starting between 16:00 and 19:59. The early-afternoon April-June row contains only one interval and is not a basis for action.

The following comparison allocates a fixed review capacity across the **463** settled awarded intervals from 1 July to 30 September 2026. Their combined gross shortfall was **4,355.9 MWh**. Gross shortfall adds each interval's shortfall without letting over-delivery in another interval cancel it.

| Review ranking | 25 reviews | 50 reviews | 100 reviews |
|---|---:|---:|---:|
| Largest gross shortfall | 19.62% | 32.89% | 54.97% |
| Largest procured volume | 9.29% | 21.04% | 43.63% |
| Largest awarded cost | 8.52% | 21.55% | 40.52% |
| Lowest delivery ratio | 5.61% | 14.91% | 40.45% |

![Settlement review priorities](outputs/charts/05_settlement_review_priorities.svg)

This is a retrospective comparison of review rules, not a forecast. Ranking by gross shortfall uses the settled result, which is available when a settlement review starts. Ranking by procured volume or awarded cost is also possible before settlement. None of these rules identifies the cause of a shortfall.

### Proposed worklists

- [Settlement review worklist](outputs/tables/proposed_settlement_worklist.csv): the **50** downward energy intervals with the largest gross shortfall in July-September 2026, covering **1,432.5 MWh**. These are review requests, not findings of provider misconduct.
- [Market participation worklist](outputs/tables/proposed_market_worklist.csv): direction, event tag and time bands for September-November 2026, ordered by the number of intervals without an award.

| Priority | Segment | Local start time | Intervals | No award | No-award rate | Proposed action |
|---:|---|---|---:|---:|---:|---|
| 1 | Upwards / System | 16:00-19:59 | 132 | 108 | 81.82% | Review unawarded bids, prices and zonal eligibility |
| 2 | Upwards / System | 11:00-15:59 | 154 | 94 | 61.04% | Review unawarded bids, prices and zonal eligibility |
| 3 | Upwards / System | 20:00 onwards | 86 | 64 | 74.42% | Review unawarded bids, prices and zonal eligibility |
| 4 | Downwards / Energy | 16:00-19:59 | 504 | 23 | 4.56% | Monitor participation and delivery |
| 5 | Downwards / Energy | 20:00 onwards | 228 | 15 | 6.58% | Monitor participation and delivery |

### Unpublished settlement

| Month | Publication | Awarded intervals without published settlement | Procured MWh | Awarded cost |
|---|---|---:|---:|---:|
| 2025-06 | archive | 2 | 1.0 | £117.50 |
| 2026-10 | 2026 | 302 | 3,561.1 | £736,529.99 |
| 2026-11 | 2026 | 396 | 5,222.5 | £1,364,234.05 |
| 2026-12 | 2026 | 258 | 4,026.1 | £1,137,215.91 |

## Recommendations

1. **Report participation, delivery and settlement completeness separately.** Show each direction and event tag, and show unpublished settlement beside delivery KPIs.
2. **Give upward events a dedicated provider recruitment review.** Investigate eligibility, zonal limits and prices for intervals that repeatedly receive no award before changing requirements.
3. **Review settled intervals by absolute shortfall.** Start with a proposed capacity of 50 intervals per quarter, with particular attention to downward events starting from 20:00.
4. **Agree reconciliation controls between procurement and finance.** Exclude tests using both source labels, reconcile accepted bids to the published summary, and block dashboard refresh if critical checks fail.
5. **Develop a provider diversification plan.** Ask prospective providers about barriers in periods with little response, and monitor the share of the top three providers.

## Proposed pilot

Test pre-event reminders to participating providers for downward energy events, randomising whole delivery days to reminder or control. Across **84** observed days, the standard deviation of daily delivery ratios was **34.5 percentage points**. A two-sided test at 5% significance and 80% power would need about **187 days per arm** to detect a 10-point difference, or **83 days per arm** for a 15-point difference ([pilot_sample_size.csv](outputs/tables/pilot_sample_size.csv)).

This design is unlikely to be practical: at an assumed four event days per week, it would take **94 weeks** for the 10-point design. A future pilot should use provider-level data and a pre-registered analysis that accounts for event size. Recalculate the sample size with that data before choosing a design.

## Data-quality audit

| Check | Severity | Result | Treatment |
|---|---|---:|---|
| duplicate requirement intervals | critical | 0 | Stop if nonzero. |
| duplicate summary intervals | critical | 0 | Stop if nonzero. |
| invalid requirement date, time or volume | critical | 0 | Every interval must be 30 minutes. |
| invalid bid values or status | critical | 0 | Stop if nonzero. |
| summary rows without a requirement | critical | 0 | Stop if nonzero. |
| bids without a requirement | critical | 0 | Stop if nonzero. |
| bid dates or local times disagree with requirement | critical | 0 | Stop if nonzero. |
| summary dates, times or required volumes disagree | critical | 0 | Stop if nonzero. |
| awarded bid volume differs from summary | critical | 0 | Stop if difference exceeds 0.001 MWh. |
| awarded bid cost differs from summary | critical | 0 | Allow up to GBP 0.011 for published rounding. |
| only one of two settlement fields missing | critical | 0 | Stop if nonzero. |
| duplicate bid identifiers | critical | 0 | Stop if nonzero. |
| bid or summary type differs across bid and summary | critical | 0 | Stop if nonzero. |
| requirement dates written with hyphens | warning | 186 | Parsed as day-month-year; retained. |
| exact duplicate bid copies retained | warning | 4 | Retained: the publisher provides no unique bid identifier. Sensitivity table shows the effect of removing them. |
| requirements without a summary | warning | 2 | Kept in the warehouse; excluded from procurement and settlement KPI denominators; not treated as zero. |
| bids on requirements without a summary | warning | 30 | Excluded from live KPI fact tables together with the parent interval. |
| test classification differs between requirement and summary | warning | 6 | Exclude the interval if either source marks it as Test. |
| test intervals excluded | info | 12 | Excluded from all live KPIs. |
| test bids excluded | info | 265 | Excluded from all live KPIs. |
| live intervals with no published bids | info | 365 | Retained as intervals with no published bidding response. |
| live procured intervals with unpublished settlement | warning | 958 | Excluded from delivery ratios; tracked separately by value and month. |
| live procured intervals with negative settlement volume | warning | 44 | Retained as published; flagged for settlement review. |
| live procured intervals settling above procured volume | info | 173 | Retained; over-delivery does not reduce the gross shortfall measure. |
| archive bids whose regional breakdown differs | warning | 422 | Use the main bid volume, which reconciles to accepted totals; do not use archive regional columns for KPIs. |

Every critical check passed. Awarded bid volume and cost reconcile to the published summaries for every interval with a summary. The four exact duplicate bid copies were rejected archive bids. Removing them reduces offered volume across both publications by **6.5 MWh** and does not change procured volume ([sensitivity table](outputs/tables/duplicate_sensitivity.csv)). They are retained because the files contain no unique bid identifier.

The two requirements without a summary were on 17 January 2025. Their **30** bid records are excluded from KPI outputs. Full check details: [dq_checks.csv](outputs/tables/dq_checks.csv).

## Business analysis and dashboard documents

| Document | Contents |
|---|---|
| [KPI definitions](docs/kpi_definitions.md) | Formulas, grain, owners and interpretation |
| [BRD, user stories and UAT](docs/brd_user_stories_uat.md) | Business requirements, user stories, acceptance criteria and traceability |
| [Process map and Power Automate spec](docs/process_map_automation.md) | As-is and to-be swimlanes, automation flows and controls |
| [BPMN 2.0 model](docs/to_be_flexibility_review.bpmn) | Editable to-be process with diagram layout |
| [Dashboard specification](docs/dashboard_spec.md) | Power BI star schema, DAX measures and Tableau notes |

## How to reproduce

Run from the repository root with Python 3.10 or later:

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python scripts/download_data.py
python scripts/run_pipeline.py
python -m pytest tests -v
```

NESO overwrites the current files as new events and settlements are published. The downloader verifies SHA-256 checksums against [the source manifest](data/reference/source_manifest.json) and stops if the publisher's files differ from the 31 December 2026 snapshot. Derived tables, charts and BI extracts from that snapshot remain in the repository.

Inspect a result with:

```bash
python -c "import duckdb; c=duckdb.connect('outputs/demand_flexibility.duckdb', read_only=True); print(c.execute('SELECT * FROM kpi_by_segment').df())"
```

## Repository structure

```text
data/reference/     Source manifest and attribution
scripts/            Download and analysis pipeline
sql/                Staging and data quality, KPIs, review prioritisation
docs/               KPI definitions, requirements, process map, BPMN and dashboard specification
outputs/tables/     Generated analysis tables and pipeline summary
outputs/charts/     SVG charts
outputs/bi/         Star-schema extracts for Power BI or Tableau
tests/              Independent data reconciliation, pipeline and documentation checks
```

## Limitations

- Settlement is published only at interval level. Provider-level delivery cannot be measured, so the settlement worklist does not assign responsibility to individual providers.
- Differences between procured and settled volume may reflect measurement, baselines or contractual rules that are not visible in these files.
- The data does not record why a bid was rejected, including zonal restrictions. Price and acceptance patterns are descriptive.
- Published required volumes may exceed what NESO actually intends to buy; coverage is not treated as a service-level failure.
- No customer-level data, implementation costs or system benefits are available. The project does not estimate financial savings.
- This is an independent portfolio analysis and is not affiliated with or endorsed by NESO.
