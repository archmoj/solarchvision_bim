# Command line

The command line is a text console you can use instead of (or alongside)
the mouse: type a command and press `Enter` to run it.

Use `TAB` to show or hide the command line, or click inside/outside the
command line area (the dark region at the bottom).

Commands are **not** case-sensitive - `SETLAT 45.5`, `setlat 45.5` and
`SetLat 45.5` all do the same thing. A few commands contain a `.` or a
`/` as part of their name (e.g. `SAVE.AS`, `SHADE.WIRE`) - that's a
literal part of the name, not punctuation to skip.

A few commands have both a dotted, single-token spelling (`SAVE.AS`,
`IMPORT.OBJ`, ...) and their own on-screen menu caption with spaces in
it (`Save As`, `Import OBJ`, ...) - typing either form with a path now
reaches the same path-taking behavior; see this doc's own note under
"Core commands" for the one remaining case where the caption
deliberately stays bare/dialog-only instead (`Attempt Revise Schedule
From Candidate`).

Previously, typing a spaced caption followed by a path did **not**
reliably work - `Save As <path>` was misread as the single-word `Save`
command with `<path>`'s first word ("As") as the filename, and every
`Import X <path>` caption either failed with "Unrecognized command!" or
silently opened that format's file dialog instead, discarding the typed
path. Both are now fixed - every caption form behaves the same as its
dotted counterpart, path included.

You can also run a whole file of commands, one per line, with
`RUN.SCRIPT <file>`; a few example scripts are included in this folder
(`primitives.svs`, ...). For proper
syntax highlighting of these `.svs` files in VS Code, see
[`tools/vscode-svs-language`](../tools/vscode-svs-language).

