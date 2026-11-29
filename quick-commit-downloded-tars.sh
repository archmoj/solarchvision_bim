#!/usr/bin/env bash
#
# apply-tars.sh
#
# For each .tar.gz file in ~/Downloads (processed oldest-saved to
# newest-saved), extract it into the current directory (overwriting existing
# files), then `git add .` and commit using the tar's filename (without
# extension) as the commit message. On a successful commit, the tar.gz file
# is deleted from ~/Downloads.
#
# Usage: run this from inside your git repository checkout.
#   ./apply-tars.sh

set -euo pipefail

DOWNLOADS_DIR="${HOME}/Downloads"

# Make sure we're inside a git repository.
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Error: current directory is not inside a git repository." >&2
    exit 1
fi

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

# Refuse to start if the working tree already has uncommitted changes —
# otherwise they'd get swept into the first tar's commit by `git add -A`.
if [ -n "$(git status --porcelain)" ]; then
    echo "Error: working tree is not clean. Commit, stash, or discard" >&2
    echo "existing changes before running this script:" >&2
    git status --short >&2
    exit 1
fi

# Collect tar.gz files from ~/Downloads, ordered by modification time
# (oldest first = order they were saved). Uses NUL-separated output to be
# safe with spaces/special characters in filenames.
mapfile -d '' -t TAR_FILES < <(
    find "$DOWNLOADS_DIR" -maxdepth 1 -type f -name '*.tar.gz' -printf '%T@ %p\0' \
        | sort -z -n \
        | sed -z 's/^[^ ]* //'
)

if [ "${#TAR_FILES[@]}" -eq 0 ]; then
    echo "No .tar.gz files found in $DOWNLOADS_DIR"
    exit 0
fi

echo "Found ${#TAR_FILES[@]} tar file(s) to process, in this order:"
for f in "${TAR_FILES[@]}"; do
    echo "  - $f"
done
echo

for tar_path in "${TAR_FILES[@]}"; do
    filename="$(basename "$tar_path")"
    commit_msg="${filename%.tar.gz}"

    echo "=== Processing: $filename ==="

    echo "Extracting into $REPO_ROOT (overwriting existing files)..."
    tar -xzf "$tar_path" -C "$REPO_ROOT" --overwrite

    echo "Show status:"
    git status

    echo "Staging changes..."
    git add -A

    if git diff --cached --quiet; then
        echo "No changes to commit for $filename, skipping commit (tar file kept)."
    else
        echo "Committing as: $commit_msg"
        git commit -m "$commit_msg"

        echo "Commit succeeded, deleting $tar_path"
        rm -f -- "$tar_path"
    fi

    echo
done

echo "All tar files processed."
