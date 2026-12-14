# Core commands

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
    `Groups >> Faces` (see [Groups](other-menu-commands.md#groups) below) instead:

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
[Settings rollout panel](../../README.md#settings-rollout-panel) in the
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
[New-object defaults](spinner-and-toggle-commands.md#new-object-defaults-3d-create) below), 0-4, higher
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

    | `n` | Shape | Shape-specific inline param(s) (same key works as a one-off override here, or globally via the matching `Creator ...` command listed under [New-object defaults](spinner-and-toggle-commands.md#new-object-defaults-3d-create)) |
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
    [Schedule](schedule.md#schedule) below

------------------------------------------------------------------------

