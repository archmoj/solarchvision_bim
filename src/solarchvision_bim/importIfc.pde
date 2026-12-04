// Minimal, dependency-free parser/importer for a STEP (ISO-10303-21)
// ".ifc" file - the plain-text exchange format BIM software (Revit,
// ArchiCAD, Blender BIM, ...) writes when a user exports "IFC".
//
// Unlike importObj.pde, which only ever sees raw triangles
// (most OBJ exporters triangulate everything on the way out), IFC's own
// geometry is genuinely n-gon: a wall face is a quad, not two triangles
// glued together. So every face found here is built as one n-gon - the
// same point-list-to-single-face shape Create3D.add_Mesh() (the routine
// behind the "Mesh"/"Mesh2".."Mesh6" command-line commands) builds for a
// single call - so a quad wall panel stays one 4-sided face instead of
// being split into two triangles. See ifcEmitFace()'s own comment for
// why the point/face data this builds is queued and bulk-flushed into
// allPoints/allFaces rather than calling Create3D.add_Mesh(), or even
// allPoints.create()/allFaces.create(), directly.
//
// Supported geometry (a practical subset, not the full EXPRESS schema):
//   - IfcFacetedBrep / IfcShellBasedSurfaceModel: (Open|Closed)Shell ->
//     IfcFace -> IfcFaceOuterBound -> IfcPolyLoop -> IfcCartesianPoint.
//     This is IFC2X3's and IFC4's most common straight-edged B-rep path.
//   - IfcPolygonalFaceSet / IfcTriangulatedFaceSet / IfcTriangulatedIrregularNetwork
//     (IFC4 tessellated geometry - the last one's a TIN, the usual
//     shape of a site's own topography/terrain surface) backed by a
//     shared IfcCartesianPointList3D.
//   - IfcExtrudedAreaSolid over IfcRectangleProfileDef or
//     IfcArbitraryClosedProfileDef(IfcPolyline or IfcIndexedPolyCurve) -
//     very common for walls, slabs, roofs and curtain-wall panels
//     modelled parametrically instead of as an explicit Brep.
//     IfcIndexedPolyCurve - a shared point list plus an OPTIONAL
//     Segments list of straight/arc runs through it - is read as a
//     straight-edged profile when Segments is omitted (an implicit
//     polyline through every point in order; the overwhelmingly common
//     case checked against a real export) or made up entirely of
//     IfcLineIndex segments; an IfcArcIndex segment (an actual circular
//     arc) still isn't evaluated, same as any other curved profile. See
//     ifcIndexedPolyCurvePoints() below. Each side panel is built as a
//     single 4-point face (the same shape Create3D.add_Mesh4()/"Mesh4"
//     would build by hand), plus two n-gon end caps.
//   - IfcLocalPlacement chains (including IfcAxis2Placement3D's
//     Axis/RefDirection) are walked and composed into one world
//     placement per product.
//   - IfcWindow is always drawn with materials.pde's translucent "glass"
//     material (9), independently of whatever m was passed in - see
//     ifcGlassProductTypes below. Every other product's own associated
//     IfcMaterial (IfcRelAssociatesMaterial, by way of
//     IfcMaterialLayerSetUsage, IfcMaterialProfileSetUsage,
//     IfcMaterialConstituentSet or a plain IfcMaterial) is read and its
//     name matched, keyword-style, against materials.pde's concrete/
//     steel/timber/masonry/insulation/MEP/earth colors (the
//     IFC_MATERIAL_* constants below); a product with no match falls
//     back to m/the normal 1-8 cycle, same as before this existed.
//   - Every length read from the file (point/direction coordinates,
//     profile dimensions, extrusion depth) is converted into metres
//     using the project's own declared length unit
//     (IfcProject.UnitsInContext), so a file authored in millimetres,
//     centimetres, feet, inches, etc. still imports at the right real-
//     world scale - see ifcDetectLengthUnitScale() below. A file with no
//     declared length unit at all is read as-is, assumed already metric.
//   - IfcSite imports its own topography/terrain surface, if it has one,
//     the same way as any other product - unlike IfcProject/IfcBuilding/
//     IfcBuildingStorey, it's not excluded just for being a spatial-
//     structure type (see ifcNonGeometryProductTypes below). It also
//     defaults to IFC_MATERIAL_EARTH when the file names no material for
//     it (see ifcTopographyProductTypes below) - geometry is imported as
//     ordinary Faces, the same as a wall or slab, not resampled onto the
//     app's own regular-grid Terrain.Mesh.
//   - A product whose Name or ObjectType names it as a tree (IFC has no
//     single dedicated entity for one) is placed as one of the app's own
//     native 2D billboard trees (allModel2Ds, "Add 2D-Trees on Land"'s
//     own kind) at that product's placement origin, with a height
//     parsed from that same Name/ObjectType text when one is written
//     there (e.g. "Tree - Deciduous - Generic : 30'"), or a fixed
//     default otherwise - rather than importing whatever (often just a
//     low-detail box or cylinder) geometry the product itself carries.
//     See ifcLooksLikeATree() below.
//   - A human/entourage/scale-figure reference model - IfcActor, an
//     IfcBuildingElementProxy with ObjectType "Human"/"Entourage"/
//     "Scale Figure", a Name/ObjectType word match, an Archvision RPC
//     ("Rich Photorealistic Content") human figure - Name/ObjectType
//     "RPC Male:..."/"RPC Female:...", a common Revit entourage plugin
//     - or a product on an IfcPresentationLayerAssignment named
//     A-PROP-HUMN/A-PROP-ENTS (the AIA layer-naming standard) - is
//     placed the same way, as one of the app's own native 2D people
//     (allModel2Ds, "PEOPLE") at a fixed height (2.5), instead of
//     importing whatever detailed mesh it carries (typically through an
//     IfcMappedItem). See ifcLooksLikeAPerson() below.
//   - A PV panel, solar collector or solar hybrid panel - whether the
//     file models it as IfcSolarDevice (IFC4.3) or, like a tree, as a
//     generic product whose Name/ObjectType just says so - imports its
//     own real geometry as Faces, same as any other product, but always
//     with material 0 (IFC_MATERIAL_SOLAR; see that constant's own
//     comment), regardless of m or any material the file associates
//     with it. See ifcLooksLikeASolarDevice() below.
//   - A fixed sun-shading element - a louver, brise-soleil, shutter,
//     jalousie or awning - whether the file models it as
//     IfcShadingDevice (IFC4) or, like a tree, as a generic product
//     whose Name/ObjectType just says so, imports its own real geometry
//     as Faces, same as any other product, and is never excluded the
//     way furniture/small objects can be, regardless of
//     ifcImportFurniture: unlike most of what this importer treats
//     specially, a shading device's geometry is directly relevant to
//     this app's own purpose (it exists to cast a shadow), not just
//     cosmetic. Defaults to IFC_MATERIAL_STEEL (most are aluminum or
//     painted steel) only when the file names no material of its own -
//     see ifcLooksLikeAShadingDevice() below.
//   - A green roof, green wall or garden/lawn - again, no single
//     dedicated IFC entity for any of these, so caught the same way as
//     a tree, by a Name/ObjectType word match ("green", "garden",
//     "grass", "lawn", "vegetation") - imports its own real geometry as
//     Faces and defaults to IFC_MATERIAL_VEGETATION, a natural grass
//     green, when the file names no material for it. See
//     ifcLooksLikeVegetation() below.
//   - A floor (an IfcSlab whose PredefinedType is .FLOOR., or a
//     Name/ObjectType word match for files that don't set that
//     attribute) and an exposed structural member - IfcColumn, IfcBeam,
//     IfcMember - default to IFC_MATERIAL_CONCRETE when the file names
//     no material for them, since a coordination-stage model very often
//     doesn't have one assigned yet. See ifcStructuralProductTypes and
//     ifcLooksLikeAFloor() below.
//   - A swimming pool's own water surface - a Name/ObjectType word
//     match again ("pool", "pools", "swimming") - defaults to
//     IFC_MATERIAL_WATER, a translucent pool blue, when the file names
//     no material for it. A pool is commonly modeled as an IfcSpace (a
//     water volume) rather than a solid element, so this is the one
//     case besides a tree where a product is imported without needing
//     ifcLooksLikeImportableProduct()'s own Representation requirement
//     - see ifcLooksLikeAPool() below and its own use in
//     import_objects_IFC()'s product-collection loop.
//   - IfcSpace more generally - a room or zone's own volume - imports
//     its real geometry as Faces, same as any other product, while
//     ifcImportIndoorSpace or ifcImportOutdoorSpace (below, whichever
//     actually applies - see ifcSpaceIsExterior() below) is true,
//     interior's own default: always drawn as a faint,
//     mostly-transparent grey (IFC_MATERIAL_INDOOR_SPACE, material 8, or
//     IFC_MATERIAL_OUTDOOR_SPACE, material 10 and a little less
//     transparent, for one whose own PredefinedType is EXTERNAL),
//     regardless of m or any material the file associates with it, the
//     same unconditional way a window always draws as glass - a space
//     isn't real building fabric, so there's no real material for a
//     file-authored one to actually mean here. See ifcSpaceProductTypes
//     above and IFC_IMPORT_INDOOR_SPACE/IFC_IMPORT_OUTDOOR_SPACE below.
//     Counted in ifcImportSpaceCount (a pool included, indoor and
//     outdoor alike), surfaced in the post-import summary line the same
//     way ifcImportTreeCount/ifcImportPersonCount already are.
//   - IfcMappedItem - a "family/type" instance, the same shared geometry
//     reused, positioned and scaled differently at every place it's
//     used; commonly how a door, window or piece of furniture is
//     exported - resolves its MappingSource's own geometry through its
//     MappingTarget transform (see ifcCartesianTransformToFrame() and
//     ifcProcessMappedItem() below), assuming the IfcRepresentationMap's
//     own MappingOrigin is the identity placement; see that function's
//     own comment, and the limitation below, for the (uncommon) case
//     where that assumption doesn't hold.
//   - IfcBooleanResult/IfcBooleanClippingResult - typically how a door/
//     window opening is cut into a wall or slab - imports only
//     FirstOperand (almost always the wall/slab's own solid), not a
//     true boolean evaluation of the cut itself (see the limitation
//     below): the element still shows up as real geometry instead of
//     being skipped outright, just without its opening. Counted in
//     ifcImportUncutOpeningCount, separately from
//     ifcImportSkippedCount, since this is real, imported geometry,
//     not something left out of the import.
//   - Standalone line/arc/curve ("annotation") geometry - an
//     IfcPolyline, IfcCircle, IfcTrimmedCurve, IfcCompositeCurve or
//     IfcIndexedPolyCurve that's itself a representation item, rather
//     than a wall/slab/extrusion's own swept-area profile curve -
//     imports as one of this app's own native Polylines (straight
//     segments; an arc/circle is tessellated into short chords, not
//     drawn as a true circle) while ifcImportCurves is true - off by
//     default, since this is annotation, not building fabric. See
//     IFC_IMPORT_CURVES' own comment, and ifcCurveLocalPoints()'s own
//     comment for exactly which curve types/shapes are read this way.
//
// Known, deliberate limitations - noted here rather than silently
// guessed around, and surfaced to the person importing via the
// post-import summary line / ifcImportSkippedReasons:
//   - Inner face/profile boundaries ("holes" - IfcFaceBound,
//     IfcIndexedPolygonalFaceWithVoids) ARE cut out, via PolygonHoles'
//     own mergeHolesIntoOuterLoop() (see polygonHoles.pde) bridging each
//     hole into its own face's outer boundary - but only when a face's
//     own geometry already carries the hole explicitly, as a named
//     inner loop in the source file, the way a Tessellation body
//     usually does. This is NOT the same thing as evaluating a true
//     Boolean cut (see the next bullet): a wall whose only opening
//     geometry is an IfcBooleanClippingResult subtracting an
//     IfcOpeningElement's own solid still imports uncut, counted in
//     ifcImportUncutOpeningCount - there is no inner loop anywhere in
//     that representation for this to find and bridge.
//   - Curved edges/surfaces (IfcCircleProfileDef, IfcBSplineCurve,
//     IfcAdvancedBrep's curved faces, swept/revolved solids other than
//     a straight extrusion) are not evaluated; items that need them are
//     skipped and counted, not approximated.
//   - Boolean operations are not truly evaluated (see the bullet above):
//     computing a robust, general 3D solid difference is a serious
//     computational-geometry undertaking in its own right, well out of
//     scope for an importer like this one. Only the uncut FirstOperand
//     is imported, so a wall or slab with a window/door opening shows
//     up solid, without the opening cut out as a hole.
//   - Furniture (IfcFurnishingElement, IfcFurniture,
//     IfcSystemFurnitureElement), a sanitary/MEP-terminal fixture
//     (IfcFlowTerminal, IfcSanitaryTerminal - a toilet, sink, bathtub,
//     ...) and a Name/ObjectType-matched kitchen appliance or cabinet/
//     storage item isn't imported at all while ifcImportFurniture
//     (below) is false, its default - deliberate, not a gap, and
//     user-facing via the IFC import options dialog (see
//     ifcShowImportOptionsDialog() in fileSelected.pde); see
//     IFC_IMPORT_FURNITURE's own comment for more. The
//     same toggle also excludes a small (under
//     IFC_SMALL_OBJECT_MAX_DIMENSION on every axis) IfcBuildingElementProxy
//     - a book, a cup, a vase, other loose tabletop decor - while
//     leaving a larger one (an elevator, a parked-car entourage prop,
//     ...) alone, since that type is IFC's own catch-all and isn't
//     reliably "small" (or kitchen/cabinet-named) on its own; see that
//     constant's own and ifcApplianceOrCabinetNameWords's own comments
//     for how both were checked against a real export.
//   - An IfcMappedItem's IfcRepresentationMap.MappingOrigin is assumed
//     to be the identity placement rather than inverted and composed in
//     (see that bullet above) - true for the large majority of real-
//     world exporters, but a file whose MappingOrigin genuinely isn't
//     identity will see that block's instances offset by whatever that
//     placement was, not flagged or counted as skipped (there's no way
//     to tell from the result alone that this assumption didn't hold).
//   - A conversion-based length unit (e.g. 'foot', 'inch') is assumed
//     to be defined directly against the bare SI metre, rather than
//     having its own UnitComponent resolved recursively - true for the
//     large majority of real-world files. IfcDerivedUnit (a length unit
//     expressed as a formula over other units, rare in practice) isn't
//     resolved at all.
//   - Only the plain-text STEP exchange format is read - not ifcXML or
//     zipped ifcZIP.
//   - IfcOpeningElement and IfcVirtualElement are skipped on purpose
//     even when they carry geometry: they represent voids, not building
//     fabric. IfcSpace is different - see the room/zone-volume bullet
//     above and ifcImportIndoorSpace/ifcImportOutdoorSpace below: an
//     interior one is drawn (faintly) by default, not skipped, though
//     still not "building fabric" in the sense those other two mean -
//     an exterior one starts off skipped too, but for its own,
//     different reason (see IFC_IMPORT_OUTDOOR_SPACE's own comment).

// ---------------------------------------------------------------------
// One parsed STEP entity instance: "#id=TYPE(attr0,attr1,...);"
// ---------------------------------------------------------------------
class StepEntity {
  int id;
  String type; // always upper-cased
  String[] attrs; // raw, still-encoded attribute tokens (top-level split only)
}

// A right-handed orthonormal placement: world = origin + lx*xAxis +
// ly*yAxis + lz*zAxis. Mirrors what an IfcAxis2Placement3D establishes,
// and what composing an IfcLocalPlacement chain produces.
class IfcFrame {
  PVector origin, xAxis, yAxis, zAxis;
  IfcFrame (PVector o, PVector x, PVector y, PVector z) {
    origin = o; xAxis = x; yAxis = y; zAxis = z;
  }
  PVector toWorldPoint (float lx, float ly, float lz) {
    return PVector.add(origin, toWorldVector(lx, ly, lz));
  }
  PVector toWorldPoint (PVector local) {
    return toWorldPoint(local.x, local.y, local.z);
  }
  PVector toWorldVector (float lx, float ly, float lz) {
    PVector v = PVector.mult(xAxis, lx);
    v.add(PVector.mult(yAxis, ly));
    v.add(PVector.mult(zAxis, lz));
    return v;
  }
  PVector toWorldVector (PVector local) {
    return toWorldVector(local.x, local.y, local.z);
  }
}

IfcFrame ifcIdentityFrame () {
  return new IfcFrame(new PVector(0, 0, 0), new PVector(1, 0, 0), new PVector(0, 1, 0), new PVector(0, 0, 1));
}

IfcFrame ifcComposeFrame (IfcFrame parent, IfcFrame child) {
  return new IfcFrame(
    parent.toWorldPoint(child.origin),
    parent.toWorldVector(child.xAxis),
    parent.toWorldVector(child.yAxis),
    parent.toWorldVector(child.zAxis)
    );
}

// Product types that are intentionally never imported as geometry, even
// when they carry a Representation: spatial-structure containers (no
// building fabric of their own) and voids/program area (see the file
// header's "Known limitations"). IfcSite is deliberately NOT in this
// set - unlike IfcProject/IfcBuilding/IfcBuildingStorey, a real IFC
// site often does carry its own topography/terrain surface as its
// Representation (a toposurface, typically an IfcTriangulatedFaceSet
// or IfcTriangulatedIrregularNetwork - see
// ifcProcessRepresentationItem()); an IfcSite with no Representation at
// all is already skipped for the ordinary reason
// (ifcLooksLikeImportableProduct() requires one), so there's nothing
// extra to guard against by excluding the type outright.
HashSet<String> ifcNonGeometryProductTypes = new HashSet<String>(Arrays.asList(
  "IFCPROJECT", "IFCBUILDING", "IFCBUILDINGSTOREY",
  "IFCSPACE", "IFCOPENINGELEMENT", "IFCVIRTUALELEMENT"
  ));

// Whether to import furniture at all - off by default. Tables, chairs,
// desks and the like add clutter and import time without adding much to
// what's primarily an architectural/solar study tool.
//
// Trees, solar devices, a pool's water and planted surfaces are
// commonly modeled using one of these same entity types too (e.g. a
// tree as an IfcFurnishingElement - see every ifcLooksLike*() function
// above), and are NOT affected by this toggle regardless of its value:
// import_objects_IFC()'s own product-collection loop excludes anything
// those functions already recognize from the furniture skip, since
// they're each handled as their own, deliberate feature independent of
// the underlying entity type.
//
// The same toggle also excludes small tabletop objects (books, coffee
// cups, vases, loose decor) - see IFC_SMALL_OBJECT_MAX_DIMENSION's own
// comment for how those get recognized, which is a different mechanism
// from ifcFurnitureProductTypes below: a real check against a sample
// Revit export (a hotel/residential model, "White Porcelain Plate",
// "Water Glass", "aalto vase", "Wine Bottles" among its contents)
// confirmed small objects like these are exported as
// IfcBuildingElementProxy, not IfcFurnishingElement/IfcFurniture - but
// that same model's IfcBuildingElementProxy instances also included a
// washing machine, an oven, a dishwasher and a parked-car entourage
// prop, none of which belong in a blanket "it's a proxy, exclude it"
// rule - IfcBuildingElementProxy is IFC's and most authoring tools'
// catch-all for "doesn't fit a more specific class", used for
// everything from dinner plates to elevators and escalators, so size,
// not type, is the signal that actually distinguishes a small object
// from a significant one modeled the same way.
//
// This constant is only ever this toggle's own starting value - what
// import_objects_IFC() actually checks at import time is
// ifcImportFurniture below, a plain (non-final) variable the person
// importing can flip per import, from the IFC import options dialog
// (see ifcShowImportOptionsDialog() in fileSelected.pde) - the same
// relationship IFC_IMPORT_NORTH/ifcImportOrient and
// IFC_IMPORT_GOTO_LATLON/ifcImportRelocate below have.
final boolean IFC_IMPORT_FURNITURE = false;

// The actual, per-session, user-toggleable switch - see this constant's
// own comment just above for what it does and why it starts this way.
boolean ifcImportFurniture = IFC_IMPORT_FURNITURE;

// Whether to rotate the whole imported model, around the world origin,
// to correct for the project's own true-north rotation - on by default.
// IFC's own, schema-defined place for this is NOT an IfcSite attribute -
// it's IfcGeometricRepresentationContext.TrueNorth (referenced from
// IfcProject.RepresentationContexts): a 2D direction, in the project's
// own XY plane, that points toward real/geographic north (see
// ifcTrueNorthAngleDegrees() below). Per the IFC documentation, this
// attribute should be set whenever WorldCoordinateSystem's own Y axis
// does NOT already point to true north, and defaults to (0,1) - i.e.
// "already does" - when omitted. (An IfcSite's own ObjectPlacement
// rotation is a similar-looking but different, tool-specific thing -
// Autodesk's own documentation notes Revit does this only "in some
// circumstances", and that the rotation it writes there doesn't drive
// any object's actual coordinates - so this importer doesn't treat it
// as true north at all, to avoid reading a real rotation where the file
// never actually asked for one.) Left on, every face and every placed
// tree/person this import produces (see
// ifcRotateImportedModelToTrueNorth() below) ends up rotated by that
// angle around Z, about the origin, so "north" in this app's own sense
// (R=0, i.e. +Y - see SolarImpacts.R's own comment) lines up with the
// real, geographic north the file's author actually meant, instead of
// whatever the file's own project axes happened to be drawn in. A file
// with no TrueNorth at all - the common case - naturally produces a
// zero angle, so this is a no-op for those regardless of the toggle's
// value - see "Don't rotate if the angle is zero" in
// ifcRotateImportedModelToTrueNorth()'s own comment.
//
// Just this toggle's own starting value - see IFC_IMPORT_FURNITURE's
// own comment above for why, and ifcImportOrient below for what's
// actually checked at import time.
final boolean IFC_IMPORT_NORTH = true;

boolean ifcImportOrient = IFC_IMPORT_NORTH;

// Whether to navigate the app's own "station" (STATION.latitude/
// longitude - see station.pde) to wherever the file's own IfcSite says
// the project actually is, once loading finishes - on by default. Most
// of what this app computes (sun position, solar yield, the satellite/
// terrain imagery WORLD.FindGoodViewport() picks, ...) depends on the
// station's own lat/lon, so an IFC import that leaves it wherever it
// happened to be before - typically nowhere near the file's own site -
// silently makes all of that wrong for the model that was just loaded.
// See ifcSiteLatLonDecimalDegrees() below for exactly where the lat/lon
// itself comes from (IfcSite's own RefLatitude/RefLongitude, or, failing
// that, an IfcMapConversion's Eastings/Northings); a file with neither
// naturally leaves the station untouched regardless of this toggle's
// value, same as ifcImportOrient already does for an unrotated/missing
// IfcSite.
//
// Just this toggle's own starting value - see IFC_IMPORT_FURNITURE's
// own comment above for why, and ifcImportRelocate below for what's
// actually checked at import time.
final boolean IFC_IMPORT_GOTO_LATLON = true;

boolean ifcImportRelocate = IFC_IMPORT_GOTO_LATLON;

// Whether to import an interior IfcSpace (one whose own PredefinedType -
// see ifcSpaceIsExterior() above - isn't EXTERNAL) at all - on by
// default, unlike IFC_IMPORT_OUTDOOR_SPACE just below. A space is a
// room/zone volume, not real building fabric, so unlike every other
// product type this importer reads, there's no wall/slab/window-style
// Representation geometry *missing* here to worry about - the choice is
// only ever "draw this room's own boundary or don't", which is why this
// defaults to true rather than false the way ifcImportFurniture does: an
// interior space adds far less visual clutter than furniture can (see
// IFC_MATERIAL_INDOOR_SPACE above - a faint, mostly-transparent outline,
// not a solid, opaque object), and room/zone boundaries are often
// genuinely useful context for a solar study (room-by-room program
// area, for instance) in a way a dining chair just isn't. A space
// specifically recognized as a swimming pool (see ifcLooksLikeAPool()
// below) still imports regardless of either this toggle's or
// IFC_IMPORT_OUTDOOR_SPACE's own value, same as it always has - see
// ifcImportIndoorSpace/ifcImportOutdoorSpace's own use in
// import_objects_IFC()'s product-collection loop.
//
// Just this toggle's own starting value - see IFC_IMPORT_FURNITURE's own
// comment above for why, and ifcImportIndoorSpace below for what's
// actually checked at import time.
final boolean IFC_IMPORT_INDOOR_SPACE = true;

// Whether to import an exterior IfcSpace (PredefinedType EXTERNAL) at
// all - off by default, unlike IFC_IMPORT_INDOOR_SPACE just above: an
// outdoor space (a courtyard, terrace, or other amenity area) is less
// often useful context for a solar study than an interior room is, and
// - drawn with IFC_MATERIAL_OUTDOOR_SPACE's own, less transparent grey -
// reads more like real geometry cluttering the model than an interior
// space's own near-invisible outline does, which is why this starts
// opposite that one rather than matching it.
//
// Just this toggle's own starting value - see IFC_IMPORT_FURNITURE's own
// comment above for why, and ifcImportOutdoorSpace below for what's
// actually checked at import time.
final boolean IFC_IMPORT_OUTDOOR_SPACE = false;

boolean ifcImportIndoorSpace = IFC_IMPORT_INDOOR_SPACE;
boolean ifcImportOutdoorSpace = IFC_IMPORT_OUTDOOR_SPACE;

// Whether to import standalone line/arc/curve geometry at all - off by
// default. This is NOT the same thing as a wall/slab/extrusion's own
// swept-area profile curve (IfcArbitraryClosedProfileDef's own
// IfcPolyline/IfcIndexedPolyCurve, read by ifcProfilePoints() further
// down, unconditionally, the same as always) - it's an IfcPolyline,
// IfcCircle, IfcTrimmedCurve, IfcCompositeCurve or IfcIndexedPolyCurve
// that appears as its own representation item (commonly an
// IfcAnnotation's 2D/3D drafting geometry - a dimension line, a grid
// line, a property-boundary sketch - or wrapped in an
// IfcGeometricCurveSet/IfcGeometricSet alongside others like it),
// carrying no building fabric of its own. Every one of those entity
// types, with no toggle to opt in, used to just fall through
// ifcProcessRepresentationItem()'s own final ifcNoteSkipped(e.type) -
// "swept curves, etc." - the same as a genuinely unsupported item
// (IfcRevolvedAreaSolid, say); turning this on instead reads the
// curve's own real shape (straight run, tessellated circle/arc, or a
// IfcCompositeCurve chaining several of those together - see
// ifcCurveLocalPoints() below for exactly which types) and imports it
// as one of this app's own native Polylines (polylines.pde) - open or
// closed, straight-segment (an arc/circle is itself tessellated into
// short straight chords, not drawn via Polylines' own true-circle
// add_Arc(), since that primitive only supports a circle in a
// horizontal plane, and nothing here guarantees an IFC curve lies in
// one - see ifcArcThroughThreePoints()'s and ifcCircleLocalPoints()'s
// own comments). Off by default because this geometry is annotation,
// not building fabric - exactly the same "it exists, but it isn't what
// this app is primarily for" reasoning IFC_IMPORT_FURNITURE's own
// comment gives, and, like that toggle, user-facing via the IFC import
// options dialog (see ifcShowImportOptionsDialog() in fileSelected.pde).
//
// Just this toggle's own starting value - see IFC_IMPORT_FURNITURE's
// own comment above for why, and ifcImportCurves below for what's
// actually checked at import time.
final boolean IFC_IMPORT_CURVES = false;

