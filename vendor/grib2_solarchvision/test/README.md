# Testing `grib2_solarchvision`

This exists for the same reason as [`solarchvision_bim`'s own
`test/README.md`](../../../test/README.md): establish the pattern so more
tests get added the same way, by whoever is maintaining either project.

## Two different things live under "test"

- **Unit tests** - `app/src/test/java/grib2_solarchvision/*.java`. Plain
  JUnit 5 (Jupiter), run through Gradle. This is what `run_test.sh` (in the
  project root, not here) runs, and what the rest of this file is about.
- **Domain smoke tests** - the `*.txt` files directly under `test/grid/`
  (`GFS.txt`, `HRRR.txt`, `XML_config.txt`, ...). These aren't JUnit at
  all - each one is a flat list of real CLI arguments this project's own
  `App` takes, and CI (`.github/workflows/ci-cd.yml`) feeds each one
  straight to `xvfb-run --auto-servernum ./gradlew run --args="..."` as an
  end-to-end smoke test against a real domain/model. `XML_config.txt` in
  particular is the `stationAndNearbyPoints+=` list the scheduled XML
  export pipeline uses. Nothing below applies to these - they need a real
  windowing system (`xvfb-run`) and real grid data, not a JVM and a unit
  test runner.

## Why `App` needs a little setup before `new App()`

`App` extends Processing's `PApplet`, but a plain unit test never calls
`main()` (which would launch a real sketch window via `PApplet.main(...)`)
- it only ever does `new App()` directly, which is lightweight since
`settings()`/`setup()`/graphics init aren't auto-triggered by the bare
constructor.

There's one gotcha: four statics - `DATA_numTimes`, `DATA_numLayers`,
`DATA_numLevels`, `DATA_numMembers` - default to `-1` and are normally only
set inside `setup()`. Several of `App`'s own **instance-field initializers**
(not inside any method - evaluated at construction time) allocate arrays
sized directly off them, e.g. `gridYear = new
int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers]`. So
`new App()` itself throws `NegativeArraySizeException` unless all four are
set to non-negative values first - this bit the very first version of
`Grib2DecodeTest` for real (see its git history / the tar this shipped in).
`GribTestSupport.newApp()` is the fix, one call: `App app =
GribTestSupport.newApp();`. Use it instead of `new App()` directly in any
new test.

The decoder itself (`GRIB2CLASS`) is a **non-static inner class** of `App`,
so it needs a live `App` instance to construct:
`app.new GRIB2CLASS()` - not `new GRIB2CLASS()`.

## Running

```sh
./run_test.sh                                        # run every test
./run_test.sh grib2_solarchvision.RingSelectionTest   # run one test class
./run_test.sh "" --info                               # all tests, verbose
./run_test.sh grib2_solarchvision.RingSelectionTest -c # allow Gradle's
                                                        # up-to-date cache
                                                        # (fast, but can
                                                        # skip re-running)
```

By default `run_test.sh` always forces a real re-run (`--rerun-tasks`), and
`app/build.gradle`'s `testLogging`/`afterSuite` hook prints an explicit
`SUCCESS: N tests completed, N passed, 0 failed, 0 skipped` line after
every run - so a passing run is never ambiguous with "nothing actually
executed" (Gradle's own default is silent on success, which is genuinely
confusing the first time you hit it).

### No network access right now (e.g. a sandboxed coding-agent session)?

Unlike `solarchvision_bim`'s `test/fallback-junit/`, there is currently
**no offline fallback here**. `./gradlew` needs `services.gradle.org`
(wrapper distribution), Maven Central and the Gradle Plugin Portal (most
dependencies), and `artifacts.unidata.ucar.edu` (the grib/netCDF
dependency) - none of which are reachable from a sandbox with a fixed
network allowlist. Vendoring the JUnit Jupiter jars under `libs/` (next to
the already-vendored `grib-4.3.jar`/`gifAnimation.jar`) so at least the
pure-function tests below can compile/run via plain `javac`/`java` is
planned but not done yet. Until then: write and reason through tests as
carefully as that constraint allows, but always get a real run (your own
machine, or CI) before relying on a new test.

## Extending this: pull pure logic out first

Most of `App.java`'s 12,000+ lines are the opposite of unit-testable -
`WIN3D.graphics`, live UI/mouse state, real network fetches. The
sustainable path, same one used in `solarchvision_bim` (see its own
`test/README.md`'s "Extending this" section, and the `convert_LocalToUTC`
extraction it describes) and now used twice here:

- **`RingSelectionTest.java`** tests `wantsRing1`/`wantsRing2`/
  `ringPointCount` - three small pure methods pulled directly out of
  `exportRunSamplesXML`'s inlined KM-ring logic, with no change to what
  that method actually does.
- **`NumericDecodeHelpersTest.java`** tests byte/bit-level decode helpers
  (`U_NUMx2`, `S_NUMx2`, `U_NUMx4`, `S_NUMx4`, `U_NUMx8`, `U_NUMxI`,
  `S_NUMxI`, `getNthBit`, `IntToBinary32`, `IEEE32`) that were *already*
  pure (no field reads) but had no tests calling them directly - only
  reachable indirectly through a full GRIB2 decode, where a regression in
  any one of them would surface only as "the whole grid came out wrong"
  rather than pointing at the actual broken function. (One of these,
  `U_NUMx8`, turned out to have a real latent bug this way - see its
  `@Disabled` test and comment for details - left flagged rather than
  silently fixed, since that's a production behavior change, not a test.)

When a piece of logic is worth testing but is tangled up in drawing code,
real I/O, or mutable shared state: pull the decision/math into its own
small method first (same signature-in, value-out shape as the examples
above), leave the call site calling it, then test the extracted piece.
Don't try to unit-test the tangled version directly.

## Coverage

`app/build.gradle` applies Gradle's own `jacoco` plugin - no separate
jar-fetching step the way `solarchvision_bim`'s `test/install_jacoco.sh`
needs (Processing sketches aren't a normal Gradle project; this already
is one). Every `./run_test.sh` run generates a report automatically
(`test` is `finalizedBy jacocoTestReport`), and prints a quick
instructions/branches/lines % summary straight to the console afterward -
no extra command to remember. The full report lands under
`app/build/reports/jacoco/test/`:

- `html/index.html` - browsable, per-class, source-highlighted
- `jacocoTestReport.xml` - machine-readable, for CI tooling (e.g. a
  coverage-diff or badge action)
- `jacocoTestReport.csv` - the same data, one row per class

CI (`ci-cd.yml`'s `./gradlew build`) generates this on every push the same
way, since `build` already runs `test`.

## Fixtures

`app/src/test/resources/grib2_solarchvision/*.grib2` holds real, binary
GRIB2 test fixtures - not hand-written. See `Grib2DecodeTest.java`'s own
doc comment for how `simple-packing-ramp-496pts.grib2` was built (ecCodes)
and independently verified (a standalone Python bit-unpacker) before being
committed, so its *correct* decode is known by a path with no dependency on
this project's own code.
