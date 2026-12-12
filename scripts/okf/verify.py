#!/usr/bin/env python3
"""Require, and record, the owner's verification of every concept a PR changes.

Why: knowledge/decisions/2026-12-11-merge-to-main-counts-as-verification.md. Nothing agent-written reaches main
without a current human `verified` event, recorded on the branch before merge.

  check   Fail if a concept changed since BASE has no current `verified` event from a `human:` actor
          (one with `at` no earlier than `generated.at`), unless a person wrote it (`generated.by: human:...`).
          Run by the `OKF Validate` workflow on every PR.
  stamp   Record the owner's sign-off: add `{ by: "human:<actor>", at: <AT>, x-home-ops-via: pr }` to every concept
          changed since BASE that the check would fail. AT is when the owner gave it (default: now). Refuses a
          concept whose `generated.at` is later than AT: it changed after the sign-off, so it needs a new one.

Only the `verified` block of the frontmatter is rewritten; everything else is left byte for byte.

Usage:
  verify.py check [--base origin/main]
  verify.py stamp --actor LOGIN [--at RFC3339] [--base origin/main]
"""
from __future__ import annotations

import argparse
import datetime as dt
import pathlib
import re
import subprocess
import sys

import yaml

VIA = "x-home-ops-via"
SKIP = {"index.md", "log.md"}  # OKF index and log files have no frontmatter


def git(*args: str) -> str:
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout.strip()


def parse_time(value) -> dt.datetime | None:
    if isinstance(value, dt.datetime):
        return value if value.tzinfo else value.replace(tzinfo=dt.timezone.utc)
    if isinstance(value, dt.date):
        return dt.datetime(value.year, value.month, value.day, tzinfo=dt.timezone.utc)
    if isinstance(value, str):
        try:
            return parse_time(dt.datetime.fromisoformat(value.replace("Z", "+00:00")))
        except ValueError:
            return None
    return None


def fmt(t: dt.datetime) -> str:
    return t.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def changed(base: str, bundle: str) -> list[pathlib.Path]:
    """Concepts added or modified on this branch since it left BASE."""
    names = git("diff", "--name-only", "--diff-filter=AM", f"{base}...HEAD", "--", bundle)
    return [pathlib.Path(n) for n in names.splitlines() if n.endswith(".md") and pathlib.Path(n).name not in SKIP]


def read(path: pathlib.Path):
    text = path.read_text()
    m = re.match(r"^---\n(.*?\n)---\n", text, re.S)
    if not m:
        return None, None, text
    return m.group(1), yaml.safe_load(m.group(1)) or {}, text[m.end():]


def events(fm: dict) -> list[dict]:
    ev = fm.get("verified") or []
    ev = [ev] if isinstance(ev, dict) else ev
    return [e for e in ev if isinstance(e, dict) and e.get("by") and parse_time(e.get("at"))]


def status(fm: dict) -> str | None:
    """None if the concept is fine, else why it fails."""
    gen = fm.get("generated") or {}
    if str(gen.get("by", "")).startswith("human:"):
        return None  # written by a person
    gat = parse_time(gen.get("at"))
    human = [e for e in events(fm) if str(e["by"]).startswith("human:")]
    if gat is None:
        return None if human else "no human verification (and no generated.at)"
    if any(parse_time(e["at"]) >= gat for e in human):
        return None
    return "no human verification since generated.at " + fmt(gat)


def check(a) -> int:
    bad = []
    for p in changed(a.base, a.bundle):
        fm_text, fm, _ = read(p)
        why = "no frontmatter" if fm is None else status(fm)
        if why:
            bad.append(f"{p}: {why}")
    if bad:
        print("Concepts changed in this PR need the owner's verification before merge:")
        print("\n".join(f"  {b}" for b in bad))
        print("Record it with: uv run scripts/okf/verify.py stamp --actor <login> --at <time of sign-off>"
              " (see knowledge/okf/trust.md)")
        return 1
    print("Every changed concept has a current human verification.")
    return 0


def stamp(a) -> int:
    at = parse_time(a.at) if a.at else dt.datetime.now(dt.timezone.utc)
    if at is None:
        sys.exit(f"--at: not an RFC 3339 time: {a.at}")
    refused = 0
    for p in changed(a.base, a.bundle):
        fm_text, fm, body = read(p)
        if fm is None or status(fm) is None:
            continue
        gat = parse_time((fm.get("generated") or {}).get("at"))
        if gat and gat > at:
            print(f"refused {p}: generated.at {fmt(gat)} is after the sign-off at {fmt(at)}; it needs a new one")
            refused += 1
            continue
        old = [e for e in events(fm) if str(e["by"]).startswith("human:")]
        keep = max(old, key=lambda e: parse_time(e["at"]), default=None)  # newest earlier review, kept as history
        lines = ["verified:", f'  - {{ by: "human:{a.actor}", at: "{fmt(at)}", {VIA}: pr }}']
        if keep:
            extra = f", {VIA}: {keep[VIA]}" if VIA in keep else ""
            lines.append(f'  - {{ by: "{keep["by"]}", at: "{fmt(parse_time(keep["at"]))}"{extra} }}')
        # Drop the old verified block (a one-line mapping or an indented list), then insert after `generated:`.
        kept, skipping = [], False
        for line in fm_text.splitlines():
            if line.startswith("verified:"):
                skipping = True
                continue
            if skipping and (line.startswith((" ", "\t", "-")) or not line.strip()):
                continue
            skipping = False
            kept.append(line)
        idx = next((i + 1 for i, l in enumerate(kept) if l.startswith("generated:")), len(kept))
        kept[idx:idx] = lines
        p.write_text("---\n" + "\n".join(kept) + "\n---\n" + body)
        print(f"stamped {p}")
    return 1 if refused else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("check", "stamp"):
        s = sub.add_parser(name)
        s.add_argument("--base", default="origin/main", help="branch the PR targets (default origin/main)")
        s.add_argument("--bundle", default="knowledge")
        if name == "stamp":
            s.add_argument("--actor", required=True, help="GitHub login of the person who signed off")
            s.add_argument("--at", help="when they signed off, RFC 3339 (default: now)")
    a = ap.parse_args()
    return check(a) if a.cmd == "check" else stamp(a)


if __name__ == "__main__":
    sys.exit(main())
