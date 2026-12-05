#!/usr/bin/env python3
"""Merge two or more grib2_solarchvision XML export files into one.

Used by xml-export.yml in two ways:
  1. Per-domain: merge the separate forecast-hour-window runs (e.g.
     begin=6 end=12 and begin=15 end=21) for a single domain/location
     into one file, so splitting a domain's run into smaller time
     windows (to keep per-job memory down) still produces one output
     per domain/location.
  2. Final collection: merge all per-domain files *for one location*
     into a single combined output once every domain job has
     succeeded. Every input passed to one invocation of this script is
     expected to be for the same location (the shell step calling this
     groups files by location before invoking it, once per location) -
     see xml-export.yml's collect-all-models job.

Every input is expected to be a well-formed grib2_solarchvision XML
export: one <?xml ...?> prolog, one <grib2_solarchvision name="..."
latitude="..." longitude="..."> root, a <head> block holding the
<parameter .../> and <model .../> legend lines, then a <body> block
of <sample ...>...</sample> records, one per line (exactly what
exportRunSamplesXML in App.java writes). This script never parses or
re-derives values - it only recombines those same lines, so it stays
correct even if the schema grows new attributes.

<parameter> and <model> lines are de-duplicated by their id="..."
attribute, keeping the first copy seen (every input is expected to
describe the same parameter/model identically; this script does not
try to reconcile a mismatch, it just keeps whichever copy came first).
<sample> lines are concatenated as-is, in input-file order, then in
each file's own order - no re-sorting, no de-duplication, since two
different time windows or two different domains never produce the
same sample line.

The root's own name/latitude/longitude are taken from the first input
file that has them and reused for the merged output - every input is
expected to agree, since they're all for the same location by
construction; a mismatch is reported to stderr rather than silently
picking one, since that would mean files for two different locations
got merged together by mistake.

Usage:
  merge_xml_samples.py OUT.xml IN1.xml IN2.xml [IN3.xml ...]
"""

import re
import sys

PARAM_ID_RE = re.compile(r'<parameter\b[^>]*\bid="([^"]*)"')
MODEL_ID_RE = re.compile(r'<model\b[^>]*\bid="([^"]*)"')
ROOT_ATTRS_RE = re.compile(
    r'<grib2_solarchvision\b[^>]*\bname="([^"]*)"[^>]*\blatitude="([^"]*)"[^>]*\blongitude="([^"]*)"'
)


def merge(input_paths):
    legend_by_id = {}  # id -> full "<parameter .../>" line, first-seen wins
    model_by_id = {}  # id -> full "<model .../>" line, first-seen wins
    body_lines = []
    root_attrs = None  # (name, latitude, longitude) from the first file that has them

    for path in input_paths:
        with open(path, "r", encoding="utf-8") as f:
            for raw_line in f:
                line = raw_line.rstrip("\n")
                stripped = line.strip()

                if stripped.startswith("<parameter"):
                    m = PARAM_ID_RE.search(stripped)
                    key = m.group(1) if m else stripped
                    legend_by_id.setdefault(key, line)
                elif stripped.startswith("<model"):
                    m = MODEL_ID_RE.search(stripped)
                    key = m.group(1) if m else stripped
                    model_by_id.setdefault(key, line)
                elif stripped.startswith("<sample"):
                    body_lines.append(line)
                elif stripped.startswith("<grib2_solarchvision "):
                    m = ROOT_ATTRS_RE.search(stripped)
                    if m is not None:
                        this_attrs = m.groups()
                        if root_attrs is None:
                            root_attrs = this_attrs
                        elif this_attrs != root_attrs:
                            sys.stderr.write(
                                "WARNING: %s's root (name=%r latitude=%r longitude=%r) "
                                "disagrees with an earlier input's (name=%r latitude=%r "
                                "longitude=%r) - files for two different locations may "
                                "have been merged together by mistake.\n"
                                % (path, this_attrs[0], this_attrs[1], this_attrs[2],
                                   root_attrs[0], root_attrs[1], root_attrs[2])
                            )
                # <?xml ...?>, the root close tag, and <head>/</head>/
                # <body>/</body> are skipped here: this script writes
                # its own copy of each, once.

    out = []
    out.append('<?xml version="1.0" encoding="UTF-8"?>')
    if root_attrs is not None:
        name, latitude, longitude = root_attrs
        out.append(
            '<grib2_solarchvision name="%s" latitude="%s" longitude="%s">'
            % (name, latitude, longitude)
        )
    else:
        # No input carried root attributes (e.g. an older export, or a
        # malformed input) - fall back to a bare root rather than
        # failing the merge outright.
        out.append("<grib2_solarchvision>")
    out.append("  <head>")
    out.extend(legend_by_id.values())
    out.extend(model_by_id.values())
    out.append("  </head>")
    out.append("  <body>")
    out.extend(body_lines)
    out.append("  </body>")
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
        "Merged %d file(s) -> %s (%d parameters, %d models, %d samples)\n"
        % (
            len(input_paths),
            out_path,
            merged.count("<parameter"),
            merged.count("<model"),
            merged.count("<sample"),
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
