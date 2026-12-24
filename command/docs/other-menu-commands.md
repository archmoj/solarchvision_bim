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

The `%` top-menu tab (`^%`, alt key `5` - just after `Schedule`, before
`Guide`) holds the "Select All ..." family by schedule status, the
Successor/Predecessor select commands, and `Filter Non-Critical From
Selection` - split out of `Schedule` above once that family grew large
enough to separate. Same rules as every command under `Schedule`:
works identically on the command line/in a script, and shares its
function with the rollout panel, so menu/command-line/rollout can
never drift apart.

Every `Select All <Status> <Category>` command below (Groups, Faces,
Polylines, Model1Ds, Model2Ds, Solids) shares one Group-link cascade: a
Group link reaches every member of that category in its member range,
except a member with its own more specific direct link (which always
wins), and the lower-indexed Group wins where two Groups' ranges
overlap - except the `...Groups` variant itself, which is judged only
by its own direct link, since a Group is never itself a member of
another Group.

-   `Select Immediate Successors`, `Select Immediate Predecessors`:
    replace the ENTIRE current 3D-scene selection, across every
    category at once, with every entity linked to one of the selected
    Activity's immediate neighbors - one hop only: any Activity a Link
    (`AddLink`, under `Schedule`) points directly FROM it (Successors)
    or directly INTO it (Predecessors), whatever that Link's type
    (FS/SS/FF/SF) or lag. Never includes the selected Activity's own
    linked entities, only its neighbors'. No-op if no Activity is
    selected. Like `Filter Non-Critical From Selection` below, never
    changes which category tab the Extra Params panel shows, since the
    result may span several categories at once
-   `Select All Successors`, `Select All Predecessors`: the full
    transitive closure of the Immediate pair above - every Activity
    reachable by following any number of outgoing/incoming Links,
    however deep, safe on a cyclic network (stops revisiting an
    Activity already reached, rather than looping or erroring the way
    `Compute Critical Path` does)
-   `Filter Non-Critical From Selection`: narrows whatever's currently
    selected (any mix of categories at once) down to just the entities
    the most recent `Compute Critical Path` run found critical,
    dropping everything else - including anything with no Activity
    link. Named for what it removes, not what it keeps. Only removes,
    never adds; never changes which category tab Extra Params shows. A
    no-op on an empty selection
-   `Select All Critical <Category>`: selects every entity linked to an
    Activity the most recent `Compute Critical Path` run found critical
    (Total Float <= 0) - reads only that cached result, so selects
    nothing if the computation hasn't run this session, or found a
    cycle (reported there, not here); doesn't re-check the cached
    result's Activity indices, so an Activity created/purged since then
    just reads as not critical. Unlike Delayed/Completed/Not
    Started/In Progress below, takes no As-Of Date and excludes nothing
    for On Hold/Delayed - Critical is purely structural, so an entity
    can be selected by this AND one of the other four at once
-   `Select All Delayed <Category>`: selects every entity linked to an
    Activity overdue as of the As-Of Date - not finished (no Actual
    Finish), yet the As-Of Date has reached its Planned Finish (or, for
    a milestone, its effective Start). Exactly what `Select All
    Completed...` would otherwise have silently counted as finished.
    Once Actual Finish is set, however late, it's never delayed again.
    Excludes anything On Hold (same rule as Completed/Not
    Started/In Progress below)
-   `Select All Completed <Category>` / `Select All Not Started
    <Category>`: two legs of a three-way split of the As-Of Date
    against each linked Activity's effective Start/Finish (the third
    leg is In Progress, below) - every Activity lands in exactly one of
    the three once its dates are solid enough to compare, none of the
    three otherwise.
    -   Completed: Actual Finish is set, or Planned Finish has passed
        (a milestone counts as finished once its effective Start has
        passed) - but excludes anything Delayed (above), since without
        that exclusion an Activity with no Actual Finish would read
        "completed" the moment the As-Of Date reaches Planned Finish
    -   Not Started: effective Start (Actual if set, else Planned)
        hasn't been reached yet
    Both exclude anything On Hold as of the As-Of Date (same as In
    Progress below) - a paused Activity never counts as completed, not
    started, or in progress regardless of its own dates
