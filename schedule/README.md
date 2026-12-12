# SOLARCHVISION-BIM scheduling

SOLARCHVISION-BIM's construction scheduling is not a project-management
module bolted onto a 3D app, and it doesn't imitate Primavera P6 or
Microsoft Project from the outside in. It was designed fresh, from
scratch, as a native part of the same application that already models
geometry, site location, and long-term/forecast climate data — so
scheduling can read and write directly against those, instead of being
a separate tool that data gets exported *to*. The result is one model
that follows a project through its whole design, planning,
construction, and operation lifecycle, rather than handing it off
between separate tools at each stage.

That's the point of this document: not an exhaustive command list (see
the [command reference](../command/README.md)'s own "Schedule" section
for every command and option in full), but the handful of places where
bringing these layers into one model actually buys you something new.

## The base model

A project can carry a Work Breakdown Structure (WBS) of Activities,
each with a Planned/Actual Start and Finish, a Completion percentage,
and Resource Assignments; Links express FS/SS/FF/SF dependencies with
lag; Calendars define which days count as working time; Resources are
shared, assignable capacity with a max-availability limit. None of this
is unusual on its own — it's the ordinary vocabulary of construction
scheduling. What's unusual is who else gets to read and write it.

Every Activity and WBS node is also addressable by its own stable
index, not just by whatever `New Activity`/`New Root WBS`/`New Child
WBS` happened to leave selected: `Select Activity <N>`/`Select WBS <N>`
jump straight back to an earlier one, so a field change — or a new
child node that should attach under an earlier WBS branch — can land
exactly where it's meant to, even after several more Activities have
been created and selected since.

<p align="center">
  <img src="../test/image/baseline/select_by_index_reschedule.png" width="700" alt="A small Gantt chart with Clear Site selected and highlighted, its bar showing a gap between its original Baseline outline and its pushed-out live schedule">
</p>

<p align="center"><sub><code>Select Activity 0</code> reselecting Clear Site — the first Activity created — to push its own Planned Finish, even though Pour Footings (created last) was still the active selection (<code>command/test/select_by_index_reschedule.svs</code>).</sub></p>

## Draft a schedule as you design

`Auto Link And Activity From Selected Faces`/`...From Selected
Polylines` turn a selection of 3D geometry into Activities automatically
— clustering by shared vertices, naming each Activity from that
geometry's own real-world properties (orientation, area, and
longitude/latitude for a Face; length for a Polyline). `Draft Schedule
From Selected Faces`/`...From Selected Polylines` then go a step
further: a Face's own area, divided by a project-wide Production Rate
(m²/day), becomes that Activity's duration outright —
`durationDays = ceil(area / ProductionRate)` — so changing the design
changes the schedule the same pass, rather than requiring a second,
disconnected estimating step. `Sequential Scheduling` picks between one
crew working through the selection back-to-back, or every Activity
getting its own duration from a shared start, as if each had its own
crew.

<p align="center">
  <img src="../test/image/baseline/draft_schedule_from_geometry_gantt.png" width="700" alt="The Schedule sidebar's Gantt sub-tab listing each auto-derived Activity, named from its own Face's area and location or its Polyline's length, nested under the WBS groups Auto Link built, each with a small Gantt bar">
</p>

<p align="center"><sub>Auto-derived Activity names, areas, and WBS grouping, each with its own Gantt bar (<code>command/test/draft_schedule_from_geometry.svs</code>).</sub></p>

## Calendars that read real climate and forecast data

A Calendar's working/non-working days don't have to be typed in by
hand, season by season. `GenerateClimateSeason` derives a blocked season
straight from loaded climate data: pick a layer (e.g. `Surface Air
Temperature`), a statistic (e.g. `Well-tempered`, or a percentile), a
direction (`below`/`above`), and a threshold, and it pools that layer's
own daily values — across CWEEDS historical years, or a Climate Typical
Year composite, whichever is the active data source — to decide which
days of the year actually run that cold, that hot, that wet, year over
year. `GenerateClimateSeason 0 Surface Air Temperature Well-tempered
below -10 Freeze Risk`, for instance, blocks out the long-run freeze
window straight from the real record, rather than someone's guess at
"winter."

