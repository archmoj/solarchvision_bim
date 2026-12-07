# Tar Delivery Conventions (for Claude-produced change tars)

When Claude delivers changes to this repo as `.tar.gz` files (instead
of committing directly), they're meant to be consumed by
`apply-tars.sh` (referred to elsewhere as `quick-commit-downloded-
tars.sh`), run from inside a `solarchvision_bim` checkout. This doc
exists so the convention survives even when the session that
established it doesn't.

## What the script actually does

- Reads every `*.tar.gz` in `~/Downloads`, oldest-saved first.
- For each one: extracts with
  `tar -xzf "$tar_path" -C "$REPO_ROOT" --overwrite` (**no**
  `--strip-components`), runs `git add -A`, then commits using the
  tar's own filename — minus `.tar.gz` — as the commit message.
  On success, the tar is deleted from `~/Downloads`.
- Refuses to start at all if the working tree isn't already clean,
  specifically so `git add -A` can't sweep in anything other than
  that tar's own contents.

Three things follow directly from that, and all three are easy to get
wrong:

1. **No wrapper folder, ever.** Because there's no
   `--strip-components`, every path inside the tar is extracted
   exactly as given, relative to the `solarchvision_bim` repo root.
   A tar containing `solarchvision_bim/.github/workflows/foo.yml`
   extracts to `solarchvision_bim/solarchvision_bim/.github/...` —
   wrong. It must contain `.github/workflows/foo.yml` directly at the
   tar's own top level.
2. **The tar's filename is a real commit message**, not a label. Name
   it accordingly (e.g. `fix-repair-domains-cancelled-check.tar.gz`,
   not `changes.tar.gz` or `update.tar.gz`).
3. **`git add -A` stages the whole tree**, not just what the tar
   added. The script's clean-tree check protects against stray
   uncommitted work, but it does *not* stop two unrelated changes
   from landing in one commit if they're bundled in the same tar on
   purpose or by accident — that's the actual reason to split tars at
   all, not just a style preference.

## Why vendor and non-vendor changes get split

`vendor/grib2_solarchvision` is a vendored copy of a separate upstream
project, even though it isn't wired up as an actual git submodule in
this checkout. Keeping its changes in their own tar — and therefore
their own commit — keeps that history separable from
`solarchvision_bim`'s own, the same way a submodule bump would be its
own commit rather than folded into unrelated repo-root work.

**Both tars still use full `solarchvision_bim`-root-relative paths.**
The vendor tar's entries still start with `vendor/grib2_solarchvision/
...` — never stripped down to a path relative to the vendor subtree
itself — because the script always extracts relative to
`solarchvision_bim`'s own root (`$REPO_ROOT` above), not to any
subdirectory.

```
# Non-vendor change (repo root)
tar -czf repo-root-change.tar.gz \
  .github/workflows/xml-export.yml \
  docs/xml-export-ci-strategy.md

# Vendor change (separate tar, same repo-root-relative path style)
tar -czf vendor-change.tar.gz \
  vendor/grib2_solarchvision/doc/xml-export-domain-ranges.md
```

Both commands are run from `solarchvision_bim`'s own repo root. If a
single piece of work touches both a vendor file and a non-vendor file
(rare, but it happens — e.g. a workflow change paired with a vendor
doc update), it still goes out as two tars, delivered together, so
they land as two separate, independently-reviewable commits rather
than one that mixes concerns.

## Checklist before sending a tar

- [ ] No wrapper folder — every path starts directly at
      `solarchvision_bim`'s own root (`.github/...`, `vendor/...`,
      `docs/...`, `src/...`, etc.)
- [ ] Vendor (`vendor/grib2_solarchvision/...`) and non-vendor paths
      are in separate tars, not mixed in one
- [ ] The filename itself reads as a real commit message
- [ ] `tar -tzf` the result and check the listed paths before sending,
      not just the command that built it
