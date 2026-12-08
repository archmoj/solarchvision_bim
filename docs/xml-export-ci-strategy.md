# XML Export CI Strategy: Find and Repair Parallel Runs

This is a `solarchvision_bim`-side doc: it covers the CI orchestration
in `.github/workflows/xml-export.yml` (production) and
`xml-export-debug.yml` (fast REPS-only repro), and the scripts they
call — `.github/scripts/reconcile_exports.py`, `merge_all_domains.sh`
and `xml_export_matrix.json` — all of which live in this repo, not the
vendored one. These jobs invoke `vendor/grib2_solarchvision`'s own
`gradlew` to do the actual export/repair work, but the matrix/retry/
reconcile pattern and the GitHub Actions `!cancelled()` gotcha below
are properties of this repo's CI wiring, independent of the vendored
tool's own internals.

For the vendored tool's own side of this — which domain/range/step
values are correct and how they were verified, and the export
command's own flags — see
`vendor/grib2_solarchvision/doc/xml-export-domain-ranges.md`.

## Why a detect-then-repair pipeline

Each daily run exports forecast XML for every domain (GEPS, REPS,
GDPS, RDPS, HRDPS, GFS, HRRR, RRFS, IFS) in hour chunks, 216 chunks
total. (REFS — RRFS's ensemble companion, four separate regional
domains — is deliberately not in this matrix yet: at RRFS's own
hourly density it would roughly double the matrix on its own, so
it's being held back as a follow-up rather than folded in with
RRFS/IFS.) Any one chunk's `./gradlew run` can time out — it's a live
fetch against CMC/NOAA/ECMWF, not a deterministic build step — so
some fraction of chunks failing on a given day is normal, not
exceptional. A single sequential job would waste most of a run's
wall-clock time waiting on 216 near-identical steps; a single
parallel matrix job makes every chunk independent but inherits a
problem: GitHub marks a whole matrix job "failed" if even one
instance fails, `fail-fast: false` or not.

The pipeline handles this in four stages:

1. **`export-domains`** — one matrix job, every domain/range chunk
   from `xml_export_matrix.json`, each chunk its own uniquely-named
   artifact (`<domain>-xml-output-<begin>-<end>-bim`).
2. **`reconcile`** — downloads everything `export-domains` produced,
   checks it against the matrix (the one authoritative list of what
   should exist), and reports exactly which chunks are missing. This
   doubles as a standing QA report: a clean day still gets a
   "216/216 present" line, not just a quiet no-op when something's
   wrong. Also merges whatever's present into a quick preliminary
   artifact, so a speed-over-completeness consumer isn't blocked on
   repair.
3. **`repair-domains`** — a second matrix job, sized to exactly the
   gaps `reconcile` found, each retried on a fresh runner with a more
   forgiving timeout. No repair work happens for a chunk that already
   succeeded.
4. **`collect-all-models`** — downloads from both `export-domains` and
   `repair-domains` (no overlap by construction) and does the one
   final, authoritative merge.

This is the same detect-then-repair shape
`src/solarchvision_bim/shadeViewport3D.pde` already uses for its own
pass-1 pixel holes, applied to a CI matrix instead of a frame buffer —
see that file's and `reconcile_exports.py`'s own comments.

`reconcile_exports.py` also skips repair entirely above
`REPAIR_SKIP_THRESHOLD` (75% missing): a domain that's almost
completely absent is a producer outage, not a few bad chunks, and
retrying it wholesale isn't worth the runner time.

## Reading a run's pass/fail status

A red X on the workflow run does **not** mean the pipeline failed to
deliver output. Two different things both get called "failure" here,
and they mean very different things:

- **Job-level failure on `export-domains` (or `repair-domains`)** —
  expected, routine, happens on most days. GitHub marks a whole matrix
  job "failed" the moment even one of its many instances fails, even
  with `fail-fast: false` and even when the rest succeeded. Because
  GitHub also marks the *entire workflow run* "Failure" if any job in
  it failed, a normal day with one bad chunk out of ~216 will still
  show a red X on the run as a whole.
