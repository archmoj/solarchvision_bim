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

`./gradlew` needs `services.gradle.org` (wrapper distribution), Maven
Central and the Gradle Plugin Portal (most dependencies), and
`artifacts.unidata.ucar.edu` (the grib/netCDF dependency) - none of which
are reachable from a sandbox with a fixed network allowlist. Vendoring
*all* of `App.java`'s own dependencies (Processing's core, Guava, the
Unidata grib jar, `libaec-jna`, `slf4j-simple`) just to compile it offline
isn't practical - but it also isn't necessary for the pure-function tests
specifically:

```sh
./test/run_pure_tests_offline.sh
```

compiles and runs `NumericDecodeHelpersTest`/`RingSelectionTest`/
`Grib2TimeFormatTest`/`Grib2DataDecodeTest`/`Grib2GeodesyTest`/
`Grib2XmlUtilTest`/`Grib2ProjectionTest`/`Grib2MathUtilTest` with nothing
but a plain `javac`/`java` - no Gradle, no network, no Processing. This
works because `Grib2NumericCodec.java`, `Grib2RingSelection.java`,
`Grib2TimeFormat.java`, `Grib2DataDecode.java`, `Grib2Geodesy.java`,
`Grib2XmlUtil.java`, `Grib2Projection.java` and `Grib2MathUtil.java` (the
production files these eight test classes exercise) were deliberately
written with **zero external imports**, specifically so this is possible;
see `test/fallback-junit/README.md` for exactly how. `Grib2DecodeTest`
and `AppDelegatesToCodecTest` still need a real `App`/`GRIB2CLASS`
(Processing), so they're Gradle-only - this fallback only ever covers the
dependency-free test classes, which is still real coverage for free
in any sandbox, this session's own included. Prefer `./run_test.sh`
whenever Gradle can actually reach its dependencies.

## Extending this: pull pure logic out first

Most of `App.java`'s 12,000+ lines are the opposite of unit-testable -
`WIN3D.graphics`, live UI/mouse state, real network fetches. The
sustainable path, same one used in `solarchvision_bim` (see its own
`test/README.md`'s "Extending this" section, and the `convert_LocalToUTC`
extraction it describes) and now used twice here:

- **`RingSelectionTest.java`** tests `Grib2RingSelection.wantsRing1`/
  `wantsRing2`/`ringPointCount` - three small pure methods pulled directly
  out of `exportRunSamplesXML`'s inlined KM-ring logic, with no change to
  what that method actually does (`App` keeps same-named wrapper methods
  delegating to them, so its own call site is unchanged).
- **`NumericDecodeHelpersTest.java`** tests `Grib2NumericCodec`'s byte/
  bit-level decode helpers (`U_NUMx2`, `S_NUMx2`, `U_NUMx4`, `S_NUMx4`,
  `U_NUMx8`, `U_NUMxI`, `S_NUMxI`, `getNthBit`, `IntToBinary32`, `IEEE32`)
  that were *already* pure (no field reads) but had no tests calling them
  directly - only reachable indirectly through a full GRIB2 decode, where
  a regression in any one of them would surface only as "the whole grid
  came out wrong" rather than pointing at the actual broken function.
  (One of these, `U_NUMx8`, turned out to have a real latent bug this way
  - an int shifted before being widened to long, masked to a 24-bit
  shift by Java's shift-amount rules, colliding with another term. It was
  first left `@Disabled` and flagged rather than silently fixed, since
  that's a production behavior change, not a test - then fixed once
  asked for; see `Grib2NumericCodec`'s own comment on `U_NUMx8` for the
  full explanation, and `uNumX8_largeMessageLength_needsHighBytes` for
  its now-enabled regression test.)

Four more candidates were pulled out the same way, each catching a real
coverage gap:

- **`Grib2TimeFormatTest.java`** tests `Grib2TimeFormat.validTimeString`'s
  calendar arithmetic (adding a forecast-hour offset to a model run's
  start time) - real month/year/leap-year rollovers (Dec 31 -> Jan 1, Feb
  28/29, an hour count past 24), the same class of bug as
  `solarchvision_bim`'s own `convert_LocalToUTC`. This had zero direct
  coverage before - only reachable indirectly through a full
  `exportRunSamplesXML` run.
