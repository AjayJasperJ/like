#!/usr/bin/env python3
"""Runs the root Flutter test suite with coverage and emits EXEC-NET-* reports."""

from __future__ import annotations

import csv
import datetime as dt
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RESULTS_BASE = ROOT / "29-11-2026_testing" / "test-results"
TC_RE = re.compile(r"\[(TC-NET-\d{4})\]")


def git_info() -> tuple[str, str]:
    commit = subprocess.check_output(
        ["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True
    ).strip()
    branch = subprocess.check_output(
        ["git", "branch", "--show-current"], cwd=ROOT, text=True
    ).strip()
    return commit, branch


def package_version() -> str:
    for line in (ROOT / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
        if line.startswith("version:"):
            return line.split(":", 1)[1].strip()
    return "unknown"


def next_exec_id(version_dir: Path) -> str:
    version_dir.mkdir(parents=True, exist_ok=True)
    existing = [
        int(p.name.split("-")[-1])
        for p in version_dir.iterdir()
        if p.is_dir() and re.fullmatch(r"EXEC-NET-\d{4}", p.name)
    ]
    nxt = (max(existing) + 1) if existing else 1
    return f"EXEC-NET-{nxt:04d}"


def parse_lcov(lcov_path: Path) -> dict[str, object]:
    if not lcov_path.exists():
        return {"totalLinesFound": 0, "totalLinesHit": 0, "lineCoveragePercent": 0.0, "files": {}}
    files: dict[str, dict[str, int | float]] = {}
    current: str | None = None
    lf = lh = fnf = fnh = 0
    for raw in lcov_path.read_text(encoding="utf-8").splitlines():
        if raw.startswith("SF:"):
            current = raw[3:]
            lf = lh = fnf = fnh = 0
        elif raw.startswith("LF:"):
            lf = int(raw[3:])
        elif raw.startswith("LH:"):
            lh = int(raw[3:])
        elif raw.startswith("FNF:"):
            fnf = int(raw[4:])
        elif raw.startswith("FNH:"):
            fnh = int(raw[4:])
        elif raw == "end_of_record" and current is not None:
            pct = round((lh / lf * 100.0), 2) if lf else 0.0
            files[current] = {
                "linesFound": lf,
                "linesHit": lh,
                "lineCoveragePercent": pct,
                "functionsFound": fnf,
                "functionsHit": fnh,
            }
            current = None
    total_lf = sum(int(v["linesFound"]) for v in files.values())
    total_lh = sum(int(v["linesHit"]) for v in files.values())
    total_fnf = sum(int(v["functionsFound"]) for v in files.values())
    total_fnh = sum(int(v["functionsHit"]) for v in files.values())
    return {
        "totalLinesFound": total_lf,
        "totalLinesHit": total_lh,
        "lineCoveragePercent": round((total_lh / total_lf * 100.0), 2) if total_lf else 0.0,
        "totalFunctionsFound": total_fnf,
        "totalFunctionsHit": total_fnh,
        "functionCoveragePercent": round((total_fnh / total_fnf * 100.0), 2) if total_fnf else 0.0,
        "files": files,
    }


def main() -> int:
    ver = package_version()
    commit, branch = git_info()
    version_dir = RESULTS_BASE / f"v{ver}"
    exec_id = next_exec_id(version_dir)
    out_dir = version_dir / exec_id
    logs_dir = out_dir / "logs"
    logs_dir.mkdir(parents=True, exist_ok=True)

    env = os.environ.copy()
    flutter_bin = "/home/ja5p3r/flutter/bin"
    if flutter_bin not in env.get("PATH", ""):
        env["PATH"] = f"{flutter_bin}:{env.get('PATH', '')}"

    proc = subprocess.run(
        ["flutter", "test", "--coverage", "--machine"],
        cwd=ROOT,
        env=env,
        capture_output=True,
        text=True,
    )
    (logs_dir / "flutter_test_machine.jsonl").write_text(proc.stdout, encoding="utf-8")
    if proc.stderr:
        (logs_dir / "flutter_test_stderr.log").write_text(proc.stderr, encoding="utf-8")

    tests: dict[int, dict[str, object]] = {}
    errors: dict[int, str] = {}
    records: list[dict[str, object]] = []

    for line in proc.stdout.splitlines():
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            ev = json.loads(line)
        except json.JSONDecodeError:
            continue
        etype = ev.get("type")
        if etype == "testStart":
            t = ev["test"]
            if t.get("name", "").startswith("loading "):
                continue
            tests[t["id"]] = {
                "id": t["id"],
                "name": t["name"],
                "startTime": ev.get("time", 0),
                "url": t.get("url", ""),
            }
        elif etype == "error":
            tid = ev.get("testID")
            if tid is not None:
                errors[tid] = ev.get("error", "")
        elif etype == "testDone":
            tid = ev.get("testID")
            if tid not in tests or ev.get("hidden"):
                continue
            t = tests[tid]
            name = str(t["name"])
            m = TC_RE.search(name)
            tc_id = m.group(1) if m else "UNMAPPED"
            result = ev.get("result", "error")
            status = "PASS" if result == "success" and not ev.get("skipped") else (
                "SKIPPED" if ev.get("skipped") else "FAIL"
            )
            dur = max(0, int(ev.get("time", 0)) - int(t["startTime"]))
            records.append(
                {
                    "ExecutionID": exec_id,
                    "TestCaseID": tc_id,
                    "TestName": name,
                    "Status": status,
                    "DurationMs": dur,
                    "ErrorDetails": errors.get(tid, ""),
                }
            )

    cov = parse_lcov(ROOT / "coverage" / "lcov.info")
    passed = sum(1 for r in records if r["Status"] == "PASS")
    failed = sum(1 for r in records if r["Status"] == "FAIL")
    skipped = sum(1 for r in records if r["Status"] == "SKIPPED")
    unique_tcs = sorted({str(r["TestCaseID"]) for r in records if str(r["TestCaseID"]).startswith("TC-NET-")})

    summary = {
        "executionId": exec_id,
        "packageVersion": ver,
        "gitCommit": commit,
        "branch": branch,
        "executionDate": dt.datetime.now(dt.timezone.utc).isoformat(),
        "exitCode": proc.returncode,
        "totalExecutedTests": len(records),
        "passed": passed,
        "failed": failed,
        "skipped": skipped,
        "uniqueDocument02TestCasesCovered": len(unique_tcs),
        "coveredTestCaseIds": unique_tcs,
        "coverageSummary": {
            "totalLinesFound": cov["totalLinesFound"],
            "totalLinesHit": cov["totalLinesHit"],
            "lineCoveragePercent": cov["lineCoveragePercent"],
            "totalFunctionsFound": cov.get("totalFunctionsFound", 0),
            "totalFunctionsHit": cov.get("totalFunctionsHit", 0),
            "functionCoveragePercent": cov.get("functionCoveragePercent", 0.0),
        },
    }

    (out_dir / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    (out_dir / "coverage_by_module.json").write_text(json.dumps(cov, indent=2), encoding="utf-8")

    with (out_dir / "execution.csv").open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(
            f,
            fieldnames=["ExecutionID", "TestCaseID", "TestName", "Status", "DurationMs", "ErrorDetails"],
        )
        writer.writeheader()
        writer.writerows(records)

    print(json.dumps(summary, indent=2))
    return proc.returncode


if __name__ == "__main__":
    sys.exit(main())
