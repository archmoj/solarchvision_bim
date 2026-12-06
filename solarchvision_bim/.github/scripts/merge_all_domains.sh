#!/usr/bin/env bash
#
# Merges every "<domain>-xml-output-<begin>-<end>-bim" artifact already
# downloaded under all-xml/ into one <RUNSTAMP>_<LOCATION>_all-models.xml
# per location, via vendor/grib2_solarchvision's own merge_xml_samples.py.
#
# Shared by xml-export.yml's collect-all-models job for two different
# calls over the same input directory at two different moments: a quick
# "preliminary" merge of whatever export-domains already produced, run
# right after the QA reconcile step and before any repair attempt - so a
# consumer that wants speed over completeness doesn't have to wait on a
# repair step that might take a while - and the authoritative "final"
# merge, run again after repair (if any ran), which is what actually
# gets the full 16-day retention and is the one this pipeline treats as
# the real output. Same merge logic either way; only the output
# directory and what happens on zero input files differ.
#
# Usage: merge_all_domains.sh OUT_DIR [--fail-on-empty]
#
# Run with CWD = vendor/grib2_solarchvision (xml-export.yml's own
# working-directory for both merge steps) - every path below is
# relative to that, same as the merge logic this replaces.
set -euo pipefail

OUT_DIR="$1"
MODE="${2:-}"

shopt -s nullglob
mkdir -p "$OUT_DIR"
ALL_FILES=(all-xml/*/*.xml)

if [ "${#ALL_FILES[@]}" -eq 0 ]; then
  if [ "$MODE" = "--fail-on-empty" ]; then
    echo "::error::No domain XML artifacts were found to merge - every export-domains matrix instance must have failed (or export-domains itself was skipped, e.g. because build failed). Nothing to merge." >&2
    exit 1
  fi
  echo "Nothing to merge into $OUT_DIR yet (0 files present) - skipping."
  exit 0
fi

echo "Merging ${#ALL_FILES[@]} domain/range XML file(s) into $OUT_DIR (some domains or ranges may be missing if any export-domains matrix instances failed)."

RUNSTAMP=$(basename "${ALL_FILES[0]}" | grep -oE '^[0-9]+')

# Every filename is "<RUNSTAMP>_<DOMAIN>_<LOCATION>.xml". Both <DOMAIN>
# and <LOCATION> can contain underscores (no current domain does, but
# nothing guarantees a future one - e.g. a wave model - won't), so
# instead of guessing that boundary from the filename's own underscore
# structure, read the real location names straight from
# XML_config.txt's own stationAndNearbyPoints+= lines - the actual
# source of every <LOCATION> - longest name first, so one location name
# can never be mistaken for a trailing suffix of another.
KNOWN_LOCATIONS=$(grep -oE '^stationAndNearbyPoints\+=.*' test/grid/XML_config.txt \
  | awk -F, '{print $NF}' | awk '{ print length, $0 }' | sort -rn | cut -d' ' -f2-)

declare -A FILES_BY_LOCATION
for f in "${ALL_FILES[@]}"; do
  base=$(basename "$f" .xml)
  for LOC in $KNOWN_LOCATIONS; do
    case "$base" in
      *_"$LOC")
        FILES_BY_LOCATION["$LOC"]+="$f "
        continue 2
        ;;
    esac
  done
  echo "::warning::$f doesn't end in any location listed in test/grid/XML_config.txt - skipping it."
done

for LOC in "${!FILES_BY_LOCATION[@]}"; do
  python3 .github/scripts/merge_xml_samples.py \
    "$OUT_DIR/${RUNSTAMP}_${LOC}_all-models.xml" \
    ${FILES_BY_LOCATION[$LOC]}
done
