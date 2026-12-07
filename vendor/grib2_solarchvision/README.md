GRIB2-SOLARCHVISION is a desktop software application designed and
developed by [Mojtaba Samimi
(M.Arch)](https://www.linkedin.com/in/mojtaba-samimi-06178840) in the
[Processing](https://processing.org/) language. It is available for
`GNU/Linux`, `macOS`, and `Microsoft Windows`.

# Table of contents

-   [Why this exists](#why-this-exists)
-   [Copyright and license](#copyright-and-license)
-   [Installation](#installation)
    -   [Clone using SSH](#clone-using-ssh)
    -   [Clone using HTTPS](#clone-using-https)
    -   [Build using command line](#build-using-command-line)
    -   [Run using command line](#run-using-command-line)
-   [Command-line usage](#command-line-usage)
-   [Graphical User Interface](#graphical-user-interface)
-   [Supported forecast models](#supported-forecast-models)
-   [Other domains already wired in](#other-domains-already-wired-in)
-   [Post-processing](#post-processing)
-   [Output format](#output-format)
-   [Fetching live forecast data reliably](#fetching-live-forecast-data-reliably)
-   [Automated export pipeline](#automated-export-pipeline)
    -   [Detecting and repairing gaps](#detecting-and-repairing-gaps)
-   [Daily render videos](#daily-render-videos)
-   [Method and publications](#method-and-publications)

------------------------------------------------------------------------

# Why this exists

The sibling project, [`solarchvision_bim`](../../README.md), already
computes real solar-climatic *effect* - not just raw radiation, but
radiation weighted by how far it actually sits from a comfortable
indoor temperature - from weather/climate station files and
bulletin-style ensemble forecasts. That's accurate at a station, but
a station is a point: a single regional bulletin stands in for
everywhere between stations, and by the time a forecast reaches a
bulletin it has already been distilled down from the model's own
native resolution.

This project exists to close that gap: decode the actual, full-
resolution gridded forecast each operating centre runs - the same
grid a meteorologist would look at, not a bulletin derived from it -
at every one of that model's own native grid points, globally, across
every available domain and resolution tier, from a ~39 km global
ensemble down to a ~2.5 km convection-allowing regional model. Doing
that live, on every forecast cycle, as each new run becomes
available, is what makes a real-time, global-scale, highest-resolution
solar-climatic study possible at all - with as little of the original
forecast's own resolution and detail thrown away along the way as the
format allows.

# Copyright and license

The code and documentation are released under the [GPL
v2](https://github.com/archmoj/grib2_solarchvision/blob/master/LICENSE.md).
See [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md) for acknowledgements
and thanks.

# Installation

## Clone using SSH

``` sh
git clone git@github.com:archmoj/grib2_solarchvision.git
```

or

``` sh
git clone git@github.com:archmoj/grib2_solarchvision.git --depth 1
```

## Clone using HTTPS

``` sh
git clone https://github.com/archmoj/grib2_solarchvision.git
```

or

``` sh
git clone https://github.com/archmoj/grib2_solarchvision.git --depth 1
```

## Build using command line

``` sh
./gradlew build
```

## Run using command line

``` sh
./gradlew run
```


# Command-line usage

Everything the application does - domain selection, the forecast
window, which layers and levels to fetch, where output goes - is
driven by plain `KEY=value` command-line arguments, read in
`parseArgs()`. The same arguments work whether the application opens
its normal GUI or runs headlessly for export (see
[Automated export pipeline](#automated-export-pipeline), below).

| Argument | Meaning |
|---|---|
| `domain=<name>` | The forecast domain to run - `GDPS`, `GEPS`, `RDPS`, `REPS`, `HRDPS`, `GFS`, `HRRR`, and others under active development (see [Supported forecast models](#supported-forecast-models)) |
| `run=<hour>Z` | Which model run to use, e.g. `run=00Z` |
| `day=` / `month=` / `year=` | Which calendar date that run belongs to; each defaults to today when omitted |
| `begin=<hours>` / `end=<hours>` / `step=<hours>` | The forecast-hour window to fetch, and the sampling interval within it |
| `attempt=<n>` | How many times a single forecast hour's fetch is retried before it counts as a real miss, ruling out a one-off network blip |
| `giveup=<n>` | How many consecutive forecast-hour misses (after `attempt` retries each) an optional layer tolerates before this run stops trying it at all |
| `levels+=<name>` | Adds a vertical level to fetch - `surface`, `40m`, `80m`, `120m`, or an isobaric level such as `ISBL_0850` |
| `layers+=<name>` | Adds a layer that is written to the exported output |
| `layers:=<name>` | Adds a layer that is fetched only to feed a derived layer and is never written to the output itself - `windU`/`windV` feeding `windspd`/`winddir` is the running example in every config file here |
| A `?` right before either layer form, e.g. `layers+=?rainaccum` | Marks that layer optional: this domain not publishing it doesn't fail the run, it just excludes that layer (see [Fetching live forecast data reliably](#fetching-live-forecast-data-reliably)) |
| `stationAndNearbyPoints+=<km>,<lat>,<lon>[,<name>]` | One named export location per occurrence; `<km>=0` collapses it to the single nearest grid point only, `<km>=-1` adds its 4 grid-adjacent neighbors but never the 8-point requested-radius circle (on any domain, deterministic included), and `<km>` > 0 samples the full neighborhood (adjacent points plus, on deterministic domains only, the requested-radius circle); `<name>` is optional and becomes both the output filename and the XML root's own `name=` attribute |
| `auto=XML` | Runs headlessly and exports XML instead of opening the GUI |
| `tmpdir=` / `outdir=` / `prefix=` | Where temporary GRIB2 downloads and the exported XML are written, and how many digits to zero-pad the output filename's run-timestamp prefix to |

Arguments are typically collected in a plain-text file and passed
together rather than typed individually - see
[`test/grid/XML_config.txt`](test/grid/XML_config.txt) for a complete,
real example:

```text
levels+=surface

layers+=drybulb
layers:=windU
layers:=windV
layers+=windspd
layers+=winddir
layers+=?meanpressure
layers+=cloudcover
layers+=?relhum
layers+=?precipitation
layers+=?rainaccum
layers+=?snowaccum
layers+=?freezingrainaccum
layers+=?icepelletsaccum
layers+=?visibility

stationAndNearbyPoints+=50,43.677222,-79.630556,TORONTO_PEARSON_INTL_ON_CA
stationAndNearbyPoints+=50,45.466667,-73.75,MONTREAL_DORVAL_QC_CA
stationAndNearbyPoints+=50,49.195,-123.181944,VANCOUVER_INTL_BC_CA

attempt=2
giveup=3
```

# Graphical User Interface

Once loaded the UI would look like this depending on the selected parameters:

<p align="center">
    <img src="https://raw.githubusercontent.com/archmoj/grib2_solarchvision/refs/heads/master//doc/images/viewport.jpg">
</p>



# Supported forecast models

Seven domains are decoded today, from two operating centers -
Environment and Climate Change Canada's Canadian Meteorological
Centre (CMC) and NOAA's National Centers for Environmental Prediction
(NCEP). Each pairs a global tier with a regional, higher-resolution
one, and (except HRRR) a deterministic run with an ensemble
counterpart at the same tier:

| Domain | Full name | Center | Tier | Type | Resolution | Runs/day | This project's reach |
|---|---|---|---|---|---|---|---|
| GDPS | Global Deterministic Prediction System | CMC | Global | Deterministic | 15 km | 2 (00, 12Z) | 240 h (10 days) |
| GEPS | Global Ensemble Prediction System | CMC | Global | Ensemble, 21 members | 0.5° (~39 km) | 2 (00, 12Z) | 384 h (16 days) |
| RDPS | Regional Deterministic Prediction System | CMC | Regional | Deterministic | ~10 km | 4 (00/06/12/18Z) | 84 h (3.5 days) |
| REPS | Regional Ensemble Prediction System | CMC | Regional | Ensemble, 21 members | 10 km | 4 (00/06/12/18Z) | 72 h (3 days) |
| HRDPS | High Resolution Deterministic Prediction System | CMC | Regional, convection-allowing | Deterministic | ~2.5 km | 4 (00/06/12/18Z) | 48 h (2 days) |
| GFS | Global Forecast System | NOAA/NCEP | Global | Deterministic | 0.25° (~25 km) | 4 (00/06/12/18Z) | 384 h (16 days) |
| HRRR | High-Resolution Rapid Refresh | NOAA/NCEP | Regional (CONUS), convection-allowing | Deterministic | ~3 km | 24 (hourly) | 48 h (2 days) |

A few details worth knowing if you're working with this data:

-   **GEPS and REPS both use a "20+1" ensemble design** - 20
    perturbed members plus one unperturbed control run, for the same
    21-member total this project's own domain table carries for each
    (`DOMAIN_PROPERTY09` in `App.java`) - confirmed directly against
    ECCC's own GEPS/REPS data pages. It's the same underlying design
    at two different resolutions, not a coincidence.
-   **GDPS/GEPS run only twice a day (00Z, 12Z); every other CMC
    domain here runs four times a day (00/06/12/18Z).** The
    global tier's heavier compute cost is the reason - a 10-day (GDPS)
    or 16-day (GEPS) forecast is far more expensive to produce than a
    regional domain's 2-to-3.5-day one, so CMC runs the global tier
    half as often.
-   **GFS's time step isn't constant: hourly output for the first 120
    hours, then 3-hourly out to 384 hours** - confirmed both live
    (NOAA's own NOMADS directory listing) and directly in NOAA/EMC's
    own documentation. HRRR is the opposite case: its *reach*
    isn't constant - "it is integrated to 48 hours for the 00/06/12/18
    UTC cycles and to 18 hours for every other cycle" (NOAA/EMC's own
    wording), which is exactly why this project's pipeline hardcodes
    `run=00Z` for every domain: an off-cycle HRRR run would silently
    cap out at 18h instead of 48h.
-   **GEPS actually reaches much further than the 384h (16-day) this
    project captures** - "from the current day out to 16 days into
    the future (up to 32 days once a week)" per ECCC, and its own
    forecast-hour folders confirm an even longer 936h (39-day) reach
    specifically on Monday/Thursday 00Z runs, stepped at 6h beyond
    hour 192 either way. This project deliberately stays at the
    standard 384h/16-day reach every day of the week, rather than
    varying the window by day-of-week.
-   **HRDPS and HRRR are both "convection-allowing" models** - under
    5 km grid spacing, fine enough to resolve individual storm cells
    directly rather than relying on a cumulus parameterization scheme,
    the way every coarser domain in this table does. That's the
    meaningful distinction behind "high resolution" here, not just a
    smaller number on the grid-spacing column.
-   **RDPS's and HRRR's own real reach (84h and 48h) were only
    discovered to be longer than this project's domain-table
    constants claimed** (which had gone stale at 54h and 15h
    respectively) by checking live against MSC Datamart/NOMADS
    directly, rather than trusting those constants - see
    `App.java`'s `DATA_allDomains` table and its own inline comments
    on each row for the live-confirmation dates.

Two further domains are planned but not yet decoded: GEFS (NOAA's
global ensemble, the counterpart to GEPS) and ECMWF's IFS.

# Other domains already wired in

`App.java`'s own `DATA_allDomains` table carries well over a dozen
further entries beyond the seven in the table above - not
placeholders, several already have their own dedicated retrieval and
decoding branches throughout the codebase (`getGrib2Link()`,
`getGrib2Filename()`, and the setup/decode paths each special-case
them by name), they just haven't been promoted into the main
"supported" table yet because they aren't atmospheric forecast grids
in the same sense GDPS/GFS/HRRR are:

-   **Wave models.** CMC's global `GDWPS` and national `RDWPS`, plus
    `RDWPS` run separately on four named Great Lakes grids (Erie,
    Huron-Michigan, Ontario, Superior) at roughly 1 km, and NOAA's
    `GLWU` (Great Lakes Wave, on an unstructured grid, with its own
    level-naming quirk already called out in code: its layers don't
    sit at `surface` the way the rest of this project's wave/atmos
    layers do). These publish sea/lake-surface wave height, period,
    and direction rather than atmospheric layers.
-   **Precipitation analyses, not forecasts.** `RDPA` and `HRDPA` are
    CMC's regional and high-resolution deterministic precipitation
    *analyses* - a blended, retrospective estimate of precipitation
    that already fell, not a forecast of precipitation yet to come.
    `getGrib2Link()` builds their URL by walking the calendar
    *backward* from the requested time rather than forward through a
    forecast-hour folder, which is the tell that these are a
    fundamentally different kind of product from everything else in
    this table.
-   **A seasonal ensemble.** `CanSIPS` (Canadian Seasonal to
    Interannual Prediction System) is a 40-member ensemble at a much
    coarser ~100 km grid, retrieved from a year/month folder rather
    than a run-hour one - its own forecast reach is measured in
    months, not hours, which the rest of this table's `reach` column
    isn't built to express yet.
-   **A river model.** The `Montreal-TroisRivieres` entry (type
    `SHOP`) is CMC's own hydrological forecast system for that river
    basin, delivered as plain CSV rather than GRIB2, at a fixed set
    of named station points read from `input/coordinate/shop.csv` -
    an irregular point list rather than a regular lat/lon grid, which
    is why it gets its own `LOAD_SHOP_POSITIONS()` loader instead of
    the usual grid setup. Per-sub-basin breakdowns (Assomption,
    DuLoup, GreatLakes, Maskinonge, Mip, Nicolet, Richelieu,
    RiveSudCanal, SaintFrancois) already have table rows prepared but
    are currently commented out pending further work.
-   **Further NOAA regional nests.** `NAM11` (Alaska), `NAM12`
    (CONUS), `NAM32` (North America), and `RAP` (Rapid Refresh,
    HRRR's coarser and longer-reaching sibling) fall through to the
    same generic NOMADS retrieval path `GFS` and `HRRR` already use.
    They're structurally ready the same way `GEFS` and ECMWF's `IFS`
    are, but - like those two - haven't been exercised and confirmed
    the way the seven domains above have, so they stay out of the
    "supported" table until they are.

# Post-processing

Fetching and decoding a layer is only the first half of
`DOWNLOAD_DATA_GRID`'s job; `POST_PROCESS_WIND_AND_SOLAR()` runs
immediately after it, computing several further layers directly from
what was just decoded, grid point by grid point, rather than fetching
each as its own GRIB2 message - several of them have no GRIB2 message
to fetch in the first place:

-   **Wind.** `windU`/`windV` (marked `layers:=`, input-only - see
    [Command-line usage](#command-line-usage)) are rotated from
    grid-relative to earth-relative where a domain's own projection
    requires it, then combined into wind speed and meteorological
    wind direction (the direction the wind is blowing *from*). Wind
    power density follows directly from speed, using the standard
    ½·ρ·v³ formula at sea-level air density.
-   **Solar radiation and effect, derived at every grid point.**
    Several forecast domains don't publish solar radiation fields at
    all, let alone the *effect* of that radiation against a target
    indoor temperature. Wherever cloud cover is available, this
    project runs the same `SOLARCHVISION_SunPositionRadiation()` /
    `SolarAtSurface()` engine `solarchvision_bim` itself uses - sun
    position, cloud-modulated clear-sky radiation, surface albedo and
    pressure - to derive Direct Normal, Diffuse Horizontal, and
    Global Horizontal radiation, plus the same Direct/Diffuse
    *Effect* metric described in `solarchvision_bim`'s own
    [Method and publications](../../README.md#method-and-publications)
    (radiation weighted by how far the air temperature sits from
    18°C), at the model's own native resolution rather than a single
    bulletin station.
-   **Orientation and tracking studies, without any building
    geometry.** The same radiation engine is also evaluated against
    seven fixed surface orientations - a two-axis tracker, a
    fixed-latitude tilt, a 45°-tilted south face, and flat-mounted
    south/north/east/west faces - at every grid point, so a whole
    region's relative exposure by orientation can be mapped before a
    single building is ever modeled.
-   **Flow-field overlays for the viewport.** The `flowXonly` /
    `flowXmeanpressure` / `flowXprecipitation` / `flowXdirecteffect`
    layers don't compute new physics - they package the wind
    direction/speed vector field together with whichever background
    field (mean pressure, precipitation, or direct solar effect) the
    GUI's wind-flow view happens to be coloring arrows against, the
    same visual language `solarchvision_bim`'s own
    [wind-flow patterns and solid-impact shading](../../README.md#climate-and-environmental-studies)
    feature uses.
-   **Missing data stays missing.** If cloud cover - or any other
    input a derived layer depends on - is undefined at a point, every
    layer derived from it is written back as undefined rather than
    silently defaulting to zero, the same discipline
    `solarchvision_bim`'s own statistical scenarios apply to missing
    ensemble samples.

# Output format

`auto=XML` writes one file per `stationAndNearbyPoints+=` location,
named `<run-timestamp>_<location-name>_all-models.xml`. Its root
carries that location's own name and coordinates:

```xml
<grib2_solarchvision name="Toronto" latitude="43.6532" longitude="-79.3832">
```

A `<head>` block declares every parameter actually present in the
file - GRIB2's own `discipline|category|number|surfaceType` identifying
tuple, a human-readable name, and a unit - two fixed `<field>` lines
self-describing the `dist_angle`/`dist_ring` sample attributes below
(so a consumer never has to come back to this README to interpret
them), and one `<model>` entry per domain that contributed to it,
tagged with its originating center:

```xml
<parameter id="0|0|0|103" name="Temperature" unit="C"/>
<field name="dist_angle" unit="degrees" description="N=0 E=90 S=180 W=270, bearing from the requested point to this sample."/>
<field name="dist_ring" description="0=nearest/interpolated point, 1=grid-adjacent, 2=circle around center at requested radius."/>
<model id="GDPS" center_id="54" center="Canadian Meteorological Centre (CMC)"/>
```

The `<body>` is a flat list of `<sample>` elements, one per
parameter/forecast-hour/model combination, each self-describing
enough to use on its own - which model and run it came from, the
exact point it was sampled at and how far that point is from the
requested location (`dist_km`, nonzero once `stationAndNearbyPoints+=`
asks for a neighborhood rather than the single nearest point), and
the forecast and valid time:

```xml
<sample param="0|0|0|103" forecast_hour="6" valid_time="2026120506"
        lon="-79.3832016" lat="43.6531982" dist_km="0.000" dist_ring="0"
        model_id="GDPS" run_time="2026120500">11.04</sample>
```

Two more attributes appear situationally rather than on every
sample:

-   **`dist_angle`** - the bearing from the requested point out to
    this sample (see the `<head>`'s own `<field>` line above for the
    convention) - is present whenever `dist_ring` is nonzero, i.e. on
    every neighborhood-ring sample `stationAndNearbyPoints+=`
    produces, and absent on the single nearest-point sample
    (`dist_ring="0"`), which has no direction to report:

    ```xml
    <sample param="0|0|0|103" forecast_hour="105" valid_time="2026121009"
            lon="280.2331848" lat="43.5387115" dist_km="18.899"
            dist_ring="1" dist_angle="215.5"
            model_id="GDPS" run_time="2026120600">...</sample>
    ```

-   **`member`** - the ensemble member number - is present only on
    samples from an ensemble domain (GEPS, REPS) and absent from
    deterministic domains (GDPS, RDPS, HRDPS, GFS, HRRR), which have
    no members to distinguish:

    ```xml
    <sample param="0|0|0|103" forecast_hour="105" valid_time="2026121009"
            lon="-79.6305542" lat="43.6772232" dist_km="0.000" dist_ring="0"
            model_id="GEPS" run_time="2026120600" member="0">...</sample>
    ```

A single ensemble domain therefore contributes several `<sample>`
elements for the same parameter/forecast-hour/location combination -
one per member, and one per neighborhood ring position per member -
which is expected, not duplication: `member` and
`lon`/`lat`/`dist_ring`/`dist_angle` together are what make each one
distinct.

This is deliberately denormalized - every sample repeats its own
model, run, and location rather than pointing back into a shared
table - so a downstream reader can take one `<sample>` at a time
without first holding the whole file's structure in mind. That is
exactly how `solarchvision_bim`'s own `Use Collection of Forecasts
<filename>` importer reads it back in (see that project's own
[README](../../README.md#related-projects)).

# Fetching live forecast data reliably

Decoding a domain's own GRIB2 format is only part of the job. Getting
the right file, from the right producer, without wasting a producer's
own server or this project's own memory, turns out to carry most of
the actual engineering weight - and it's weight that doesn't show up
anywhere in the output file itself.

-   **Three operating centres, three retrieval philosophies.** CMC
    serves plain, path-based static files. NOAA/NCEP's NOMADS
    "filter" service is a dynamic CGI endpoint that subsets a GRIB2
    file server-side from query parameters rather than serving a
    fixed path. ECMWF publishes a byte-range `.index` alongside each
    file, so a single parameter can be pulled out of a much larger
    file without downloading the rest. `App.java`'s `getGrib2Link()`
    carries a separate branch for each - there's no shared retrieval
    code to write once here, because there's no shared retrieval
    model across producers to write it against.
-   **The same physical quantity, several names.** GDPS and RDPS
    describe a 3-hour rain accumulation one way; HRDPS only ever
    publishes that field over a 1-hour window, under an entirely
    different name (`WEARN-Accum1h_Sfc`, not the generic
    `ARAIN3H_Sfc`-derived name the others use) - confirmed directly
    against a live MSC Datamart listing, not a specification
    document. The same split applies to the three top-of-atmosphere
    radiation layers, where HRDPS's own level string (`NTAT`) differs
    from GDPS's and RDPS's (`NTAtm`) for the identical physical
    level.
-   **A missing file isn't always a bug.** Several accumulation-type
    fields - precipitation, snow, freezing rain, ice pellets - have
    nothing to report at forecast hour 0: there's no window yet to
    accumulate over. A domain that reliably publishes those fields
    from hour 1 onward can still look, checked at a single forecast
    hour, as if it never publishes them at all. Telling a genuinely
    absent optional layer apart from one that just hasn't started
    yet means checking more than one forecast hour before concluding
    anything, and only then deciding whether that layer is worth a
    slot in memory for the rest of the run.
-   **A rate limit can't tell abuse from a well-behaved aggregator.**
    A CI pipeline running on the order of a hundred parallel jobs
    against a handful of producers' servers looks, from the outside,
    like exactly the traffic pattern a rate limit exists to stop -
    even when every request is for genuinely different data. The fix
    lives entirely on this project's own side: caching what's already
    resolved, working offline wherever that cache already covers it,
    and checking whether a file exists with the smallest possible
    request - a 1-byte ranged `GET`, since not every producer's
    endpoint reliably honours a plain `HEAD` - before ever committing
    to a full fetch for a layer a given domain may not publish at
    all.

# Automated export pipeline

The [`xml-export.yml`](.github/workflows/xml-export.yml) GitHub
Actions workflow runs this same `auto=XML` export on a schedule,
split into a matrix of jobs so no single run has to fetch an entire
domain's forecast window in one shot:

-   **`export-domains`** runs one job per (domain, forecast-hour
    chunk) - close to 150 of them at once - each invoking `auto=XML`
    for a handful of forecast hours and uploading its own slice of
    XML as its own artifact.
-   **`collect-all-models`** downloads every one of those slices,
    groups them by export location - derived from
    [`test/grid/XML_config.txt`](test/grid/XML_config.txt)'s own
    `stationAndNearbyPoints+=` entries, not by splitting the
    filename, so a location or domain name that happens to contain
    an underscore can't be misread as a separator - and merges each
    location's own slices into one
    `<run-timestamp>_<location>_all-models.xml` with
    [`.github/scripts/merge_xml_samples.py`](.github/scripts/merge_xml_samples.py).
-   The merged file for each location is kept for 16 days, long
    enough to compare a forecast against what actually happened once
    the forecast window has passed; the intermediate per-chunk
    artifacts are kept for 1 or 7 days - just long enough to debug a
    failed run, not meant to be a durable archive on their own.

## Detecting and repairing gaps

Close to 150 independent jobs, against three different operating
centres' own servers, means an isolated timeout is the expected
failure mode on an otherwise healthy day - not the exception. One
chunk of one domain (say REPS, forecast hours 15-21) can simply take
longer than its own retry budget allows on a given morning, while the
other 148 jobs succeed normally.

[`solarchvision_bim`](../../README.md#related-projects) - the project
this one is vendored into - wraps this same `auto=XML` export in its
own adapted copy of this workflow
([`.github/workflows/xml-export.yml`](../../.github/workflows/xml-export.yml)
at that project's own root, not this one) and adds a detect-then-
repair step between the download and the final merge: reconcile every
downloaded artifact against the one known list of what should exist
([`.github/scripts/xml_export_matrix.json`](../../.github/scripts/xml_export_matrix.json)
there), re-run only the chunks that are actually missing, and fold
them into the same merge rather than leaving that day's output
permanently short. A domain that's lost most of its own chunks is
treated differently from one that's lost a handful - see that
project's own README for the reasoning and the exact threshold. It's
the same shape `solarchvision_bim`'s own render viewport uses to patch
isolated bad pixels after its own first rendering pass, applied here
to a CI matrix instead of a frame buffer - see that project's own
README for that side of it too.

This repair step isn't (yet) ported into this project's own
[`xml-export.yml`](.github/workflows/xml-export.yml) here - today a
gap in this workflow's own run just stays a gap, same as before. The
mechanism being proven out downstream first, against real production
timeouts like the one above, is deliberate: this project's own
pipeline is the one every other consumer of its exports ultimately
depends on, so a change to its failure handling is worth getting right
once, somewhere it can be observed for a while, before it moves
upstream.

# Daily render videos

A second scheduled workflow,
[`scheduled-job.yml`](.github/workflows/scheduled-job.yml), runs once
a day (05:30 UTC) and renders the application's own GUI headlessly
(`xvfb-run`) across the forecast window, capturing one frame per
forecast hour and encoding the sequence into an MP4 with `ffmpeg` -
sixteen videos in all, covering both atmospheric and wave domains:

-   **Atmospheric:** `HRRR`, `HRDPS` (plus zoomed `East`/`West`
    crops), `RDPS`, and `GDPS` (plus four zoomed regional crops -
    Eurasia, South America, Central America, Middle East).
-   **Wave:** `GDWPS`, `RDWPS`, and the four named Great Lakes grids
    (Erie, Huron-Michigan, Ontario, Superior).

Each video is uploaded as its own GitHub Actions artifact, kept for 2
days - anyone with access to this repository can open a recent
`scheduled-job.yml` run and download any of them for free, no
YouTube upload required to see one. They aren't yet published to the
project's own [YouTube channel](https://www.youtube.com/@SOLARCHVISION),
which exists and is ready for them - that last step just hasn't
happened yet, so for now the daily archive lives entirely in this
repository's own Actions history, free to anyone who has access to
it, for as long as each run's 2-day retention window lasts.

# Method and publications

grib2_solarchvision fetches and decodes the data; the solar-climatic
method its [post-processing](#post-processing) step applies to that
data - sun position, cloud-modulated radiation, and the *Degree of
Need to Shade/Shine* effect metric - is the same author's own
research into solar-climatic design, carried on for decades, that
`solarchvision_bim` itself is built on. See that project's own
[Method and publications](../../README.md#method-and-publications)
for the full list and context; the milestones that list marks are
reproduced here too, for anyone who lands on this repository on its
own:

-   Samimi, Mojtaba. *From the Sun to the Architect (AZ MEHR TA
    MEHRAZ): Calculation of General Patterns of Direct and Diffuse
    Solar Radiation for 16 Cities of Iran, Analysis of the Sun's
    Positive and Negative Effects on Different Building Orientations
    and Inclinations and Design Optimization using the Perspectives
    from the Sun*. M.Arch thesis (Supervisor: M. Tahbaz), Faculty of
    Architecture and Urban Planning, Shahid Beheshti University,
    Tehran, 2002–2007, completed 2007 *(recipient of two national
    awards)*.
-   Samimi, Mojtaba, and Farshad Nasrollahi. [*Intelligent Design
    using Solar-Climatic Vision: Energy and Comfort Improvement in
    Architecture and Urban Planning using
    SOLARCHVISION*](https://depositonce.tu-berlin.de/items/c091139a-09cf-44c3-99a9-6adf59f7eaf8).
    Young Cities Research Paper Series, Volume 09, 2014.
-   Samimi, Mojtaba. [“Weather Data and Solar
    Orientations.”](https://doi.org/10.1007/978-3-319-15030-7_12) In
    *Future City: Architecture for Optimal Living*, edited by
    Stamatina Th. Rassia and Panos M. Pardalos, Springer, 2015, pp.
    221–240.
-   [SOLARCHVISION presentation at Ouranos](https://www.dropbox.com/scl/fo/5r66ns7r9j0rezprwa567/ADuKLQ_qQo98gDnlqDQMXVY?dl=0&e=2&preview=SOLARCHVISION_2015_12_09_Ouranos.pdf&rlkey=0x1wzfy5dll3bvx6j9ltw96v6)
-   [BIM6D presentation](https://www.dropbox.com/scl/fi/vyfqllzj7hnb3rhvpnwus/BatimentDurable_MojtabaSamimi_20171123.pdf?rlkey=lzpoqyu59vp8wb4qidqtradaw&e=1)
-   [SOLARCHVISION on YouTube](https://www.youtube.com/@SOLARCHVISION)
    - see [Daily render videos](#daily-render-videos) for what's
      generated daily but not yet uploaded there

If you build upon, adapt, or reimplement this method in academic
research or software tools, **please acknowledge prior art** -
especially when foundational concepts trace back to the same
academic lineage.
