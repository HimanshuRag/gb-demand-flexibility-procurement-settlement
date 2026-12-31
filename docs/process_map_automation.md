# Flexibility procurement and settlement process map

The current-state process is an assumed baseline for analysis; the public files do not describe NESO's internal reporting process. The future state is a proposal and has not been deployed.

## As-is (assumed)

```mermaid
flowchart LR
 subgraph Q[Procurement]
  A([Publish requirement]) --> B[Receive and decide bids]
 end
 subgraph S[Settlement and finance]
  B --> C[Combine bid and settlement spreadsheets]
  C --> D[Manually check totals]
  D --> E[Select cases for review]
 end
 subgraph R[Reporting]
  E --> F[Prepare monthly slides]
  F --> G([End])
 end
```

Assumed pain points to confirm in discovery: manual combination of files with different schemas, inconsistent treatment of test events, blank settlements reported as zero, and review selection based on ratios without considering volume.

## To-be process

An editable BPMN 2.0 model is in [to_be_flexibility_review.bpmn](to_be_flexibility_review.bpmn).

```mermaid
flowchart LR
 subgraph D[Data platform]
  A([Weekly schedule]) --> B[Load and verify snapshot]
  B --> C{Critical checks pass?}
  C -- No --> X[Alert Data Analyst; keep previous report]
  C -- Yes --> E[Build KPIs and review queues]
 end
 subgraph L[Settlement and procurement leads]
  E --> F[Approve or reject proposed cases]
 end
 subgraph P[Power Automate]
  F --> G{Approved?}
  G -- No --> H[Log rejection reason]
  G -- Yes --> I[Create unique review cases]
  I --> J[Refresh dashboard and notify owners]
  J --> K([End])
  H --> K
 end
```

## Power Automate flows

### Flow 1: Weekly data and reporting refresh

| Step | Action | Detail |
|---|---|---|
| 1 | Recurrence | Monday 08:00 Europe/London. The pipeline runs on an approved scheduler and writes outputs to SharePoint. |
| 2 | Get files | Read the pipeline status, data-quality table and worklists from SharePoint. |
| 3 | Condition | If the run failed, is stale, or has a critical data-quality failure, notify the Data Analyst in Teams and stop. |
| 4 | Refresh dataset | Refresh the Power BI semantic model from the approved outputs. |
| 5 | Log | Store snapshot identifier, row counts, check results and run time. |

### Flow 2: Quarterly settlement review

| Step | Action | Detail |
|---|---|---|
| 1 | Manual or scheduled trigger | Settlement Manager starts a review cycle after settlement is available. |
| 2 | Read worklist | Read up to 50 intervals for the selected cycle. |
| 3 | Check existing cases | Look up interval identifier plus review cycle in a SharePoint list with a unique key. |
| 4 | Start approval | Send an approval request to the Settlement Manager. Rejection requires a reason. |
| 5 | Create case | For approved items, create a Planner or Dataverse case due in 10 working days. |
| 6 | Close case | Reviewer records a reason code: baseline, metering, provider response, data issue or no issue found. Any message to a provider is sent by a person. |

### Flow 3: Settlement publication and market follow-up

| Step | Action | Detail |
|---|---|---|
| 1 | Recurrence | Weekly, after Flow 1 succeeds. |
| 2 | Aggregate | Summarise unpublished settlement by month and post an internal digest to Finance. |
| 3 | Close | Close a publication-follow-up item when both settlement fields become available. |
| 4 | Monthly action | Send the market participation worklist to the Provider Engagement Manager for review. |

## Controls

- Fail closed: keep the last approved report if ingestion or reconciliation fails.
- Use the pair of interval identifier and review cycle as an idempotency key.
- Record approvals, overrides and closure reasons with user and timestamp.
- Workflow actions do not change auction outcomes or make payments.
- Store case notes in a restricted SharePoint site; publish only aggregated reporting to wider audiences.

The current research pipeline produces a fixed snapshot. An operational implementation would add a controlled snapshot-approval step and replace the fixed analysis quarters with a rolling review period.
