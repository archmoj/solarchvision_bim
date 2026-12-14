# Other menu commands

These correspond to menu items and toolbar buttons rather than numeric
values - type the name shown (spaces are fine) and press `Enter`; none of
them take an argument.

### Open a menu-bar tab

Prefixing a top-level menu-bar parent's name with `^` opens its dropdown,
the same way clicking that tab would - useful for scripting a screenshot
of a specific menu, or for an image test that checks a dropdown renders
correctly, without driving the mouse:

`^About`, `^File`, `^Edit`, `^Location`, `^Setup`, `^Layer`, `^Analysis`,
`^Shade`, `^View`, `^Visibility`, `^Create`, `^Select`, `^Selection`,
`^Convert`, `^Modify`, `^Match`, `^Transform`, `^Delete`, `^Capture`,
`^Schedule`, `^%`, `^Guide`

For example, `^Select` opens the `Select` dropdown, after which any of
its items (`Pick Select`, `Select All`, ...) can be run as its own
command, exactly as if you'd clicked it.

### Keyboard map

-   `Show Keyboard Map`: `?` (uiKeyboardMap.pde), or the `Guide` menu's
    only item - opens a full-screen, hover-only reference overlay
    drawing the whole keyboard (and numpad). Hovering any key lists
    every binding on it; hovering the left Shift/Ctrl/Alt key lists
    every binding anywhere that uses that modifier (the right-side
    copies are drawn but inert - a legend distinction only, since the
    real key handling never distinguishes left/right). There's no
    click-to-fire - clicking outside the keyboard, or pressing any key,
    just closes it again.

### Switch to a click-to-create tool

