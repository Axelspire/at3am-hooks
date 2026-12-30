#!/usr/bin/env python3
"""Inspect local connector queue files. Does not call 3AM HTTP paths."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def payload_of(report: dict) -> dict:
    payload = report.get("payload")
    if isinstance(payload, str):
        payload = json.loads(payload)
    payload = payload or {}
    event = payload.get("event")
    if isinstance(event, dict):
        merged = dict(payload)
        merged.update(event)
        return merged
    return payload


def load_reports(state: Path) -> list[dict]:
    qdir = state / "report-queue"
    if not qdir.is_dir():
        return []
    out = []
    for path in sorted(qdir.glob("*.json")):
        item = json.loads(path.read_text(encoding="utf-8"))
        item["_payload"] = payload_of(item)
        out.append(item)
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--state", required=True)
    parser.add_argument("--event-type")
    parser.add_argument("--require-jws", action="store_true")
    parser.add_argument("--require-status")
    parser.add_argument("--min-count", type=int, default=1)
    parser.add_argument("--print-jws", action="store_true")
    args = parser.parse_args()

    reports = load_reports(Path(args.state))
    if args.event_type:
        reports = [r for r in reports if r["_payload"].get("event_type") == args.event_type]

    if len(reports) < args.min_count:
        print(f"expected at least {args.min_count} reports, got {len(reports)}", file=sys.stderr)
        return 1
    for report in reports:
        if args.require_jws and not report.get("jws"):
            print("missing jws", file=sys.stderr)
            return 1
        if args.require_status and report.get("status") != args.require_status:
            print(f"status {report.get('status')} != {args.require_status}", file=sys.stderr)
            return 1
        blob = json.dumps(report["_payload"])
        for secret_key in ("BEGIN PRIVATE KEY", "eab_hmac", "account.key"):
            if secret_key in blob:
                print("secret-like field in payload", file=sys.stderr)
                return 1
    if args.print_jws:
        sys.stdout.write(reports[0].get("jws") or "")
        sys.stdout.write("\n")
    else:
        print(json.dumps({"count": len(reports), "statuses": [r.get("status") for r in reports]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
