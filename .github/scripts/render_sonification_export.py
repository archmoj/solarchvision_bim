#!/usr/bin/env python3
"""Generates a tiny .svs script for one NAEFS station, relocates STATION
there, downloads and loads that station's live NAEFS ensemble forecast,
then runs "Export Sonification > Well-Tempered Variations" (command/
commands.json) to produce all 5 modes' own .mid/.musicxml/.png trio (15
files total) - then runs it headlessly through the same USER=AUTO/RUN=
mechanism test/image/make_baseline.py already uses for command/test/
*.svs, reusing that script's own Processing-launcher logic rather than
duplicating it (screenshots_since() itself is NOT reusable here - it
only globs for screenshot PNGs under projects/*/export/screenshots, not
the .mid/.musicxml/.png trio this script's own export writes directly
under projects/*/export/ - see export_files_since() below instead).

Modeled closely on this same directory's render_sample_building.py,
which does the equivalent thing for a *geometry* render off a
downloaded grib2_solarchvision XML export; this script's own analogue
is a *sonification* export off a live, directly-downloaded NAEFS
ensemble forecast (downloadNAEFS.pde's own download_NAEFS(), no
upstream XML-export job or artifact needed first - NAEFS is this
repo's own standalone download, unlike the grib2_solarchvision/xml-
export.yml pipeline render_sample_building.py's own location list was
borrowed from).

Why the command sequence below is what it is (confirmed by reading the
actual source, not guessed):
  - SetLatLon moves STATION and (via reloadClimateDataIfStationMovedAway(),
    updateNAEFS.pde) re-derives STATION.naefsForecastFilename for the
    new location, since the move here is a genuine relocation (Toronto
    startup default -> Montreal/Vancouver), past whatever "nearby"
    threshold that function gates the re-derivation on.
  - SetStationCity (actions.pde) is this repo's own scripted equivalent
    of clicking a station marker on the map - the one thing SetLatLon's
    own relocation path does NOT do on its own (see that command's own
    comment in actions.pde/other-menu-commands.md for the full story) -
    without it, every exported filename here would still read
    "..._Toronto_..." regardless of which station this run actually
    downloaded and rendered.
  - SetProjectName, with no argument, blanks ProjectName (actions.pde) -
    otherwise "Revision_" + RunStamp, a different, meaningless
    timestamp on every run, baked into every export filename's own
    leading segment (sonificationExportFilenameStem(),
    exportSonificationMidi.pde). Blanking it here means this script's
    own filenames stay keyed off exactly the things that make them
    distinct for naefs-sonification-video.yml's own purposes - data
    source, station, layer, mode, day - rather than carrying a run
    timestamp that's otherwise meaningless once this script's own
    marker_time/export_files_since() below has already done the actual
    "which files came from this run" job. Leaves one leading underscore
    in every filename (ProjectName's own trailing separator) - see that
    command's own comment/doc entry for why.
  - "Download NAEFS Forecast" is what actually reaches the network
    (download_NAEFS(), downloadNAEFS.pde) - "Use NAEFS Forecast"'s own
    update_NAEFS() (updateNAEFS.pde) only ever LOADS an already-
    downloaded local file and prints "FILE NOT FOUND" otherwise, so
    skipping the download step would silently produce an empty export
    rather than failing loudly.
  - "Use NAEFS Forecast" switches currentDataSource and loads the just-
    downloaded file.
  - "Tiered Box Building" + "Prebake Viewport" is the same STUDY-
    population pairing every other sonification test script in this
    repo already uses (command/test/sonification_piano_roll.svs) to
    bake the NORMAL()-computed per-hour statistics plotHourly()/
    plotMusicSheet()/exportSonificationMidi() all read - without it,
    every column would be skipped as undefined.
  - "Export Sonification > Well-Tempered Variations" is the one action
    that does the rest (actions.pde): switches to Display All Viewports
    if needed, cycles through all 5 modes, and writes each mode's own
    PNG-headed .mid/.musicxml pair.

Usage:
  render_sonification_export.py NAME LAT LON OUT_DIR [TEST_DAY] [TEST_HOUR]

  NAME        A plain station/city label with no spaces (SetStationCity's
              own single-token convention, matching how every other
              scripted station setter in this repo - SetClimate
              EngineeringFilename et al - already takes its argument),
              e.g. Toronto, Montreal, Vancouver. Embedded verbatim in
              every exported filename (STATION.getCity()) and used
              (lowercased) as this run's own .svs filename.
  LAT, LON    Decimal degrees, SetLatLon's own argument order.
  OUT_DIR     Where to copy the resulting 15 export files (.mid/
              .musicxml/.png x5 modes).
  TEST_DAY    Optional day-of-month override (UTC, same month/year as
              today), mirroring xml-export.yml's own "day" workflow_
              dispatch input - leave blank/omitted to use today's real
              UTC date.
  TEST_HOUR   Optional hour-of-day override (UTC, 0-23) - leave blank/
              omitted to use the current UTC hour. Has no bearing on
              which NAEFS cycle gets downloaded (that's naefs_cycle.py's
              own "most recent published 00Z" policy, already baked
              into the day this script is called with); this is purely
              the in-scene clock Hour command sets, same as every other
              .svs script in this repo pins one for.

Needs the same PROCESSING_HOME/input-command-projects-symlink setup
image-tests.yml's generate-images job already does - see
test/image/README.md. Needs real network access to
https://dd.weather.gc.ca (NAEFS's own download host, downloadNAEFS.pde)
at run time - this script does NOT work in a sandboxed/offline
environment the way render_sample_building.py's XML-already-downloaded
approach does.
"""
import datetime
import glob
import os
import shutil
import subprocess
import sys
import time

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(REPO_ROOT, "test", "image"))
from make_baseline import find_processing_java  # noqa: E402

