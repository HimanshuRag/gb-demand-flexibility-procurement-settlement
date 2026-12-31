#!/usr/bin/env python3
"""Download and verify NESO Demand Flexibility Service files.

NESO republishes the current files as new events settle. The default run requires
the exact snapshot recorded in data/reference/source_manifest.json, so published
figures remain reproducible.
"""
from __future__ import annotations

import csv
import hashlib
import io
import json
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "data" / "raw"
MANIFEST = ROOT / "data" / "reference" / "source_manifest.json"
API = "https://api.neso.energy/api/3/action/package_show?id=demand-flexibility"


def fetch(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def load_manifest() -> dict:
    return json.loads(MANIFEST.read_text(encoding="utf-8"))


def verify(content: bytes, entry: dict) -> int:
    digest = hashlib.sha256(content).hexdigest()
    if digest != entry["sha256"]:
        raise ValueError(
            f"{entry['file']}: checksum mismatch (expected {entry['sha256']}, got {digest}). "
            "NESO updates these files; this download may be a newer snapshot than the one analysed here."
        )
    reader = csv.reader(io.StringIO(content.decode("utf-8-sig")))
    header = next(reader)
    rows = sum(1 for _ in reader)
    if header != entry["columns"]:
        raise ValueError(f"{entry['file']}: unexpected columns {header}")
    if rows != entry["rows"]:
        raise ValueError(f"{entry['file']}: expected {entry['rows']:,} rows, found {rows:,}")
    return rows


def raw_path(kind: str, regime: str) -> Path:
    for entry in load_manifest()["files"]:
        if entry["kind"] == kind and entry["regime"] == regime:
            return RAW_DIR / entry["file"]
    raise KeyError((kind, regime))


def verify_all() -> int:
    total = 0
    for entry in load_manifest()["files"]:
        path = RAW_DIR / entry["file"]
        if not path.exists():
            raise FileNotFoundError(f"{path} is missing. Run: python scripts/download_data.py")
        total += verify(path.read_bytes(), entry)
    return total


def download(entry: dict) -> int:
    try:
        content = fetch(entry["url"])
    except urllib.error.HTTPError as exc:
        if exc.code not in (404, 410):
            raise
        # The catalogue keeps resource names stable if a download URL changes.
        catalogue = json.loads(fetch(API))["result"]
        matches = [r for r in catalogue["resources"] if r["name"] == entry["resource_name"]]
        if len(matches) != 1:
            raise RuntimeError(f"Cannot locate resource: {entry['resource_name']}") from exc
        content = fetch(matches[0]["url"])
    rows = verify(content, entry)
    target = RAW_DIR / entry["file"]
    temp = target.with_suffix(".tmp")
    temp.write_bytes(content)
    temp.replace(target)
    return rows


def main() -> None:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    failures = []
    total = 0
    for entry in load_manifest()["files"]:
        path = RAW_DIR / entry["file"]
        try:
            if path.exists():
                rows = verify(path.read_bytes(), entry)
                print(f"{entry['file']}: existing file verified ({rows:,} rows)")
            else:
                rows = download(entry)
                print(f"{entry['file']}: downloaded and verified ({rows:,} rows)")
            total += rows
        except ValueError as exc:
            failures.append(str(exc))
    if failures:
        raise SystemExit("\n".join(failures))
    print(f"Total: {total:,} rows")


if __name__ == "__main__":
    main()