A line starting with `=` (a bare `=======` divider, as `test/views.svs`
uses between viewports, or an `=Section Name` marker - the text after
the `=` doesn't matter) splits a script into sections, each of which
runs on its own rendered frame rather than all at once. This matters
whenever a section changes something - the camera, the shading mode,
`+MapZoom`, ... - that a following `REC.PNG` in the *same* script needs
to actually be visible on screen before it's captured: without a
divider between them, only the last such section would ever get
rendered and saved, since switching views and taking a screenshot are
each cheap state changes, but only one frame's worth of actual
rendering happens between one command and the next. Works in a script
loaded at startup, from `RUN.SCRIPT` typed on the live command line, and
when pasting a multi-line script directly into the command line.

This page has two parts:

1. **[Core commands](#core-commands)** - file operations, object creation,
   selection, editing, camera and viewport control. Most take their
   arguments as `key=value` pairs on the same line. `=` and `:` are
   fully interchangeable as the key/value separator, for every one of
   these commands with no exceptions: the script-line tokenizer
   normalizes every `=` to `:` before any command ever sees its
   arguments (`tokenizeScriptLine` in `runScriptDispatch.pde`), so
   `Box m=11 dx=8` and `Box m:11 dx:8` parse identically. There is no
   per-command convention to remember here - write whichever one you
   find more readable (this repo's own `command/test/*.svs` files use
   both, sometimes in the same script).
2. **[Spinner and toggle value commands](#spinner-and-toggle-value-commands)** -
   one command per numeric or on/off control in the user interface (dates,
   camera settings, palettes, latitude/longitude, and 245 more). Each
   takes a single value: `command_name value`.

<!-- toc -->
- [Core commands](#core-commands) - 1444 lines
  - [File and session](#file-and-session) - 568 lines
  - [Location](#location) - 32 lines
  - [Selection and editing](#selection-and-editing) - 161 lines
  - [Extra Params](#extra-params) - 45 lines
  - [Object creation](#object-creation) - 414 lines
  - [Mesh creation](#mesh-creation) - 16 lines
  - [Polyline, Arc and Spline creation](#polyline-arc-and-spline-creation) - 68 lines
  - [Section creation](#section-creation) - 36 lines
  - [Hover creation](#hover-creation) - 27 lines
  - [Viewports](#viewports) - 9 lines
  - [Camera control](#camera-control) - 16 lines
  - [Views](#views) - 7 lines
  - [Shading and rendering](#shading-and-rendering) - 26 lines
  - [Undo and redo](#undo-and-redo) - 17 lines
- [Spinner and toggle value commands](#spinner-and-toggle-value-commands) - 420 lines
  - [Date](#date) - 10 lines
  - [Analysis window](#analysis-window) - 10 lines
  - [Sampling and forecast sources](#sampling-and-forecast-sources) - 17 lines
  - [Location](#location-1) - 7 lines
  - [Weather-station display](#weather-station-display) - 15 lines
  - [Camera](#camera) - 8 lines
  - [Selection tools (3D-select)](#selection-tools-3d-select) - 34 lines
  - [New-object defaults (3D-create)](#new-object-defaults-3d-create) - 70 lines
  - [Modify tools (3D-modify)](#modify-tools-3d-modify) - 30 lines
  - [Export defaults (3D-export)](#export-defaults-3d-export) - 13 lines
  - [Land](#land) - 23 lines
  - [Sky, sun, moon and atmosphere](#sky-sun-moon-and-atmosphere) - 30 lines
  - [Shading colour palettes](#shading-colour-palettes) - 41 lines
  - [Solid and solar impact analysis](#solid-and-solar-impact-analysis) - 39 lines
  - [Wind roses and wind flow](#wind-roses-and-wind-flow) - 10 lines
  - [Other Display toggles](#other-display--toggles) - 13 lines
  - [Miscellaneous](#miscellaneous) - 12 lines
  - [Developer/debug](#developerdebug) - 9 lines
- [Other menu commands](#other-menu-commands) - 1627 lines
  - [Open a menu-bar tab](#open-a-menu-bar-tab) - 16 lines
  - [Keyboard map](#keyboard-map) - 12 lines
  - [Switch to a click-to-create tool](#switch-to-a-click-to-create-tool) - 34 lines
  - [Object-property tools (Pick / Change / Assign)](#object-property-tools-pick--change--assign) - 18 lines
  - [Reassign (typed-value property edits)](#reassign-typed-value-property-edits) - 23 lines
  - [Selection](#selection) - 16 lines
  - [Groups](#groups) - 17 lines
  - [Deleting](#deleting) - 8 lines
  - [Schedule](#schedule) - 831 lines
  - [%](#%25) - 200 lines
  - [Show, hide and show/hide](#show-hide-and-showhide) - 29 lines
  - [Camera and view navigation](#camera-and-view-navigation) - 49 lines
  - [Drag-based view navigation](#drag-based-view-navigation) - 29 lines
  - [Map navigation](#map-navigation) - 4 lines
  - [Move / rotate / scale by axis](#move--rotate--scale-by-axis) - 22 lines
  - [Mouse-wheel commands](#mouse-wheel-commands) - 55 lines
  - [Screenshots and recording](#screenshots-and-recording) - 16 lines
  - [Weather and climate data](#weather-and-climate-data) - 41 lines
  - [Input and post-processed data layers](#input-and-post-processed-data-layers) - 12 lines
  - [Impact analysis](#impact-analysis) - 18 lines
  - [Analysis graph navigation](#analysis-graph-navigation) - 33 lines
  - [Shading](#shading) - 19 lines
  - [Geometry editing](#geometry-editing) - 97 lines
  - [Cloning and placement](#cloning-and-placement) - 8 lines
  - [Reference box and pivot](#reference-box-and-pivot) - 10 lines
  - [About](#about) - 4 lines
<!-- tocstop -->

------------------------------------------------------------------------

## Core commands

### File and session

-   `CLS`: Clears the command line screen
-   `NEW`: New project
-   `OPEN`: Opens a saved project
-   `SAVE.AS`: Saves the project with a new name
-   `SAVE`: Saves the project
-   `HOLD`: Holds the scene
-   `FETCH`: Fetches the scene
-   `IMPORT.OBJ`: Imports a `.obj` file
-   `IMPORT.GBXML`: Imports a gbXML (`.xml`) file
-   `IMPORT.IFC`: Imports an `.ifc` file
-   `IMPORT.DAE`: Imports a `.dae` file
-   `IMPORT.DXF`: Imports a `.dxf` file
-   `IMPORT.GLB`: Imports a `.glb` file
-   `IMPORT.PLY`: Imports a `.ply` file
-   `IMPORT.LAS`: Imports a `.las` point-cloud file; the resulting
    points are meshed into a surface by default (no script-level
    toggle yet for this - use the menu's own "Import LAS" options
    dialog to turn it off, or to pick a different meshing algorithm,
    for a given import). Takes an optional 3rd argument,
    `IMPORT.LAS path maxPointIndex`, to read only point indices
    `[0, maxPointIndex)` instead of the whole file - meant for quickly
    testing against a large file, same half-open range the options
    dialog's own "Point range" fields set interactively (which also
    let a minimum index be set, not just a maximum - not available as
    a script argument yet)
-   `IMPORT.STL`: Imports a `.stl` file
-   `IMPORT.GEOJSON`: Imports a `.geojson` file. Every coordinate is
    projected into the project's own local meters around its own site
    location (`locationLatitude`/`locationLongitude` - the same lat/lon
    the weather station and sun position already use), via `Functions.
    convert_lonlat2XY()`. Point/MultiPoint import as bare vertices;
    LineString/MultiLineString import as Polylines (closed automatically
    when the file's own coordinates already loop back to their start);
    Polygon/MultiPolygon import as one flat n-gon Face per polygon (any
    holes bridged into a single boundary loop, never triangulated) -
    or, when the **Import GeoJSON** options dialog's own height-property
    field names a numeric `properties` key a given polygon's Feature
    actually carries a positive value for, an extruded solid instead. The
    options dialog's own second field names a `properties` key to
    group/cycle material by, the GeoJSON-native equivalent of DXF's own
    per-entity layer; leaving either field blank skips that option (the
    default: every polygon flat, the whole file one single group). This
    one group - or, with the group-property field filled in, every group
    the import starts - is tagged the same way `BEGINNEWGROUP geo:1`
    tags a manually-started group (see that command's own bullet below):
    with a `geoOrigin` stamp recording the site reference's own
    longitude/latitude at import time, so a later `REANCHORGROUP` can
    shift the imported geometry correctly if the site reference moves.
    This tagging only happens when the import's own coordinates are
    actually longitude/latitude in the first place - always true for
    GeoJSON/TopoJSON/KML, and conditionally true for CityGML/Shapefile,
    per their own coordinate-system options described below
-   `IMPORT.TOPOJSON`: Imports a `.topojson` file, built directly on top
    of `IMPORT.GEOJSON`'s own geometry handling (same projection, same
    Point/MultiPoint/LineString/MultiLineString/Polygon/MultiPolygon/
    GeometryCollection treatment, same **Import GeoJSON**/**Import
    TopoJSON** options dialog - shared between the two formats, same two
    fields/same defaults). The only difference is where the coordinates
    come from: a TopoJSON file's own "arcs" are shared, and optionally
    quantized/delta-encoded, line segments that every LineString/Polygon
    references by index (a negative index meaning that arc, reversed);
    these are decoded and stitched back into the same plain point lists
    GeoJSON carries directly before anything else happens, so the two
    formats behave identically beyond that one decoding step. An
    out-of-range arc index is skipped (noted in the same end-of-import
    skipped-item count `IMPORT.GEOJSON` already prints), not an error
-   `IMPORT.KML`: Imports a `.kml` file (plain, already-unzipped KML only -
    no KMZ support), also built directly on top of `IMPORT.GEOJSON`'s own
    geometry handling and sharing the same **Import GeoJSON**/**Import
    TopoJSON**/**Import KML** options dialog. Every `<Placemark>` anywhere
    in the document (any nesting of `<Document>`/`<Folder>`) is found and
    imported: `<Point>` as a bare vertex, `<LineString>`/a bare
    `<LinearRing>` as a Polyline (closed automatically when its own
    coordinates already loop back to their start), `<Polygon>` as one flat
    n-gon Face (`<outerBoundaryIs>` the boundary, every `<innerBoundaryIs>`
    a hole, bridged the same way `IMPORT.GEOJSON`'s own holes are - or
    extruded, under the same height-property option, reading a numeric
    value from the Placemark's own `<ExtendedData>`/`<SchemaData>` instead
    of a GeoJSON Feature's "properties"), and `<MultiGeometry>` recursively.
    A Placemark with no recognized geometry (a `<Model>`, `<NetworkLink>`,
    a `<Style>`-only entry, ...) is skipped, not an error
-   `IMPORT.CITYGML`: Imports a CityGML `.gml` file, also built directly
    on top of `IMPORT.GEOJSON`'s own geometry handling, but with its own
    **Import CityGML** options dialog (same two height/group-property
    fields, plus one extra checkbox - see below). Every `<bldg:Building>`
    (or `<bldg:BuildingPart>`, for the unusual case of one with no
    enclosing Building) anywhere in the document is found and imported:
    every `<gml:Polygon>` nested anywhere inside it - however deeply, and
    regardless of which `Solid`/`CompositeSurface`/`MultiSurface`/
    `boundedBy`/`_BoundarySurface` wrapping is used - is imported as one
    flat n-gon Face (holes bridged the same way `IMPORT.GEOJSON`'s own
    holes are). A Building with any real LOD1-4 solid or semantic-surface
    geometry (`lod1Solid`...`lod4Solid`, `lod1MultiSurface`...
    `lod4MultiSurface`, or `boundedBy`) imports every one of its own
    Polygons directly, never extruded (that geometry is already real 3D);
    only when a Building has NO such geometry, just a flat LOD0 footprint
    (`lod0FootPrint`/`lod0RoofEdge`/a bare `lod0MultiSurface`), does the
    same height-property extrusion option apply - and CityGML's own
    `<bldg:measuredHeight>` is read into a ready-made `measuredHeight`
    property for exactly this case, so typing that into the height-
    property field extrudes every LOD0-only Building automatically. The
    Building's own `gml:id` is likewise read into a `gmlId` property,
    typeable into the group-property field for one group per building.
    Unlike `IMPORT.GEOJSON`/`IMPORT.TOPOJSON`/`IMPORT.KML` (always
    longitude/latitude per their own specs), CityGML coordinates default
    to already-local-planar meters (offset/scaled directly, the same as
    `IMPORT.DXF`/`IMPORT.OBJ`'s own planar coordinates) rather than being
    projected - the **Import CityGML** options dialog's own extra
    checkbox opts into the longitude/latitude projection instead, for the
    less common geographic-CRS case. Every element/attribute is matched
    by its own local name (the part after any `:`), not a hard-coded
    prefix, since real-world CityGML files are free to declare their own
    namespace prefixes
-   `IMPORT.SHAPEFILE`: Imports an ESRI Shapefile `.shp` file, also built
    directly on top of `IMPORT.GEOJSON`'s own geometry handling, with its
    own **Import Shapefile** options dialog (same two height/group-property
    fields, plus one extra checkbox - see below, except for ".dbf field
    name" in place of "properties"). Point, MultiPoint, PolyLine, and
    Polygon shapes are supported, including their Z variants (M values,
    when present in a shape record, are never read); MultiPatch shapes are
    not supported and are skipped, as are Null shapes. Polygon rings are
    grouped into faces using the shapefile format's own winding-direction
    convention - a clockwise ring (negative signed area) starts a new outer
    Face, and an immediately following counterclockwise ring (positive
    signed area) is bridged into that Face as a hole, the same way
    `IMPORT.GEOJSON`'s own holes are; a positive-area ring with no
    preceding outer ring is defensively treated as its own outer Face
    rather than dropped or erroring. A sibling `.dbf` file (same base name
    as the selected `.shp` file) is read automatically when present: each
    `.dbf` row supplies that record's attributes, in strict 1:1 order with
    the `.shp` file's own records, for the same height-property extrusion
    and group-property options as a GeoJSON Feature's properties; a row
    marked deleted in the `.dbf` still leaves its own shape imported, just
    with no attributes. No `.shx` index file is read (one sequential pass
    through the `.shp` file's own record-length chain is enough), and
    zipped `.shz` shapefiles are not supported. Unlike `IMPORT.GEOJSON`/
    `IMPORT.TOPOJSON`/`IMPORT.KML` (always longitude/latitude) or
    `IMPORT.CITYGML` (always already-local-planar by default), Shapefile
    coordinates are auto-detected from a sibling `.prj` file when one is
    found next to the selected `.shp` file - a geographic (`GEOGCS`) `.prj`
    switches the import to the same longitude/latitude projection used by
    `IMPORT.GEOJSON`, while a projected (`PROJCS`) `.prj` or no `.prj` at
    all keeps already-local-planar meters; either way, the **Import
    Shapefile** options dialog's own extra checkbox shows the detected
    setting and can be overridden before importing
-   `IMPORT.SVG`: Imports an SVG `.svg` file. Unlike every GIS import
    above, this is NOT built on `IMPORT.GEOJSON`'s own geometry handling -
    SVG is a 2D vector-drawing format with no coordinate reference system
    of its own, so there is no longitude/latitude projection and no
    height/extrusion option at all; every shape imports flat, at Z = 0
    before any cz/sz offset/scale. The file's own raw XML is walked
    directly (the same `loadXML()`-based, no-external-library approach
    `IMPORT.KML`/`IMPORT.CITYGML` already use for their own XML) rather
    than using Processing's own built-in `loadShape()`/SVG loader, because
    that built-in loader keeps a shape's own accumulated `<g transform>`
    matrix in a field with no public getter - unreadable from outside
    Processing's own core package, which would silently produce wrong,
    untransformed geometry for the many real-world SVGs that wrap content
    in a transform-bearing `<g>`. `<path>` `d` data is parsed by a small
    hand-written tokenizer supporting the `M`/`L`/`H`/`V`/`C`/`S`/`Q`/`T`/
    `Z` commands (cubic/quadratic Bezier curves tessellated at a fixed
    sample count per segment, with the `S`/`T` smooth-curve commands'
    own control-point reflection correctly applied); the elliptical arc
    `A`/`a` command is not supported - encountering one stops that one
    subpath where it is, keeping whatever was already read rather than
    erroring. `<rect>`, `<circle>`, `<ellipse>`, `<line>`, `<polyline>`,
    and `<polygon>` are each converted into the same shape a `<path>`
    would produce (a `<rect>`'s own rounded corners, when present, are
    not read - treated as a plain rectangle). Every `<g>`/`<svg>`/`<a>`
    element is recursed into, composing its own `transform` attribute
    (`translate`/`scale`/`rotate`/`skewX`/`skewY`/`matrix`, hand-parsed
    and combined into a single 2D affine matrix) onto its descendants',
    exactly mirroring nested-group equivalence per the SVG specification;
    `<defs>`, `<symbol>`, `<clipPath>`, `<mask>`, and `<pattern>` are
    template-only content and are never walked directly, the same way an
    unreferenced DXF `BLOCK` is never acted on by `IMPORT.DXF`. A shape's
    own `fill` (direct `fill` attribute, or a basic `fill:` entry inside
    its own `style` attribute - no CSS stylesheet/class-selector support -
    inherited down from the nearest ancestor that sets one, defaulting to
    filled per the SVG specification's own default) decides whether it
    imports as a flat n-gon Face or as an open/closed Polyline; `<line>`
    is always imported as a Polyline regardless of its own fill, since the
    specification itself gives `fill` no effect on a line. A filled
    `<path>`'s first subpath is its own outer ring, and every subsequent
    subpath is unconditionally treated as a hole and bridged into it -
    the shape's own fill-rule (nonzero/evenodd) is never evaluated, the
    same "ring order, not a winding-rule evaluation, decides hole-vs-
    outer" convention every other GIS importer already uses for its own
    rings. SVG's own downward-Y coordinate convention is always flipped
    to this app's own north-up XY plane - unlike the shared axis-swap
    checkbox `IMPORT.OBJ`/`IMPORT.STL`/`IMPORT.DXF`/`IMPORT.PLY`/
    `IMPORT.DAE`/`IMPORT.GLB` already offer for a genuinely ambiguous
    up-axis, this flip is unconditional, since SVG's own Y-down
    convention is unambiguous and there is nothing to choose between. The
    **Import SVG** options dialog has exactly one checkbox, off by
    default: group/cycle material by each shape's own `id` attribute
    (inherited from the nearest ancestor `<g>`'s own `id` when a shape
    has none of its own), the SVG-native equivalent of `IMPORT.DXF`'s own
    per-entity layer grouping - off by default, unlike DXF's own
    unconditional layer grouping, since an arbitrary SVG file's own `id`
    attributes are a far less reliable organizational signal than a DXF
    layer
-   `EXPORT.OBJ.TIMESERIES`: Exports the scene in `.obj` format at
    different hours (multiple files)
-   `EXPORT.OBJ.DATESERIES`: Exports the scene in `.obj` format at
    different days (multiple files)
-   `EXPORT.OBJ`: Exports the scene in `.obj` format
-   `EXPORT.LAS`: Exports every point currently in the scene as a
    `.las` point cloud (geometry only - position data, nothing else)
-   `EXPORT.RAD`: Exports the scene in Radiance `.rad` format
-   `EXPORT.SCR`: Exports the scene in AutoCAD `.scr` format
-   `EXPORT.DXF`: Exports the scene in DXF `.dxf` format, the write-side
    counterpart to `IMPORT.DXF` - unlike the GIS-family exporters just
    below, this is not built on `EXPORT.GEOJSON`'s own shared core: DXF
    coordinates are written already-local-planar, exactly as stored,
    with no reverse-projection step at all. Every visible Face with 3 or
    4 corners becomes one 3DFACE entity (a 3-corner Face repeats its own
    3rd point's coordinates as a 4th, the same real-world convention
    `IMPORT.DXF` itself already prefers reading back as a true triangle);
    a Face with more than 4 corners is written as one polyface-mesh
    POLYLINE entity instead, since neither 3DFACE nor a polyface mesh's
    own per-face VERTEX record can hold more than 4 corners either way -
    its own point list is fan-triangulated from the first corner into
    (corners-2) triangular face-definition records, so reimporting such
    a Face back through `IMPORT.DXF` recovers that many separate
    triangular Faces, not the original single polygon (this app keeps
    no "these triangles were really one n-gon" link to reconstruct from,
    the same one-way restraint `EXPORT.GEOJSON`'s own extruded-solid
    note already documents). Every visible Polyline, any point count,
    becomes one plain (non-polyface) 3D POLYLINE entity - closed
    (group 70's own bit 1) only when `getClose()` says so; reimporting
    any of this exporter's own Polylines back through `IMPORT.DXF`
    needs that importer's own `dxfImportCurves` toggle on, the same as
    reading anyone else's plain POLYLINE/LINE/LWPOLYLINE/CIRCLE/ARC
    drafting geometry already does. Because `IMPORT.DXF`'s own grouping
    mechanism reacts only to a change in an entity's own DXF layer name
    (group code 8) - it has no separate per-entity "material"/color
    channel it reads back the way a GeoJSON Feature's "properties" can
    carry "material" and "layer" as two independent fields - this
    exporter folds both of a Face's/Polyline's own material and layer
    numbers into one composite layer name, `LAYER_<layer>_MAT_<material>`,
    so that a change in EITHER one (not just layer alone) still starts a
    new group/material cycle when the file is reimported with cycling
    requested. No `TABLES`/`BLOCKS` section is written at all (`IMPORT.
    DXF` needs neither, and real-world DXF readers already fall back to
    default definitions for an undefined layer name) - just a minimal
    `HEADER` section declaring `$ACADVER` `AC1009` (DXF's R12 dialect,
    the plainest one, and already the implicit dialect every entity
    type and group code here belongs to) followed directly by the
    `ENTITIES` section
-   `EXPORT.STL`: Exports the scene in ASCII STL `.stl` format, the
    write-side counterpart to `IMPORT.STL`. STL's own "facet" is a pure
    triangle with no larger-polygon variant at all, so every visible
    Face with more than 3 corners is fan-triangulated from its own
    first corner into (corners-2) triangles - the same technique
    `EXPORT.DXF` uses for its own 4-corner ceiling, just starting one
    corner earlier; reimporting such a Face therefore recovers that
    many separate triangles, not the original polygon. Each triangle's
    own facet normal is computed (not left as a placeholder), since
    real-world STL consumers other than this app's own importer
    generally rely on it for shading, even though `IMPORT.STL` itself
    always derives its own normals rather than trusting a file's. STL
    has no line/curve element and no per-triangle material or layer
    attribute at all, so visible Polylines are never written (a count
    of however many were skipped is printed at the end of the export),
    and there is nothing for a Face's own material/layer to be folded
    into the way `EXPORT.DXF`'s own composite layer name does. The
    whole scene becomes one single `solid ... endsolid` block
-   `EXPORT.PLY`: Exports the scene in ASCII PLY `.ply` format, the
    write-side counterpart to `IMPORT.PLY`. Unlike `EXPORT.DXF`'s/
    `EXPORT.STL`'s own entity-by-entity coordinate restating, PLY's own
    "vertex"/"face"/"edge" shape is built around one shared,
    deduplicated whole-file vertex table that every face/edge indexes
    into, so this exporter builds an index remap over every point
    actually referenced by a visible Face or Polyline (in first-
    appearance order) rather than writing coordinates inline each time -
    a point genuinely shared between two touching Faces (or a Face and
    a Polyline) in the scene is written once and referenced twice, the
    same real mesh connectivity `EXPORT.OBJ`'s own shared vertex list
    already takes advantage of. Every visible Face, any corner count,
    becomes one "face" element instance written directly as its own
    exact n-gon - no triangulation needed at all, since `IMPORT.PLY`'s
    own reader already accepts an arbitrary-length face index list
    directly. Every visible Polyline becomes a run of "edge" element
    instances, one per consecutive pair of its own points (plus one
    more closing the loop back to the first point when the Polyline is
    closed and has more than 2 points - a closed 2-point Polyline writes
    its one distinct segment only once, not twice); PLY's own "edge"
    element is always exactly one isolated 2-point segment with no
    multi-point chain or closed-flag concept of its own, so reimporting
    (which needs `IMPORT.PLY`'s own `plyImportCurves` toggle turned on,
    off by default) recovers one separate 2-point Polyline per edge
    instead of the original single Polyline. Like STL, base PLY has no
    per-element material or layer attribute this app's own round-trip
    can use, so neither is written
-   `EXPORT.GEOJSON`: Exports every visible Face as a GeoJSON (RFC 7946)
    Polygon Feature and every visible Polyline as a LineString Feature,
    the write-side counterpart to `IMPORT.GEOJSON` and the shared "GIS
    export core" `EXPORT.KML` and `EXPORT.SHAPEFILE` (below) are already
    built directly on (a future TopoJSON exporter is meant to build on it
    too). A Face's own single ring is exported exactly as
    stored - this app keeps no separate "this was really a hole"
    bookkeeping once a hole has been bridged into a Face on import, and
    no "these N faces were really one extruded building" link either, so
    neither is ever reconstructed on the way back out; each Face just
    becomes its own independent Polygon Feature. A Polyline is closed
    (its first coordinate repeated at the end) only when it is actually
    closed; no standalone Point Features are ever written, since this
    app has no dedicated point/marker object. Every coordinate is
    reverse-projected back to real longitude/latitude around the
    project's own site location - the exact inverse of the projection
    `IMPORT.GEOJSON`/`IMPORT.TOPOJSON`/`IMPORT.KML`/`IMPORT.CITYGML`/
    `IMPORT.SHAPEFILE` already use coming in - and every ring is wound
    counterclockwise, per RFC 7946's own exterior-ring convention,
    regardless of how it happened to be wound in the scene. Each
    Feature's own `"properties"` carries its source Face's/Polyline's
    material and layer as `"material"`/`"layer"`, so re-importing this
    same file and typing `"material"` or `"layer"` into `IMPORT.GEOJSON`'s
    own group-property option regroups it exactly the way it was grouped
    here
-   `EXPORT.KML`: Exports the exact same Faces/Polylines `EXPORT.GEOJSON`
    does - built directly on that command's own shared "GIS export core"
    (the same reverse-projection and ring-winding logic, reused as-is,
    not duplicated), the write-side counterpart to `IMPORT.KML`. Every
    visible Face becomes one `<Placemark>` with a `<Polygon>` geometry
    (its ring written as a single `<outerBoundaryIs>`/`<LinearRing>` - no
    `<innerBoundaryIs>` is ever written, for the same "holes are never
    reconstructed" reason `EXPORT.GEOJSON` already documents), and every
    visible Polyline becomes one `<Placemark>` with a `<LineString>`
    geometry, closed the same way. Each Placemark's own material/layer
    are written as `<ExtendedData><Data name="material">`/
    `<Data name="layer">` entries, the exact shape `IMPORT.KML` already
    reads back, so the same material/layer re-grouping round trip
    `EXPORT.GEOJSON`'s own bullet describes works here too
-   `EXPORT.CITYGML`: Exports every visible Face as its own CityGML
    `<bldg:Building>`, the write-side counterpart to `IMPORT.CITYGML`.
    Unlike `EXPORT.GEOJSON`/`EXPORT.KML`, this shares only the general
    per-feature/visibility-skip pattern and XML-writing helpers with
    those two, not their coordinate math: every vertex is written
    exactly as this app's own scene already stores it (no reverse
    projection to longitude/latitude - CityGML is routinely used with an
    already-local/projected CRS, the same planar-by-default convention
    `IMPORT.CITYGML` itself defaults to), and no ring is ever rewound
    (`EXPORT.GEOJSON`/`EXPORT.KML`'s own counterclockwise rewinding is a
    purely 2D, horizontal-plane notion that would be meaningless for a
    building's own vertical wall surfaces). Each Building's single ring
    is written as one `<bldg:lod2MultiSurface>`/`<gml:MultiSurface>`/
    `<gml:surfaceMember>`/`<gml:Polygon>`/`<gml:exterior>`/
    `<gml:LinearRing>`/`<gml:posList>` - no holes or extruded-solid
    reconstruction, same reasoning as `EXPORT.GEOJSON`. Material/layer
    are written as `<gen:intAttribute name="material">`/
    `<gen:intAttribute name="layer">` generic attributes, the exact
    shape `IMPORT.CITYGML` already reads back for its own group-property
    option, and each Building gets a generated `gml:id` of `face_N`.
    Polylines are never exported at all - `IMPORT.CITYGML` has no
    LineString/Curve reading of any kind (Polygon geometry only), so
    writing one here would produce a file it could never read back
-   `EXPORT.SHAPEFILE`: Exports the exact same Faces/Polylines
    `EXPORT.GEOJSON` does, reusing that command's own reverse-projection
    and signed-ring-area logic (not its ring-building/winding target,
    which is the opposite one), the write-side counterpart to
    `IMPORT.SHAPEFILE`. Because a single `.shp` file's own header can only
    declare one shape type for the whole file, every visible Face is
    written as a PolygonZ record into a primary `<ProjectName>.shp/.shx/
    .dbf/.prj` file set (always written, even with zero Faces, matching
    the "always write, possibly empty" convention the other three GIS
    exporters already follow for their own primary output), and - only
    when at least one visible Polyline exists - every one of those is
    written as a PolyLineZ record into a second, optional
    `<ProjectName>_lines.shp/.shx/.dbf/.prj` file set; no file set is ever
    written for Point/MultiPoint geometry, since this app has no dedicated
    point/marker object. Each ring is rewound clockwise (the exact
    opposite of `EXPORT.GEOJSON`/`EXPORT.KML`'s own counterclockwise
    convention) when needed, matching the clockwise-outer/counterclockwise
    -hole convention `IMPORT.SHAPEFILE` itself already expects. Both
    PolygonZ and PolyLineZ records are written with their own Z (altitude)
    range and values but no M range/values at all, following the same
    "M omitted entirely" real-world convention established GIS tooling
    (such as GDAL's own `ogr2ogr`) already follows, which costs nothing on
    the read side either since `IMPORT.SHAPEFILE` locates each record by
    its length, never by M presence. The `.shx` index file is written
    alongside even though `IMPORT.SHAPEFILE` itself never needs one, since
    many other GIS tools expect one to be present; the `.dbf` carries each
    record's own material/layer as two Numeric fields, `"material"` and
    `"layer"`, in exactly the same shape `IMPORT.SHAPEFILE` already reads
    back for its own group-property option; and the `.prj` declares plain
    geographic WGS84, the exact trigger `IMPORT.SHAPEFILE`'s own
    `.prj`-based lon/lat auto-detection checks for
-   `EXPORT.TOPOJSON`: Exports the exact same Faces/Polylines
    `EXPORT.GEOJSON` does - same reverse-projection, ring-winding, scope
    restrictions (no holes/extruded-solid reconstruction, no standalone
    points, hidden geometry skipped) and `"material"`/`"layer"` property
    round trip, reused as-is - the write-side counterpart to
    `IMPORT.TOPOJSON`. Unlike `EXPORT.GEOJSON`, every visible Face/Polyline
    becomes its own top-level entry under the file's own `"objects"` (a
    bare `Polygon`/`LineString` geometry, named `face_N`/`line_N`) rather
    than one Feature in a shared array, since `IMPORT.TOPOJSON` applies
    its own material/layer grouping option exactly once per top-level
    `"objects"` entry - wrapping every geometry into one shared
    `GeometryCollection` instead would merge all of them into a single
    group on the way back in. Every ring/line is written as its own,
    never-shared arc into the file's own top-level `"arcs"` array (arc
    sharing between neighboring geometries is an optimization real-world
    TopoJSON encoders may perform, never a requirement the format itself
    imposes, and this app keeps no "these two Faces share a boundary"
    adjacency link to exploit for it anyway), and no `"transform"` member
    is ever written - every arc position is a plain, final
    `[longitude, latitude, altitude]` triple, the same "file simply isn't
    quantized" case `IMPORT.TOPOJSON` already treats as its own normal
    default when a file carries no `"transform"` at all
-   `IMPORT.P6XML`: Imports a Primavera P6 "Project Export XML" (PMXML)
    file - WBS hierarchy, Activities, and Relationships only (no
    Calendars, resources, assignments, activity codes, or costs - see
    `importP6xml.pde`'s own header comment for the full v1 scope). Dates
    convert from P6's `yyyy-MM-dd` to this app's own day-count fields,
    `PercentComplete` (0..100) converts to this app's own 0..1
    completion, and lag converts from P6's hours to this app's own
    day-based lag (dividing by 8, the same assumed 8-hour working day
    `EXPORT.P6XML`'s own bullet below inverts); an unrecognized
    relationship type defaults to Finish-to-Start rather than rejecting
    the import. Takes an optional 2nd argument, `IMPORT.P6XML path`, to
    import a specific file directly instead of opening the file-picker
    dialog
-   `EXPORT.P6XML`: Exports the current WBS hierarchy, Activities, and
    Relationships as a PMXML file, the write-side counterpart to
    `IMPORT.P6XML` - every field that command reads back in is written
    out in the inverse of its own conversion (day-count dates back to
    `yyyy-MM-dd`, 0..1 completion back to 0..100 `PercentComplete`,
    day-based lag back to hours), so a file this writes re-imports with
    no data loss for everything it carries. `ObjectId`s are freshly
    generated on export (not the project's own internal persistent IDs);
    a deleted (tombstoned) Activity is skipped, and so is any
    Relationship that touches one. Written to
    `Folder_Export3D/<ProjectName>_schedule.xml`; no path argument
-   `EXPORT.EPHEMERIS.UTC <startDate:yyyy-MM-dd> [endDate:yyyy-MM-dd]
    [stepMinutes] [latitude] [longitude]`: Exports a time series of
    computed Sun/Moon apparent positions to an `<ephemeris>` XML file -
    not scene geometry, unlike every other `EXPORT.*` command above.
    Deliberately UTC-native throughout (unlike every other date/time
    command in this app, which runs on the station's own simulated
    local civil clock): `startDate`/`endDate` are UTC calendar dates
    (`endDate` defaults to `startDate`; must not be before `startDate`),
    and each sample's `HourAngleOrigin` is computed as
    `UTC_hour + longitude/15` directly - exact local mean solar time
    from the exact longitude, with no civil/political timezone involved
    anywhere, for the station's own position or an explicit override
    alike. `stepMinutes` defaults to `60` and must divide 60 evenly (1,
    2, 3, 4, 5, 6, 10, 12, 15, 20, 30, 60) or be a whole multiple of it
    (up to `1440`, once a day) - no fractional-minute steps.
    `latitude`/`longitude` are optional and must both be given or both
    omitted; omitted, they default to the station's own position.
    Each `<sample>` carries `utc_hour` (`yyyyMMddHH`) and `utc_minute`,
    then nested `sun_estimate`/`moon_estimate` blocks with
    `declination`/`hour_angle`/`altitude`/`azimuth` (the Moon's also
    adding `phase_angle`/`illuminated_fraction`) - every value written
    in real-world signed-declination convention (positive north of the
    celestial equator), corrected from the sign functions.pde's own
    internal `SunPosition()`/`MoonPosition()` formulas happen to use for
    that same intermediate quantity (harmless there - a private value
    feeding straight into their own self-consistent x/y/z math - but
    not the convention an external reader of a field literally named
    "declination" would expect). `sun_estimate` also carries
    `low_angle_glare` (`true`/`false`): the Sun is above the horizon
    but below a 20-degree altitude threshold - a plausible low-sun
    glare source through any west- or east-facing surface, regardless
    of which way a given building actually faces, since this export
    has no building-orientation input to narrow it further (cross-
    check against `azimuth` in the same sample for a specific window).
    Alongside the `<sample>` blocks, one
    `<day>` block per calendar day in the range carries that day's
    `dawn_astronomical`/`dawn_nautical`/`dawn_civil`/`sunrise`/
    `sunset`/`dusk_civil`/`dusk_nautical`/`dusk_astronomical` as UTC
    `yyyy-MM-ddTHH:mm` strings (sun altitude -18/-12/-6/0/0/-6/-12/-18
    degrees respectively) - independent of `stepMinutes`, since these
    are once-a-day events, not samples. Each `<day>` also carries
    `darkness_hours`/`moonlit_hours`/`moonless_hours`: the astronomical-
    night length (this day's `dusk_astronomical` to the *following*
    day's `dawn_astronomical`) split into hours the Moon is above the
    horizon during that night versus genuinely moonless, as decimal
    hours. Each `<day>` also carries `glare_morning_start`/
    `glare_morning_end`/`glare_evening_start`/`glare_evening_end` (UTC
    `yyyy-MM-ddTHH:mm` strings bounding the two low-sun windows the
    per-sample `low_angle_glare` flag traces out) and `glare_hours`,
    their combined decimal-hour width. Each `<sample>` also carries one
    `<mercury_estimate>`/`<venus_estimate>`/`<mars_estimate>`/
    `<jupiter_estimate>`/`<saturn_estimate>`/`<uranus_estimate>`/
    `<neptune_estimate>` block - all eight planets, each with
    `right_ascension`/`declination`/`altitude`/`azimuth` (same
    convention as `sun_estimate`/`moon_estimate`) plus `distance_au`
    (geocentric distance, astronomical units) - computed via real
    Keplerian orbital mechanics (not the Sun/Moon's simpler
    declination+hour-angle model, since a planet's apparent position
    also depends on Earth's own position on its orbit), using the
    standard, widely-published low-precision method and orbital
    elements from Paul Schlyter's "How to compute planetary positions"
    (https://stjarnhimlen.se/comp/ppcomp.html), ~1 arcminute accuracy,
    including that reference's own longitude perturbation corrections
    for Jupiter, Saturn, and Uranus (Neptune needs none per that same
    reference). Each `<sample>` also carries one `<polaris_estimate>`
    block (the pole star, alpha Ursae Minoris) with
    `right_ascension`/`declination`/`altitude`/`azimuth` (same
    convention as above; no `distance_au` - not applicable to a star
    at this export's precision) - its J2000.0 catalog position
    precessed to the date (full rotation-based precession, not the
    standard linearized rate shortcut, which is numerically unsound
    this close to the celestial pole) and carried through the same
    sidereal-time/hour-angle pipeline the planets above already use.
    Five more bright naked-eye stars get the same treatment (ordinary,
    non-near-pole precession, so no special-casing needed there):
    `<sirius_estimate>`/`<vega_estimate>`/`<arcturus_estimate>`/
    `<betelgeuse_estimate>`/`<rigel_estimate>`, each with the same
    `right_ascension`/`declination`/`altitude`/`azimuth` shape as
    `<polaris_estimate>`, from that same star's own J2000.0 catalog
    position. Written to
    `Folder_Export3D/ephemeris_<date>.xml` (or
    `ephemeris_<startDate>_<endDate>.xml` for a multi-day range), or
    `..._<lat>N|S_<lon>E|W.xml` when an explicit lat/lon override is
    given (the station-default case needs no such suffix, and
    `<ProjectName>` is deliberately left out entirely - unlike
    `EXPORT.P6XML` above, `Folder_Export3D` is already project-and-run-
    scoped by its own path, so repeating the project name in the
    filename would be pure redundancy). With no arguments at all
    (equivalently, the **Export 3D > EPHEMERIS** menu item), defaults to
    today's UTC date, hourly, at the station's own position - the same
    regardless of whether a climate file happens to be loaded, since
    Climate data and Sun/Moon geometry are entirely unrelated subsystems
-   `RUN.SCRIPT`: Executes a script file (commonly `.svs`) containing
    multiple commands, one per line - see the `=` section-divider note
    near the top of this page
-   `RUN.STAMP <value>`: Overrides `RunStamp` (normally the real
    system clock at startup, `YYYYMMDD_HH`) with the given value
    directly. `RunStamp` is folded into several session folders
    (`Folder_GEOMET`, `Folder_Export3D`, `Folder_Graphics`,
    `Folder_ScreenShots`), so this is mainly for repeatably pointing a
    session at a fixed, pre-captured subfolder (a real `GEOMET` tile
    fixture dated some specific past hour, say) instead of whatever
    "right now" happens to be - only takes effect for folders derived
    *after* this runs (a following `NEW`'s own project-folder
    derivation, typically), not retroactively.
-   `RUN.NOW <YYYYMMDD_HH>`: Overrides `getNow_inUTC()`'s own idea of
    "right now" (normally the real system clock too) with the given
    value. A few things compare the current simulated date/time against
    this to decide whether to show something at all (`Load Troposphere`'s
    own troposphere tile only draws when its simulated day matches
    "today", for instance) - this is what lets that kind of check pass
    repeatably against a fixed, pre-captured fixture, the same way
    `RUN.STAMP` does for folder paths specifically.
-   `REC.PNG`: Records the frame (screenshot) in `.png` format (filename is optional)
-   `REC.JPG`: Records the frame (screenshot) in `.jpg` format (filename is optional)
-   `REC.TIF`: Records the frame (screenshot) in `.tif` format (filename is optional)
-   `REC.BMP`: Records the frame (screenshot) in `.bmp` format (filename is optional)
-   `EXIT`: Exits command console
-   `QUIT`: Exits the software

Several of these are also reachable by their on-screen menu caption, if
you prefer that form: `Open`, `Save As`, `Import OBJ` (and every other
`Import *` format), `Import Commands`, `Export 3D > OBJ` (and
`> OBJ (time-series)`, `> OBJ (date-series)`, `> HTML`, `> RAD`, `> SCR`).
Typed bare, with no arguments, the caption opens its own native file
dialog, the same as clicking the actual menu item would. Typed with a
path after it, the caption now acts on that path directly, with no
dialog - the same as its dotted command above - so either form works
unattended (`USER=AUTO`, a CI run, ...).

------------------------------------------------------------------------

### Location

-   `SETLAT`: Sets the latitude of the project location

```
SetLat ?
```

-   `SETLON`: Sets the longitude of the project location

```
SetLon ?
```

-   `SETLONLAT`: Sets both at once - **longitude first, then latitude**

```
SetLonLat <longitude> <latitude>
```

-   `SETLATLON`: Sets both at once - **latitude first, then longitude**

```
SetLatLon <latitude> <longitude>
```

All four also move the currently selected weather station to the new
location, the same as dragging the Location Latitude/Location Longitude spinners in the
Location panel.

------------------------------------------------------------------------

### Selection and editing

-   `SELECT`: Selects various categories. Any combination of one
    category word and one action word works on a single line (e.g.
    `Select faces last`, `Select groups all`) - action words
    (`all`/`last`/`nothing`/`invert`) and category words
    (`groups`/`model2ds`/`model1ds`/`vertices`/`faces`/`solids`/
    `sections`/`cameras`/`terrainpoint`) are tokenized independently,
    so either order works and either can be given alone. `last`
    selects only the single most-recently-created object **in that
    category** - for a multi-face object (a `House2`, a `Box`, or any
    `Parametric` surface, all of which create one Group containing
    many Faces), `Select faces last` therefore grabs just the one
    globally-most-recent Face, not every Face belonging to that
    object. To act on *every* Face of a specific Group (e.g. to
    `Inset Faces`/`Thicken Selected Faces` across a whole curved
    `Parametric` shell rather than a single accent panel), select the
    Group first and convert the selection to its Faces with
    `Groups >> Faces` (see [Groups](#groups) below) instead:

```
Select groups last
Groups >> Faces
Modifier Inset Depth 0.08
Inset Faces
```

    `last` also takes an optional trailing count, e.g. `Select groups
    last 4` - selects the N most-recently-created objects **in that
    category** (clamped to however many actually exist; asking for more
    than exist just selects all of them, the same as `Select all`
    would), in ascending creation order. This is the one-call
    replacement for what otherwise takes N separate `create -> Select
    <category> Last -> link` cycles - e.g. placing 4 columns one at a
    time and then needing all 4 linked to a single Activity:

```
Cylinder m:12 d:0.6 h:12.3 x:3 y:3
Cylinder m:12 d:0.6 h:12.3 x:-3 y:3
Cylinder m:12 d:0.6 h:12.3 x:-3 y:-3
Cylinder m:12 d:0.6 h:12.3 x:3 y:-3
Select groups last 4
Link Current Selection
```

    The count has to come immediately after `last` (`Select groups last
    4`, not `Select last groups 4`) - a number anywhere else on the line
    is ignored rather than read as a count, so it can't be
    misinterpreted as some other category/action word's own argument.

```
Select all/last/nothing/invert/groups/model2ds/model1ds/vertices/faces/solids/sections/cameras/terrainpoint
```

-   `DELETE`: Deletes the selection or various categories
```
Delete all/selection/groups/model2ds/model1ds/vertices/faces/solids/sections/cameras
```

-   `COPY`: Copies the selection

```
Copy n=? dx=? dy=? dz=? rx=? ry=? rz=?
```

-   `MOVE`: Moves the selection

```
Move dx=? dy=? dz=?
```

-   `ROTATE` `ROTATEX` `ROTATEY` `ROTATEZ`: Rotates the selection

```
Rotate[X|Y|Z] r=? x=? y=? z=?
```

-   `SCALE`: Scales the selection

```
Scale s=? sx=? sy=? sz=? x=? y=? z=?
```

-   `LEFTCLICK`, `RIGHTCLICK`: Simulate a left/right click at a point in
    the 3D viewport (`x`/`y` are viewport-local coordinates, relative to
    the active viewport's own center) - ray casting, LookAtDirection,
    Pick/Assign, Move, and Create all follow from here exactly as they
    would for a real click. Note that this is only part of what a real
    click in the 3D viewport can do: while the solar-impact overlay is
    showing, a real LEFT click there pins a hover point instead (see
    "Hover creation" below) and a real RIGHT click does nothing - neither
    of which these two commands simulate, since both always go straight
    to the click-to-act behavior described above regardless of whether
    the overlay happens to be showing
-   `MAPRIGHTCLICK`: Simulate a right click on the location map (`x`/`y`
    are map-local coordinates) - repositions the station, zooms in to
    confirm, and runs the nearest-station/pick-list lookups a real map
    right click would. There is no `MAPLEFTCLICK`: a real left click on
    the map pins the station-name hover there instead (see "Hover
    creation" below) rather than doing any of this, so there was nothing
    left for a simulated left click to usefully match

```
LeftClick x=? y=?
RightClick x=? y=?
MapRightClick x=? y=?
```

-   `RECTSELECT`: Selects everything inside a screen-space rectangle
    (`x1`/`y1`/`x2`/`y2` are viewport-local coordinates, relative to the
    active 3D viewport's own center), against whichever category is
    currently active (Select Faces/Polylines/Solids/etc. - the same
    category any other selection tool currently acts on). An object
    qualifies in one of two modes: `window` (every one of its own
    vertices must project inside the rectangle, or it's excluded) or
    `crossing` (any single vertex projecting inside is enough to
    include it) - optionally stated explicitly via `mode`. Left out,
    this falls back to whatever the real mouse button was at the
    moment of the drag that triggered it (`window` for a left-button
    drag, `crossing` for a right-button one) - the only way to choose
    a mode when typing or scripting this command directly, since
    there's no real drag behind it then. Combines with whatever's
    already selected the normal way (Shift held down while
    drag-selecting = add, Ctrl = subtract, neither = replace)

```
RectSelect x1=? y1=? x2=? y2=? [mode=window|crossing]
```

-   `BOXSELECT`: The world-space counterpart to `RECTSELECT` just
    above - selects everything inside a 3D axis-aligned box (`x1`/`y1`/
    `z1`/`x2`/`y2`/`z2`, any two opposite corners in model
    coordinates - order doesn't matter on any axis), against whichever
    category is currently active, the exact same `window`/`crossing`
    containment choice and add/subtract/replace combining `RECTSELECT`
    itself already offers. Since there's no mouse drag behind this
    command at all, `mode` defaults to `window` when left out, rather
    than falling back to an arbitrary leftover mouse button the way
    `RECTSELECT` does. Does not select Groups directly (a Group has no
    geometry of its own to test - its own member faces/polylines are
    still selected individually when the box reaches them). `geo=1`
    reads each corner's `x,y` as `lon,lat` instead, independently
    converted through the same projection described under
    [Object creation](#object-creation) below (`RECTSELECT` has no
    equivalent - its `x1`/`y1`/`x2`/`y2` are screen-space pixels, not a
    world position)

```
BoxSelect x1=? y1=? z1=? x2=? y2=? z2=? [mode=window|crossing] [geo=?]
```

-   `GETLENGTH`: Measures the distance between two world points and
    writes it into `User3D.creatorLength`/`Width`/`Height`, choosing
    which depending on the active Get dX/dY/dZ/dXYZ/dXY tool

```
GetLength x1=? y1=? z1=? x2=? y2=? z2=?
```

------------------------------------------------------------------------

### Extra Params

`EXTRAPARAMS.SET`/`EXTRAPARAMS.REMOVE` read and write an arbitrary set
of named, JSON-valued fields - "extra params" - attached to any single
object (a face, polyline, model1d, model2d, solid, group, camera, or
section). Both need **exactly one** object selected at the time, across
every category combined; with 0 or 2+ selected, the command returns its
own usage hint instead of acting.

-   `EXTRAPARAMS.SET`: Sets a named field, by a dotted path, on the
    selected object - `a.b` addresses `b` inside an object already
    stored at `a`, one level deep. The value is decoded as JSON when it
    parses as one (so `true`, `null`, and a bare number become their
    real JSON types, not the literal text), and kept as a plain string
    otherwise; quote a value to force it to stay a literal string even
    when it would otherwise parse as JSON (e.g. a value that happens to
    look like a number)

```
EXTRAPARAMS.SET <key> <value>
```

-   `EXTRAPARAMS.REMOVE`: Removes a named field, by the same dotted-path
    addressing, from the selected object

```
EXTRAPARAMS.REMOVE <key>
```

-   `Strip ExtraParams Selection`, `Strip ExtraParams Scene`: Blank out
    every extra-params field entirely - the first for every currently
    selected object (any count, any category), the second for every
    object in the project regardless of selection. Both are ordinary
    undoable actions (`Ctrl+Z` reverses either one), reachable from the
    `Delete` menu or by typing their caption on the command line, the
    same as any other named action

The on-screen equivalent is the **Extra Params** rollout panel - see
[Settings rollout panel](../README.md#settings-rollout-panel) in the
main README for its three tabs (viewing/editing one object at a time,
bulk-editing a multi-selection's shared keys, and filling in a key
that's missing from only part of a multi-selection).

------------------------------------------------------------------------

### Object creation

Most shapes below take `m=?`: the material index to paint the new face(s)
with. Leaving it at `m=0` (no material assigned) does more than skip
coloring it, though - a material-0 face is the one case this app will
quietly add extra resolution to on your behalf, wherever per-point detail
actually matters, without ever touching the face's own corner vertices:

-   In the live 3D view and on export, a material-0 face gets subdivided
    into a grid of smaller sub-faces before it's drawn or written out, so
    curved-looking shading and exported geometry both come out smoother.
-   For solar analysis, that same subdivision is what lets `Vertex_Solar`
    sample direct/diffuse values across many points spread over the face,
    rather than only at its original corners - the difference between a
    solar heatmap with 3-5 data points on a large plane or roof surface
    and one with dozens, without you having to manually chop that surface
    into a denser mesh of small polygons yourself (which would also make
    it more tedious to select, move, or edit later).

How much extra subdivision a material-0 face gets is one shared setting,
not per-face: `Create3D Display Tessellation` (see
[New-object defaults](#new-object-defaults-3d-create) below), 0-4, higher
is denser. Give a face any other material (`m=1` and up) and none of this
applies - it's drawn and exported exactly as modeled, at its own
tessellation level only.

Every create command below takes an optional `geo=1`: when set, its
own `x,y` (or, for the point-list/two-corner commands, every point's
or corner's `x,y`) is read as `lon,lat` instead and converted into
world `x,y` through the current site reference (`Location` rollout
panel's `Latitude`/`Longitude` - the same projection every GIS import
already uses). `z`/elevation is always plain, never affected by `geo`.
Left out (the default), a command means exactly what it always did.

-   `BEGINNEWGROUP`: Starts a new group at the given position/scale/
    rotation - the group that House1/2/3, Box, Cylinder and the other
    group-based shapes below add their first mesh or solid into. With
    `geo=1`, in addition to converting its own `x,y` as above, the new
    group's extra params are stamped with the raw `lon,lat` it was
    placed at and which numbered site-reference position was current
    at that moment (under the key `geoOrigin`, e.g.
    `{lon:.., lat:.., ref:3}`) - the one piece of information
    `REANCHORGROUP` below needs if the site reference ever moves after
    this group is built, and it can only be captured now, at creation
    time. The app keeps every real-world position the site reference
    (`Location` rollout panel's `Latitude`/`Longitude`) has ever held
    during the session as a numbered history - moving it to a position
    it's never held before adds a new entry and makes it current;
    moving back to one it's already held (lon/lat matching exactly)
    reuses that position's own original id instead of adding a
    duplicate - so a group's own `ref` is a permanent, exact record of
    which position it was built against, not a snapshot that can
    itself go stale

```
BeginNewGroup x=? y=? z=? sx=? sy=? sz=? rx=? ry=? rz=? [geo=?]
```

-   `REANCHORGROUP`: Re-anchors the one currently selected group - it
    must be the only thing selected, across every category, same
    precondition as `EXTRAPARAMS.SET`/`.REMOVE` above - to the site
    reference's *current* `Latitude`/`Longitude`, after that reference
    has moved since the group was built with `BEGINNEWGROUP`'s own
    `geo=1` (or last re-anchored). Re-projects the group's stored
    `geoOrigin` against today's reference, and translates every member
    of the group - across every category (Polylines/Faces/Solids/
    Model1Ds/Model2Ds), geo-placed or hand-placed alike - by the
    resulting offset; a hand-placed object added to an otherwise
    geo-tagged group moves right along with it, since this tracks the
    group as a whole, not any one member. Afterwards the group's own
    `ref` is updated to the current position, so it reads as
    up-to-date until the site moves again. A group never created with
    `geo=1` (no `geoOrigin` to re-anchor from) is left untouched, and
    so is a group whose own `ref` already matches the current position
    - including right after moving the site back to a position it was
    built under, since that reuses the original id (see
    `BEGINNEWGROUP` above)

```
ReanchorGroup
```

-   `GOTOGEOREF`: Jumps the site reference straight to a position
    already in its own history, by id, instead of re-typing its exact
    `Latitude`/`Longitude` - handy for switching back and forth
    between a handful of known spots (a metro station, a landmark) in
    one session. Looks up the id's stored lon/lat and moves there
    exactly as `SETLATLON` would (STATION, terrain textures, viewport
    and climate data all follow, same as any other move); jumping to
    whichever id is already current is a harmless no-op. An id that
    hasn't been recorded yet (or 0) returns a hint instead of moving
    anything

```
GotoGeoRef ref=?
```

-   `PERSON`: Creates a person

```
Person m=? x=? y=? z=?
```

-   `TREE2`: Creates a 2D tree using vertical and horizontal sections

```
Tree2 m=? x=? y=? z=? h=?
```

-   `TREE1`: Creates a parametric fractal tree in 3D
```
Tree1 m=? seed=? degree=? x=? y=? z=? h=? r=? tilt=? twist=? ratio=? base=? trunk=? leaf=?
```

-   `BOX2P`: Creates a box using two corner points

```
Box2P m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=?
```

-   `BOX`: Creates a box using center point, width, length, and height

```
Box m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? r=?
```

-   `HOUSE1`, `HOUSE2`, `HOUSE3`: Create a house-like structure - roof
    folded in all directions (1), one direction (2), or the second
    direction (3). `dx`/`dy`/`dz` are full dimensions (half-extents
    `rx`/`ry`/`rz` internally), centered on `x`/`y`/`z` the same way
    `BOX` is, so the eave sits at `z + dz/2` and the floor at
    `z - dz/2`. `h` is the ridge's own **rise above the eave**
    (`eave_z + h`, not an absolute z) - note that this is `h`, not
    `dh`: all three commands' own hint strings (shown if you run one
    with no arguments) say `dh=?`, but the actual parameter every one
    of them reads is `h` (confirmed from `__HOUSE1__`/`__HOUSE2__`/
    `__HOUSE3__` in `extraCommands.pde`, each calling
    `getF(p, "h", 3)`); a `dh=?` key is silently ignored and the
    default `h` of 3 is used instead.

```
House1 m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? h=? r=?
House2 m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? h=? r=?
House3 m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? h=? r=?
```

-   `CONE`: Creates a cone. `dx`/`dy` can differ for an
    elliptical (rather than circular) cross-section; `dz` is the
    height

```
Cone m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? deg=? r=?
```

-   `CYLINDER`: Creates a cylinder. `dx`/`dy` can differ for an
    elliptical (rather than circular) cross-section; `dz` is the
    height

```
Cylinder m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? deg=? r=?
```

-   `SPHERE`: Creates a sphere

```
Sphere m=? tes=? lyr=? x=? y=? z=? d=? deg=? r=?
```

-   `SUPERSPHERE`: Creates a supersphere (deforms from cube to star-like
    object)

```
SuperSphere m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? px=? py=? pz=? deg=? r=?
```

-   `PARAMETRIC`: Creates a parametric surface. `n` selects which
    parametric formula to use - quick reference (details, and why each
    shape looks the way it does, in the prose below the table):

    | `n` | Shape | Shape-specific inline param(s) (same key works as a one-off override here, or globally via the matching `Creator ...` command listed under [New-object defaults](#new-object-defaults-3d-create)) |
    |---|---|---|
    | 0 | Cushion (also its own dedicated `CUSHION` command) | - |
    | 1 | Dome Surface | `domefreq` |
    | 2 | Egg-Crate Surface | `eggamp` |
    | 3 | Saddle Surface | - |
    | 4 | Tetra Wave Surface | - |
    | 5 | Tetra Sphere | - |
    | 6 | Grid Sphere | - |
    | 7 | Torus | `router`, `rinner` |
    | 8 | Hyperbolic Disc | - |
    | 9 | Paraboloid Dome | `hdome` |
    | 10 | Hyperboloid of Revolution | `hhyp` |
    | 11 | Helicoid | `turns` |
    | 12 | Catenoid | `hcat` |
    | 13 | Conoid | `conoidline`, `conoidarch` |
    | 14 | Tractricoid (pseudosphere) | `tmax` |
    | 15 | Monkey Saddle | `monkeycoef` |
    | 16 | Scherk's Surface | `swidth` |
    | 17 | Dini's Surface | `tmaxd`, `twist` |
    | 18 | Seashell | `sturns`, `sgrowth`, `shs`, `souter`, `sinner` |
    | 19 | Torus Knot | `tkp`, `tkq`, `tkouter`, `tkinner`, `tktube` |
    | 20 | Supertoroid | `stouter`, `stinner`, `stvr`, `stur` |
    | 21 | Enneper Surface | `enex` |
    | 22 | Double Cone | - |
    | 23 | Rounded Barrel | `barrelaxial`* |
    | 24 | Pinched Hourglass | `hourglassaxial`* |
    | 25 | Twisted Paraboloid | `twistaxial`*, `twistamt`*, `twistpow`* |
    | 26 | Morphing Superellipse Volcano | `volcmin`*, `volcmax`* |
    | 27 | Quartic Double Saddle | - |
    | 28 | Product-Sine Ripple | `rippfreq`* |
    | 29 | Lissajous Pillow | `pillowfreq`*, `pillowamp`* |
    | 30 | Four-Spike Crater | `craterpow`* |

    \* one-off `Parametric ...=?` override only - unlike every
    shape-specific param above it, this one has no matching
    `Creator ...` global-default command yet, so there's no way to
    change its own default for every future shape short of typing the
    key on each `Parametric` line.

    `u`/`v` (grid resolution) apply to every `n`, on top of whichever
    shape-specific params above apply to the one you picked.

    In detail, by shape: 1-6 are the Dome/Egg-Crate/Saddle/
    Tetra Wave/Tetra Sphere/Grid Sphere surfaces; 7 is a Torus; 8 is
    a Hyperbolic Disc - the same hyperbolic paraboloid as the Saddle
    surface, swept over a circular footprint instead of a square one; 9
    is a Paraboloid Dome - a dome shape (apex at the center, dipping 2
    units down to a rim that sits at exactly z=0, so it lands on the
    ground by default), over that same circular footprint; 10 is a
    Hyperboloid of
    Revolution - the Shukhov-tower/cooling-tower shell profile, a full
    ring swept around a fixed-waist hyperbola; 11 is a Helicoid - a
    spiral ramp winding two full turns through its own height; 12 is a
    Catenoid - the soap-film-between-two-rings minimal surface, the same
    full-ring layout as 10 but with a catenary profile instead of a
    hyperbola; 13 is a Conoid - a true ruled surface, the classic
    conoidal-shell-roof shape, between a flat straight rail on the
    ground at the south side and a vertical half-circle standing on
    the north side, touching the ground only at its own two endpoints;
    14 is a Tractricoid (pseudosphere) - the revolution of a tractrix, a
    trumpet/horn shape with constant negative curvature, the rim sitting
    at exactly z=0 and flaring upward from there; 15 is a Monkey Saddle
    (z = x^3 - 3xy^2) - the classic 3-valley/3-ridge generalization of the
    Saddle surface's own 2-valley/2-ridge shape, over that same square
    footprint; 16 is Scherk's Surface (z = ln(cos(y)/cos(x))) - a genuine
    minimal surface, the classic single tile of Scherk's 1834 doubly-
    periodic surface, flaring steeply upward near the edges of that same
    square footprint; 17 is Dini's Surface - the 14 Tractricoid's own
    pseudosphere profile wound into a helical twist as it revolves, the
    same "surface of revolution turned into a spiral" idea as the
    Helicoid is to a flat ramp, negated so the rim sits at z=0 and the
    horn descends below it rather than flaring upward; 18 is a Seashell - a direct
    generalization of the Torus's own tube-swept-around-a-ring
    mechanism, except the ring is a logarithmic spiral that grows
    outward instead of closing back on itself - both radii (and so the
    tube itself) ramp down to 0 together at the spire, the same "closes
    to a point" idea the Torus's own `rinner=0` gives its hole, bringing
    the apex to an actual point rather than a small ring - with the
    apex held near z=0 on top and the wide body whorl descending below
    it, the same resting orientation (point up, body down) a real
    shell sits in); 19 is a Torus Knot - a solid tube swept (with an
    actual local Frenet-style frame, not just a flat radial/z offset)
    around a (p, q) torus-knot centerline instead of the Torus's own
    plain circle; 20 is a Supertoroid - the Torus's own formula
    generalized with an independent superellipse ("signed power")
    exponent on the tube's minor profile and the ring's major profile,
    both defaulting to 1 (a plain circle), which reduces exactly back to
    an ordinary Torus; 21 is an Enneper Surface - the classic
    Enneper-Weierstrass minimal surface (the same zero-mean-curvature
    family as Scherk's Surface, but a single self-intersecting ruffled
    square rather than a periodic tile); 22 is a Double Cone - two
    cones joined tip-to-tip at the origin, swept around the same full
    ring as 10/12/14 above but with a straight (rather than
    hyperbolic/catenary/tractrix) radial profile; 23 is a Rounded
    Barrel - a full ring whose radius shrinks smoothly away from the
    waist as it moves along the axis, like a barrel's own curved
    staves; 24 is a Pinched Hourglass - the same axial-shrink idea as
    23 but inverted, so the radius is smallest at the waist and grows
    outward instead, like two barrels joined rim-to-rim; 25 is a
    Twisted Paraboloid - a saddle paraboloid whose own in-plane
    rotation angle grows with position, so straight radial lines
    through the origin come out as swirled spirals instead; 26 is a
    Morphing Superellipse Volcano - a ring whose own cross-sectional
    roundness (a superellipse exponent) morphs continuously from round
    to square-like as it rises, tracing out a crater-like profile; 27
    is a Quartic Double Saddle (z = (x^2-y^2)^2) - two saddle ridges
    crossing at the origin, zero along both diagonals and rising
    toward the straight edges; 28 is a Product-Sine Ripple
    (z = sin(x\*y\*pi)/2) - a flat plate with a single diagonal-running
    ripple crest, since x\*y is constant along hyperbolas through the
    origin rather than along a straight line the way 4's own u+v/u-v
    terms are; 29 is a Lissajous Pillow - a rounded, pillow-like lobe
    whose own cos(x\*pi)/cos(y\*pi) difference-and-sum terms trace out
    true Lissajous curves in cross-section; 30 is a Four-Spike Crater
    (z = |x|^p \* |y|^p) - a flat plate rising to four symmetric
    spikes, one at each corner, with a flat crater floor along both
    the x and y axes.
    `u`/`v` set the surface's own grid resolution (segment counts along
    each parametric direction) and apply to every `n`. The remaining
    args are each read by only the one (or, for `hhyp`/`hcat` and
    `tmax`/`tmaxd`, two independently-valued) shape(s) named: `hdome` is
    Paraboloid Dome's own depth scale; `hhyp` is Hyperboloid of
    Revolution's own height scale; `turns` is Helicoid's own turn count;
    `hcat` is Catenoid's own height scale (kept independent of `hhyp`
    even though both used to share one constant); `tmax` is
    Tractricoid's own t-max; `swidth` is Scherk's Surface's own domain
    half-width; `tmaxd` is Dini's Surface's own t-max (kept independent
    of `tmax` the same way); `twist` is Dini's Surface's own twist
    pitch; `sturns`/`sgrowth`/`shs` are Seashell's own turns, log-spiral
    growth curvature, and height scale; `domefreq` is Dome Surface's own
    cosine frequency; `eggamp` is Egg-Crate Surface's own bump
    amplitude; `monkeycoef` is Monkey Saddle's own u\*v^2 coefficient;
    `conoidline`/`conoidarch` are Conoid's own independent rail (south)
    and arch (north) y-positions (kept independent of each other, rather
    than one fixed symmetric pair); `router`/`rinner` are the Torus's own
    outer (farthest-from-center) and inner (hole-edge) ring radii - the
    major/tube radii are recovered from these as their average and half
    their difference, clamped so outer always exceeds inner and inner
    never goes negative (0 is a valid "horn torus", the hole closed to a
    point); `souter`/`sinner` are Seashell's own counterparts, describing
    the ring at the spiral's own outermost coil (the opening/body
    whorl) - ramped down to 0 together at the innermost coil (the apex)
    the same way the Torus's own radii describe one fixed ring;
    `tkp`/`tkq` are Torus Knot's own main-axis/hole winding counts;
    `tkouter`/`tkinner` are Torus Knot's own centerline-path outer/inner
    radii (the path the solid tube is swept along, not the tube itself);
    `tktube` is Torus Knot's own solid strand thickness, independent of
    `tkouter`/`tkinner`; `stouter`/`stinner` are Supertoroid's own
    outer/inner ring radii, the same role `router`/`rinner` play for the
    Torus; `stvr`/`stur` are Supertoroid's own tube (minor) and ring
    (major) superellipse roundness exponents, independent of each other;
    `enex` is Enneper Surface's own parameter-domain extent, how far the
    classic unbounded Enneper-Weierstrass parameters run before folding
    into the surface's own self-intersecting ruffles; `barrelaxial` is
    Rounded Barrel's own axial stretch; `hourglassaxial` is Pinched
    Hourglass's own independent axial stretch (kept separate from
    `barrelaxial` the same way `hhyp`/`hcat` and `tmax`/`tmaxd` are each
    kept independent above); `twistaxial`/`twistamt`/`twistpow` are
    Twisted Paraboloid's own axial stretch, degree coefficient and
    twist power (`twistpow=2` reproduces the same surface's own
    steeper swirl variant at the same corner); `volcmin`/`volcmax` are
    Morphing Superellipse Volcano's own roundness range - the lower and
    upper ends of the real parameter range its own superellipse
    exponent morphs across, from roundest (tallest ring) to most
    square-like (shortest ring); `rippfreq` is Product-Sine Ripple's
    own ripple frequency, multiplying x\*y before the sine sees it;
    `pillowfreq` is Lissajous Pillow's own lobe frequency, multiplying
    x and y before every cosine sees them; `pillowamp` is that same
    shape's own output amplitude, multiplying x and y (not z) again
    after the cosine sum/difference terms are computed - needed because,
    unlike every other param on this list, `pillowfreq` can't bring this
    shape's own x/y down to size on its own (the cosine sum stays
    bounded in [-2,2] at the shape's own center regardless of
    `pillowfreq`); `craterpow` is Four-Spike
    Crater's own spike exponent, the shared power |x| and |y| are each
    raised to before multiplying (2 reproduces the plain x^2\*y^2
    formula; lower values round the four corner spikes off, higher
    values sharpen them)

```
Parametric m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? n=? r=? u=? v=? hdome=? hhyp=? turns=? hcat=? tmax=? swidth=? tmaxd=? twist=? sturns=? sgrowth=? shs=? domefreq=? eggamp=? monkeycoef=? conoidline=? conoidarch=? router=? rinner=? souter=? sinner=? tkp=? tkq=? tkouter=? tkinner=? tktube=? stouter=? stinner=? stvr=? stur=? enex=? barrelaxial=? hourglassaxial=? twistaxial=? twistamt=? twistpow=? volcmin=? volcmax=? rippfreq=? pillowfreq=? craterpow=? pillowamp=?
```

-   `CUSHION`: Creates a cushion-like object

```
Cushion m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? deg=? r=?
```

-   `OCTAHEDRON`: Creates an octahedron

```
Octahedron m=? tes=? lyr=? x=? y=? z=? dx=? dy=? dz=? r=?
```

-   `ICOSAHEDRON`: Creates an icosahedron

```
Icosahedron m=? tes=? lyr=? x=? y=? z=? d=? r=?
```

-   `TETRAHEDRON`: Creates a (regular) tetrahedron

```
Tetrahedron m=? tes=? lyr=? x=? y=? z=? d=? r=?
```

-   `DODECAHEDRON`: Creates a (regular) dodecahedron

```
Dodecahedron m=? tes=? lyr=? x=? y=? z=? d=? r=?
```

-   `POLYGONMESH`: Creates an equilateral polygon mesh

```
PolygonMesh m=? tes=? lyr=? x=? y=? z=? d=? deg=? r=?
```

-   `POLYGONHYPER`: Creates a hyperbolic surface based on an equilateral
    polygon

```
PolygonHyper m=? tes=? lyr=? x=? y=? z=? d=? h=? deg=? r=?
```

-   `POLYGONEXTRUDE`: Creates an extrusion from an equilateral polygon

```
PolygonExtrude m=? tes=? lyr=? x=? y=? z=? d=? h=? deg=? r=?
```

------------------------------------------------------------------------

### Mesh creation

-   `MESH2` to `MESH6`: Creates meshes using 2 to 6 points (corners)

```
Mesh2 m=? tes=? lyr=? x1=? y1=? z1=? x2=? y2=? z2=?
```

-   `MESH`: Creates a mesh with an unspecified number of points.

```
Mesh m=? tes=? lyr=? x1,y1,z1 x2,y2,z2 etc.
```

------------------------------------------------------------------------

### Polyline, Arc and Spline creation

`POLYLINE`, `ARC` and `SPLINE` all take the same set of `key:value`
options (`=` also works in place of `:`, same as elsewhere on this
page) plus a point list, and all three share one open/closed,
weighted, tessellated rendering pipeline - they differ only in how
that pipeline turns their points into a curve:

-   `m`: Material index
-   `tes`: Tessellation level - how many segments each stretch of the
    curve between two consecutive points is subdivided into (2^tes
    segments; higher is smoother, at the cost of more vertices)
-   `lyr`: Layer
-   `vsb`: Visibility (0 or 1)
-   `wgt`: Weight, `-20` to `20` - what this bends depends on the
    command; see each one below
-   `clz`: Closed (0 = open, 1 = closes the last point back to the
    first)
-   `geo`: Optional, `0` or `1` (default `0`). When `1`, every point's
    `x,y` is read as `lon,lat` instead, and converted into world `x,y`
    through the same site-reference projection (`Location` rollout
    panel's `Latitude`/`Longitude`) every GIS import already uses. `z`
    is always plain elevation either way, never affected. See
    [Object creation](#object-creation) below for the same option on
    every other create command, and `REANCHORGROUP` for keeping a
    geo-placed group's position in sync if that site reference moves
    later

-   `POLYLINE`: Creates a polyline through the given points, connected
    by straight segments. `wgt` bulges each segment outward (positive)
    or inward (negative), based on the direction of its neighboring
    segments - `0` keeps it perfectly straight. This is a purely
    cosmetic per-frame displacement, not real curved geometry: picking
    and every export path still use the original straight points.

```
Polyline m=? tes=? lyr=? vsb=? wgt=? clz=? [geo=?] x1,y1,z1 x2,y2,z2 etc.
```

-   `SPLINE`: Creates a smooth curve running exactly through every
    given point - a Catmull-Rom/cardinal spline - instead of straight
    segments. Unlike `POLYLINE`'s bulge, this always passes through
    the points you give it; `wgt` here is a tension control instead of
    a bulge direction: `0` is the plain Catmull-Rom curve, a positive
    value flattens it toward the straight polyline between points (at
    `20` each stretch becomes a simple eased blend with no overshoot),
    and a negative value exaggerates its curvature/overshoot beyond
    the points (down to `-20`). Like `POLYLINE`, this is draw-time
    only - picking and export still use the original points.

```
Spline m=? tes=? lyr=? vsb=? wgt=? clz=? [geo=?] x1,y1,z1 x2,y2,z2 etc.
```

-   `ARC`: Creates a circular arc (or, with `ang=360`, a full circle),
    sampled as `deg` straight segments rather than interpolating given
    points - `x`/`y`/`z` is the center, `r` the radius, `rot` a
    starting rotation offset in degrees, and `ang` the total angle
    swept (360 = full circle). `wgt` still applies on top, bulging the
    sampled segments the same way it does for `POLYLINE` (`0` leaves
    the arc as sampled).

```
Arc m=? tes=? lyr=? vsb=? wgt=? clz=? x=? y=? z=? r=? deg=? rot=? ang=? [geo=?]
```

------------------------------------------------------------------------

### Section creation

-   `SECTION`: Creates an analysis section - a flat cutting plane used
    for solar/solid-impact analysis, shadow baking, and sectional views.
    Every section has the same arbitrary orientation: 3 independent
    rotation angles `rx`/`ry`/`rz`, composed in the same X-then-Y-then-Z
    order Solids' own rotation already uses, so these 3 angles mean
    exactly what a solid's own rotation does elsewhere in this app.
    `x`/`y`/`z` is the section's own center, rotated about its own
    center by `rx`/`ry`/`rz` and then translated there - not folded in
    before rotating. After the named `x`/`y`/`z`/`rx`/`ry`/`rz`/`resX`/
    `resY` parameters comes a list of `x,y` local corners along the
    section's local X/Y axes (the same axes `rx`/`ry` rotate around) -
    any number of them, 3 or more: a triangle, a quad, a pentagon, a
    hexagon, or beyond, each an exact shape rather than an
    approximation. Fewer than 3 points (or none at all) falls back to a
    plain 20x20 rectangle. The baked texture (`resX`/`resY` pixels along
    those same two local axes) still covers the axis-aligned bounding
    rectangle of those points, but the section's own rendered/exported/
    picked geometry is the real polygon itself, not that bounding
    rectangle - a non-rectangular shape is cut out of the baked
    texture's own rectangle (both in the 3D viewport and in exported
    OBJ/HTML geometry) and out of picking, rather than only being
    cropped out of that rectangle's alpha channel.

    Once created, a section can be rotated around any of its 3 axes the
    same way other objects are - `ROTATE`/`ROTATEX`/`ROTATEY`/`ROTATEZ`
    below, or dragging its rotate handle in the viewport - with the
    dragged/named axis picking which of rotX/rotY/rotZ actually changes.

```
Section x=? y=? z=? rx=? ry=? rz=? resX=? resY=? x1,y1 x2,y2 x3,y3 etc.
```

------------------------------------------------------------------------

### Hover creation

-   `HOVER`: Creates a hover point or multiple hover points, replacing
    any that already exist.

```
Hover x1,y1 x2,y2 etc.
```

-   `CLEARHOVER`: Clear all hover points

```
ClearHover
```

A hover point created this way is a fixed screen position, the same as a
point pinned by left-clicking the 3D view (while the solar-impact overlay
is showing) or a study graph - a right click never pins one in either
place. A point pinned by left-clicking the location map specifically is
different: it remembers the (longitude, latitude) it was pinned at
rather than its screen position, so it keeps tracking that same spot -
and the station names shown for it - as the map is panned or zoomed, and
is removed automatically once that spot is no longer part of the map's
current view.

------------------------------------------------------------------------

### Viewports

-   `ALLVIEWPORTS`: Displays all viewports
-   `ENLARGE3D`: Enlarges the 3D viewport
-   `Enlarge 3D Viewport`, `Enlarge Time Viewport`, `Enlarge Map Viewport`:
    enlarges the 3D, time-graph, or map viewport respectively

------------------------------------------------------------------------

### Camera control

Includes commands such as:

-   `PAN` `PANX` `PANY`
-   `LOOKORG` `LOOKDIR` `LOOKSEL`
-   `TRUCKX` `TRUCKY` `TRUCKZ`
-   `ORBIT` `ORBITZ` `ORBITXY`
-   `CAMERAROLL` `CAMERAROLLZ` `CAMERAROLLXY`
-   `TARGETROLL` `TARGETROLLZ` `TARGETROLLXY`
-   `DISTC` `DISTZ` `DISTXY` `DISTP`
-   `ZOOM` `NORMALZOOM`
-   `PERSPECTIVE` `ORTHOGRAPHIC`

------------------------------------------------------------------------

### Views

-   `TOP` `FRONT` `LEFT` `RIGHT` `BACK` `BOTTOM`
-   `S.W.` `S.E.` `N.E.` `N.W.`

------------------------------------------------------------------------

### Shading and rendering

-   `SHADE.WIRE`: Wireframe view
-   `SHADE.WHITE`: White shading
-   `SHADE.MATERIALS`: Material shading
-   `SHADE.GLOBAL`: Global solar values shading
-   `SHADE.REAL`: Per-vertex solar values shading
-   `SHADE.SOLID`: Solid parameter shading
-   `SHADE.ELEVATION`: Elevation shading
-   `SHADE.AREA`: Face-area shading
-   `SHADE.PHASERATIO`: Face-phase-ratio shading - shows the true
    as-built (phase-ratio-scaled, shrunk toward each face's own center)
    polygon, colored by phase ratio
-   `SHADE.PHASERATIOOVERLAY`: Same per-face phase-ratio coloring as
    `SHADE.PHASERATIO` above, but painted onto the original, un-shrunk
    polygon instead - so the color alone, not also the shrunk size,
    carries the phase-ratio information; interactive-viewport-only, has
    no effect on exported geometry
-   `SHADE.VIEWPORT`: Shades the viewport
-   `UNSHADE.VIEWPORT`: Turns off the shaded viewport preview (also
    reachable as `Unshade Viewport`)
-   `PREBAKE.VIEWPORT`: Pre-bakes the viewport (also reachable as
    `Prebake Viewport`)

------------------------------------------------------------------------

### Undo and redo

-   `Undo Scene3D Change`
-   `Redo Scene3D Change`
-   `Undo Viewport3D Change`
-   `Redo Viewport3D Change`
-   `Undo Schedule Change`, `Redo Schedule Change`: undo/redo for the
    Schedule tab's own separate history stack (WBS/Activity/Link
    create, delete, purge, field edits, reparent) - independent of the
    3D-scene/viewport undo stacks above, so undoing a Schedule edit
    never touches geometry and vice versa. A no-op (with a console
    message, not an error) at either end of that stack's own history.
    Also in the new `Schedule` menu (`^Schedule`, alt key `J`) - see
    [Schedule](#schedule) below

------------------------------------------------------------------------

## Spinner and toggle value commands

Nearly every numeric or on/off spinner in the user interface has a
matching command - 245 of them. They all work the same way:

```
command_name value
```

For example, `day 15` sets the calendar day to 15, and
`climate_typical_year_display_near 1` turns that display option on (`0` turns it off).

A few things worth knowing:

-   **Naming**: a command's name is just its on-screen label, with any
    spaces replaced by underscores - so `Start Hour` becomes `start_hour`,
    but you can also type it with the space instead (`start hour 6`)
    if you find that more readable; both work the same way.
-   **Out-of-range values are rejected**: if a value is outside the
    listed range, the field is left unchanged (nothing happens - no
    error, no value is applied).
-   **Values are rounded**: each field rounds to its own step size, the
    same way dragging the spinner does (e.g. hours round to whole
    numbers, latitude rounds to 0.00001°).
-   Toggle ("on/off") fields accept `0` or `1`.

The tables below are grouped by what they affect, matching the panels in
the user interface.

### Date

| Command | What it sets | Range |
|---|---|---|
| `Day` | Day of the month for the study date | 1 to 31 |
| `Month` | Month for the study date | 1 to 12 |
| `Year` | Year for the study date | 1953 to 2100 |
| `Date` | Study date expressed as days since the March equinox (an alternative to setting day/month/year separately) | 0 to 364 |
| `Begin Day` | Day-of-year offset used internally for solar/shadow calculations - normally kept in sync with Day/Month automatically, but can be nudged independently | 0 to 364 |

### Analysis window

| Command | What it sets | Range |
|---|---|---|
| `Start Hour` | First hour of the day included in the analysis | 0 to 23 |
| `End Hour` | Last hour of the day included in the analysis | 0 to 23 |
| `Days Merged Count` | Number of consecutive days grouped together per analysis step | 1 to 182 |
| `End Day` | Number of days included in the impact plot | 1 to 365 |
| `Day Increment` | Step size (in days) between plotted days | 1.0 to 182.5 |

### Sampling and forecast sources

| Command | What it sets | Range |
|---|---|---|
| `Sample Year Start` | First year of the sampled climate-record range | _(depends on loaded data)_ |
| `Sample Year End` | Last year of the sampled climate-record range | _(depends on loaded data)_ |
| `Sample Member Start` | First ensemble-forecast member included in the sample | _(depends on loaded data)_ |
| `Sample Member End` | Last ensemble-forecast member included in the sample | _(depends on loaded data)_ |
| `Sample Station Start` | First observed-weather station included in the sample | _(depends on loaded data)_ |
| `Sample Station End` | Last observed-weather station included in the sample | _(depends on loaded data)_ |
| `Climate Based Solar Forecast` | 0 = off, 1 = use climate data for the solar forecast | 0 to 1 |
| `Climate Based Weather Forecast` | 0 = linear, 1 = average, 2 = sky-based air-temperature/humidity forecast | 0 to 2 |
| `Temporal Filter Setting` | 0 = hourly, 1 = daily data filtering | 0 to 1 |
| `Ensemble Observation Max Days` | Maximum number of days considered for forecast/observed data | 0 to 31 |
| `Trend periodHours` | Length of the trend period, in hours | 1 to 384 |
| `Weighted equal trend` | -1/0/1 - how samples are weighted when computing the trend | -1 to 1 |

### Location

| Command | What it sets | Range |
|---|---|---|
| `Location Latitude` | Project location's latitude (also updates the selected weather station) | -85 to 85 |
| `Location Longitude` | Project location's longitude (also updates the selected weather station) | -180 to 180 |

### Weather-station display

| Command | What it sets | Range |
|---|---|---|
| `Climate Typical Year Display Near` | Toggle: highlight the nearest EPW/TMY station on the map | 0 or 1 |
| `Climate Engineering Display Near` | Toggle: highlight the nearest Climate Engineering station on the map | 0 or 1 |
| `CLMREC Display Near` | Toggle: highlight the nearest Climate Archive station on the map | 0 or 1 |
| `NAEFS Forecast Display Near` | Toggle: highlight the nearest NAEFS Forecast point on the map | 0 or 1 |
| `SWOB Display Near` | Toggle: highlight the nearest Ensemble Observation station on the map | 0 or 1 |
| `Climate Typical Year Display All` | 0 = hide, 1 = show, 2 = show with labels - all EPW/TMY stations | 0 to 2 |
| `Climate Engineering Display All` | 0 = hide, 1 = show, 2 = show with labels - all Climate Engineering stations | 0 to 2 |
| `CLMREC Display All` | 0 = hide, 1 = show, 2 = show with labels - all Climate Archive stations | 0 to 2 |
| `NAEFS Forecast Display All` | 0 = hide, 1 = show, 2 = show with labels - all NAEFS Forecast points | 0 to 2 |
| `SWOB Display All` | 0 = hide, 1 = show, 2 = show with labels - all Ensemble Observation stations | 0 to 2 |

### Camera

| Command | What it sets | Range |
|---|---|---|
| `Current Camera Index` | Index of the active saved camera/viewport | _(depends on loaded data)_ |
| `Camera Clip Near` | Near clipping distance for the active camera | 0.01 to 100 |
| `Camera Clip Far` | Far clipping distance for the active camera | 1000 to 2000000000 |

### Selection tools (3D-select)

| Command | What it sets | Range |
|---|---|---|
| `Pivot Alignment X` | Selection's X alignment: -1 = min side, 0 = center, 1 = max side | -1 to 1 |
| `Pivot Alignment Y` | Selection's Y alignment: -1 = min side, 0 = center, 1 = max side | -1 to 1 |
| `Pivot Alignment Z` | Selection's Z alignment: -1 = min side, 0 = center, 1 = max side | -1 to 1 |
| `Position Selection` | Move the selection along the current move axis by this offset (relative to its previous value, like dragging the spinner) | -50.0 to 50.0 |
| `Position Vector Index` | Move axis used by 3D-select.position: 0 = X, 1 = Y, 2 = Z, 3 = all | 0 to 3 |
| `Rotation Selection` | Rotate the selection about the current rotate axis by this angle in degrees (relative to its previous value) | -180.0 to 180.0 |
| `Rotation Vector Index` | Rotate axis used by 3D-select.rotation: 0 = X, 1 = Y, 2 = Z | 0 to 2 |
| `Scale Selection` | Scale the selection about the current scale axis (relative to its previous value; each unit change doubles/halves the size) | -8.0 to 8.0 |
| `Scale Vector Index` | Scale axis used by 3D-select.scale: 0 = X, 1 = Y, 2 = Z, 3 = all | 0 to 3 |
| `Soft Selection Falloff Power` | Falloff power of soft (proportional) selection | 0.125 to 8.0 |
| `Soft Selection Falloff Radius` | Radius of influence of soft (proportional) selection | 0.01 to 100 |
| `Pivot Display Reference` | Toggle: show the reference pivot point | 0 or 1 |
| `Group Display Pivot` | Toggle: show the selected group's pivot point | 0 or 1 |
| `Group Display Box` | Toggle: draw the selected group's bounding box | 0 or 1 |
| `Group Display Edges` | Toggle: draw the selected group's edges | 0 or 1 |
| `Face Display Edges` | Toggle: draw edges of selected faces | 0 or 1 |
| `Face Display Vertex Selection` | Toggle: label selected faces with their vertex count | 0 or 1 |
| `Vertex Display Markers` | Toggle: draw selected vertices | 0 or 1 |
| `Polyline Display Vertices` | Toggle: draw vertices of selected polylines | 0 or 1 |
| `Polyline Display Vertex Selection` | Toggle: label selected polylines with their vertex count | 0 or 1 |
| `Solid Display Edges` | Toggle: draw edges of selected solids | 0 or 1 |
| `Section Display Edges` | Toggle: draw edges of selected sections | 0 or 1 |
| `Camera Display Frustum` | Toggle: draw camera outlines for the selection | 0 or 1 |
| `Model1DDisplay Bounds` | Toggle: draw edges of selected 1D models (trees, poles, etc.) | 0 or 1 |
| `Model2DDisplay Bounds` | Toggle: draw edges of selected 2D models | 0 or 1 |
| `Terrain Display Vertices` | Toggle: draw selected land points | 0 or 1 |
| `Create3D Display Edges` | Toggle: draw edges while creating new geometry | 0 or 1 |
| `Create3D Display Vertices` | Toggle: draw vertices while creating new geometry | 0 or 1 |
| `Create3D Display Normals` | Toggle: draw normals while creating new geometry | 0 or 1 |

### New-object defaults (3D-create)

| Command | What it sets | Range |
|---|---|---|
| `Default Layer` | Default layer assigned to new objects | 0 to 16 |
| `Default Material` | Default material index for new objects (-1 = none) | -1 to 8 |
| `Default Visibility` | Default visibility (-1/0/1) assigned to new faces | -1 to 1 |
| `Creator Weight` | Default weight/thickness assigned to new 1D model segments | -20 to 20 |
| `Default Tessellation` | Default tessellation level applied to new faces | 0 to 6 |
| `Create3D Display Tessellation` | Extra subdivision applied to material-0 faces only - see [Object creation](#object-creation) above - for smoother shading/export and more solar sample points per face | 0 to 4 |
| `Creator Snap Mode Index` | Toggle: snap new objects to the land surface/grid while placing them | 0 to 1 |
| `Creator Orientation` | Default orientation angle (degrees) for new objects | 0 to 360 |
| `Creator Volume` | Default target volume for new objects that size themselves by volume | 0 to 1000000000 |
| `Creator Height` | Default height for new objects (a negative value randomizes it) | -100.0 to 1000.0 |
| `Creator Length` | Default length for new objects (a negative value randomizes it) | -100.0 to 1000.0 |
| `Creator Width` | Default width for new objects (a negative value randomizes it) | -100.0 to 1000.0 |
| `Creator Cone Degree` | Default number of sides for new cones | 3 to 36 |
| `Creator Cylinder Degree` | Default number of sides for new cylinders | 3 to 36 |
| `Creator Sphere Degree` | Default subdivision level for new spheres | 0 to 5 |
| `Creator Polygon Degree` | Default number of sides for new polygon-based objects | 3 to 36 |
| `Creator Uniform Superellipsoid Power` | Default exponent applied to all three axes of new superellipsoid-style objects (cushions, superspheres, ...) | _(depends on loaded data)_ |
| `Creator Superellipsoid Power X` | Default X-axis exponent for new superellipsoid-style objects | _(depends on loaded data)_ |
| `Creator Superellipsoid Power Y` | Default Y-axis exponent for new superellipsoid-style objects | _(depends on loaded data)_ |
| `Creator Superellipsoid Power Z` | Default Z-axis exponent for new superellipsoid-style objects | _(depends on loaded data)_ |
| `Creator Model1D Type Index` | Default sub-type for the current creation tool | 0 to 0 |
| `Creator Parametric Type Index` | Default parametric-object variant (1-30, 7 is Torus, 18 is Seashell, 19 is Torus Knot, 20 is Supertoroid, 21 is Enneper Surface, 22 is Double Cone, 23 is Rounded Barrel, 24 is Pinched Hourglass, 25 is Twisted Paraboloid, 26 is Morphing Superellipse Volcano, 27 is Quartic Double Saddle, 28 is Product-Sine Ripple, 29 is Lissajous Pillow, 30 is Four-Spike Crater) used by the Parametric creation tools | 1 to 30 |
| `Creator Parametric Steps U` | Default u-direction grid resolution (segment count), shared across every parametric-object variant | 3 to 120 |
| `Creator Parametric Steps V` | Default v-direction grid resolution (segment count), shared across every parametric-object variant | 3 to 120 |
| `Creator Torus Outer Radius` | Default ring outer (farthest-from-center) radius for new Torus parametric objects - replaces the old minor:major tube ratio | 0.01 to 10 |
| `Creator Torus Inner Radius` | Default ring inner (hole-edge) radius for new Torus parametric objects - 0 is a valid "horn torus" (hole closed to a point) | 0 to 9.9 |
| `Creator Paraboloid Dome Depth Scale` | Default apex-to-rim depth scale for new Paraboloid Dome parametric objects | 0.1 to 10 |
| `Creator Hyperboloid Height Scale` | Default height scale for new Hyperboloid of Revolution parametric objects | 0.1 to 10 |
| `Creator Helicoid Turns` | Default number of full turns for new Helicoid parametric objects | 0.5 to 10 |
| `Creator Catenoid Height Scale` | Default height scale for new Catenoid parametric objects (independent of Creator Hyperboloid Height Scale) | 0.1 to 10 |
| `Creator Tractricoid T Max` | Default t-max for new Tractricoid parametric objects | 0.1 to 10 |
| `Creator Scherk Half Width` | Default domain half-width for new Scherk's Surface parametric objects | 0.05 to 1.5 |
| `Creator Dini T Max` | Default t-max for new Dini's Surface parametric objects (independent of Creator Tractricoid T Max) | 0.1 to 10 |
| `Creator Dini Twist Pitch` | Default twist pitch for new Dini's Surface parametric objects | 0 to 2 |
| `Creator Seashell Turns` | Default spiral turn count for new Seashell parametric objects | 0.5 to 10 |
| `Creator Seashell Growth` | Default log-spiral growth curvature for new Seashell parametric objects - no longer tied to final size (see the outer/inner radius pair below), purely how convex the ramp from the pointed apex up to the full-size opening is | 1.01 to 10 |
| `Creator Seashell Height Scale` | Default height scale for new Seashell parametric objects, scaled by the same 0 (apex) .. 1 (opening) ramp as the radii below | 0 to 3 |
| `Creator Seashell Outer Radius` | Default ring outer (farthest-from-center) radius at the spiral's own outermost coil (the opening) for new Seashell parametric objects - ramps down to 0 at the apex; replaces the old tube:centerline ratio | 0.01 to 10 |
| `Creator Seashell Inner Radius` | Default ring inner (hole-edge) radius at the outermost coil for new Seashell parametric objects - ramps down to 0 at the apex together with Creator Seashell Outer Radius | 0 to 9.9 |
| `Creator Dome Frequency` | Default cosine frequency for new Dome Surface parametric objects | 0.1 to 5 |
| `Creator Egg Crate Amplitude` | Default bump/dip height amplitude for new Egg-Crate Surface parametric objects | 0 to 5 |
| `Creator Monkey Saddle Coefficient` | Default u\*v^2 term coefficient for new Monkey Saddle parametric objects | 0 to 10 |
| `Creator Conoid Line Y` | Default straight rail y-position for new Conoid parametric objects (independent of Creator Conoid Arch Y) | -10 to 10 |
| `Creator Conoid Arch Y` | Default vertical arch y-position for new Conoid parametric objects (independent of Creator Conoid Line Y) | -10 to 10 |
| `Creator Torus Knot P` | Default main-axis (toroidal) winding count for new Torus Knot parametric objects - (p, q)=(2, 3) is the classic trefoil knot | 1 to 12 |
| `Creator Torus Knot Q` | Default hole (poloidal) winding count for new Torus Knot parametric objects | 1 to 12 |
| `Creator Torus Knot Outer Radius` | Default centerline-path outer (farthest-from-center) radius for new Torus Knot parametric objects - same role as Creator Torus Outer Radius, applied to the knot's own path rather than the rendered tube | 0.01 to 10 |
| `Creator Torus Knot Inner Radius` | Default centerline-path inner (closest-to-center) radius for new Torus Knot parametric objects | 0 to 9.9 |
| `Creator Torus Knot Tube Radius` | Default solid strand thickness for new Torus Knot parametric objects, independent of the path's own outer/inner radius pair | 0.01 to 5 |
| `Creator Supertoroid Outer Radius` | Default ring outer (farthest-from-center) radius for new Supertoroid parametric objects - same role as Creator Torus Outer Radius | 0.01 to 10 |
| `Creator Supertoroid Inner Radius` | Default ring inner (hole-edge) radius for new Supertoroid parametric objects - same role as Creator Torus Inner Radius | 0 to 9.9 |
| `Creator Supertoroid Tube Roundness` | Default superellipse roundness exponent for the tube (minor) cross-section of new Supertoroid parametric objects - 1 is a plain circle (ordinary Torus), below 1 squares the tube off, above 1 pinches it toward a 4-pointed star | 0.05 to 10 |
| `Creator Supertoroid Ring Roundness` | Default superellipse roundness exponent for the ring (major) footprint of new Supertoroid parametric objects, independent of Creator Supertoroid Tube Roundness | 0.05 to 10 |
| `Creator Enneper Extent` | Default parameter-domain extent for new Enneper Surface parametric objects - how far the classic unbounded Enneper-Weierstrass parameters run before folding into the surface's own self-intersecting ruffles | 0.01 to 5 |
| `Creator Person Type Index` | Default person model variant used when adding people | _(depends on loaded data)_ |
| `Creator Plant Type Index` | Default tree/plant model variant used when adding 1D-trees | _(depends on loaded data)_ |
| `Creator Model1D Seed` | Default random seed for new fractal trees/materials (-1 = random each time) | -1 to 32767 |
| `Creator Model1D Branch Ratio` | Default branch-length ratio for new fractal trees | 0.05 to 1 |
| `Creator Model1D Branch Tilt` | Default branch tilt angle (degrees) for new fractal trees | 0 to 360 |
| `Creator Model1D Branch Twist` | Default branch twist angle (degrees) for new fractal trees | 0 to 360 |
| `Creator Model1D Degree Max` | Default maximum branching degree for new fractal trees | 0 to 12 |
| `Creator Model1D Leaf Size` | Default leaf size for new fractal trees | 0 to 1 |
| `Creator Model1D Tree Base` | Default trunk base radius for new fractal trees | 0 to 4 |
| `Creator Model1D Trunk Size` | Default trunk size for new fractal trees | 0 to 10 |
| `Creator Closed` | Default open/closed state (0/1) for new extruded/mesh geometry | 0 to 1 |

### Modify tools (3D-modify)

| Command | What it sets | Range |
|---|---|---|
| `Modifier Offset Amount` | Distance used by the vertex-offset tools (above/below/expand/shrink) | 0 to 25 |
| `Modifier Opening Area` | Target area for newly inserted openings (windows/doors) | 0 to 1 |
| `Modifier Opening Depth` | Depth (inset/outset) of newly inserted openings | -10 to 10 |
| `Modifier Opening Deviation` | Allowed random deviation applied to inserted openings | 0 to 1 |
| `Modifier Tessellate Rows` | Number of rows used by the row/column tessellation tool | 1 to 100 |
| `Modifier Tessellate Columns` | Number of columns used by the row/column tessellation tool | 1 to 100 |
| `Modifier Corrugate Bump Amount` | How far `Corrugate Selected Faces` bumps each non-hub vertex out along its own averaged normal, as a fraction of that vertex's own local quad size (not a world-unit offset, so it stays sane at any model scale) | -2 to 2 |
| `Tile Edge Size` | Shared edge length used by the Square/Hexagon/Equilateral Tiling tools | 0.01 to 25 |
| `Tile Rotation` | Rotation (degrees), on top of the default alignment to the face's own first edge, used by every Tiling tool | -360 to 360 |
| `Tile Star Spike Angle` | Shape-relative star-notch angle (degrees above each tile shape's own self-intersection floor) used by every Tiling tool; 0 (the default) disables the star transform, a positive value stars each tile with spikes at its own corners and notches pulled in near each edge's midpoint, a negative value flips that - spikes at each edge's own midpoint, notches pulled in at the tile's own corners - with the same magnitude giving the same sharpness either way | -170 to 170 |
| `Modifier Weld Threshold` | Maximum distance between vertices for the weld tools to merge them | 0 to 10 |
| `Modifier Relax Amount` | How strongly `Relax Selected Vertices` pulls each vertex toward its neighbors' average position (0 = no change, 1 = fully snaps) | 0 to 1 |
| `Modifier Skew XY` | Shear factor for `Skew Selected Vertices`: offsets X per 1m of Y from the selection's bounding-box center | -5 to 5 |
| `Modifier Skew XZ` | Shear factor for `Skew Selected Vertices`: offsets X per 1m of Z from the selection's bounding-box center | -5 to 5 |
| `Modifier Skew YZ` | Shear factor for `Skew Selected Vertices`: offsets Y per 1m of Z from the selection's bounding-box center | -5 to 5 |
| `Modifier Twist X` | Rotation (degrees) around X per 1m of X offset from the selection's bounding-box center, used by `Twist Selected Vertices` | -360 to 360 |
| `Modifier Twist Y` | Rotation (degrees) around Y per 1m of Y offset from the selection's bounding-box center, used by `Twist Selected Vertices` | -360 to 360 |
| `Modifier Twist Z` | Rotation (degrees) around Z per 1m of Z offset from the selection's bounding-box center, used by `Twist Selected Vertices` | -360 to 360 |
| `Modifier Bend XY` | Circular-arc bend (degrees per meter) in X driven by Y offset from the selection's bounding-box center, used by `Bend Selected Vertices` | -360 to 360 |
| `Modifier Bend XZ` | Circular-arc bend (degrees per meter) in X driven by Z offset from the selection's bounding-box center, used by `Bend Selected Vertices` | -360 to 360 |
| `Modifier Bend YZ` | Circular-arc bend (degrees per meter) in Y driven by Z offset from the selection's bounding-box center, used by `Bend Selected Vertices` | -360 to 360 |
| `Modifier Passive Solar Touch Step` | Distance (meters) a harmful vertex is pulled in, opposite its own averaged face normal, per run of `Passive Solar Touch Selected Vertices` | 0 to 2 |
| `Modifier Passive Solar Touch Angle` | A vertex whose surrounding faces' normals diverge by more than this (not coplanar enough) is treated as an edge/corner and left untouched by `Passive Solar Touch Selected Vertices` | 0 to 90 |
| `Modifier Passive Solar Inset Depth` | In-plane distance (meters) `Passive Solar Inset` shrinks a harmful face inward from every edge - its own value, separate from `Modifier Inset Depth` | 0 to 25 |
| `Modifier Passive Solar Inset Step` | Distance (meters) `Passive Solar Inset` additionally recedes the new inner face, opposite the face's own normal, into the solid | 0 to 2 |

### Export defaults (3D-export)

| Command | What it sets | Range |
|---|---|---|
| `Exporter Scale` | Uniform scale factor applied to exported geometry | .001 to 1000 |
| `Exporter Double Sided` | Toggle: include back-facing faces when exporting | 0 or 1 |
| `Exporter Yaxis Up` | Toggle: swap the Z and Y axes on export (for tools that use Y-up) | 0 to 1 |
| `Exporter Maintain Polygons` | Toggle: export polylines as connected poly-to-poly geometry | 0 to 1 |
| `Exporter Material Library` | Toggle: write a companion material-library file on export | 0 or 1 |
| `Exporter ColorScale Resolution` | Number of colour steps used when exporting palette-based (impact/solar) shading | 32 to 2048 |
| `Exporter Precision Vertex` | Number of decimal places kept for exported vertex coordinates | 0 to 6 |
| `Exporter Precision Vertex Texture` | Number of decimal places kept for exported texture coordinates | 0 to 6 |

### Land

| Command | What it sets | Range |
|---|---|---|
| `Terrain Display Surface` | Toggle: show the land surface | 0 or 1 |
| `Terrain Display Texture` | Toggle: show the land texture (aerial imagery) | 0 or 1 |
| `Terrain Display Points` | Toggle: show land survey points | 0 or 1 |
| `Terrain Display Depth` | Toggle: shade the land by elevation/depth | 0 or 1 |
| `Terrain Display Tessellation` | Tessellation-display mode for the land surface | 0 to 4 |
| `Terrain Load Mesh` | Toggle: (re)load the land mesh from its topography source | 0 or 1 |
| `Terrain Load Textures` | Toggle: (re)load the land texture images | 0 or 1 |
| `Terrain Skip Start` | First row/column of the land grid to skip (for coarser previews) | _(depends on loaded data)_ |
| `Terrain Skip End` | Last row/column of the land grid to skip | _(depends on loaded data)_ |
| `Terrain ColorScale Index` | Colour-scale index used for land elevation shading | _(depends on loaded data)_ |
| `Terrain ColorScale Direction` | Colour-scale direction (-2..2) for land elevation shading | -2 to 2 |
| `Terrain ColorScale Factor` | Colour-scale multiplier for land elevation shading | 0.001 to 0.5 |
| `Faces Area ColorScale Index` | Colour-scale index for face-area shading | _(depends on loaded data)_ |
| `Faces Area ColorScale Direction` | Colour-scale direction for face-area shading | -2 to 2 |
| `Faces Area ColorScale Factor` | Colour-scale multiplier for face-area shading | 0.0001 to 64 |
| `Faces Phase Ratio ColorScale Index` | Colour-scale index for face-phase-ratio shading | _(depends on loaded data)_ |
| `Faces Phase Ratio ColorScale Direction` | Colour-scale direction for face-phase-ratio shading | -2 to 2 |
| `Faces Phase Ratio ColorScale Factor` | Colour-scale multiplier for face-phase-ratio shading | 0.01 to 16 |

### Sky, sun, moon and atmosphere

| Command | What it sets | Range |
|---|---|---|
| `Sky Scenario Setting` | 1-4: sky rendering mode (clear/overcast/etc.) | 1 to 4 |
| `Sky3D Radius` | Radius of the sky dome | 1 to 4000000 |
| `Sky3D Display Tessellation` | Tessellation-display mode for the sky dome | 0 to 4 |
| `Sky3D Display Surface` | Toggle: show the sky dome surface | 0 or 1 |
| `Sun3D Display Surface` | Toggle: show the sun disc | 0 or 1 |
| `Sun3D Display Texture` | Toggle: show the sun texture | 0 or 1 |
| `Sun3D Display Path` | Toggle: show the sun's daily path | 0 or 1 |
| `Sun3D Display Pattern` | Toggle: show the sun's annual pattern (analemma) | 0 or 1 |
| `Sun3D fitInSkyDome` | Toggle: scale the sun path/pattern to fit inside the sky dome | 0 or 1 |
| `Moon3D Display Surface` | Toggle: show the moon | 0 or 1 |
| `Moon3D Display Texture` | Toggle: show the moon texture | 0 or 1 |
| `Moon3D fitInSkyDome` | Toggle: scale the moon to fit inside the sky dome | 0 or 1 |
| `Tropo3D Display Surface` | Toggle: show the troposphere layer | 0 or 1 |
| `Tropo3D Display Texture` | Toggle: show the troposphere texture | 0 or 1 |
| `Earth3D Display Surface` | Toggle: show the Earth globe surface | 0 or 1 |
| `Earth3D Display Texture` | Toggle: show the Earth globe texture | 0 or 1 |
| `Earth3D Level Of Detail` | Level of detail (tile resolution) used for the Earth globe texture | 0.0625 to 16 |
| `Celestial Magnification` | Visual size multiplier for the sun/moon/planets | 1 to 64 |

The Moon's simulated position (and phase) is anchored to a real,
documented New Moon (2000-01-06, 18:13:42 UTC) so it now tracks where
the real Moon actually is, rather than drifting by an arbitrary offset
as it previously did. This is still a simplified model, not a precise
ephemeris, so small (roughly degree-scale) differences from a full
astronomical calculation remain expected.

### Shading colour palettes

| Command | What it sets | Range |
|---|---|---|
| `Study Active ColorScale Index` | Colour-scale index for active-surface impact shading | _(depends on loaded data)_ |
| `Study Active ColorScale Direction` | Colour-scale direction for active-surface impact shading | -2 to 2 |
| `Study Active ColorScale Factor` | Colour-scale multiplier for active-surface impact shading | 0.125 to 8 |
| `Study Passive ColorScale Index` | Colour-scale index for passive-surface impact shading | _(depends on loaded data)_ |
| `Study Passive ColorScale Direction` | Colour-scale direction for passive-surface impact shading | -2 to 2 |
| `Study Passive ColorScale Factor` | Colour-scale multiplier for passive-surface impact shading | 0.125 to 8 |
| `Statistical Ranges ColorScale Index` | Colour-scale index for sorted-value shading | _(depends on loaded data)_ |
| `Statistical Ranges ColorScale Direction` | Colour-scale direction for sorted-value shading | -2 to 2 |
| `Statistical Ranges ColorScale Factor` | Colour-scale multiplier for sorted-value shading | 0.125 to 8 |
| `Probabilities ColorScale Index` | Colour-scale index for probability shading | _(depends on loaded data)_ |
| `Probabilities ColorScale Direction` | Colour-scale direction for probability shading | -2 to 2 |
| `Probabilities ColorScale Factor` | Colour-scale multiplier for probability shading | 0.125 to 8 |
| `Faces Active ColorScale Index` | Colour-scale index for face shading, active side | _(depends on loaded data)_ |
| `Faces Active ColorScale Direction` | Colour-scale direction for face shading, active side | -2 to 2 |
| `Faces Active ColorScale Factor` | Colour-scale multiplier for face shading, active side | 0.125 to 8 |
| `Faces Passive ColorScale Index` | Colour-scale index for face shading, passive side | _(depends on loaded data)_ |
| `Faces Passive ColorScale Direction` | Colour-scale direction for face shading, passive side | -2 to 2 |
| `Faces Passive ColorScale Factor` | Colour-scale multiplier for face shading, passive side | 0.125 to 8 |
| `Solids ColorScale Index` | Colour-scale index for solid shading | _(depends on loaded data)_ |
| `Solids ColorScale Direction` | Colour-scale direction for solid shading | -2 to 2 |
| `Solids ColorScale Factor` | Colour-scale multiplier for solid shading | 0.0001 to 64 |
| `Sky3D Active ColorScale Index` | Colour-scale index for the sky dome, active-side shading | _(depends on loaded data)_ |
| `Sky3D Active ColorScale Direction` | Colour-scale direction for the sky dome, active-side shading | -2 to 2 |
| `Sky3D Active ColorScale Factor` | Colour-scale multiplier for the sky dome, active-side shading | 0.125 to 8 |
| `Sky3D Passive ColorScale Index` | Colour-scale index for the sky dome, passive-side shading | _(depends on loaded data)_ |
| `Sky3D Passive ColorScale Direction` | Colour-scale direction for the sky dome, passive-side shading | -2 to 2 |
| `Sky3D Passive ColorScale Factor` | Colour-scale multiplier for the sky dome, passive-side shading | 0.125 to 8 |
| `Sun3D Active ColorScale Index` | Colour-scale index for the sun path, active-side shading | _(depends on loaded data)_ |
| `Sun3D Active ColorScale Direction` | Colour-scale direction for the sun path, active-side shading | -2 to 2 |
| `Sun3D Active ColorScale Factor` | Colour-scale multiplier for the sun path, active-side shading | 0.125 to 8 |
| `Sun3D Passive ColorScale Index` | Colour-scale index for the sun path, passive-side shading | _(depends on loaded data)_ |
| `Sun3D Passive ColorScale Direction` | Colour-scale direction for the sun path, passive-side shading | -2 to 2 |
| `Sun3D Passive ColorScale Factor` | Colour-scale multiplier for the sun path, passive-side shading | 0.125 to 8 |
| `WindFlows ColorScale Index` | Colour-scale index for wind-flow shading | _(depends on loaded data)_ |
| `WindFlows ColorScale Direction` | Colour-scale direction for wind-flow shading | -2 to 2 |
| `WindFlows ColorScale Factor` | Colour-scale multiplier for wind-flow shading | 0.01 to 1.0 |

### Solid and solar impact analysis

| Command | What it sets | Range |
|---|---|---|
| `Current Data Source` | Which loaded data source the impact analysis is computed from | _(depends on loaded data)_ |
| `Impact Layer Index` | Which impact statistic is shown: minimum, median, or maximum | 0 to 8 |
| `Impact Display Day` | Which day (within the plotted range) is currently shown | _(depends on loaded data)_ |
| `SolidImpacts sectionType` | Whether a solid-impact analysis section is active | 0 to 1 |
| `SolarImpacts sectionType` | Whether a solar-impact analysis section is active | 0 to 1 |
| `Solid Impacts Grade` | Ground slope/grade used for solid-impact analysis | 0.0001 to 64.0 |
| `Solid Impacts Power` | Exponent applied when weighting solid-impact results | 0.0001 to 64.0 |
| `Solid Impacts Process Sub Divisions` | Number of subdivisions used when processing solid impacts | 0 to 3 |
| `Solid Impacts Position Step` | Step size used when stepping through impact-analysis positions | 5 to 80 |
| `Solid Impacts RotX` | Rotation of the current impact-analysis section | -360 to 360 |
| `Solid Impacts SizeX` | Width (along local X) of the current impact-analysis section | 0.125 to 3200 |
| `Solid Impacts SizeY` | Height (along local Y) of the current impact-analysis section | 0.125 to 3200 |
| `Solid Impacts X` | X offset of the current impact-analysis section | -10000 to 10000 |
| `Solid Impacts Y` | Y offset of the current impact-analysis section | -10000 to 10000 |
| `Solid Impacts Z` | Z offset (elevation) of the current impact-analysis section | -1000 to 1000 |
| `Solid Impacts Wind Speed` | Wind speed (m/s) used for wind-impact analysis | 1 to 16 |
| `Solid Impacts Wind Direction` | Wind direction (degrees) used for wind-impact analysis | 0 to 360 |
| `SolidImpacts Display Points` | Toggle: show solid-impact analysis points | 0 or 1 |
| `Solid Impacts Display Lines` | Toggle: show solid-impact analysis lines | 0 or 1 |
| `SolidImpacts Display Image` | Toggle: show the rendered solid-impact image | 0 or 1 |
| `SolarImpacts Display Image` | Toggle: show the rendered solar-impact image | 0 or 1 |
| `Probability Width Interval` | Bucket size (hours) used when computing probability distributions | 1 to 24 |
| `Probability Height Interval` | Number of buckets used when computing probability distributions | 2 to 32 |
| `Show Raw Lines` | Toggle: include raw data in the plotted graph | 0 or 1 |
| `Show Probabilities` | Toggle: include probability curves in the plotted graph | 0 or 1 |
| `Show Statistical Ranges` | Toggle: include the sorted-value curve in the plotted graph | 0 or 1 |
| `Show Statistics` | Toggle: include summary statistics in the plotted graph | 0 or 1 |
| `Raw Lines Exporter` | Toggle: also export the raw data as an ASCII text file | 0 or 1 |
| `Probabilities Exporter` | Toggle: also export the probability data as an ASCII text file | 0 or 1 |
| `Normal Lines Exporter` | Toggle: also export the summary statistics as an ASCII text file | 0 or 1 |
| `Record Solar Analysis in JPG` | Toggle: save each solar-analysis frame as a JPG | 0 to 1 |
| `Record Solid Impact in JPG` | Toggle: save each solid-impact frame as a JPG | 0 to 1 |
| `Record Solid Impact In PDF` | Toggle: save each solid-impact frame as a PDF | 0 to 1 |
| `Plot Layout Index` | Layout preset used for the multi-panel diagram view (-3: project schedule/Gantt plot; -2/-1: YC-book-style annual cycle diagram; 0-8: weather/impact layouts) | -3 to 8 |

### Wind roses and wind flow

| Command | What it sets | Range |
|---|---|---|
| `WindRoses Display Image` | Toggle: show the rendered wind-rose image | 0 or 1 |
| `Wind Roses Plane Size` | Display scale of the wind-rose diagram | 50 to 3200 |
| `Wind Roses Image Resolution` | Pixel resolution used when rendering the wind-rose image | 200 to 600 |
| `Opacity Percentage` | Opacity scale used when drawing the wind-rose diagram | 1 to 100 |
| `WindFlows Display All` | Toggle: show all wind-flow lines | 0 or 1 |

### Other Display  toggles

| Command | What it sets | Range |
|---|---|---|
| `Faces Display All` | Toggle: show all faces | 0 or 1 |
| `Solids Display All` | Toggle: show all solids | 0 or 1 |
| `Model1Ds Display All` | Toggle: show all 1D models (trees, poles, etc.) | 0 or 1 |
| `Model1Ds Display Leaves` | Toggle: show leaves on 1D tree models | 0 or 1 |
| `Model2Ds Display All` | Toggle: show all 2D models | 0 or 1 |
| `Polylines Display All` | Toggle: show all polylines | 0 or 1 |
| `Sections Display All` | Toggle: show all sections | 0 or 1 |
| `Cameras Display All` | Toggle: show all saved cameras | 0 or 1 |

### Miscellaneous

| Command | What it sets | Range |
|---|---|---|
| `World Scale` | Overall display scale applied to placed objects | 0.0000001 to 1000000 |
| `Face To Section Lift` | How far a face-converted section is lifted off its source face's plane | 0 to 10 |
| `Interpolation Weight` | Weight applied when interpolating between data points | 0 to 5 |
| `Develop Layer Angle Inclination` | Inclination angle (degrees) used for solid-impact analysis | 0 to 90 |
| `Develop Layer Angle Orientation` | Orientation angle (degrees) used for solid-impact analysis | 0 to 360 |
| `Vertical Unit Scale` | Selected solid's impact-analysis scale factor | 0.0001 to 10000 |
| `Add To Last Group` | Toggle: add newly created objects to the most recently used group | 0 or 1 |

### Developer/debug

| Command | What it sets | Range |
|---|---|---|
| `Develop Layer Option` | (developer/debug option) | 0 to 11 |
| `Develop Layer Interval` | (developer/debug option) | 0 to 3 |

------------------------------------------------------------------------

## Other menu commands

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
and the other [object creation](#object-creation) commands do.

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
of straight segments (see [Polyline, Arc and Spline creation](#polyline-arc-and-spline-creation)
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
tab (see the main [README.md](../README.md#properties-editing-an-objects-own-typed-fields)).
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
    [Selection and editing](#selection-and-editing) above for why
    `Select faces last` alone can't do this for a multi-face object)

### Deleting

-   `Delete All`, `Delete All Cameras`, `Delete All Faces`,
    `Delete All Groups`, `Delete All Model1Ds`, `Delete All Model2Ds`,
    `Delete All Polylines`, `Delete All Sections`, `Delete All Solids`
-   `Delete Selection`, `Delete Selection Isolated Vertices`
-   `Delete Scene Empty Groups`, `Delete Scene Isolated Vertices`

### Schedule

The `Schedule` top-menu tab (`^Schedule`, alt key `J`, placed just
before `%`) groups every command that acts on the Schedule tab's
own WBS/Activity/Link tree (see the main
[README.md](../README.md)'s own Schedule section for what that tree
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
    [Undo and redo](#undo-and-redo) above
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

Additional aliases and variants beyond the [camera control](#camera-control)
and [views](#views) commands above - each switches to a mouse-drag tool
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

Single-axis variants of the [`MOVE`](#selection-and-editing)/`ROTATE`/`SCALE`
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
under [Shading and rendering](#shading-and-rendering) above)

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
    [README.md](../README.md#properties-editing-an-objects-own-typed-fields))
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
