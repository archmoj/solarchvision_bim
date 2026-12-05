#!/usr/bin/env python3
"""Merge two or more grib2_solarchvision XML export files into one.

Used by xml-export.yml in two ways:
  1. Per-domain: merge the separate forecast-hour-window runs (e.g.
     begin=6 end=12 and begin=15 end=21) for a single domain into one
     file, so splitting a domain's run into smaller time windows (to
     keep per-job memory down) still produces one output per domain.
  2. Final collection: merge all per-domain files into a single
     combined output once every domain job has succeeded.

Every input is expected to be a well-formed grib2_solarchvision XML
export: one <?xml ...?> prolog, one <grib2_solarchvision> root, a
<parameter .../> legend block, then <sample ...>...</sample> records,
one per line (exactly what exportRunSamplesXML in App.java writes).
This script never parses or re-derives values - it only recombines
those same lines, so it stays correct even if the schema grows new
attributes.

<parameter> lines are de-duplicated by their id="..." attribute,
keeping the first copy seen (every input is expected to describe the
same parameter identically; this script does not try to reconcile a
mismatch, it just keeps whichever copy came first). <sample> lines
are concatenated as-is, in input-file order, then in each file's own
order - no re-sorting, no de-duplication, since two different time
windows or two different domains never produce the same sample line.

Usage:
  merge_xml_samples.py OUT.xml IN1.xml IN2.xml [IN3.xml ...]
"""

import re
import sys

PARAM_ID_RE = re.compile(r'<parameter\b[^>]*\bid="([^"]*)"')


def merge(input_paths):
    legend_by_id = {}  # id -> full "<parameter .../>" line, first-seen wins
    body_lines = []

    for path in input_paths:
        with open(path, "r", encoding="utf-8") as f:
            for raw_line in f:
                line = raw_line.rstrip("\n")
                stripped = line.strip()

                if stripped.startswith("<parameter"):
                    m = PARAM_ID_RE.search(stripped)
                    key = m.group(1) if m else stripped
                    legend_by_id.setdefault(key, line)
                elif stripped.startswith("<sample"):
                    body_lines.append(line)
                # <?xml ...?>, <grib2_solarchvision> and
                # </grib2_solarchvision> lines are skipped: this
                # script writes its own copy of each, once.

    out = []
    out.append('<?xml version="1.0" encoding="UTF-8"?>')
    out.append("<grib2_solarchvision>")
    out.extend(legend_by_id.values())
    out.extend(body_lines)
    out.append("</grib2_solarchvision>")
    return "\n".join(out) + "\n"


def main(argv):
    if len(argv) < 3:
        sys.stderr.write(
            "usage: merge_xml_samples.py OUT.xml IN1.xml IN2.xml [IN3.xml ...]\n"
        )
        return 2

    out_path = argv[1]
    input_paths = argv[2:]

    merged = merge(input_paths)

    with open(out_path, "w", encoding="utf-8") as f:
        f.write(merged)

    sys.stderr.write(
        "Merged %d file(s) -> %s (%d parameters, %d samples)\n"
        % (
            len(input_paths),
            out_path,
            merged.count("<parameter"),
            merged.count("<sample"),
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