boolean ifcImportCurves = IFC_IMPORT_CURVES;

// One-shot: whether the very next import_objects_IFC() call should open
// ifcShowImportOptionsDialog() (fileSelected.pde) before doing anything
// else - set true only by selectFile_ImportIfc(), right before it asks
// Processing's own native file chooser (selectInput()) for a file, and
// consumed (reset back to false) by import_objects_IFC() itself the
// moment it checks it, whether or not that import actually happens.
// Defaults to (and, every other way import_objects_IFC() can be
// reached - a script's own IMPORT_IFC command with a path already
// given, a direct call from a test, ...  - stays) false, so none of
// those other paths ever pops up a dialog: showing one there would mean
// a file path given non-interactively (by a script, or by a test
// calling import_objects_IFC()/_fileSelected_ImportIfc() directly)
// could still block waiting on a person who was never going to see it.
boolean ifcImportShowOptionsDialog = false;

// IfcSanitaryTerminal is IFC4's own dedicated entity for toilet/
// bathroom fixtures (a IfcFlowTerminal subtype: WCs, sinks, bathtubs,
// showers, urinals, bidets, ...) - included for files from tools that
// use it. IfcFlowTerminal itself is included too, and checked first in
// this list's own real-export validation below for a reason: it's IFC's
// generic "endpoint of an MEP distribution system" entity, and turns
// out to be where Revit's own IFC export actually puts sanitary
// fixtures in practice rather than the more specific entity - checked
// against a real export, every one of its own IfcFlowTerminal instances
// was a sink, faucet, bathtub or lavatory, none an air terminal/
// diffuser or anything else the "flow terminal" name could in principle
// also cover. Excluding the type wholesale, the same as furniture
// itself, accepts that same small breadth-of-scope risk other files
// might expose, on the same reasoning: an MEP terminal device is
// inherently a fixture, not core architecture, squarely in
// "non-essential for a solar/architectural study" territory the same
// way furniture already is.
HashSet<String> ifcFurnitureProductTypes = new HashSet<String>(Arrays.asList(
  "IFCFURNISHINGELEMENT", "IFCFURNITURE", "IFCSYSTEMFURNITUREELEMENT",
  "IFCFLOWTERMINAL", "IFCSANITARYTERMINAL"
  ));

// Kitchen appliances (gas or otherwise) and cabinets/storage fixtures
// have no entity of their own the way a sanitary fixture does - checked
// against a real export, every one of its kitchen appliances (a washing
// machine, dryer, oven, induction cooktop, rangehood, dishwasher,
// fridge/freezer, microwave - all branded "Miele") came through as
// IfcBuildingElementProxy, the same catch-all small decor objects use
// (see IFC_SMALL_OBJECT_MAX_DIMENSION above) - but these are large
// enough that the size filter alone would never catch them, so this is
// a Name/ObjectType word match instead, the same mechanism trees/solar/
// vegetation/pools/people already use, scoped to IfcBuildingElementProxy
// for the same reason the size filter is: that type is IFC's and most
// authoring tools' catch-all for "doesn't fit a more specific class",
// so only a name that actually says so should be excluded, not the type
// as a whole. Deliberately excludes bare "range"/"washer"/"hood" - each
// too likely to mean something else entirely out of context (a value
// range, a mechanical fastener, a car's hood) - requiring either a more
// specific single word ("rangehood", "dishwasher", "cooktop") or an
// explicit two-word conjunction ("washing"+"machine", "range"+"hood")
// instead.
HashSet<String> ifcApplianceOrCabinetNameWords = new HashSet<String>(Arrays.asList(
  "oven", "cooktop", "stovetop", "stove", "rangehood", "dishwasher",
  "fridge", "refrigerator", "freezer", "microwave", "dryer",
  "cabinet", "cabinetry", "cupboard", "pantry", "wardrobe", "closet", "shelving"
  ));

ArrayList<HashSet<String>> ifcApplianceOrCabinetWordGroups = new ArrayList<HashSet<String>>(Arrays.asList(
  new HashSet<String>(Arrays.asList("washing", "machine")),
  new HashSet<String>(Arrays.asList("range", "hood"))
  ));

boolean ifcLooksLikeExcludedApplianceOrCabinet (StepEntity e) {
  if (!e.type.equals("IFCBUILDINGELEMENTPROXY")) return false;
  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcApplianceOrCabinetNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcApplianceOrCabinetNameWords)) return true; // ObjectType
  for (HashSet<String> words : ifcApplianceOrCabinetWordGroups) {
    if (e.attrs.length > 2 && ifcNameHasAllWords(e.attrs[2], words)) return true;
    if (e.attrs.length > 4 && ifcNameHasAllWords(e.attrs[4], words)) return true;
  }
  return false;
}

// An IfcBuildingElementProxy whose own geometry fits within a cube of
// this size (metres, after unit conversion - see ifcLengthUnitScale)
// on every axis is treated as a small tabletop object and excluded the
// same way furniture is, while ifcImportFurniture is false. 0.5m
// comfortably covers plates, cups, vases, books and other loose decor
// (all well under it in every dimension) while staying well below
// anything closer to furniture-sized (even a narrow side table or
// pedestal is taller than this) - deliberately conservative, since the
// cost of wrongly keeping a small object is low (mild clutter) but the
// cost of wrongly excluding a real one is a silently incomplete model.
final float IFC_SMALL_OBJECT_MAX_DIMENSION = 0.5;

// Product types drawn as glass (IFC_MATERIAL_GLASS below) instead of
// whatever opaque material the rest of the import is using. Only
// IfcWindow by default; IfcPlate and IfcCurtainWall (curtain-wall
// glazing panels, in files that model them as separate elements) are
// easy to add to this set the same way if that's ever wanted too.
HashSet<String> ifcGlassProductTypes = new HashSet<String>(Arrays.asList(
  "IFCWINDOW"
  ));

// Product types drawn with IFC_MATERIAL_INDOOR_SPACE or
// IFC_MATERIAL_OUTDOOR_SPACE above (see ifcSpaceIsExterior() just below
// for which), the same unconditional way ifcGlassProductTypes draws
// IFCWINDOW with IFC_MATERIAL_GLASS - a faint, mostly-transparent grey
// outline, not whatever opaque/file-authored material the rest of the
// import is using, since an IfcSpace's volume is a room/zone boundary,
// not real building fabric to begin with. Just IfcSpace - except a
// space specifically recognized as a swimming pool (see
// ifcLooksLikeAPool() below), which keeps its own IFC_MATERIAL_WATER
// instead; see the material-choice block in import_objects_IFC() for
// exactly how that takes priority.
HashSet<String> ifcSpaceProductTypes = new HashSet<String>(Arrays.asList(
  "IFCSPACE"
  ));

// Whether an IfcSpace is an exterior one (a courtyard, terrace, or other
// outdoor amenity area) rather than an interior room/zone - read from
// its own PredefinedType (attrs[9]: GlobalId(0), OwnerHistory(1),
// Name(2), Description(3), ObjectType(4), ObjectPlacement(5),
// Representation(6), LongName(7), CompositionType(8), PredefinedType(9)
// - IfcSpace's own attribute order, inherited through
// IfcSpatialStructureElement rather than IfcElement, so this is NOT the
// same position Tag/PredefinedType sit at on an IfcElement like
// IfcShadingDevice/IfcSolarDevice). IfcSpaceTypeEnum's own EXTERNAL
// value is literally documented as meaning this - "Previous use had
// been to indicate whether the IfcSpace is an interior space by value
// INTERNAL, or an exterior space by value EXTERNAL" - so this reads
// only for that one value; INTERNAL, any other PredefinedType (SPACE,
// PARKING, GFA, USERDEFINED, ...), or no PredefinedType at all (a "$" or
// a missing attribute, since it's optional) all mean interior, the far
// more common case for an ordinary room/zone.
boolean ifcSpaceIsExterior (StepEntity e) {
  if (e.attrs.length <= 9) return false;
  return e.attrs[9].trim().equals(".EXTERNAL.");
}

// Product types that default to IFC_MATERIAL_EARTH when nothing more
// specific applies - just IfcSite's own topography/terrain surface.
// Lower priority than an actual associated IfcMaterial name match (see
// the material-choice block in import_objects_IFC() below): a site
// whose file-authored material happens to say e.g. "Grass" or "Asphalt"
// still gets that color instead, same as any other product.
HashSet<String> ifcTopographyProductTypes = new HashSet<String>(Arrays.asList(
  "IFCSITE"
  ));

// Exposed structural members - columns, beams, and the more general
// IfcMember (bracing, struts, purlins, ...) - that default to
// IFC_MATERIAL_CONCRETE when nothing more specific applies, the same
// way IfcSite defaults to earth: a coordination-stage file very often
// has no IfcMaterial assigned to its structure yet, and an unmatched
// column or beam just cycling through 1-8 like a wall or a window reads
// as arbitrary, not structural. Unlike glass/solar, this is a cosmetic
// default only - an actual associated material name (e.g. "Steel")
// still wins, same priority tier as vegetation/earth below. Pure
// entity-type matching here, no Name/ObjectType word check needed:
// unlike a tree or a solar device, IFC already gives these their own
// unambiguous entity types.
HashSet<String> ifcStructuralProductTypes = new HashSet<String>(Arrays.asList(
  "IFCCOLUMN", "IFCBEAM", "IFCMEMBER"
  ));

// A floor - an IfcSlab whose own PredefinedType says .FLOOR. (IfcSlab
// also covers roofs, landings, base slabs, paving, ... - only the
// floor case gets this default) or, for files that don't set that
// attribute, a Name/ObjectType word match - also defaults to
// IFC_MATERIAL_CONCRETE, same reasoning and priority as
// ifcStructuralProductTypes above. IfcSlab's own attribute order:
// ...Representation(6), Tag(7), PredefinedType(8).
HashSet<String> ifcFloorNameWords = new HashSet<String>(Arrays.asList(
  "floor", "floors", "flooring"
  ));

boolean ifcLooksLikeAFloor (StepEntity e) {
  if (e.type.equals("IFCSLAB") && e.attrs.length > 8 && e.attrs[8].trim().equals(".FLOOR.")) return true;
  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcFloorNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcFloorNameWords)) return true; // ObjectType
  return false;
}

// Words that mark a product as a planted/vegetated surface - a green
// roof (an IfcRoof build-up), a green wall (an IfcWall or
// IfcCurtainWall), or a garden/lawn (often just IfcSite's own
// Name/ObjectType, same as how a site's topography is caught
// generally - see ifcTopographyProductTypes above) - IFC has no single
// dedicated entity for any of these any more than it does for a tree or
// a solar device, so this is a Name/ObjectType word match too (see
// ifcLooksLikeVegetation() below, which reuses ifcNameHasWord() the
// same way trees and solar devices do). Checked only after an explicit
// associated IfcMaterial name match fails (see the material-choice
// block in import_objects_IFC() below) - purely a cosmetic default, not
// a functional override like glass or solar, so a file-authored
// material name (e.g. "Sedum Mat", "Topsoil") still wins over it.
HashSet<String> ifcVegetationNameWords = new HashSet<String>(Arrays.asList(
  "green", "garden", "grass", "lawn", "vegetation"
  ));

boolean ifcLooksLikeVegetation (StepEntity e) {
  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcVegetationNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcVegetationNameWords)) return true; // ObjectType
  return false;
}

// Words that mark a product as a swimming pool's own water surface -
// also no single dedicated IFC entity, same reasoning as above.
// Deliberately not a bare "water" (too broad on its own - "Water
// Heater", "Water Closet", "Water Tank", "Watermain" and plenty of
// other MEP-ish names would all false-match it); "pool"/"pools"/
// "swimming" alone stay specific to an actual swimming pool. A pool is
// commonly modeled as an IfcSpace (a water volume) rather than a solid
// building element, so ifcLooksLikeAPool() gets its own, narrow
// exception in import_objects_IFC()'s own product-collection loop
// (every other IfcSpace is still excluded, same as always - this
// doesn't reopen that for anything but a pool).
HashSet<String> ifcPoolNameWords = new HashSet<String>(Arrays.asList(
  "pool", "pools", "swimming"
  ));

boolean ifcLooksLikeAPool (StepEntity e) {
  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcPoolNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcPoolNameWords)) return true; // ObjectType
  return false;
}

// Product types always drawn with IFC_MATERIAL_SOLAR (material 0),
// overriding any associated IfcMaterial name the same way windows
// override theirs - IfcSolarDevice (IFC4.3's own entity for a PV panel,
// solar collector or solar hybrid panel) if the file uses it. A file
// that doesn't - most don't yet - is still covered by
// ifcLooksLikeASolarDevice()'s own Name/ObjectType word match below
// ("solar", "photovoltaic", "pv"), which catches a solar panel/
// collector/hybrid panel modeled as a generic proxy element instead,
// so this set alone isn't the whole story - see that function.
HashSet<String> ifcSolarProductTypes = new HashSet<String>(Arrays.asList(
  "IFCSOLARDEVICE"
  ));

// materials.pde indices for the colors an IFC import can pick by name/
// product type instead of cycling through materials 1-8. Keep these in
// sync with materials.pde's own "fixed" color table and its comments.
// IFC_MATERIAL_GLASS is material 9, one of the three translucent grays
// (alpha 63/127/191 for 8/9/10; everything else is fully opaque) - and,
// as a side effect worth knowing about, Faces.castShadows() only casts
// a shadow for a material whose alpha is > 127, so material 9 (and
// IFC_MATERIAL_INSULATION below, which shares its 50% alpha) don't cast
// one; material 10 would, which is part of why windows no longer cycle
// into it.
//
// IFC_MATERIAL_SOLAR is material 0, materials.pde's orange - not a
// separate convention invented for this importer, but the app's own
// existing one: faces.pde (castShadows() and several others),
// calculateVertexSolarArray.pde, overlay3D.pde, viewFromTheSky.pde
// and snap_faces.pde all single out "getMaterial(f) == 0" for finer,
// boosted tessellation (current tessellation + displayTessellation)
// specifically because that extra resolution matters for a face's own
// solar/shading calculation - exactly what a PV panel or solar
// collector needs for an accurate yield estimate. There's no material
// index -1 to assign (materials.pde has no such entry, and storing one
// on a face would crash the very rendering/calculation code just
// described) - 0 is the real, load-bearing value underneath that
// mental shorthand, not an approximation of it.
final int IFC_MATERIAL_SOLAR      = 0;
// materials.pde's own material 8 - a faint, mostly-transparent grey (not
// one of the "Standard IFC Materials Mapping Table" colors at 11-19
// below, since an IfcSpace isn't real building fabric the way a wall or
// slab is) - for an interior IfcSpace's own room/zone volume: one whose
// own PredefinedType (see ifcSpaceIsExterior() below) isn't EXTERNAL.
// See ifcSpaceProductTypes below for exactly which products get it, and
// its own use in import_objects_IFC()'s material-choice block for how.
final int IFC_MATERIAL_INDOOR_SPACE  = 8;
final int IFC_MATERIAL_GLASS      = 9;
// materials.pde's own material 10 - the same grey as
// IFC_MATERIAL_INDOOR_SPACE above, just less transparent - for an
// exterior IfcSpace's own volume (PredefinedType EXTERNAL: a courtyard,
// terrace, or other outdoor amenity area) instead. Deliberately not
// included in faces.pde's own isPointInsideAnySpaceBoundingBox(): a
// camera standing in an exterior space is still outside the building,
// so a window should still read as something solid there, the same as
// anywhere else outdoors - only IFC_MATERIAL_INDOOR_SPACE actually means
// "indoors" in that sense. It IS still excluded, the same as indoor
// space always has been, from faces.pde's own excludedFromFaceGrid():
// neither one is real building fabric, so neither should cast or
// receive a shadow either.
final int IFC_MATERIAL_OUTDOOR_SPACE = 10;
final int IFC_MATERIAL_CONCRETE   = 11;
final int IFC_MATERIAL_STEEL      = 12;
final int IFC_MATERIAL_TIMBER     = 13;
final int IFC_MATERIAL_MASONRY    = 14;
final int IFC_MATERIAL_INSULATION = 15;
final int IFC_MATERIAL_MEP        = 16;
final int IFC_MATERIAL_EARTH      = 17;
final int IFC_MATERIAL_VEGETATION = 18;
final int IFC_MATERIAL_WATER      = 19;

// Running counters for the post-import summary (and for tests - reset
// at the top of every import_objects_IFC() call).
int ifcImportSkippedCount = 0;
// How many inner face/profile boundaries (IfcFaceBound,
// IfcIndexedPolygonalFaceWithVoids' own voids) have actually been cut
// out of their own outer face so far - see polygonHoles.pde's own
// comment for how. No longer "ignored": this used to count holes the
// importer left in place (hole and all); now it counts holes it
// actually bridged out, kept for the same post-import summary line
// under a name that matches what happens now.
int ifcImportHolesCutCount = 0;
int ifcImportTreeCount = 0;
int ifcImportPersonCount = 0;
// How many IfcSpace products (see ifcSpaceProductTypes above) actually
// had their own geometry kept - indoor and outdoor alike, and a pool
// recognized this way counts too, same as it always has, regardless of
// ifcImportIndoorSpace/ifcImportOutdoorSpace's own values.
int ifcImportSpaceCount = 0;
// IfcBooleanResult/IfcBooleanClippingResult items that imported only
// their FirstOperand - see ifcProcessRepresentationItem()'s own
// comment on that - counted separately from ifcImportSkippedCount:
// this is real, imported geometry, just without its opening cut out,
// not something left out of the import entirely.
int ifcImportUncutOpeningCount = 0;
// Furniture excluded by ifcImportFurniture == false - counted
// separately from ifcImportSkippedCount, since this isn't something
// unsupported being skipped, it's a deliberate choice.
int ifcImportFurnitureExcludedCount = 0;
// Small IfcBuildingElementProxy objects excluded the same way, while
// the same toggle is false - see IFC_SMALL_OBJECT_MAX_DIMENSION's own
// comment.
int ifcImportSmallObjectExcludedCount = 0;
// The true-north angle (degrees, signed, about Z) the import actually
// rotated the model by - see ifcImportOrient and
// ifcRotateImportedModelToTrueNorth() below. Stays 0 whenever nothing
// was rotated: ifcImportOrient is off, the file has no IfcSite, or
// that IfcSite's own placement isn't rotated at all.
float ifcImportNorthRotationAngle = 0;
// {latitude, longitude} the import navigated the station to - see
// ifcImportRelocate and ifcSiteLatLonDecimalDegrees() below. Stays
// null whenever nothing was navigated to: ifcImportRelocate is
// off, or the file gives no usable reference point at all (see that
// function's own comment for the two sources it tries).
float[] ifcImportGotoLatLon = null;
HashMap<String, Integer> ifcImportSkippedReasons = new HashMap<String, Integer>();

// Guards against a pathological/cyclic chain of nested IfcMappedItems
// (a mapped representation that itself contains another mapped item,
// and so on) recursing forever - see ifcProcessMappedItem()'s own
// comment. A plain int rather than a parameter threaded through the
// whole ifcProcessRepresentationItem()/ifcProcessShapeRepresentation()
// call chain, since only this one path can ever recurse that deeply;
// reset to 0 at the top of every import_objects_IFC() call, same as
// the counters above.
int ifcMappedItemDepth = 0;

// Guards against a pathological/cyclic chain of nested
// IfcBooleanResult/IfcBooleanClippingResult items the same way
// ifcMappedItemDepth guards IfcMappedItem - see
// ifcProcessRepresentationItem()'s own comment. Capped higher than the
// mapped-item one (100, not 6): several openings chained one after
// another on the same wall is normal, not pathological.
int ifcBooleanResultDepth = 0;

// The multiplier that converts a raw length value read from the file
// into metres - the app's own working unit, same as every other
// importer/exporter here assumes (see e.g. exportObj.pde).
// Detected once per import, from the project's own declared length
// unit (see ifcDetectLengthUnitScale() below); reset to 1 (assume
// metres already) at the top of every import_objects_IFC() call, same
// as the counters above, so a file that doesn't declare one at all -
// most small hand-written or test files - is read as-is rather than
// guessed at.
float ifcLengthUnitScale = 1;

void ifcNoteSkipped (String reason) {
  ifcImportSkippedCount++;
  Integer prior = ifcImportSkippedReasons.get(reason);
  ifcImportSkippedReasons.put(reason, (prior == null ? 0 : prior) + 1);
}

// Small, self-contained ArrayList<PVector> in-place reverse and
// ArrayList<Integer> ascending in-place sort - java.util.Collections
// isn't resolvable unqualified in this sketch (unlike HashMap/ArrayList,
// which Processing's own preprocessor happens to provide; Arrays and
// HashSet needed their own explicit import in solarchvision_bim.pde,
// same story here), so rather than add yet another import to that
// shared tab, both one-off uses below are just written out directly.
void ifcReverseInPlace (ArrayList<PVector> list) {
  int i = 0, j = list.size() - 1;
  while (i < j) {
    PVector tmp = list.get(i);
    list.set(i, list.get(j));
    list.set(j, tmp);
    i++;
    j--;
  }
}

void ifcSortAscending (ArrayList<Integer> list) {
  // Small lists (one entry per IfcProduct) - a plain insertion sort is
  // simple, correct, and fast enough; no need to reach for a library
  // sort just for this.
  for (int i = 1; i < list.size(); i++) {
    int key = list.get(i);
    int j = i - 1;
    while (j >= 0 && list.get(j) > key) {
      list.set(j + 1, list.get(j));
      j--;
    }
    list.set(j + 1, key);
  }
}

// ---------------------------------------------------------------------
// STEP text -> entities
// ---------------------------------------------------------------------

// Splits the whole DATA section's text (and, harmlessly, its HEADER
// section too - those statements just never start with "#" and get
// filtered out downstream) into individual ";"-terminated statements,
// respecting '...' string literals (with '' as an escaped quote inside
// one) and /* ... */ comments, neither of which should ever have their
// ';' or quote characters mistaken for statement syntax.
ArrayList<String> ifcSplitStatements (String text) {
  ArrayList<String> out = new ArrayList<String>();
  StringBuilder cur = new StringBuilder();
  boolean inString = false;
  boolean inComment = false;
  int n = text.length();
  for (int i = 0; i < n; i++) {
    char c = text.charAt(i);
    if (inComment) {
      if (c == '*' && i + 1 < n && text.charAt(i + 1) == '/') {
        inComment = false;
        i++;
      }
      continue;
    }
    if (inString) {
      cur.append(c);
      if (c == '\'') {
        if (i + 1 < n && text.charAt(i + 1) == '\'') {
          cur.append('\'');
          i++;
        } else {
          inString = false;
        }
      }
      continue;
    }
    if (c == '\'') {
      inString = true;
      cur.append(c);
      continue;
    }
    if (c == '/' && i + 1 < n && text.charAt(i + 1) == '*') {
      inComment = true;
      i++;
      continue;
    }
    if (c == ';') {
      out.add(cur.toString());
      cur.setLength(0);
      continue;
    }
    cur.append(c);
  }
  if (cur.toString().trim().length() > 0) out.add(cur.toString());
  return out;
}

// Splits on `delim` at paren-depth 0 only, so a nested list (an
// attribute that's itself a list, e.g. IFCCARTESIANPOINT's coordinate
// triple, or IFCPOLYLOOP's point reference list) is never split apart,
// and a string literal's own contents are never mistaken for syntax.
String[] ifcSplitTopLevel (String s, char delim) {
  ArrayList<String> parts = new ArrayList<String>();
  int depth = 0;
  boolean inStr = false;
  StringBuilder cur = new StringBuilder();
  int n = s.length();
  for (int i = 0; i < n; i++) {
    char c = s.charAt(i);
    if (inStr) {
      cur.append(c);
      if (c == '\'') {
        if (i + 1 < n && s.charAt(i + 1) == '\'') {
          cur.append('\'');
          i++;
        } else {
          inStr = false;
        }
      }
      continue;
    }
    if (c == '\'') {
      inStr = true;
      cur.append(c);
      continue;
    }
    if (c == '(') {
      depth++;
      cur.append(c);
      continue;
    }
    if (c == ')') {
      depth--;
      cur.append(c);
      continue;
    }
    if (c == delim && depth == 0) {
      parts.add(cur.toString().trim());
      cur.setLength(0);
      continue;
    }
    cur.append(c);
  }
  String last = cur.toString().trim();
  if (last.length() > 0) parts.add(last);
  return parts.toArray(new String[0]);
}

// Parses every "#id=TYPE(...)" statement in the file into a lookup by
// entity id. Anything else (HEADER section lines, blank statements,
// malformed ids) is silently skipped - this function never throws on a
// file it can't fully make sense of; whatever it does recognize is
// still imported, and the rest is counted via ifcNoteSkipped() further
// downstream, where the *meaning* of what's missing is still known.
HashMap<Integer, StepEntity> ifcParseEntities (String fullText) {
  HashMap<Integer, StepEntity> ents = new HashMap<Integer, StepEntity>();
  ArrayList<String> statements = ifcSplitStatements(fullText);
  for (String raw : statements) {
    String stmt = raw.trim();
    if (stmt.length() == 0 || stmt.charAt(0) != '#') continue;

    int eq = stmt.indexOf('=');
    if (eq < 0) continue;

    int id;
    try {
      id = Integer.parseInt(stmt.substring(1, eq).trim());
    }
    catch (Exception ex) {
      continue;
    }

    String rest = stmt.substring(eq + 1).trim();
    int paren = rest.indexOf('(');
    int lastParen = rest.lastIndexOf(')');
    if (paren < 0 || lastParen < paren) continue;

    StepEntity e = new StepEntity();
    e.id = id;
    e.type = rest.substring(0, paren).trim().toUpperCase();
    e.attrs = ifcSplitTopLevel(rest.substring(paren + 1, lastParen), ',');
    ents.put(id, e);
  }
  return ents;
}