- **Real failure: `collect-all-models` itself fails.** This only
  happens when `merge_all_domains.sh --fail-on-empty`'s glob
  (`all-xml/*/*.xml`) matches **zero files total** — every single
  domain/range came back empty across both `export-domains` and
  `repair-domains`. Any partial output, even one file, merges
  successfully and produces the real `all-models-xml-output-bim`
  artifact; the `--fail-on-empty` check exists specifically so that
  *this* case, and only this case, still fails the run outright (see
  `merge_all_domains.sh`'s own comments).

So: don't read the run's top-level red/green as the signal. Check
`collect-all-models`'s own conclusion and whether the final artifact
exists. A red run with a green, artifact-producing
`collect-all-models` is a normal day, not an incident.

## The `!cancelled()` gotcha

This is the one GitHub Actions behavior in this pipeline worth
understanding before touching the `if:` on any job here.

**The problem:** `export-domains` fails as a whole job if even one of
its ~216 instances fails — this is normal and expected, not a sign
anything is broken. Any job that depends on it (directly, or
transitively through another job) needs to keep running anyway, or
the entire rest of the pipeline silently stops.

**The fix that's easy to get wrong:** a job's `if:` condition only
bypasses this when it *explicitly* references `always()`,
`cancelled()`, or `failure()`. Any other `if:` — including one that
only checks an output value, like
`needs.reconcile.outputs.needs_repair == 'true'` — gets implicitly
ANDed with `success()` by GitHub. That `success()` check considers the
job's full ancestry, not just its direct `needs:`, so a job several
hops downstream of `export-domains` can still be silently skipped even
when everything it directly needs has already succeeded.

That's why both `reconcile` and `repair-domains` carry
`if: ${{ !cancelled() && ... }}`, and `collect-all-models` carries
`if: ${{ !cancelled() }}`. **Any new job added downstream of
`export-domains` needs the same `!cancelled()` (or `always()`)
override, or it will skip on any day with a partial export failure —
which is most days.**

### How this was found

`repair-domains` was observed consistently showing "skipped" in the
Actions UI even on runs where `reconcile`'s own log proved it had
computed real repair candidates. The investigation initially suspected
a GitHub Actions bug where a dynamically-sourced `strategy.matrix`
(`fromJson(needs.<job>.outputs.<name>)`) fails to expand whenever its
supplying job depends, even transitively, on another job with its own
matrix. A static, fixed-size matrix workaround (reading candidates
from a shared artifact instead of job outputs) was built and *did*
work — which looked like confirmation, until adding a plain
`!cancelled()` to the original dynamic `repair-domains` also fixed it.
That ruled out the matrix-chain theory: the real cause was simply the
missing status-check override, and `export-domains`' routine partial
failures made it visible on nearly every run.

**Lesson for next time:** if a job shows "skipped" in the Actions UI
despite its direct `needs:` all having succeeded, check whether
*any* ancestor further up the graph — not just its direct `needs:` —
has a non-success conclusion, and whether that job's own `if:`
references one of the four status-check functions. Reach for a static
matrix or other structural workaround only after ruling this out; it's
a much smaller fix.

**It recurred anyway (run #36):** `render-sample-building` was added
later with a plain `needs: collect-all-models` and no override, on
the reasoning that a plain `needs:`'s implicit `success()` check would
correctly skip it only when `collect-all-models` itself failed. Same
mistake, same lesson, just not yet applied to a new job before that
job shipped. Run #36 had `collect-all-models` complete successfully
right after `export-domains`/`repair-domains` both failed partially
(routine) — and `render-sample-building` was skipped anyway, for
every location, because of the wider ancestry check. Fixed with
`if: ${{ !cancelled() && needs.collect-all-models.result == 'success' }}`,
which restores the original intent explicitly instead of hoping the
implicit check happens to match it. **Any job added downstream of
`export-domains` needs this treatment from the start, not bolted on
after the first run shows it skipped.**

## Artifact naming and retention

| Artifact | Retention | Why |
|---|---|---|
| `gradle-build-output-xml-bim` | 1 day | only needed within one run |
| `<domain>-xml-output-<begin>-<end>-bim` | 7 days | per-chunk output, short-lived |
| `all-models-xml-output-bim-preliminary` | 3 days | superseded once the final merge lands |
| `all-models-xml-output-bim` (final) | 16 days | matches GEPS'/GFS' 384h (16-day) forecast reach, so a run can still be checked against what actually happened |

The debug workflow mirrors these names with a `-debug` suffix (except
the per-chunk artifacts, which must match `reconcile_exports.py`'s own
`artifact_dir()` naming exactly, with no suffix, or presence-checking
silently breaks).

## The debug workflow

`xml-export-debug.yml` is a disposable, fast-iterating duplicate of
the real pipeline, scoped to REPS only (8 chunks vs. ~216) with
tighter timeouts, so a genuine failure shows up in under a minute
instead of being a matter of luck across the full matrix. Same job
wiring and scripts as production; only the matrix source and timeouts
differ. Useful as a standing repro tool for future CI issues in this
pipeline, not just the one that motivated it.

## Manual test runs

Both workflows accept an optional `day` input (`workflow_dispatch`).
The scheduled 09:00 UTC trigger always targets a 00Z cycle that's
already 9h old and reliably published; a manual run close to 00Z UTC
has no such guarantee and would 404 against CMC/NOAA without it. Pin
`day` to an already-published day (e.g. yesterday's) for a same-month
manual test.
