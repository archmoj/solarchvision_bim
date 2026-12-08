# Fallback JUnit (for when the real jar isn't reachable)

Same idea as [`solarchvision_bim`'s own
`test/fallback-junit/`](../../../test/fallback-junit/README.md), adapted
for `grib2_solarchvision`'s own, narrower need.

The real `./gradlew :app:test` needs `services.gradle.org` (wrapper
distribution), Maven Central / the Gradle Plugin Portal (most
dependencies, JUnit Jupiter included), and `artifacts.unidata.ucar.edu`
(the grib/netCDF dependency) - unreachable from a sandboxed coding-agent
session with a fixed network egress allowlist (confirmed by trying, more
than once, in the session that added this).

Unlike `solarchvision_bim`, there's no way to vendor *all* of
`App.java`'s own dependencies here - Processing's core, Guava, the
Unidata grib jar, `libaec-jna`, `slf4j-simple` - that's a much bigger
undertaking than this directory is for. Instead,
[`Grib2NumericCodec.java`](../../app/src/main/java/grib2_solarchvision/Grib2NumericCodec.java)
and
[`Grib2RingSelection.java`](../../app/src/main/java/grib2_solarchvision/Grib2RingSelection.java)
hold the logic that's already dependency-free (no Processing/Guava/etc.
imports - see their own doc comments) in their own small files, separate
from `App.java`, specifically so *those* can be compiled and tested with
nothing but a plain `javac`/`java` - no Gradle, no network, anywhere.
This directory is the minimal JUnit 5 API stand-in that makes that
possible: just `@Test`, `@Disabled`, and `Assertions` - the handful of
pieces `NumericDecodeHelpersTest.java`/`RingSelectionTest.java` actually
use - plus a small reflection-based runner playing the role of
`org.junit.platform.console.ConsoleLauncher`.

**This is a fallback, not a replacement, and it only covers two test
files.** `Grib2DecodeTest.java` (needs a real `App`/`GRIB2CLASS`, hence
Processing) and `AppDelegatesToCodecTest.java` (same) still need the real
Gradle build. Prefer `./run_test.sh` whenever Gradle can actually reach
its dependencies - reach for this specifically when it can't.

## Layout

```
test/fallback-junit/
  README.md              (this file)
  src/
    org/junit/jupiter/api/Test.java
    org/junit/jupiter/api/Disabled.java
    org/junit/jupiter/api/Assertions.java
    org/junit/jupiter/api/function/Executable.java
    org/junit/jupiter/api/function/ThrowingSupplier.java
    TestRunner.java       (the ConsoleLauncher stand-in)
```

## Using it

```sh
./test/run_pure_tests_offline.sh
```

runs the whole thing end to end: compiles `Grib2NumericCodec.java`/
`Grib2RingSelection.java`, this stub, and
`NumericDecodeHelpersTest.java`/`RingSelectionTest.java` against it, then
runs the result through `TestRunner`. No Gradle, no Processing, no
network - see that script's own header for exactly what it does.

## Extending it

If a future dependency-free pure-function test file needs an
`Assertions` method/overload that isn't here yet, or per-test setup
(`@BeforeEach`), the compiler error (or, for `@BeforeEach`,
`solarchvision_bim`'s own `TestRunner.java`, which already supports it)
says exactly what to add.
