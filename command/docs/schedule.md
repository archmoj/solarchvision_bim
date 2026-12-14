# Schedule

The `Schedule` top-menu tab (`^Schedule`, alt key `J`, placed just
before `%`) groups every command that acts on the Schedule tab's
own WBS/Activity/Link tree (see the main
[README.md](../../README.md)'s own Schedule section for what that tree
is) - except the "Select All ..." family by schedule status, the
Successor/Predecessor select commands, and `Filter Non-Critical From
Selection`, split out onto their own `%` tab just after this one (see
"%" below). Everything below also
works identically typed on the command line/in a script, and every one
of these is also just a shared function call away from the rollout
panel's own equivalent button or field - the menu, the command line,
and the rollout panel can never drift apart, since all three ultimately
call the same code.

Plain menu items - each acts on whatever's currently selected in the
Schedule tab's own tree, the same implicit-selection model `Edit`'s own
"Clone Selection (Identical)" uses for the 3D selection, since a menu
click can't supply any extra target/text/number of its own:

-   `Import P6 XML`, `Export P6 XML`: same as `IMPORT.P6XML`/
    `EXPORT.P6XML` above
-   `Undo Schedule Change`, `Redo Schedule Change`: see
    [Undo and redo](core-commands.md#undo-and-redo) above
-   `New Root WBS`: creates a new, empty WBS node at the top level and
    selects it
-   `New Child WBS`: creates a new WBS node nested under the currently
    selected WBS node and selects it; a no-op (with a console message)
    if no WBS node is currently selected
-   `New Activity`: creates a new Activity, assigned to the currently
    selected WBS node if one is selected (unassigned otherwise - an
    Activity currently selected instead of a WBS node does not count),
    and selects it
-   `Select Activity <N>`, `Select WBS <N>`: reselects a previously
    created Activity/WBS node by its numeric index (0-based, in creation
    order - the same index `AddLink`/`RemoveLink`/the command-line
    `Activity`/`Wbs` arguments elsewhere in this section already use),
    the by-index command-line/script counterpart to clicking its row in
    the Schedule tab's own explorer tree. Exists because every other way
    of changing this selection - `New Root WBS`/`New Child WBS`/`New
    Activity` above, each auto-selecting the thing it just created - can
    only ever move the selection FORWARD to something brand new, never
    back to something made earlier: without this command, a script that
    created two Activities and then wanted to set a field (`Set Baseline
    1`, `SetActivityPlannedFinish`, ...) on the FIRST one again had no
    way to get back to it once the second existed. `N` out of range (or,
    for `Select Activity`, a tombstoned index - see `Delete Activity`
    below) reports an error and leaves the current selection unchanged
    rather than selecting nothing. Selecting an Activity does not clear
    a currently-selected WBS node, or vice versa - they're independent;
    only `Select Activity`/`Select WBS` (or a row click) changes which
    one is treated as "current" for every other Schedule command's own
    implicit-selection reads
-   `Reschedule`: re-derives and writes every non-deleted Activity's own
    completion from the project-wide As-Of Date (set via the Activities
    tab's own As-Of Date field; `0`/not set leaves every Activity's
    completion unchanged). Prefers Actual Start over Planned Start when
    both are set; an Activity with Actual Finish set already reads as
    100% regardless of the As-Of Date. Deliberately scoped to
    completion only - this is NOT a full CPM reschedule: it never moves
    an Activity's own Planned/Actual dates, and never touches Status
    (set that by hand via `SetActivityStatus <text>` below).
    Project-wide, like `Set Baseline 1`/`Set Baseline 2` and `Purge
    Deleted Activities`, not limited to the current selection. Every
    run snapshots each Activity's own completion, as it stood right
    before this run, into a single "previous completion" slot -
    automatic and always one Reschedule back, unlike the deliberately
    person-triggered Baseline slots below
-   `Set Baseline 1`, `Set Baseline 2`: snapshots every non-deleted
    Activity's own CURRENT Planned Start/Finish dates into one of two
    independent baseline slots, overwriting whatever was captured there
    before - project-wide, like `Purge Deleted Activities` below, not
    limited to the current selection. The two slots are generic and
    unnamed (not fixed as "original plan" vs. "latest re-plan"); a
    later comparison/variance feature is expected to let the person
    pick which one to measure against. A baseline exists so later
    schedule edits (moving an Activity's own Planned Start/Finish) have
    something fixed to be compared against - without one, "are we
    ahead or behind" has no stable reference, since the live Planned
    dates are also the thing a person would naturally adjust as the
    project goes
-   `Sync Shading to Activities`, `Sync Shading to As-Of Date`: the "4D"
    visualization pair - both push a linked Activity's own progress into
    the matching scene entity's existing Phase Ratio shading
    (`SHADE.Face_PhaseRatio` and friends), for every Face/Polyline/
    Model1D/Model2D/Solid an Activity has been linked to (see the Extra
    Params panel's Bulk Edit/Assign Missing tabs - typing the Activity's
    own persistentId as the `activityId` key links an entity to it). A
    `group` link is accepted too, and - unlike the entity itself, which
    has no Phase Ratio field of its own - now CASCADES: every Face/
    Polyline/Model1D/Model2D/Solid the Group owns (its own member index
    ranges, same ones Scene Explorer's "Ungrouped" bucket is computed
    against) picks up the Group's own linked Activity's value, except
    for any member that carries a more specific, direct link of its
    own - that one wins over its Group's own cascade. Where two Groups'
    own ranges overlap on the same member, the lower-indexed Group's
    cascade wins. `Sync Shading to Activities` reads each linked Activity's own
    stored completion (the same value `Reschedule` above writes, or
    whatever was set by hand). `Sync Shading to As-Of Date` instead
    derives a fresh 0..1 ratio from the project's own current As-Of Date
    against each linked Activity's own Planned/Actual Start and Planned
    Finish - the same derivation `Reschedule` itself uses, except
    nothing here ever writes back to that Activity's own stored
    completion: scrubbing the As-Of Date and re-running this is a purely
    visual preview, not a status update. Neither is saved to the project
    file as its own result (Phase Ratio itself already is, same as any
    hand-set value) and neither has anything to show on a project with
    no Activity-linked entities yet
-   `Put Activity On Hold`: puts the currently selected Activity on
    hold as of the project's own current As-Of Date. A no-op (with a
    message, not an error) if no Activity is selected, the Activity is
    already on hold, or it's already finished (Actual Finish set) -
    there's nothing left to pause. Only the most recent hold/Resume
    cycle is ever remembered; putting an already-resumed Activity back
    on hold a second time overwrites the record of the first cycle
-   `Resume Activity`: takes the currently selected Activity off hold
    as of the project's own current As-Of Date, and pushes its own
    Planned Finish out by however long it sat on hold (the remaining
    work shifts out rather than Finish staying where it was) - Planned
    Start, both Actual dates, and both Baselines are left untouched.
    A no-op (with a message) if the selected Activity isn't currently
    on hold
-   `Link Current Selection`: links every entity currently selected in
    the 3D scene (the same selection the Extra Params panel's own Bulk
    Edit/Assign Missing tabs act on) to the currently selected Activity,
    from the Selected Activity tab's own "Linked Objects" panel - the
    friendlier picker scheduleLinking.pde's own header comment always
    expected as a later step, replacing having to find and type an
    Activity's own raw persistentId by hand through Extra Params. A
    no-op (with an error) if no Activity is currently selected; linking
    an empty selection links nothing. The Linked Objects panel's own
    list of what's currently linked, each with an inline `x` to unlink,
    is read-only from the menu/command line - unlink a specific one with
    `UnlinkObject` below
-   `Auto Link And Activity From Selected Faces`: collapses `New
    Activity` + `Link Current Selection` above into one command, scoped
    to the 'face' category of the current 3D selection only (not the
    whole cross-category selection `Link Current Selection` itself
    acts on). The selected faces are grouped into clusters first,
    rather than producing one flat pile of unrelated Activities:
    - two selected faces are in the same cluster iff they share a
      vertex - literally the same point in the shared vertex pool, not
      merely coincident coordinates - and clusters are the connected
      components of that adjacency over the CURRENTLY SELECTED faces
      only, so an unselected face sharing a vertex never pulls anything
      in or merges two clusters together
    - a cluster of 2+ faces gets one new container WBS node (attached
      under whichever WBS node is currently selected, same rule `New
      Activity` already uses), a parent Activity under that WBS node
      (purely organizational - never itself linked to any face), and
      one child Activity per face in the cluster, each attached to that
      same WBS node and linked to its own face
    - a cluster of exactly 1 face (sharing no vertex with any other
      selected face) gets no WBS node and no parent - just its own
      single Activity, attached under the currently selected WBS node
      the same as any other `New Activity`, linked to that one face

    Every new Activity's own name is auto-derived from that face's real
    geometry: its orientation/inclination (read through the same
    compass-direction/"Roof" phrasing the viewport's own hover text
    already uses for a face's tilt), its own area in m², and its own
    center point converted to real-world longitude/latitude - e.g. `Face
    12: NW - 5°, Inclination 45°, 23.40 m² (40.71280, -74.00600)`, or
    just `Face 7: Roof, 10.00 m² (...)` for a flat face. A no-op (with a
    message, not an error) if no face is currently selected. Returns how
    many Activities were created (parent + child + singles - the WBS
    container nodes themselves aren't counted)
-   `Draft Schedule From Selected Faces`: the scheduling counterpart to
    `Auto Link And Activity From Selected Faces` just above - same face
    selection, same shared-vertex clustering - but instead of creating
    anything, it (re)schedules whichever Activity each selected face is
    ALREADY linked to (however that link was made), turning that face's
    own area into a duration in days: `durationDays = ceil(area /
    Production Rate)`, where Production Rate (m²/day) is the Activities
    tab's own project-wide Spinner/global (`SetProductionRate` below).
    `Sequential Scheduling` (also a project-wide Spinner/global,
    `SetDraftScheduleSequential` below, on by default) picks between two
    modes: ON models one crew working through every schedulable Activity
    in selection order, back-to-back (each one's own start is the
    previous one's own finish); OFF gives every schedulable Activity its
    own duration but the same shared start date, as if every face had
    its own crew. Either way, the very first (or, OFF, every) Activity
    starts from the Schedule tab's own As-Of Date when it's set, or
    today's date otherwise. A cluster of 2+ faces also gets its own
    parent Activity rolled up (start/finish set to the min start/max
    finish across that cluster's own children just scheduled) - skipped,
    not an error, if no such parent can be identified. A selected face
    with no linked Activity is silently skipped. A no-op (with a
    message, not an error) if no face is currently selected, or if
    Production Rate isn't a positive number. Returns how many Activities
    were actually (re)scheduled (children/singles only - a parent
    rollup, if any, isn't counted)
-   `SetProductionRate <m2PerDay>`: sets the Activities tab's own
    Production Rate Spinner/global (`Draft Schedule From Selected Faces`
    above's own m²/day work-rate constant) from the command line. Must
    be greater than 0
-   `SetDraftScheduleSequential <true|false>`: sets the Activities tab's
    own Sequential Scheduling Spinner/global (`Draft Schedule From
    Selected Faces` above's own scheduling-mode toggle) from the command
    line. Shared with `Draft Schedule From Selected Polylines` below -
    there's one Sequential Scheduling toggle for both, not one per
    category
-   `Auto Link And Activity From Selected Polylines`: the polyline
    counterpart to `Auto Link And Activity From Selected Faces` above -
    same shared-vertex clustering (two selected polylines are in the
    same cluster iff they share a vertex), same WBS-node/parent/child
    structure for a cluster of 2+ polylines vs. a single Activity for an
    isolated one. Useful for road and track networks, pipe runs,
    electrical wiring, and other linear layouts where `...From Selected
    Faces` doesn't apply.

    Every new Activity's own name is auto-derived from that polyline's
    real geometry instead: its own length in meters, and its start and
    end points each converted to real-world longitude/latitude (a line,
    unlike a flat face, has two ends worth naming separately) - e.g.
    `Polyline 4: 182.30 m (40.71280, -74.00600) → (40.71500,
    -74.00800)`. A no-op (with a message, not an error) if no polyline
    is currently selected. Returns how many Activities were created
    (parent + child + singles - the WBS container nodes themselves
    aren't counted)
-   `Draft Schedule From Selected Polylines`: the scheduling counterpart
    to `Auto Link And Activity From Selected Polylines` just above - same
    polyline selection, same shared-vertex clustering - but instead of
    creating anything, it (re)schedules whichever Activity each selected
    polyline is ALREADY linked to, turning that polyline's own length
    into a duration in days: `durationDays = ceil(length / Production
    Rate)`, where Production Rate (m/day) is the Activities tab's own
    project-wide Spinner/global (`SetPolylineProductionRate` below) -
    kept separate from the m²/day Production Rate `Draft Schedule From
    Selected Faces` uses, since an area-rate and a length-rate are
    different units. `Sequential Scheduling` (shared with `Draft
    Schedule From Selected Faces` above, on by default) picks between
    the same two modes: ON models one crew working through every
    schedulable Activity in selection order, back-to-back; OFF gives
    every schedulable Activity the same shared start date, as if every
    polyline had its own crew. Either way, the very first (or, OFF,
    every) Activity starts from the Schedule tab's own As-Of Date when
    it's set, or today's date otherwise. A cluster of 2+ polylines also
    gets its own parent Activity rolled up the same way `Draft Schedule
    From Selected Faces` does. A selected polyline with no linked
    Activity is silently skipped. A no-op (with a message, not an error)
    if no polyline is currently selected, or if Production Rate (m/day)
    isn't a positive number. Returns how many Activities were actually
    (re)scheduled (children/singles only - a parent rollup, if any,
    isn't counted)
-   `SetPolylineProductionRate <mPerDay>`: sets the Activities tab's own
    Production Rate (m/day) Spinner/global (`Draft Schedule From
    Selected Polylines` above's own length-rate work-rate constant) from
    the command line. Must be greater than 0. This app has no km/m
    unit-toggle system anywhere, so this stays in meters - the field's
    own Spinner just uses a wider range than the m²/day one, since
    roads/tracks can run to tens of kilometers
-   `Attempt Write Reduce Duration Candidates From Selected WBS` /
    `Attempt Revise Schedule From Candidate`: the first "Reduce X"
    strategy (discussed when `Draft Schedule` was itself renamed from
    `Auto Schedule` - this is the genuinely "Auto" one, that actually
    searches for a better schedule rather than applying one fixed
    formula). "Reduce", not "Minimize" - minimize implies driving
    toward zero, which isn't a real possibility here.

    Unlike every `...From Selected Faces`/`...From Selected Polylines`
    command above, this one operates on a selection of ACTIVITIES in
    the schedule network itself - specifically, every Activity under
    the currently selected WBS node's own subtree (its descendants
    included), whether or not any of them is linked to a Face, a
    Polyline, or nothing at all.

    `Attempt Write...` never touches the live project - it only ever
    searches, then writes what it finds to disk, leaving the actual
    decision to apply any of it for a separate, later, explicit step
    (`Attempt Revise...` below). It tries re-timing the selected
    Activities under a handful of different priority rules (Longest
    Duration First, Shortest Duration First, Most Resource-Hungry
    First, Earliest Currently Scheduled First) - each a different,
    principled way to decide which Activity goes first whenever two
    Activities with no Link between them compete for the same Resource
    (`New Resource` above) - keeping every Link (precedence) and every
    Activity's own existing duration fixed throughout. An Activity
    outside the selected subtree that's linked to one inside it (by a
    Link crossing the subtree's own boundary) is treated as a fixed
    boundary: its own dates anchor the in-subtree Activity's own
    earliest start where it's an external predecessor, but are never
    themselves touched - and an external SUCCESSOR relationship isn't
    checked by the search itself at all (safe only because nothing
    reaches the live project until a person explicitly reviews and
    applies a candidate - see `Attempt Revise...` below).

    Every resulting candidate that doesn't actually finish earlier than
    the subtree's own current schedule is discarded; what's left is
    de-duplicated (several priority rules often agree when there's
    little or no contention to resolve) and sorted earliest-finish
    first. One XML file is written per surviving candidate into the
    project's own folder, named
    `<ProjectName>_ReduceDuration_<WbsNodeName>_Rank<N>.xml` (Rank 1 =
    earliest finish) - never into the project file itself. "Attempt",
    on both these commands and no other command in this file: every
    other `...From Selected X` command above only ever no-ops for a
    reason entirely within the caller's own control (nothing selected,
    a rate left at 0); a correctly-invoked `Attempt Write...` can still
    come back with nothing (a message, not an error) because the
    selected subtree genuinely has no Resource contention worth
    resequencing or no recoverable schedule slack, and a correctly-
    invoked `Attempt Revise...` can fail because the live schedule
    drifted out from under a file written earlier - neither outcome
    means the person did anything wrong, which is exactly what
    "Attempt" is meant to signal.

    `Attempt Revise Schedule From Candidate` opens a file-picker (same
    open-style dialog `Open`/`Import gbXML` etc. above already use,
    starting in the project's own folder) for one of those XML files,
    then applies it - the one point in this whole feature that ever
    writes to the live schedule. Each Activity it names is looked up by
    its own stable `persistentId` (not by array index), so this stays
    safe even if Activities were created or purged in the meantime; any
    Activity no longer found (since deleted) is silently skipped, not
    an error on its own - only reported if nothing in the file could be
    applied at all. One undo step for the whole file, same granularity
    `Draft Schedule From Selected Faces`'s own apply step already uses.
    The caption itself stays bare/dialog-only, consistent with every
    other file-picker caption's own convention (see this doc's own note
    under "Core commands" on `Open`/`Save As`/`Import OBJ` etc.) - to
    apply a candidate from a script or the command line, use the dotted
    form instead, which takes the candidate file's path directly with
    no dialog: `ATTEMPT.REVISE.SCHEDULE.FROM.CANDIDATE <path>`
-   `Attempt Write Reduce Overallocation Candidates From Selected WBS`:
    the second "Reduce X" strategy, sharing the exact same
    `Attempt Revise Schedule From Candidate` apply step above rather
    than a second one of its own - its own candidate files use the
    identical XML schema, just a different root tag and score field, so
    that one Revise step reads either kind without caring which wrote
    it.

    This exists to close a gap `Attempt Write Reduce Duration
    Candidates...` deliberately leaves open: that command's own search
    only ever levels Resource demand AMONG the selected WBS subtree's
    own Activities - an outside Activity sharing the same Resource is
    entirely out of its scope, so one of its candidates can still leave
    (or even worsen) a real conflict `Check Resource Overallocation`
    would flag. This command runs the same search (the same 4 priority
    rules, the same fixed Links/durations, the same WBS-subtree
    selection), except:

      - its own placement step treats every Resource-sharing Activity
        OUTSIDE the selected subtree as fixed, already-consumed
        capacity (read from its own live dates, never moved), so the
        search actively steers subtree Activities clear of outside work
        wherever precedence still allows it to;
      - and a candidate is scored by total project-wide overallocated
        Resource-days (the same count `Check Resource Overallocation`
        itself would report, with the subtree's own Activities swapped
        to that candidate's dates and everything else left exactly
        where it lives) - never by how early the subtree finishes. Only
        a candidate that leaves STRICTLY FEWER overallocated
        Resource-days than the subtree's own current schedule is kept;
        a candidate that finishes earlier but resolves nothing is
        exactly as useless here as a non-improving candidate is to
        Reduce Duration.

    Files are named
    `<ProjectName>_ReduceOverallocation_<WbsNodeName>_Rank<N>.xml` (Rank
    1 = fewest overallocated Resource-days left) into the project's own
    folder - never into the project file itself, and never touching the
    live schedule until `Attempt Revise Schedule From Candidate` above
    is explicitly run on one of them. Same "Attempt" reasoning as Reduce
    Duration above: a correctly-invoked `Attempt Write...` can still
    come back with nothing (a message, not an error) because the
    selected subtree genuinely has no overallocation worth resequencing
    away, or because resequencing it can't actually relieve any -
    neither means the person did anything wrong
-   `ParallelizeActivity <n 2..16> <startPercent> <finishPercent> [wrapInWbs
    true|false]`: turns the currently-selected Activity into a fork/join
    - a pre step, `n` Activities that run in PARALLEL, and a post step
    that merges them back together. (The Selected Activity tab's own
    form for this labels `startPercent`/`finishPercent` as "Setup %"/
    "Teardown %" instead, to avoid reading like the tab's own "Planned
    Start"/"Planned Finish" date fields just above it - same parameters,
    just a clearer name for the form than for this command line.)
    `startPercent`/`finishPercent` are ADDED ON TOP of the original
    Activity's own duration, not carved out of it: the pre step's
    duration is `startPercent` of the original's
    own duration, the post step's duration is `finishPercent` of it, and
    the `n` parallel pieces keep the ORIGINAL's full, un-shrunk duration
    as their own window - so the overall finish lands LATER than the
    original Activity's own Planned Finish by `startPercent + finishPercent`
    percent of its duration (real fork/join overhead, like CI setup/
    teardown or render pre/post-passes, takes real additional wall-clock
    rather than eating into the job's own budget). The ORIGINAL Activity
    becomes the pre step in place (same index/`persistentId` - every
    existing Link or linked scene object pointing at its own START stays
    valid, untouched; only its Planned Finish moves, from
    `startPercent` of its own duration past its own Planned Start); `n`
    brand-new Activities each get an FS Link from the pre step (lag 0)
    and default to spanning that full original duration (same start/
    finish as each other - the post step's own converging Links, below,
    already wait for whichever one actually finishes last, so there's no
    need to pre-guess an uneven split); one more brand-new Activity
    becomes the post step, with one converging FS Link from EACH of the
    `n` parallel pieces (a true merge, not a chain). Any pre-existing
    Link that treated the original Activity as a PREDECESSOR (i.e.
    something else waited on its finish) is re-pointed onto the new post
    step instead, since that's what now represents when the work is
    truly finished; a pre-existing Link where the original was the
    SUCCESSOR is left alone, since the pre step still starts exactly
    where the original did. The original Activity's own Resource
    Assignments are copied onto every new piece (`n` parallel pieces and
    the post step) as a starting point to edit down - nothing can guess
    how work actually splits across `n` unknown parallel branches.
    `wrapInWbs` (default false) optionally creates one new WbsNode, as a
    CHILD of whatever WbsNode the original Activity already belonged to
    (one level deeper, not replacing its position), and reparents the
    pre step plus every new piece under it. Refuses with an error if `n`
    is outside 2..16, if `startPercent`/`finishPercent` are negative, or
    if the selected Activity doesn't already have a positive Planned
    Start/Finish range to split
-   `SplitActivity <n 2..16> <gap> [wrapInWbs true|false]`: one command,
    two different behaviors depending on whether the currently-selected
    Activity is On Hold (`Activities.isCurrentlyOnHold()`) - `n` and
    `gap` are only ever used by the second of the two:

      - **On Hold**: splits off the historical, already-finished
        portion into a new "Completed" Activity (spanning the original's
        own Planned Start through its `suspendDate`, with its own
        Actual Start/Finish set and Completion set to 100%), and leaves
        the ORIGINAL Activity as the remaining piece - still On Hold,
        its own `suspendDate`/`resumeDate` completely untouched, only
        its own Planned Start moved forward to where the completed work
        left off. `n`/`gap` are ignored entirely on this branch - there
        is no manual input, the cut point is simply the Activity's own
        `suspendDate`. The existing, unmodified `Resume Activity` is
        exactly what later closes out the remaining piece and pushes
        its own Planned Finish out by however long it sat held, same
        as it always has. Refuses with an error if the Activity hadn't
        actually started yet when it went on hold (nothing to split
        off as "Completed").
      - **Not On Hold**: the general-purpose version - `n` pieces
        chained FS end-to-end, a single shared `gap` (Link lag) between
        every consecutive pair, each piece sized by equal division of
        the remaining duration (any rounding remainder absorbed into
        the very last piece, so it still lands exactly on the
        original's own Planned Finish). Refuses with an error if `n` is
        outside 2..16, if `gap` is negative, if `gap` leaves no positive
        duration for the pieces themselves, or if the selected Activity
        doesn't already have a positive Planned Start/Finish range to
        split.

    Both branches keep one piece as the ORIGINAL Activity (same
    index/`persistentId` - zero repointing for anything pointing at
    whichever end stays with it) and spin off the rest as brand-new
    Activities, same `scheduleParallelizeActivityForkJoin()` precedent
    just above, just differing in WHICH end stays original: the earliest
    piece when not On Hold, the remaining (latest) piece when On Hold.
    Any pre-existing Link where the original Activity was the
    PREDECESSOR is re-pointed onto the new LAST piece in the Not On
    Hold branch (same reasoning as `ParallelizeActivity`'s own Post
    repoint); the On Hold branch needs no repointing at all, since the
    original's own Planned Finish never changes there. The original
    Activity's own Resource Assignments are copied onto every new piece
    in both branches; `wrapInWbs` (default false) optionally creates one
    new WbsNode, as a child of whatever WbsNode the original Activity
    already belonged to, and reparents every piece under it - same as
    `ParallelizeActivity`.
-   `New Calendar`: creates a new Calendar named "Calendar N" with a
    default Monday-Friday working-days pattern and no exception days.
    The very first Calendar created in a project also becomes the
    project's own default outright; every later one leaves the current
    default alone until `SetDefaultCalendar` below explicitly changes
    it. Project-wide, like `Set Baseline 1`/`Set Baseline 2` above.
    Calendars exist for working-day-aware scheduling math - `Compute
    Critical Path` just below is their own main consumer - a Calendar's
    own working days and exception days can be edited with the
    command-line-only actions below, or from the Schedule tab's own
    Calendars sub-tab
-   `Compute Critical Path`: a one-shot, non-mutating forward/backward
    pass over every Activity and Relationship, calendar-aware via the
    Calendars just above. Never saved to the project file and never
    moves any Activity's own dates - it only computes and displays,
    from the Schedule tab's own Critical Path sub-tab, each Activity's
    Early/Late Start/Finish, Total Float, and whether it's Critical
    (zero or negative float). The result is cleared by the next
    Schedule or Calendar edit of any kind - run this again any time to
    see current numbers. If the Relationships contain a cycle (A
    depends on B which depends on A, however many hops), nothing is
    computed and the Critical Path sub-tab names which Activities are
    caught in it instead
-   `New Resource`: creates a new Resource named "Resource N" with a
    default max availability of 1 unit, from the Schedule tab's own
    Resources sub-tab. Resources are master data, like Calendars - not
    part of a WBS/Activity/Link, and not undoable via `Undo Schedule
    Change`/`Redo Schedule Change`. A Resource is assigned to one or
    more Activities (with a per-assignment unit count) from the
    Activities tab's own Selected Activity panel, or via `AssignResource`
    below
-   `Check Resource Overallocation`: a one-shot, non-mutating sweep over
    every Resource and its assignments, calendar-aware the same way
    `Compute Critical Path` is (each assignment is checked against its
    own Activity's effective Calendar, not a per-Resource calendar -
    Resources have none). For each Resource, every day any assigned
    Activity occupies (its own Planned Start through Planned Finish,
    inclusive of both ends - deliberately not the "duration" convention
    `Compute Critical Path` uses) has the `units` from every assignment
    working that day summed; a day whose summed demand exceeds the
    Resource's own max availability is flagged. Never saved to the
    project file and never changes any assignment - it only computes
    and displays, from the Schedule tab's own Resources sub-tab, which
    Resources are overallocated, their peak demand, and the specific
    overallocated days. The result is cleared by the next Schedule,
    Calendar, or Resource edit of any kind - run this again any time to
    see current numbers
-   `Select Likely Spatio-Temporal Clashes`: a one-shot, non-mutating
    sweep over every pair of Polylines (roads/tracks, not faces or
    other geometry) that are each linked to an Activity (the same
    Extra Params `activityId` link described under `Sync Shading to
    Activities` above), looking
    for pairs whose physical paths come closer than their combined
    clearance *while* their linked Activities' Planned Start/Finish
    windows actually overlap. Two Polylines linked to the same Activity
    are never compared against each other (one piece of work, not two
    trades competing for space), and a pair whose Activities don't
    overlap in time is skipped before any geometry math runs regardless
    of how close the paths are. For each remaining pair, every
    segment-to-segment distance between the two Polylines (by default,
    their raw authored vertices - a `CURVE_SPLINE`/Arc Polyline is
    tested on its straight control polygon, not its true curve, same
    basis `Polylines.draw()`'s own OBJ export already treats as "real"
    geometry; the Clash Detection sub-tab's own "Use Tessellated Curves
    (Spline/Arc)" toggle switches a `CURVE_SPLINE`/Arc Polyline onto
    its own true tessellated curve instead -
    `Polylines.tessellatedVertices()`, with no weight-bulge applied -
    more accurate right near a curved vertex, at the real extra cost of
    testing many more, much shorter segments; off by default, and
    deliberately scoped to `CURVE_SPLINE`/Arc only - a plain
    `CURVE_STRAIGHT` Polyline's own separate weight-bulge, a related
    but different mechanism, is left alone either way) is checked with
    a closest-point-between-two-segments calculation (correct even for
    skew segments that never exactly touch, unlike plain segment
    intersection), and the single smallest
    distance found across every segment pair is kept as that pair's
    overall closest point pair - so multiple segment-pairs tying at a
    shared/near-shared vertex still produce one report row, not
    several. That single closest point pair's own gap is then split
    into a horizontal (XY-plane) gap and a vertical (Z-axis) gap, each
    checked against its own independently-configurable required
    clearance - a pair clashes only when it is close on *both* axes at
    once (not just one isotropic "sphere" distance), since a road
    passing over or under a track on a bridge only needs a modest
    vertical clearance (soffit to track) however tight their plan-view
    gap is, while two roads running side by side at the same grade need
    generous horizontal clearance (lane/shoulder width) however their
    elevations line up - one scalar clearance can't represent both.
    Required clearance for a pair, on each axis separately, is the sum
    of each side's own *effective* clearance on that axis: a
    per-Polyline override, settable like any other opaque Extra Params
    value via the Extra Params panel's Bulk Edit/Assign Missing tabs
    under the key `clashClearance` (horizontal) or
    `clashVerticalClearance` (vertical), falling back to the
    project-wide `Default Horizontal Clearance (m)` / `Default Vertical
    Clearance (m)` fields on the Schedule tab's own Clash Detection
    sub-tab (persisted project-wide, meters only - no unit toggle
    exists) when no override is set. The report, from that same
    sub-tab, lists every clashing pair's Polylines, linked Activities,
    the overlapping date window, and both the horizontal and the
    vertical gap versus their own required clearance, worst (most
    severe on whichever axis is more violated) first. "Likely" in the
    name is deliberate, not just evocative - the straight-
    control-polygon approximation near a curved Polyline's own
    vertices, and a pure closest-point horizontal/vertical clearance
    check in general, is a heuristic proxy for real-world conflict, not
    a certified clash check. Despite the name, this command DOES act on
    the scene - unlike every other one-shot report in this section, it
    replaces the current 3D selection with every Polyline that took
    part in any hit found (deduplicated, so a Polyline clashing with
    several others is only selected once), the exact same "replace the
    whole selection" rule a Scene Explorer row click already follows;
    a zero-hit run still replaces the selection, with nothing, rather
    than leaving a stale prior selection on screen. It does not and
    cannot select the linked Activities themselves the same way -
    Activities aren't scene geometry, so they have no entry in the
    Extra Params panel's own selectable categories and live in the
    Schedule tab's own WBS tree instead. Otherwise never saved to the
    project file and never changes any Polyline or Activity - it only
    computes, selects, and displays. The result is cleared by
    the next Schedule edit of any kind (Activity dates drive the time
    window) or Scene3D edit of any kind (Polyline geometry, links, and
    clearance overrides all live there) - run this again any time to
    see current numbers

The Schedule tab's own `Gantt` sub-tab (no menu item of its own - a pure
view, nothing to trigger) draws every non-deleted Activity, grouped by
WBS, as one bar each against a single shared date axis spanning the
project's own earliest to latest Planned/Baseline date. Each bar is
split to show live progress (`Activities.completion`) and, when
`Compute Critical Path` has been run this session, colored red for
whichever Activities it flagged as critical; a thin outline bar behind
each live bar shows Baseline 1/2 where either is set, so slippage is
visible at a glance. Relationship (`Links`) dependencies are drawn as
arrows between bars, and any day `Check Resource Overallocation` found
over capacity is ticked on the axis itself. A vertical line marks the
project's own As-Of Date when one is set. Like Critical Path and
Resource Overallocation, nothing here is saved to the project file -
it's a read of whatever the schedule, baselines, and those two results
already hold, recomputed fresh every time the tab is drawn.

-   `Show Schedule Gantt` (and, the same way, `Show Schedule Activities`,
    `Show Schedule Selected Activity`, `Show Schedule Link Selection`,
    `Show Schedule Calendars`, `Show Schedule Critical Path`, `Show
    Schedule Resources`, `Show Schedule Clash Detection`): switches the rollout side panel straight to
    that Schedule child tab, the same way clicking its own header button
    would - command-line/script only, since a real click is already the
    easiest way to do this during normal use. Exists for an image test
    to get a specific Schedule child tab (the Gantt chart, say) actually
    on screen before its own `REC.png` fires: a screenshot
    (`saveFrame()`, via `REC.png`) captures the whole window, rollout
    panel included, so it only shows a particular tab's content if that
    tab is the one selected at the moment it fires. This is a different
    piece of state from `^Schedule` (see "Open a menu-bar tab" below),
    which only opens the TOP MENU BAR's own `Schedule` dropdown, not
    this side panel

-   `Delete Activity`: tombstones (soft-deletes) the currently selected
    Activity and clears the selection; a no-op if nothing, or an
    already-deleted Activity, is selected. Does not remove it from the
    project - see `Purge Deleted Activities` below for that
-   `Delete WBS`: removes the currently selected WBS node and clears
    the selection; its own child WBS nodes and any directly-assigned
    Activities are promoted up to its former parent rather than being
    deleted themselves
-   `Purge Deleted Activities`: permanently removes every tombstoned
    Activity (and compacts the remaining Activities' own indices,
    which `RemoveLink`/`AddLink`/the command-line `Activity` arguments
    below address by index); a no-op if nothing is currently tombstoned

Command-line/script only - these take a text, number, or target
argument a plain menu click has no way to supply, so there's no menu
item for them, only the command line and the rollout panel's own
matching field. `Activity`/`WBS`/`Link` indices below are the same
0-based indices `allActivities`/`allWbsNodes`/`allLinks` use
internally and these commands always act on the one currently selected
in the Schedule tab (for `AddLink`, the currently selected Activity is
one endpoint, the other is the `<targetActivityIndex>` argument):

-   `SetActivityName <text>`, `SetWbsCode <text>`, `SetWbsName <text>`:
    the rest of the line, rejoined with single spaces, becomes the new
    value - so a multi-word name doesn't need quoting (e.g.
    `SetActivityName Pour Foundation Slab`)
-   `SetActivityStatus <text>`: same rejoining as above
-   `SetActivityCompletion <0..1>`: clamped to 0..1 on write, same
    "clamp rather than reject" policy `Phase Ratio`'s own setter uses
-   `SetActivityPlannedStart <yyyy-MM-dd|clear>`,
    `SetActivityPlannedFinish <yyyy-MM-dd|clear>`,
    `SetActivityActualStart <yyyy-MM-dd|clear>`,
    `SetActivityActualFinish <yyyy-MM-dd|clear>`: `clear` (or `none`,
    or an empty argument) resets the date to "not set"; any other value
    must parse as `yyyy-MM-dd` (optionally with a longer
    `yyyy-MM-ddT...` suffix, which is ignored) or the command reports an
    error and leaves the date unchanged
-   `SetAsOfDate <yyyy-MM-dd|clear>`: same parsing/`clear` convention as
    the four Activity date setters above, but project-wide rather than
    acting on the currently selected Activity - the command-line
    counterpart to the Activities tab's own As-Of Date Year/Month/Day
    field, which `Reschedule` and `Sync Shading to As-Of Date` above,
    and the Gantt chart's own As-Of Date line, all read
-   `ReparentWbs <root|wbsIndex>`: moves the currently selected WBS node
    under a new parent - `root` for the top level, or another WBS
    node's own index. Refused (with an error, nothing changed) if the
    target doesn't exist or would make the selected node its own
    ancestor
-   `AddLink <targetActivityIndex> <to|from> <FS|SS|FF|SF> <lagDays>`:
    creates a Relationship between the currently selected Activity and
    `<targetActivityIndex>`. `to` makes the currently selected Activity
    the predecessor (current → target); `from` makes it the successor
    (target → current). The type must be exactly one of `FS`/`SS`/`FF`/
    `SF` (case-insensitive) - unlike `IMPORT.P6XML`'s own tolerant
    default to Finish-to-Start on an unrecognized file value, a
    command-line typo here is reported back rather than silently
    substituted
-   `RemoveLink <linkIndex>`: removes the Relationship at that index
-   `UnlinkObject <category> <index>`: removes an Activity link
    (scheduleLinking.pde) from one scene entity, the command-line
    counterpart to the Linked Objects panel's own inline `x` button -
    `category` is one of `face`/`polyline`/`model1d`/`model2d`/`solid`/
    `group`/`camera`/`section`, `index` its own 0-based index within
    that category. A no-op (with an error) if `category`/`index` don't
    resolve to a real entity; unlinking an entity with no link at all is
    likewise a harmless no-op

Command-line/script only, Calendars - `<calendarIndex>` below is the
same 0-based index `allCalendars` uses internally, not tied to any
current selection (unlike the Activity/WBS/Link commands above, a
Calendar has no "currently selected" concept of its own):

-   `SetDefaultCalendar <calendarIndex|none>`: picks which Calendar is
    the project's own default (used by any Activity that hasn't
    overridden it); `none` clears the default back to unset
-   `SetCalendarName <calendarIndex> <text>`: same rejoining as
    `SetActivityName` above
-   `ToggleCalendarWorkingDay <calendarIndex> <0..6>`: flips whether
    that one weekday is a working day on that Calendar - `0` is Sunday
    through `6` Saturday (not ISO's Monday=1)
-   `AddCalendarExceptionDay <calendarIndex> <yyyy-MM-dd>`,
    `RemoveCalendarExceptionDay <calendarIndex> <yyyy-MM-dd>`: adds or
    removes a single non-working exception day (a holiday) on that
    Calendar, regardless of its weekday. One-directional - there's no
    way to mark a day that would normally be non-working (e.g. a
    Saturday) as working instead
-   `GenerateSpringTideExceptionDays <calendarIndex> <startDate:yyyy-MM-dd> <endDate:yyyy-MM-dd> <daysBefore> <daysAfter>`:
    bulk-adds non-working exception days around every spring tide
    (the largest tidal range, at new/full moon, when the Sun and Moon
    align) between `<startDate>` and `<endDate>` inclusive - useful for
    blocking out a coastal or waterfront site's own schedule around
    dates with elevated tide/flood risk. For each spring tide found,
    blocks every day from `<daysBefore>` days before it through
    `<daysAfter>` days after it (either can be `0`; they don't have to
    match - real tide/operational risk isn't necessarily symmetric
    around the exact moment of syzygy). Deliberately generates plain
    exception days, not a Calendar Season (`GenerateClimateSeason`
    below) - a season always recurs on the same day-of-year every
    year, which fits climate but not spring tides: 12 synodic months
    run about 11 days short of a solar year, so each year's own spring
    tide dates land about 11 days earlier than the year before, never
    repeating on a fixed calendar date. Built on the same lunar-phase
    calibration `Moon3D`'s own sky position uses (a real, documented
    New Moon reference - see `functions.pde`'s `MoonPosition()`), so
    it's only as accurate as that simplified model - expect dates
    accurate to within roughly a day, not a precise tide-table
    forecast. Already-blocked days aren't double counted; re-running
    the same range is harmless
-   `SetActivityCalendar <calendarIndex|default>`: overrides which
    Calendar applies to the currently selected Activity; `default`
    clears the override back to "use the project's own default
    Calendar"

Command-line/script only, Calendar Seasons - a season is a named,
recurring blackout rule layered on top of a Calendar's own weekday
mask/exception days above, addressed by `<seasonIndex>`, the same
0-based position within that one Calendar's own season list that
`<calendarIndex>` resolved. A season only ever turns an otherwise-
working day OFF (the same one-directional convention exception days
already use); a weekend or a named exception day is never turned back
to working by a season:

-   `AddCalendarSeason <calendarIndex> <startMM-dd> <endMM-dd> <name>`:
    adds a manually-ranged recurring season, blocking every day of year
    from `<startMM-dd>` through `<endMM-dd>` inclusive (no year - a
    season applies every year a project's own schedule spans), e.g.
    `AddCalendarSeason 0 11-15 03-15 Winter Shutdown` blocks every
    November 15 through the following March 15. Wraparound-aware: a
    start month/day later than the end month/day (as in that example)
    is understood as crossing the year boundary, not an empty range
-   `GenerateClimateSeason <calendarIndex> <layer> <stat> <below|above> <threshold> <name>`:
    adds a season whose blocked days are derived from real climate data
    rather than typed by hand - CWEEDS historical data by default
    (`Download Climate Engineering`/`Update Climate Engineering`
    above), or Climate Typical Year data instead (`Update Climate
    Typical Year`/`Use Climate Typical Year`) if that's the currently
    active data source when this command runs. For every day of year,
    pools that layer's own daily representative value (the day's
    minimum hourly value for a `below` rule, its maximum for `above` -
    whichever extreme that comparison direction actually cares about)
    within a `Days Merged Count`-wide window centered on that day (the
    same day-merging convention used elsewhere in this app), then
    blocks that day if the pooled `<stat>` crosses `<threshold>`. With
    CWEEDS, that pool spans every year currently in the `Sample Year
    Start`/`Sample Year End` range as well as the day window; Climate
    Typical Year is a single composite year with no year-to-year spread
    at all, so there `Sample Year Start`/`Sample Year End` play no part
    and the pool comes purely from merging days within that one year -
    a wider `Days Merged Count` is what gives it a real distribution to
    compute `<stat>` from, not a bigger year range. `<layer>` and
    `<stat>` are free-text phrases,
    not internal tokens - `<layer>` is one of the real layer names shown
    throughout this app (e.g. `Surface Air Temperature`, `Surface Wind
    Speed`), `<stat>` one of the real probability labels: `Leaning Low`,
    `Well-tempered`, `Leaning High`, `25th Percentile`, `50th
    P.(Median)`, `75th Percentile`, `Minimum`, `Average`, `Maximum` -
    `Well-tempered` thresholds against the pooled distribution's own
    typical middle, `25th Percentile` against "at least a quarter of the
    pooled record is this severe or worse," and so on. Both phrases must
    be typed exactly (case-insensitive) since this app's own tokenizer
    doesn't protect embedded spaces even when quoted - e.g.
    `GenerateClimateSeason 0 Surface Air Temperature Well-tempered below
    -10 Freeze Risk` blocks every day of year whose pooled typical
    dry-bulb temperature runs below -10. A day with no pooled samples at
    all (no CWEEDS data loaded yet, or a `Sample Year Start`/`End` range
    with nothing in it) is left unblocked, not an error
-   `RefineCalendarSeasonWithEnsembleForecast <calendarIndex> <seasonIndex> [TwoWay|OneWay]`:
    re-evaluates a `GenerateClimateSeason` season's own stored
    layer/stat/comparison/threshold rule against whatever NAEFS Forecast
    data is currently loaded (`Download NAEFS Forecast`/
    `Update NAEFS Forecast` above), for just the days inside that
    forecast's own horizon - pooling across the `Sample Member
    Start`/`Sample Member End` ensemble members instead of across CWEEDS
    years, via the same stat. Lets a live forecast refine a long-run
    climate pattern for specific upcoming real dates as better data
    becomes available, without retyping the rule. `TwoWay` (the
    default) writes the forecast's own verdict outright either way - it
    can both add a block the pattern missed and lift one the pattern
    wrongly predicted for that one date. `OneWay` only ever adds a
    block: when the forecast comes out clear for a day, any earlier
    override for that day is removed instead, so `OneWay` can never
    force a pattern-flagged day back open - only warn of a surprise
    block the pattern didn't see coming. Refused (with an error) on a
    manually-ranged (`AddCalendarSeason`) season, which has no
    layer/stat rule to re-evaluate; a legitimate no-op, not an error, if
    no forecast data is loaded yet
-   `RemoveCalendarSeason <calendarIndex> <seasonIndex>`: removes a
    season (either kind) by index

Command-line/script only, Resources - `<resourceIndex>` below is the
same 0-based index `allResources` uses internally, not tied to any
current selection (a Resource has no "currently selected" concept of
its own, the same as a Calendar); `<assignmentIndex>` is the same
0-based index `allResourceAssignments` uses internally:

-   `SetResourceName <resourceIndex> <text>`: same rejoining as
    `SetActivityName` above
-   `SetResourceMaxAvailability <resourceIndex> <units>`: sets how many
    units of that Resource are available on any given working day; used
    as the threshold `Check Resource Overallocation` compares summed
    demand against
-   `AssignResource <resourceIndex> <units>`: creates a
    ResourceAssignment between the currently selected Activity and
    `<resourceIndex>`, at the given unit count. Refused (with an error,
    nothing changed) if no Activity is currently selected or
    `<resourceIndex>` doesn't exist
-   `RemoveResourceAssignment <assignmentIndex>`: removes the
    ResourceAssignment at that index
-   `SetResourceAssignmentUnits <assignmentIndex> <units>`: changes the
    unit count on an existing ResourceAssignment without removing and
    recreating it