SCRATCH_DIR = os.path.join(REPO_ROOT, "command", "sonification-export")

# Folder_Project is hardcoded to projects/model-01 regardless of which
# station/city is active (updateFolders.pde) - every run of this script,
# whatever city it's rendering, writes under this same one project
# folder. Fine for CI: each city's own GitHub Actions job runs on its
# own isolated fresh checkout, so there's no cross-city collision here
# the way there would be running two cities back to back on one
# checkout (this script is not safe to call twice in a row against the
# same checkout without clearing projects/model-01/export/ between
# calls, for that same reason - the naefs-sonification-video.yml
# workflow that drives this script takes care of that between modes/
# cities itself).
EXPORT_ROOTS = [
    os.path.join(REPO_ROOT, "projects", "model-01", "export"),
    os.path.join(REPO_ROOT, "src", "solarchvision_bim", "projects", "model-01", "export"),
]

EXPORT_EXTENSIONS = (".mid", ".musicxml", ".png")

SVS_TEMPLATE = """\
# Generated by .github/scripts/render_sonification_export.py - relocates
# STATION to {name} ({lat}, {lon}), downloads and loads that station's
# live NAEFS ensemble forecast, and exports all 5 sonification modes'
# own .mid/.musicxml/.png trio. See that script's own module docstring
# for the full reasoning behind every line below.
Year {year}
Month {month}
Day {day}
Hour {hour}

SetLatLon {lat} {lon}
SetStationCity {name}
SetProjectName
=======

Download NAEFS Forecast
=======

Use NAEFS Forecast
=======

Tiered Box Building
Prebake Viewport
=======

Export Sonification > Well-Tempered Variations
"""


def main():
    if len(sys.argv) not in (5, 6, 7):
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    name, lat, lon, out_dir = sys.argv[1:5]
    test_day = sys.argv[5].strip() if len(sys.argv) >= 6 else ""
    test_hour = sys.argv[6].strip() if len(sys.argv) == 7 else ""
    if " " in name:
        print(f"error: NAME must be a single token with no spaces (got {name!r})", file=sys.stderr)
        sys.exit(2)

    now = datetime.datetime.now(datetime.timezone.utc)
    year, month, day, hour = now.year, now.month, now.day, now.hour
    if test_day:
        day = int(test_day)
    if test_hour:
        hour = int(test_hour)

    os.makedirs(SCRATCH_DIR, exist_ok=True)
    svs_path = os.path.join(SCRATCH_DIR, f"{name.lower()}.svs")
    with open(svs_path, "w", encoding="utf-8") as f:
        f.write(SVS_TEMPLATE.format(
            name=name, lat=lat, lon=lon,
            year=year, month=month, day=day, hour=hour,
        ))
    print(f"generated {svs_path} (station {name} @ {lat},{lon}, scene date {year}-{month:02d}-{day:02d} {hour:02d}:00)")

    exe = find_processing_java()
    sketch_arg = os.path.relpath(os.path.join(REPO_ROOT, "src", "solarchvision_bim"), REPO_ROOT)
    run_arg = f"RUN={os.path.relpath(svs_path, REPO_ROOT)}"

    marker_time = time.time()
    proc = subprocess.run(
        [exe, "cli", f"--sketch={sketch_arg}", "--run", "USER=AUTO", run_arg],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
    )
    if proc.stdout:
        print(proc.stdout, end="" if proc.stdout.endswith("\n") else "\n")
    if proc.returncode != 0:
        print(f"note: Processing exited {proc.returncode}")

    exported = export_files_since(marker_time)
    if not exported:
        print(f"error: no sonification export files produced for {name}", file=sys.stderr)
        sys.exit(1)
    if len(exported) != 15:
        print(f"warning: expected 15 export files (5 modes x .mid/.musicxml/.png), got {len(exported)}: {exported}", file=sys.stderr)

    os.makedirs(out_dir, exist_ok=True)
    for path in exported:
        dest = os.path.join(out_dir, os.path.basename(path))
        shutil.copyfile(path, dest)
        print(f"captured: {dest} (from {path})")


def export_files_since(marker_time):
    """Every sonification export file this run produced, oldest first:
    all *.mid/*.musicxml/*.png directly under any of EXPORT_ROOTS (NOT
    recursive - unlike screenshots_since()'s own **/*.png, which has to
    reach into a RunStamp subfolder, these land straight in .../export/
    itself, saveImage.pde/exportSonificationMidi.pde/
    exportSonificationMusicXML.pde's own Folder_Export) with an mtime
    after marker_time. Deliberately NOT reusing make_baseline.py's own
    screenshots_since() - that helper is hardcoded to PNGs under a
    .../export/screenshots/ subtree, which only ever holds the
    REC.png/"Save PNG Time Graph" style screenshots, not this feature's
    own .mid/.musicxml files (or its own header PNGs, which land
    straight in .../export/ too, one level up from screenshots/ - see
    sonificationHeaderPngFilename(), exportSonificationMusicXML.pde)."""
    found = []
    for root in EXPORT_ROOTS:
        if not os.path.isdir(root):
            continue
        for entry in os.listdir(root):
            if not entry.lower().endswith(EXPORT_EXTENSIONS):
                continue
            path = os.path.join(root, entry)
            if not os.path.isfile(path):
                continue
            try:
                mtime = os.path.getmtime(path)
            except OSError:
                continue
            if mtime > marker_time:
                found.append((mtime, path))
    found.sort(key=lambda item: item[0])
    return [path for _, path in found]


if __name__ == "__main__":
    main()
