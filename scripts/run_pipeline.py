#!/usr/bin/env python3
"""Run the SQL analysis and build tables, charts, Power BI extracts and the headline summary."""
from __future__ import annotations

import json
import math
from pathlib import Path

import duckdb
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

from download_data import ROOT, load_manifest, raw_path, verify_all

DB = ROOT / "outputs" / "demand_flexibility.duckdb"
TABLES = ROOT / "outputs" / "tables"
CHARTS = ROOT / "outputs" / "charts"
BI = ROOT / "outputs" / "bi"
SQL = ROOT / "sql"

NAVY = "#1f4e79"
TEAL = "#2a9d8f"
RED = "#c0392b"
GOLD = "#d4a017"
GREY = "#8c8c8c"
plt.rcParams.update({"svg.hashsalt": ROOT.name, "font.size": 10, "axes.spines.top": False, "axes.spines.right": False})

EXPORT_TABLES = [
    "dq_checks", "kpi_by_regime", "kpi_by_segment", "kpi_by_month", "kpi_by_hour",
    "kpi_competition", "kpi_price_bands", "kpi_providers", "kpi_zones",
    "kpi_settlement_backlog", "duplicate_sensitivity", "kpi_review_evaluation",
    "kpi_delivery_persistence", "proposed_settlement_worklist", "proposed_market_worklist",
]


def read_raw(path: Path) -> pd.DataFrame:
    df = pd.read_csv(path, dtype=str, keep_default_na=False, encoding="utf-8-sig")
    df.insert(0, "_source_row", range(1, len(df) + 1))
    return df


def build_database() -> duckdb.DuckDBPyConnection:
    DB.parent.mkdir(parents=True, exist_ok=True)
    for p in (DB, DB.with_suffix(".duckdb.wal")):
        if p.exists():
            p.unlink()
    con = duckdb.connect(str(DB))
    for entry in load_manifest()["files"]:
        df = read_raw(raw_path(entry["kind"], entry["regime"]))
        con.register("loaded", df)
        con.execute(f'CREATE TABLE raw_{entry["regime"]}_{entry["kind"]} AS SELECT * FROM loaded')
        if entry["regime"] == "archive" and entry["kind"] == "bids":
            cols = list(df.columns)
            regions = cols[cols.index("North Scotland"):cols.index("Other") + 1]
            region = pd.DataFrame({
                "region_sum": df[regions].astype(float).sum(axis=1),
                "total_mw": df["Total"].astype(float),
                "bid_mw": df["DFS Volume MW"].astype(float),
            })
            con.register("regions", region)
            con.execute("CREATE TABLE archive_region_check AS SELECT * FROM regions")
        con.unregister("loaded")
    for sql_file in sorted(SQL.glob("*.sql")):
        con.execute(sql_file.read_text(encoding="utf-8"))
    failed = con.sql("SELECT check_name, result FROM dq_checks WHERE severity = 'critical' AND result <> 0").fetchall()
    if failed:
        raise RuntimeError(f"Critical data-quality checks failed: {failed}")
    return con


def export_tables(con: duckdb.DuckDBPyConnection) -> dict[str, pd.DataFrame]:
    TABLES.mkdir(parents=True, exist_ok=True)
    frames = {}
    for name in EXPORT_TABLES:
        df = con.sql(f"SELECT * FROM {name}").df()
        df.to_csv(TABLES / f"{name}.csv", index=False, float_format="%.6f")
        frames[name] = df
    return frames


def pilot_sample_size(con: duckdb.DuckDBPyConnection) -> pd.DataFrame:
    """Illustrative two-arm pilot; unit of analysis is a delivery day."""
    days = con.sql("""
        SELECT delivery_date,
               100.0 * SUM(settled_mwh) / SUM(procured_mwh) AS delivery_pct
        FROM base_interval
        WHERE regime = '2026' AND direction = 'Downwards' AND event_tag = 'Energy'
          AND procured_mwh > 0 AND has_settlement
        GROUP BY delivery_date ORDER BY delivery_date
    """).df()
    sd = float(days.delivery_pct.std(ddof=1))
    rows = []
    for effect in (5, 10, 15):
        n = math.ceil(2 * (1.959964 + 0.841621) ** 2 * sd ** 2 / effect ** 2)
        rows.append({
            "minimum_detectable_effect_pp": effect,
            "observed_days": len(days),
            "mean_daily_delivery_pct": float(days.delivery_pct.mean()),
            "sd_daily_delivery_pp": sd,
            "days_per_arm": n,
            "weeks_at_four_event_days_per_week": math.ceil(2*n/4),
        })
    result = pd.DataFrame(rows)
    result.to_csv(TABLES / "pilot_sample_size.csv", index=False, float_format="%.6f")
    return result


