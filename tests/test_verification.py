"""Verify published outputs against independent calculations from the raw CSV files."""
from pathlib import Path
import hashlib
import json
import re
import sys
import xml.etree.ElementTree as ET

import pandas as pd
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from download_data import load_manifest, raw_path, verify  # noqa: E402

T = ROOT / "outputs" / "tables"


@pytest.fixture(scope="module")
def summary():
    return json.loads((T / "pipeline_summary.json").read_text())


def raw(kind, regime):
    path = raw_path(kind, regime)
    if not path.exists():
        pytest.skip("Raw data not downloaded; run scripts/download_data.py")
    return pd.read_csv(path, encoding="utf-8-sig")


@pytest.mark.parametrize("regime", ["archive", "2026"])
def test_independent_totals(regime, summary):
    req = raw("requirements", regime)
    sm = raw("summary", regime)
    bids = raw("bids", regime)
    if regime == "2026":
        key = ["Event ID", "From_UTC"]
        tests = pd.concat([req.loc[req["Service Requirement Type"].eq("Test"), key],
                           sm.loc[sm["Service Requirement Type"].eq("Test"), key]]).drop_duplicates()
        tests["_test"] = True
        sm = sm.merge(tests, on=key, how="left")
        sm = sm[sm["_test"].isna()]
        bids = bids.merge(tests, on=key, how="left")
        bids = bids[bids["_test"].isna()]
        volume = "DFS Procured MW"
    else:
        available = set(zip(sm["Delivery Date"], sm["From"]))
        bids = bids[[pair in available for pair in zip(bids["Delivery Date"], bids["From"])]]
        volume = "DFS Volume MW"
    out = summary[f"regime_{regime}"]
    accepted = bids[bids.Status.eq("Accepted")]
    assert out["intervals"] == len(sm)
    assert out["bids"] == len(bids)
    assert out["procured_mwh"] == pytest.approx((accepted[volume] * .5).sum())
    assert out["awarded_cost_gbp"] == pytest.approx(sm["DFS Provider Bids Accepted Total Cost GBP"].sum())
    settled = sm[sm["Settled Volume MW"].notna()]
    expected = settled["Settled Volume MW"].sum() / settled["DFS Procured MW"].sum() * 100
    assert out["delivery_pct"] == pytest.approx(expected)
    unpublished = sm[sm["Settled Volume MW"].isna() & sm["DFS Procured MW"].gt(0)]
    assert out["unpublished_awarded_intervals"] == len(unpublished)


def test_checksum_rejects_changed_file():
    entry = load_manifest()["files"][0]
    path = raw_path(entry["kind"], entry["regime"])
    if not path.exists():
        pytest.skip("Raw data not downloaded")
    content = path.read_bytes()
    assert hashlib.sha256(content).hexdigest() == entry["sha256"]
    with pytest.raises(ValueError, match="checksum mismatch"):
        verify(content + b"\n", entry)


def test_critical_quality_checks():
    dq = pd.read_csv(T / "dq_checks.csv")
    assert (dq.loc[dq.severity.eq("critical"), "result"] == 0).all()


def test_exclusions_and_missing_values():
    f = pd.read_csv(ROOT / "outputs/bi/bi_fact_interval.csv")
    assert not f.settlement_status.isin(["Excluded test", "Summary missing"]).any()
    assert f.interval_id.is_unique
    missing = ~f.has_settlement
    assert f.loc[missing, ["settled_mwh", "settled_cost_gbp"]].isna().all().all()
    dates = pd.to_datetime(f.delivery_date)
    assert dates.between("2024-11-29", "2026-12-29").all()


def test_bi_relationships():
    b = ROOT / "outputs/bi"
    f = pd.read_csv(b / "bi_fact_interval.csv")
    bids = pd.read_csv(b / "bi_fact_bid.csv")
    dates = pd.read_csv(b / "bi_dim_date.csv")
    providers = pd.read_csv(b / "bi_dim_provider.csv")
    assert dates.delivery_date.is_unique and providers.provider_key.is_unique and bids.bid_id.is_unique
    assert set(f.delivery_date) <= set(dates.delivery_date)
    assert set(bids.interval_id) <= set(f.interval_id)
    assert set(bids.provider_key) <= set(providers.provider_key)
    assert bids.awarded_mwh.sum() == pytest.approx(f.procured_mwh.sum(), abs=.001)
    assert bids.awarded_cost_gbp.sum() == pytest.approx(f.awarded_cost_gbp.sum(), abs=1)
    assert bids.loc[bids.status.eq("Rejected"), "awarded_mwh"].eq(0).all()


def test_aggregates_reconcile():
    overall = pd.read_csv(T / "kpi_by_regime.csv").set_index("regime").sort_index()
    for name in ["kpi_by_month", "kpi_providers"]:
        d = pd.read_csv(T / f"{name}.csv").groupby("regime").sum(numeric_only=True).sort_index()
        col = "procured_mwh" if name == "kpi_by_month" else "awarded_mwh"
        assert d[col].to_numpy() == pytest.approx(overall.procured_mwh.to_numpy(), abs=.001)


