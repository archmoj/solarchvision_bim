# Tar Delivery Conventions (for Claude-produced change tars)

> Moved here from `vendor/grib2_solarchvision/doc/` on 2026-12-07, the
> same day `vendor/grib2_solarchvision` became a git submodule. This
> doc is about `solarchvision_bim`'s own tar-consumption workflow, not
> `grib2_solarchvision`'s — it never belonged inside a path that's now
> owned by a separate repository's history, where an edit made here
> would be silently discarded the next time the submodule pointer
> moves.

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

## vendor/grib2_solarchvision is a git submodule, not a copied tree

`vendor/grib2_solarchvision` is a real git submodule pinned to a
commit in
[`archmoj/grib2_solarchvision`](https://github.com/archmoj/grib2_solarchvision)'s
own standalone history — not a plain copy of its files tracked
directly in `solarchvision_bim`'s own history, which is what it was
before 2026-12-07. That changes what a tar can and can't do to it:

- **A tar can no longer change anything *inside*
  `vendor/grib2_solarchvision/`.** Its files extract onto disk fine —
  `tar -xzf` doesn't know or care that the directory is a submodule —
  but `git add -A` in `solarchvision_bim`'s own repo does not track
  individual file changes inside a submodule. It only notices that the
  submodule's working tree is now "dirty" relative to its pinned
  commit, which isn't something `apply-tars.sh`'s commit step can turn
  into real history. A tar aimed at a file under
  `vendor/grib2_solarchvision/` will extract but will not produce the
  commit you expect — don't send one.
- **Changes to `grib2_solarchvision`'s own code go to its own
  repository now**, directly — not through this repo's tar pipeline at
  all.
- **Bringing those changes into `solarchvision_bim` is a pointer bump,
  not a tar.** From `solarchvision_bim`'s own repo root:
  ```sh
  cd vendor/grib2_solarchvision
  git fetch origin
  git checkout <new-commit-sha>   # or: git checkout origin/master
  cd ../..
  git add vendor/grib2_solarchvision
  git commit -m "bump-vendor-grib2_solarchvision-to-<short-sha>"
  ```
  That's a real, ordinary `git commit` in `solarchvision_bim`'s own
  history (it shows up in `git log` same as any other) — it just
  doesn't go through `apply-tars.sh`.

Tars delivered against this repo from here on are **repo-root changes
only** (`.github/...`, `docs/...`, `src/...`, etc.) — never anything
under `vendor/grib2_solarchvision/`.

## Checklist before sending a tar

- [ ] No wrapper folder — every path starts directly at
      `solarchvision_bim`'s own root (`.github/...`, `docs/...`,
      `src/...`, etc.)
- [ ] Nothing under `vendor/grib2_solarchvision/` is in the tar — that
      path is a submodule now; see above
- [ ] The filename itself reads as a real commit message
- [ ] `tar -tzf` the result and check the listed paths before sending,
      not just the command that built it
