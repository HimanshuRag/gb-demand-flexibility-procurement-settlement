# Business requirements, user stories and UAT

Status: proposed design. The public data does not describe NESO's internal workflow. All requirements below are proposals for a buyer-side flexibility operations team.

## Objective and scope

**Objective:** provide one reconciled monthly view from published requirement to awarded bid and settlement, and create prioritised, auditable reviews for procurement and settlement teams.

**In scope:** ingestion of the two publication schemas, data-quality controls, procurement and settlement KPIs, provider concentration, review worklists, case tracking and a proposed reminder pilot.

**Out of scope:** executing auctions, changing payments to providers, customer billing, household-level metering and forecasting electricity demand.

| Stakeholder | Interest |
|---|---|
| Procurement Manager | Whether published requirements attract and secure flexibility |
| Provider Engagement Manager | Which directions, times and zones need more provider participation |
| Settlement Manager | Prioritised investigation of differences between awarded and settled volume |
| Finance Controller | Reconciled awarded and settled costs; completeness of published settlement |
| Data / BI Analyst | Reliable ingestion, lineage and dashboard definitions |
| Flexibility providers | Clear requests for evidence and consistent communication |

## Business requirements

| ID | Requirement | Priority |
|---|---|---|
| BR01 | Load requirement, bid and summary files, verify checksum, schema and row count, and stop on critical data-quality failures. | Must |
| BR02 | Harmonise archive and 2026 schemas, parse both day-first date formats and convert half-hour MW to MWh. | Must |
| BR03 | Exclude an interval from live KPIs if either source marks it as a test. | Must |
| BR04 | Reconcile accepted bid volume and cost to each published interval summary. | Must |
| BR05 | Report participation, procurement and price KPIs by month, direction, event tag, time band and provider. | Must |
| BR06 | Keep unpublished settlement distinct from zero and report its awarded value separately. | Must |
| BR07 | Generate a settlement review list ranked by gross shortfall, with a proposed limit of 50 intervals per quarter. | Must |
| BR08 | Generate a market participation worklist and assign proposed follow-up actions. | Should |
| BR09 | Create one review case per interval and review cycle, record approval, outcome and reason, and prevent duplicates. | Must |
| BR10 | Support a documented randomised pilot with stored assignments and guardrail metrics. | Could |
| BR11 | Preserve lineage to the source snapshot and restrict access to case-review notes. | Must |

**Non-functional requirements:** no household or individual customer data; reruns are idempotent; the pipeline finishes within 30 minutes of the scheduled start; KPI definitions and thresholds are versioned; dashboard and workflow changes are approved by the Procurement Manager and Finance Controller.

**Risks:** source URLs or schemas change; settlement is published later than awards; analysts compare archive and 2026 figures as if the service were unchanged; reviewing only large intervals misses smaller systemic issues. Mitigations: schema checks and release ownership, separate unpublished-settlement reporting, a mandatory publication filter, and a small monthly sample of lower-ranked intervals.

## User stories and acceptance criteria

| ID | User story | Acceptance criteria | Requirements |
|---|---|---|---|
| US01 | As a Data Analyst, I want to load both publication schemas so that I can maintain one reporting history. | All six files load; both slash and hyphen dates parse day-first; a changed checksum stops the run. | BR01, BR02, BR11 |
| US02 | As a Finance Controller, I want accepted bids reconciled to summaries so that I can sign off awarded cost. | Every interval with a summary differs by no more than 0.001 MWh and £0.011; the dashboard does not refresh after a critical failure. | BR01, BR04 |
| US03 | As a Procurement Manager, I want test events excluded so that live performance is not distorted. | No interval marked Test in either source appears in live KPIs. | BR03 |
| US04 | As a Settlement Manager, I want unpublished settlement shown separately so that delivery is not understated. | Blank settlement remains blank in BI; delivery uses only intervals with published settlement. | BR06 |
| US05 | As a Provider Engagement Manager, I want participation by direction and time so that I can target recruitment. | Filters show intervals, no-bid rate, offered volume, procured volume and weighted price. | BR05, BR08 |
| US06 | As a Settlement Manager, I want a ranked review list so that limited review time covers the largest shortfalls. | The list is sorted by gross shortfall descending, with a stable tie-breaker; a review never attributes interval settlement to an individual provider. | BR07 |
| US07 | As a Procurement Manager, I want to approve or reject review cases so that only justified cases reach providers. | Rejection or override requires a reason; only approved cases create provider-facing drafts; a person sends any external message. | BR09, BR11 |
| US08 | As a Settlement Manager, I want repeated workflow runs to avoid duplicate cases. | The same interval and review cycle create at most one case. | BR09 |
| US09 | As a Finance Controller, I want follow-up on unpublished settlement so that reporting completeness is monitored. | A weekly digest lists unpublished awarded value by month and closes automatically when settlement is published. | BR06, BR09 |
| US10 | As a Procurement Manager, I want a controlled pilot so that the effect of provider reminders can be measured. | Assignments are stored before the pilot; delivery is the primary metric; awarded price and participation are guardrails. | BR10 |

