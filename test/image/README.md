# Image regression tests

This exercises the `command/test/*.svs` scripts against the running sketch
and image-diffs the screenshot each one produces, to catch unintended visual
regressions (a broken shading mode, a camera command that stops working, a
geometry command that silently changes its output, etc).

- **`make_baseline.py`** — runs the sketch, one `Processing cli` process per
  `command/test/*.svs`, and saves each screenshot to
  `test/image/actual/<name>.png` (or `test/image/baseline/<name>.png` with
  `--baseline`). Rendering is the flaky half of this pipeline (JVM/GL
  startup, Xvfb), so it's both retried and parallelized at the level of
  individual tests rather than the whole batch:
  - **retries are per test**: if `primitives` fails, only `primitives` is
    retried — the tests that already succeeded aren't re-run.
  - **generation is sharded across parallel containers** via
    `SHARD_INDEX`/`SHARD_TOTAL`, so e.g. 8 containers each render an
    eighth of the tests instead of one container rendering all of them in
    sequence. See "Running in parallel" below.
- **`compare_pixels.py`** — pixel-diffs `test/image/actual/<name>.png`
  against `test/image/baseline/<name>.png` and writes a red-highlighted
  diff to `test/image/diff/<name>.png`. Purely deterministic, no retries
  and no sharding needed: a pixel comparison is either right or it isn't,
  and it's fast enough to just run once over every test's image.

## How it works

1. `command/test/*.svs` each build a small, non-intersecting scene, set a
   camera/view, and end in exactly one `REC.png`. A script that takes
   several screenshots (`command/test/views.svs`,
   `command/test/sonification_piano_roll.svs`) needs a `=======`
   section-divider line between every two `REC.png` calls, not just at
   the very end - camera/view changes and `REC.png` itself only take
   effect on their own next `draw()` frame (`runScript.pde`), so two
   "switch view, then `REC.png`" sections run back to back with no
   divider between them never get a frame of their own in between: only
   the *last* one in that run actually renders and saves, and every
   `REC.png` before it silently produces nothing. `views.svs` puts the
   divider right after each `REC.png`; either placement works, as long
   as there's one between every pair.
2. `make_baseline.py` runs each script through the sketch in headless mode:
   ```
   Processing cli --sketch=src/solarchvision_bim --run \
     USER=AUTO RUN=command/test/primitives.svs
   ```
   (the same `USER=AUTO RUN=...` mechanism as `./run-with-processing-4.3.sh USER=AUTO
   RUN=command/test.svs` — see `src/solarchvision_bim/parseArgs.pde` and
   `solarchvision_bim.pde`: `USER=AUTO` makes the sketch run the script a
   couple of frames after startup and then call `exit()` on its own).

### Sketch startup arguments

`USER=`/`RUN=` above are two of several arguments the sketch itself
understands (`parseArgs.pde`), all passed the same way — space-separated,
after `--run` — and all optional:

| Argument | Example | What it does |
| --- | --- | --- |
| `USER=` | `USER=AUTO` or `USER=GUI` | `AUTO`: run `RUN=`'s script a couple of frames after startup, then exit on its own (what this whole pipeline, and `test/run_integration.sh`, use). `GUI`: normal interactive startup - the default if `USER=` is omitted entirely. |
| `RUN=` | `RUN=command/test/edits.svs` | The `command/test/*.svs` script to run under `USER=AUTO` (see `command/README.md`). Has no effect under `USER=GUI`. |
| `SCREEN=` | `SCREEN=1280x720` | Sets the sketch window to this exact size instead of either of `USER=`'s own defaults (`1920x1080` under `AUTO`, `fullScreen()` under `GUI`) - works the same way regardless of which `USER=` mode is active. Every UI element (menu/tool/case/command bars, the rollout panel's width) resizes itself proportionally to match, rather than assuming a fixed layout. |
| `FONT=` | `FONT=Times-New-Roman` | Overrides the default UI font (`Liberation Sans`). Spaces can be written as `-` or `_` (`Times-New-Roman` and `Times_New_Roman` both become `Times New Roman`) - useful since most shells treat a literal space as a new argument. **`FONT=?` lists every font the current machine actually has available** (`PFont.list()`), printed to the console - the easiest way to find a valid value for this same argument, especially when the two platforms a project is tested on don't ship the same fonts by default. |
| `FONTSIZE=` | `FONTSIZE=12` | Sets the point size the UI's own text and bar heights scale from (`MessageSize`), overriding the default (proportional to `SCREEN=`/window height otherwise). Does not change the font asset Processing itself loads internally at a fixed resolution for crisp scaling - just how large it, and everything sized relative to it, ends up on screen. |

