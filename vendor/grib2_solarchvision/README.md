GRIB2-SOLARCHVISION is a desktop software application designed and
developed by [Mojtaba Samimi
(M.Arch)](https://www.linkedin.com/in/mojtaba-samimi-06178840) in the
[Processing](https://processing.org/) language. It is available for
`GNU/Linux`, `macOS`, and `Microsoft Windows`.

# Table of contents

-   [Copyright and license](#copyright-and-license)
-   [Installation](#installation)
    -   [Clone using SSH](#clone-using-ssh)
    -   [Clone using HTTPS](#clone-using-https)
    -   [Build using command line](#build-using-command-line)
    -   [Run using command line](#run-using-command-line)
-   [Graphical User Interface](#graphical-user-interface)
-   [Supported forecast models](#supported-forecast-models)
-   [Fetching live forecast data reliably](#fetching-live-forecast-data-reliably)
-   [Additional resources](#additional-resources)

------------------------------------------------------------------------

# Copyright and license

The code and documentation are released under the [GPL
v2](https://github.com/archmoj/grib2_solarchvision/blob/master/LICENSE.md).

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

# Additional resources
## [BIM6D Presentation](https://www.dropbox.com/scl/fi/vyfqllzj7hnb3rhvpnwus/BatimentDurable_MojtabaSamimi_20171123.pdf?rlkey=lzpoqyu59vp8wb4qidqtradaw&e=1)
## [Presentation at Ouranos](https://www.dropbox.com/scl/fo/5r66ns7r9j0rezprwa567/ADuKLQ_qQo98gDnlqDQMXVY?dl=0&e=2&preview=SOLARCHVISION_2015_12_09_Ouranos.pdf&rlkey=0x1wzfy5dll3bvx6j9ltw96v6)
## [TU-Berlin book: Intelligent Design using Solar-Climatic Vision (Energy and Comfort Improvement in Architecture and Urban Planning using SOLARCHVISION)](https://depositonce.tu-berlin.de/items/c091139a-09cf-44c3-99a9-6adf59f7eaf8)
