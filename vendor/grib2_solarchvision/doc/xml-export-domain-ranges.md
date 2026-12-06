# XML Export: Domain Ranges and Export Command

This is the `grib2_solarchvision`-side counterpart to
`solarchvision_bim`'s own `docs/xml-export-ci-strategy.md`, which
covers the CI orchestration (matrix jobs, reconcile/repair, the
`!cancelled()` gotcha) that drives this tool from the consuming
repo's `.github/workflows/xml-export.yml`. This doc covers only this
tool's own side: which domain/range/step values are correct for the
daily 00Z export and how they were verified, and the shape of the
export command itself.

## Domain forecast-hour reach

Each domain's `begin`/`end`/`step` (as used by `xml-export.yml`'s
matrix and listed in `App.java`'s `DATA_allDomains` table) reflects
what's actually live for its 00Z run — confirmed directly against the
MSC Datamart (CMC domains) or NOAA's NOMADS directory (GFS/HRRR), not
assumed from the table's own constants. Two were found stale and
corrected (see `App.java`'s own comments at each entry):

| Domain | Old reach | Corrected reach | Verified against |
|---|---|---|---|
| RDPS | 54h | 84h | MSC Datamart — 00Z RDPS forecast-hour folders run 000–084 |
| HRRR | 15h | 48h | NOAA NOMADS — 00Z HRRR hourly files run f00–f48 |

HRRR's 48h reach is specific to the 00/06/12/18Z cycles; other cycles
are shorter, but the export pipeline always hardcodes `run=00Z` (see
`xml-export.yml`'s own header), so this doesn't vary in practice.

If a domain's export starts failing consistently (not the occasional
timeout `reconcile`/`repair-domains` already handle, but every chunk
near the end of its range), check whether the producer has changed
that domain's forecast reach again before assuming a code or
infrastructure problem.

## Export command shape

Each matrix entry's export is one `./gradlew run` invocation:

```
xvfb-run --auto-servernum ./gradlew --offline \
  run --args="domain=<DOMAIN> run=00Z \
  begin=<BEGIN> end=<END> step=<STEP> auto=XML [day=<DAY>] \
  <contents of test/grid/XML_config.txt>"
```

- `xvfb-run` — the app renders via Processing/OpenGL even in
  `auto=XML` mode, so it needs a virtual display on a headless CI
  runner.
- `--offline` — the CI job pre-warms the Gradle cache in a separate
  `build` job; `--offline` here turns a cache miss into a fast, clear
  failure instead of a flaky, unfixable-by-retry Maven Central 403
  under matrix-job load.
- `day=<DAY>` — only set for a manual test run pinning the cycle to an
  already-published day; omitted (and therefore defaulting to today)
  for the scheduled run.
- `test/grid/XML_config.txt` — shared config flags appended verbatim
  to every export, same for every domain/range.

`auto=XML` is what makes this a one-shot, non-interactive export
rather than opening the app's own interactive viewport — see
`App.java`'s own handling of that flag for what it changes.
