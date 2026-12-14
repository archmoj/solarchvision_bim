#!/usr/bin/env python3
"""Regenerate the table of contents in command/README.md.

command/README.md has no index of its own ~45 `##`/`###` sections (one
of which, "Schedule", is 800+ lines by itself) - finding anything in it
means grepping for headers by hand. This script writes a full ToC,
annotated with each section's own line count so the length is visible
at a glance, between a `<!-- toc -->` / `<!-- tocstop -->` marker pair
near the top of the file.

Re-run this after editing command/README.md's headers (adding,
removing, renaming, or reordering a `##`/`###` section) so the ToC and
its line counts don't drift from the real file - the same staleness
failure this script exists to avoid in the README itself:

    python3 scripts/generate_command_readme_toc.py

Anchor slugs are delegated to the `markdown-toc` npm package (already
installed in this environment) rather than reimplemented here - its
slugifier is what every existing internal link in this file
(`#undo-and-redo`, `#reassign-typed-value-property-edits`, ...) already
relies on, confirmed by cross-checking every one of them against its
output before this script was first used. Reimplementing GitHub's
anchor rules by hand here would risk the exact kind of subtle,
unverified drift this whole doc-simplification effort is about
avoiding.
"""

import re
import subprocess
import sys
from pathlib import Path

README = Path(__file__).resolve().parent.parent / "command" / "README.md"
TOC_START = "<!-- toc -->"
TOC_STOP = "<!-- tocstop -->"
MAX_DEPTH = 3  # ## and ### only - deeper headers (if any) are left out of the index


def compute_line_counts(lines):
    """Return {(lineno, text): span_in_lines} for every ##/### header."""
    headers = []
    for i, line in enumerate(lines, start=1):
        m = re.match(r"^(#{1,6})\s+(.*)", line)
        if m:
            headers.append((i, len(m.group(1)), m.group(2).strip()))

    spans = {}
    total = len(lines)
    for idx, (ln, lvl, text) in enumerate(headers):
        if lvl > MAX_DEPTH or lvl < 2:
            continue  # skip the page's own H1 - markdown-toc's list never covers it
        end = total
        for ln2, lvl2, _ in headers[idx + 1:]:
            if lvl2 <= lvl:
                end = ln2 - 1
                break
        spans[(ln, text)] = end - ln + 1
    return spans


def main():
    content = README.read_text()
    lines = content.splitlines()

    if TOC_START not in content:
        marker = f"\n{TOC_START}\n{TOC_STOP}\n"
        anchor = "This page has two parts:"
        idx = content.index(anchor)
        # Insert right before the "------" divider that follows the
        # existing two-part intro, not in the middle of it.
        divider_idx = content.index("------", idx)
        content = content[:divider_idx] + marker.lstrip("\n") + "\n" + content[divider_idx:]
        README.write_text(content)
        lines = content.splitlines()

    spans = compute_line_counts(lines)

    raw_toc = subprocess.run(
        ["markdown-toc", "--bullets", "-", "--maxdepth", str(MAX_DEPTH), str(README)],
        capture_output=True, text=True, check=True,
    ).stdout.splitlines()

    # markdown-toc re-numbers duplicate slugs (e.g. two "Location"
    # headers -> #location and #location-1); match its own output
    # lines back to source headers by text, in file order, per depth,
    # so duplicate header text is paired correctly instead of by text
    # alone.
    header_order = sorted(
        ((ln, text) for (ln, text) in spans), key=lambda t: t[0]
    )
    header_iter = iter(header_order)

    # markdown-toc sometimes includes the page's own H1 as its first
    # line and sometimes doesn't (observed to depend on whether
    # <!-- toc -->/<!-- tocstop --> markers already exist in the file) -
    # detect and skip it by content rather than assuming a fixed index.
    h1_match = re.match(r"^#\s+(.*)", lines[0]) if lines else None
    toc_lines = raw_toc
    if h1_match and raw_toc and f"[{h1_match.group(1).strip()}]" in raw_toc[0]:
        toc_lines = raw_toc[1:]

    out_lines = []
    for line in toc_lines:
        m = re.match(r"^(\s*)-\s+\[(.+?)\]\(#[^)]+\)\s*$", line)
        if not m:
            out_lines.append(line)
            continue
        indent, text = m.groups()
        ln, matched_text = next(header_iter)
        # Compare with whitespace collapsed: markdown-toc's link text runs
        # through CommonMark inline rendering first, which normalizes runs
        # of whitespace (e.g. a stray double space in a source header) -
        # that's a cosmetic difference in the source, not a real mismatch.
        normalize = lambda s: re.sub(r"\s+", " ", s).strip()
        assert normalize(matched_text) == normalize(text), (
            f"header order mismatch: expected {matched_text!r}, got {text!r} "
            "- command/README.md's headers changed shape; re-check this script"
        )
        span = spans[(ln, matched_text)]
        out_lines.append(f"{line} - {span} line{'s' if span != 1 else ''}")

    new_toc_body = "\n".join(out_lines)
    content = README.read_text()
    content = re.sub(
        re.escape(TOC_START) + r".*?" + re.escape(TOC_STOP),
        f"{TOC_START}\n{new_toc_body}\n{TOC_STOP}",
        content,
        flags=re.DOTALL,
    )
    README.write_text(content)
    print(f"wrote {len(out_lines)} ToC lines to {README}")


if __name__ == "__main__":
    sys.exit(main())