def export_bi(con: duckdb.DuckDBPyConnection) -> None:
    BI.mkdir(parents=True, exist_ok=True)
    dates = con.sql("""
        SELECT CAST(d AS DATE) AS delivery_date,
               YEAR(d) AS year, STRFTIME(d, '%Y-%m') AS month,
               MONTHNAME(d) AS month_name,
               DAYNAME(d) AS weekday, ISODOW(d) IN (6,7) AS is_weekend
        FROM GENERATE_SERIES(
            (SELECT MIN(delivery_date) FROM base_interval),
            (SELECT MAX(delivery_date) FROM base_interval),
            INTERVAL 1 DAY) t(d)
        ORDER BY 1
    """).df()
    intervals = con.sql("""
        SELECT interval_id, regime, event_id, delivery_date, month, from_local, to_local,
               direction, event_tag, required_mwh, eligible_participant_count,
               bids, bidding_providers, awarded_providers, accepted_bids,
               offered_mwh, procured_mwh, awarded_cost_gbp,
               settled_mwh, settled_cost_gbp, has_settlement, settlement_status, shortfall_mwh
        FROM base_interval ORDER BY delivery_date, interval_id
    """).df()
    bids = con.sql("""
        SELECT b.bid_id, b.interval_id, b.regime || '|' || b.provider AS provider_key,
               COALESCE('Z' || b.zone, 'Not published') AS zone,
               b.status, b.price_gbp_mwh, b.bid_mwh, b.awarded_mwh, b.awarded_cost_gbp
        FROM fact_bid b SEMI JOIN base_interval i USING(interval_id)
        ORDER BY b.regime, b._source_row
    """).df()
    providers = con.sql("""
        SELECT regime || '|' || provider AS provider_key, regime, provider
        FROM kpi_providers ORDER BY regime, provider
    """).df()
    # Provider dimension is connected only to bid facts; provider filtering must not
    # be applied to interval-level settlement facts.
    for name, df in {
        "bi_dim_date": dates,
        "bi_dim_provider": providers,
        "bi_fact_interval": intervals,
        "bi_fact_bid": bids,
    }.items():
        df.to_csv(BI / f"{name}.csv", index=False, float_format="%.6f")


def save(fig, name: str) -> None:
    CHARTS.mkdir(parents=True, exist_ok=True)
    fig.savefig(CHARTS / name, format="svg", bbox_inches="tight", metadata={"Date": None})
    plt.close(fig)


