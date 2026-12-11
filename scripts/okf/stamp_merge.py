#!/usr/bin/env python3
"""Record that concepts landed on main, as a `verified` event in their frontmatter.

Run by `.github/workflows/okf-stamp-merge.yaml` after every push to `main` by a person.
Content on `main` counts as accepted by the person who merged it (see
knowledge/decisions/2026-12-11-merge-to-main-counts-as-verification.md). git already records that per line;
this writes it into frontmatter as well, so OKF tools that only read frontmatter see it.

For each concept changed between BEFORE and AFTER (or every concept with --all) that has no current
`verified` event, it writes

    verified:
      - { by: "human:<login>", at: "<time it landed>", x-home-ops-via: merge }
      - { by: "human:gorlins", at: "..." }   # the newest explicit review, if any, kept as history

Only the `verified` block of the frontmatter is rewritten; everything else is left byte for byte.

Usage: stamp_merge.py --actor LOGIN (--range BEFORE AFTER | --all) [--bundle knowledge]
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
SKIP = {"index.md", "log.md"}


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


def landed_at(path: pathlib.Path) -> dt.datetime:
    """When the file's current content reached main: the last first-parent commit that touched it."""
    out = git("log", "-1", "--first-parent", "--format=%cI", "--", str(path))
    return parse_time(out) or dt.datetime.now(dt.timezone.utc)


def split(text: str):
    m = re.match(r"^---\n(.*?\n)---\n", text, re.S)
    return (m.group(1), text[m.end():]) if m else (None, text)


def stamp(path: pathlib.Path, actor: str) -> bool:
    text = path.read_text()
    fm_text, body = split(text)
    if fm_text is None:
        return False
    fm = yaml.safe_load(fm_text) or {}
    generated = parse_time((fm.get("generated") or {}).get("at"))
    events = fm.get("verified") or []
    if isinstance(events, dict):
        events = [events]
    events = [e for e in events if isinstance(e, dict) and e.get("by") and parse_time(e.get("at"))]

    if generated and any(parse_time(e["at"]) >= generated for e in events):
        return False  # already current: an explicit review or an earlier merge stamp still holds

    when = landed_at(path)
    # generated.at is meant to be no later than the commit, but agents sometimes round it up. The merge accepted
    # exactly this content, so never stamp earlier than it, or the stamp would be stale on arrival.
    if generated and generated > when:
        when = generated

    explicit = [e for e in events if VIA not in e]
    keep = max(explicit, key=lambda e: parse_time(e["at"]), default=None)
    lines = ["verified:", f'  - {{ by: "human:{actor}", at: "{fmt(when)}", {VIA}: merge }}']
    if keep:
        lines.append(f'  - {{ by: "{keep["by"]}", at: "{fmt(parse_time(keep["at"]))}" }}')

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
    path.write_text("---\n" + "\n".join(kept) + "\n---\n" + body)
    return True


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--actor", required=True, help="GitHub login of the person who pushed or merged")
    ap.add_argument("--range", nargs=2, metavar=("BEFORE", "AFTER"))
    ap.add_argument("--all", action="store_true", help="every concept on the branch (one-off backfill)")
    ap.add_argument("--bundle", default="knowledge")
    a = ap.parse_args()
    if bool(a.range) == a.all:
        ap.error("give exactly one of --range or --all")

    if a.all:
        files = [p for p in pathlib.Path(a.bundle).rglob("*.md")]
    else:
        names = git("diff", "--name-only", "--diff-filter=AM", a.range[0], a.range[1], "--", a.bundle)
        files = [pathlib.Path(n) for n in names.splitlines() if n.endswith(".md")]
    changed = [p for p in files if p.name not in SKIP and p.exists() and stamp(p, a.actor)]
    for p in changed:
        print(f"stamped {p}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
