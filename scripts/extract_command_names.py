#!/usr/bin/env python3
"""Extract the live, statically-named command-line/action surface from
source, as the ground truth for command/commands.json's coverage check
(scripts/check_command_coverage.py) and for command/docs/*.md itself.

Commands are registered through five call patterns, found by reading
the engine source directly (not by trusting any doc, since docs can go
stale - this script exists because they do: running it found that
`Preflight`, a fully working command added and tested in this same
repo's history, had never been given an entry anywhere in
command/docs/*.md):

  1. `case "NAME":` in runScript.pde - single-token/`+`-prefixed
     commands, dispatched by switch statement.
  2. `putAction("NAME", ...)` literal calls in actions.pde - menu-caption
     phrases with no numeric value.
  3. `putSelectedIntValueAction("NAME", ...)` / `putSelectedFloatValueAction(
     "NAME", ...)` literal calls in uiRollout.pde - the "Reassign ..."
     typed-value property edits.
  4. `String command = "NAME";` followed by `putValueAction(command, ...)`
     or `putValueActionDouble(command, ...)` in valueModifier.pde - one
     per UI spinner/toggle, registered through a local variable rather
     than a literal argument (this is by far the largest source: ~310
     of the ~332 "action"-kind value commands, and the reason a naive
     grep for `putAction("..."` alone undercounts the real surface by
     a wide margin).
  5. A small number of direct `putValueAction("NAME", ...)` literal
     calls in valueModifier.pde (e.g. "Select Activity", "Select WBS")
     that don't go through the String-variable indirection above.
  6. "^<Parent>" menu-tab-opening commands (actions.pde's
     build_allActions(): `putAction("^" + parentName, ...)` in a loop
     over UI_menuBar.Items) - parentName itself is never a literal at
     that call site, but every parent tab's own name IS a fixed literal
     one level up: uiMenuBar.pde's own `static final String PARENT_...
     = "...";` constants, which buildMenuItems() uses as every Items[i][0]
     without exception (confirmed by reading it directly - no parent
     tab is ever named by a bare string literal instead of one of these
     constants). So the live "^<Parent>" set IS fully resolvable by
     reading those literals directly, with no need to run
     buildMenuItems() or any other UI-building code - unlike the
     genuinely dynamic blind spot just below.

Known blind spot - NOT covered, and not chased here because it isn't a
fixed name in source at all, so no source-parsing approach can
enumerate it without executing the UI-building code itself:
  - Per-project data-layer actions (actions.pde's build_allActions(),
    the loop over `i < allLayers.length`, registering whatever
    UI_menuBar.populateLayerMenu() returns for `allLayers[i].
    descriptions[Language_EN]`) - these depend on which data layers the
    current project actually has loaded, so they aren't a fixed command
    set. The 11 *fixed* "developed layer" options that
    populateLayerMenu() lists alongside these (after the divider -
    "Wind power", "Radiation on solar tracker", and the rest) are NOT
    part of this blind spot: build_allActions() registers each of them
    through its own literal `putAction("NAME", ...)` call, so pattern 2
    above already finds them with no special-casing needed.

Usage:
    python3 scripts/extract_command_names.py            # summary + counts
    python3 scripts/extract_command_names.py --json out.json   # full dump

Importable as a module too - extract(read_file=...) takes an optional
reader so scripts/check_new_commands_documented.py can run this same
parsing logic against another git ref's file content (via `git show
<ref>:path`) instead of the working tree, without duplicating any of
the patterns above.
"""
import argparse
import json
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SRC = REPO / "src" / "solarchvision_bim"


def _read_from_disk(relative_name):
    return (SRC / relative_name).read_text(encoding="utf-8")


def find_with_lines(text, pattern):
    """Return [(name, line_no)] for every match of a one-group regex."""
    out = []
    for i, line in enumerate(text.splitlines(), start=1):
        m = re.search(pattern, line)
        if m:
            out.append((m.group(1), i))
    return out


def extract(read_file=_read_from_disk):
    """read_file(relative_name) -> file text; defaults to reading from
    this checkout's src/solarchvision_bim/ directory. Pass a different
    reader to extract the command surface as it existed at another git
    ref instead (see scripts/check_new_commands_documented.py)."""
    entries = {}  # name -> (kind, [(file, line), ...])

    def add(name, kind, file, line):
        if name not in entries:
            entries[name] = {"kind": kind, "locations": []}
        entries[name]["locations"].append(f"{file}:{line}")
        if entries[name]["kind"] != kind and kind == "command":
            # a name can legitimately be both (e.g. the compass directions
            # N.E./N.W./S.E./S.W. are both a typed command and a menu
            # action) - prefer labeling it "command" since that's the
            # more specific/primary registration.
            entries[name]["kind"] = "command"

    runscript_text = read_file("runScript.pde")
    for name, ln in find_with_lines(runscript_text, r'^\s*case\s+"([^"]+)"\s*:'):
        add(name, "command", "runScript.pde", ln)

    actions_text = read_file("actions.pde")
    for name, ln in find_with_lines(actions_text, r'putAction\("([^"]+)"'):
        add(name, "action", "actions.pde", ln)

    rollout_text = read_file("uiRollout.pde")
    for name, ln in find_with_lines(
        rollout_text, r'putSelected(?:Int|Float)ValueAction\("([^"]+)"'
    ):
        add(name, "action", "uiRollout.pde", ln)

    vm_text = read_file("valueModifier.pde")
    for name, ln in find_with_lines(vm_text, r'String command = "([^"]+)";'):
        add(name, "action", "valueModifier.pde", ln)
    for name, ln in find_with_lines(vm_text, r'putValueAction(?:Double)?\("([^"]+)"'):
        add(name, "action", "valueModifier.pde", ln)

    # "^<Parent>" (pattern 6, module docstring): one per top-level menu
    # tab, named after uiMenuBar.pde's own PARENT_... literal constants -
    # the actual putAction("^" + parentName, ...) call in actions.pde
    # can't be found this way (parentName there is a loop variable, not
    # a literal), so this reads the constants it ultimately comes from
    # instead, one directory over from every other pattern above.
    menubar_text = read_file("uiMenuBar.pde")
    for value, ln in find_with_lines(
        menubar_text, r'static final String PARENT_\w+\s*=\s*"([^"]+)"'
    ):
        add("^" + value, "action", "uiMenuBar.pde", ln)

    return entries


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--json", metavar="PATH", help="write the full extracted set to this file as JSON")
    args = ap.parse_args()

    entries = extract()
    commands = {n: e for n, e in entries.items() if e["kind"] == "command"}
    actions = {n: e for n, e in entries.items() if e["kind"] == "action"}

    print(f"commands (runScript.pde switch-cases): {len(commands)}")
    print(f"actions  (putAction/putValueAction/... literals): {len(actions)}")
    print(f"total unique: {len(entries)}")

    if args.json:
        Path(args.json).write_text(json.dumps(entries, indent=2, sort_keys=True) + "\n")
        print(f"wrote {args.json}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