def make_charts(f: dict[str, pd.DataFrame]) -> None:
    source = "Source: NESO Demand Flexibility Service. Supported by National Energy SO Open Data."

    def finish(fig, axes, name):
        fig.text(0.01, -0.02, source, fontsize=8, color=GREY)
        for ax in axes:
            ax.grid(axis="y", alpha=0.2)
            ax.set_axisbelow(True)
        fig.tight_layout()
        save(fig, name)

    m = f["kpi_by_month"].sort_values("month")
    x = list(range(len(m)))
    fig, ax = plt.subplots(figsize=(11, 4.8))
    ax.bar(x, m.procured_mwh, color=[GREY if r == "archive" else NAVY for r in m.regime])
    ax.set_xticks(x, m.month, rotation=60, ha="right")
    ax.set_ylabel("Procured flexibility (MWh)")
    ax.set_title("Monthly procured flexibility before and after the April 2026 service expansion")
    from matplotlib.patches import Patch
    ax.legend(handles=[Patch(color=GREY, label="Archive through March 2026"), Patch(color=NAVY, label="2026 files from April")])
    finish(fig, [ax], "01_monthly_procurement.svg")

    d = m[m.delivery_pct.notna()]
    d = d[d.procured_mwh_settled > 0]
    fig, ax = plt.subplots(figsize=(11, 4.8))
    for regime, color, label in [("archive", GREY, "Archive through March 2026"), ("2026", TEAL, "2026 files from April")]:
        part = d[d.regime == regime]
        positions = {month: i for i, month in enumerate(m.month)}
        ax.plot([positions[month] for month in part.month], part.delivery_pct, marker="o", color=color, label=label)
    ax.set_xticks(list(range(len(m))), list(m.month), rotation=60, ha="right")
    ax.set_ylabel("Settled / procured volume (%)")
    ax.set_ylim(0, 100)
    ax.set_title("Delivery ratio in months with published settlement")
    ax.legend()
    finish(fig, [ax], "02_monthly_delivery.svg")

    seg = f["kpi_by_segment"].copy()
    seg["label"] = seg.direction + "\n" + seg.event_tag
    fig, axes = plt.subplots(1, 2, figsize=(11, 4.8))
    xx = range(len(seg))
    axes[0].bar(list(xx), seg.offered_mwh, color=GREY, width=.4, label="Offered")
    axes[0].bar([i+.4 for i in xx], seg.procured_mwh, color=NAVY, width=.4, label="Procured")
    axes[0].set_xticks([i+.2 for i in xx], seg.label)
    axes[0].set_ylabel("MWh")
    axes[0].set_title("2026: offered and procured volume")
    axes[0].legend()
    bars = axes[1].bar(list(xx), seg.no_bid_pct, color=RED)
    axes[1].bar_label(bars, fmt="%.1f%%", padding=3)
    axes[1].set_xticks(list(xx), seg.label)
    axes[1].set_ylabel("Intervals with no published bids (%)")
    axes[1].set_ylim(0, max(seg.no_bid_pct)*1.2)
    axes[1].set_title("2026: intervals without a bidding response")
    finish(fig, list(axes), "03_direction_and_participation.svg")

    pr = f["kpi_providers"]
    pr = pr[(pr.regime == "2026") & (pr.provider_rank <= 10)].iloc[::-1]
    fig, ax = plt.subplots(figsize=(10, 5.5))
    bars = ax.barh(pr.provider.str.title(), pr.awarded_share_pct, color=NAVY)
    ax.bar_label(bars, fmt="%.1f%%", padding=3)
    ax.set_xlim(0, pr.awarded_share_pct.max()*1.18)
    ax.set_xlabel("Share of procured 2026 volume (%)")
    ax.set_title("Ten largest providers by procured volume, 2026")
    fig.text(.01, -.02, source, fontsize=8, color=GREY)
    fig.tight_layout()
    save(fig, "04_provider_concentration.svg")

    ev = f["kpi_review_evaluation"]
    fig, ax = plt.subplots(figsize=(10, 4.8))
    strategies = [
        ("Largest gross shortfall", TEAL),
        ("Largest procured volume", NAVY),
        ("Largest awarded cost", GOLD),
        ("Lowest delivery ratio", RED),
    ]
    width = .19
    caps = [25, 50, 100]
    for j, (name, color) in enumerate(strategies):
        vals = [float(ev[(ev.strategy == name) & (ev.review_capacity == c)].captured_shortfall_pct.iloc[0]) for c in caps]
        bars = ax.bar([i+(j-1.5)*width for i in range(len(caps))], vals, width=width, color=color, label=name)
        ax.bar_label(bars, fmt="%.1f", fontsize=8, padding=2)
    ax.set_xticks(range(3), [f"{c} intervals reviewed" for c in caps])
    ax.set_ylabel("Share of gross shortfall captured (%)")
    ax.set_ylim(0, 70)
    ax.set_title("July-September 2026: which intervals should settlement analysts review?")
    ax.legend(ncol=2, fontsize=9)
    finish(fig, [ax], "05_settlement_review_priorities.svg")

    pe = f["kpi_delivery_persistence"]
    pe = pe[pe.time_band != "11:00-15:59"]
    fig, ax = plt.subplots(figsize=(8.5, 4.8))
    for j, (period, color) in enumerate([("1 Apr-Jun 2026", NAVY), ("2 Jul-Sep 2026", TEAL)]):
        vals = [float(pe[(pe.period == period) & (pe.time_band == t)].delivery_pct.iloc[0]) for t in ["16:00-19:59", "20:00 onwards"]]
        bars = ax.bar([i+(j-.5)*.36 for i in range(2)], vals, width=.36, color=color, label=period[2:])
        ax.bar_label(bars, fmt="%.1f%%", padding=3)
    ax.set_xticks([0,1], ["16:00-19:59", "20:00 onwards"])
    ax.set_ylim(0, 100)
    ax.set_ylabel("Settled / procured volume (%)")
    ax.set_title("Downward energy events: delivery by local start time")
    ax.legend()
    finish(fig, [ax], "06_delivery_by_time.svg")


def clean(v):
    if pd.isna(v):
        return None
    if hasattr(v, "item"):
        return v.item()
    return v


def write_summary(con, f) -> dict:
    summary = {}
    for _, row in f["kpi_by_regime"].iterrows():
        summary[f"regime_{row['regime']}"] = {
            k: (str(v.date()) if isinstance(v, pd.Timestamp) else clean(v))
            for k, v in row.items() if k != "regime"
        }
    pr = f["kpi_providers"]
    conc = {}
    for regime, g in pr.groupby("regime"):
        g = g.sort_values("provider_rank")
        conc[regime] = {
            "bidding_providers": int(len(g)),
            "awarded_providers": int((g.awarded_mwh > 0).sum()),
            "top_provider": str(g.iloc[0].provider),
            "top_provider_share_pct": float(g.iloc[0].awarded_share_pct),
            "top3_share_pct": float(g.head(3).awarded_share_pct.sum()),
            "hhi": float((g.awarded_share_pct**2).sum()),
        }
    summary["provider_concentration"] = conc
    summary["source_rows"] = load_manifest()["total_rows"]
    summary["requirement_intervals"] = int(con.execute("SELECT COUNT(*) FROM stg_requirements").fetchone()[0])
    summary["holdout_intervals"] = int(con.execute("SELECT COUNT(*) FROM review_holdout").fetchone()[0])
    summary["holdout_shortfall_mwh"] = float(con.execute("SELECT SUM(shortfall_mwh) FROM review_holdout").fetchone()[0])
    (TABLES / "pipeline_summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    return summary


def main() -> None:
    rows = verify_all()
    print(f"Verified {rows:,} raw rows")
    con = build_database()
    frames = export_tables(con)
    pilot_sample_size(con)
    export_bi(con)
    make_charts(frames)
    write_summary(con, frames)
    con.close()
    print(f"Wrote {len(frames)} analysis tables, six charts and four BI extracts.")


if __name__ == "__main__":
    main()