-   `Select All In Progress <Category>`: the third leg - started
    (Planned/Actual Start passed) but not finished (neither Actual nor
    Planned Finish reached). No Start or no Planned Finish at all means
    never "in progress". Excludes anything On Hold, same as
    Completed/Not Started above
-   `Select All On Hold <Category>`: selects every entity linked to an
    Activity on hold as of the As-Of Date - either actively on hold now
    (`Put Activity On Hold`, under `Schedule`, with no `Resume Activity`
    since), or that was on hold at an earlier As-Of Date scrubbed back
    to (the closed interval between hold and resume)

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
-   `SetStationCity <name>`: same gap again, one level more general -
    STATION's own city name isn't re-derived by any dataset's load/
    reload path, including a scripted `SetLatLon` move to a real new
    location, so a script that relocates and then exports (sonification
    filenames embed the city, `Export Sonification > Well-Tempered
    Variations`) needs this to avoid labelling the new location's files
    with the old one's name, e.g. `SetStationCity Montreal`. Run any
    time after `SetLatLon`, before whatever reads `STATION`'s city next
-   `SetProjectName [name]`: sets `ProjectName` directly, which
    otherwise defaults to `Revision_<RunStamp>` - a different,
    meaningless timestamp every run - until a project file is opened or
    saved under a real name. Every sonification export filename (and
    several other export formats besides) embeds `ProjectName` verbatim
    as its own leading segment, so a script-driven batch of exports
    wants one shared, reproducible name instead of a fresh timestamp
    each time. With no argument, blanks it (`SetProjectName`) - the
    filename still keeps `ProjectName`'s own trailing underscore
    separator, so a blank name shows up as one leading underscore
    rather than disappearing outright. With an argument
    (`SetProjectName Toronto_NAEFS`), sets it to that instead - one
    token, same convention every other scripted setter above uses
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

