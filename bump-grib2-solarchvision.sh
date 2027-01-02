#!/usr/bin/env bash
#
# bump-grib2-solarchvision.sh
#
# Pins the vendor/grib2_solarchvision submodule to a specific commit and
# commits that change here, the same two-step sequence described in
# README.md's "vendor/grib2_solarchvision is a git submodule ... pinned to
# one commit rather than a copied tree" note:
#
#   cd vendor/grib2_solarchvision && git fetch origin && git checkout <hash>
#   cd ../.. && git add vendor/grib2_solarchvision && git commit
#
# This script just does that safely and repeatably: it fetches first so a
# brand-new commit on the remote is reachable, verifies the hash actually
# exists before touching anything, and skips with a clear message if the
# submodule is already pinned there. The commit message itself stays a
# single line (old SHA -> new SHA, commit count); the full list of
# individual commits being picked up or dropped is only printed to the
# terminal, not committed - `git log --oneline OLD..NEW` in the submodule
# itself is one command away whenever that detail is actually needed.
#
# Usage (run from anywhere inside this repo's checkout):
#   ./bump-grib2-solarchvision.sh <commit-hash>
#
# The hash can be a full or abbreviated SHA, or anything else
# `git rev-parse` understands (a branch or tag name) - it's always resolved
# and recorded as a full SHA in the commit message and in the submodule
# gitlink itself, never as whatever short form was typed in.

main() {

set -euo pipefail

if [ "$#" -ne 1 ] || [ -z "${1:-}" ]; then
    echo "Usage: $0 <commit-hash>" >&2
    echo "  e.g. $0 4fbf999cff91c179a30c0ed7f30a729b8cc019c3" >&2
    exit 1
fi

TARGET_REF="$1"
SUBMODULE_PATH="vendor/grib2_solarchvision"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Error: current directory is not inside a git repository." >&2
    exit 1
fi

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

# A submodule's ".git" is a file (pointing at the real gitdir under the
# superproject's own .git/modules/), not a directory, once initialized -
# so check with `git`, not `-d`, to work whether it's a plain clone, a
# worktree, or anything else valid.
if ! git -C "$SUBMODULE_PATH" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Error: '$SUBMODULE_PATH' isn't an initialized submodule here." >&2
    echo "Run 'git submodule update --init -- $SUBMODULE_PATH' first." >&2
    exit 1
fi

# Refuse to start if the working tree already has uncommitted changes -
# otherwise they'd get swept into this script's own commit by `git add`.
if [ -n "$(git status --porcelain)" ]; then
    echo "Error: working tree is not clean. Commit, stash, or discard" >&2
    echo "existing changes before running this script:" >&2
    git status --short >&2
    exit 1
fi

OLD_SHA="$(git -C "$SUBMODULE_PATH" rev-parse HEAD)"

echo "Fetching $SUBMODULE_PATH..."
git -C "$SUBMODULE_PATH" fetch origin

if ! NEW_SHA="$(git -C "$SUBMODULE_PATH" rev-parse --verify "${TARGET_REF}^{commit}" 2>/dev/null)"; then
    echo "Error: '$TARGET_REF' doesn't resolve to a commit in" >&2
    echo "$SUBMODULE_PATH (checked after fetching origin)." >&2
    exit 1
fi

if [ "$NEW_SHA" = "$OLD_SHA" ]; then
    echo "Already pinned to $NEW_SHA - nothing to do."
    exit 0
fi

# The commits being picked up (forward) or dropped (backward) - printed
# to the terminal for the person running this, never put in the commit
# message. `git log A..B` always lists commits reachable from B but not
# A, which is exactly "what changes by moving the pin from OLD to NEW"
# either way round, regardless of which direction that turns out to be.
COMMIT_RANGE_LOG="$(git -C "$SUBMODULE_PATH" log --oneline "${OLD_SHA}..${NEW_SHA}")"
DIRECTION="ahead of"
if [ -z "$COMMIT_RANGE_LOG" ]; then
    # NEW is an ancestor of OLD (or on an unrelated branch with nothing
    # new to show either way) - describe it as a rewind instead.
    COMMIT_RANGE_LOG="$(git -C "$SUBMODULE_PATH" log --oneline "${NEW_SHA}..${OLD_SHA}")"
    DIRECTION="behind"
fi
COMMIT_COUNT="$(wc -l <<< "$COMMIT_RANGE_LOG")"

echo "Checking out $NEW_SHA in $SUBMODULE_PATH..."
git -C "$SUBMODULE_PATH" checkout --quiet "$NEW_SHA"

git add "$SUBMODULE_PATH"

if git diff --cached --quiet; then
    echo "Error: checked out $NEW_SHA but the gitlink didn't change -" >&2
    echo "this shouldn't happen since OLD_SHA != NEW_SHA above." >&2
    exit 1
fi

git commit --quiet -m "Bump grib2_solarchvision submodule to ${NEW_SHA:0:7} (${COMMIT_COUNT} commits ${DIRECTION} ${OLD_SHA:0:7})"

echo "Committed: $SUBMODULE_PATH now pinned to $NEW_SHA"
echo
echo "$COMMIT_COUNT commits $DIRECTION the previous pin:"
echo "$COMMIT_RANGE_LOG"

}

main "$@"