// ---------------------------------------------------------------------
// Small token helpers
// ---------------------------------------------------------------------

int ifcRefId (String token) {
  if (token == null) return -1;
  token = token.trim();
  if (!token.startsWith("#")) return -1;
  try {
    return Integer.parseInt(token.substring(1).trim());
  }
  catch (Exception ex) {
    return -1;
  }
}

StepEntity ifcResolve (HashMap<Integer, StepEntity> ents, String token) {
  int id = ifcRefId(token);
  if (id < 0) return null;
  return ents.get(id);
}

float ifcFloat (String token) {
  try {
    return Float.parseFloat(token.trim());
  }
  catch (Exception ex) {
    return 0;
  }
}

// Strips one layer of enclosing parentheses, if present - used on an
// attribute token that is itself a list (IFCCARTESIANPOINT's
// coordinates, IFCPOLYLOOP's point refs, IFCCARTESIANPOINTLIST3D's
// point rows, ...).
String ifcStripParens (String s) {
  s = s.trim();
  if (s.startsWith("(") && s.endsWith(")")) return s.substring(1, s.length() - 1);
  return s;
}

String[] ifcListTokens (String listAttr) {
  return ifcSplitTopLevel(ifcStripParens(listAttr), ',');
}

// Every raw coordinate triple in the file - IfcCartesianPoint,
// IfcDirection, and an IfcCartesianPointList3D's own point rows - goes
// through here, so this is also the one place ifcLengthUnitScale (see
// below) needs applying to convert a length from the file's own units
// into metres. Scaling a direction here too is harmless, not just
// convenient: every direction this importer reads gets re-normalized
// (or explicitly divided by its own magnitude) immediately after, so
// any positive scale factor on it cancels out.
PVector ifcPointFromCoords (String coordsListAttr) {
  String[] c = ifcListTokens(coordsListAttr);
  float x = c.length > 0 ? ifcFloat(c[0]) : 0;
  float y = c.length > 1 ? ifcFloat(c[1]) : 0;
  float z = c.length > 2 ? ifcFloat(c[2]) : 0;
  return new PVector(x * ifcLengthUnitScale, y * ifcLengthUnitScale, z * ifcLengthUnitScale);
}

// Resolves a "#ref" token to an IFCCARTESIANPOINT/IFCDIRECTION and
// reads its coordinate list (2D entries come back with z=0).
PVector ifcPoint3 (HashMap<Integer, StepEntity> ents, String token) {
  StepEntity e = ifcResolve(ents, token);
  if (e == null || e.attrs.length == 0) return new PVector(0, 0, 0);
  return ifcPointFromCoords(e.attrs[0]);
}

PVector ifcDirection3 (HashMap<Integer, StepEntity> ents, String token) {
  StepEntity e = ifcResolve(ents, token);
  if (e == null || e.attrs.length == 0) return new PVector(0, 0, 1);
  return ifcPointFromCoords(e.attrs[0]);
}

// ---------------------------------------------------------------------
// Placement: IfcLocalPlacement chain + IfcAxis2Placement3D
// ---------------------------------------------------------------------

IfcFrame ifcAxis2Placement3DToFrame (HashMap<Integer, StepEntity> ents, StepEntity e) {
  if (e == null || e.attrs.length == 0) return ifcIdentityFrame();

  PVector origin = ifcPoint3(ents, e.attrs[0]);

  PVector zAxis = (e.attrs.length > 1 && e.attrs[1].trim().startsWith("#"))
    ? ifcDirection3(ents, e.attrs[1]) : new PVector(0, 0, 1);
  zAxis.normalize();

  PVector refDir = (e.attrs.length > 2 && e.attrs[2].trim().startsWith("#"))
    ? ifcDirection3(ents, e.attrs[2]) : new PVector(1, 0, 0);

  PVector xAxis = PVector.sub(refDir, PVector.mult(zAxis, refDir.dot(zAxis)));
  if (xAxis.mag() < 0.0001) {
    // RefDirection was (nearly) parallel to Axis: fall back to whichever
    // global axis is least parallel to Axis, same "arbitrary axis" fix
    // the IFC spec itself prescribes for this edge case.
    PVector fallback = (abs(zAxis.x) < 0.9) ? new PVector(1, 0, 0) : new PVector(0, 1, 0);
    xAxis = PVector.sub(fallback, PVector.mult(zAxis, fallback.dot(zAxis)));
  }
  xAxis.normalize();

  PVector yAxis = zAxis.cross(xAxis);
  yAxis.normalize();

  return new IfcFrame(origin, xAxis, yAxis, zAxis);
}

// Walks an IfcLocalPlacement's PlacementRelTo chain, composing each
// level's own IfcAxis2Placement3D into one world frame. Falls back to
// the identity frame for anything it doesn't recognize (a missing
// entity, a placement type this importer doesn't resolve) rather than
// failing the whole product's import over one bad reference.
IfcFrame ifcPlacementToFrame (HashMap<Integer, StepEntity> ents, int placementId) {
  if (placementId < 0) return ifcIdentityFrame();
  StepEntity e = ents.get(placementId);
  if (e == null) return ifcIdentityFrame();

  if (e.type.equals("IFCAXIS2PLACEMENT3D")) {
    return ifcAxis2Placement3DToFrame(ents, e);
  }

  if (!e.type.equals("IFCLOCALPLACEMENT") || e.attrs.length < 2) {
    return ifcIdentityFrame();
  }

  String relToTok = e.attrs[0].trim();
  StepEntity relPlacement = ifcResolve(ents, e.attrs[1]);
  IfcFrame childFrame = ifcAxis2Placement3DToFrame(ents, relPlacement);

  if (!relToTok.startsWith("#")) return childFrame;

  IfcFrame parentFrame = ifcPlacementToFrame(ents, ifcRefId(relToTok));
  return ifcComposeFrame(parentFrame, childFrame);
}

// The project's own true-north rotation (degrees, signed, measured in
// the horizontal X/Y plane from world +X toward world +Y - exactly what
// Rotate3D.selection(..., the_Vector=2), rotation about Z, already
// expects), read from IfcGeometricRepresentationContext.TrueNorth - see
// IFC_IMPORT_NORTH's own comment for why that attribute, not an IfcSite
// one, is the schema-correct place to read this from. TrueNorth is
// itself a 2D direction (dx,dy), in the project's own XY plane, that
// points toward real/geographic north; defaults to (0,1) - already
// north, zero rotation - when the context has no TrueNorth of its own,
// read the same way ifcDirection3() already reads any other direction
// (2D entries come back with z=0, which is simply ignored here).
//
// The angle that brings a (dx,dy) vector onto +Y, under this file's own
// the_Vector==2 rotation (x'=x*cosθ-y*sinθ, y'=x*sinθ+y*cosθ - a
// standard counterclockwise rotation matrix), solves
// dx*cosθ - dy*sinθ = 0, i.e. θ = atan2(dx,dy): e.g. TrueNorth=(1,0)
// (north is 90 degrees away, toward the project's own +X) needs a +90
// degree rotation to swing that +X onto +Y, and atan2(1,0) is indeed 90
// degrees.
//
// A file with several IfcGeometricRepresentationContext entities (one
// each for "Model", "Plan", ...) uses the one with the lowest entity id,
// the same ascending-id determinism ifcSortAscending() gives
// import_objects_IFC()'s own product loop. Returns 0 - meaning "don't
// rotate" - when the file has no such context at all, or when it has
// one but no TrueNorth of its own.
float ifcTrueNorthAngleDegrees (HashMap<Integer, StepEntity> ents) {
  ArrayList<Integer> contextIds = new ArrayList<Integer>();
  for (Integer id : ents.keySet()) {
    StepEntity candidate = ents.get(id);
    if (candidate != null && candidate.type.equals("IFCGEOMETRICREPRESENTATIONCONTEXT")) contextIds.add(id);
  }
  if (contextIds.size() == 0) return 0;
  ifcSortAscending(contextIds);

  StepEntity context = ents.get(contextIds.get(0));
  if (context.attrs.length < 6) return 0;

  String trueNorthTok = context.attrs[5].trim();
  if (!trueNorthTok.startsWith("#")) return 0;

  PVector trueNorth = ifcDirection3(ents, trueNorthTok);
  return atan2(trueNorth.x, trueNorth.y) * 180 / PI;
}

// IfcSite's RefLatitude/RefLongitude are IFC's own
// IfcCompoundPlaneAngleMeasure - a plain attribute-level list of
// (degrees, minutes, seconds[, microseconds]), NOT an entity reference
// the way almost everything else this importer reads is - converted
// here into ordinary signed decimal degrees. Only the first (degrees)
// component's own sign is honored - minutes/seconds/microseconds are
// assumed non-negative, same as every real IFC export writes them.
float ifcCompoundAngleToDecimalDegrees (String listAttr) {
  String[] c = ifcListTokens(listAttr);
  if (c.length == 0) return 0;

  float deg = ifcFloat(c[0]);
  float min = c.length > 1 ? ifcFloat(c[1]) : 0;
  float sec = c.length > 2 ? ifcFloat(c[2]) : 0;
  // The optional 4th component is in millionths of a second - not a
  // 4th decimal place - per IfcCompoundPlaneAngleMeasure's own
  // definition.
  float microsec = c.length > 3 ? ifcFloat(c[3]) : 0;

  float sign = (deg < 0) ? -1 : 1;
  float magnitude = abs(deg) + min / 60 + (sec + microsec / 1000000) / 3600;
  return sign * magnitude;
}

// Where IFC_IMPORT_GOTO_LATLON (see its own comment) navigates the
// station to, as {latitude, longitude} in decimal degrees - or null
// when the file gives no usable reference point at all. Two sources,
// tried in this order:
//
//   1. IfcSite's own RefLatitude(9)/RefLongitude(10) - IFC2x3's and
//      IFC4's original way of georeferencing a site directly, and still
//      what most real exports actually set - read from the file's own
//      lowest-entity-id IfcSite (the same ascending-id determinism used
//      throughout this importer). A "$" (unset) RefLatitude/
//      RefLongitude - common even in a file that does set an
//      ObjectPlacement for that same IfcSite - is treated as absent,
//      not as the compound angle (0,0,0): only an attribute that's
//      actually a "(...)" list is read as one.
//
//   2. Failing that, an IfcMapConversion's own Eastings(2)/Northings(3)
//      - IFC4's newer, CRS-based way of georeferencing a project
//      (IfcMapConversion + IfcProjectedCRS), which newer exporters often
//      use instead, typically leaving RefLatitude/RefLongitude unset.
//      Taken only when both numbers already look like plain geographic
//      degrees (|Eastings| <= 180, |Northings| <= 90) rather than a real
//      projected CRS's own metres (a UTM easting, for example, is
//      typically in the hundreds of thousands) - this importer has no
//      map-projection engine of its own to turn a true projected
//      easting/northing into an actual latitude/longitude, so this path
//      only fires for the (common in practice) case of a file whose
//      "projection" is really just WGS84 geographic coordinates passed
//      straight through as Eastings/Northings.
//
// Either way, the result is rounded to 4 decimal places (roughly 11m at
// the equator) - this is only ever meant to get the station to the
// right part of the world, not to survey-grade accuracy.
float[] ifcSiteLatLonDecimalDegrees (HashMap<Integer, StepEntity> ents) {
  ArrayList<Integer> siteIds = new ArrayList<Integer>();
  for (Integer id : ents.keySet()) {
    StepEntity candidate = ents.get(id);
    if (candidate != null && candidate.type.equals("IFCSITE")) siteIds.add(id);
  }
  if (siteIds.size() > 0) {
    ifcSortAscending(siteIds);
    StepEntity site = ents.get(siteIds.get(0));

    if (site.attrs.length > 10) {
      String latTok = site.attrs[9].trim();
      String lonTok = site.attrs[10].trim();
      if (latTok.startsWith("(") && lonTok.startsWith("(")) {
        float lat = ifcCompoundAngleToDecimalDegrees(latTok);
        float lon = ifcCompoundAngleToDecimalDegrees(lonTok);
        return new float[] { round(lat * 10000) / 10000.0f, round(lon * 10000) / 10000.0f };
      }
    }
  }

  ArrayList<Integer> mapConversionIds = new ArrayList<Integer>();
  for (Integer id : ents.keySet()) {
    StepEntity candidate = ents.get(id);
    if (candidate != null && candidate.type.equals("IFCMAPCONVERSION")) mapConversionIds.add(id);
  }
  if (mapConversionIds.size() > 0) {
    ifcSortAscending(mapConversionIds);
    StepEntity mc = ents.get(mapConversionIds.get(0));

    if (mc.attrs.length > 3) {
      float eastings = ifcFloat(mc.attrs[2]);
      float northings = ifcFloat(mc.attrs[3]);
      if (abs(eastings) <= 180 && abs(northings) <= 90) {
        return new float[] { round(northings * 10000) / 10000.0f, round(eastings * 10000) / 10000.0f };
      }
    }
  }

  return null;
}

// IfcCartesianTransformationOperator(3D[NonUniform]) - used only as an
// IfcMappedItem's own MappingTarget (see ifcProcessMappedItem() below).
// Attribute order: Axis1(0, optional direction - default local X),
// Axis2(1, optional - default local Y), LocalOrigin(2, required point),
// Scale(3, optional, default 1), Axis3(4, optional - default local Z;
// present on the 3D variants only). Unlike IfcAxis2Placement3D, Axis1/
// Axis2/Axis3 are used exactly as given, not re-derived via a cross
// product - each one is read, normalized and scaled independently.
// Reads straight through regardless of the uniform/non-uniform variant:
// a non-uniform operator's own extra Scale2/Scale3 (after Axis3) are
// simply never read, so every axis is scaled by the one shared Scale
// instead - a known, minor simplification for the (uncommon) non-
// uniform case.
IfcFrame ifcCartesianTransformToFrame (HashMap<Integer, StepEntity> ents, StepEntity e) {
  if (e == null) return ifcIdentityFrame();

  PVector origin = (e.attrs.length > 2) ? ifcPoint3(ents, e.attrs[2]) : new PVector(0, 0, 0);

  PVector axis1 = (e.attrs.length > 0 && e.attrs[0].trim().startsWith("#")) ? ifcDirection3(ents, e.attrs[0]) : new PVector(1, 0, 0);
  PVector axis2 = (e.attrs.length > 1 && e.attrs[1].trim().startsWith("#")) ? ifcDirection3(ents, e.attrs[1]) : new PVector(0, 1, 0);
  PVector axis3 = (e.attrs.length > 4 && e.attrs[4].trim().startsWith("#")) ? ifcDirection3(ents, e.attrs[4]) : new PVector(0, 0, 1);
  axis1.normalize();
  axis2.normalize();
  axis3.normalize();

  String scaleTok = (e.attrs.length > 3) ? e.attrs[3].trim() : "";
  float scale = (scaleTok.length() > 0 && !scaleTok.equals("$")) ? ifcFloat(scaleTok) : 1;

  axis1.mult(scale);
  axis2.mult(scale);
  axis3.mult(scale);

  return new IfcFrame(origin, axis1, axis2, axis3);
}

// ---------------------------------------------------------------------
// 2D profile placement (IfcAxis2Placement2D), used only by profile defs
// ---------------------------------------------------------------------

// Returns {originX, originY, unitX, unitY} describing the profile's own
// local 2D->2D placement; identity when Position ($) is absent.
float[] ifcAxis2Placement2D (HashMap<Integer, StepEntity> ents, String token) {
  StepEntity e = ifcResolve(ents, token);
  if (e == null || e.attrs.length == 0) return new float[]{0, 0, 1, 0};

  PVector origin = ifcPoint3(ents, e.attrs[0]);
  PVector refDir = (e.attrs.length > 1 && e.attrs[1].trim().startsWith("#"))
    ? ifcDirection3(ents, e.attrs[1]) : new PVector(1, 0);

  float mag = sqrt(refDir.x * refDir.x + refDir.y * refDir.y);
  float ux = mag > 0.0001 ? refDir.x / mag : 1;
  float uy = mag > 0.0001 ? refDir.y / mag : 0;

  return new float[]{origin.x, origin.y, ux, uy};
}

float[] ifcApply2DPlacement (float[] placement, float px, float py) {
  float ox = placement[0], oy = placement[1], ux = placement[2], uy = placement[3];
  return new float[]{ox + px * ux - py * uy, oy + px * uy + py * ux};
}

// ---------------------------------------------------------------------
// Face/geometry import - every face becomes one queued point per
// vertex plus one queued face (see ifcQueuePoint()/ifcQueueFace()
// below), the same conceptual pair of steps Create3D.add_Mesh() itself
// does internally for an n-gon point list - so a quad/pentagon/etc.
// stays exactly that, never split into triangles.
//
// This deliberately does NOT call Create3D.add_Mesh() directly, though:
// that convenience wrapper also calls endScene3DChange()/model_added() on
// every single invocation, and a real building's worth of faces -
// hundreds to thousands - each firing a full selection/bounding-box/
// WIN3D-cache refresh mid-import is both very slow and, in practice,
// capable of reading other selection/model state mid-update and
// crashing (an ArrayIndexOutOfBoundsException was seen here on a real
// IFC file). importObj.pde already avoids exactly this, the
// same way, for exactly this reason - it bypasses Create3D entirely and
// calls endScene3DChange() exactly once, right at the end of the whole
// import, not per face. import_objects_IFC() does the same (see its own
// trailing endScene3DChange() call).
// ---------------------------------------------------------------------

void ifcEmitFace (ArrayList<PVector> localPts, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  // Drop consecutive duplicate points (zero-length edges) before
  // deciding whether there's still a real polygon left.
  ArrayList<PVector> cleaned = new ArrayList<PVector>();
  for (PVector p : localPts) {
    if (cleaned.size() == 0 || PVector.dist(cleaned.get(cleaned.size() - 1), p) > 0.00001) {
      cleaned.add(p);
    }
  }
  if (cleaned.size() > 1 && PVector.dist(cleaned.get(0), cleaned.get(cleaned.size() - 1)) < 0.00001) {
    cleaned.remove(cleaned.size() - 1);
  }
  if (cleaned.size() < 3) return;

  int[] newFace_nodes = new int[cleaned.size()];
  for (int i = 0; i < cleaned.size(); i++) {
    PVector app = ifcLocalToAppPoint(cleaned.get(i), productFrame, cx, cy, cz, sx, sy, sz);
    newFace_nodes[i] = ifcQueuePoint(app.x, app.y, app.z);
  }
  ifcQueueFace(newFace_nodes, m, tes, lyr, vsb, wgt, clz);
}

// The one point-transform every face vertex goes through on its way from
// "local to the product" (productFrame's own coordinate system - see
// ifcProcessExtrudedAreaSolid()'s own comment, "still local to the
// product, not world yet") to this app's own world/scene coordinates:
// productFrame's own placement first, then this import's own cx/cy/cz
// (translate) and sx/sy/sz (per-axis scale) the person chose on the
// import dialog. Pulled out of ifcEmitFace() above as its own function,
// rather than left inline there, so ifcCaptureExtrudedAreaSolidShape()
// below can put a handful of its own reference points through the
// EXACT same transform (guaranteed in sync, not a second hand-rolled
// copy that could drift from this one over time).
PVector ifcLocalToAppPoint (PVector local, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz) {
  PVector world = productFrame.toWorldPoint(local);
  return new PVector(cx + sx * world.x, cy + sy * world.y, cz + sz * world.z);
}

// ---------------------------------------------------------------------
// Bulk point/face staging - see the comment above ifcEmitFace() for why
// this doesn't call Create3D.add_Mesh(); this goes a step further and
// doesn't call allPoints.create()/allFaces.create() either, for a
// related but distinct reason. Both grow their backing array by
// exactly one element via concat() on every single call - correct, but
// O(n) of copying per call, so O(n^2) overall across n calls. That's
// invisible for an interactive create (a handful of points/faces at a
// time) but becomes the dominant cost once a single IFC import can mean
// hundreds of thousands of faces: profiling a real ~200,000-face Revit
// export showed import throughput visibly degrading as the import
// progressed (the array getting bigger making each subsequent copy
// bigger too) - the textbook signature of this exact kind of quadratic
// growth, confirmed to account for effectively the entire import time
// (parsing the file and walking the entity graph were each a few
// hundred milliseconds; the point/face creation itself was everything
// else).
//
// So every point/face this importer creates is queued here instead,
// and flushed - one single array of the right size allocated once,
// filled, and swapped in - at the very end of import_objects_IFC(),
// turning that O(n^2) into O(n). ifcBasePointCount/ifcBaseFaceCount
// capture how many points/faces already existed before this import
// started (reset per import, same as the other counters); a "virtual"
// index - what a point/face will actually end up at once flushed - is
// always ifcBase*Count + however many of this import's own have been
// queued so far, which is exactly what the two ifcQueue*() functions
// below hand back and use.
ArrayList<float[]> ifcPendingPoints = new ArrayList<float[]>();
ArrayList<int[]> ifcPendingFaceNodes = new ArrayList<int[]>();
ArrayList<int[]> ifcPendingFaceOptions = new ArrayList<int[]>();
// This importer's own GlobalId/Name/Description/ObjectType extraParams
// capture - parallel to ifcPendingFaceNodes/
// ifcPendingFaceOptions above, one entry per queued face: that face's
// own OWNING PRODUCT's extraParams (GlobalId/Name/Description/
// ObjectType), computed once per product (ifcProductToExtraParams(),
// further down) rather than per face, since every face a single
// product's own Representation produces shares the same product-level
// metadata. Filled via the same product-local-staging-then-promote
// shape ifcProductPendingFaceNodes/ifcProductPendingFaceOptions already
// use (ifcProductPendingFaceExtraParams below) - see
// ifcFlushPendingGeometry()'s own comment for where this finally lands
// in allFaces.extraParams.
ArrayList<String> ifcPendingFaceExtraParams = new ArrayList<String>();
// Parallel to ifcPendingFaceExtraParams above, same per-product-not-
// per-face shape - see ifcCurrentProductPhaseRatio's own comment for
// where this actually comes from (this exporter's own
// "Pset_SolarchvisionPhase"/"PhaseRatio" property, resolved once per
// product via ifcBuildProductPhaseRatios() below) and
// ifcFlushPendingGeometry()'s own comment for where it finally lands in
// allFaces.phaseRatio.
ArrayList<Float> ifcPendingFacePhaseRatio = new ArrayList<Float>();
int ifcBasePointCount = 0;
int ifcBaseFaceCount = 0;
// How many allModel2Ds entries (trees, people - see ifcLooksLikeATree()/
// ifcLooksLikeAPerson() above) already existed before this import
// started. Unlike points/faces, model2Ds are written straight into
// allModel2Ds as each product is processed rather than queued and
// flushed - but this is captured the same way and for a similar reason:
// ifcRotateImportedModelToTrueNorth() below needs to know exactly which
// trees/people this import just placed, not any that were already in
// the scene.
int ifcBaseModel2DCount = 0;

// Pending line/arc/curve ("annotation") geometry - see IFC_IMPORT_CURVES'
// own comment for what this is and ifcEmitCurve()'s for how it gets
// here. Deliberately a THIRD staging layer, separate from
// ifcPendingPoints/ifcPendingFaceNodes/ifcPendingFaceOptions above, not
// folded into them: a Polyline isn't a Face (wrong shape of data -
// allPolylines.add_Polyline() takes a plain world-space point list,
// not a face's queued-point-index/options pair), and, more importantly,
// it's built by calling allPolylines.add_Polyline() - which itself
// calls allPoints.create() DIRECTLY, growing the real allVertices array
// one point at a time - the instant any curve is processed. Doing that
// mid-import, the same way every other product's geometry is handled,
// would corrupt the import: ifcFlushPendingGeometry() (see its own
// comment) doesn't append to allVertices, it REPLACES it wholesale with
// a freshly sized array built from ifcBasePointCount's own (pre-import)
// prefix plus every point queued in ifcPendingPoints - so any point
// add_Polyline() had already appended past ifcBasePointCount, mid-loop,
// would simply be thrown away the moment that replacement happened,
// leaving every Polyline's own stored node indices pointing at
// whatever ends up at those same slots afterward instead. So a curve's
// own points are staged here - as a plain world-space point list, the
// transform (productFrame + cx/cy/cz/sx/sy/sz) already fully applied,
// exactly like a face's points are by the time ifcEmitFace() queues
// them - and only actually turned into real Polylines, by calling
// allPolylines.add_Polyline() for each one, after
// ifcFlushPendingGeometry() has already rebuilt allVertices for this
// import's own faces (see import_objects_IFC()'s own call to both, in
// that order).
ArrayList<float[][]> ifcPendingCurvePoints = new ArrayList<float[][]>();
// Parallel to ifcPendingCurvePoints, one row per curve: {material,
// tessellation, layer, visibility, weight, closed(0/1)} - the same six
// values add_Polyline()'s own m/tes/lyr/vsb/wgt/clz parameters take,
// in that order; see ifcEmitCurve()'s own comment for where closed
// actually comes from (not the product-level clz passed through
// ifcProcessRepresentationItem() - that one means something different
// for a face/solid, a curve decides its own).
ArrayList<int[]> ifcPendingCurveOptions = new ArrayList<int[]>();

// A second, per-product staging layer in front of the one above: every
// point/face a product's own geometry produces lands here first, with
// purely local (0-based within this one product) indices, rather than
// going straight into ifcPendingPoints/ifcPendingFaceNodes/
// ifcPendingFaceOptions - because IFC_IMPORT_FURNITURE's own small-
// object exclusion (see that constant's own comment) needs to know a
// candidate's bounding box before deciding whether to keep its geometry
// at all, and building the geometry first, locally, is the
// straightforward way to get one. import_objects_IFC()'s own per-
// product loop calls ifcBeginProductStaging() before processing a
// product's Representation, then either ifcPromoteProductStaging()
// (append this product's local points/faces onto the real pending
// buffers, remapping local point indices to their final ones) or
// ifcDiscardProductStaging() (small object - drop them) once it knows
// whether to keep them. A product that was never going to produce Faces
// at all (a tree, a person, ...) never touches any of this - those
// branches of the loop return before reaching it.
ArrayList<float[]> ifcProductPendingPoints = new ArrayList<float[]>();
ArrayList<int[]> ifcProductPendingFaceNodes = new ArrayList<int[]>();
ArrayList<int[]> ifcProductPendingFaceOptions = new ArrayList<int[]>();
// Parallel to ifcProductPendingFaceNodes/ifcProductPendingFaceOptions -
// see ifcPendingFaceExtraParams' own comment above for what this holds
// and why it's product-level, not per-face.
ArrayList<String> ifcProductPendingFaceExtraParams = new ArrayList<String>();
// Parallel to ifcProductPendingFaceExtraParams - see
// ifcPendingFacePhaseRatio's own comment above.
ArrayList<Float> ifcProductPendingFacePhaseRatio = new ArrayList<Float>();
float ifcProductBBoxMinX, ifcProductBBoxMinY, ifcProductBBoxMinZ;
float ifcProductBBoxMaxX, ifcProductBBoxMaxY, ifcProductBBoxMaxZ;