- **`Grib2DataDecodeTest.java`** tests `Grib2DataDecode.decodeValue`, the
  actual GRIB2 simple-packing formula (`Y = (X * 2^E + R) / 10^D`) used at
  all four of `App.java`'s decode paths (plain, JPEG2000, PNG, CCSDS) -
  previously only reachable indirectly through a full `Grib2DecodeTest`
  run against a real GRIB2 message.
- **`Grib2GeodesyTest.java`** tests `Grib2Geodesy.destinationPoint`/
  `bearingBetween`/`dist_lon_lat` - before this, `RingSelectionTest` only
  checked ring point *counts*, never that a ring2 point actually lands at
  the right position/bearing.
- **`Grib2XmlUtilTest.java`** tests `Grib2XmlUtil.xmlEscape`/
  `splitNameAndUnit` - small, but `splitNameAndUnit` has real edge cases
  (no parens, an unmatched opening paren, a name that itself contains
  parens) that were untested before.

Two more candidates were pulled out after that, one of them a genuinely
significant find:

- **`Grib2ProjectionTest.java`** tests `Grib2Projection.getLonLat`/
  `getIxIy`, the forward/inverse coordinate transforms for all 4 map
  projections this decoder supports (plain lat/lon, rotated lat/lon,
  polar stereographic, Lambert conformal) - these run for every rendered
  pixel and every XML point-sample lookup, but had zero direct coverage
  before. Projection 0 (plain lat/lon) is simple enough to verify with
  independently-computed exact values; the other three are tested for
  *round-trip consistency* (`getIxIy(getLonLat(ix, iy))` should recover
  `(ix, iy)`), the same strategy used for `Grib2Geodesy`'s
  `destinationPoint`/`bearingBetween`. That round-trip test is what
  surfaced a real latent bug in the Lambert-conformal branch of
  `getIxIy`: one line (already marked suspicious by the original
  App.java author's own `// <<<<<<<<<<` comment, carried over verbatim)
  sends the longitude into a range that isn't equivalent under the
  formula's own periodicity, so the round trip comes back hundreds of
  grid cells off for realistic CONUS-scale Lambert parameters - reliably,
  even at the grid's own origin, not an edge case. Flagged and left
  `@Disabled` (`lambert_roundTrip_DOCUMENTS_A_LATENT_BUG`) rather than
  silently fixed, same convention as `U_NUMx8`; see
  `Grib2Projection.java`'s own comment on that line for the full
  write-up, and ask before fixing it - it changes real decoded output
  for any Lambert-conformal domain (e.g. NAM/RDPS-shaped grids).
- **`Grib2MathUtilTest.java`** tests `Grib2MathUtil.roundTo`/`isInside` -
  small, already-pure utility methods with no direct tests before.

All eight dependency-free files (`Grib2RingSelection`, `Grib2NumericCodec`,
`Grib2TimeFormat`, `Grib2DataDecode`, `Grib2Geodesy`, `Grib2XmlUtil`,
`Grib2Projection`, `Grib2MathUtil`) went one step further than a same-file
extraction, into their own files with zero external imports - see "No
network access right now" above for why (it's what makes
`run_pure_tests_offline.sh` possible at all). That's worth doing again
for the next candidate: if a future pure extraction also turns out
dependency-free, give it its own file the same way rather than leaving it
inside `App.java`, so it adds to what can be verified offline too.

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

CI (`ci-cd.yml`'s `build` job, `./gradlew build` step) generates this on
every push the same way, since `build` already runs `test`. Two more
steps right after it - `Publish coverage summary` and
`Upload coverage report` - turn that into a PR-visible coverage table
(instructions/branches/lines %, parsed from the same CSV
`jacocoCoverageSummary` above reads) and an `coverage-report` build
artifact (the HTML/XML/CSV report itself), mirroring
`solarchvision_bim`'s own `ci.yml` "Publish coverage summary"/"Upload
coverage report" steps - same CSV columns, same `awk` approach, since
JaCoCo's CSV format is the same whether it comes from this project's
Gradle plugin or `bim`'s `jacococli.jar`. Both run `if: always()`, so a
failing PR still shows what was (and wasn't) covered.

## Fixtures

`app/src/test/resources/grib2_solarchvision/*.grib2` holds real, binary
GRIB2 test fixtures - not hand-written. See `Grib2DecodeTest.java`'s own
doc comment for how `simple-packing-ramp-496pts.grib2` was built (ecCodes)
and independently verified (a standalone Python bit-unpacker) before being
committed, so its *correct* decode is known by a path with no dependency on
this project's own code.
