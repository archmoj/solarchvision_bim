#!/usr/bin/env bash
#
# Run grib2_solarchvision's JUnit test suite via the Gradle wrapper.
#
# Usage:
#   ./run_test.sh                                        # run every test
#   ./run_test.sh grib2_solarchvision.Grib2DecodeTest     # run one test class
#   ./run_test.sh grib2_solarchvision.Grib2DecodeTest.decodesSimplePackingGridAgainstKnownRamp
#                                                          # run one test method
#   ./run_test.sh "" --info                               # all tests, verbose
#   ./run_test.sh grib2_solarchvision.Grib2DecodeTest -c   # allow Gradle's
#                                                          # up-to-date cache
#                                                          # (fast, but can
#                                                          # skip re-running)
#
# The first argument, if given, is passed to Gradle's --tests filter
# (https://docs.gradle.org/current/userguide/java_testing.html#test_filtering).
# Any further arguments are passed through to `gradlew test` (e.g. --info,
# to see this app's own println output during the run), EXCEPT -c/--cached
# (see below) and -f/--force, which are handled by this script and not
# passed to Gradle.
#
# By default this script ALWAYS passes Gradle's "--rerun-tasks" flag, so
# every run genuinely re-executes the tests. Without that, Gradle treats the
# test task like any other cached/up-to-date-checked task: running the exact
# same command twice in a row can silently report success on the second run
# without re-executing anything at all ("X up-to-date", no "tests completed"
# line) - which is exactly the kind of ambiguous result that prompted adding
# the testLogging/afterSuite summary to app/build.gradle in the first place.
# Forcing a real run by default removes that ambiguity entirely, rather than
# relying on remembering a flag.
#
# -f/--force is still accepted (and is now simply the default - a no-op) so
# older invocations that already use it keep working.
#
# -c/--cached opts back INTO Gradle's normal caching, for the rare case
# where you deliberately want a fast no-op confirmation that nothing has
# changed since the last real run, rather than a fresh execution.
#
# ("--rerun" on its own is NOT a real Gradle flag - it's silently ignored,
# which looks like a real rerun but isn't. That mistake is exactly why this
# script handles -f/-c itself instead of leaving the raw Gradle flag name to
# be typed - and remembered correctly - every time.)
#
# Must be run from this directory (vendor/grib2_solarchvision), since it
# uses the project's own ./gradlew wrapper.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

TEST_FILTER="${1:-}"
shift || true

FORCE_RERUN=1
PASSTHROUGH_ARGS=()
for arg in "$@"; do
  case "$arg" in
    -f|--force)
      FORCE_RERUN=1
      ;;
    -c|--cached)
      FORCE_RERUN=0
      ;;
    *)
      PASSTHROUGH_ARGS+=("$arg")
      ;;
  esac
done

GRADLE_ARGS=(":app:test")
if [[ -n "$TEST_FILTER" ]]; then
  GRADLE_ARGS+=(--tests "$TEST_FILTER")
fi
if [[ "$FORCE_RERUN" == "1" ]]; then
  GRADLE_ARGS+=(--rerun-tasks)
fi
GRADLE_ARGS+=("${PASSTHROUGH_ARGS[@]}")

echo "Running: ./gradlew ${GRADLE_ARGS[*]}"
./gradlew "${GRADLE_ARGS[@]}"

echo
echo "HTML report: app/build/reports/tests/test/index.html"