Running one of these switches the active tool; you then click (and for
some, drag) in the 3D viewport to actually place the object, instead of
giving all its coordinates on the command line the way `BOX`, `SPHERE`
and the other [object creation](core-commands.md#object-creation) commands do.

`Point`, `Polyline`, `Spline`, `Arc`, `Surface`, `Plane`, `Pyramid`,
`Polygon`, `Extrude`, `Solid`, `Section`, `Camera`, `Tetrahedron`,
`Dodecahedron`, and the 30 parametric-surface items, each named for the
shape it produces rather than by its own `n` number: `Dome Surface`
(n=1), `Egg-Crate Surface` (n=2), `Saddle Surface` (n=3), `Tetra Wave
Surface` (n=4), `Tetra Sphere` (n=5), `Grid Sphere` (n=6), `Torus`
(n=7), `Hyperbolic Disc` (n=8), `Paraboloid Dome` (n=9), `Hyperboloid
of Revolution` (n=10), `Helicoid` (n=11), `Catenoid` (n=12), `Conoid`
(n=13), `Tractricoid` (n=14), `Monkey Saddle` (n=15), `Scherk's
Surface` (n=16), `Dini's Surface` (n=17), `Seashell` (n=18), `Torus
Knot` (n=19), `Supertoroid` (n=20), `Enneper Surface` (n=21), `Double
Cone` (n=22), `Rounded Barrel` (n=23), `Pinched Hourglass` (n=24),
`Twisted Paraboloid` (n=25), `Morphing Superellipse Volcano` (n=26),
`Quartic Double Saddle` (n=27), `Product-Sine Ripple` (n=28),
`Lissajous Pillow` (n=29), `Four-Spike Crater` (n=30) - the `n`
numbers themselves are unchanged, so existing saved scripts/files that
reference `n` directly still work

`Spline` behaves exactly like `Polyline` - click to add one point at a
time - except the result is a smooth curve through those points instead
of straight segments (see [Polyline, Arc and Spline creation](core-commands.md#polyline-arc-and-spline-creation)
above for what that means for `wgt`). `Arc` instead places a complete
circle in one click, sized from the same default length used elsewhere
(`Creator Length`, halved for the radius) and segmented like a polygon
(`Creator Polygon Degree`); use the `ARC` command directly for a partial
arc or an exact radius/segment count.

### Object-property tools (Pick / Change / Assign)

These come in threes, one per editable property (`Pivot`, `Layer`,
`Visibility`, `Weight`, `Seed/Material`, `tessellation`,
`Model1DsProps`, and the fractal-tree properties `BranchRatio`,
`BranchTilt`, `BranchTwist`, `DegreeMax`, `LeafSize`, `TreeBase`,
`TrunkSize`):

-   `Pick <property>`: click an existing object to read its value
-   `Change <property>`: click and drag to interactively change it on
    the selection
-   `Assign <property>`: apply the current default (see the matching
    `3D-create.*`/`3D-modify.*` value command above) to the selection

There's also a plain `Pick Select` / `Pick Select+` / `Pick Select-`
trio that switches the click-to-select tool between replace, add, and
subtract modes.

### Reassign (typed-value property edits)

`Reassign <Field> <value>` writes an exact value directly to every
currently selected object, with no mouse involved - the command-bar
counterpart of the rollout panel's **Properties → Modify Selected**
tab (see the main [README.md](../../README.md#properties-editing-an-objects-own-typed-fields)).
Unlike `Change`/`Pick`/`Assign` above, which switch the active tool and
apply a value by dragging, clicking, or reusing the current creation
default, `Reassign` takes the new value as its own argument and applies
it immediately to the whole current selection in one step. The
selection must be entities of a single category (and, for
`File Index`, a single Model2D kind) or this reports an error and
leaves everything unchanged; with more than one object selected, the
same value is written to every one of them, in a single undo step.

`<Field>` is one of: `Material`, `Tessellation`, `Layer`, `Weight`
(Face or Polyline); `Phase Ratio` (Face, Polyline, Model1D, Model2D, or
Solid); `Type Index`, `Degree Max`, `Seed`, `Trunk Size`, `Leaf Size`,
`Branch Tilt`, `Branch Twist`, `Branch Ratio`, `Tree Base` (Model1D);
`File Index` (Model2D); `Type`, `Zoom`, `Position Step`,
`Rotation Step` (Camera); `Power X`, `Power Y`, `Power Z` (Solid);
`Resolution` (Section).

### Selection

-   `Select All`, `Select All Cameras`, `Select All Faces`,
    `Select All Groups`, `Select All Model1Ds`, `Select All Model2Ds`,
    `Select All Polylines`, `Select All Sections`, `Select All Solids`,
    `Select All Vertices`, `Select All Terrain Vertices`
-   `Select Camera`, `Select Face`, `Select Group`, `Select TerrainVertex`,
    `Select Model1Ds`, `Select Model2Ds`, `Select Polyline`,
    `Select Section`, `Select Solid`, `Select Vertex`
-   `Deselect All`, `Invert Selection`, `Isolate Selection`
-   `Select Near Selected Vertices`, `Select Scene Isolated Vertices`
-   `Window Select`, `Window Select+`, `Window Select-`: draw a
    rectangle to replace, add to, or subtract from the selection
-   `Soft Selection`: enables falloff-based (proportional) selection -
    see `Soft Selection Falloff Power`/`Soft Selection Falloff Radius` above

### Groups

-   `Group Selection`, `Ungroup Selection`
-   `Attach Selection to Last Group`, `Dettach from Groups Selection`
-   `Begin New Group at Origin`, `Begin New Group at Pivot`
-   `Faces >> Groups`, `Groups >> Faces`, `Groups >> Model1Ds`,
    `Groups >> Model2Ds`, `Groups >> Polylines`, `Groups >> Solids`,
    `Groups >> Vertices`, `Model1Ds >> Groups`, `Model2Ds >> Groups`,
    `Polylines >> Groups`, `Solids >> Groups`, `Vertices >> Groups`,
    `LandGap >> Group`, `TerrainMesh >> Group`: switch the *current
    selection* from one category to another, bringing along everything
    that belongs to it in the new category - `Groups >> Faces` in
    particular is how you go from "the Group I just created" to "every
    Face that Group owns" (see the `SELECT` entry under
    [Selection and editing](core-commands.md#selection-and-editing) above for why
    `Select faces last` alone can't do this for a multi-face object)

### Deleting

-   `Delete All`, `Delete All Cameras`, `Delete All Faces`,
    `Delete All Groups`, `Delete All Model1Ds`, `Delete All Model2Ds`,
    `Delete All Polylines`, `Delete All Sections`, `Delete All Solids`
-   `Delete Selection`, `Delete Selection Isolated Vertices`
-   `Delete Scene Empty Groups`, `Delete Scene Isolated Vertices`

### %

The `%` top-menu tab (`^%`, alt key `5` - it sits directly above `%`
on the keyboard, since "%" itself has no letter of its own to draw a
shortcut from; placed just after `Schedule`, just before `Guide`)
holds the "Select All ..." family by schedule status, the
Successor/Predecessor select commands, and `Filter Non-Critical From
Selection` - split out of `Schedule` above onto their own tab once
that family had grown large enough on its own to be worth separating.
Same rules as every command under `Schedule` above: works identically
typed on the command line/in a script, and each is just a shared
function call away from the rollout panel's own equivalent, so the
menu, the command line, and the rollout panel can never drift apart.

-   `Select Immediate Successors`, `Select Immediate Predecessors`:
    replace the ENTIRE current 3D-scene selection, across every category
    at once (not one named category the way every `Select All X`
    command below is), with every entity linked to one of the currently
    selected Activity's own immediate neighbors - one hop only: any
    Activity a Link (`AddLink`, under `Schedule` above) points to
    directly FROM it (`Select Immediate Successors`) or directly INTO it
    (`Select Immediate Predecessors`), whatever that Link's own type
    (FS/SS/FF/SF) or lag. Neither command ever includes the currently
    selected Activity's own linked entities, only its neighbors'. A
    no-op (with a message, not an error) if no Activity is selected.
    Same direct-link-wins/Group-cascade precedence every other selection
    command here uses, and - like `Filter Non-Critical From Selection`
    just below - never changes which category's tab the Extra Params
    panel shows, since the result may span several categories at once
-   `Select All Successors`, `Select All Predecessors`: the full
    transitive closure of `Select Immediate Successors`/`Select
    Immediate Predecessors` just above - every Activity reachable by
    following any number of outgoing (`Select All Successors`) or
    incoming (`Select All Predecessors`) Links, however many hops deep,
    safe on a network with a cycle in it (it just stops revisiting an
    Activity it's already reached, rather than looping forever or
    reporting an error the way `Compute Critical Path` does for the same
    network). Same one-hop-vs-transitive-closure split, same cycle
    safety, same guard, same cross-category replace, same exclusion of
    the currently selected Activity's own linked entities, same
    cascade/Extra-Params behavior as just above
-   `Filter Non-Critical From Selection`: narrows whatever is currently
    selected in the 3D scene - any mix of categories/entities at once,
    the same cross-category selection `Link Current Selection` (under
    `Schedule` above) acts on - down to just the entities the most
    recent `Compute Critical Path` run (under `Schedule` above) found
    critical, dropping everything else from the selection outright,
    including anything with no Activity link at all. Named for what it
    actually removes rather than what it keeps - "filter X from Y"
    reads in English as removing X, and here it's the non-critical
    entities that get removed while the critical ones stay, so naming
    it that way avoids reading backwards. Same direct-link-wins/
    Group-cascade precedence and the same cached-result-only reading as
    `Select All Critical...` below - it selects nothing extra, it only
    ever removes entities that were already selected. Unlike every
    `Select All...` command, this touches every category the current
    selection actually spans at once (not one named category), never
    adds anything that wasn't already selected, and never changes which
    category's tab the Extra Params panel shows - collapsing a
    selection spanning several categories down to one would defeat the
    point of narrowing it. A no-op, selecting nothing extra and
    dropping nothing either, on a selection that's already empty
-   `Select All Critical Groups`, `Select All Critical Faces`,
    `Select All Critical Polylines`, `Select All Critical Model1Ds`,
    `Select All Critical Model2Ds`, `Select All Critical Solids`: selects
    every entity linked to an Activity the most recent `Compute Critical
    Path` run (under `Schedule` above) found critical (its own Total
    Float <= 0) - this reads ONLY that cached result rather than running
    the computation fresh itself, so it selects nothing on a project
    where `Compute Critical Path` has never been run this session, or
    where that run found a dependency cycle (reported there, not here).
    It also never goes back and re-checks that cached result's own
    Activity indices against the project's current state, so an
    Activity created or purged since the last `Compute Critical Path`
    run simply reads as not critical rather than risking a stale match.
    Unlike `Select All Delayed...`/`Select All Completed...`/
    `Select All Not Started...`/`Select All In Progress...` below, this one
    takes no As-Of Date and excludes nothing for being On Hold or
    Delayed - Critical is purely a property of the schedule's own
    network structure, independent of "where are we right now", so an
    entity can be selected by this AND by any of the other four at
    once. The last five also pick up a Group's own link - the same
    Group-link cascade `Sync Shading to Activities`/`Sync Shading to
    As-Of Date` (under `Schedule` above) use, and every `Select All...`
    command below shares too: a Group link reaches every member of that
    category inside the Group's own member range, except a member that
    carries its own, more specific, direct link - that member's own
    link decides its inclusion outright, whatever the Group says. Where
    two Groups' own ranges overlap on the same member, the lower-indexed
    Group wins. `Select All Critical Groups` itself never cascades this
    way - a Group is judged only by its own direct link, since (unlike a
    Face/Polyline/Solid/Model1D/Model2D) it's never itself a member of
    another Group
-   `Select All Delayed Groups`, `Select All Delayed Faces`,
    `Select All Delayed Polylines`, `Select All Delayed Model1Ds`,
    `Select All Delayed Model2Ds`, `Select All Delayed Solids`: selects
    every entity linked to an Activity that's overdue against its own
    current schedule as of the As-Of Date - not actually finished
    (Actual Finish still unset), yet the As-Of Date has already reached
    its own Planned Finish (or, for a "milestone" Activity, its own
    effective Start). This is exactly the condition
    `Select All Completed...` below would otherwise have silently
    counted as finished; `Select All Delayed...` picks up precisely what
    that exclusion drops. Once an Activity's own Actual Finish is set,
    however late, it's never "delayed" again - only `Select All
    Completed...` applies to it from then on. An Activity currently On
    Hold is excluded here too, same On-Hold-wins rule
    `Select All Completed...`/`Select All Not Started...`/
    `Select All In Progress...` below already have -
    a paused Activity reads as on hold, never also delayed, whatever its
    own Planned Finish says. Selects nothing on a project where no
    linked Activity is currently running late. Same Group-link cascade
    (last five, see `Select All Critical...` above) and the same
    cascade skip for `Select All Delayed Groups` itself as every other
    `Select All...` command here
-   `Select All Completed Groups`, `Select All Completed Faces`,
    `Select All Completed Polylines`, `Select All Completed Model1Ds`,
    `Select All Completed Model2Ds`, `Select All Completed Solids`, and
    `Select All Not Started Groups`, `Select All Not Started Faces`,
    `Select All Not Started Polylines`, `Select All Not Started Model1Ds`,
    `Select All Not Started Model2Ds`, `Select All Not Started Solids`:
    two legs of a three-way split of the project's own current As-Of
    Date against each linked Activity's own effective Start/Finish -
    every `asOfDays` lands in exactly one of Completed/Not
    Started/In Progress (see `Select All In Progress...` just below for
    the third leg) once that Activity's own dates are solid enough to
    compare against, and in none of the three otherwise (no
    Actual/Planned Start, or no Planned Finish, set at all):
    -   `Select All Completed...` selects every entity linked to an
        Activity that's already finished as of the As-Of Date - its own
        Actual Finish is set, or its own Planned Finish has already
        passed (a "milestone" Activity, whose own Planned Finish is at
        or before its own effective Start, counts as finished once its
        own effective Start itself has passed) - but see the Delayed
        exclusion above: an Activity nothing has actually confirmed
        finished is excluded from this one specifically, however its
        dates alone would otherwise read
    -   `Select All Not Started...` selects every entity linked to an
        Activity that hasn't started yet as of the As-Of Date - its own
        effective Start (Actual Start if set, else Planned Start)
        hasn't been reached
    Same Group-link cascade as `Select All Critical...` above (last
    five of each; a member's own direct link always wins over any
    linking Group's; the lower-indexed Group wins where two Groups'
    ranges overlap), and the same cascade skip for
    `Select All Completed Groups`/`Select All Not Started Groups`
    themselves, for the same reason - a Group is never itself a member
    of another Group. Both of these, and `Select All In Progress...`
    just below, additionally exclude anything whose linked Activity is
    On Hold as of the As-Of Date (see `Select All On Hold...` below, or
    `Put Activity On Hold` under `Schedule` above) - a paused Activity
    never counts as completed, not started, or in progress for these
    three, whatever its own Start/Finish dates alone would otherwise
    say. `Select All Completed...` additionally excludes anything whose
    linked Activity is Delayed as of the As-Of Date (see `Select All
    Delayed...` above) - without that exclusion, an Activity with no
    Actual Finish ever recorded would read as "completed" the moment
    the As-Of Date reaches its own Planned Finish, purely because
    nothing on record says otherwise; excluding Delayed keeps
    "completed" meaning only actually-finished, or still genuinely on
    schedule with nothing yet to suggest it's running late
-   `Select All In Progress Groups`, `Select All In Progress Faces`,
    `Select All In Progress Polylines`, `Select All In Progress Model1Ds`,
    `Select All In Progress Model2Ds`, `Select All In Progress Solids`:
    the third leg of the same three-way split as `Select All
    Completed...`/`Select All Not Started...` just above - replaces the
    matching category's whole current 3D-scene selection outright with
    every entity linked to an Activity that's "in progress" as of the
    project's own current As-Of Date - started (its own Planned/Actual
    Start has passed) but not yet finished (neither its own Actual
    Finish nor its own Planned Finish has been reached). An Activity
    with no Actual/Planned Start or no Planned Finish set at all is
    never "in progress", whatever its own stored completion happens to
    read. Each command selects nothing on a project with no
    Activity-linked entities in that category, or where every linked
    Activity turns out not to be in progress right now. Same Group-link
    cascade as `Select All Critical...` above (last five; a member's
    own direct link always wins over any linking Group's; the
    lower-indexed Group wins where two Groups' own ranges overlap), and
    the same cascade skip for `Select All In Progress Groups` itself,
    for the same reason. Also excludes anything whose linked Activity
    is On Hold as of the As-Of Date, the same exclusion `Select All
    Completed...`/`Select All Not Started...` just above both have.
    Deliberately kept adjacent to `Select All On Hold...` just below,
    rather than sorted purely by urgency, so that reaching for in-
    progress work also puts on-hold work in view - resuming a paused
    Activity can matter as much as tracking one that's actively running
-   `Select All On Hold Groups`, `Select All On Hold Faces`,
    `Select All On Hold Polylines`, `Select All On Hold Model1Ds`,
    `Select All On Hold Model2Ds`, `Select All On Hold Solids`: selects
    every entity linked to an Activity that's on hold as of the As-Of
    Date - either actively on hold right now (`Put Activity On Hold`,
    under `Schedule` above, with no `Resume Activity` since), or that
    was on hold at some earlier As-Of Date scrubbed back to (the closed
    interval between that hold and its own Resume). Selects nothing on
    a project where nothing has ever been put on hold. Same Group-link
    cascade (last five, see `Select All Critical...` above) and the
    same cascade skip for `Select All On Hold Groups` itself as every
    other `Select All...` command above

### Show, hide and show/hide

Most viewable elements have up to three related commands: `Show <X>`
(make it visible), `Hide <X>` (make it invisible), and `Show/Hide <X>`
(toggle it). `<X>` is one of:

`Cameras`, `CLMREC nearest`, `CLMREC stations`, `Climate Engineering nearest`,
`Climate Engineering stations`, `Earth Surface`, `Edges`, `Faces`, `Terrain Depth`,
`Terrain Mesh`, `Terrain Vertices`, `Terrain Texture`, `Leaves`, `Model1Ds`,
`Model2Ds`, `Moon Surface`, `NAEFS Forecast nearest`, `NAEFS Forecast stations`, `Normals`,
`Planets`, `Polylines`, `Sections`, `Selected 1D Edges`, `Selected 2D Edges`,
`Selected Cameras`, `Selected Faces Edges`, `Selected Faces Vertex Count`,
`Selected Group Box`, `Selected Group Edges`, `Selected Group Pivot`,
`Selected Terrain Vertices`, `Selected Polylines Vertices`,
`Selected Polylines Vertex Count`, `Selected Ref Pivot`,
`Selected Sections`, `Selected Solids`, `Selected Vertices`, `Sky`,
`Solar Section`, `Solid Section`, `Solids`, `Sun Grid`, `Sun Path`,
`Sun Pattern`, `Sun Surface`, `SWOB nearest`, `SWOB stations`,
`TMYEPW nearest`, `TMYEPW stations`, `Troposphere`, `Vertices`,
`Wind Flow`

`Unhide All Faces` and `Unhide Selected Faces` also exist as one-way
opposites of `Hide All Faces`/`Hide Selected Faces`. The same pattern
exists for polylines specifically: `Hide All Polylines`,
`Unhide All Polylines`, `Hide Selected Polylines`,
`Unhide Selected Polylines`, and `Reverse Visibility of All Polylines`
(flips every polyline's visibility at once, rather than forcing it to
one state).

### Camera and view navigation

Additional aliases and variants beyond the [camera control](core-commands.md#camera-control)
and [views](core-commands.md#views) commands above - each switches to a mouse-drag tool
for that action:

-   `Pan`, `PanX`, `PanY`
-   `Orbit`, `OrbitXY`, `OrbitZ`, `TerrainOrbit`
-   `TruckX`, `TruckY`, `TruckZ`
-   `CameraRoll`, `CameraRollXY`, `CameraRollZ`
-   `TargetRoll`, `TargetRollXY`, `TargetRollZ`
-   `DistZ`, `DistMouseXY`, `CameraDistance`
-   `Zoom`, `Default Zoom`
-   `Perspective`, `Orthographic`
-   `Look at Origin`, `Look at Cursor`, `Look at Selection`
-   `3DModelSize`, `AllModelSize`, `SkydomeSize`: frame the camera to fit
    the model, the whole scene, or the sky dome
-   `Camera >> Viewport`, `Viewport >> Camera`: copy a saved camera's
    view into the active viewport, or save the active viewport as a
    camera
-   `Camera View`: applies the last-selected camera's saved view to the
    active viewport
-   `Display All Viewports`
-   `Next Camera`, `Previous Camera`: cycle `WIN3D`'s current camera
-   `Zoom In`, `Zoom Out`: adjust the viewport's zoom/dolly directly
    (distinct from `Narrow Field of View`/`Widen Field of View` below,
    which adjust the field of view angle instead)
-   `Narrow Field of View`, `Widen Field of View`
-   `Turn View Left`, `Turn View Right`, `Turn View Up`,
    `Turn View Down`: rotate the viewport's own orientation
-   `Pan Left`, `Pan Right`, `Pan Forward`, `Pan Backward`
-   `Dolly Toward Selection`, `Dolly Away From Selection`: move the
    viewport a fixed step toward/away from the current selection
-   `Nudge Closer to Selection`, `Nudge Away from Selection`: a finer,
    mouse-wheel-style version of the dolly pair above
-   `Dolly to Fit Selection`: move the viewport toward or away from the
    current selection by exactly the amount needed to frame it snugly,
    without changing the field of view - the one-shot, exact-fit
    counterpart of the `Dolly Toward/Away Selection` pair above. Run
    `Look at Selection` first to aim at the same selection this frames.
    Does nothing if nothing is selected.
-   `Zoom to Fit Selection`: adjust the field of view (or, in
    orthographic view, the zoom level) to frame the current selection
    snugly, without moving the viewport - the one-shot, exact-fit
    counterpart of `Narrow/Widen Field of View` above. Does nothing if
    nothing is selected.
-   `Orbit Up Around Selection`, `Orbit Down Around Selection`,
    `Orbit Left Around Selection`, `Orbit Right Around Selection`

### Drag-based view navigation

`+`-prefixed, the same convention [mouse-wheel commands](#mouse-wheel-commands)
below use and for the same reason: these mirror the viewport-navigation
actions further above, but take a `dx`/`dy` delta instead of firing once
per keystroke - mouseDragged.pde calls one of these on every mouse-move
event during a drag, so each fires many times in quick succession rather
than once. `dx`/`dy` are typically small (a fraction of a pixel's worth
of screen movement), not whole units. Single-value ones (`dx` only or
`dy` only) take that value bare rather than as a named `dx=?`/`dy=?`
pair, the same simplification the single-value mouse-wheel commands
below use.

```ruby
+PanView dx=? dy=?
+PanViewX ?
+PanViewY ?
+TurnTarget dx=? dy=?
+TurnTargetZ ?
+TurnTargetX ?
+OrbitSelectionXY ?
+OrbitSelectionZ ?
+OrbitSelection dx=? dy=?
+OrbitLand ?
+TurnView dx=? dy=?
+TurnViewX ?
+TurnViewZ ?
```

### Map navigation

-   `Map Zoom In`, `Map Zoom Out`: step the location map's zoom level

### Move / rotate / scale by axis

Single-axis variants of the [`MOVE`](core-commands.md#selection-and-editing)/`ROTATE`/`SCALE`
commands, each switching to a mouse-drag tool for that one axis:

-   `Move`, `MoveX`, `MoveY`, `MoveZ`
-   `Rotate`, `RotateX`, `RotateY`, `RotateZ`
-   `Vertical Unit Scale`, `ScaleX`, `ScaleY`, `ScaleZ`
-   `Power`, `PowerX`, `PowerY`, `PowerZ`: adjust the superellipsoid
    power exponent (see `Creator Uniform Superellipsoid Power`/`Creator Superellipsoid Power X`/`Creator Superellipsoid Power Y`/`Creator Superellipsoid Power Z` above)
    on the current selection
-   `Skew`, `Twist`, `Bend`: switch to the matching Deform-panel tool,
    with no per-axis variant (each already uses its own 3 modifier
    fields - XY/XZ/YZ for Skew and Bend, X/Y/Z for Twist - together)
-   `Increase Tool Parameter`, `Decrease Tool Parameter`: nudge the
    current selection via whichever of Rotate/Scale/Move/Skew/Twist/
    Bend/Edit the active tool is - for Skew/Twist/Bend specifically,
    this commits the Deform panel's own currently-set fields forward
    (Increase) or backward (Decrease, negated - and for Twist, also
    applied in reverse order, since a composed rotation's own inverse
    needs both)

### Mouse-wheel commands

`+`-prefixed, the mouse-wheel counterpart of the `Drag*` commands above:
mouseWheel.pde calls one of these on every wheel notch, each taking a
single bare value (a typical wheel notch is `1` or `-1`) rather than a
named `dx=?`/`dy=?` pair - e.g. `+Days 1`, not `+Days wheelValue=1`.
`+RotateSelection` and `+ScaleSelection` are the two exceptions, since
each also needs the pivot point (`x0`/`y0`/`z0`) to rotate or scale
around.

-   `+Hours`, `+Days`: shift the analysis window's hour/day range,
    scrolled over the case bar
-   `+Scenario`: shifts whichever sample range (climate-engineering
    year, climate-archive year, ensemble-forecast member, or
    ensemble-observation station) matches the current data source
-   `+MapZoom`: steps the location map's zoom level
-   `+RotateSelection v=? x0=? y0=? z0=?`, `+ScaleSelection v=? x0=? y0=? z0=?`:
    rotate/scale the selection around the given pivot - the wheel
    counterpart of `ROTATE`/`SCALE` above, scrolled while that tool is
    active
-   `+EditSelection`: adjusts a face/model/camera/solid/section/group
    property on the selection, meaning depends on the current tool and
    selection category
-   `+Zoom`: dollies (perspective) or scales (orthographic) the
    viewport
-   `+Elevation`: adjusts the viewport's field-of-view angle
-   `+ScaleObjects`, `+ScaleSkydome`, `+ScaleAllModel`: scale the
    model, the skydome, or both together
-   `+TargetRollXYZ`, `+CameraRollXYZ`: rotate the target or the
    camera around whichever axis (X or Z) is currently selected
-   `+MoveTowardsSelection`, `+MoveTowardsMouse`: dolly the viewport
    toward the current selection or the mouse position
-   `+PositionX`, `+PositionY`: pan the viewport
-   `+RotationX`, `+RotationZ`: rotate the viewport directly (no
    reverseTransform, unlike `+TargetRollXYZ`)
-   `+StudyZoom`: zooms the study graph in (positive value) or out
    (negative value) - scrolled over it with the mouse wheel, or
    triggered a fixed step at a time by `Ctrl+=`/`Ctrl+-`. Result
    is clamped to `[0.1, 20]` and saved with the project. `=` alone (no
    Ctrl) resets both the zoom and the pan back to the graph's own
    default view

```
+StudyZoom ?
```

-   `+StudyPan dx=? dy=?`: pans the study graph by a screen-pixel delta
    - the mouse-drag counterpart to `+StudyZoom`, called continuously
    while dragging over the graph, or stepped a fixed amount at a time
    by `Ctrl+Shift+Arrows`. Saved with the project

```
+StudyPan dx=? dy=?
```

### Screenshots and recording

-   `Screenshot`, `Click Screenshot`, `Drag Screenshot`
-   `Record Screenshot`, `Record Time Graph`, `Record Map Graph`,
    `Record Solid Graph`, `Stop Recording`
-   `Save JPG 3D Graph`, `Save JPG 3D Graph (Full-Period)`, `Save JPG Time Graph`,
    `Save JPG Map Graph`
-   `Save PNG 3D Graph`, `Save PNG 3D Graph (Full-Period)`, `Save PNG Time Graph`,
    `Save PNG Map Graph` - same exports as their JPG counterparts, saved as
    lossless PNG instead
-   `Save TIFF 3D Graph`, `Save TIFF 3D Graph (Full-Period)`, `Save TIFF Time Graph`,
    `Save TIFF Map Graph` - same exports again, saved as TIFF instead
-   `Save BMP 3D Graph`, `Save BMP 3D Graph (Full-Period)`, `Save BMP Time Graph`,
    `Save BMP Map Graph` - same exports again, saved as BMP instead
-   `Save PDF Time Graph`, `Save PDF Map Graph`

### Weather and climate data

-   `Download Climate Typical Year`, `Download Climate Engineering`, `Download NAEFS Forecast`,
    `Download Ensemble Observation`, `Download Climate Archive`, `Download Terrain Mesh`,
    `Download Terrain Texture`
-   `Update Climate Typical Year`, `Update Climate Engineering`, `Update NAEFS Forecast`, `Update Ensemble Observation`,
    `Update Climate Archive`, `Update Station`
-   `SetClimateEngineeringFilename <name>`: picks a specific real CWEEDS
    station file by its own exact filename (no `.WY3`), e.g.
    `SetClimateEngineeringFilename CAN_ON_TORONTO-INTL-A_6158731_CWEEDS2011_1998-2017`.
    Otherwise this is only ever set by clicking a station marker on the
    map - there's no mouse to click from a script. Run before `Update
    Climate Engineering`/`Use Climate Engineering` above, which is what
    actually reads the file
-   `SetClimateTypicalYearFilename <name>`: same gap, same fix, for the
    TMY/CWEC station file instead (no `.epw`), e.g.
    `SetClimateTypicalYearFilename CAN_ON_Toronto.716240_CWEC`. Run
    before `Update Climate Typical Year`/`Use Climate Typical Year`
    above
-   `Load Terrain Mesh`, `Load Terrain Texture`, `Load Troposphere`
-   `Use Climate Typical Year`, `Use Climate Engineering`,
    `Use Climate Archive`, `Use Ensemble Observation`,
    `Use NAEFS Forecast`: choose which data source feeds the
    current study
-   `Use Collection of Forecasts <filename>`: same idea, for a
    `grib2_solarchvision` export instead of NAEFS - one file holding
    every domain the `xml-export.yml` pipeline that built it covers
    today (HRDPS, HRRR, RDPS, REPS, GDPS, GEPS, GFS, RRFS, IFS - see
    `GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md`'s own "Beyond phase 1"
    section for what's decoded but not yet in that list), merged into
    the current study the same way `Use NAEFS Forecast`
    merges NAEFS's own. Unlike NAEFS, there's no fixed per-station/
    per-date path to derive this one from, so a filename is required
    when run from a script or `RUN=`. Typed bare from the menu (no
    filename), it opens its own file-open dialog instead, the same as
    `Open`/`Import *` above do, defaulting to the project's
    `data/GRIB2` folder
-   `Advance Troposphere Time`, `Rewind Troposphere Time`: step the
    troposphere map's displayed hour forward/backward


### Input and post-processed data layers

-   `Ceiling Height`, `Total Cloud Cover`
-   `Surface Wind Direction`, `Surface Wind Speed`
-   `Mean Sea Level Pressure`, `Surface Air Temperature`, `Surface Relative Humidity`
-   `Direct Normal Radiation`, `Diffuse Horizontal Radiation`, `Global Horizontal Radiation`
-   `Direct Normal Effect`, `Diffuse Normal Effect`
-   `Surface Accumulated Precipitation`, `Wind power`,
-   `Radiation on solar tracker`, `Radiation on surface with inclination`
-   `Radiation on South surface`, `Radiation on East surface`, `Radiation on North surface`, `Radiation on West surface`
-   `Radiation on S.E. surface`, `Radiation on N.E. surface`, `Radiation on N.W. surface`, `Radiation on S.W. surface`

### Impact analysis

-   `Process Active Impact on Selected Sections`, `Process Passive Impact on Selected Sections`,
    `Process Solid Impact on Selected Sections`
-   `Wind Pattern (Active)`, `Wind Pattern (Passive)`
-   `Skin Potential (Active)`, `Skin Potential (Passive)`
-   `Pose Potential (Active)`, `Pose Potential (Passive)`
-   `Hourly Sun (Active)`, `Hourly Sun (Passive)`
-   `Sun Path (Active)`, `Sun Path (Passive)`
-   `Active Shade`, `Passive Shade`
-   `Run 3D Wind Model`
-   `Prebake Selected Sections`
-   `Toggle Impact Type`: switches between the impact-type variations
    shown on the active shading mode
-   `Next Impact Day`, `Previous Impact Day`
-   `Recalculate Solar Impact`: flags the Global/Vertex solar arrays for
    a rebuild

### Analysis graph navigation

Navigating and adjusting the analysis-chart display, rather than
triggering a computation:

-   `Next Layer`, `Previous Layer`
-   `Next Graph Index`, `Previous Graph Index`
-   `Next Plot Layout`, `Previous Plot Layout`
-   `Schedule Plot Layout`: jumps straight to the schedule/calendar
    layout (plotLayoutIndex -3) from wherever the analysis graph
    currently is, rather than stepping there one layout at a time
-   `Next Sky Scenario`, `Previous Sky Scenario`
-   `Toggle Impact Summary`
-   `Zoom In Study`, `Zoom Out Study`: `Ctrl+=`/`Ctrl+-` - same
    `+StudyZoom` action the mouse wheel drives (see
    [mouse-wheel commands](#mouse-wheel-commands) above), one fixed
    step at a time
-   `Reset Study View`: `=` (no Ctrl), or a right click anywhere inside
    the study graph (mouseClicked.pde) - resets `userZoom` to `1` and
    `userPanX`/`userPanY` to `0`, the graph's own default view
-   `Pan Study Up`, `Pan Study Down`, `Pan Study Left`, `Pan Study Right`:
    `Ctrl+Shift+Arrows` - same `+StudyPan` action a mouse drag over the
    study graph drives (see
    [drag-based view navigation](#drag-based-view-navigation) above),
    one fixed step at a time
-   `Increase Vertical Scale`, `Decrease Vertical Scale`
-   `Widen Join Window`, `Narrow Join Window`
-   `Extend Date Range`, `Shrink Date Range`
-   `Toggle Raw Lines`, `Toggle Statistical Ranges`,
    `Toggle Study Normal Lines`, `Toggle Probabilities`
-   `Increase Probability Height Step`, `Decrease Probability Height Step`
-   `Increase Sum Interval`, `Decrease Sum Interval`

### Shading

-   `Shade Surface Wire`, `Shade Surface Base`, `Shade Surface White`,
    `Shade Surface Materials`
-   `Shade Global Solar`, `Shade Vertex Solar`, `Shade Vertex Solid`,
    `Shade Vertex Elevation`, `Shade Face Area`, `Shade Face Phase Ratio`,
    `Shade Face Phase Ratio Overlay`: same per-face Phase Ratio coloring
    as `Shade Face Phase Ratio`, but painted onto each face's original,
    un-shrunk polygon instead of its true as-built (phase-ratio-scaled,
    shrunk toward the face's own center) one - so the color alone, not
    also the shrunk size, carries the Phase Ratio information;
    interactive-viewport-only, has no effect on exported geometry
-   `Shade Viewport`, `Unshade Viewport`
-   `Shade Next Hour`, `Shade Previous Hour`, `Shade Next Day`,
    `Shade Previous Day`

(these are equivalent to the matching `SHADE.*`/`UNSHADE.*` commands
under [Shading and rendering](core-commands.md#shading-and-rendering) above)

### Geometry editing

-   `Offset(above) Vertices`, `Offset(below) Vertices`,
    `Offset(expand) Vertices`, `Offset(shrink) Vertices`
-   `Insert Corner Openings`, `Insert Edge Openings`,
    `Insert Parallel Openings`, `Insert Rotated Openings`
-   `Passive Solar Inset`: `Passive Solar Touch`'s own sister function,
    and the same small architectural lever against global warming
    applied to whole FACES rather than vertices - a selected face whose
    own vertices read as harmful ON AVERAGE (any single vertex with no
    solar signal at all disqualifies the whole face, same as a
    beneficial/neutral average does - left untouched either way) is
    shrunk inward in its own plane by `Modifier Passive Solar Inset
    Depth` meters, then the resulting smaller inner face is additionally
    receded `Modifier Passive Solar Inset Step` meters into the solid,
    opposite the face's own normal - away from the sun, lowering its
    solar heat gain. The ring connecting the untouched original boundary
    to the now-receded inner face becomes a set of slanted "reveal"
    walls, the same shape as a real recessed window or coffer. Unlike
    `Passive Solar Touch`, there's no edge/corner freeze check here - a
    face has exactly one unambiguous normal, not several it might
    straddle
-   `Extrude Face Edges`
-   `Weld Objects Selected Vertices`, `Weld Scene Selected Vertices`,
    `Separate Selected Vertices`
-   `Reposition Selected Vertices`, `Flatten Selected Terrain Vertices`
-   `Relax Selected Vertices`: pulls each selected vertex toward its
    neighbors' average position, by `Modifier Relax Amount`
-   `Skew Selected Vertices`, `Twist Selected Vertices`,
    `Bend Selected Vertices`: shear, rotate, or circular-arc-bend the
    selection around its own bounding-box center/extents, by the
    matching `Modifier Skew */Modifier Twist */Modifier Bend *`
    values above - while any of these three have a nonzero value set,
    the selection's bounding-box gizmo (see `Group Display Box`/
    `Pivot Display Reference` above) previews the combined effect by
    deforming its own 12-segment box edges AND its 3 pivot-axis lines
    (each stretched to the selection's own extent along its own axis)
    through the same Skew-then-Twist-then-Bend math, without touching
    the real vertices until the command actually runs
-   `Skew`, `Twist`, `Bend` (see [Move / rotate / scale by axis](#move--rotate--scale-by-axis)
    above): switches to a tool mode where `Increase Tool Parameter`/
    `Decrease Tool Parameter` (Shift+Up/Shift+Down) then commit the
    Deform panel's own currently-set `Modifier Skew */Modifier Twist
    */Modifier Bend *` fields forward or backward, instead of using
    one of the three commands directly above
-   `Passive Solar Touch Selected Vertices`: a passive-solar-driven touch,
    and a small architectural lever against a building's own
    contribution to global warming - a vertex whose own net solar
    response is harmful steps IN by one bounded step (`Modifier
    Passive Solar Touch Step` meters), opposite the averaged outward
    normal of the faces meeting there, receding it away from the sun
    and lowering the solar heat gain (and so the cooling load) behind
    it. A beneficial or neutral vertex is left untouched for now -
    there's no "step out" yet, though it may come back later as a
    separate option. A vertex is treated as an edge or corner, and left
    untouched either way, when the faces meeting there aren't coplanar
    enough - their own normals differ by more than `Modifier Passive
    Solar Touch Angle` degrees - rather than when its neighbors simply
    point in different directions, which is normal for any ordinary
    interior vertex of a flat, subdivided face. This is one step
    forward per run, not a solve for an "optimal" shape - run it again
    for another step, as many times as fits the design
-   `Relax Selected Group`, `Skew Selected Group`, `Twist Selected Group`,
    `Bend Selected Group`, `Passive Solar Touch Selected Group`: the same
    five modifiers as above, but for a selection still at the GROUP
    level - each runs `Groups >> Vertices` first (see
    [Groups](#groups) below) to expand the group's own faces and
    polylines into their vertices, then applies the matching modifier
    to that vertex selection, so a group never needs to be converted to
    vertices by hand first. The selection ends up at the VERTEX level
    afterward, same as running `Groups >> Vertices` on its own would
    leave it.
-   `Flip Normal`, `Set-In Normal`, `Set-Out Normal`,
    `Auto-Normal Selected Faces`
-   `Auto Phase Ratio Selected Faces`: sets each selected face's own
    `Phase Ratio` (see the main
    [README.md](../../README.md#properties-editing-an-objects-own-typed-fields))
    from its height alone - the lowest selected face(s) become `1` (built
    first, on a bottom-up construction reading), the highest become `0`
    (not yet started), and everything else scales linearly between the
    two by each face's own average vertex height. If every selected
    face sits at the same height (including a single flat/horizontal
    face on its own), there is no "bottom" to measure from, so they all
    become `1` instead of the undefined 0/0 the linear scale would
    otherwise give.
-   `Force Triangulate Selected Faces`, `Optimize Faces`,
    `Reverse Visibility of All Faces`
-   `Quad Tessellate`, `Triangle Tessellate`,
    `Grid Tessellate`
-   `Corrugate Selected Faces`: re-triangulates every selected quad with a
    checkerboard-alternating diagonal, then bumps every vertex that
    isn't an endpoint of a chosen diagonal out along its own averaged
    normal (half of them inverted, so the surface peaks and dips rather
    than just rising), by `Modifier Corrugate Bump Amount`
-   `Faces >> Vertices`, `Vertices >> Faces`, `Polylines >> Vertices`,
    `Vertices >> Polylines`

### Cloning and placement

-   `Clone Selection (Identical)`, `Clone Selection (Variation)`
-   `Add People on Land`, `Add 1D-Trees on Land`, `Add 2D-Trees on Land`
-   `Drop on LandSurface`, `Drop on ModelSurface (Up)`,
    `Drop on ModelSurface (Down)`
-   `1D-Tree`, `2D-Tree`: shortcuts to the tree-creation tools

### Reference box and pivot

-   `Save Current ReferenceBox`, `Use Selection ReferenceBox`,
    `Use Origin ReferenceBox`, `Reset Saved ReferenceBox`
-   `Pivot`, `Assign Pivot`, `Pick Pivot`
-   `PivotX:Center`, `PivotX:Minimum`, `PivotX:Maximum`
-   `PivotY:Center`, `PivotY:Minimum`, `PivotY:Maximum`
-   `PivotZ:Center`, `PivotZ:Minimum`, `PivotZ:Maximum`
-   `Get FirstVertex`, `Get dX`, `Get dY`, `Get dZ`, `Get dXY`, `Get dXYZ`

### About

-   `SOLARCHVISION-BIM6D`, `Mojtaba Samimi`,
    `www.solarchvision.com`: open the corresponding link
