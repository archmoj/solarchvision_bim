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
#
# The first argument, if given, is passed to Gradle's --tests filter
# (https://docs.gradle.org/current/userguide/java_testing.html#test_filtering).
# Any further arguments are passed straight through to `gradlew test`
# (e.g. --info, to see this app's own println output during the run).
#
# Must be run from this directory (vendor/grib2_solarchvision), since it
# uses the project's own ./gradlew wrapper.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

TEST_FILTER="${1:-}"
shift || true

GRADLE_ARGS=(":app:test")
if [[ -n "$TEST_FILTER" ]]; then
  GRADLE_ARGS+=(--tests "$TEST_FILTER")
fi
GRADLE_ARGS+=("$@")

echo "Running: ./gradlew ${GRADLE_ARGS[*]}"
./gradlew "${GRADLE_ARGS[@]}"

echo
echo "HTML report: app/build/reports/tests/test/index.html"