-   `Ceiling Height`, `Total Cloud Cover`, `Surface Visibility`
-   `Surface Wind Direction`, `Surface Wind Speed`
-   `Mean Sea Level Pressure`, `Surface Air Temperature`, `Surface Relative Humidity`
-   `Direct Normal Radiation`, `Diffuse Horizontal Radiation`, `Global Horizontal Radiation`
-   `Direct Normal Effect`, `Diffuse Normal Effect`
-   `Surface Accumulated Precipitation`, `Surface Accumulated Rain`, `Surface Accumulated Snow`
-   `Surface Accumulated Freezing Rain`, `Surface Accumulated Ice Pellets`
-   `Wind power`, `Radiation on solar tracker`, `Radiation on surface with inclination`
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
-   `Next Graph Index`, `Previous Graph Index`: bound to Ctrl+Right/Left
    - except on Layout 9 (the sonification piano roll), where those same
      two keys instead call `Next Sonification Visualization Mode`/
      `Previous Sonification Visualization Mode` (see "Music from
      weather" sonification above) - neither has a menu row of its own
      (re-selecting Layout 9 from the menu calls the forward one itself
      instead), but both stay reachable from the command line/scripts
      and from these keys, since `impactGraphIndex` has no visible
      effect on that layout anyway
-   `Next Sonification Melody Shape`, `Previous Sonification Melody
    Shape`: toggles the piano roll/export between the two shapes the
    8-step Absolute/Normalized/Overlaid melody can sweep in - the
    original up-from-Min-to-Max-and-mirrored-back-down shape, or an
    alternate that instead climbs back up to Max a second time
    (`{Min, MidLow, Middle, MidHigh, Max, Middle, MidHigh, Max}` instead
    of `{Min, MidLow, Middle, MidHigh, Max, MidHigh, Middle, MidLow}`).
    Has no effect on Overlapped (its own, different, shorter sweep) or
    any Chord-like mode (not swept at all). Unlike the mode pair just
    above, there's no spare Ctrl+Arrow slot left to give this one on
    Layout 9, so `Next...` (only) gets a menu row of its own instead -
    with just the two shapes, `Previous...` would only ever reach the
    same place one click of `Next...` already does
-   `Reset Sonification Melody Shape`: unconditionally sets the shape
    back to Mirror rather than toggling it - internal to `Export
    Sonification > Well-Tempered Variations`' own queued sequence below,
    not meant to be run on its own
-   `Next Plot Layout`, `Previous Plot Layout`
-   `Schedule & Climate/Weather Plots`: jumps straight to the
    schedule/calendar layout (plotLayoutIndex -3) from wherever the
    analysis graph currently is, rather than stepping there one layout
    at a time
-   `Full-Space Schedule Plot`: jumps straight to the schedule-ONLY
    layout (plotLayoutIndex -4) - the Gantt/WBS board alone, given this
    pane's whole space rather than sharing it with the global-impact
    and hourly panels plotLayoutIndex -3 also draws, so a long
    WBS/Activity list isn't compressed down to a much smaller budget
-   `Direct Solar Energy Along Sun-Path Cycles`, `Direct Solar Effects
    Along Sun-Path Cycles`: the annual active/passive solar cycle
    diagram, YC-book-style (plotLayoutIndex -2/-1)
-   `Default Hourly and Daily Climate/Weather Plots`: one impact
    diagram plus an hourly plot of whichever layer is currently
    selected (plotLayoutIndex 0)
-   `Solar Energy-Based Hourly and Daily Climate/Weather Plots`,
    `Solar Effects-Based Hourly and Daily Climate/Weather Plots`: direct
    radiation and cloud cover, or direct effect and dry-bulb
    temperature (plotLayoutIndex 1/2)
-   `Wind-Based Hourly and Daily Climate/Weather Plots`: wind impact
    plus hourly dry-bulb temperature and wind speed (plotLayoutIndex 3)
-   `Probabilistic Hourly and Daily Temperature Plots`: dry-bulb
    temperature, one statistical-ranges/normal-lines view and one
    raw-data/probabilities view (plotLayoutIndex 4)
-   `Scenario-Based Hourly Climate/Weather Temperature Patterns`,
    `Scenario-Based Hourly Climate/Weather Wind Speed Patterns`: the
    same layer (temperature or wind speed) across all four sky
    scenarios (plotLayoutIndex 5/6)
-   `Various Hourly Climate/Weather Element Patterns`: pressure, wind
    speed, relative humidity, and dry-bulb temperature (plotLayoutIndex 7)
-   `Hourly and Daily Direct and Diffuse Solar Patterns`: global
    passive impact and sun-path diagrams, plus hourly direct and
    diffuse horizontal radiation (plotLayoutIndex 8)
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

### Default 3D-model scene presets

The Setup menu's 11 built-in default 3D-model presets (`Create3D.add_DefaultModel()`),
each of which clears the scene and replaces it with a specific
test/demo geometry:

-   `Single Sphere Test Model`: a ground mesh plus a single sphere/dome
-   `Simple Hip-Roof Box House`: a central cube with four angled boxes
    around it forming a hip-style roof
-   `Tiered Box Building`: a central cube flanked by two symmetric
    stacks of shrinking boxes, forming a stepped, tiered massing
-   `House with Slopes on East and West Sides`: the default `House3`
    model (`dx=dy=dz=12, h=6`) - geometrically identical to
    `House with Slopes on North and South Sides` but rotated 90
    degrees, so its two sloped roof faces run along the east and west
    sides instead
-   `House with Slopes on North and South Sides`: the default `House2`
    model (`dx=dy=dz=12, h=6`) - its two sloped roof faces run along
    the north and south sides, with full-height gable-end walls on
    east and west
-   `House with Flanking Domes`: a `House2` building with a
    sphere/dome placed on either side of it
-   `Three Solid Domes of Varying Size`: three solid spheres of
    decreasing radius, scattered across the ground at three different
    spots
-   `Parametric Surface Model`: a single large parametric surface
    shape on a ground mesh
-   `Polygon Hyperboloid Model`: a single hyperboloid-roof polygon
    shape (`PolygonHyper`) on a ground mesh
-   `YC Book Building Complex`: the most elaborate preset - a large,
    multi-wing building massing built from roughly three dozen boxes
    at varying heights, as used in the YC book
-   `One Horizontal Section`: the emptiest preset - a single bare
    horizontal `Section` primitive, with no building or solid on it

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