// The CURRENT product's own extraParams - set once per product, right
// before ifcProcessProductRepresentation() is called (import_objects_
// IFC()'s own per-product loop), from that product's own GlobalId/Name/
// Description/ObjectType via ifcProductToExtraParams() below. Read by
// ifcQueueFace() - every face this product's Representation goes on to
// produce, however many processing layers deep (ifcProcessShell() ->
// ifcProcessFace() -> ifcEmitFace() -> ifcQueueFace(), or
// ifcProcessExtrudedAreaSolid() -> ifcEmitFace() -> ifcQueueFace(), ...)
// - picks up this same ambient value, rather than threading an explicit
// extraParams parameter through every one of those functions' own
// m/tes/lyr/vsb/wgt/clz parameter lists. Same ambient-global discipline
// current_ExtraParams's own comment (globalVariables.pde) already
// requires: reset to "" right after the product it was set for is done,
// in import_objects_IFC()'s own per-product loop.
String ifcCurrentProductExtraParams = "";

// The CURRENT product's own phaseRatio - same ambient-per-product shape
// as ifcCurrentProductExtraParams directly above (set once per product
// from ifcBuildProductPhaseRatios()' own lookup, read ambiently by every
// ifcQueueFace() call that product's Representation goes on to make,
// reset after). Unlike extraParams this is never absent: a product with
// no "PhaseRatio" property at all (the overwhelming majority - this
// exporter only ever writes one for an incomplete, sub-1.0 chunk, see
// exportIfc.pde's own "PhaseRatio property set" comment) falls back to
// 1 (complete) - the same default allFaces.phaseRatio's own declaration
// comment (faces.pde) already gives any face with nothing more specific
// to inherit.
float ifcCurrentProductPhaseRatio = 1;

void ifcBeginProductStaging () {
  ifcProductPendingPoints.clear();
  ifcProductPendingFaceNodes.clear();
  ifcProductPendingFaceOptions.clear();
  ifcProductPendingFaceExtraParams.clear();
  ifcProductPendingFacePhaseRatio.clear();
  ifcProductBBoxMinX = ifcProductBBoxMinY = ifcProductBBoxMinZ = Float.MAX_VALUE;
  ifcProductBBoxMaxX = ifcProductBBoxMaxY = ifcProductBBoxMaxZ = -Float.MAX_VALUE;
}

// The largest extent of this product's own geometry so far, along any
// single axis - 0 if nothing's been queued yet (rather than a bogus
// huge number from the min/max sentinels never having been touched).
float ifcProductBBoxMaxDimension () {
  if (ifcProductPendingPoints.size() == 0) return 0;
  float dx = ifcProductBBoxMaxX - ifcProductBBoxMinX;
  float dy = ifcProductBBoxMaxY - ifcProductBBoxMinY;
  float dz = ifcProductBBoxMaxZ - ifcProductBBoxMinZ;
  return max(dx, max(dy, dz));
}

void ifcDiscardProductStaging () {
  ifcProductPendingPoints.clear();
  ifcProductPendingFaceNodes.clear();
  ifcProductPendingFaceOptions.clear();
  ifcProductPendingFaceExtraParams.clear();
  ifcProductPendingFacePhaseRatio.clear();
}

// Appends this product's own staged points/faces onto the real pending
// buffers - point indices get remapped from local (0-based within the
// product) to their final virtual ones in the process, since every
// other product's own points may have landed in between. Mirrors
// Faces.create()'s own group-stop-index bookkeeping (see
// ifcQueueFace()'s old comment, before this layer existed) once per
// promoted face rather than once per queued one, since that's now only
// known to be real once promotion happens.
void ifcPromoteProductStaging () {
  int pointOffset = ifcBasePointCount + ifcPendingPoints.size();
  for (float[] p : ifcProductPendingPoints) {
    ifcPendingPoints.add(p);
  }
  for (int i = 0; i < ifcProductPendingFaceNodes.size(); i++) {
    int[] localNodes = ifcProductPendingFaceNodes.get(i);
    int[] globalNodes = new int[localNodes.length];
    for (int j = 0; j < localNodes.length; j++) {
      globalNodes[j] = localNodes[j] + pointOffset;
    }
    ifcPendingFaceNodes.add(globalNodes);
    ifcPendingFaceOptions.add(ifcProductPendingFaceOptions.get(i));
    ifcPendingFaceExtraParams.add(ifcProductPendingFaceExtraParams.get(i));
    ifcPendingFacePhaseRatio.add(ifcProductPendingFacePhaseRatio.get(i));
    if (allGroups.num > 0) {
      allGroups.Faces[allGroups.num - 1][1] = ifcBaseFaceCount + ifcPendingFaceNodes.size() - 1;
    }
  }
  ifcProductPendingPoints.clear();
  ifcProductPendingFaceNodes.clear();
  ifcProductPendingFaceOptions.clear();
  ifcProductPendingFaceExtraParams.clear();
  ifcProductPendingFacePhaseRatio.clear();
}

int ifcQueuePoint (float x, float y, float z) {
  ifcProductPendingPoints.add(new float[]{x, y, z});
  if (x < ifcProductBBoxMinX) ifcProductBBoxMinX = x;
  if (y < ifcProductBBoxMinY) ifcProductBBoxMinY = y;
  if (z < ifcProductBBoxMinZ) ifcProductBBoxMinZ = z;
  if (x > ifcProductBBoxMaxX) ifcProductBBoxMaxX = x;
  if (y > ifcProductBBoxMaxY) ifcProductBBoxMaxY = y;
  if (z > ifcProductBBoxMaxZ) ifcProductBBoxMaxZ = z;
  return ifcProductPendingPoints.size() - 1; // local to this product - see ifcPromoteProductStaging()
}

void ifcQueueFace (int[] nodes, int m, int tes, int lyr, int vsb, int wgt, int clz) {
  ifcProductPendingFaceNodes.add(nodes);
  ifcProductPendingFaceOptions.add(new int[]{m, tes, lyr, vsb, wgt, clz});
  // This importer's own GlobalId/Name/Description/ObjectType extraParams
  // capture - see ifcCurrentProductExtraParams' own comment for why this
  // is read as an ambient value here rather than threaded through as a
  // parameter.
  ifcProductPendingFaceExtraParams.add(ifcCurrentProductExtraParams);
  // Same ambient-read shape as the line above - see
  // ifcCurrentProductPhaseRatio's own comment.
  ifcProductPendingFacePhaseRatio.add(ifcCurrentProductPhaseRatio);
}

// Called right after allGroups.beginNewGroup(): that call itself stamps
// the new group's own start-of-range as allFaces.nodes.length, the
// *real* array's current length - stale while this import's own faces
// are still only queued, not yet flushed into it. Corrects it to the
// virtual index the next *promoted* face will actually land on - safe
// to compute up front even though promotion happens later, since
// nothing else can land in ifcPendingFaceNodes between this group
// starting and this same product's own staging being promoted or
// discarded.
void ifcBeginGroupForPendingFaces () {
  if (allGroups.num > 0) {
    allGroups.Faces[allGroups.num - 1][0] = ifcBaseFaceCount + ifcPendingFaceNodes.size();
  }
}

// The flush itself - one allocation and one fill per array, each
// sized exactly right, rather than growing one element at a time.
void ifcFlushPendingGeometry () {
  allFaces.ensureExtraParamsLength(); // see its own comment (faces.pde) - guarantees the arraycopy below is safe even if allFaces.nodes/options were ever set up directly without extraParams kept in lockstep
  allFaces.ensurePhaseRatioLength(); // see its own comment (faces.pde)
  // allVertices (allPoints' own backing array) is a top-level global in
  // globals.pde, not a field of the Points class itself - Points' own
  // methods just reference it directly as an enclosing-instance field,
  // the same way this function can.
  if (ifcPendingPoints.size() > 0) {
    float[][] newVertices = new float[ifcBasePointCount + ifcPendingPoints.size()][3];
    System.arraycopy(allVertices, 0, newVertices, 0, ifcBasePointCount);
    for (int i = 0; i < ifcPendingPoints.size(); i++) {
      newVertices[ifcBasePointCount + i] = ifcPendingPoints.get(i);
    }
    allVertices = newVertices;
  }

  if (ifcPendingFaceNodes.size() > 0) {
    int[][] newNodes = new int[ifcBaseFaceCount + ifcPendingFaceNodes.size()][];
    int[][] newOptions = new int[ifcBaseFaceCount + ifcPendingFaceOptions.size()][];
    // This importer's own GlobalId/Name/Description/ObjectType extraParams
    // capture - each brand new face gets its own owning
    // product's extraParams, queued alongside it in
    // ifcPendingFaceExtraParams (ifcQueueFace()'s own comment); "" (this
    // field's own "nothing here" default, same as faces.pde's own
    // create()/createBatch() use for a face with no particular source to
    // inherit from) whenever importExtraParams is unchecked or that
    // product had none of GlobalId/Name/Description/ObjectType set
    // (ifcProductToExtraParams()'s own comment).
    String[] newExtraParams = new String[ifcBaseFaceCount + ifcPendingFaceNodes.size()];
    // A freshly-imported face inherits its own owning product's
    // phaseRatio - resolved once per product from this exporter's own
    // "Pset_SolarchvisionPhase"/"PhaseRatio" property
    // (ifcBuildProductPhaseRatios() below), queued alongside it in
    // ifcPendingFacePhaseRatio (ifcQueueFace()'s own comment) exactly the
    // same product-level-not-per-face shape as extraParams above - or 1
    // (this field's own default, same as faces.pde's own
    // create()/createBatch() give a face with no particular source) for
    // any product that had no "PhaseRatio" property to begin with (the
    // overwhelming majority of IFC files, including ones this app's own
    // exporter wrote before this feature existed).
    float[] newPhaseRatio = new float[ifcBaseFaceCount + ifcPendingFaceNodes.size()];
    System.arraycopy(allFaces.nodes, 0, newNodes, 0, ifcBaseFaceCount);
    System.arraycopy(allFaces.options, 0, newOptions, 0, ifcBaseFaceCount);
    System.arraycopy(allFaces.extraParams, 0, newExtraParams, 0, ifcBaseFaceCount);
    System.arraycopy(allFaces.phaseRatio, 0, newPhaseRatio, 0, ifcBaseFaceCount);
    for (int i = 0; i < ifcPendingFaceNodes.size(); i++) {
      newNodes[ifcBaseFaceCount + i] = ifcPendingFaceNodes.get(i);
      newOptions[ifcBaseFaceCount + i] = ifcPendingFaceOptions.get(i);
      newExtraParams[ifcBaseFaceCount + i] = ifcPendingFaceExtraParams.get(i);
      newPhaseRatio[ifcBaseFaceCount + i] = ifcPendingFacePhaseRatio.get(i);
    }
    allFaces.nodes = newNodes;
    allFaces.options = newOptions;
    allFaces.extraParams = newExtraParams;
    allFaces.phaseRatio = newPhaseRatio;
  }

  ifcPendingPoints.clear();
  ifcPendingFaceNodes.clear();
  ifcPendingFaceOptions.clear();
  ifcPendingFaceExtraParams.clear();
  ifcPendingFacePhaseRatio.clear();
}

ArrayList<PVector> ifcPolyLoopPoints (HashMap<Integer, StepEntity> ents, StepEntity loopEntity) {
  ArrayList<PVector> pts = new ArrayList<PVector>();
  if (loopEntity == null || !loopEntity.type.equals("IFCPOLYLOOP") || loopEntity.attrs.length == 0) {
    return pts;
  }
  for (String ref : ifcListTokens(loopEntity.attrs[0])) {
    pts.add(ifcPoint3(ents, ref));
  }
  return pts;
}

