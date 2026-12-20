#!/usr/bin/env python3
"""Generates a tiny .svs script for one station, relocates STATION
there, loads that station's own data for the chosen DATA_SOURCE, then
runs "Export Sonification > Well-Tempered Variations" (command/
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
is a *sonification* export, either off a live, directly-downloaded
NAEFS ensemble forecast (downloadNAEFS.pde's own download_NAEFS(), no
upstream XML-export job or artifact needed first - NAEFS is this
repo's own standalone download, unlike the grib2_solarchvision/xml-
export.yml pipeline render_sample_building.py's own location list was
borrowed from) or off one of each city's own bundled CWEEDS/TMY-CWEC
station files (input/climate/CWEEDS/, input/climate/TMYEPW/ - no
download at all, see DATA_SOURCE below).

Why the command sequence below is what it is (confirmed by reading the
actual source, not guessed):
  - SetLatLon moves STATION and (via reloadClimateDataIfStationMovedAway(),
    updateNAEFS.pde) re-derives STATION.naefsForecastFilename for the
    new location, since the move here is a genuine relocation (Toronto
    startup default -> Montreal/Vancouver), past whatever "nearby"
    threshold that function gates the re-derivation on. Harmless for
    the two climate DATA_SOURCE values too - neither
    load_climateEngineering() nor load_climateTypicalYear() (loadClimate
    Engineering.pde/loadClimateTypicalYear.pde) ever touches STATION's
    own lat/lon, so this call stays authoritative regardless of which
    DATA_SOURCE this run uses.
  - SetStationCity (actions.pde) is this repo's own scripted equivalent
    of clicking a station marker on the map - the one thing SetLatLon's
    own relocation path does NOT do on its own (see that command's own
    comment in actions.pde/other-menu-commands.md for the full story) -
    without it, every exported filename here would still read
    "..._Toronto_..." regardless of which station this run actually
    downloaded/loaded and rendered.
  - SetProjectName, with no argument, blanks ProjectName (actions.pde) -
    otherwise "Revision_" + RunStamp, a different, meaningless
    timestamp on every run, baked into every export filename's own
    leading segment (sonificationExportFilenameStem(),
    exportSonificationMidi.pde). Blanking it here means this script's
    own filenames stay keyed off exactly the things that make them
    distinct for sonification-exports-and-videos.yml's own purposes - data
    source, station, layer, mode, day - rather than carrying a run
    timestamp that's otherwise meaningless once this script's own
    marker_time/export_files_since() below has already done the actual
    "which files came from this run" job. Leaves one leading underscore
    in every filename (ProjectName's own trailing separator) - see that
    command's own comment/doc entry for why.
  - For DATA_SOURCE "naefs_forecast" (the default): "Download NAEFS
    Forecast" is what actually reaches the network (download_NAEFS(),
    downloadNAEFS.pde) - "Use NAEFS Forecast"'s own update_NAEFS()
    (updateNAEFS.pde) only ever LOADS an already-downloaded local file
    and prints "FILE NOT FOUND" otherwise, so skipping the download step
    would silently produce an empty export rather than failing loudly.
    "Use NAEFS Forecast" switches currentDataSource and loads the just-
    downloaded file.
  - For DATA_SOURCE "climate_engineering": SetClimateEngineeringFilename
    CLIMATE_FILENAME picks one of that city's own bundled CWEEDS station
    files (input/climate/CWEEDS/, no ".WY3" - update_climateEngineering()
    appends that itself) by its exact filename, same scripted stand-in
    for a station-marker click SetStationCity above is for STATION.city
    (see that command's own comment, actions.pde). "Update Climate
    Engineering" (not "Use" - there's no "Use Climate Engineering"
    action, only "Update") switches currentDataSource and actually reads
    the file; no download step exists or is needed here at all - CWEEDS
    data in this repo is only ever a bundled file, never a network
    download.
  - For DATA_SOURCE "climate_typical_year": the same idea, one level
    over - SetClimateTypicalYearFilename CLIMATE_FILENAME picks one of
    that city's own bundled TMY/CWEC station files
    (input/climate/TMYEPW/, no ".epw"), then "Update Climate Typical
    Year" reads it. A real "Download Climate Typical Year" action does
    exist for this data source (unlike Climate Engineering), but isn't
    used here - the bundled file already covers this script's own 3
    cities, so there's no need to reach the network for them.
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

Why the scene date (the Year/Month/Day/Hour header) differs by
DATA_SOURCE: a NAEFS forecast is tied to one real calendar day - the
cycle it was issued for - so that header is today's (or TEST_DAY's) own
real date, same as ever. CWEEDS and TMY/CWEC are both climate-normal
datasets assembled from many years of history with no one real calendar
year of their own (same reasoning sonificationFirstDayStamp()'s own
comment, exportSonificationMidi.pde, already gives for why their
exported filenames carry no year) - "today" would be an arbitrary,
meaningless anchor for where their sonification's own day-by-day window
starts. December 21 (the Northern Hemisphere's winter solstice, the
year's longest night) is a real, meaningful anchor instead, so both
climate DATA_SOURCE values pin the scene date's Month/Day to it
regardless of TEST_DAY (which only ever means something for picking a
NAEFS forecast cycle).

Usage:
  render_sonification_export.py NAME LAT LON OUT_DIR [TEST_DAY] [TEST_HOUR] [DATA_SOURCE] [CLIMATE_FILENAME]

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
              UTC date. Only meaningful for DATA_SOURCE "naefs_forecast"
              (which NAEFS cycle to use) - ignored for the two climate
              DATA_SOURCE values, whose scene date is always pinned to
              December 21 regardless (see this module's own docstring).
  TEST_HOUR   Optional hour-of-day override (UTC, 0-23) - leave blank/
              omitted to use the current UTC hour. Has no bearing on
              which NAEFS cycle gets downloaded (that's naefs_cycle.py's
              own "most recent published 00Z" policy, already baked
              into the day this script is called with); this is purely
              the in-scene clock Hour command sets, same as every other
              .svs script in this repo pins one for - used the same way
              regardless of DATA_SOURCE.
  DATA_SOURCE One of "naefs_forecast" (the default - leave blank/omitted
              for the original, unchanged behavior), "climate_engineering",
              or "climate_typical_year".
  CLIMATE_FILENAME
              Required when DATA_SOURCE is "climate_engineering" or
              "climate_typical_year": the exact bundled station filename
              (no extension) SetClimateEngineeringFilename/
              SetClimateTypicalYearFilename expects - e.g.
              "CAN_ON_TORONTO-INTL-A_6158731_CWEEDS2011_1998-2017" (
              input/climate/CWEEDS/) or "CAN_ON_Toronto.716240_CWEC" (
              input/climate/TMYEPW/). Ignored (may be left blank) for
              DATA_SOURCE "naefs_forecast".

Needs the same PROCESSING_HOME/input-command-projects-symlink setup
image-tests.yml's generate-images job already does - see
test/image/README.md. DATA_SOURCE "naefs_forecast" needs real network
access to https://dd.weather.gc.ca (NAEFS's own download host,
downloadNAEFS.pde) at run time - this script does NOT work for that
DATA_SOURCE in a sandboxed/offline environment the way render_sample_
building.py's XML-already-downloaded approach does. The two climate
DATA_SOURCE values need no network access at all (bundled files only).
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
# calls, for that same reason - the
# sonification-exports-and-videos.yml workflow that drives this script
# takes care of that between modes/cities itself).
EXPORT_ROOTS = [
    os.path.join(REPO_ROOT, "projects", "model-01", "export"),
    os.path.join(REPO_ROOT, "src", "solarchvision_bim", "projects", "model-01", "export"),
]

EXPORT_EXTENSIONS = (".mid", ".musicxml", ".png")

# The Northern Hemisphere's winter solstice - the year's longest night -
# the fixed, meaningful anchor this module's own docstring explains both
# climate DATA_SOURCE values use for their scene date, in place of
# "today" (which would be arbitrary for a dataset with no one real
# calendar year of its own).
WINTER_SOLSTICE_MONTH = 12
WINTER_SOLSTICE_DAY = 21

HEADER_TEMPLATE = """\
# Generated by .github/scripts/render_sonification_export.py - relocates
# STATION to {name} ({lat}, {lon}) and loads that station's own
# {data_source_label} data. See that script's own module docstring for
# the full reasoning behind every line below.
Year {year}
Month {month}
Day {day}
Hour {hour}