That's a long-run pattern, though, and long-run patterns miss specific
years. `RefineCalendarSeasonWithEnsembleForecast` re-evaluates a
climate-generated season's own rule against whatever ensemble forecast
is currently loaded, for the days inside that forecast's own horizon —
letting a live, near-term forecast add a block the long-run pattern
didn't see coming, or lift one it wrongly predicted for this particular
year, without retyping anything. The long-run record sets the baseline;
the forecast sharpens it as better data arrives. It reads the same
shared forecast array regardless of which command filled it —
`Use NAEFS Forecast`'s bulletin-station members, or `Use Collection of
Forecasts`'s own grid-sampled ones (see the main README's [Related
projects](../README.md#related-projects) section) — so nothing here
changes based on which source is active.

<p align="center">
  <img src="../test/image/baseline/schedule_calendar_strip_viewport2d.png" width="700" alt="A Gantt board's date axis with a colored calendar-reason strip labeling Forecast Block, Weekend, and Holiday/Forecast Clear days, generated from a climate-derived Freeze Risk season refined by a live NAEFS ensemble forecast">
</p>

<p align="center"><sub>The calendar-reason strip itself: a climate-derived Freeze Risk season, refined by a live NAEFS ensemble forecast into alternating Forecast Block/Forecast Clear days (<code>command/test/schedule_calendar_strip_viewport2d.svs</code>).</sub></p>

## Spring tide blackouts, from the same Moon the sky already models

A coastal or waterfront site's own schedule can care about the Moon too
— spring tides (the largest tidal range, when the Sun and Moon align at
new or full moon) are when barge/material deliveries, below-grade work
in a tidal zone, or flood/storm-surge exposure carry the most risk.
`GenerateSpringTideExceptionDays <calendarIndex> <startDate> <endDate>
<daysBefore> <daysAfter>` blocks every day within that window of each
spring tide it finds between the two dates, computed from the same
lunar-phase model that already drives the Moon's own sky position (see
the main README's [Visualization](../README.md#visualization) section)
— not a separate, disconnected tide calculation.

This is deliberately *not* a Calendar Season the way
`GenerateClimateSeason` is: a season always recurs on the same
day-of-year, every year, which fits climate but not the Moon — 12
synodic months run about 11 days short of a solar year, so each year's
spring tides land roughly 11 days earlier than the year before and
never repeat on a fixed calendar date. So this adds plain, one-off
Calendar exception days across the exact date range given, instead. And
because it's built on a deliberately simplified lunar model, not a real
tide table, treat its dates as accurate to within roughly a day — good
enough to flag a schedule risk window, not a substitute for an actual
marine tide forecast.

## Tessellating the plan, not just the geometry

The `Make` menu can tessellate and tile a Face into pieces. Two schedule
commands apply the same idea one layer up, to a unit of *work* instead
of a unit of *geometry*:

- `ParallelizeActivity <n> <startPercent> <finishPercent>` forks the
  currently selected Activity into a pre step, `n` Activities that run
  in parallel, and a post step that merges them back together — turning
  one task into `n` concurrent crews/trades, with realistic fork/join
  setup and teardown overhead added on top of (not carved out of) the
  original duration.
- `SplitActivity <n> <gap>` splits an Activity into `n` pieces chained
  end to end with a shared lag between them — or, for an Activity
  currently On Hold, splits off exactly the historical, already-finished
  portion into its own completed Activity and leaves the remainder to
  pick up where the hold left off.

Both keep every pre-existing Link pointed at whichever new piece now
actually represents "started"/"finished," and copy the original's
Resource Assignments onto every new piece as a starting point to edit
down. Same subdivision instinct as tessellating a Face — applied to a
schedule instead of a surface.

<p align="center">
  <img src="../test/image/baseline/parallelize_split_activity_gantt.png" width="700" alt="The Schedule sidebar's Gantt view showing Pour Footings forked into a pre/parallel/post fan of bars, and Wire Building and Install Pipes each split into sequential pieces">
</p>

<p align="center"><sub>ParallelizeActivity's fork/join fan and SplitActivity's sequential pieces, side by side in the Gantt view (<code>command/test/parallelize_split_activity.svs</code>).</sub></p>

## Resequencing without ever risking the live schedule

`Attempt Write Reduce Duration Candidates From Selected WBS` and
`Attempt Write Reduce Overallocation Candidates From Selected WBS` each
search a selected WBS subtree's own Activities under a handful of
different priority rules for Resource contention — same Links, same
durations, just different resequencing — and write every improving
candidate to its own file on disk, ranked. Nothing is applied to the
live project by either "Attempt Write..." command; `Attempt Revise
Schedule From Candidate` is the one, separate, explicit step that reads
a chosen candidate file back in and applies it, Activity by stable
identity. Two different scoring goals (finish earlier vs. leave fewer
overallocated Resource-days project-wide) share that same safe
write-then-explicitly-apply shape.

<p align="center">
  <img src="../test/image/baseline/reduce_duration_overallocation_gantt.png" width="700" alt="The Schedule sidebar's Gantt view showing two WBS subtrees of Activities at their current, un-revised dates, with dependency arrows and overallocation ticks above the date axis">
</p>

<p align="center"><sub>Two WBS subtrees at their current, un-revised dates — what a resequencing candidate from <code>Attempt Write...</code> would improve on (<code>command/test/reduce_duration_overallocation.svs</code>).</sub></p>

## 4D spatio-temporal clash detection

`Select Likely Spatio-Temporal Clashes` sweeps every pair of Polylines
(built primarily with roads and tracks in mind) that are each linked to
a different Activity, keeping only the pairs whose Activities'
scheduled windows actually overlap in time *and* whose geometry comes
within clearance distance of each other in space — the "4D" idea in
one one-shot, non-mutating command: a conflict only counts when it's
close in both space and time, not either alone.

## Select and visualize status at a glance — the `%` menu

Every status a project's work can be in — **Critical**, **Delayed**,
**Completed**, **Not Started**, **In Progress**, **On Hold** — has its
own one-click "Select All" entry, per entity category, grouped under a
menu-bar tab named simply **`%`**. Each row in that dropdown is itself
color-tinted by its own status before you ever click it, so it doubles
as a quick legend; clicking selects those entities directly in the 3D
scene, immediately visible there against whatever Phase Ratio shading
is already active, driven by the project's own current As-Of Date — no
separate report to generate, no switching views to see where the real
project actually stands today.

## Compute Critical Path, Gantt, and Resource Overallocation

`Compute Critical Path` is a one-shot, calendar-aware forward/backward
pass that marks every Activity's Early/Late Start/Finish, Total Float,
and Critical status — feeding the `%` menu's own "Critical" rows and
the Gantt chart's red highlighting — without ever moving a date or
writing anything to the project file; run it again any time to refresh.
The Gantt chart itself draws live progress, baseline comparison,
dependency arrows, and ticked-off overallocated days on one timeline,
recomputed fresh every time it's drawn, never stored.

<p align="center">
  <img src="../test/image/baseline/schedule_gantt.png" width="700" alt="The Schedule sidebar's Gantt view listing WBS-grouped Activities with percent-complete bars, dependency arrows between them, and Holiday/Weekend calendar ticks above the date axis">
</p>

<p align="center"><sub>WBS grouping, percent complete, dependency arrows, and calendar ticks, all in the same compact Gantt view (<code>command/test/schedule_gantt.svs</code>).</sub></p>

## A standalone Gantt board, alongside the 3D/map/weather viewports

The Gantt chart isn't confined to its own dedicated tab. `Schedule Plot
Layout` switches the main 2D plot board itself over to a full schedule
view — WBS/Activity rows, bars, baseline-variance lines, and dependency
arrows — drawn on the same plot board every other analysis layout
(solar impact, hourly weather, and the rest) already cycles through
with `Next`/`Previous Plot Layout`, so the schedule sits one click away
from those rather than behind a separate tab. Every dependency arrow
starts and ends with a short straight lead-in/lead-out stub the width
of its own arrowhead, with an S-curve attaching to the far end of that
stub rather than straight onto the bar itself — a small gap that keeps
a dense web of arrows readable where bars sit close together. That
S-curve itself only runs between two stubs that actually leave a clean
straight gap between them; wherever they wouldn't — a genuinely
backward link, where the destination's own Start sits before the
source's own Finish, or simply two bars sitting closer together in X
than their own two stub lengths, which two vertically adjacent, loosely
overlapping activities hit often — both ends instead turn a full
half-circle loop away from their own bar first, so the connector always
arrives flush and horizontal at the arrowhead's own back rather than
cutting across its side, and never doubles back through whatever bar
sits between the two rows. Activity names are drawn above their own bar
rather than squeezed inside it, and a name that would collide with its
neighbor is hidden rather than overlapped or truncated, the same "don't
draw an unreadable mess" choice this board makes wherever two things
would otherwise collide.

<p align="center">
  <img src="../test/image/baseline/schedule_calendar_strip_viewport2d.png" width="700" alt="A full-window Gantt board with WBS-grouped Activity bars, stub/S-curve/loop dependency arrows including one routed as a full loop back up to an earlier row, and a calendar-reason strip along the date axis labeling Forecast Block, Weekend, and Holiday days">
</p>

<p align="center"><sub>The full-window Gantt board after <code>Enlarge Time Viewport</code>: WBS grouping, dependency-arrow routing (including a looped-back link), and the calendar-reason strip along the date axis (<code>command/test/schedule_calendar_strip_viewport2d.svs</code>).</sub></p>

The Schedule tab's own dedicated Gantt panel — the "its own dedicated
tab" this layout isn't confined to — shares this same polish rather
than a simpler, older rendering of its own: the identical calendar-
reason strip along its date axis, baseline boxes seated directly
above/below their own live bar with a variance line bridging any edge
that's actually slipped, long WBS/Activity names truncated to fit
rather than overflowing their column, and the same stub/S-curve/loop
dependency-arrow routing described above. The two boards draw from the
same underlying WBS/Activity/Link model and read the same project
Calendars, so a schedule looks and reads identically whether you're
following it from the dedicated tab or from this plot layout.

Along the date axis itself, a thin calendar-reason strip colors and
labels every day by why it's non-working — Weekend, Holiday, a
`GenerateClimateSeason`-derived Climate Season, or a live forecast
block — so the Gantt and the project's own Calendars read as one
picture instead of two. On a schedule long enough to pack many such
runs close together (a project spanning the better part of a year, as
the climate-only example below does), the strip prioritizes the rarer,
more informative labels — a Climate Season, a Holiday, a forecast block
— over the far more frequent "Weekend," which fills in only whatever
date-axis space those leave behind, rather than letting whichever label
comes first crowd out the rest.

Captured before `Enlarge Time Viewport`, this layout's own default
framing — the regular 2D+3D+Map split, not the full window — drops the
"total solar on sphere" impact panel entirely (it's an enlarged-view-
only extra) and compresses the Gantt board itself to fit the roughly
half-height budget that split leaves, so the same schedule still reads
cleanly in the narrower space rather than overflowing it; the hourly
weather panel underneath stays exactly where every other layout's own
default framing already puts it.

### The schedule's own 3D model, shaded by what's driving the Gantt

The same `Link Current Selection` used to associate any piece of
geometry with an Activity (see [Draft a schedule as you
design](#draft-a-schedule-as-you-design), above) works just as well on
geometry built up by hand, piece by piece, as it does on geometry
drafted straight from a selection. Once every Activity has its own
linked geometry, two different syncs can drive its color: `Sync Shading
to Activities` reads each Activity's own stored Completion field
directly, while `Sync Shading to As-Of Date` instead derives a fresh
ratio from the project's current As-Of Date against each Activity's own
Planned/Actual Start and Planned Finish — the same derivation
Reschedule itself uses, and the same one the `%` menu's own selections
already read from, above. Either way, `Shade Face Phase Ratio Overlay`
is what actually paints the result onto each Activity's own linked
geometry, at its full un-shrunk size, straight in the 3D viewport:

<p align="center">
  <img src="../test/image/baseline/schedule_shading_from_activities.png" width="700" alt="Two panels in the 3D viewport shaded by Sync Shading to Activities: one blue at a high stored completion, the other orange at a low one">
</p>

<p align="center"><sub><code>Sync Shading to Activities</code>, reading each panel's color straight from its own Activity's stored Completion (<code>command/test/schedule_shading_from_activities.svs</code>).</sub></p>

<p align="center">
  <img src="../test/image/baseline/schedule_shading_as_of_date.png" width="700" alt="Two panels in the 3D viewport shaded by Sync Shading to As-Of Date: one red for an Activity already partway through its range, the other yellow for one that hasn't started yet">
</p>

<p align="center"><sub><code>Sync Shading to As-Of Date</code>, deriving each panel's color from the project's current date rather than any stored value (<code>command/test/schedule_shading_as_of_date.svs</code>).</sub></p>

Switching back to this layout's regular 2D+3D+Map split (`Display All
Viewports`) after that puts the Gantt board and the shaded building in
the same frame: the building's own progress, and the schedule driving
it, read as one picture rather than two separate views to flip between.

<p align="center">
  <img src="../test/image/baseline/schedule_calendar_strip_viewport2d_climate_year_gantt_3d4d.png" width="700" alt="A calendar-strip Gantt chart and Surface Air Temperature graph below a map and a 3D hyperboloid-facade tower, the tower's facade shaded cyan by schedule Phase Ratio, surrounded by varied trees and a few small figures for scale">
</p>

<p align="center"><sub>The linked 3D model, shaded by Phase Ratio, alongside this layout's own Gantt board (<code>command/test/schedule_calendar_strip_viewport2d_climate_year.svs</code>).</sub></p>

### A climate-only, year-long schedule example

`command/test/schedule_calendar_strip_viewport2d_climate_year.svs` runs
this whole layout against a project spanning almost a year, long enough
to actually reach a real winter and a real summer, with its Calendar
driven purely by real long-run climate data rather than a live
forecast: two `GenerateClimateSeason` rules on the one Calendar, a
Freeze Risk season (below freezing) and a Heat Risk season (above a
warm threshold), both read straight from the real multi-year CWEEDS
historical record for the project's own location. `Days Merged Count
31` sets the pooling window each day-of-year's statistic is drawn from
to the same established "±15 days" convention used elsewhere in this
codebase (`STUDY.daysMergedCount`/`halfWindow`, pooling the surrounding
±15 days of CWEEDS history, across every available year, into each
generic day's own threshold check) — a season's own edges fall out of
that smoothed, multi-year statistic, rather than any single raw day's
own reading.

## Two worked examples, from a single house to a green tower

`command/test/house_site_schedule.svs` and `command/test/tower_green_schedule.svs`
each put several of the pieces above to work on one real geometry, rather
than demonstrating any one in isolation: a WBS/Activity schedule whose
Links follow the actual build sequence — for the house, including the
access constraint its own perimeter trees create by restricting site
access from two sides — a Baseline snapshot, an As-Of Date and
Reschedule pass, `Compute Critical Path`, and a "4D" pass (`Sync
Shading to Activities` + `Shade Face Phase Ratio Overlay`) over the
model's own linked geometry.

<p align="center">
  <img src="../test/image/baseline/house_site_schedule_3d4d.png" width="700" alt="A small house shaded cyan (100% complete) by schedule Phase Ratio, a paved access path threading a gap in its perimeter trees, alongside its own Gantt-sidebar WBS of Site Works, Landscaping, Site Access, Foundations, House Shell, Facade Detailing, Entrance Detailing, and Project Closeout">
</p>

<p align="center"><sub>A single house: site access threaded between its own perimeter trees, shaded by Phase Ratio alongside the schedule driving it (<code>command/test/house_site_schedule.svs</code>).</sub></p>

`tower_green_schedule.svs` scales the same recipe up to a 5-level
green/sustainable tower — a genuine hyperboloid-of-revolution envelope,
a hyperbolic disc roof, and a central spiral-stair core, rather than a
single boxy shell — with its own WBS running from Site Works and
Foundations through two Structural Frame phases, Facade, Vertical
Circulation, and Rooftop and Sustainability.

<p align="center">
  <img src="../test/image/baseline/tower_green_schedule_3d4d.png" width="700" alt="A 5-level hyperboloid tower with a hyperbolic disc roof and central spiral stair, shaded cyan by schedule Phase Ratio, alongside its own longer Gantt-sidebar WBS">
</p>

<p align="center"><sub>The same recipe at tower scale: a hyperboloid envelope and spiral stair core, shaded by Phase Ratio alongside their own longer WBS (<code>command/test/tower_green_schedule.svs</code>).</sub></p>

## Exchange

Activities, the WBS, Links, Calendars, and Resources can be imported
and exported as structured XML compatible with common desktop
scheduling tools, for teams that need to move a schedule in or out of
this project.

For exact command syntax, arguments, and every option mentioned above,
see the [command reference](../command/README.md).
