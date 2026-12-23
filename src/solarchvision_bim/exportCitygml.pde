// Minimal, dependency-free exporter for a CityGML
// (https://www.ogc.org/standards/citygml) file - the write-side
// counterpart to importCitygml.pde. CityGML's own coordinate and scope
// rules differ from GeoJSON/KML's enough that this exporter shares only
// the general per-feature iteration/visibility-skip pattern and the
// XML-writing helpers with exportKml.pde/exportGeojson.pde, not their
// numeric helpers:
//
//   - Coordinates are NEVER reverse-projected to longitude/latitude -
//     every vertex is written exactly as allPoints already stores it
//     (plain local XYZ meters), the mirror image of importCitygml.pde's
//     own default (citygmlCoordinatesAreLonLat = false): CityGML is
//     routinely used with a local/projected CRS already, unlike
//     GeoJSON/KML which mandate real longitude/latitude.
//   - No ring is ever rewound. exportGeojson.pde's/exportKml.pde's own
//     shoelace-based counterclockwise rewinding is a purely 2D notion -
//     a CityGML Building's own Polygons routinely include vertical wall
//     surfaces and every other orientation a real building's faces can
//     have, where a flat XY-plane signed area is meaningless (often
//     ~0). Every ring is written exactly as stored, matching
//     importCitygml.pde's own "no winding assumption" on the way in.
//   - Polylines are never exported at all. importCitygml.pde's own
//     scope is Polygon geometry only, with no LineString/Curve reading
//     of any kind - writing Polylines here would produce a file
//     IMPORT.CITYGML could never read back.
//
// Scope: every allFaces entry -> one <bldg:Building>, its ring written
// as a single <bldg:lod2MultiSurface>/<gml:MultiSurface>/
// <gml:surfaceMember>/<gml:Polygon>/<gml:exterior>/<gml:LinearRing>/
// <gml:posList> - lod2 (not lod1Solid) since this app keeps no "these N
// faces are really one closed solid" link between faces; a single
// arbitrary Face is the "a set of surfaces with no particular
// topological relationship" case lod2MultiSurface/boundedBy is meant
// for. "lod2" is an arbitrary but harmless label choice -
// citygmlCollectGeometryContainers() classifies ANY lod[1-4]*
// MultiSurface as "volumetric" identically, so the exact digit makes no
// difference to the round trip. A Face whose own getVisibility() is 0
// (hidden) is skipped, same as exportGeojson.pde/exportKml.pde.
//
// Properties: every <bldg:Building> carries its own source Face's
// material and layer as <gen:stringAttribute name="material">/
// <gen:stringAttribute name="layer"> generic-attribute entries - the
// shape importCitygml.pde's own citygmlReadProperties() reads back
// (its "stringAttribute"/"doubleAttribute"/"intAttribute" branches all
// read back identically, a plain String, so this exporter only ever
// writes stringAttribute). Every other key that source Face's own
// extraParams holds (unless User3D.exporterExtraParams, user3D.pde, is
// off) becomes its own generic attribute entry too, via the same merged
// material/layer/extraParams "properties" bag exportGeojson.pde's own
// exportBuildProperties() builds for every other GIS export format.
// Each Building's own gml:id is a simple generated "face_N" (N = that
// Face's own index in allFaces), which round-trips back into a
// synthetic "gmlId" property on import.

void exportCitygml () {

  // See isFileOperationInProgress's own comment (globalFunctions.pde)
  // for why - bare statement (this function has only the one exit point
  // below, so nothing further to guard); cleared at this function's own
  // end.
  isFileOperationInProgress = true;

  String citygmlFilename = Folder_Export3D + "/" + ProjectName + ".gml";

  XML cityModel = parseXML("<?xml version='1.0' encoding='UTF-8'?>" + char(13) + "<empty>" + char(13) + "</empty>");
  cityModel.setName("CityModel");
  XML_setString(cityModel, "xmlns", "http://www.opengis.net/citygml/2.0");
  XML_setString(cityModel, "xmlns:bldg", "http://www.opengis.net/citygml/building/2.0");
  XML_setString(cityModel, "xmlns:gml", "http://www.opengis.net/gml");
  XML_setString(cityModel, "xmlns:gen", "http://www.opengis.net/citygml/generics/2.0");

  for (int f = 0; f < allFaces.nodes.length; f++) {

    if (allFaces.getVisibility(f) <= 0) continue;
    if (allFaces.nodes[f].length < 3) continue;

    XML cityObjectMember = cityModel.addChild("cityObjectMember");
    XML building = cityObjectMember.addChild("bldg:Building");
    XML_setString(building, "gml:id", "face_" + f);

    JSONObject properties = exportBuildProperties(allFaces.getMaterial(f), allFaces.getLayer(f), allFaces.getExtraParams(f), allFaces.getPhaseRatio(f));
    for (Object keyObj : properties.keys()) {
      String key = (String) keyObj;
      exportCitygmlAddGenericAttribute(building, key, exportJsonValueToDisplayString(properties, key));
    }

    XML multiSurfaceWrapper = building.addChild("bldg:lod2MultiSurface");
    XML multiSurface = multiSurfaceWrapper.addChild("gml:MultiSurface");
    XML surfaceMember = multiSurface.addChild("gml:surfaceMember");
    XML polygon = surfaceMember.addChild("gml:Polygon");
    XML exterior = polygon.addChild("gml:exterior");
    XML linearRing = exterior.addChild("gml:LinearRing");
    XML posList = linearRing.addChild("gml:posList");
    XML_setString(posList, "srsDimension", "3");
    XML_setContent(posList, exportCitygmlFormatPosList(allFaces.getRawVertices(f)));
  }

  saveXML(cityModel, citygmlFilename);

  println("\nFile created:" + citygmlFilename);

  isFileOperationInProgress = false;
}

// <gen:stringAttribute name="..."><gen:value>...</gen:value>
// </gen:stringAttribute> - see this file's own header comment,
// "Properties". Always written as a stringAttribute, never
// intAttribute/doubleAttribute, even for material/layer's own numeric
// values: citygmlReadProperties() (importCitygml.pde) reads every one of
// the three generic-attribute element names back into a plain String the
// exact same way regardless of which was used, so there is no round-trip
// reason to pick a different element per Java value.
void exportCitygmlAddGenericAttribute (XML building, String name, String value) {
  XML attr = building.addChild("gen:stringAttribute");
  XML_setString(attr, "name", name);
  XML valueEl = attr.addChild("gen:value");
  XML_setContent(valueEl, value);
}

// One allFaces node loop -> a whitespace-separated "x y z x y z ..."
// gml:posList string, the ring's own closing duplicate repeated at the
// end (a GML LinearRing conventionally closes its own loop) - no
// reverse projection, no rewinding (see this file's own header
// comment). faceVerts holds this face's own actual coordinates
// (allFaces.getRawVertices()), not raw allPoints indices.
String exportCitygmlFormatPosList (float[][] faceVerts) {
  StringBuilder sb = new StringBuilder();
  for (int i = 0; i <= faceVerts.length; i++) { // <= : repeats index 0 at the end, closing the ring
    float[] vert = faceVerts[i % faceVerts.length];
    if (i > 0) sb.append(" ");
    sb.append(vert[0]).append(" ").append(vert[1]).append(" ").append(vert[2]);
  }
  return sb.toString();
}