def test_worklists():
    w = pd.read_csv(T / "proposed_settlement_worklist.csv")
    assert len(w) == 50 and w.interval_id.is_unique
    assert w.shortfall_mwh.is_monotonic_decreasing
    assert w.delivery_date.between("2026-07-01", "2026-09-30").all()
    f = pd.read_csv(ROOT / "outputs/bi/bi_fact_interval.csv")
    eligible = f[(f.regime.astype(str) == "2026") & f.delivery_date.between("2026-07-01", "2026-09-30")
                 & f.direction.eq("Downwards") & f.event_tag.eq("Energy") & f.procured_mwh.gt(0) & f.has_settlement]
    assert w.shortfall_mwh.sum() == pytest.approx(eligible.shortfall_mwh.nlargest(50).sum())
    m = pd.read_csv(T / "proposed_market_worklist.csv")
    assert m.no_award_intervals.is_monotonic_decreasing


def test_review_evaluation():
    e = pd.read_csv(T / "kpi_review_evaluation.csv")
    for _, g in e.groupby("review_capacity"):
        best = g.loc[g.strategy.eq("Largest gross shortfall"), "captured_shortfall_pct"].iloc[0]
        assert (g.captured_shortfall_pct <= best + 1e-9).all()


def test_local_links_and_charts():
    for md in [ROOT / "README.md", *sorted((ROOT / "docs").glob("*.md")), ROOT / "data/reference/ATTRIBUTION.md"]:
        for link in re.findall(r"!?\[[^\]]*\]\(([^)]+)\)", md.read_text(encoding="utf-8")):
            if link.startswith(("http://", "https://", "#")):
                continue
            assert (md.parent / link.split("#")[0]).exists(), f"{md}: broken link {link}"
    charts = list((ROOT / "outputs/charts").glob("*.svg"))
    assert len(charts) == 6
    for chart in charts:
        assert ET.parse(chart).getroot().tag.endswith("svg")


def test_bpmn_references():
    root = ET.parse(ROOT / "docs/to_be_flexibility_review.bpmn").getroot()
    ids = [e.attrib["id"] for e in root.iter() if "id" in e.attrib]
    assert len(ids) == len(set(ids))
    for e in root.iter():
        for attr in ("sourceRef", "targetRef", "bpmnElement"):
            if attr in e.attrib:
                assert e.attrib[attr] in ids
        if e.tag.endswith("flowNodeRef"):
            assert e.text in ids


def test_readme_headline_numbers(summary):
    text = (ROOT / "README.md").read_text(encoding="utf-8")
    c = summary["regime_2026"]
    from decimal import Decimal, ROUND_HALF_UP

    procured = Decimal(f'{c["procured_mwh"]:.6f}').quantize(Decimal("0.1"), rounding=ROUND_HALF_UP)
    for value in [
        f'{procured:,.1f} MWh',
        f'{c["delivery_pct"]:.2f}%',
        f'{c["intervals"]:,}',
        f'{summary["provider_concentration"]["2026"]["top3_share_pct"]:.2f}%',
    ]:
        assert value in text


def test_monthly_delivery_chart_positions():
    from matplotlib.figure import Figure
    import run_pipeline

    positions = {}
    original_save = run_pipeline.save

    def capture(fig: Figure, name: str) -> None:
        if name == "02_monthly_delivery.svg":
            ax = fig.axes[0]
            positions["ticks"] = [label.get_text() for label in ax.get_xticklabels()]
            positions["tick_x"] = list(ax.get_xticks())
            positions["lines"] = [
                (line.get_label(), list(line.get_xdata()), list(line.get_ydata()))
                for line in ax.lines
            ]
        run_pipeline.plt.close(fig)

    frames = {
        p.stem: pd.read_csv(p)
        for p in T.glob("*.csv")
    }
    frames["kpi_providers"]["regime"] = frames["kpi_providers"]["regime"].astype(str)
    frames["kpi_by_month"]["regime"] = frames["kpi_by_month"]["regime"].astype(str)
    run_pipeline.save = capture
    try:
        run_pipeline.make_charts(frames)
    finally:
        run_pipeline.save = original_save

    monthly = frames["kpi_by_month"].sort_values("month").reset_index(drop=True)
    assert positions["ticks"] == list(monthly.month)
    assert positions["tick_x"] == list(range(len(monthly)))
    expected = monthly[monthly.delivery_pct.notna() & (monthly.procured_mwh_settled > 0)]
    actual = []
    for _, xs, ys in positions["lines"]:
        actual.extend(zip(xs, ys))
    assert sorted(actual) == sorted(zip(expected.index, expected.delivery_pct))