void ifcProcessFace (HashMap<Integer, StepEntity> ents, int faceId, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  StepEntity face = ents.get(faceId);
  if (face == null || !face.type.equals("IFCFACE") || face.attrs.length == 0) {
    ifcNoteSkipped("missing/unrecognized IfcFace");
    return;
  }

  // Collected first, rather than emitted bound-by-bound as they're
  // encountered: an IfcFaceBound (hole) can appear before its own
  // IfcFaceOuterBound in the file, and every hole needs bridging into
  // whichever outer bound(s) this face turns out to have (see the loop
  // below) - so this face's own holes have to be gathered in full
  // before any of them can actually be cut.
  ArrayList<ArrayList<PVector>> outerLoops = new ArrayList<ArrayList<PVector>>();
  ArrayList<ArrayList<PVector>> innerLoops = new ArrayList<ArrayList<PVector>>();

  for (String boundRef : ifcListTokens(face.attrs[0])) {
    StepEntity bound = ifcResolve(ents, boundRef);
    if (bound == null) continue;

    boolean isOuter = bound.type.equals("IFCFACEOUTERBOUND");
    boolean isInner = bound.type.equals("IFCFACEBOUND");
    if (!isOuter && !isInner) continue;
    if (bound.attrs.length < 2) continue;

    StepEntity loopEntity = ifcResolve(ents, bound.attrs[0]);
    ArrayList<PVector> loop = ifcPolyLoopPoints(ents, loopEntity);
    if (loop.size() < 3) continue;

    boolean orientation = bound.attrs[1].trim().equals(".T.");
    if (!orientation) ifcReverseInPlace(loop);

    if (isInner) innerLoops.add(loop); else outerLoops.add(loop);
  }

  if (innerLoops.size() > 0) ifcImportHolesCutCount += innerLoops.size();

  for (ArrayList<PVector> outer : outerLoops) {
    ArrayList<PVector> withHoles = PolygonHoles.mergeHolesIntoOuterLoop(outer, innerLoops);
    ifcEmitFace(withHoles, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
  }

  if (outerLoops.size() == 0) ifcNoteSkipped("IfcFace with no usable outer bound");
}

void ifcProcessShell (HashMap<Integer, StepEntity> ents, int shellId, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  StepEntity shell = ents.get(shellId);
  if (shell == null || shell.attrs.length == 0
    || !(shell.type.equals("IFCCLOSEDSHELL") || shell.type.equals("IFCOPENSHELL"))) {
    ifcNoteSkipped("missing/unrecognized IfcShell");
    return;
  }

  for (String faceRef : ifcListTokens(shell.attrs[0])) {
    int faceId = ifcRefId(faceRef);
    if (faceId >= 0) {
      ifcProcessFace(ents, faceId, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    }
  }
}

void ifcProcessPolygonalFaceSet (HashMap<Integer, StepEntity> ents, StepEntity e, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  if (e.attrs.length < 3) {
    ifcNoteSkipped("malformed IfcPolygonalFaceSet");
    return;
  }
  StepEntity pointList = ifcResolve(ents, e.attrs[0]);
  if (pointList == null || pointList.attrs.length == 0) {
    ifcNoteSkipped("IfcPolygonalFaceSet with missing point list");
    return;
  }

  String[] rows = ifcListTokens(pointList.attrs[0]);
  PVector[] pool = new PVector[rows.length];
  for (int i = 0; i < rows.length; i++) pool[i] = ifcPointFromCoords(rows[i]);

  for (String faceRef : ifcListTokens(e.attrs[2])) {
    StepEntity faceEntity = ifcResolve(ents, faceRef);
    if (faceEntity == null || !faceEntity.type.startsWith("IFCINDEXEDPOLYGONALFACE") || faceEntity.attrs.length == 0) {
      ifcNoteSkipped("missing/unrecognized IfcIndexedPolygonalFace");
      continue;
    }

    ArrayList<PVector> loop = ifcIndexedFaceLoop(faceEntity.attrs[0], pool);
    if (loop.size() < 3) continue;

    ArrayList<ArrayList<PVector>> voids = new ArrayList<ArrayList<PVector>>();
    if (faceEntity.type.equals("IFCINDEXEDPOLYGONALFACEWITHVOIDS") && faceEntity.attrs.length > 1
      && faceEntity.attrs[1].trim().length() > 0 && !faceEntity.attrs[1].trim().equals("$")) {
      for (String voidTok : ifcListTokens(faceEntity.attrs[1])) {
        ArrayList<PVector> voidLoop = ifcIndexedFaceLoop(voidTok, pool);
        if (voidLoop.size() >= 3) voids.add(voidLoop);
      }
      ifcImportHolesCutCount += voids.size();
    }

    ArrayList<PVector> withVoids = PolygonHoles.mergeHolesIntoOuterLoop(loop, voids);
    ifcEmitFace(withVoids, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
  }
}

// A face's or void's own list of 1-based indices (e.g. "(16,17,1,2,...)")
// resolved into the actual points they refer to in `pool` - shared
// between an IfcIndexedPolygonalFace(WithVoids)'s own outer index list
// and each of its void index lists above, since both are read exactly
// the same way. An out-of-range index (malformed file) is simply
// skipped rather than failing the whole face.
ArrayList<PVector> ifcIndexedFaceLoop (String idxListAttr, PVector[] pool) {
  ArrayList<PVector> loop = new ArrayList<PVector>();
  for (String idxTok : ifcListTokens(idxListAttr)) {
    int idx = (int) ifcFloat(idxTok); // 1-based index into pool
    if (idx >= 1 && idx <= pool.length) loop.add(pool[idx - 1]);
  }
  return loop;
}

void ifcProcessTriangulatedFaceSet (HashMap<Integer, StepEntity> ents, StepEntity e, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  if (e.attrs.length < 4) {
    ifcNoteSkipped("malformed IfcTriangulatedFaceSet");
    return;
  }
  StepEntity pointList = ifcResolve(ents, e.attrs[0]);
  if (pointList == null || pointList.attrs.length == 0) {
    ifcNoteSkipped("IfcTriangulatedFaceSet with missing point list");
    return;
  }

  String[] rows = ifcListTokens(pointList.attrs[0]);
  PVector[] pool = new PVector[rows.length];
  for (int i = 0; i < rows.length; i++) pool[i] = ifcPointFromCoords(rows[i]);

  for (String triTok : ifcListTokens(e.attrs[3])) {
    String[] idxToks = ifcListTokens(triTok);
    ArrayList<PVector> loop = new ArrayList<PVector>();
    for (String idxTok : idxToks) {
      int idx = (int) ifcFloat(idxTok);
      if (idx >= 1 && idx <= pool.length) loop.add(pool[idx - 1]);
    }
    if (loop.size() >= 3) {
      ifcEmitFace(loop, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    }
  }
}

// Builds a 2D profile (local to the profile's own placement, z omitted)
// for the swept-area profile defs this importer supports. Returns null
// - rather than guessing - for anything else (circular/parametric
// profiles, composite curves, ...).
ArrayList<float[]> ifcProfilePoints (HashMap<Integer, StepEntity> ents, String profileRef) {
  StepEntity profile = ifcResolve(ents, profileRef);
  if (profile == null) return null;

  if (profile.type.equals("IFCRECTANGLEPROFILEDEF") && profile.attrs.length >= 5) {
    float xDim = ifcFloat(profile.attrs[3]) * ifcLengthUnitScale;
    float yDim = ifcFloat(profile.attrs[4]) * ifcLengthUnitScale;
    float hx = xDim / 2, hy = yDim / 2;
    float[] placement = (profile.attrs[2].trim().startsWith("#"))
      ? ifcAxis2Placement2D(ents, profile.attrs[2]) : new float[]{0, 0, 1, 0};

    ArrayList<float[]> pts = new ArrayList<float[]>();
    pts.add(ifcApply2DPlacement(placement, -hx, -hy));
    pts.add(ifcApply2DPlacement(placement, hx, -hy));
    pts.add(ifcApply2DPlacement(placement, hx, hy));
    pts.add(ifcApply2DPlacement(placement, -hx, hy));
    return pts;
  }

  if (profile.type.equals("IFCARBITRARYCLOSEDPROFILEDEF") && profile.attrs.length >= 3) {
    StepEntity curve = ifcResolve(ents, profile.attrs[2]);
    if (curve == null) return null;

    if (curve.type.equals("IFCPOLYLINE") && curve.attrs.length > 0) {
      ArrayList<float[]> pts = new ArrayList<float[]>();
      for (String ptRef : ifcListTokens(curve.attrs[0])) {
        PVector p = ifcPoint3(ents, ptRef);
        pts.add(new float[]{p.x, p.y});
      }
      return ifcClosePolygon2D(pts);
    }

    if (curve.type.equals("IFCINDEXEDPOLYCURVE") && curve.attrs.length > 0) {
      return ifcIndexedPolyCurvePoints(ents, curve);
    }

    return null; // circle/B-spline/composite/... curves: not supported
  }

  return null; // circle/I-shape/composite/... profiles: not supported yet
}

// Strips a trailing point that exactly repeats the first (an explicitly
// closed loop, rather than this importer's own implicit "last point
// connects back to the first" convention), then requires at least a
// triangle's worth of points to actually be a profile. Shared between
// the IfcPolyline and IfcIndexedPolyCurve cases above.
ArrayList<float[]> ifcClosePolygon2D (ArrayList<float[]> pts) {
  if (pts.size() > 1) {
    float[] first = pts.get(0), lastPt = pts.get(pts.size() - 1);
    if (abs(first[0] - lastPt[0]) < 0.00001 && abs(first[1] - lastPt[1]) < 0.00001) {
      pts.remove(pts.size() - 1);
    }
  }
  return pts.size() >= 3 ? pts : null;
}

// IfcIndexedPolyCurve: Points(0), a shared IfcCartesianPointList2D/3D
// (z dropped if 3D - a profile curve is always meant to live in its own
// 2D plane), plus an OPTIONAL Segments(1) list of IfcLineIndex/
// IfcArcIndex runs of 1-based indices into that list, each select-typed
// in the raw STEP text as e.g. IFCLINEINDEX((1,2,3)). Checked against a
// real Revit export: every single one of its own 610 IfcIndexedPolyCurve
// instances omits Segments entirely - the overwhelmingly common case in
// practice - which per the IFC4 spec means an implicit polyline through
// every point in the list, in order; that's the case this fix actually
// targets (it was the root cause of several real missing objects - a
// generic floor slab, a roof slab, a curtain-wall panel - that all
// otherwise had perfectly ordinary IfcExtrudedAreaSolid geometry). The
// explicit-Segments case is handled too, for files from other tools:
// consecutive segments share their boundary point per spec, so a
// segment's own first index is skipped when it repeats the last point
// already added. Returns null - not approximated - the moment any
// segment turns out to be an IfcArcIndex (an actual circular arc), same
// as every other curved profile this importer doesn't support.
ArrayList<float[]> ifcIndexedPolyCurvePoints (HashMap<Integer, StepEntity> ents, StepEntity curve) {
  StepEntity pointList = ifcResolve(ents, curve.attrs[0]);
  if (pointList == null || pointList.attrs.length == 0) return null;

  String[] rows = ifcListTokens(pointList.attrs[0]);
  float[][] pool = new float[rows.length][];
  for (int i = 0; i < rows.length; i++) {
    PVector p = ifcPointFromCoords(rows[i]);
    pool[i] = new float[]{p.x, p.y};
  }

  String segmentsAttr = (curve.attrs.length > 1) ? curve.attrs[1].trim() : "";
  if (segmentsAttr.length() == 0 || segmentsAttr.equals("$") || segmentsAttr.equals("()")) {
    ArrayList<float[]> pts = new ArrayList<float[]>();
    for (float[] p : pool) pts.add(p);
    return ifcClosePolygon2D(pts);
  }

  ArrayList<float[]> pts = new ArrayList<float[]>();
  int lastIndex = -1;
  for (String segTok : ifcListTokens(segmentsAttr)) {
    String trimmed = segTok.trim();
    String upper = trimmed.toUpperCase();
    if (upper.startsWith("IFCARCINDEX")) return null; // an actual arc: not supported

    int parenStart = trimmed.indexOf('(');
    if (!upper.startsWith("IFCLINEINDEX") || parenStart < 0) return null; // unrecognized segment type
    for (String idxTok : ifcListTokens(ifcStripParens(trimmed.substring(parenStart)))) {
      int idx = (int) ifcFloat(idxTok) - 1; // 1-based in the file
      if (idx < 0 || idx >= pool.length) continue;
      if (idx == lastIndex) continue; // shared boundary point between consecutive segments
      pts.add(pool[idx]);
      lastIndex = idx;
    }
  }
  return ifcClosePolygon2D(pts);
}

// ---------------------------------------------------------------------
// Standalone line/arc/curve ("annotation") geometry - read only while
// ifcImportCurves (see IFC_IMPORT_CURVES's own comment) is true. Unlike
// ifcProfilePoints()/ifcIndexedPolyCurvePoints() just above - which
// build a flat 2D profile, local to the profile's own placement, for a
// solid's swept-area - everything below builds a full 3D point list,
// still local to the *product* (the same "local to the product, not
// world yet" convention ifcProcessExtrudedAreaSolid()'s own solidFrame.
// toWorldPoint() calls already use), since a standalone curve item -
// unlike a profile - isn't guaranteed to lie flat in any one plane at
// all once placement is taken into account, and has no extrusion depth
// to otherwise give its third dimension meaning.
// ---------------------------------------------------------------------

// A point already in the SAME local coordinate system a frame's own
// origin/axes live in (e.g. a product-local point and a circle's own
// placement frame, both before productFrame has been applied) expressed
// instead as that frame's own local (x,y,z) coordinates - the inverse
// of IfcFrame.toWorldPoint(). Used to project an IfcTrimmedCurve's own
// cartesian trim point (see ifcTrimCircleAngle() below) back onto the
// circle it trims, to recover the angle a parameter-based trim would
// otherwise have given directly.
PVector ifcFrameToLocal (IfcFrame frame, PVector p) {
  PVector rel = PVector.sub(p, frame.origin);
  return new PVector(rel.dot(frame.xAxis), rel.dot(frame.yAxis), rel.dot(frame.zAxis));
}

// IfcCircle's own Position (IfcAxis2Placement2D or IfcAxis2Placement3D -
// a bare IfcCircle used as a profile def would only ever carry the 2D
// variant, but a standalone one, embedded directly as a curve
// representation item, commonly carries the 3D one instead, letting the
// circle's own plane tilt away from horizontal) resolved to one common
// IfcFrame either way, so every caller below can treat the two
// identically. The 2D case is lifted into 3D the same way
// ifcProfilePoints()'s own 2D profile points are - origin.z = 0, zAxis
// = local +Z - since an IfcAxis2Placement2D never specifies anything
// past its own X/Y.
IfcFrame ifcCurvePlacementToFrame (HashMap<Integer, StepEntity> ents, String token) {
  StepEntity e = ifcResolve(ents, token);
  if (e != null && e.type.equals("IFCAXIS2PLACEMENT3D")) {
    return ifcAxis2Placement3DToFrame(ents, e);
  }
  float[] p2 = ifcAxis2Placement2D(ents, token); // {originX, originY, unitX, unitY} - identity if token isn't a placement at all
  PVector origin = new PVector(p2[0], p2[1], 0);
  PVector xAxis = new PVector(p2[2], p2[3], 0);
  PVector zAxis = new PVector(0, 0, 1);
  PVector yAxis = zAxis.cross(xAxis);
  return new IfcFrame(origin, xAxis, yAxis, zAxis);
}

// Tessellates the arc of the given circle (already-resolved IFCCIRCLE,
// Position(0)/Radius(1)) running from startDeg to endDeg, inclusive,
// going counterclockwise around the circle's own local Z - a full
// circle when the two angles are 360 degrees apart, same as any smaller
// arc otherwise. A chord roughly every 6 degrees, uncapped by this
// app's own Tessellation setting (unlike Polylines' own true-circle
// add_Arc() - see IFC_IMPORT_CURVES' own comment for why this doesn't
// call that instead): fine enough to read as round at any reasonable
// zoom without the segment count ballooning for a large-radius arc,
// since - unlike add_Arc()'s own re-sampling-on-every-draw-call - this
// is baked in once, at import time, as an ordinary straight-segment
// Polyline. Returns null for a non-positive or unreadable radius.
ArrayList<PVector> ifcCircleLocalPoints (HashMap<Integer, StepEntity> ents, StepEntity circle, float startDeg, float endDeg) {
  if (circle.attrs.length < 2) return null;
  IfcFrame circleFrame = ifcCurvePlacementToFrame(ents, circle.attrs[0]);
  float r = ifcFloat(circle.attrs[1]) * ifcLengthUnitScale;
  if (r <= 0) return null;

  float sweep = endDeg - startDeg;
  while (sweep <= 0) sweep += 360;
  while (sweep > 360) sweep -= 360;

  int n = max(3, ceil(sweep / 6));
  ArrayList<PVector> pts = new ArrayList<PVector>();
  for (int i = 0; i <= n; i++) {
    float t = startDeg + sweep * i / float(n);
    pts.add(circleFrame.toWorldPoint(r * cos(radians(t)), r * sin(radians(t)), 0));
  }
  return pts;
}

// Degrees from "fromDeg" to "toDeg", going counterclockwise (increasing
// angle), normalized into [0, 360) - used only by
// ifcArcThroughThreePoints() below to pick which of the two directions
// around a fitted circle actually passes through its own middle point.
//
// Parameters are named fromDeg/toDeg rather than the shorter from/to
// because "to" is a reserved word in Processing 4.5.x's own rewritten
// CLI preprocessor (it added a newer ANTLR Java grammar with Java
// 9+ module-declaration support - module-info.java's own "exports ...
// to ..." syntax - which makes "to" a lexer keyword, not a plain
// identifier, even outside an actual module declaration). Processing
// 4.4.x's own (older) grammar has no such reservation, so this only
// breaks on 4.5.x+.
float ifcAngleDiffCCW (float fromDeg, float toDeg) {
  float d = (toDeg - fromDeg) % 360;
  if (d < 0) d += 360;
  return d;
}

// Fits the unique circle through three (assumed non-collinear) points -
// an IFCARCINDEX segment's own three indices (see
// ifcIndexedPolyCurveLocalPoints() below): a start, a point the arc
// actually passes through, and an end, the IFC4 spec's own way of
// defining an arc without a separate center/radius the way IfcCircle
// has - and returns a tessellated run of points from the first, through
// the second, to the third (same ~6-degrees-per-chord density as
// ifcCircleLocalPoints() above). Builds its own local 2D basis in the
// three points' own common plane (u along p0->p1, v completing a
// right-handed in-plane pair with the plane's own normal) rather than
// assuming any particular global plane, so this works for an arc tilted
// at any angle, not just a horizontal one. Returns null for three
// (near-)collinear points, which have no well-defined circle - in
// practice, a genuinely straight run the file happened to still mark
// IFCARCINDEX; the caller has no straight-segment fallback for that
// (unlike an actual IFCLINEINDEX segment), so this is simply dropped,
// same as any other curve this importer can't resolve.
ArrayList<PVector> ifcArcThroughThreePoints (PVector p0, PVector p1, PVector p2) {
  PVector u = PVector.sub(p1, p0);
  float uLen = u.mag();
  if (uLen < 0.0001) return null;
  u.normalize();

  PVector w = PVector.sub(p2, p0);
  PVector n = u.cross(w);
  if (n.mag() < 0.0001) return null; // (near-)collinear: no well-defined circle
  n.normalize();
  PVector v = n.cross(u);
  v.normalize();

  float p1x = uLen;
  float p2x = w.dot(u), p2y = w.dot(v);
  if (abs(p2y) < 0.000001) return null; // (near-)collinear after all

  // Circumcenter of the three points in this local 2D basis - p0 at the
  // origin and p1 on the local X axis by construction above, which is
  // exactly what makes this short-form solution (rather than the
  // general 3x3 linear solve) valid: see this function's own derivation
  // in importIfc.pde's own development notes (the standard
  // perpendicular-bisector result, specialized for those two points).
  float cx = p1x / 2;
  float cy = ((p2x * p2x + p2y * p2y) - p2x * p1x) / (2 * p2y);
  float r = sqrt(cx * cx + cy * cy);
  if (r < 0.0001) return null;

  float a0 = degrees(atan2(0 - cy, 0 - cx));
  float a1 = degrees(atan2(0 - cy, p1x - cx));
  float a2 = degrees(atan2(p2y - cy, p2x - cx));

  // Sweep from a0 toward a2 the way that actually passes through a1 -
  // whichever of the two directions around the circle has a1 strictly
  // between a0 and a2 - rather than always taking the shorter arc,
  // which would silently draw the wrong (reflex) side whenever the true
  // arc is itself the major one.
  float sweepCCW = ifcAngleDiffCCW(a0, a2);
  float a1CCW = ifcAngleDiffCCW(a0, a1);
  float sweep = (a1CCW <= sweepCCW) ? sweepCCW : -(360 - sweepCCW);

  PVector center = PVector.add(p0, PVector.add(PVector.mult(u, cx), PVector.mult(v, cy)));

  int n_seg = max(2, ceil(abs(sweep) / 6));
  ArrayList<PVector> pts = new ArrayList<PVector>();
  for (int i = 0; i <= n_seg; i++) {
    float t = a0 + sweep * i / float(n_seg);
    pts.add(PVector.add(center, PVector.add(PVector.mult(u, r * cos(radians(t))), PVector.mult(v, r * sin(radians(t))))));
  }
  return pts;
}

// IfcIndexedPolyCurve, read as a standalone 3D curve rather than a flat
// profile (contrast ifcIndexedPolyCurvePoints() above, which drops z
// and gives up the moment it sees an IFCARCINDEX segment): the shared
// point list (Points(0), an IfcCartesianPointList2D/3D - 2D entries
// come back with z=0, same as ifcPointFromCoords() always gives) kept
// in full 3D, and this time an IFCARCINDEX segment is actually
// tessellated (via ifcArcThroughThreePoints() above) rather than
// bailing out. Segments(1) omitted means the same implicit
// straight-through-every-point polyline as the profile reader assumes.
ArrayList<PVector> ifcIndexedPolyCurveLocalPoints (HashMap<Integer, StepEntity> ents, StepEntity curve) {
  if (curve.attrs.length == 0) return null;
  StepEntity pointList = ifcResolve(ents, curve.attrs[0]);
  if (pointList == null || pointList.attrs.length == 0) return null;

  String[] rows = ifcListTokens(pointList.attrs[0]);
  PVector[] pool = new PVector[rows.length];
  for (int i = 0; i < rows.length; i++) pool[i] = ifcPointFromCoords(rows[i]);

  String segmentsAttr = (curve.attrs.length > 1) ? curve.attrs[1].trim() : "";
  if (segmentsAttr.length() == 0 || segmentsAttr.equals("$") || segmentsAttr.equals("()")) {
    ArrayList<PVector> pts = new ArrayList<PVector>();
    for (PVector p : pool) pts.add(p);
    return pts;
  }

  ArrayList<PVector> pts = new ArrayList<PVector>();
  for (String segTok : ifcListTokens(segmentsAttr)) {
    String trimmed = segTok.trim();
    String upper = trimmed.toUpperCase();
    int parenStart = trimmed.indexOf('(');
    if (parenStart < 0) return null; // unrecognized segment type

    int[] idx = null;
    try {
      String[] idxToks = ifcListTokens(ifcStripParens(trimmed.substring(parenStart)));
      idx = new int[idxToks.length];
      for (int i = 0; i < idxToks.length; i++) {
        idx[i] = (int) ifcFloat(idxToks[i]) - 1; // 1-based in the file
        if (idx[i] < 0 || idx[i] >= pool.length) return null;
      }
    }
    catch (Exception ex) {
      return null;
    }

    if (upper.startsWith("IFCLINEINDEX")) {
      for (int i : idx) {
        PVector p = pool[i];
        if (pts.size() > 0 && PVector.dist(pts.get(pts.size() - 1), p) < 0.0001) continue; // shared boundary point between consecutive segments
        pts.add(p);
      }
    } else if (upper.startsWith("IFCARCINDEX") && idx.length == 3) {
      ArrayList<PVector> arcPts = ifcArcThroughThreePoints(pool[idx[0]], pool[idx[1]], pool[idx[2]]);
      if (arcPts == null) return null;
      for (PVector p : arcPts) {
        if (pts.size() > 0 && PVector.dist(pts.get(pts.size() - 1), p) < 0.0001) continue;
        pts.add(p);
      }
    } else {
      return null; // unrecognized segment type
    }
  }
  return pts;
}

// IfcVector's own Orientation, as a plain unit direction - IfcLine's own
// Dir (see ifcTrimmedCurveLocalPoints() below). IfcVector.Magnitude is
// deliberately not applied here (it's instead folded into the trim's
// own parameter value, at the one place that actually gets scaled to
// metres - see ifcTrimLinePoint() below): real-world exports checked
// against this importer's own existing conventions almost always leave
// it at 1, and treating it as a bare direction, with the trim parameter
// itself carrying the only length that matters, avoids silently
// double-scaling in the far rarer case it isn't.
PVector ifcLineUnitDirection (HashMap<Integer, StepEntity> ents, String token) {
  StepEntity v = ifcResolve(ents, token);
  if (v == null || !v.type.equals("IFCVECTOR") || v.attrs.length < 1) return null;
  PVector dir = ifcDirection3(ents, v.attrs[0]);
  if (dir.mag() < 0.0001) return null;
  dir.normalize();
  return dir;
}

// Parses an IfcParameterValue/IfcLengthMeasure/IfcPlaneAngleMeasure-style
// SELECT token - "IFCPARAMETERVALUE(30.)", or occasionally just a bare
// "30." - into its own plain numeric value, or null for anything that
// isn't one (a "#ref" cartesian point, "$"/"*", ...), used by both of
// an IfcTrimmedCurve's own Trim1/Trim2 readers below to tell a
// parameter-form trim apart from a cartesian-point-form one.
Float ifcParameterValue (String tok) {
  String t = tok.trim();
  if (t.length() == 0 || t.startsWith("#") || t.equals("$") || t.equals("*")) return null;
  int parenStart = t.indexOf('(');
  String numPart = (parenStart >= 0 && t.endsWith(")")) ? t.substring(parenStart + 1, t.length() - 1) : t;
  try {
    return Float.parseFloat(numPart.trim());
  }
  catch (Exception ex) {
    return null;
  }
}

// One of an IfcTrimmedCurve's own Trim1/Trim2 attributes (each a SET of
// one or two items - a "#ref" cartesian point, a parameter-value token,
// or both together) resolved to an actual point on the given line,
// preferring an explicit cartesian point when the trim gives one (exact,
// and what MasterRepresentation .CARTESIAN. means anyway) and falling
// back to Pnt + param*unitDir - the line's own natural parametrization -
// otherwise. Returns null if the trim gives neither.
PVector ifcTrimLinePoint (HashMap<Integer, StepEntity> ents, String trimAttr, PVector pnt, PVector unitDir) {
  for (String tok : ifcListTokens(trimAttr)) {
    if (tok.trim().startsWith("#")) return ifcPoint3(ents, tok.trim());
  }
  for (String tok : ifcListTokens(trimAttr)) {
    Float param = ifcParameterValue(tok);
    if (param != null) return PVector.add(pnt, PVector.mult(unitDir, param * ifcLengthUnitScale));
  }
  return null;
}

// The circle-parametrization counterpart of ifcTrimLinePoint() above -
// returns the angle (degrees, this importer's own existing convention
// for every angle it reads or writes - see funcs.cos_ang()/add_Arc()'s
// own TotalAngle) a Trim1/Trim2 attribute picks out on the given
// circle, preferring an explicit parameter-value token (exact, and
// already in the circle's own degrees) and otherwise projecting an
// explicit cartesian trim point back onto the circle's own local plane
// (via ifcFrameToLocal() above) and reading its angle off that.
Float ifcTrimCircleAngle (HashMap<Integer, StepEntity> ents, String trimAttr, IfcFrame circleFrame) {
  for (String tok : ifcListTokens(trimAttr)) {
    Float param = ifcParameterValue(tok);
    if (param != null) return param;
  }
  for (String tok : ifcListTokens(trimAttr)) {
    if (tok.trim().startsWith("#")) {
      PVector local = ifcFrameToLocal(circleFrame, ifcPoint3(ents, tok.trim()));
      return degrees(atan2(local.y, local.x));
    }
  }
  return null;
}

// IfcTrimmedCurve: BasisCurve(0), Trim1(1), Trim2(2), SenseAgreement(3),
// MasterRepresentation(4) - a bounded run of an otherwise-unbounded
// IfcLine (a straight segment between two points) or IfcCircle (an arc
// between two angles), the common way IFC actually represents either
// one as real, finite curve geometry (an un-trimmed IfcLine on its own
// is infinite - see ifcCurveLocalPoints()'s own comment on why that
// case, alone, still isn't supported). SenseAgreement false reverses
// the direction the curve is traversed (Trim2 toward Trim1, not Trim1
// toward Trim2) - for a line this only swaps which endpoint is stored
// first (visually identical either way); for a circle it instead
// decides which of the two possible arcs between the same two angles
// actually gets drawn, so it has to be honored there. Any other
// BasisCurve (an ellipse, a B-spline, another trimmed/offset curve,
// ...), or a trim this importer can't resolve to either a point or a
// parameter, returns null - not approximated, same as every other
// curve type this importer doesn't evaluate.
ArrayList<PVector> ifcTrimmedCurveLocalPoints (HashMap<Integer, StepEntity> ents, StepEntity tc) {
  if (tc.attrs.length < 4) return null;
  StepEntity basis = ifcResolve(ents, tc.attrs[0]);
  if (basis == null) return null;
  boolean senseAgreement = !tc.attrs[3].trim().equals(".F.");

  if (basis.type.equals("IFCLINE") && basis.attrs.length >= 2) {
    PVector pnt = ifcPoint3(ents, basis.attrs[0]);
    PVector unitDir = ifcLineUnitDirection(ents, basis.attrs[1]);
    if (unitDir == null) return null;

    PVector p1 = ifcTrimLinePoint(ents, tc.attrs[1], pnt, unitDir);
    PVector p2 = ifcTrimLinePoint(ents, tc.attrs[2], pnt, unitDir);
    if (p1 == null || p2 == null) return null;

    ArrayList<PVector> pts = new ArrayList<PVector>();
    if (senseAgreement) { pts.add(p1); pts.add(p2); } else { pts.add(p2); pts.add(p1); }
    return pts;
  }

  if (basis.type.equals("IFCCIRCLE") && basis.attrs.length >= 2) {
    IfcFrame circleFrame = ifcCurvePlacementToFrame(ents, basis.attrs[0]);

    Float a1 = ifcTrimCircleAngle(ents, tc.attrs[1], circleFrame);
    Float a2 = ifcTrimCircleAngle(ents, tc.attrs[2], circleFrame);
    if (a1 == null || a2 == null) return null;

    float startDeg = senseAgreement ? a1 : a2;
    float endDeg = senseAgreement ? a2 : a1;
    return ifcCircleLocalPoints(ents, basis, startDeg, endDeg);
  }

  return null; // trimmed ellipse/B-spline/offset/another trimmed curve/...: not supported
}

// The one dispatcher every standalone-curve code path above funnels
// through - IfcCompositeCurve's own Segments chain this recursively
// (depth-capped the same defensive way ifcProcessMappedItem()'s own
// ifcMappedItemDepth/ifcProcessRepresentationItem()'s own
// ifcBooleanResultDepth are, against a pathological/cyclic file).
// Returns null - not approximated - for anything this importer doesn't
// evaluate: an un-trimmed IfcLine (truly unbounded - there is no
// reasonable finite curve to draw for one on its own, unlike every
// other case here), IfcEllipse, IfcBSplineCurve, IfcOffsetCurve2D/3D,
// IfcPcurve, IfcSurfaceCurve, or a trimmed/composite curve built from
// any of those.
ArrayList<PVector> ifcCurveLocalPoints (HashMap<Integer, StepEntity> ents, StepEntity curve, int depth) {
  if (curve == null || depth > 25) return null;

  if (curve.type.equals("IFCPOLYLINE")) {
    if (curve.attrs.length == 0) return null;
    ArrayList<PVector> pts = new ArrayList<PVector>();
    for (String ptRef : ifcListTokens(curve.attrs[0])) pts.add(ifcPoint3(ents, ptRef));
    return pts;
  }

  if (curve.type.equals("IFCINDEXEDPOLYCURVE")) {
    return ifcIndexedPolyCurveLocalPoints(ents, curve);
  }

  if (curve.type.equals("IFCCIRCLE")) {
    return ifcCircleLocalPoints(ents, curve, 0, 360);
  }

  if (curve.type.equals("IFCTRIMMEDCURVE")) {
    return ifcTrimmedCurveLocalPoints(ents, curve);
  }

  if (curve.type.equals("IFCCOMPOSITECURVE")) {
    if (curve.attrs.length == 0) return null;
    ArrayList<PVector> pts = new ArrayList<PVector>();
    for (String segRef : ifcListTokens(curve.attrs[0])) {
      StepEntity seg = ifcResolve(ents, segRef);
      if (seg == null || !seg.type.equals("IFCCOMPOSITECURVESEGMENT") || seg.attrs.length < 3) return null;
      boolean sameSense = !seg.attrs[1].trim().equals(".F.");
      ArrayList<PVector> segPts = ifcCurveLocalPoints(ents, ifcResolve(ents, seg.attrs[2]), depth + 1);
      if (segPts == null || segPts.size() == 0) return null;
      if (!sameSense) java.util.Collections.reverse(segPts);
      if (pts.size() > 0 && PVector.dist(pts.get(pts.size() - 1), segPts.get(0)) < 0.0001) {
        pts.addAll(segPts.subList(1, segPts.size()));
      } else {
        pts.addAll(segPts);
      }
    }
    return pts;
  }

  return null; // an un-trimmed IfcLine, or a curve type this importer doesn't evaluate - see this function's own comment
}

// Cleans a curve's own local points (drops zero-length runs, same as
// ifcEmitFace() does for a face) and stages them - already transformed
// all the way to world space via productFrame + cx/cy/cz/sx/sy/sz, the
// same as ifcEmitFace() leaves a face's own points - into
// ifcPendingCurvePoints/ifcPendingCurveOptions for
// import_objects_IFC()'s own post-flush loop to actually turn into a
// real Polyline (see those two lists' own comment for exactly why that
// has to wait). "Closed" is decided here, from the curve's own
// points (an explicit, non-degenerate loop - this importer's own
// existing convention, same as ifcClosePolygon2D() already uses for a
// profile) - NOT from clz, the product-level "closed" option
// import_objects_IFC() was itself called with, which means something
// different for a face/solid and has no bearing on whether a drafted
// line happens to loop back on itself.
void ifcEmitCurve (ArrayList<PVector> localPts, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt) {

  ArrayList<PVector> cleaned = new ArrayList<PVector>();
  for (PVector p : localPts) {
    if (cleaned.size() == 0 || PVector.dist(cleaned.get(cleaned.size() - 1), p) > 0.00001) {
      cleaned.add(p);
    }
  }
  if (cleaned.size() < 2) return; // nothing left to draw a line between

  boolean closed = (cleaned.size() > 2) && (PVector.dist(cleaned.get(0), cleaned.get(cleaned.size() - 1)) < 0.00001);
  if (closed) cleaned.remove(cleaned.size() - 1);
  if (cleaned.size() < 2) return;

  float[][] worldPts = new float[cleaned.size()][3];
  for (int i = 0; i < cleaned.size(); i++) {
    PVector world = productFrame.toWorldPoint(cleaned.get(i));
    worldPts[i] = new float[]{cx + sx * world.x, cy + sy * world.y, cz + sz * world.z};
  }

  ifcPendingCurvePoints.add(worldPts);
  ifcPendingCurveOptions.add(new int[]{m, tes, lyr, vsb, wgt, closed ? 1 : 0});
}

void ifcProcessExtrudedAreaSolid (HashMap<Integer, StepEntity> ents, StepEntity e, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  if (e.attrs.length < 4) {
    ifcNoteSkipped("malformed IfcExtrudedAreaSolid");
    return;
  }

  ArrayList<float[]> profile2D = ifcProfilePoints(ents, e.attrs[0]);
  if (profile2D == null) {
    ifcNoteSkipped("unsupported swept-area profile (circular/composite/...)");
    return;
  }

  IfcFrame solidFrame = (e.attrs[1].trim().startsWith("#"))
    ? ifcAxis2Placement3DToFrame(ents, ifcResolve(ents, e.attrs[1])) : ifcIdentityFrame();

  PVector direction = (e.attrs[2].trim().startsWith("#")) ? ifcDirection3(ents, e.attrs[2]) : new PVector(0, 0, 1);
  direction.normalize();
  float depth = ifcFloat(e.attrs[3]) * ifcLengthUnitScale;

  PVector extrusionOffset = solidFrame.toWorldVector(direction);
  extrusionOffset.mult(depth);

  // This importer's own parametric-shape ("ifcShape") extraParams
  // capture - merged into this same
  // product's own extraParams (ifcCurrentProductExtraParams) before any
  // of this extrusion's own faces are queued below, so every one of
  // them (top/bottom cap, every side face) picks it up the same
  // ambient-global way they already pick up GlobalId/Name/Description/
  // ObjectType (ifcProductToExtraParams()) - see
  // ifcCaptureExtrudedAreaSolidShape()'s own comment for exactly what
  // this keeps and why.
  ifcCaptureExtrudedAreaSolidShape(profile2D, solidFrame, extrusionOffset, productFrame, cx, cy, cz, sx, sy, sz);

  int n = profile2D.size();
  PVector[] bottom = new PVector[n];
  PVector[] top = new PVector[n];
  for (int i = 0; i < n; i++) {
    float[] p = profile2D.get(i);
    PVector local = solidFrame.toWorldPoint(p[0], p[1], 0); // still local to the product, not world yet
    bottom[i] = local;
    top[i] = PVector.add(local, extrusionOffset);
  }

  // Two end caps, opposite winding so their normals face outward in
  // opposite directions, plus one 4-point side face per profile edge -
  // the same shape Create3D.add_Mesh4()/"Mesh4" would build by hand.
  ArrayList<PVector> topCap = new ArrayList<PVector>();
  for (int i = 0; i < n; i++) topCap.add(top[i]);
  ifcEmitFace(topCap, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);

  ArrayList<PVector> bottomCap = new ArrayList<PVector>();
  for (int i = n - 1; i >= 0; i--) bottomCap.add(bottom[i]);
  ifcEmitFace(bottomCap, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);

  for (int i = 0; i < n; i++) {
    int j = (i + 1) % n;
    ArrayList<PVector> side = new ArrayList<PVector>();
    side.add(bottom[i]);
    side.add(bottom[j]);
    side.add(top[j]);
    side.add(top[i]);
    ifcEmitFace(side, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
  }
}

// Captures this one IfcExtrudedAreaSolid's own profile + plane +
// extrusion as a new "ifcShape" extraParams key, additive to this
// importer's own GlobalId/Name/Description/ObjectType capture
// (ifcProductToExtraParams()) already sitting in
// ifcCurrentProductExtraParams by the time this runs. For export-fidelity
// only - exportIfc.pde's own ifcValidateShapeForExport()/
// ifcWriteExtrusionShape() are the one place in this app that reads this
// key back, to regenerate a true IfcExtrudedAreaSolid (rather than a flat
// mesh) when re-exporting; nothing else in this app reads it, so outside
// of that one round trip it's inert cargo the same way GlobalId/Name are.
//
// What's kept, and why it's enough to exactly reconstruct the same
// mesh later, with no further transform math needed on the way back
// out: `profile2D` (already a plain, format-agnostic closed polygon in
// its own local 2D plane - ifcProfilePoints() already flattens both
// IfcRectangleProfileDef and IfcArbitraryClosedProfileDef down to this
// same shape, so there's no separate "profile type" to remember) is
// stored as-is, verbatim. Everything that locates and orients that
// profile in SPACE (solidFrame's own origin/axes, extrusionOffset) is
// instead captured as four already-fully-transformed REFERENCE POINTS,
// in this app's own final world/scene coordinates (i.e. already carried
// through productFrame's own placement AND this import's own cx/cy/cz/
// sx/sy/sz, via ifcLocalToAppPoint() - the exact same point-transform
// every one of this extrusion's own real faces, just below, goes
// through) rather than as a symbolic placement (origin+axes+direction+
// depth) a reader would have to re-compose the same way this importer
// itself does. That choice is deliberate, not just simpler: this
// composition is affine (productFrame's own placement, and this
// import's own translate+per-axis-scale, both are), and for any affine
// map f, f(o + v) - f(o) == (the properly transformed version of v) for
// ANY vector v and base point o - so the difference between two
// TRANSFORMED reference points already IS the correctly transformed
// basis vector/extrusion vector, with no rotation/scale/skew math of
// its own left for a reader (an exporter) to redo or get subtly wrong.
// Concretely, on the way back out: worldPoint(x, y) = origin + x*(xRef -
// origin) + y*(yRef - origin), and its extruded twin is that same point
// plus (extrusionRef - origin) - using `profile2D`'s own original (x, y)
// values unchanged. uAxis/vAxis kept this way are NOT necessarily unit
// length (solidFrame's own axes can themselves carry embedded scale from
// a nested IfcMappedItem - ifcAxis2Placement3DToFrame()'s own "scale"
// parameter) and the extrusion vector already encodes BOTH direction and
// depth together, matching exactly what this importer's own `bottom`/
// `top` arrays, just below, actually use.
//
// Guarded by `importExtraParams` (same as every other import-side
// extraParams capture) and by "only the FIRST extrusion a product's own
// Representation contains sets this" (a product with more than one
// IfcExtrudedAreaSolid representation item - uncommon, but not
// prohibited - keeps just its first one here; every one of its own
// faces, from every representation item, still imports as real
// geometry either way, same as today - this key is export-fidelity
// cargo, not something any face is ever dropped over).
void ifcCaptureExtrudedAreaSolidShape (ArrayList<float[]> profile2D, IfcFrame solidFrame, PVector extrusionOffset,
  IfcFrame productFrame, float cx, float cy, float cz, float sx, float sy, float sz) {

  if (!importExtraParams) return;

  JSONObject obj = extraParamsToJSONObject(ifcCurrentProductExtraParams);
  if (obj.hasKey("ifcShape")) return; // first extrusion wins - this product's own extraParams already carries one

  PVector originLocal = solidFrame.toWorldPoint(0, 0, 0);
  PVector xRefLocal = solidFrame.toWorldPoint(1, 0, 0);
  PVector yRefLocal = solidFrame.toWorldPoint(0, 1, 0);
  PVector extrusionRefLocal = PVector.add(originLocal, extrusionOffset);

  PVector origin = ifcLocalToAppPoint(originLocal, productFrame, cx, cy, cz, sx, sy, sz);
  PVector xRef = ifcLocalToAppPoint(xRefLocal, productFrame, cx, cy, cz, sx, sy, sz);
  PVector yRef = ifcLocalToAppPoint(yRefLocal, productFrame, cx, cy, cz, sx, sy, sz);
  PVector extrusionRef = ifcLocalToAppPoint(extrusionRefLocal, productFrame, cx, cy, cz, sx, sy, sz);

  JSONArray profile = new JSONArray();
  for (float[] p : profile2D) {
    JSONArray pt = new JSONArray();
    pt.append(p[0]);
    pt.append(p[1]);
    profile.append(pt);
  }

  JSONObject shape = new JSONObject();
  shape.setString("type", "extrudedAreaSolid");
  shape.setJSONArray("profile", profile);
  shape.setJSONArray("origin", ifcVectorToJSONArray(origin));
  shape.setJSONArray("uAxis", ifcVectorToJSONArray(PVector.sub(xRef, origin)));
  shape.setJSONArray("vAxis", ifcVectorToJSONArray(PVector.sub(yRef, origin)));
  shape.setJSONArray("extrusion", ifcVectorToJSONArray(PVector.sub(extrusionRef, origin)));

  obj.setJSONObject("ifcShape", shape);
  ifcCurrentProductExtraParams = extraParamsFromJSONObject(obj);
}

JSONArray ifcVectorToJSONArray (PVector v) {
  JSONArray a = new JSONArray();
  a.append(v.x);
  a.append(v.y);
  a.append(v.z);
  return a;
}

void ifcProcessRepresentationItem (HashMap<Integer, StepEntity> ents, int itemId, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  StepEntity e = ents.get(itemId);
  if (e == null) {
    ifcNoteSkipped("missing representation item");
    return;
  }

  if (e.type.equals("IFCFACETEDBREP") || e.type.equals("IFCADVANCEDBREP")) {
    if (e.attrs.length > 0) {
      ifcProcessShell(ents, ifcRefId(e.attrs[0]), productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    }
    return;
  }

  if (e.type.equals("IFCSHELLBASEDSURFACEMODEL")) {
    if (e.attrs.length > 0) {
      for (String shellRef : ifcListTokens(e.attrs[0])) {
        ifcProcessShell(ents, ifcRefId(shellRef), productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
      }
    }
    return;
  }

  if (e.type.equals("IFCPOLYGONALFACESET")) {
    ifcProcessPolygonalFaceSet(ents, e, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    return;
  }

  // IfcTriangulatedIrregularNetwork (a TIN - the usual shape of an
  // IfcSite's own topography/terrain surface) is a subtype of
  // IfcTriangulatedFaceSet that only appends one more attribute
  // (Flags, a per-triangle breakline/boundary marker this importer has
  // no use for) after the same Coordinates/Normals/Closed/CoordIndex/
  // PnIndex attributes - so the exact same reader handles both.
  if (e.type.equals("IFCTRIANGULATEDFACESET") || e.type.equals("IFCTRIANGULATEDIRREGULARNETWORK")) {
    ifcProcessTriangulatedFaceSet(ents, e, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    return;
  }

  if (e.type.equals("IFCEXTRUDEDAREASOLID")) {
    ifcProcessExtrudedAreaSolid(ents, e, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    return;
  }

  // Container items that just wrap/offset one more representation item
  // layer: pass straight through rather than counting them as skipped.
  if (e.type.equals("IFCGEOMETRICSET") || e.type.equals("IFCGEOMETRICCURVESET")) {
    if (e.attrs.length > 0) {
      for (String ref : ifcListTokens(e.attrs[0])) {
        ifcProcessRepresentationItem(ents, ifcRefId(ref), productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
      }
    }
    return;
  }

  if (e.type.equals("IFCMAPPEDITEM")) {
    ifcProcessMappedItem(ents, e, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    return;
  }

  // IfcBooleanResult/IfcBooleanClippingResult - how a door/window
  // opening gets cut into a wall or slab (Operator(0) is normally
  // .DIFFERENCE., FirstOperand(1) the wall/slab's own solid,
  // SecondOperand(2) the opening's own void shape, or a half-space for
  // a simpler planar clip). Full CSG evaluation - a general, robust 3D
  // solid difference - is a serious computational-geometry undertaking
  // in its own right and well out of scope for an importer like this
  // one. Instead, only FirstOperand is processed, so the wall/slab
  // still shows up as real geometry rather than being skipped outright
  // (the alternative, before this) - just without its opening actually
  // cut out, counted in ifcImportUncutOpeningCount for transparency
  // rather than silently left looking identical to a wall that was
  // never meant to have one. Recursing back into this same function
  // handles a FirstOperand that's itself another boolean result too -
  // several openings cut one after another, common for a wall with
  // more than one window - up to ifcBooleanResultDepth's own cap,
  // guarding against a pathological/cyclic chain the same way
  // ifcMappedItemDepth does for IfcMappedItem.
  if (e.type.equals("IFCBOOLEANRESULT") || e.type.equals("IFCBOOLEANCLIPPINGRESULT")) {
    if (e.attrs.length >= 2 && ifcBooleanResultDepth <= 100) {
      ifcImportUncutOpeningCount++;
      ifcBooleanResultDepth++;
      ifcProcessRepresentationItem(ents, ifcRefId(e.attrs[1]), productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
      ifcBooleanResultDepth--;
    } else {
      ifcNoteSkipped(e.type);
    }
    return;
  }

  // A standalone line/arc/curve ("annotation") representation item -
  // see IFC_IMPORT_CURVES' own comment for what this covers and why
  // it's off by default. Checked last, after every real-geometry case
  // above, so turning this on never changes how any of those are
  // handled - only what happens to a type none of them already claimed.
  // ifcEmitCurve() stages the result rather than importing it straight
  // away - see ifcPendingCurvePoints' own comment for why that has to
  // wait until after this import's own faces are flushed.
  if (ifcImportCurves) {
    ArrayList<PVector> curvePts = ifcCurveLocalPoints(ents, e, 0);
    if (curvePts != null) {
      ifcEmitCurve(curvePts, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt);
      return;
    }
  }

  ifcNoteSkipped(e.type); // swept curves, etc. - see file header
}

// IfcMappedItem: a "family/type" instance - the same shared geometry
// (MappingSource -> an IfcRepresentationMap) reused, positioned and
// scaled differently (MappingTarget, a IfcCartesianTransformationOperator3D)
// at every place it's used - commonly how a BIM authoring tool exports a
// repeated block like a door, window or piece of furniture.
//
// Resolving one fully means composing two placements: the mapping
// target (how this particular instance is positioned/scaled) and the
// inverse of the IfcRepresentationMap's own MappingOrigin (the local
// placement the shared geometry was originally authored against). This
// deliberately only applies the first: MappingOrigin is assumed to be
// the identity placement (origin at (0,0,0), default axes) rather than
// inverted and composed in, true for the large majority of real-world
// exporters (Revit/ArchiCAD/Tekla, among others, always emit an
// identity MappingOrigin in practice) - a file whose MappingOrigin
// genuinely isn't identity will see that block's instances offset by
// whatever that placement was.
void ifcProcessMappedItem (HashMap<Integer, StepEntity> ents, StepEntity e, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  if (ifcMappedItemDepth > 6) {
    ifcNoteSkipped("IfcMappedItem nested too deeply");
    return;
  }
  if (e.attrs.length < 2) {
    ifcNoteSkipped("malformed IfcMappedItem");
    return;
  }

  StepEntity repMap = ifcResolve(ents, e.attrs[0]);
  if (repMap == null || !repMap.type.equals("IFCREPRESENTATIONMAP") || repMap.attrs.length < 2) {
    ifcNoteSkipped("IfcMappedItem with missing/unrecognized MappingSource");
    return;
  }

  IfcFrame mapFrame = ifcCartesianTransformToFrame(ents, ifcResolve(ents, e.attrs[1]));
  IfcFrame combinedFrame = ifcComposeFrame(productFrame, mapFrame);

  int mappedShapeRepId = ifcRefId(repMap.attrs[1]);

  ifcMappedItemDepth++;
  ifcProcessShapeRepresentation(ents, mappedShapeRepId, combinedFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
  ifcMappedItemDepth--;
}

void ifcProcessShapeRepresentation (HashMap<Integer, StepEntity> ents, int repId, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  StepEntity rep = ents.get(repId);
  if (rep == null || !rep.type.equals("IFCSHAPEREPRESENTATION") || rep.attrs.length < 4) {
    ifcNoteSkipped("missing/unrecognized IfcShapeRepresentation");
    return;
  }
  for (String itemRef : ifcListTokens(rep.attrs[3])) {
    int itemId = ifcRefId(itemRef);
    if (itemId >= 0) {
      ifcProcessRepresentationItem(ents, itemId, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    }
  }
}

void ifcProcessProductRepresentation (HashMap<Integer, StepEntity> ents, int repId, IfcFrame productFrame,
  float cx, float cy, float cz, float sx, float sy, float sz,
  int m, int tes, int lyr, int vsb, int wgt, int clz) {

  StepEntity e = ents.get(repId);
  if (e == null) {
    ifcNoteSkipped("missing product representation");
    return;
  }

  if (e.type.equals("IFCPRODUCTDEFINITIONSHAPE")) {
    if (e.attrs.length < 3) return;
    for (String repRef : ifcListTokens(e.attrs[2])) {
      int shapeRepId = ifcRefId(repRef);
      if (shapeRepId >= 0) {
        ifcProcessShapeRepresentation(ents, shapeRepId, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
      }
    }
    return;
  }

  if (e.type.equals("IFCSHAPEREPRESENTATION")) { // defensive: not per spec, but harmless if ever seen directly
    ifcProcessShapeRepresentation(ents, repId, productFrame, cx, cy, cz, sx, sy, sz, m, tes, lyr, vsb, wgt, clz);
    return;
  }

  ifcNoteSkipped("unrecognized product representation (" + e.type + ")");
}

// Every IfcProduct subtype (IfcWall, IfcSlab, IfcDoor, IfcColumn, ...)
// shares the same fixed attribute prefix inherited from IfcRoot/
// IfcObject/IfcProduct: GlobalId(0), OwnerHistory(1), Name(2),
// Description(3), ObjectType(4), ObjectPlacement(5), Representation(6)
// - whatever a particular subtype adds (e.g. IfcWall's own Tag) always
// comes after index 6. So rather than hand-listing every IfcWall/
// IfcSlab/IfcDoor/... subtype name, this recognizes "a product this
// importer could do something with" structurally: not a relationship
// (IfcRel...), not a type definition (IfcXxxType - see below), not one
// of the non-geometry types above, and shaped like an IfcProduct.
//
// IfcXxxType entities (IfcBuildingElementProxyType, IfcFurnitureType,
// IfcWallType, IfcDoorType, ...) are *definitions* a project's own
// placed instances can share - never themselves a placed instance - but
// happen to share IfcRoot's same Name/Description prefix, and are
// numerous enough (attrs.length >= 7 easily) to otherwise pass this
// same structural check. ifcLooksLikeImportableProduct() below was
// already safe from these (a type's own attrs[6], HasPropertySets or
// RepresentationMaps depending on exact subtype, is always a list -
// "(#...)" - never a single reference starting with "#"), but every
// Name/ObjectType-driven exception elsewhere (ifcLooksLikeATree(),
// ifcLooksLikeAPerson(), ...) that checks ifcLooksLikeAProduct() alone,
// without also requiring a real Representation, was not: checked
// against a real Revit export, its own IfcBuildingElementProxyType
// entities for "RPC Female:YinYin" and "RPC Male:Alex" (the type
// definitions, not either's own several placed instances) were being
// counted and placed as two extra, bogus people, and the same file's
// own RPC tree types were inflating ifcImportTreeCount by exactly the
// same mechanism (7 tree types counted alongside 16 real tree
// instances). Excluding every *TYPE entity structurally, right here,
// fixes every one of these at once rather than one Name/ObjectType
// exception function at a time.
boolean ifcLooksLikeAProduct (StepEntity e) {
  if (e.attrs.length < 7) return false;
  if (!e.type.startsWith("IFC")) return false;
  if (e.type.startsWith("IFCREL")) return false;
  if (e.type.endsWith("TYPE")) return false;
  return !ifcNonGeometryProductTypes.contains(e.type);
}

// The further, geometry-specific requirement most products need: an
// explicit Representation reference - everything this importer does
// with Faces/materials needs one. A tree is the one exception (see
// ifcLooksLikeATree() above): it's still placed from just its name and
// placement even with Representation == $, so the product-collection
// loop in import_objects_IFC() checks ifcLooksLikeAProduct() plus
// ifcLooksLikeATree() directly for that case, rather than through this.
boolean ifcLooksLikeImportableProduct (StepEntity e) {
  return ifcLooksLikeAProduct(e) && e.attrs[6].trim().startsWith("#");
}

// ---------------------------------------------------------------------
// Material assignment: a product's actual associated IfcMaterial (an
// IfcRelAssociatesMaterial relationship, usually by way of
// IfcMaterialLayerSetUsage for walls/slabs, IfcMaterialProfileSetUsage
// for beams/columns, or IfcMaterialConstituentSet for anything made of
// several named materials at once) is read and its name matched,
// keyword-style, against the materials.pde entries above. A product
// with no material association, or one whose name doesn't match any
// known keyword, falls back to the caller's normal m/cycling choice
// instead - this only ever opts a product IN to a specific color, never
// guesses one.
// ---------------------------------------------------------------------

// Strips one layer of STEP '...' string-literal quoting (with '' as an
// escaped quote inside one), e.g. IfcMaterial.Name's own raw token.
String ifcUnquote (String token) {
  token = token.trim();
  if (token.length() >= 2 && token.startsWith("'") && token.endsWith("'")) {
    return token.substring(1, token.length() - 1).replace("''", "'");
  }
  return token;
}

// ---------------------------------------------------------------------
// This importer's own extraParams capture - an IfcProduct's own GlobalId/Name/
// Description/ObjectType (the fixed IfcRoot/IfcObject/IfcProduct
// attribute prefix every subtype shares - see
// ifcLooksLikeImportableProduct()'s own comment for the full list and
// why index 0/2/3/4 are always these, regardless of which concrete
// IfcWall/IfcSlab/IfcDoor/... subtype e actually is), same fields the
// IFC import-options dialog's own checkbox label already names
// (fileSelected.pde's ifcShowImportOptionsDialog()).
// ---------------------------------------------------------------------

// This product's own attrs[index], unquoted and IFC-null-checked - null
// (not "") whenever the attribute is missing entirely (a malformed/
// truncated entity), the STEP "$" token (IFC's own "this attribute is
// unset" marker - see ifcProcessMappedItem()'s own scale-token check for
// the same ".equals(\"$\")" pattern), or unquotes down to an empty
// string (an explicit '' - a Name/Description some authoring tools do
// write as present-but-blank, treated the same as absent here, same
// "don't emit a known-empty value" policy ifcProductToExtraParams()
// below follows as a whole).
String ifcAttrString (StepEntity e, int index) {
  if (e == null || e.attrs.length <= index) return null;
  String raw = e.attrs[index].trim();
  if (raw.length() == 0 || raw.equals("$")) return null;
  String unquoted = ifcUnquote(raw);
  return (unquoted.length() == 0) ? null : unquoted;
}

// Builds one IfcProduct's raw extraParams string from its own GlobalId/
// Name/Description/ObjectType - gated by the shared importExtraParams
// checkbox (fileSelected.pde), same "" (this field's own default/
// "nothing here" value) whenever that's unchecked, e is null, or none of
// the four attributes actually has a value, that every other importer's
// own equivalent (geojsonPropertiesToExtraParams()/dxfEntityToExtraParams()/
// ...) already follows. Each key is present only when that attribute
// itself has a value - a product with a GlobalId but no Name/
// Description/ObjectType set (common - those three are all optional in
// IFC) gets a single-key object, not three empty-string keys alongside
// it.
String ifcProductToExtraParams (StepEntity e) {
  if (!importExtraParams || e == null) return "";

  String globalId = ifcAttrString(e, 0);
  String name = ifcAttrString(e, 2);
  String description = ifcAttrString(e, 3);
  String objectType = ifcAttrString(e, 4);

  if (globalId == null && name == null && description == null && objectType == null) return "";

  JSONObject obj = new JSONObject();
  if (globalId != null) obj.setString("globalId", globalId);
  if (name != null) obj.setString("name", name);
  if (description != null) obj.setString("description", description);
  if (objectType != null) obj.setString("objectType", objectType);
  return obj.toString();
}

// Takes the first resolvable material name out of a list of refs
// (IfcMaterialLayer/IfcMaterialProfile/IfcMaterialConstituent/IfcMaterial
// refs, however this particular wrapper type names its members) - "the
// first layer/constituent" is a practical stand-in for "the material",
// not a claim about which one visually dominates the surface.
String ifcMaterialNameFromRefList (HashMap<Integer, StepEntity> ents, String listAttr, int depth) {
  for (String ref : ifcListTokens(listAttr)) {
    String name = ifcMaterialName(ents, ifcRefId(ref), depth + 1);
    if (name != null) return name;
  }
  return null;
}

// Resolves a RelatingMaterial reference (or anything it points through)
// down to a plain IfcMaterial's own Name, drilling through the common
// IfcMaterialLayerSetUsage/Set/Layer, IfcMaterialProfileSetUsage/Set/
// Profile, IfcMaterialConstituentSet/Constituent and IfcMaterialList
// wrapper chains - depth-capped against a pathological/cyclic
// reference. Returns null, rather than guessing, for anything else
// (IfcMaterialDefinitionRepresentation and friends - style/rendering
// data this importer has no use for).
String ifcMaterialName (HashMap<Integer, StepEntity> ents, int entityId, int depth) {
  if (depth > 6 || entityId < 0) return null;
  StepEntity e = ents.get(entityId);
  if (e == null) return null;

  if (e.type.equals("IFCMATERIAL")) {
    return e.attrs.length > 0 ? ifcUnquote(e.attrs[0]) : null;
  }
  if (e.type.equals("IFCMATERIALLAYER") || e.type.equals("IFCMATERIALPROFILE")) {
    return e.attrs.length > 0 ? ifcMaterialName(ents, ifcRefId(e.attrs[0]), depth + 1) : null;
  }
  if (e.type.equals("IFCMATERIALCONSTITUENT")) {
    return e.attrs.length > 2 ? ifcMaterialName(ents, ifcRefId(e.attrs[2]), depth + 1) : null;
  }
  if (e.type.equals("IFCMATERIALLAYERSET")) {
    return e.attrs.length > 0 ? ifcMaterialNameFromRefList(ents, e.attrs[0], depth) : null;
  }
  if (e.type.equals("IFCMATERIALPROFILESET") || e.type.equals("IFCMATERIALCONSTITUENTSET")) {
    return e.attrs.length > 2 ? ifcMaterialNameFromRefList(ents, e.attrs[2], depth) : null;
  }
  if (e.type.equals("IFCMATERIALLIST")) {
    return e.attrs.length > 0 ? ifcMaterialNameFromRefList(ents, e.attrs[0], depth) : null;
  }
  if (e.type.equals("IFCMATERIALLAYERSETUSAGE") || e.type.equals("IFCMATERIALPROFILESETUSAGE")) {
    return e.attrs.length > 0 ? ifcMaterialName(ents, ifcRefId(e.attrs[0]), depth + 1) : null;
  }
  return null;
}

// One pass over every IFCRELASSOCIATESMATERIAL in the file, building a
// productId -> material-name lookup - far cheaper than re-walking the
// relationship graph for every product individually. IfcRelAssociates'
// own attribute order: GlobalId(0), OwnerHistory(1), Name(2),
// Description(3), RelatedObjects(4); IfcRelAssociatesMaterial adds
// RelatingMaterial(5).
HashMap<Integer, String> ifcBuildProductMaterialNames (HashMap<Integer, StepEntity> ents) {
  HashMap<Integer, String> result = new HashMap<Integer, String>();
  for (StepEntity e : ents.values()) {
    if (!e.type.equals("IFCRELASSOCIATESMATERIAL") || e.attrs.length < 6) continue;
    String name = ifcMaterialName(ents, ifcRefId(e.attrs[5]), 0);
    if (name == null) continue;
    for (String ref : ifcListTokens(e.attrs[4])) {
      int productId = ifcRefId(ref);
      if (productId >= 0) result.put(productId, name);
    }
  }
  return result;
}

// Pulls the bare numeric value out of a select/defined-type-wrapped STEP
// attribute like "IFCPOSITIVERATIOMEASURE(0.25)" - IfcPropertySingle
// Value.NominalValue is written as exactly this (the wrapper type name
// plus its one value in parens), never a bare number on its own, so a
// generic "first parenthesized number" extraction is both sufficient and
// correct here. Returns null - not a guess - when the attribute is
// absent/null or isn't shaped that way (e.g. "$" for an unset optional
// property), so callers can tell "no value" from "value of 0".
Float ifcSelectTypeRealValue (String rawAttr) {
  if (rawAttr == null) return null;
  // Named openParen/closeParen, not open/close - "open" alone trips a
  // Processing 4.5.x PDE-preprocessor regression that misparses it as a
  // reserved/contextual keyword wherever it appears as a plain
  // identifier (variable or method name alike - see
  // https://github.com/processing/processing4/issues/1326, filed
  // against a method named open()), even though it's an entirely
  // ordinary Java identifier to javac itself - this file's own other
  // indexOf('(')/lastIndexOf(')') call sites (ifcMaterialName() and
  // friends) dodge it only because none of them happened to name the
  // result "open".
  int openParen = rawAttr.indexOf('(');
  int closeParen = rawAttr.lastIndexOf(')');
  if (openParen < 0 || closeParen <= openParen) return null;
  try {
    return Float.parseFloat(rawAttr.substring(openParen + 1, closeParen).trim());
  }
  catch (Exception ex) {
    return null;
  }
}

// One pass over every IFCPROPERTYSET in the file, building a
// propertySetId -> PhaseRatio-value lookup - this exporter's own
// "Pset_SolarchvisionPhase" property set (exportIfc.pde's own
// "PhaseRatio property set" comment), identified purely by its one
// IfcPropertySingleValue being named "PhaseRatio" (NOT by the property
// set's own Name - this app's own importer, like ifcAttrString()'s own
// comment already notes elsewhere, treats GlobalId/Name/etc. as opaque
// strings and never requires an exact match on this exporter's own
// chosen Pset name, so a PhaseRatio property under any differently-named
// property set - hand-authored, or from a future version of this
// exporter - is still read back correctly). IfcPropertySet's own
// attribute order: GlobalId(0), OwnerHistory(1), Name(2), Description(3),
// HasProperties(4). IfcPropertySingleValue's own: Name(0), Description(1),
// NominalValue(2), Unit(3).
HashMap<Integer, Float> ifcBuildPropertySetPhaseRatios (HashMap<Integer, StepEntity> ents) {
  HashMap<Integer, Float> result = new HashMap<Integer, Float>();
  for (StepEntity e : ents.values()) {
    if (!e.type.equals("IFCPROPERTYSET") || e.attrs.length < 5) continue;
    for (String ref : ifcListTokens(e.attrs[4])) {
      StepEntity prop = ifcResolve(ents, ref);
      if (prop == null || !prop.type.equals("IFCPROPERTYSINGLEVALUE") || prop.attrs.length < 3) continue;
      if (!"PhaseRatio".equals(ifcAttrString(prop, 0))) continue;
      Float value = ifcSelectTypeRealValue(prop.attrs[2]);
      if (value != null) result.put(e.id, value);
      break; // this property set's own PhaseRatio found - no need to keep scanning its other properties
    }
  }
  return result;
}

// One pass over every IFCRELDEFINESBYPROPERTIES in the file, building a
// productId -> PhaseRatio lookup - the same two-step, productId-keyed
// shape ifcBuildProductMaterialNames() above already uses for
// IFCRELASSOCIATESMATERIAL/IfcMaterial, just via IfcPropertySet instead
// of IfcMaterial as the thing actually carrying the value
// (ifcBuildPropertySetPhaseRatios() above resolves that half).
// IfcRelDefinesByProperties' own attribute order: GlobalId(0),
// OwnerHistory(1), Name(2), Description(3), RelatedObjects(4) (inherited
// from IfcRelDefines - same position IfcRelAssociates' own RelatedObjects
// sits at, this file's own established convention), RelatingProperty
// Definition(5). Consulted once per product in import_objects_IFC()'s
// own per-product loop, the same productMaterialNames.get(id) call site
// - see ifcCurrentProductPhaseRatio's own comment.
HashMap<Integer, Float> ifcBuildProductPhaseRatios (HashMap<Integer, StepEntity> ents) {
  HashMap<Integer, Float> propertySetRatios = ifcBuildPropertySetPhaseRatios(ents);
  HashMap<Integer, Float> result = new HashMap<Integer, Float>();
  for (StepEntity e : ents.values()) {
    if (!e.type.equals("IFCRELDEFINESBYPROPERTIES") || e.attrs.length < 6) continue;
    Float ratio = propertySetRatios.get(ifcRefId(e.attrs[5]));
    if (ratio == null) continue;
    for (String ref : ifcListTokens(e.attrs[4])) {
      int productId = ifcRefId(ref);
      if (productId >= 0) result.put(productId, ratio);
    }
  }
  return result;
}

// Keyword match against a resolved material name, ordered so a name
// that happens to match more than one group (e.g. "Steel stud with batt
// insulation") resolves to its first/most specific hit rather than its
// last. Returns null - not a guess - when nothing matches, so the
// caller falls back to its normal material choice.
Integer ifcMaterialNameToConstant (String rawName) {
  if (rawName == null) return null;
  String name = rawName.toLowerCase();

  if (name.contains("concrete")) return IFC_MATERIAL_CONCRETE;
  if (name.contains("steel") || name.contains("metal") || name.contains("rebar")
    || name.contains("aluminium") || name.contains("aluminum") || name.contains("iron")) return IFC_MATERIAL_STEEL;
  if (name.contains("timber") || name.contains("wood") || name.contains("plywood") || name.contains("lumber")) return IFC_MATERIAL_TIMBER;
  if (name.contains("masonry") || name.contains("brick") || name.contains("block")
    || name.contains("cmu") || name.contains("stone")) return IFC_MATERIAL_MASONRY;
  if (name.contains("insulation")) return IFC_MATERIAL_INSULATION;
  if (name.contains("pvc") || name.contains("plastic") || name.contains("conduit") || name.contains("pipe")) return IFC_MATERIAL_MEP;
  if (name.contains("soil") || name.contains("earth") || name.contains("backfill") || name.contains("excavation")) return IFC_MATERIAL_EARTH;
  if (name.contains("glass") || name.contains("glazing")) return IFC_MATERIAL_GLASS;

  return null;
}

// ---------------------------------------------------------------------
// Units: a raw length value in the file is almost never already in
// metres - metric files commonly declare millimetres, and
// US/imperial-authored files declare feet or inches via a conversion-
// based unit - so every length this importer reads needs converting.
// ifcLengthUnitScale (see its own declaration above) is detected here,
// once per import, from IfcProject.UnitsInContext, and applied inside
// ifcPointFromCoords() for every coordinate/direction, plus wherever a
// profile dimension or extrusion depth is read directly as a number
// (see ifcProfilePoints()'s IfcRectangleProfileDef case and
// ifcProcessExtrudedAreaSolid()).
// ---------------------------------------------------------------------

// IfcProject (IFC4's IfcContext base attrs): GlobalId(0), OwnerHistory(1),
// Name(2), Description(3), ObjectType(4), LongName(5), Phase(6),
// RepresentationContexts(7), UnitsInContext(8) - not an IfcProduct
// (no ObjectPlacement/Representation), so ifcLooksLikeImportableProduct
// never matches it; found here by type instead.
float ifcDetectLengthUnitScale (HashMap<Integer, StepEntity> ents) {
  StepEntity project = null;
  for (StepEntity e : ents.values()) {
    if (e.type.equals("IFCPROJECT")) {
      project = e;
      break;
    }
  }
  if (project == null || project.attrs.length < 9) return 1;

  StepEntity unitAssignment = ifcResolve(ents, project.attrs[8]);
  if (unitAssignment == null || !unitAssignment.type.equals("IFCUNITASSIGNMENT") || unitAssignment.attrs.length == 0) return 1;

  for (String unitRef : ifcListTokens(unitAssignment.attrs[0])) {
    Float scale = ifcLengthUnitToMetresScale(ents, ifcResolve(ents, unitRef));
    if (scale != null) return scale;
  }
  return 1; // no declared length unit found - assume the file is already in metres
}

// The to-metres multiplier for one IfcUnitAssignment member, if it's
// the project's length unit - null for anything else (a different
// UnitType such as area/volume/plane angle, or a unit kind this
// importer doesn't resolve, e.g. IfcDerivedUnit).
Float ifcLengthUnitToMetresScale (HashMap<Integer, StepEntity> ents, StepEntity unit) {
  if (unit == null) return null;

  if (unit.type.equals("IFCSIUNIT")) {
    // IfcSIUnit: Dimensions(0), UnitType(1), Prefix(2, optional), Name(3).
    if (unit.attrs.length < 4 || !unit.attrs[1].trim().equals(".LENGTHUNIT.")) return null;
    return ifcSiPrefixScale(unit.attrs[2].trim());
  }

  if (unit.type.equals("IFCCONVERSIONBASEDUNIT") || unit.type.equals("IFCCONVERSIONBASEDUNITWITHOFFSET")) {
    // IfcConversionBasedUnit: Dimensions(0), UnitType(1), Name(2),
    // ConversionFactor(3) - a ref to an IfcMeasureWithUnit. The *WithOffset
    // subtype only adds a ConversionOffset after this, so the index is
    // the same for both. Used for feet/inches/etc.
    if (unit.attrs.length < 4 || !unit.attrs[1].trim().equals(".LENGTHUNIT.")) return null;
    StepEntity measureWithUnit = ifcResolve(ents, unit.attrs[3]);
    if (measureWithUnit == null || !measureWithUnit.type.equals("IFCMEASUREWITHUNIT") || measureWithUnit.attrs.length < 2) return null;
    // ValueComponent(0) is a typed numeric value (e.g. "IFCLENGTHMEASURE(0.3048)"
    // for 'foot'); UnitComponent(1), the unit it's relative to, is assumed
    // to be a plain metre (scale 1) rather than recursively resolved -
    // true for the large majority of real-world files, where a
    // conversion-based unit is defined directly against the SI base unit.
    return ifcTypedValueNumber(measureWithUnit.attrs[0]);
  }

  return null;
}

float ifcSiPrefixScale (String prefixToken) {
  if (!prefixToken.startsWith(".")) return 1; // "$" - no prefix - the bare SI unit (metre)
  switch (prefixToken) {
    case ".EXA.":   return 1e18;
    case ".PETA.":  return 1e15;
    case ".TERA.":  return 1e12;
    case ".GIGA.":  return 1e9;
    case ".MEGA.":  return 1e6;
    case ".KILO.":  return 1e3;
    case ".HECTO.": return 1e2;
    case ".DECA.":  return 1e1;
    case ".DECI.":  return 1e-1;
    case ".CENTI.": return 1e-2;
    case ".MILLI.": return 1e-3;
    case ".MICRO.": return 1e-6;
    case ".NANO.":  return 1e-9;
    case ".PICO.":  return 1e-12;
    case ".FEMTO.": return 1e-15;
    case ".ATTO.":  return 1e-18;
    default:        return 1; // an exponent-only prefix (e.g. .KIBI. etc.) - not length-relevant in practice
  }
}

// Pulls the number out of a typed value token - "IFCLENGTHMEASURE(0.3048)"
// becomes 0.3048 - or parses it directly if it's already a bare number.
float ifcTypedValueNumber (String token) {
  token = token.trim();
  int paren = token.indexOf('(');
  if (paren >= 0 && token.endsWith(")")) {
    return ifcFloat(token.substring(paren + 1, token.length() - 1));
  }
  return ifcFloat(token);
}

// ---------------------------------------------------------------------
// Trees: IFC has no single dedicated entity for a tree (unlike a
// window or a wall) - a tree is typically authored as a generic
// furnishing/proxy/geographic element whose Name or ObjectType just
// says so (e.g. a Revit family instance named "Tree - Deciduous -
// Generic : 30'"). So rather than importing a tree's own (often just a
// low-detail box or cylinder) geometry as Faces, a product whose Name
// or ObjectType names it as a tree is instead placed as one of the
// app's own native 2D billboard trees (allModel2Ds.create("TREES", ...),
// the same thing "Add 2D-Trees on Land"/the "Tree2" command create) at
// that product's own placement origin - a nicer result than a crude
// imported proxy box, and consistent with every other
// product-type-driven choice this importer makes (windows -> glass,
// IfcSite -> earth).
// ---------------------------------------------------------------------

HashSet<String> ifcTreeNameWords = new HashSet<String>(Arrays.asList("tree", "trees"));

// A whole-word match against a product's own Name/ObjectType, not a
// raw substring search - "Street Tree #14" matches ("tree" is its own
// word), "Street Lamp" does not ("street" is never mistaken for
// containing "tree").
boolean ifcNameHasWord (String rawAttr, HashSet<String> words) {
  String text = ifcUnquote(rawAttr);
  if (text == null) return false;
  for (String word : text.toLowerCase().split("[^a-z0-9]+")) {
    if (words.contains(word)) return true;
  }
  return false;
}

// A whole-word match requiring every one of several words to be
// present (in any order), rather than any single one - see
// ifcLooksLikeAPerson()'s own RPC check below for why: "rpc" alone is
// nowhere near specific enough on its own (it also names RPC trees and
// RPC cars, already handled their own ways), but "rpc" together with
// "male"/"female" is - and requiring the conjunction, rather than
// either word alone, avoids "male"/"female" misfiring on an unrelated
// MEP male/female connector/adapter/coupling, a common naming pattern
// that has nothing to do with people.
boolean ifcNameHasAllWords (String rawAttr, HashSet<String> words) {
  String text = ifcUnquote(rawAttr);
  if (text == null) return false;
  HashSet<String> tokens = new HashSet<String>(Arrays.asList(text.toLowerCase().split("[^a-z0-9]+")));
  return tokens.containsAll(words);
}

boolean ifcLooksLikeATree (StepEntity e) {
  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcTreeNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcTreeNameWords)) return true; // ObjectType
  return false;
}

// Looks for a "<number><unit>" height hint in a tree's own Name/
// ObjectType text - common in furniture-family naming conventions
// (e.g. "Tree - Deciduous - Generic : 30'", "Oak 9m", "Pine 4500mm") -
// recognizing metres, millimetres, centimetres, feet (' or ft). Skips
// over any earlier number in the text that isn't followed by a
// recognized unit (so "Tree 2 - Oak 30'" still finds 30', not 2), and
// returns null - not a guess - when nothing parseable is found; the
// caller falls back to a fixed default height the same way "Tree2"'s
// own h=10 default does.
Float ifcParseHeightHint (String rawAttr) {
  String text = ifcUnquote(rawAttr);
  if (text == null) return null;

  int n = text.length();
  for (int i = 0; i < n; i++) {
    if (!Character.isDigit(text.charAt(i))) continue;

    int start = i;
    while (start > 0 && (Character.isDigit(text.charAt(start - 1)) || text.charAt(start - 1) == '.')) start--;
    int end = i;
    while (end + 1 < n && (Character.isDigit(text.charAt(end + 1)) || text.charAt(end + 1) == '.')) end++;

    float value;
    try {
      value = Float.parseFloat(text.substring(start, end + 1));
    }
    catch (Exception ex) {
      i = end;
      continue;
    }

    int unitStart = end + 1;
    if (unitStart < n && text.charAt(unitStart) == ' ') unitStart++;
    String rest = text.substring(unitStart).toLowerCase();

    if (rest.startsWith("mm")) return value * 0.001f;
    if (rest.startsWith("cm")) return value * 0.01f;
    if (rest.startsWith("m") && !rest.startsWith("mm")) return value;
    if (rest.startsWith("'") || rest.startsWith("ft")) return value * 0.3048f;

    i = end; // no recognized unit right after this number - keep scanning
  }
  return null;
}

// ---------------------------------------------------------------------
// Solar devices: PV panels, solar collectors and solar hybrid panels
// always draw with IFC_MATERIAL_SOLAR (material 0) - see that
// constant's own comment for why. Caught either by entity type
// (IfcSolarDevice, see ifcSolarProductTypes above) or, for the many
// files that don't use that IFC4.3 entity, by a Name/ObjectType word
// match - the same whole-word approach ifcNameHasWord() already does
// for trees, just with a different word set.
// ---------------------------------------------------------------------

HashSet<String> ifcSolarNameWords = new HashSet<String>(Arrays.asList(
  "solar", "photovoltaic", "pv"
  ));

boolean ifcLooksLikeASolarDevice (StepEntity e) {
  if (ifcSolarProductTypes.contains(e.type)) return true;
  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcSolarNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcSolarNameWords)) return true; // ObjectType
  return false;
}

// ---------------------------------------------------------------------
// Shading devices: louvers, brise-soleil, shutters, jalousies, awnings
// and other fixed sun-shading elements. Caught either by entity type
// (IfcShadingDevice, IFC4's own dedicated entity for this) or, for any
// IFC2x3 file (the entity didn't exist yet) and plenty of IFC4 ones too,
// by a Name/ObjectType word match - the same mechanism solar devices/
// vegetation/... above already use. See IFC_MATERIAL_STEEL's own use in
// import_objects_IFC()'s material-choice block, and the furniture-
// exclusion bypass in its product-collection loop, for what this
// actually changes.
// ---------------------------------------------------------------------

HashSet<String> ifcShadingDeviceProductTypes = new HashSet<String>(Arrays.asList(
  "IFCSHADINGDEVICE"
  ));

HashSet<String> ifcShadingDeviceNameWords = new HashSet<String>(Arrays.asList(
  "louvre", "louvres", "louver", "louvers", "jalousie", "jalousies",
  "shutter", "shutters", "sunshade", "sunshades", "awning", "awnings",
  "brisesoleil"
  ));

// "Brise Soleil"/"brise-soleil" - two separate words/tokens once split
// (see ifcNameHasWord()'s own [^a-z0-9]+ split, which treats a hyphen
// the same as a space) - so neither "brise" nor "soleil" alone is in
// ifcShadingDeviceNameWords above: each is too generic by itself
// ("soleil" is simply French for "sun") to safely match alone the way
// ifcShadingDeviceNameWords's own single words do, but the two together
// are specific enough - the same tradeoff ifcNameHasAllWords() already
// makes for "washing machine"/"range hood" above.
HashSet<String> ifcBriseSoleilWords = new HashSet<String>(Arrays.asList("brise", "soleil"));

boolean ifcLooksLikeAShadingDevice (StepEntity e) {
  if (ifcShadingDeviceProductTypes.contains(e.type)) return true;
  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcShadingDeviceNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcShadingDeviceNameWords)) return true; // ObjectType
  if (e.attrs.length > 2 && ifcNameHasAllWords(e.attrs[2], ifcBriseSoleilWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasAllWords(e.attrs[4], ifcBriseSoleilWords)) return true; // ObjectType
  return false;
}

// ---------------------------------------------------------------------
// People - human/entourage/scale-figure reference models, usually a
// detailed mesh placed via IfcMappedItem. Caught three ways: IfcActor
// (an unambiguous entity type for this), IfcBuildingElementProxy with
// an ObjectType of "Human", "Entourage" or "Scale Figure" (the common
// Revit convention), or - independently of entity type or ObjectType -
// a product whose own geometry sits on an IfcPresentationLayerAssignment
// named A-PROP-HUMN or A-PROP-ENTS (the AIA CAD layer-naming standard
// for human/entourage props; older, AutoCAD-style exports often tag
// geometry this way instead of, or in addition to, ObjectType). Placed
// as one of the app's own native 2D people (allModel2Ds, the same
// "PEOPLE" kind "Add People on Land"/the "Person" command create) at
// that product's own placement origin - a fixed height (2.5, the same
// constant default "Person" itself always uses, unlike a tree's own
// parsed-or-default height) rather than importing the mapped mesh.
// ---------------------------------------------------------------------

HashSet<String> ifcPersonNameWords = new HashSet<String>(Arrays.asList(
  "human", "entourage"
  ));

// Archvision RPC ("Rich Photorealistic Content") is a widely-used
// Revit/3ds Max plugin for photorealistic entourage - people, cars,
// trees, shrubs - imported into Revit as a generic proxy family and
// named "RPC <Category>:<Specific Name>" (e.g. "RPC Female:YinYin",
// "RPC Male:Alex") on export; the RPC trees already catch via
// ifcTreeNameWords above ("RPC Tree - Deciduous:..." contains "tree"),
// and an RPC car (e.g. "RPC Beetle") is left as real imported geometry
// - just the two human categories need catching here. Checked against
// a real Revit export rather than assumed: that file's own
// IfcBuildingElementProxy instances included exactly these two
// ("RPC Female:YinYin", "RPC Male:Alex"), nothing else RPC-person-like.
// "rpc child"/"rpc person"/"rpc people" are included on the same
// pattern as a reasonable guess at other RPC human categories, not
// themselves confirmed against real export data.
ArrayList<HashSet<String>> ifcRpcPersonWordGroups = new ArrayList<HashSet<String>>(Arrays.asList(
  new HashSet<String>(Arrays.asList("rpc", "male")),
  new HashSet<String>(Arrays.asList("rpc", "female")),
  new HashSet<String>(Arrays.asList("rpc", "child")),
  new HashSet<String>(Arrays.asList("rpc", "person")),
  new HashSet<String>(Arrays.asList("rpc", "people"))
  ));

boolean ifcNameHasRpcPersonPhrase (String rawAttr) {
  for (HashSet<String> words : ifcRpcPersonWordGroups) {
    if (ifcNameHasAllWords(rawAttr, words)) return true;
  }
  return false;
}

HashSet<String> ifcPersonObjectTypeValues = new HashSet<String>(Arrays.asList(
  "human", "entourage", "scale figure"
  ));

HashSet<String> ifcPersonLayerNames = new HashSet<String>(Arrays.asList(
  "a-prop-humn", "a-prop-ents"
  ));

// One pass over every IfcPresentationLayerAssignment in the file,
// collecting the entity id of every item assigned to a human/entourage
// layer (a representation item, or sometimes a whole
// IfcShapeRepresentation) - far cheaper than re-walking every layer
// assignment per product. IfcPresentationLayerAssignment's own
// attribute order: Name(0), Description(1), AssignedItems(2),
// Identifier(3).
HashSet<Integer> ifcBuildPersonLayerItemIds (HashMap<Integer, StepEntity> ents) {
  HashSet<Integer> ids = new HashSet<Integer>();
  for (StepEntity e : ents.values()) {
    if (!e.type.equals("IFCPRESENTATIONLAYERASSIGNMENT") || e.attrs.length < 3) continue;
    String name = ifcUnquote(e.attrs[0]);
    if (name == null || !ifcPersonLayerNames.contains(name.trim().toLowerCase())) continue;
    for (String ref : ifcListTokens(e.attrs[2])) {
      int id = ifcRefId(ref);
      if (id >= 0) ids.add(id);
    }
  }
  return ids;
}

// Whether a product's own Representation - walked the same way
// ifcProcessProductRepresentation()/ifcProcessShapeRepresentation() do,
// just checking membership instead of building geometry - includes
// anything a human/entourage IfcPresentationLayerAssignment claimed
// (see ifcBuildPersonLayerItemIds() above): the IfcShapeRepresentation
// itself, or any one of its own representation items (most often
// exactly the IfcMappedItem the actual mesh comes through).
boolean ifcProductIsOnPersonLayer (HashMap<Integer, StepEntity> ents, int repId, HashSet<Integer> personLayerItemIds) {
  if (personLayerItemIds.isEmpty() || repId < 0) return false;
  StepEntity e = ents.get(repId);
  if (e == null) return false;
  if (personLayerItemIds.contains(repId)) return true;

  if (e.type.equals("IFCPRODUCTDEFINITIONSHAPE") && e.attrs.length >= 3) {
    for (String repRef : ifcListTokens(e.attrs[2])) {
      if (ifcProductIsOnPersonLayer(ents, ifcRefId(repRef), personLayerItemIds)) return true;
    }
    return false;
  }

  if (e.type.equals("IFCSHAPEREPRESENTATION") && e.attrs.length >= 4) {
    for (String itemRef : ifcListTokens(e.attrs[3])) {
      int itemId = ifcRefId(itemRef);
      if (itemId >= 0 && personLayerItemIds.contains(itemId)) return true;
    }
  }

  return false;
}

boolean ifcLooksLikeAPerson (HashMap<Integer, StepEntity> ents, StepEntity e, int repId, HashSet<Integer> personLayerItemIds) {
  if (e.type.equals("IFCACTOR")) return true;

  if (e.type.equals("IFCBUILDINGELEMENTPROXY") && e.attrs.length > 4) {
    String objectType = ifcUnquote(e.attrs[4]);
    if (objectType != null && ifcPersonObjectTypeValues.contains(objectType.trim().toLowerCase())) return true;
  }

  if (e.attrs.length > 2 && ifcNameHasWord(e.attrs[2], ifcPersonNameWords)) return true; // Name
  if (e.attrs.length > 4 && ifcNameHasWord(e.attrs[4], ifcPersonNameWords)) return true; // ObjectType
  if (e.attrs.length > 2 && ifcNameHasRpcPersonPhrase(e.attrs[2])) return true; // Name, e.g. "RPC Female:YinYin"
  if (e.attrs.length > 4 && ifcNameHasRpcPersonPhrase(e.attrs[4])) return true; // ObjectType, same pattern

  return ifcProductIsOnPersonLayer(ents, repId, personLayerItemIds);
}

// {start, start+1, ..., start+count-1} - the same shape Select3D's own
// rangeIds(n) returns ({0, ..., n-1}), just offset to start at an
// arbitrary index instead of always 0, since what needs selecting here
// is a contiguous range somewhere in the middle of allFaces/allModel2Ds
// (everything this import just added), not the whole collection from
// its start the way rangeIds(n) itself assumes.
int[] ifcRangeIdsFrom (int start, int count) {
  int[] ids = new int[max(count, 0)];
  for (int i = 0; i < ids.length; i++) ids[i] = start + i;
  return ids;
}

// Selects everything this one import just produced - every face (and,
// through it, every point a face actually uses - see
// Select3D.get_Face_Vertices()) and every placed tree/person (see
// ifcLooksLikeATree()/ifcLooksLikeAPerson() above) - and rotates that
// selection, as a whole, around the world origin by angleDegrees, about
// Z (Rotate3D.selection's the_Vector=2) - exactly the "select all the
// imported BIM IFC model and rotate them around the origin" IFC_IMPORT_NORTH
// is meant to do. Does nothing - not even touching currentObjectCategory
// or either selection - when angleDegrees is zero: an unrotated IfcSite
// (or no IfcSite at all) means there's nothing to correct for, and a
// zero-degree "rotation" should leave the model and the user's own
// current selection exactly as they were, not just numerically
// equivalent to leaving them alone. Must run after
// ifcFlushPendingGeometry() - baseFaceCount/baseModel2DCount only
// identify this import's own faces/model2Ds once they've actually
// landed in allFaces/allModel2Ds. Temporarily switches
// currentObjectCategory and the FACE/MODEL2D selections to do its own
// rotation, then restores whatever was selected before it ran, so this
// is invisible to the user's own current selection afterward.
void ifcRotateImportedModelToTrueNorth (float angleDegrees, int baseFaceCount, int baseModel2DCount, int basePolylineCount) {
  if (angleDegrees == 0) return; // Don't rotate if the angle is zero.

  int newFaceCount = allFaces.nodes.length - baseFaceCount;
  int newModel2DCount = allModel2Ds.num - baseModel2DCount;
  // allPolylines.nodes.length - basePolylineCount: any line/arc/curve
  // geometry this import just added (see ifcPendingCurvePoints' own
  // comment for why those only land in allPolylines, as real Polylines,
  // well after this import's own faces/model2Ds already have) -
  // deliberately a THIRD count here, not folded into newFaceCount,
  // since a Polyline is its own ObjectCategory/Select3D selection, not
  // a Face one.
  int newPolylineCount = allPolylines.nodes.length - basePolylineCount;
  if (newFaceCount <= 0 && newModel2DCount <= 0 && newPolylineCount <= 0) return; // nothing was actually imported

  int savedCategory = currentObjectCategory;
  int[] savedFaceSelection = Select3D.faceSelection;
  int[] savedModel2DSelection = Select3D.model2DSelection;
  int[] savedPolylineSelection = Select3D.polylineSelection;

  if (newFaceCount > 0) {
    currentObjectCategory = ObjectCategory.FACE;
    Select3D.faceSelection = ifcRangeIdsFrom(baseFaceCount, newFaceCount);
    Rotate3D.selection(0, 0, 0, angleDegrees, 2);
  }

  if (newModel2DCount > 0) {
    currentObjectCategory = ObjectCategory.MODEL2D;
    Select3D.model2DSelection = ifcRangeIdsFrom(baseModel2DCount, newModel2DCount);
    Rotate3D.selection(0, 0, 0, angleDegrees, 2);
  }

  if (newPolylineCount > 0) {
    currentObjectCategory = ObjectCategory.POLYLINE;
    Select3D.polylineSelection = ifcRangeIdsFrom(basePolylineCount, newPolylineCount);
    Rotate3D.selection(0, 0, 0, angleDegrees, 2);
  }

  currentObjectCategory = savedCategory;
  Select3D.faceSelection = savedFaceSelection;
  Select3D.model2DSelection = savedModel2DSelection;
  Select3D.polylineSelection = savedPolylineSelection;
}

// ---------------------------------------------------------------------
// Entry point - mirrors import_objects_OBJ(FileName, m, tes, lyr, vsb,
// wgt, clz, cx, cy, cz, sx, sy, sz)'s own signature, including the
// m == -1 "auto-cycle through 8 materials" convention (there, cycled
// once per OBJ "g" line; here, once per imported IfcProduct).
// ---------------------------------------------------------------------
void import_objects_IFC (String FileName, int m, int tes, int lyr, int vsb, int wgt, int clz, float cx, float cy, float cz, float sx, float sy, float sz) {
  // Only when ifcImportShowOptionsDialog (above) was actually set, by
  // selectFile_ImportIfc() - i.e. only on the real, interactive "pick a
  // file from the menu" path - and only once per import, even if this
  // same import is retried: consumed (reset) right here regardless of
  // whether the dialog is shown or how the person answers it. Placed
  // after FileName is already known - a real path on disk - rather than
  // back when selectFile_ImportIfc() first asked for one, so whoever's
  // importing can see the file itself (its size among other things)
  // before deciding, say, whether importing furniture is worth the
  // extra time. A cancelled dialog aborts the whole import immediately,
  // before touching allPoints/allFaces/ifcImport* or printing anything
  // below - as if import_objects_IFC() had never been called at all.
  if (ifcImportShowOptionsDialog) {
    ifcImportShowOptionsDialog = false;
    if (!ifcShowImportOptionsDialog()) return;
  }

  beginScene3DChange();

  println("\nImporting IFC. Please wait...");
  showWaitCursor();
  isImportingInProgress = true; // see this flag's own comment (globalFunctions.pde) for why - bare statement, not wrapped in try/finally, matching this function's own existing convention (see importProgressWindow's own comment, below, for why); cleared alongside showArrowCursor() at this function's own end

  progressBarHeader();

  importedObjectName = OPESYS.getFilenameFromPath(FileName);

  ifcImportSkippedCount = 0;
  ifcImportHolesCutCount = 0;
  ifcImportTreeCount = 0;
  ifcImportPersonCount = 0;
  ifcImportSpaceCount = 0;
  ifcImportUncutOpeningCount = 0;
  ifcImportFurnitureExcludedCount = 0;
  ifcImportSmallObjectExcludedCount = 0;
  ifcImportNorthRotationAngle = 0;
  ifcImportGotoLatLon = null;
  ifcImportSkippedReasons = new HashMap<String, Integer>();
  ifcLengthUnitScale = 1;
  ifcMappedItemDepth = 0;
  ifcBooleanResultDepth = 0;
  ifcPendingPoints.clear();
  ifcPendingFaceNodes.clear();
  ifcPendingFaceOptions.clear();
  ifcPendingFaceExtraParams.clear();
  ifcPendingCurvePoints.clear();
  ifcPendingCurveOptions.clear();
  ifcCurrentProductExtraParams = "";
  ifcBasePointCount = allPoints.getLength();
  ifcBaseFaceCount = allFaces.nodes.length;
  ifcBaseModel2DCount = allModel2Ds.num;

  // loadStrings() returns null (after printing its own message) rather
  // than throwing for a missing/unreadable file. Left unguarded, join()
  // on that null array throws an uncaught NullPointerException right
  // here that wedges the whole script-queue/draw loop (confirmed via a
  // headless `Import IFC <path-to-nonexistent-file>` run) - and unlike
  // importObj.pde's own equivalent guard, this function has no early-
  // return path of its own to reuse (see the abort-handling comment
  // further below on why: beginScene3DChange(), just above, always
  // needs its matching endScene3DChange() at this function's own end).
  // Defaulting to an empty array instead - same fallback importDxf.pde's
  // own loadStrings() call already uses - means ents ends up empty and
  // this function's normal, single exit path (reporting zero entities
  // imported) runs exactly as if the file had been empty, rather than
  // missing.
  String[] FileALL = loadStrings(FileName);
  if (FileALL == null) FileALL = new String[0];
  String fullText = join(FileALL, " ");
  HashMap<Integer, StepEntity> ents = ifcParseEntities(fullText);

  // Computed up front, alongside the length-unit scale just below, since
  // neither depends on anything the product-collection loop further
  // down does - the actual rotation only happens once the geometry
  // itself exists (see ifcRotateImportedModelToTrueNorth()'s own call,
  // after ifcFlushPendingGeometry(), near the end of this function).
  // Left at 0 - i.e. IFC_IMPORT_NORTH's own "don't rotate" case -
  // without even reading the file's IfcSite, whenever the toggle itself
  // is off.
  ifcImportNorthRotationAngle = ifcImportOrient ? ifcTrueNorthAngleDegrees(ents) : 0;

  // Detected before any geometry is read, since ifcPointFromCoords()
  // and the profile-dimension/extrusion-depth readers below all apply
  // it as they go, rather than importing in the file's own units and
  // rescaling the result afterward.
  ifcLengthUnitScale = ifcDetectLengthUnitScale(ents);

  int effectiveMaterial = (m == -1) ? 0 : m;

  // One pass up front, rather than re-walking the relationship graph
  // per product.
  HashMap<Integer, String> productMaterialNames = ifcBuildProductMaterialNames(ents);
  HashMap<Integer, Float> productPhaseRatios = ifcBuildProductPhaseRatios(ents);
  HashSet<Integer> personLayerItemIds = ifcBuildPersonLayerItemIds(ents);

  // Processed in ascending entity-id order (which almost always matches
  // the file's own declaration order) rather than ents.keySet()'s own
  // HashMap<Integer,...> order, which Java never guarantees - without
  // this, two imports of the exact same file could cycle materials
  // through a different product order from one run to the next.
  ArrayList<Integer> productIds = new ArrayList<Integer>();

  float Progress = 0;
  float printed_Progress = 0;
  boolean aborted = false;
  int totalF = ents.size() + productIds.size();

  // showImportProgress (globals.pde's own comment) - ProgressWindow
  // (progressWindow.pde), one instance spanning BOTH passes below
  // (the entity scan, then the product loop): f/totalF already counts
  // continuously across both (f keeps incrementing, never reset, between
  // them), so Progress is already a single, unified 0-100 metric for the
  // whole function - updateFraction() just needs calling alongside each
  // pass's own identical delta >= 1 throttle, same as import
  // Obj.pde's own single-pass version. Disposed as a bare statement
  // alongside showArrowCursor() at this function's own end, not wrapped
  // in try/finally: matches this function's own existing convention (no
  // try/finally anywhere in it already) for the same reason SolarImpacts.
  // pde's calculate_Impact_CurrentPreBaked() left its own cleanup bare -
  // several hundred lines of further product-processing code follow
  // these two loops before the function actually finishes, too much to
  // safely re-indent under a try block for this.
  ProgressWindow importProgressWindow = (showImportProgress && canShowProgressWindow()) ? new ProgressWindow("\nImporting IFC") : null;
  if (importProgressWindow != null) importProgressWindow.setVisible(true);

  int f = -1;
  for (Integer id : ents.keySet()) {
    // Esc, caught by importProgressWindow's own Toolkit-level listener
    // (progressWindow.pde) regardless of which window has focus. No
    // rollback - unlike every other importer here, this function isn't
    // wrapped in try/finally (see importProgressWindow's own comment,
    // above, for why), so aborting doesn't return early either:
    // beginScene3DChange() (this function's own start) still needs its
    // matching endScene3DChange() to run, and ifcFlushPendingGeometry()
    // still needs to land whatever's already been queued - breaking out
    // of both this loop and the product loop below (skipped entirely
    // once this is set) just means less gets queued for either to do,
    // not that either is skipped.
    if ((importProgressWindow != null) && importProgressWindow.abortRequested) {
      echoAbortProgress();
      aborted = true;
      break;
    }

    f++;
    if (control != USER_AUTO) {
      Progress = 100 * f / totalF;
      int delta = (int) floor(Progress - printed_Progress);
      if (delta >= 1) {
        printProgressBarChunk(delta); // one print() call instead of `delta` calls
        printed_Progress = floor(Progress);
        if (importProgressWindow != null) importProgressWindow.updateFraction(Progress / 100.0f);
      }
    }

    StepEntity candidate = ents.get(id);

    if (!ifcImportFurniture && candidate != null
      && (ifcFurnitureProductTypes.contains(candidate.type) || ifcLooksLikeExcludedApplianceOrCabinet(candidate))
      && !ifcLooksLikeATree(candidate) && !ifcLooksLikeASolarDevice(candidate)
      && !ifcLooksLikeAPool(candidate) && !ifcLooksLikeVegetation(candidate)
      && !ifcLooksLikeAShadingDevice(candidate)) {
      // Ordinary furniture, a sanitary/MEP-terminal fixture, or a
      // Name/ObjectType-matched kitchen appliance or cabinet/storage
      // item (see ifcFurnitureProductTypes and
      // ifcLooksLikeExcludedApplianceOrCabinet() above) - none of them
      // one of the special-cased categories above (tree, solar device,
      // pool, vegetation, shading device), which keep working
      // regardless of this toggle - skipped entirely while
      // ifcImportFurniture is false, counted separately from
      // ifcImportSkippedCount since this is a deliberate exclusion, not
      // an unsupported item.
      ifcImportFurnitureExcludedCount++;
      continue;
    }

    if (ifcLooksLikeImportableProduct(candidate)) {
      productIds.add(id);
    } else if (ifcLooksLikeAProduct(candidate) && ifcLooksLikeATree(candidate)) {
      // A tree is placed from just its name/placement even with no
      // Representation of its own (a lightweight landscape/vegetation
      // placeholder, common in practice) - every other product without
      // one is skipped exactly because it has nothing to import.
      productIds.add(id);
    } else if (candidate != null && candidate.type.equals("IFCSPACE") && candidate.attrs.length >= 7
      && candidate.attrs[6].trim().startsWith("#")
      && ((ifcSpaceIsExterior(candidate) ? ifcImportOutdoorSpace : ifcImportIndoorSpace) || ifcLooksLikeAPool(candidate))) {
      // An interior IfcSpace imports its own geometry while
      // ifcImportIndoorSpace is true (its default), an exterior one
      // while ifcImportOutdoorSpace is (off by default) - see those
      // variables' own comments for why they start differently - and,
      // regardless of either toggle, a space specifically recognized as
      // a pool still does, exactly the way it always has: a swimming
      // pool is commonly modeled as a space/volume rather than a solid
      // building element, and unlike a tree, water has no native
      // substitute to fall back on. Every IfcSpace stays excluded above
      // (ifcNonGeometryProductTypes) regardless, so this is still the
      // one place any of the three is ever actually added; all require
      // an actual Representation.
      productIds.add(id);
    } else if (candidate != null && ifcLooksLikeAProduct(candidate)
      && ifcLooksLikeAPerson(ents, candidate, -1, personLayerItemIds)) {
      // A person/entourage figure is placed from just its name/
      // placement even with no Representation of its own, same
      // reasoning as a tree - passing repId -1 here is exact, not a
      // placeholder: reaching this branch at all already means this
      // candidate has no usable Representation (ifcLooksLikeAProduct()
      // just passed, ifcLooksLikeImportableProduct() didn't), so
      // there's nothing for the layer check to look up regardless.
      productIds.add(id);
    }
  }
  ifcSortAscending(productIds);

  // Skipped entirely, not just entered-and-immediately-broken-out-of,
  // once the entity-scan loop above was itself aborted - productIds
  // is necessarily incomplete at that point, so there's nothing this
  // loop should still be doing.
  for (Integer id : (aborted ? new ArrayList<Integer>() : productIds)) {
    if (importProgressWindow != null && importProgressWindow.abortRequested) {
      echoAbortProgress();
      aborted = true;
      break;
    }

    f++;
    if (control != USER_AUTO) {
      Progress = 100 * f / totalF;
      int delta = (int) floor(Progress - printed_Progress);
      if (delta >= 1) {
        printProgressBarChunk(delta); // one print() call instead of `delta` calls
        printed_Progress = floor(Progress);
        if (importProgressWindow != null) importProgressWindow.updateFraction(Progress / 100.0f);
      }
    }

    StepEntity e = ents.get(id);

    // The new group has to exist *before* any face is created into it:
    // Faces.create() stamps every face it creates into allGroups' own
    // current (last) group, exactly like importObj.pde does on
    // every "g" line - so, unlike the material choice below, this can't
    // be deferred until after we know whether the product actually
    // produced geometry.
    if (addToLastGroup == false) {
      allGroups.beginNewGroup(0, 0, 0, 1, 1, 1, 0, 0, 0);
      ifcBeginGroupForPendingFaces();
    }

    String placementTok = e.attrs[5].trim();
    IfcFrame productFrame = placementTok.startsWith("#")
      ? ifcPlacementToFrame(ents, ifcRefId(placementTok)) : ifcIdentityFrame();

    // A tree (see ifcLooksLikeATree() above) is placed as one of the
    // app's own native 2D trees at this product's placement origin
    // instead of going through the normal Faces/material pipeline at
    // all below - skipped here are not just the glass/material-name/
    // topography choice, but also the m == -1 cycle (same reasoning as
    // every other product-type-driven choice: it shouldn't leave a gap
    // in the opaque cycle either) and the actual geometry import
    // (ifcProcessProductRepresentation), since a billboard tree has no
    // Faces of its own to speak of.
    if (ifcLooksLikeATree(e)) {
      Float heightHint = (e.attrs.length > 2) ? ifcParseHeightHint(e.attrs[2]) : null;
      if (heightHint == null && e.attrs.length > 4) heightHint = ifcParseHeightHint(e.attrs[4]);
      float height = (heightHint != null ? heightHint : 10) * sz;

      PVector world = productFrame.origin;
      allModel2Ds.create("TREES", 0,
        cx + sx * world.x, cy + sy * world.y, cz + sz * world.z, height);
      ifcImportTreeCount++;
      continue;
    }

    // A person/entourage figure (see ifcLooksLikeAPerson() above) is
    // placed the same way, as one of the app's own native 2D people -
    // the same "Person" command's own fixed height (2.5), not a parsed
    // or per-tree-style default one, since there's no size-bearing
    // naming convention for a human reference figure the way there is
    // for a tree's own catalog name.
    if (ifcLooksLikeAPerson(ents, e, ifcRefId(e.attrs[6].trim()), personLayerItemIds)) {
      PVector world = productFrame.origin;
      allModel2Ds.create("PEOPLE", 0,
        cx + sx * world.x, cy + sy * world.y, cz + sz * world.z, 2.5);
      ifcImportPersonCount++;
      continue;
    }

    // A window (see ifcGlassProductTypes above) always draws as glass
    // (material 9), a solar panel/collector/hybrid panel (see
    // ifcLooksLikeASolarDevice() above) always draws with
    // IFC_MATERIAL_SOLAR (material 0), and an IfcSpace that isn't a pool
    // (see ifcSpaceProductTypes above) always draws as a faint,
    // mostly-transparent grey - IFC_MATERIAL_INDOOR_SPACE (material 8)
    // or IFC_MATERIAL_OUTDOOR_SPACE (material 10), depending on whether
    // ifcSpaceIsExterior() says it's interior or exterior - all three
    // regardless of what m says or what material, if any, the file
    // associates with the product: the solar material isn't a color
    // choice, it's what
    // gets the face its boosted tessellation for an accurate yield
    // calculation (see IFC_MATERIAL_SOLAR's own comment), so a
    // file-authored material name shouldn't be able to quietly turn
    // that off - and a room/zone volume isn't real building fabric to
    // begin with, so there's no real-world material for a file-authored
    // one to plausibly name here regardless. Short of any of those, a
    // product whose own associated IfcMaterial name matches
    // one of materials.pde's named colors (concrete, steel, timber,
    // ...) gets that color - here an explicit match *does* win, same as
    // everywhere else. Failing that, a planted surface (a green roof,
    // green wall, or garden/lawn - see ifcLooksLikeVegetation() above)
    // defaults to IFC_MATERIAL_VEGETATION; a swimming pool's own water
    // surface (see ifcLooksLikeAPool() above) defaults to
    // IFC_MATERIAL_WATER; an exposed structural member (a column, beam
    // or IfcMember) or a floor (see
    // ifcStructuralProductTypes/ifcLooksLikeAFloor() above) defaults to
    // IFC_MATERIAL_CONCRETE; a shading device (see
    // ifcLooksLikeAShadingDevice() above) defaults to IFC_MATERIAL_STEEL;
    // and IfcSite's own topography more generally (see
    // ifcTopographyProductTypes above) defaults to IFC_MATERIAL_EARTH -
    // rather than any of them falling into the
    // generic cycle, since each should read as what it visibly is even
    // when the file names no material for it at all. Only a product
    // matching none of the above falls back to m/the normal 1-8 cycle.
    // Every kind of explicit match here is intentionally kept out of
    // that cycle too - so unmatched walls/windows/etc. still cycle
    // smoothly through materials 1-8 with no gaps.
    int materialForThisProduct;
    // Deliberately not a "cond ? IFC_MATERIAL_GLASS : ifcMaterialNameToConstant(...)"
    // ternary: mixing a primitive int (IFC_MATERIAL_GLASS) with an
    // Integer (the method's return type, often legitimately null) makes
    // Java's conditional operator settle on the primitive int as the
    // whole expression's static type (JLS 15.25) - forcing an unboxing
    // of whichever side is actually chosen, even the null one, which
    // throws a NullPointerException instead of just being null.
    Integer matchedMaterial;
    if (ifcGlassProductTypes.contains(e.type)) {
      matchedMaterial = IFC_MATERIAL_GLASS;
    } else if (ifcLooksLikeASolarDevice(e)) {
      matchedMaterial = IFC_MATERIAL_SOLAR;
    } else if (ifcSpaceProductTypes.contains(e.type) && !ifcLooksLikeAPool(e)) {
      // Checked ahead of (and, via the !ifcLooksLikeAPool(e) above,
      // deliberately excluding) the ordinary IFC_MATERIAL_WATER default
      // a couple of lines down: a space recognized as a pool is still
      // more specifically a pool than it is a generic space, the same
      // priority ifcLooksLikeAPool() already gets everywhere else.
      matchedMaterial = ifcSpaceIsExterior(e) ? IFC_MATERIAL_OUTDOOR_SPACE : IFC_MATERIAL_INDOOR_SPACE;
    } else {
      matchedMaterial = ifcMaterialNameToConstant(productMaterialNames.get(id));
      if (matchedMaterial == null && ifcLooksLikeVegetation(e)) {
        matchedMaterial = IFC_MATERIAL_VEGETATION;
      }
      if (matchedMaterial == null && ifcLooksLikeAPool(e)) {
        matchedMaterial = IFC_MATERIAL_WATER;
      }
      if (matchedMaterial == null && (ifcStructuralProductTypes.contains(e.type) || ifcLooksLikeAFloor(e))) {
        matchedMaterial = IFC_MATERIAL_CONCRETE;
      }
      if (matchedMaterial == null && ifcLooksLikeAShadingDevice(e)) {
        matchedMaterial = IFC_MATERIAL_STEEL;
      }
      if (matchedMaterial == null && ifcTopographyProductTypes.contains(e.type)) {
        matchedMaterial = IFC_MATERIAL_EARTH;
      }
    }
    // The m == -1 cycle's own advance is tentative, not committed to
    // effectiveMaterial yet - see the small-object-exclusion comment
    // below for why: a product that turns out to be a discarded small
    // object must never consume a cycle slot, the same as it producing
    // no Faces at all would. (When matchedMaterial != null, or m != -1,
    // nextEffectiveMaterial just comes back out equal to
    // effectiveMaterial - so committing it unconditionally below is a
    // harmless no-op in both of those cases; only the actual m == -1 +
    // no-explicit-match case below has anything to roll back.)
    int nextEffectiveMaterial = effectiveMaterial;
    if (matchedMaterial != null) {
      materialForThisProduct = matchedMaterial;
    } else {
      if (m == -1) nextEffectiveMaterial = 1 + (effectiveMaterial % 8);
      materialForThisProduct = nextEffectiveMaterial;
    }

    int repId = ifcRefId(e.attrs[6]);
    // This importer's own extraParams capture - this product's own GlobalId/Name/
    // Description/ObjectType, set once here (before any of its own
    // geometry is processed) and read ambiently by every ifcQueueFace()
    // call this product's Representation goes on to make, however many
    // processing layers deep - see ifcCurrentProductExtraParams' own
    // comment for why. Reset to "" right after this product is done,
    // same ambient-global discipline current_ExtraParams's own comment
    // (globalVariables.pde) already requires.
    ifcCurrentProductExtraParams = ifcProductToExtraParams(e);
    // Same ambient-per-product set/reset shape as the extraParams line
    // right above - see ifcCurrentProductPhaseRatio's own comment. 1
    // (complete) for any product productPhaseRatios has no entry for -
    // the overwhelming majority, since this exporter only ever writes a
    // "PhaseRatio" property for a sub-1.0 chunk.
    Float phaseRatio = productPhaseRatios.get(id);
    ifcCurrentProductPhaseRatio = (phaseRatio != null) ? phaseRatio : 1;
    ifcBeginProductStaging();
    ifcProcessProductRepresentation(ents, repId, productFrame, cx, cy, cz, sx, sy, sz,
      materialForThisProduct, tes, lyr, vsb, wgt, clz);
    ifcCurrentProductExtraParams = "";
    ifcCurrentProductPhaseRatio = 1;

    // Small-object exclusion (see IFC_SMALL_OBJECT_MAX_DIMENSION's own
    // comment): only for IfcBuildingElementProxy, IFC's and most
    // authoring tools' catch-all for "doesn't fit a more specific
    // class" - used for everything from dinner plates to elevators, so
    // only a genuinely small one gets excluded here, not the type as a
    // whole. A product that produced no geometry at all has nothing to
    // decide either way - ifcPromoteProductStaging() on an empty
    // staging buffer is already a safe no-op, so it's simplest to
    // always take that branch rather than add a third one.
    if (!ifcImportFurniture && e.type.equals("IFCBUILDINGELEMENTPROXY")
      && ifcProductPendingFaceNodes.size() > 0 && ifcProductBBoxMaxDimension() < IFC_SMALL_OBJECT_MAX_DIMENSION) {
      ifcDiscardProductStaging();
      ifcImportSmallObjectExcludedCount++;
      // effectiveMaterial deliberately left uncommitted - the next real
      // (kept) product picks up exactly where the last one left off, as
      // if this discarded one had never been in the file at all.
    } else {
      ifcPromoteProductStaging();
      effectiveMaterial = nextEffectiveMaterial;
      if (ifcSpaceProductTypes.contains(e.type)) ifcImportSpaceCount++;
    }
  }

  // Every point/face queued above (see ifcQueuePoint()/ifcQueueFace())
  // only actually lands in allPoints/allFaces here, in one bulk copy -
  // see ifcFlushPendingGeometry()'s own comment for why.
  int importedFaceCount = ifcPendingFaceNodes.size();
  ifcFlushPendingGeometry();

  // Every line/arc/curve queued above (see ifcEmitCurve()) only
  // actually becomes a real Polyline here, now that allVertices has
  // already been rebuilt by the flush just above -
  // allPolylines.add_Polyline() itself calls allPoints.create()
  // directly, which only lands correctly once that rebuild has already
  // happened; see ifcPendingCurvePoints' own comment for the full
  // reasoning. ifcBasePolylineCount captured first, before any of
  // this import's own Polylines exist yet, so
  // ifcRotateImportedModelToTrueNorth() below knows exactly which ones
  // (if any) are its to rotate.
  int ifcBasePolylineCount = allPolylines.nodes.length;
  for (int i = 0; i < ifcPendingCurvePoints.size(); i++) {
    int[] opt = ifcPendingCurveOptions.get(i);
    allPolylines.add_Polyline(opt[0], opt[1], opt[2], opt[3], opt[4], opt[5], ifcPendingCurvePoints.get(i));
  }
  int importedCurveCount = ifcPendingCurvePoints.size();
  ifcPendingCurvePoints.clear();
  ifcPendingCurveOptions.clear();

  // Only meaningful once the geometry it rotates actually exists in
  // allFaces/allModel2Ds/allPolylines - see
  // ifcRotateImportedModelToTrueNorth()'s own comment for why this runs
  // here, after the flush (and the Polyline loop just above), rather
  // than earlier alongside where ifcImportNorthRotationAngle itself was
  // computed. A zero angle (ifcImportOrient off, no IfcSite, or an
  // unrotated one) is a no-op inside that function too, but checked
  // here as well so a zero-angle import never even touches
  // currentObjectCategory/the selection.
  if (ifcImportNorthRotationAngle != 0) {
    ifcRotateImportedModelToTrueNorth(ifcImportNorthRotationAngle, ifcBaseFaceCount, ifcBaseModel2DCount, ifcBasePolylineCount);
  }

  endScene3DChange();

  if (!aborted) {
    int remaining = (int) floor(100 - printed_Progress);
    printProgressBarChunk(remaining);
    println();

    String summary = "IFC import complete: " + importedFaceCount + " face(s) imported";
    if (ifcLengthUnitScale != 1) summary += " (converted from the file's own length unit, scale " + ifcLengthUnitScale + " to metres)";
    if (ifcImportTreeCount > 0) summary += ", " + ifcImportTreeCount + " tree(s) placed";
    if (ifcImportPersonCount > 0) summary += ", " + ifcImportPersonCount + " people placed";
    if (ifcImportSpaceCount > 0) summary += ", " + ifcImportSpaceCount + " space(s) added";
    if (importedCurveCount > 0) summary += ", " + importedCurveCount + " line/arc/curve(s) imported";
    if (ifcImportUncutOpeningCount > 0) summary += ", " + ifcImportUncutOpeningCount + " opening(s) not cut (imported as solid)";
    if (ifcImportFurnitureExcludedCount > 0) summary += ", " + ifcImportFurnitureExcludedCount + " furniture item(s) not imported (furniture import is currently disabled)";
    if (ifcImportSmallObjectExcludedCount > 0) summary += ", " + ifcImportSmallObjectExcludedCount + " small object(s) not imported";
    if (ifcImportSkippedCount > 0) summary += ", " + ifcImportSkippedCount + " unsupported geometry item(s) skipped";
    if (ifcImportHolesCutCount > 0) summary += ", " + ifcImportHolesCutCount + " inner boundary/boundaries cut out of their face";
    if (ifcImportNorthRotationAngle != 0) summary += ", rotated " + ifcImportNorthRotationAngle + " degree(s) around the origin to match the project's true north";
    summary += ".";
    println();
    println(summary);
  }

  // Last step of loading an IFC file, after the summary above - see
  // IFC_IMPORT_GOTO_LATLON's own comment for why this runs at all, and
  // ifcSiteLatLonDecimalDegrees()'s own comment for exactly where the
  // lat/lon comes from. Left alone - the station stays wherever it
  // already was - whenever the file gives no usable reference point,
  // same as a file with no (or an unrotated) IfcSite already leaves
  // IFC_IMPORT_NORTH's own rotation a no-op.
  ifcImportGotoLatLon = ifcImportRelocate ? ifcSiteLatLonDecimalDegrees(ents) : null;
  if (ifcImportGotoLatLon != null) {
    // Queued, not called directly - see pendingGotoLatLon's own comment
    // (globalFunctions.pde) for why: update_station() (what
    // __SETLATLON__() actually calls) isn't safe to run synchronously
    // on this thread. draw() (solarchvision_bim.pde) picks this up and
    // prints its own "Now navigating to..." message once it actually
    // performs the move.
    pendingGotoLatLon = ifcImportGotoLatLon;
    redraw(); // make sure draw() actually runs again soon to pick this up, in case the app isn't already looping every frame on its own
  }

  if (importProgressWindow != null) importProgressWindow.dispose();
  isImportingInProgress = false;
  showArrowCursor();
}
