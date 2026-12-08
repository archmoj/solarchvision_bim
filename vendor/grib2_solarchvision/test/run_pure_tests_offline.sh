#!/usr/bin/env bash
#
# Runs grib2_solarchvision's dependency-free pure-function tests
# (NumericDecodeHelpersTest, RingSelectionTest, Grib2TimeFormatTest,
# Grib2DataDecodeTest, Grib2GeodesyTest, Grib2XmlUtilTest) with nothing but
# a plain javac/java - no Gradle, no network, no Processing/Guava/Unidata.
# See test/fallback-junit/README.md for why this exists and exactly what it
# does and doesn't cover (short version: Grib2NumericCodec.java,
# Grib2RingSelection.java, Grib2TimeFormat.java, Grib2DataDecode.java,
# Grib2Geodesy.java and Grib2XmlUtil.java, the production files these tests
# exercise, were deliberately written with zero external imports so this is
# possible at all - everything else in App.java pulls in a dependency
# graph that genuinely can't be vendored this way).
#
# Usage:
#   ./test/run_pure_tests_offline.sh
#
# Must be run from the project root (grib2_solarchvision/), since it
# builds paths relative to that.

set -euo pipefail
cd "$(dirname "$0")/.."   # project root

MAIN_SRC="app/src/main/java/grib2_solarchvision"
TEST_SRC="app/src/test/java/grib2_solarchvision"
FALLBACK_SRC="test/fallback-junit/src"
BUILD_DIR="build/offline-test"

JAVAC_BIN="javac"
JAVA_BIN="java"
if ! command -v javac >/dev/null 2>&1; then
  echo "error: javac not found on PATH. Install a JDK, e.g.:" >&2
  echo "         Ubuntu/Debian: sudo apt install default-jdk" >&2
  echo "         macOS:         brew install openjdk" >&2
  exit 1
fi

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

echo "==> Compiling the fallback JUnit stand-in"
"$JAVAC_BIN" -encoding UTF-8 -d "$BUILD_DIR" \
  "$FALLBACK_SRC/org/junit/jupiter/api/Test.java" \
  "$FALLBACK_SRC/org/junit/jupiter/api/Disabled.java" \
  "$FALLBACK_SRC/org/junit/jupiter/api/function/Executable.java" \
  "$FALLBACK_SRC/org/junit/jupiter/api/function/ThrowingSupplier.java" \
  "$FALLBACK_SRC/org/junit/jupiter/api/Assertions.java" \
  "$FALLBACK_SRC/TestRunner.java"

echo "==> Compiling the dependency-free production classes"
"$JAVAC_BIN" -encoding UTF-8 -cp "$BUILD_DIR" -d "$BUILD_DIR" \
  "$MAIN_SRC/Grib2NumericCodec.java" \
  "$MAIN_SRC/Grib2RingSelection.java" \
  "$MAIN_SRC/Grib2TimeFormat.java" \
  "$MAIN_SRC/Grib2DataDecode.java" \
  "$MAIN_SRC/Grib2Geodesy.java" \
  "$MAIN_SRC/Grib2XmlUtil.java" \
  "$MAIN_SRC/Grib2Projection.java" \
  "$MAIN_SRC/Grib2MathUtil.java"

echo "==> Compiling the pure-function tests"
"$JAVAC_BIN" -encoding UTF-8 -cp "$BUILD_DIR" -d "$BUILD_DIR" \
  "$TEST_SRC/NumericDecodeHelpersTest.java" \
  "$TEST_SRC/RingSelectionTest.java" \
  "$TEST_SRC/Grib2TimeFormatTest.java" \
  "$TEST_SRC/Grib2DataDecodeTest.java" \
  "$TEST_SRC/Grib2GeodesyTest.java" \
  "$TEST_SRC/Grib2XmlUtilTest.java" \
  "$TEST_SRC/Grib2ProjectionTest.java" \
  "$TEST_SRC/Grib2MathUtilTest.java"

echo "==> Running tests"
set +e
"$JAVA_BIN" -cp "$BUILD_DIR" TestRunner "$BUILD_DIR/grib2_solarchvision" grib2_solarchvision
TEST_EXIT_CODE=$?
set -e

exit "$TEST_EXIT_CODE"
