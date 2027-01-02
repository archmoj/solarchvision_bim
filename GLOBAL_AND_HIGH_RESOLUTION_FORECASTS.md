# Global and High Resolution Forecasts

`grib2_solarchvision` (vendored at
[`vendor/grib2_solarchvision/`](vendor/grib2_solarchvision/)) downloads
and decodes raw gridded weather and ensemble-forecast data directly
from Environment Canada, NOAA, and ECMWF, and can export
what it decodes as self-contained XML files, one per requested
location per model run. This document describes that export's design:
the file layout, the schema, how fallback sampling works, and the
command-line options that drive it - and it's the format
`solarchvision_bim`'s own `Use Collection of Forecasts` menu and
command option (see [Phase 1 integration with
solarchvision_bim](#phase-1-integration-with-solarchvision_bim) below)
imports directly into the same underlying ensemble-forecast data array
the existing NAEFS feature already populates (see
[Related projects](README.md#related-projects) in the main README).

Two tiers of domain are covered, and they matter for different
reasons:

-   **Global** - GDPS, GEPS, GFS, and ECMWF's IFS. These cover the
    entire planet, the same general tier NAEFS's own GEPS/GEFS data is
    already built from - the gain here is being able to query *any*
    point on that grid, not just one of NAEFS's 539 predefined
    bulletin stations. GEFS is decoded by `grib2_solarchvision` too,
    but currently as a single member rather than the full ensemble,
    and isn't in this project's own XML-export matrix yet (see
    [Beyond phase 1](#beyond-phase-1) below).
-   **High resolution** - HRDPS, HRRR, RDPS, REPS, and RRFS. Regional
    domains at a resolution NAEFS's global-ensemble-only design can
    never reach, since NAEFS has no regional tier at all. REFS
    (RRFS's own ensemble companion, four separate regional domains -
    CONUS/AK/HI/PR) is decoded too, but also not yet in this
    project's own XML-export matrix - see the same section below for
    why.

Neither tier is a replacement for NAEFS - the plan is for both to feed
the same data array `solarchvision_bim`'s existing analysis and
scheduling features already consume, so those features keep working
unchanged while gaining access to this richer, higher-resolution,
planet-wide picture alongside NAEFS, not instead of it.

For what each of these nine domains actually is - operating center,
native resolution, how often it runs, ensemble size where relevant,
and a few operational quirks worth knowing (GDPS/GEPS's own slower
run cadence, GFS's non-constant time step, why HRRR's reach depends
on which cycle you ask for, RRFS's own missing grib-filter CGI, why
IFS's full reach is a 00Z/12Z-only thing) - see
[`vendor/grib2_solarchvision`'s own
README](vendor/grib2_solarchvision/README.md#supported-forecast-models).

# Table of contents

-   [Requesting a location](#requesting-a-location)
-   [One file per location](#one-file-per-location)
-   [Schema overview](#schema-overview)
    -   [Root element](#root-element)
    -   [Head section](#head-section)
    -   [Body section](#body-section)
-   [Fallback sampling: ring0, ring1, ring2](#fallback-sampling-ring0-ring1-ring2)
-   [Ensemble members](#ensemble-members)
-   [Model run, time step, and forecast window](#model-run-time-step-and-forecast-window)
-   [Merging across domains](#merging-across-domains)
-   [Phase 1 integration with solarchvision_bim](#phase-1-integration-with-solarchvision_bim)

------------------------------------------------------------------------

# Requesting a location

A location to sample is requested with:

```
stationAndNearbyPoints+=KM,LAT,LON[,NAME]
```

-   `KM` is a search radius in kilometres. `KM=0` collapses the
    request to a single nearest grid point; a positive value also
    returns that point's immediate neighbours (see
    [Fallback sampling](#fallback-sampling-ring0-ring1-ring2)).
-   `LAT,LON` is the requested point, in ordinary decimal degrees.
    `KM` comes first so it can never be misread as a third
    coordinate.
-   `NAME` is an optional, human-readable label (e.g. `Toronto`). It
    names the output file and becomes the XML root's own `name="..."`
    attribute. When omitted, a lat/lon-derived name is used instead,
    so every request still gets a distinct, filesystem-safe name.

Multiple occurrences are allowed in one run - add one
`stationAndNearbyPoints+=` per location, and each gets its own output
file.

Unlike a request built around a predefined named station, `LAT,LON`
can be any point on the model's own native grid: anywhere on the
planet for a global domain, and anywhere within a regional domain's
own coverage area for the high-resolution domains - there is no list
of eligible locations to extend.

# One file per location

Each `stationAndNearbyPoints+=` entry produces its own XML file, named

```
<run_timestamp>_<domain>_<location_name>.xml
```

for example `2026120500_GDPS_Toronto.xml`. A CI pipeline that runs one
job per domain naturally produces one such file per domain per
location; a final merge step (see
[Merging across domains](#merging-across-domains)) combines all of a
single location's domain files into one combined file,
`<run_timestamp>_<location_name>_all-models.xml`, without touching any
other location's file.

Keeping one location per file - rather than one shared file holding
every requested location - means a consumer only interested in one
place never has to read or filter out another location's data, and it
keeps the merge step (below) a simple line-based operation instead of
a tree-aware one.

# Schema overview

## Root element

```xml
<?xml version="1.0" encoding="UTF-8"?>
<grib2_solarchvision name="Toronto" latitude="43.6532" longitude="-79.3832">
  <head> ... </head>
  <body> ... </body>
</grib2_solarchvision>
```

The root carries the requested point directly - `name`, `latitude`,
`longitude` - so a single file is fully self-describing: nothing
outside it is needed to know where it's about. This is a deliberate
contrast with NAEFS's own bulletin files, which carry no coordinates
at all - only a station name and country/province - leaving the
geographic binding entirely to a separately maintained lookup table
(`input/coordinates/NAEFS.txt`). `latitude`/`longitude` here are the
exact requested coordinates, not a snapped grid vertex; see
[ring0](#fallback-sampling-ring0-ring1-ring2) for how the nearest
actual grid data is derived from them.

## Head section

```xml
<head>
  <parameter id="0|0|0|103" name="Temperature" unit="C"/>
  <parameter id="0|2|2|103" name="U-Component of Wind" unit="m s-1"/>
  ...
  <model id="GDPS" center_id="54" center="Canadian Meteorological Centre (CMC)"/>
  <model id="GEPS" center_id="54" center="Canadian Meteorological Centre (CMC)"/>
  <model id="GFS" center_id="7" center="US National Weather Service - National Centres for Environmental Prediction (NCEP)"/>
  ...
</head>
```

The head holds two kinds of legend entry, each written once regardless
of how many samples reference it:

-   **`<parameter>`** - one per distinct GRIB2 parameter actually
    sampled (discipline\|category\|number\|surface-type id), giving
    its human-readable name and unit.
-   **`<model>`** - one per domain actually sampled, giving its
    `center_id` and `center`. These are read directly from each
    message's own GRIB2 Section 1 ("Identification of
    originating/generating centre", WMO Common Code Table C-1) -
    `center_id` is the raw numeric code the center itself encoded, and
    `center` is that code's own table text (e.g. `54` -> "Montreal
    (RSMC)" from CMC, `7` -> NOAA/NCEP's own entry), sourced from the
    data rather than from a separately maintained attribution table.
    One deliberate exception: `center_id="54"`'s text is overridden to
    "Canadian Meteorological Centre (CMC)" for stylistic consistency
    with every other entry already reading as "Organization
    (ABBREVIATION)".

A sample never repeats a parameter's name/unit or a model's center
attribution inline - it references them by `param`/`model_id`, and a
consumer looks them up once in the head.

## Body section

```xml
<body>
  <sample param="0|0|0|103" forecast_hour="6" valid_time="2026120506"
          lon="280.5330505" lat="43.5387115" dist_km="14.398"
          dist_ring="1" dist_angle="207.9"
          model_id="GDPS" run_time="2026120500">10.93</sample>
  ...
</body>
```

Every `<sample>` is a flat, self-contained record:

| Attribute | Meaning |
|---|---|
| `param` | References a `<parameter id="...">` in the head |
| `forecast_hour` | Hours since `run_time` this value is valid for |
| `valid_time` | The absolute time this value is valid for |
| `lon`, `lat` | The exact coordinates this particular sample point was taken at (a grid vertex, or the requested point itself for an interpolated ring0 sample) |
| `dist_km` | Distance from the requested point to this sample point |
| `dist_ring` | Which ring this point belongs to - see below |
| `dist_angle` | Compass bearing (0-360, clockwise from true north) from the requested point to this sample point; omitted where not meaningful (ring0) |
| `model_id` | References a `<model id="...">` in the head |
| `run_time` | The model run this value came from |
| `member` | Present only for ensemble domains - the ensemble member index |
| (element text) | The decoded value itself |

# Fallback sampling: ring0, ring1, ring2

A requested lat/lon almost never lands exactly on a grid vertex, so
every location request returns a small, fixed set of nearby points
rather than requiring an exact match:

-   **ring0** (always, 1 point) - either the nearest grid vertex's raw
    value directly, if it lands within 1 metre of the request (a
    tolerance tight enough to only ever trigger for a coordinate
    deliberately copied from the grid itself, such as a test fixture);
    or the bilinear interpolation of the 4 grid vertices surrounding
    the request otherwise. `dist_km="0.000"` and no `dist_angle` in
    the interpolated case, since the point *is* the request.
-   **ring1** (when `KM > 0`, 4 points) - that same vertex's 4 cardinal
    neighbours in the snapped case, or the same 4 corners ring0 was
    interpolated from, given as their own raw values - so a consumer
    can always see exactly what ring0's value was built from.
-   **ring2** (when `KM > 0` and the domain is not an ensemble, 8
    points) - 8 points on a true circle of radius `KM` around the
    requested point, at fixed compass bearings. Ensembles never get
    ring2: each ring2 point would cost one sample per member, and
    ring0+ring1 (5 points) already gives a bounded, predictable sample
    count regardless of ensemble size.

# Ensemble members

Ensemble domains (GEPS, REPS, and planned GEFS) add a `member="N"`
attribute to every sample. `N` is always the loop order the member was
decoded in - never a value read back out of the GRIB2 message's own
"Perturbation number" field - because that field isn't reliably
present or correctly positioned for every layer and template an
ensemble domain exports:

-   A layer derived in post-processing rather than decoded from its
    own GRIB2 message (e.g. wind speed/direction, built from
    windU/windV) never has a perturbation number to read in the first
    place.
-   Of the ensemble product definition templates, only 4.1
    (instantaneous) and 4.11 (time-interval, e.g. accumulated
    precipitation) are decoded for their real perturbation number
    today; the chemical-constituent/aerosol ensemble template family
    (4.41/4.43/4.45/4.47) is not, since it shifts the field's byte
    offset in a way this decoder doesn't yet parse.

Trusting loop order sidesteps all of this uniformly. When running with
`debug=1`, a cross-check still decodes and logs the real value
wherever it is available, so a center silently re-ordering its own
members would be caught in the log even though it never affects the
`member=` attribute actually written to the XML.

This differs from how NAEFS itself represents members: NAEFS pools
CMC's and NOAA's ensemble members into one shared, flat numeric id
space in the body, with per-center attribution surviving only in its
own header legend. Here, every sample keeps its `model_id` alongside
its `member`, so GEPS's members and REPS's members (or, once added,
GEFS's) are never merged into one combined pool - each domain's own
ensemble stays distinct per sample, not just in a legend a consumer
has to cross-reference.

# Model run, time step, and forecast window

Three independent CLI options shape what gets decoded and exported for
a given domain:

-   `run=HHZ` - which model cycle to use (e.g. `run=00Z`). Each
    domain's own release cadence applies - GDPS/GEPS issue 2 runs a
    day, every other CMC domain here issues 4, and HRRR issues a new
    run every hour (see [Supported forecast
    models](vendor/grib2_solarchvision/README.md#supported-forecast-models)
    for each domain's own cadence) - and nothing here validates that a
    given run actually exists for a given domain; that's left to the
    caller. The scheduled CI pipeline (see [Merging across
    domains](#merging-across-domains)) hardcodes `run=00Z` for every
    domain, partly for consistency and partly because HRRR's own reach
    actually depends on it - an off-cycle HRRR run only reaches 18h,
    not 48h.
-   `step=N` - the forecast-hour increment between samples. No longer
    a single value across every domain: each domain here is sampled at
    whatever step its own live data actually supports, confirmed
    directly against MSC Datamart or NOAA's NOMADS rather than
    assumed - 1h for HRDPS and HRRR (neither publishes a 3h variant of
    every field), 3h for GDPS/RDPS/REPS, and a step that changes
    partway through the window for GEPS (3h to hour 192, then 6h) and
    GFS (1h to hour 120, then 3h) - each matching that domain's own
    real data exactly rather than a step imposed on it. All finer than
    NAEFS's fixed 6-hour step.
-   `begin=N end=N` - the forecast-hour window to export, in the same
    units as `step`. Every domain here is now sampled out to its own
    real forecast reach, not a shared placeholder window: 384h for
    GEPS and GFS, 240h for GDPS, 84h for RDPS, 72h for REPS, and 48h
    for HRDPS and HRRR - each confirmed directly against live data
    rather than assumed from a possibly-stale domain-table constant
    (RDPS's and HRRR's own constants had in fact gone stale, at 54h
    and 15h respectively, before being corrected to match what's
    actually live).

None of these are tied together - a domain can, in principle, be
sampled at whatever step and window its own native output actually
supports. In practice, the scheduled CI pipeline runs every domain as
a matrix of many small, parallel `begin`/`end`/`step` ranges rather
than one long request per domain, purely to keep each individual job
short and its own memory bounded - see
[`.github/workflows/xml-export.yml`](vendor/grib2_solarchvision/.github/workflows/xml-export.yml)
for the exact ranges.

# Merging across domains

Because a CI pipeline runs one job per domain, a final step combines
every domain's per-location file for one location into one
`<run_timestamp>_<location_name>_all-models.xml`. This merge
(`vendor/grib2_solarchvision/.github/scripts/merge_xml_samples.py`) is
deliberately line-based, not a real XML tree merge: it dedups
`<parameter>` and `<model>` legend lines by their `id`, and simply
appends every `<sample>` line, keyed by nothing at all beyond file
order. This is why the schema keeps the head and body flat (no nested
per-location or per-domain grouping inside one file) - a tree-aware
schema would have forced the merge step itself to become tree-aware,
trading a simple, robust append-and-dedup for a considerably more
complex general XML merge.

# Phase 1 integration with solarchvision_bim

A first phase of this integration is implemented: the
`Use Collection of Forecasts <filename>` menu and command option (see
[command/README.md](command/README.md)) loads one of these exported
XML files and merges it into the same underlying ensemble-forecast
data array `Use NAEFS Forecast` already populates, so every analysis
and Calendar-season scheduling feature built around that array keeps
working unchanged regardless of which source filled it in. Typed bare
from the menu it opens a file-open dialog; given a filename (from a
script or `RUN=`) it loads that file directly - there's no fixed
per-station/per-date path to derive here the way NAEFS has, so the
filename itself is what gets persisted and replayed on project
reload.

Phase 1 is deliberately narrow, to get something real working end to
end before widening it:

-   **ring0 only.** Each sample's ring1/ring2 neighbours (see
    [Fallback sampling](#fallback-sampling-ring0-ring1-ring2)) are
    read from the file but not consumed yet - they're meant for a
    later uncertainty/interpolation-quality feature, not phase 1.
-   **Three fixed stations.** Toronto Pearson, Montreal Dorval, and
    Vancouver Intl, reusing NAEFS's own exact coordinates
    (`input/coordinates/GRIB2.txt` duplicates the relevant rows of
    `input/coordinates/NAEFS.txt`) rather than opening up arbitrary
    lat/lon requests yet.
-   **Six of the file's parameters are wired up** - Temperature,
    Relative Humidity, Wind Direction, Wind Speed (converted m/s ->
    km/h to match that layer's own unit), Total Precipitation, and
    Total Cloud Cover. Cloud cover was initially skipped too, on the
    same "more than one plausible id" grounds as pressure below - the
    file carries it under three different ids (`0|6|1|1`, `0|6|1|200`,
    `0|6|1|10`) rather than one. A real multi-model export showed this
    isn't actually ambiguous, though: each id is used by a disjoint set
    of models (never more than one id per model - `0|6|1|1` is GDPS/
    HRDPS/RDPS, `0|6|1|200` is GEPS/REPS/RRFS, `0|6|1|10` is GFS/HRRR),
    so all three are the same quantity filed under a different GRIB2
    surface-type code per originating centre, not three competing
    candidates for one slot - all three now map to `LAYER_cloudcover`,
    converted from the file's own "%" (0-100) to that layer's "tenth"
    (0-10) unit, the same convention NAEFS's own raw feed already uses.
    Without this, `postProcess_solarsUsingCloud()` (which only computes
    direct/diffuse/global radiation `if (is_defined(cloudCover))`)
    never ran for this data source at all, so no amount of fixing
    filter.pde's own "All scenarios" gate (see its own comment) could
    have put anything on the solar-effects graphs either. The file's
    two pressure parameter ids remain genuinely ambiguous (see below)
    and stay unmapped; the U/V wind components have no matching layer
    at all.
-   **First-come-first-served ensemble slots, no legend yet.** Every
    distinct `model_id`/`member` combination encountered gets the next
    free slot in the shared array, in file order, with no reserved
    per-domain ranges and no `<model_id, member>` lookup recorded
    anywhere yet to say which slot is which - a "nice to have" left
    for later rather than a phase-1 requirement.
-   **Reloading the same file again appends rather than replaces.**
    There's no recognition yet that a given load is "the same file as
    before" (or "the same slots NAEFS itself already filled") versus
    a genuinely new source - so loading twice, or loading after NAEFS,
    grows the array with a second set of slots instead of reusing the
    first. Acceptable for phase 1, called out directly in
    `loadGribForecast.pde`'s own comments.

Covered by `test/LoadGribForecastTest.java`, against a real exported
file trimmed down to its ring0 samples at one forecast hour.

# Beyond phase 1

-   Growing domain coverage further: GEFS and REFS (RRFS's ensemble
    companion) directly - both decoded by `grib2_solarchvision`
    already, but neither wired into this project's own XML-export
    matrix yet, GEFS because it's currently a single-member decode
    rather than the full ensemble, REFS because its own four separate
    regional domains (CONUS/AK/HI/PR) would roughly double that
    matrix's own daily job count on their own. RRFS and IFS (ECMWF's
    "European model") were the domains actually missing when this was
    last written; both were added to the matrix since, and - needing
    no ingestion-side change at all - start showing up in
    `Use Collection of Forecasts <filename>` automatically, the same
    first-come-first-served way any new `model_id` already does (see
    phase 1's own bullet on that above). GDPS, GEPS, GFS, HRDPS, HRRR,
    RDPS, REPS, RRFS, and IFS are decoded and exported today. The
    forecast window itself is no longer the gap it once was - GEPS and GFS already reach 384h (16
    days, matching NAEFS's own reach); GDPS reaches 240h (10 days),
    its own real maximum rather than a 16-day target, since GDPS is
    deterministic and doesn't run that far out at all. GEPS does
    reach even further still (up to 936h/39 days) on Monday/Thursday
    00Z runs specifically - not pursued here, to keep every day's
    export the same shape.
-   Visibility and accumulated precipitation by type (rain, snow,
    freezing rain, ice pellets): the
    `LAYER_rainaccum`/`LAYER_snowaccum`/`LAYER_freezingrainaccum`/
    `LAYER_icepelletsaccum`/`LAYER_visibility` mapping on the
    solarchvision_bim side, the matching
    `layers+=`/`DATA_ParameterLevel` wiring on the vendor side, and
    `test/grid/XML_config.txt` all exist now. These 4 started as a
    precipitation-RATE-by-type attempt: NCEP's own field table gives
    `RPRATE`/`SPRATE`/`FPRATE`/`IPRATE` as the official abbreviations for
    a continuous rate, but checking real operational inventories (HRRR's
    own published 2D field table, NAM/SREF/NARRE) found none of them in
    actual use by either center, on any domain - a real gap, not just an
    unverified guess. Switched to a 3-hour accumulation instead (matching
    this app's existing 3h XML export/import step), after a live MSC
    Datamart directory listing (2026-12-06, 00Z run, forecast hour 3)
    confirmed real accumulated-by-type fields do exist: `Rain-Accum3h`/
    `Snow-Accum3h`/`FreezingRain-Accum3h`/`IcePellets-Accum3h` on
    GDPS/RDPS, and `WEARN-Accum1h`/`WEASN-Accum1h`/`WEAFR-Accum1h`/
    `WEAPE-Accum1h` on HRDPS (no 3h variant exists there, so it falls back
    to HRDPS's finest available window, 1h). One residual gap: unlike the
    standard WMO table's numbered categorical flags (33-36/192-195) or
    rate fields (65-68), there is no published standard
    discipline|category|number for "accumulated rain/freezing-rain/ice-
    pellets depth" - these are almost certainly CMC-local table entries,
    so solarchvision_bim's `_gribParamLayer()` has no mapping for
    `LAYER_rainaccum`/`LAYER_freezingrainaccum`/`LAYER_icepelletsaccum`
    yet (the files will download and decode on the vendor side, but
    solarchvision_bim won't recognize the result until a real CI run
    reports what paramId they actually come back under). Snow is the one
    exception: NOAA's `WEASD` ("Water Equivalent of Accumulated Snow
    Depth", confirmed real and standard at `0|1|13`) is wired on both
    sides as a plausible match for CMC's own accumulated-snow fields too,
    though that specific cross-center assumption is still a guess.
    Visibility is unrelated to this accumulation work and stays as
    before: NOAA's `VIS` field is real and confirmed in GFS/HRRR
    inventories, but CMC's raw GDPS/RDPS/HRDPS downloads (the product
    line this project actually pulls from) carry no plain Visibility
    field at all - CMC only has it as two separate fields, "Visibility
    through liquid fog" and "Visibility through ice fog", in their own
    separate WEonG product. So as things stand: expect Visibility from
    GFS/HRRR only; expect snow accumulation from all domains that
    publish it (NOAA via `WEASD`, CMC via the fields above) but rain/
    freezing-rain/ice-pellets accumulation to download without yet
    surfacing in the app anywhere, pending that real CI run - confirmed
    only by an actual run either way, not assumed from this.
-   Resolving the pressure parameter ambiguity (cloud cover is now
    resolved - see above), wiring up ring1/ring2 for uncertainty and
    interpolation-quality work, a
    `<model_id, member>` legend for the k-slot axis, letting a reload
    recognize and replace a source's own previous slots instead of
    appending new ones, and opening station choice up beyond the
    current fixed three.
