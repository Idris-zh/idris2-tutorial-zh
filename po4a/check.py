#!/usr/bin/env python3
"""Validate PO files and generated translation output."""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PO_DIR = ROOT / "po4a" / "po"
SRC_DIR = ROOT / "src"
TRANSLATION_SRC = ROOT / "translation" / "src"

LINK_RE = re.compile(r"(?<!!)\[[^\]]*\]\(([^)]+)\)")
FENCE_RE = re.compile(r"^```")


def fail(message: str) -> None:
    print(f"ERROR: {message}", file=sys.stderr)
    sys.exit(1)


def count_stats(stats: str, label: str) -> int:
    match = re.search(rf"(\d+) {label}", stats)
    return int(match.group(1)) if match else 0


def check_po_files() -> None:
    po_files = sorted(PO_DIR.glob("*.po"))
    if not po_files:
        fail("no PO files found")

    total = {"translated": 0, "fuzzy": 0, "untranslated": 0}
    problems = 0

    for po in po_files:
        result = subprocess.run(
            ["msgfmt", "-c", "--statistics", "-o", "/dev/null", str(po)],
            capture_output=True,
            text=True,
        )
        if result.returncode != 0:
            print(f"{po.name}: msgfmt failed", file=sys.stderr)
            print(result.stderr.strip(), file=sys.stderr)
            problems += 1
            continue

        stats = result.stderr
        counts = {
            label: count_stats(stats, label)
            for label in ("translated", "fuzzy", "untranslated")
        }
        for key in total:
            total[key] += counts[key]

        status = ", ".join(f"{counts[key]} {key}" for key in counts)
        print(f"{po.name}: {status}")
        if counts["fuzzy"] or counts["untranslated"]:
            problems += 1

    summary = ", ".join(f"{total[key]} {key}" for key in total)
    print(f"TOTAL: {summary}")

    if problems:
        fail("PO files contain fuzzy/untranslated messages")


def local_links(text: str):
    for match in LINK_RE.finditer(text):
        target = match.group(1).strip()
        if target.startswith(("http://", "https://", "mailto:", "#")):
            continue
        if target.startswith("<") and target.endswith(">"):
            target = target[1:-1]
        path = target.split("#", 1)[0]
        if path:
            yield target, path


def link_is_ignored_translation(md: Path, target_path: str) -> bool:
    dest = (md.parent / target_path).resolve()
    if dest.exists():
        return True
    # Solutions pages are generated at build time from Idris sources.
    if dest.parent.name == "Solutions":
        if dest.with_suffix(".idr").exists():
            return True
    # Ignore links already broken in the upstream source document.
    try:
        rel = md.relative_to(TRANSLATION_SRC)
    except ValueError:
        return False
    source = SRC_DIR / rel
    if not source.exists():
        return False
    for _, source_path in local_links(source.read_text()):
        if source_path == target_path:
            source_dest = (source.parent / source_path).resolve()
            if not source_dest.exists():
                return True
    return False


def check_links() -> None:
    missing = []
    for md in sorted(TRANSLATION_SRC.rglob("*.md")):
        for target, path in local_links(md.read_text()):
            if not link_is_ignored_translation(md, path):
                missing.append((md.relative_to(ROOT), target))

    if missing:
        for md, target in missing:
            print(f"{md}: missing link target {target}", file=sys.stderr)
        fail(f"{len(missing)} broken local link(s) in translation")

    print("Local links: OK")


def summary_targets(md: Path):
    return [path for _, path in local_links(md.read_text())]


def check_summary() -> None:
    source = summary_targets(ROOT / "src" / "SUMMARY.md")
    translated = summary_targets(TRANSLATION_SRC / "SUMMARY.md")
    if source != translated:
        fail("translation/src/SUMMARY.md targets differ from upstream")
    print("SUMMARY targets: OK")


def fence_count(md: Path) -> int:
    lines = md.read_text().splitlines()
    return sum(1 for line in lines if FENCE_RE.match(line))


def check_code_fences() -> None:
    for source in sorted(SRC_DIR.rglob("*.md")):
        translated = ROOT / "translation" / source.relative_to(ROOT)
        if not translated.exists():
            rel = source.relative_to(ROOT)
            fail(f"missing translation file for {rel}")
        if fence_count(source) != fence_count(translated):
            rel = translated.relative_to(ROOT)
            fail(f"code fence count mismatch in {rel}")
    print("Code fences: OK")


def main() -> None:
    check_po_files()
    check_links()
    check_summary()
    check_code_fences()
    print("All translation checks passed.")


if __name__ == "__main__":
    main()