All five can be combined freely, e.g. the command this section opens
with, with a specific size and font added:
```
~/processing/4.3.4/processing-java --sketch=src/solarchvision_bim --run \
  SCREEN=1280x720 FONTSIZE=12 FONT=Times-New-Roman
```
3. Each script's single screenshot is found under
   `projects/model-01/export/screenshots/` (searched at both the repo root
   and under the Processing install — see "Setup: Processing 4.5.x" below
   for why) and copied to `test/image/actual/<name>.png` (or `baseline/`
   with `--baseline`).
4. In CI, each shard's `test/image/actual/` is uploaded as its own
   short-lived artifact, then a separate job downloads and merges every
   shard's artifact back into one `test/image/actual/` before running
   `compare_pixels.py` once over the full set. Locally, there's only ever
   one `actual/` directory, so this merge step doesn't come up.

## Setup: Processing 4.5.x

Needs [Processing 4.5.x](https://github.com/processing/processing4/releases)
(the "portable" `linux-x64` build) and Python with Pillow + numpy:

```sh
pip install pillow numpy
```

The 4.5.x CLI (`Processing cli --sketch=... --run ...`, replacing the old
`processing-java` script) resolves `sketchPath()`/`BaseFolder` to its own
install directory (`<install>/lib/app/resources/core`) instead of the
sketch's working directory — so before running anything, symlink this
repo's `input/`, `command/`, and `projects/` directories into that
location (`projects/` needs creating first, since it doesn't exist yet on
a fresh checkout):

```sh
PROCESSING_HOME=~/processing/4.5.2   # wherever it's installed
CORE="$PROCESSING_HOME/lib/app/resources/core"
mkdir -p projects
ln -sfn "$(pwd)/input" "$CORE/input"
ln -sfn "$(pwd)/command" "$CORE/command"
ln -sfn "$(pwd)/projects" "$CORE/projects"
```

`.github/workflows/image-tests.yml` does this as a normal CI step (re-run
every job, since `$GITHUB_WORKSPACE` is a fresh checkout path each time —
it's not part of the cached Processing install).

## Running locally

```sh
export PROCESSING_HOME=~/processing/4.5.2   # wherever it's installed
xvfb-run --auto-servernum --server-args="-screen 0 1920x1080x24" python3 test/image/make_baseline.py
python3 test/image/compare_pixels.py
```

(`xvfb-run` only wraps `make_baseline.py` — `compare_pixels.py` doesn't
touch the sketch at all, no display needed.)

`--server-args="-screen 0 1920x1080x24"` matters: the sketch runs
`fullScreen(P2D)`, so every screenshot comes out the same size as Xvfb's
virtual screen. Leave it off and you get `xvfb-run`'s default 1280x1024
instead - if you ever change this, baselines need regenerating at the new
size (a resolution change alone makes `compare_pixels.py` report every test
as a dimension mismatch).

Run a subset by naming tests (without `.svs`):

```sh
python3 test/image/make_baseline.py test_houses test_primitives
python3 test/image/compare_pixels.py test_houses test_primitives
```

## Running in parallel (sharding)

`make_baseline.py` reads `SHARD_INDEX`/`SHARD_TOTAL` and only runs the
tests where `index % SHARD_TOTAL == SHARD_INDEX`. Both must be set together;
leave them unset (the default) to run every test in one process.

`.github/workflows/image-tests.yml` uses this to spread generation across
`SHARD_TOTAL` (currently 8) parallel containers.

- **`generate-images`** — a matrix job, one run per `shard` in
  `[0, 1, ..., SHARD_TOTAL - 1]`. Each sets `SHARD_INDEX` to its own shard
  number and runs `make_baseline.py`, which only renders its slice of the
  tests. Each shard uploads its own `test/image/actual/` as
  `actual-images-<shard>` (short retention - it's only consumed by the next
  job in the same run, not meant to be downloaded directly).
- **`compare-pixels`** — needs `generate-images`, downloads every
  `actual-images-*` artifact merged into one `test/image/actual/`
  (`actions/download-artifact` with `pattern: actual-images-*` and
  `merge-multiple: true`), then runs `compare_pixels.py` once over the
  complete set. No Processing/GL involved here, so it runs on a plain
  `ubuntu-latest` runner regardless of what `generate-images` needs.
- **`generate-images-windows`**/**`compare-pixels-windows`** — the same
  matrix/merge structure as the two jobs above, against the same
  `SHARD_TOTAL`, just on `windows-latest` with the Mesa3D software-OpenGL
  setup `.github/workflows/ci.yml`'s `test-windows` job also uses (no
  GPU/ICD on these runners). Was unsharded until the `command/test/*.svs`
  suite grew past what a single Windows job's timeout could cover - see
  that job's own comment in `image-tests.yml`. Its shards upload as
  `windows-actual-images-<shard>` rather than `actual-images-<shard>`, so
  the two pipelines' artifacts never collide within the same workflow run.

To try this locally instead of via CI, run each shard into its own
directory and merge them by hand:

```sh
for shard in 0 1 2 3 4 5 6 7; do
  rm -rf test/image/actual
  SHARD_INDEX=$shard SHARD_TOTAL=8 \
    xvfb-run --auto-servernum --server-args="-screen 0 1920x1080x24" \
    python3 test/image/make_baseline.py
  mkdir -p /tmp/shard-$shard && cp test/image/actual/*.png /tmp/shard-$shard/
done
rm -rf test/image/actual && mkdir test/image/actual
cp /tmp/shard-*/*.png test/image/actual/
python3 test/image/compare_pixels.py
```

`SHARD_TOTAL` in the workflow's `env:` block must match both
`generate-images`' and `generate-images-windows`' matrix `shard` list
lengths - if you change one, change all three.

## Baselines

`test/image/baseline/` holds one committed PNG per `REC.png` call across
`command/test/*.svs` — what `compare_pixels.py` diffs every fresh
`test/image/actual/` screenshot against. A couple of the more visually
distinct ones, as a sense of what this pipeline actually captures:

<p>
  <img src="baseline/tiling_area.png" width="420" alt="tiling_area.svs baseline: a 4x3 grid of flat squares, each covered with a different Tiling pattern, Shade.Area-colored by tile area">
  <img src="baseline/fxy_phase_ratio.png" width="420" alt="fxy_phase_ratio.svs baseline: five rows of parametric surfaces and solids, Shade.PhaseRatio-colored from an Auto Phase Ratio Selected Faces pass">
</p>

`tiling_area.svs` (left) exercises every `Tiling` pattern the app supports,
`Shade.Area`-colored by each resulting tile's own area. `fxy_phase_ratio.svs`
(right) exercises every `Parametric` surface preset plus a row of ordinary
solids, `Shade.PhaseRatio`-colored by an `Auto Phase Ratio Selected Faces`
pass ranking them bottom-to-top. Both are good regression canaries
precisely because they're dense — a broken `Tiling`/`Parametric`/`Shade.*`
command, or a camera/layout command that stops taking effect before
`REC.png` runs (both scripts carry their own `"="` divider now, with a
comment explaining why it's there — a blank-render regression this exact
pair of baselines caught), shows up immediately as a wrong pattern, a flat
color, or a blank render across a lot of surface area at once, rather than
needing a one-object test to happen to hit the broken code path.

There's no separate "update baselines" workflow or job. Instead a missing
baseline (a brand new test) and a notable diff (a real regression, *or* a
rendering change that's actually fine) both make `compare_pixels.py` fail,
which is exactly when there's something worth a human looking at. When that
happens, `compare_pixels.py` also copies just the failed tests' images from
`test/image/actual/` into `test/image/new-baseline/` - named to drop
straight into `test/image/baseline/` once reviewed, so you're not hunting
through every test's image to find the handful that actually failed. The
`compare-pixels` job uploads `test/image/new-baseline/` + `test/image/actual/`
+ `test/image/diff/` as the `new-baselines` artifact only `if: failure()`:
download the artifact, start with `new-baseline/`, look at the images (and
their diffs against whatever baseline did exist, if any - `actual/`/`diff/`
are still there for that full context), and commit the ones that are
actually correct into `test/image/baseline/` in a normal commit — a bug
would otherwise get silently baked in as "correct" if this weren't reviewed
by eye first.

To do the same thing locally instead of via the artifact:

```sh
xvfb-run --auto-servernum --server-args="-screen 0 1920x1080x24" python3 test/image/make_baseline.py --baseline
```

then look at every image in `test/image/baseline/` before committing.

Without a baseline for a given test, `compare_pixels.py` reports it as a
real failure by default. Pass `--allow-missing-baseline` for a
warn-instead-of-fail local/dev run.

## Thresholds

`compare_pixels.py` treats a pixel as "different" if any channel differs by
more than `--pixel-tolerance` (default `6`, to absorb minor antialiasing
noise), and fails if more than `--threshold` percent of pixels differ
(default `0.1`, or set `IMAGE_DIFF_THRESHOLD`). Tightened down from `12`/
`0.5` (compare_pixels.py's own comment for why - the old threshold could
pass a small object's real positional regression straight through) - not
yet proven stable at these stricter values across a real CI run, so
loosen them again if the renderer turns out to have more inherent
run-to-run jitter than that, rather than treating every new failure as a
real regression.

## Adding a new test

1. Add `command/test/<name>.svs`, following the existing scripts as a
   template: `Delete all` first, space objects out so nothing intersects,
   set a view + `SIZEALL`, end in exactly one `REC.png`.
2. `python3 test/image/make_baseline.py test_<name> --baseline`, review the
   resulting `test/image/baseline/test_<name>.png`, commit it.

## Notes on process handling

`Processing exited 1` (or any nonzero code) in the log isn't necessarily a
failure — `make_baseline.py` doesn't treat the exit code as the success
signal on its own, just informational. The real check is whether a new
screenshot file showed up under
`projects/model-01/export/screenshots/`, which is what genuinely
indicates the run produced something. JOGL's shutdown also prints an
`X11Util: Open X11 Display Connections: ...` warning at exit; that's
normal `Xvfb`/JOGL cleanup noise, not an error.

`make_baseline.py` bounds each *attempt* with `PER_TEST_TIMEOUT` (default
300s) and retries only that one test up to `MAX_RETRY` times (default 2)
if it comes back empty — a flaky render of one test doesn't cost re-running
the others in its shard. Each attempt runs in its own process group
(`start_new_session=True`), and a timeout kills the *whole group*
(`os.killpg(...)`), not just the top-level process, so nothing gets left
running in the background. `timeout-minutes` on the `generate-images` step
is a last-resort safety net for the whole shard (e.g. if `xvfb-run`/`Xvfb`
itself wedges), not the normal path.
