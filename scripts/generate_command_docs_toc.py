#!/usr/bin/env python3
"""Regenerate the index/ToC block in command/README.md for the split
command/docs/*.md files.

command/README.md used to contain all ~3500 lines of command reference
directly; it's now a short index page, and the real content lives in
command/docs/core-commands.md, spinner-and-toggle-commands.md,
other-menu-commands.md and schedule.md (each with its own ToC-sized
`##`/`###` section structure). This script writes a single combined
index - one top-level bullet per doc file, annotated with its total
line count, with each file's own `###` subsections nested underneath
and annotated too - between a `<!-- toc -->` / `<!-- tocstop -->`
marker pair in command/README.md, so the doc stays in sync by
regeneration rather than by hand (the same reasoning that produced
command/README.md's own now-superseded single-file ToC generator,
before the file was split: a hand-maintained index of 60+ headers
across 4 files is exactly the kind of thing that silently drifts).

Re-run this after editing any command/docs/*.md file's headers:

    python3 scripts/generate_command_docs_toc.py

Anchor slugs come from `markdown-toc` (not reimplemented here), run
separately against each docs file so the duplicate-slug numbering
(`-1`, `-2`, ...) is scoped correctly per file rather than carried over
from when all headers shared one document.
"""
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
README = REPO / "command" / "README.md"
DOCS = REPO / "command" / "docs"
TOC_START = "<!-- toc -->"
TOC_STOP = "<!-- tocstop -->"
MAX_DEPTH = 3

# Order matters: this is the order the index lists the four files in.
DOC_FILES = [
    "core-commands.md",
    "spinner-and-toggle-commands.md",
    "other-menu-commands.md",
    "schedule.md",
]


def compute_line_counts(lines):
    headers = []
    for i, line in enumerate(lines, start=1):
        m = re.match(r"^(#{1,6})\s+(.*)", line)
        if m:
            headers.append((i, len(m.group(1)), m.group(2).strip()))
    spans = {}
    total = len(lines)
    for idx, (ln, lvl, text) in enumerate(headers):
        if lvl > MAX_DEPTH or idx == 0:
            continue  # idx==0 is this file's own H1 title, not a ToC entry
        end = total
        for ln2, lvl2, _ in headers[idx + 1:]:
            if lvl2 <= lvl:
                end = ln2 - 1
                break
        spans[(ln, text)] = end - ln + 1
    return spans


def toc_for_file(path, rel_prefix):
    """Return list of rendered bullet lines for one docs/*.md file,
    with each link pointed at rel_prefix (e.g. "docs/core-commands.md")."""
    text = path.read_text()
    lines = text.splitlines()
    spans = compute_line_counts(lines)

    raw = subprocess.run(
        ["markdown-toc", "--bullets", "-", "--maxdepth", str(MAX_DEPTH), str(path)],
        capture_output=True, text=True, check=True,
    ).stdout.splitlines()

    header_order = sorted(((ln, text) for (ln, text) in spans), key=lambda t: t[0])
    header_iter = iter(header_order)

    h1_match = re.match(r"^#\s+(.*)", lines[0]) if lines else None
    toc_lines = raw
    if h1_match and raw and f"[{h1_match.group(1).strip()}]" in raw[0]:
        toc_lines = raw[1:]

    normalize = lambda s: re.sub(r"\s+", " ", s).strip()
    out = []
    for line in toc_lines:
        m = re.match(r"^(\s*)-\s+\[(.+?)\]\(#([^)]+)\)\s*$", line)
        if not m:
            out.append(line)
            continue
        indent, link_text, anchor = m.groups()
        ln, matched_text = next(header_iter)
        assert normalize(matched_text) == normalize(link_text), (
            f"{path}: header order mismatch: expected {matched_text!r}, got {link_text!r} "
            "- its headers changed shape; re-check this script"
        )
        span = spans[(ln, matched_text)]
        # indent everything one level deeper, since these become nested
        # under this file's own top-level bullet
        out.append(f"  - [{link_text}]({rel_prefix}#{anchor}) - {span} line{'s' if span != 1 else ''}")

    total_lines = len(lines)
    title = h1_match.group(1).strip() if h1_match else path.stem
    top_bullet = f"- [{title}]({rel_prefix}) - {total_lines} lines"
    return [top_bullet] + out


def main():
    content = README.read_text()
    assert TOC_START in content and TOC_STOP in content, (
        "command/README.md has no <!-- toc -->/<!-- tocstop --> marker pair - "
        "add one manually once before running this script"
    )

    all_lines = []
    for fname in DOC_FILES:
        path = DOCS / fname
        all_lines += toc_for_file(path, f"docs/{fname}")

    new_toc_body = "\n".join(all_lines)
    content = re.sub(
        re.escape(TOC_START) + r".*?" + re.escape(TOC_STOP),
        f"{TOC_START}\n{new_toc_body}\n{TOC_STOP}",
        content,
        flags=re.DOTALL,
    )
    README.write_text(content)
    print(f"wrote {len(all_lines)} ToC lines to {README}")


if __name__ == "__main__":
    sys.exit(main())