## UAT cases

Cases on published files refer to the 31 December 2026 snapshot. Workflow cases are specifications for the proposed system and have not been executed in Power Automate.

| ID | Stories | Input | Steps | Expected result |
|---|---|---|---|---|
| UAT01 | US01 | Published files | Run the downloader and pipeline. | 46,122 source rows verified; 3,650 requirement intervals loaded. |
| UAT02 | US01 | Published files | Inspect the 186 requirement rows whose dates use hyphens. | All parse to dates between 14 and 29 December 2026. |
| UAT03 | US01 | Modified local copy | Change one byte of a copied raw file and run verification. | Verification fails with a checksum error. |
| UAT04 | US02 | Published files | Compare summed accepted bids with each summary. | No interval exceeds the volume or cost tolerance. |
| UAT05 | US03 | Published files | Compare excluded tests with the requirement and summary sources. | 12 test intervals and 265 test bids are excluded, including 6 intervals labelled Live in requirements and Test in summaries. |
| UAT06 | US04 | Published files | Filter October-December 2026 awarded intervals. | 956 intervals show unpublished settlement; none contributes to the delivery ratio. |
| UAT07 | US04, US02 | Published files | Check 17 January 2025. | Two requirements are flagged as missing summaries and excluded from KPI denominators. |
| UAT08 | US05 | Published files | Filter 2026 upward energy intervals. | 328 intervals, of which 186 have no published bids. |
| UAT09 | US06 | Published files | Open the settlement worklist. | 50 rows ordered by descending gross shortfall; ties ordered by interval identifier. |
| UAT10 | US07 | Future workflow test | Reject a proposed case without a reason, then with a reason. | The first action is blocked; the second is saved to the audit log. |
| UAT11 | US08 | Future workflow test | Run the approved workflow twice for the same review cycle. | Exactly one case exists per interval and cycle. |
| UAT12 | US09 | Future workflow test | Add settlement values to a test copy of an unpublished interval and rerun. | The publication-follow-up case closes; the interval enters delivery reporting. |
| UAT13 | US10 | Future workflow test | Generate pilot assignments and rerun. | Stored assignments remain unchanged. |
| UAT14 | US07 | Future workflow test | Open case notes as a user outside the review team. | Access is denied. |

## Traceability

| Requirement | Stories | UAT |
|---|---|---|
| BR01 | US01, US02 | UAT01, UAT03 |
| BR02 | US01 | UAT01, UAT02 |
| BR03 | US03 | UAT05 |
| BR04 | US02 | UAT04, UAT07 |
| BR05 | US05 | UAT08 |
| BR06 | US04, US09 | UAT06, UAT12 |
| BR07 | US06 | UAT09 |
| BR08 | US05 | UAT08 |
| BR09 | US07, US08, US09 | UAT10, UAT11, UAT12 |
| BR10 | US10 | UAT13 |
| BR11 | US01, US07 | UAT01, UAT10, UAT14 |

## Rollout and sign-off

Run the new report in parallel with the existing monthly report for two reporting cycles. The Data Analyst signs off reconciliation, the Settlement Manager signs off the review list, and the Finance Controller and Procurement Manager approve the first production release. Train reviewers on the distinction between unpublished settlement, zero settlement and negative settlement before handover.
