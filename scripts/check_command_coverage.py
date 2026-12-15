#!/usr/bin/env python3
"""Report how much of the live command surface command/commands.json
covers, and fail only on drift - a described command that no longer
exists in source (renamed or removed, and the summary just never
got updated or deleted).

This is deliberately NOT a completeness gate: command/commands.json is
seeded incrementally (see its own "$comment" field), so most commands
having no entry yet is the expected, current state, not a bug. A
missing summary is reported for visibility, never failed on. A
*stale* one - a key in command/commands.json that scripts/
extract_command_names.py can no longer find in source at all - is
failed on, the same "regenerate and diff, fail only on mismatch" shape
as scripts/generate_command_docs_toc.py's own ToC check: it's
unambiguously a leftover from a rename or removal, not a gap waiting
to be filled.

Usage:
    python3 scripts/check_command_coverage.py
    python3 scripts/check_command_coverage.py --fail-under 5   # also
        fail if coverage drops below 5% (off by default; see below)

Exit code is non-zero only when there are stale entries (or, if
--fail-under is given, when coverage is below that threshold) - never
simply because coverage isn't 100%.
"""
import argparse
import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))
from extract_command_names import extract  # noqa: E402

COMMANDS_JSON = REPO / "command" / "commands.json"

# Not a real command: actions.pde's own "^<Parent>" menu-tab-opening
# loop (build_allActions(): putAction("^" + parentName, ...)) runs
# parentName through string concatenation, which extract_command_names.py's
# pattern 2 (a plain regex over putAction("...") literals) can't resolve
# past the "^" itself - the 24 real "^About", "^File", ... names are each
# already captured correctly via that script's own pattern 6 (reading
# uiMenuBar.pde's PARENT_... constants directly), so this bare "^" is
# pure noise from the same line being matched twice, not a 25th parent
# tab. Deliberately kept as a loop rather than inlined into 24 literal
# putAction(...) calls: the loop iterates UI_menuBar.Items itself, so a
# parent menu added, removed, or renamed in buildMenuItems() updates its
# "^Name" action automatically - inlining would trade that self-sync
# away for a second, hand-maintained list that could silently go stale.
KNOWN_NON_COMMAND_ARTIFACTS = {"^"}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument(
        "--fail-under", type=float, default=None,
        help="also fail if coverage percentage drops below this (not set by default - "
             "this is seeded incrementally, so there is no completeness target yet)",
    )
    args = ap.parse_args()

    live = extract()  # name -> {"kind": ..., "locations": [...]}
    data = json.loads(COMMANDS_JSON.read_text())
    described = data["commands"]

    described_names = set(described.keys())
    live_names = set(live.keys()) - KNOWN_NON_COMMAND_ARTIFACTS

    covered = described_names & live_names
    missing = live_names - described_names   # fine - this is the incremental backlog
    stale = described_names - live_names     # not fine - these are real drift

    pct = 100.0 * len(covered) / len(live_names) if live_names else 0.0

    print(f"{len(covered)} / {len(live_names)} commands have a summary ({pct:.1f}%)")
    print(f"{len(missing)} commands have no entry yet (not a failure - see command/commands.json's own comment)")

    with_details = sum(1 for name in covered if "details" in described[name])
    details_pct = 100.0 * with_details / len(covered) if covered else 0.0
    print(f"{with_details} / {len(covered)} described commands also have a \"details\" field "
          f"({details_pct:.1f}%) - purely informational, seeded opportunistically, never a gate")

    if stale:
        print(f"\n{len(stale)} stale entr{'y' if len(stale) == 1 else 'ies'} in {COMMANDS_JSON} "
              "- these names no longer exist in source (renamed or removed):")
        for name in sorted(stale):
            print(f"  - {name!r}")
        print("\nFix: remove or rename these entries to match the current source.")

    ok = not stale
    if args.fail_under is not None and pct < args.fail_under:
        print(f"\nCoverage {pct:.1f}% is below the required {args.fail_under}%.")
        ok = False

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