SetLatLon {lat} {lon}
SetStationCity {name}
SetProjectName
=======
"""

# One data-loading command block per DATA_SOURCE - see this module's own
# docstring for why each one is what it is. Every block ends with
# currentDataSource already switched and that source's own data already
# loaded, ready for "Tiered Box Building"/"Prebake Viewport"/"Export
# Sonification..." (appended once, the same for every DATA_SOURCE,
# after whichever of these runs).
DATA_SOURCE_BLOCKS = {
    "naefs_forecast": """\
Download NAEFS Forecast
=======

Use NAEFS Forecast
=======
""",
    "climate_engineering": """\
SetClimateEngineeringFilename {climate_filename}
=======

Update Climate Engineering
=======
""",
    "climate_typical_year": """\
SetClimateTypicalYearFilename {climate_filename}
=======

Update Climate Typical Year
=======
""",
}

DATA_SOURCE_LABELS = {
    "naefs_forecast": "live NAEFS ensemble forecast",
    "climate_engineering": "bundled CWEEDS climate-engineering",
    "climate_typical_year": "bundled TMY/CWEC climate-typical-year",
}

FOOTER = """\
Tiered Box Building
Prebake Viewport
=======

Export Sonification > Well-Tempered Variations
"""


def main():
    if len(sys.argv) < 5 or len(sys.argv) > 9:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    name, lat, lon, out_dir = sys.argv[1:5]
    test_day = sys.argv[5].strip() if len(sys.argv) >= 6 else ""
    test_hour = sys.argv[6].strip() if len(sys.argv) >= 7 else ""
    data_source = sys.argv[7].strip() if len(sys.argv) >= 8 else ""
    climate_filename = sys.argv[8].strip() if len(sys.argv) >= 9 else ""
    if not data_source:
        data_source = "naefs_forecast"
    if " " in name:
        print(f"error: NAME must be a single token with no spaces (got {name!r})", file=sys.stderr)
        sys.exit(2)
    if data_source not in DATA_SOURCE_BLOCKS:
        print(f"error: DATA_SOURCE must be one of {sorted(DATA_SOURCE_BLOCKS)} (got {data_source!r})", file=sys.stderr)
        sys.exit(2)
    if data_source != "naefs_forecast" and not climate_filename:
        print(f"error: CLIMATE_FILENAME is required for DATA_SOURCE {data_source!r}", file=sys.stderr)
        sys.exit(2)

    now = datetime.datetime.now(datetime.timezone.utc)
    year, month, day, hour = now.year, now.month, now.day, now.hour
    if data_source == "naefs_forecast":
        if test_day:
            day = int(test_day)
    else:
        # Neither climate DATA_SOURCE is tied to one real calendar year,
        # so TEST_DAY (only ever meaningful for picking a NAEFS cycle)
        # is ignored here - the scene date's month/day is always pinned
        # to the winter solstice instead. See this module's own
        # docstring for why.
        month, day = WINTER_SOLSTICE_MONTH, WINTER_SOLSTICE_DAY
    if test_hour:
        hour = int(test_hour)

    data_block = DATA_SOURCE_BLOCKS[data_source].format(climate_filename=climate_filename)
    svs_contents = (
        HEADER_TEMPLATE.format(
            name=name, lat=lat, lon=lon,
            data_source_label=DATA_SOURCE_LABELS[data_source],
            year=year, month=month, day=day, hour=hour,
        )
        + "\n"
        + data_block
        + "\n"
        + FOOTER
    )

    os.makedirs(SCRATCH_DIR, exist_ok=True)
    svs_path = os.path.join(SCRATCH_DIR, f"{name.lower()}.svs")
    with open(svs_path, "w", encoding="utf-8") as f:
        f.write(svs_contents)
    print(f"generated {svs_path} (station {name} @ {lat},{lon}, data source {data_source}, scene date {year}-{month:02d}-{day:02d} {hour:02d}:00)")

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
