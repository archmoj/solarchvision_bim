#!/usr/bin/env python3
"""Report any command added since a base git ref that has no entry in
command/commands.json yet.

This is the forward-looking half of the coverage policy (the other
half is scripts/check_command_coverage.py, which only ever fails on
drift, never on incompleteness). command/commands.json currently
describes a small fraction of the ~1,355 commands that exist today -
backfilling that is a separate, ongoing job - but a command added
*after* this check started running has no such excuse: whoever adds
it is right there in the same PR, in the best position anyone will
ever be to write its one-line description. The point isn't retroactive
completeness; it's not making the backlog bigger.

How "added since <base>" is found: scripts/extract_command_names.py's
same parsing, run twice - once against the working tree (HEAD) and
once against <base>'s own copy of each source file, fetched with
`git show <base>:path` rather than checking out a second worktree.
Newly added means present at HEAD and absent at <base> - a rename
shows up as one addition and one removal, which is intentionally
treated as "new" here: the old name's description (if any) doesn't
carry over automatically, since the command's own name is part of
what commands.json records.

Usage:
    python3 scripts/check_new_commands_documented.py --base <git-ref-or-sha>
    python3 scripts/check_new_commands_documented.py --base <ref> --strict

Exit code is always 0 unless --strict is given and there's at least
one undocumented new command - see this repo's own CI workflow
(.github/workflows/command-descriptions.yml) for why --strict isn't
the default yet.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))
from extract_command_names import extract, SRC  # noqa: E402

COMMANDS_JSON = REPO / "command" / "commands.json"
SRC_REL = SRC.relative_to(REPO)  # "src/solarchvision_bim"


def ref_exists(ref):
    return subprocess.run(
        ["git", "cat-file", "-e", f"{ref}^{{commit}}"],
        cwd=REPO, capture_output=True,
    ).returncode == 0


def make_git_reader(ref):
    def read_file(relative_name):
        result = subprocess.run(
            ["git", "show", f"{ref}:{SRC_REL}/{relative_name}"],
            cwd=REPO, capture_output=True, text=True,
        )
        if result.returncode != 0:
            # file didn't exist at this ref yet - treat as empty rather
            # than erroring, so a brand-new source file doesn't crash this
            raise FileNotFoundError(f"{relative_name} not found at {ref}")
        return result.stdout
    return read_file


def extract_at_ref(ref):
    try:
        return extract(read_file=make_git_reader(ref))
    except FileNotFoundError as e:
        print(f"warning: {e} - treating base ref's command set as empty for that file")
        return {}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--base", required=False, default=None,
                     help="git ref/sha to diff against; if omitted or not a valid commit, the check is skipped")
    ap.add_argument("--strict", action="store_true",
                     help="exit non-zero if any new command has no commands.json entry")
    args = ap.parse_args()

    if not args.base:
        print("No base ref given - skipping (nothing to diff against).")
        return 0

    if not ref_exists(args.base):
        print(f"Base ref {args.base!r} isn't a commit this checkout can see "
              "(shallow clone, or a genuinely new branch with no prior commit) - skipping.")
        return 0

    head_live = extract()
    base_live = extract_at_ref(args.base)

    new_names = set(head_live.keys()) - set(base_live.keys())
    described = set(json.loads(COMMANDS_JSON.read_text())["commands"].keys())

    undocumented_new = sorted(new_names - described)

    print(f"{len(new_names)} command(s) added since {args.base}")
    if undocumented_new:
        print(f"{len(undocumented_new)} of them have no command/commands.json entry yet:")
        for name in undocumented_new:
            kind = head_live[name]["kind"]
            loc = head_live[name]["locations"][0]
            print(f"  - {name!r} ({kind}, {loc})")
        print("\nConsider adding a one-line description for each to command/commands.json "
              "while you're already the one who knows what it does.")
    else:
        print("All of them already have a command/commands.json entry.")

    if args.strict and undocumented_new:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
