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
#   ./run_test.sh grib2_solarchvision.Grib2DecodeTest -f   # force re-execution,
#                                                          # ignoring Gradle's
#                                                          # up-to-date cache
#
# The first argument, if given, is passed to Gradle's --tests filter
# (https://docs.gradle.org/current/userguide/java_testing.html#test_filtering).
# Any further arguments are passed through to `gradlew test` (e.g. --info,
# to see this app's own println output during the run), EXCEPT -f/--force,
# which this script translates to Gradle's real "--rerun-tasks" flag.
#
# Why -f/--force exists: Gradle's test task is cached/up-to-date-checked
# like any other task, so after a passing run, re-running the *same*
# command again can silently report success without re-executing anything
# ("X up-to-date", no "tests completed" line). -f/--force guarantees the
# tests actually run. ("--rerun" on its own is NOT a real Gradle flag - it's
# silently ignored, which looks like a real rerun but isn't; that mistake is
# exactly why this flag exists here instead of leaving it to Gradle's raw
# --rerun-tasks, which is easy to mistype or forget.)
#
# Must be run from this directory (vendor/grib2_solarchvision), since it
# uses the project's own ./gradlew wrapper.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

TEST_FILTER="${1:-}"
shift || true

PASSTHROUGH_ARGS=()
for arg in "$@"; do
  if [[ "$arg" == "-f" || "$arg" == "--force" ]]; then
    PASSTHROUGH_ARGS+=(--rerun-tasks)
  else
    PASSTHROUGH_ARGS+=("$arg")
  fi
done

GRADLE_ARGS=(":app:test")
if [[ -n "$TEST_FILTER" ]]; then
  GRADLE_ARGS+=(--tests "$TEST_FILTER")
fi
GRADLE_ARGS+=("${PASSTHROUGH_ARGS[@]}")

echo "Running: ./gradlew ${GRADLE_ARGS[*]}"
./gradlew "${GRADLE_ARGS[@]}"

echo
echo "HTML report: app/build/reports/tests/test/index.html"
