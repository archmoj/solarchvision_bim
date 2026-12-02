import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// The optional "geo:1" param added (this session) to every create/
// select-3D command that takes a world-space x,y position - reads that
// x,y as lon,lat instead, and converts it through the same
// convert_lonlat2XY(locationLongitude, locationLatitude, ...)
// projection every GIS importer already bakes lon/lat/alt into once,
// at creation time. One representative per parsing idiom rather than
// one test per command (there are ~20): BOX/BOX2P (the HashMap/
// getF(p, "x", ...)-style commands - applyGeoXY() in extraCommands.pde),
// POLYLINE/TREE1 (the manual key:value-token-loop style - applyGeoXY()/
// applyGeoPoints() applied once after the loop, since "geo" isn't known
// until the whole line has been parsed), and BOXSELECT (the two-corner
// style, each corner converted independently). z/elevation is asserted
// to stay untouched throughout, same as every existing geo importer.
class GeoCommandsTest {

  private solarchvision_bim app;
  private static final float EPS = 0.01f;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.build_allActions();
    // A non-zero, non-trivial site reference, so a test can't pass by
    // accident just because everything collapses to (0,0) at the
    // default origin - this is also what makes "geo:1 actually read
    // the CURRENT site reference, not some hardcoded value" a thing
    // worth checking at all.
    app.locationLongitude = -79.38f;
    app.locationLatitude = 43.65f;
  }

  // ================= BOX (HashMap/getF style, single anchor) ===========
  // add_Box_Core()'s own first allPoints.create() call (create3D.pde),
  // with the default rot=0, is exactly (x+0.5*dx, y+0.5*dy, z+0.5*dz) -
  // an exact, directly computable corner, unlike SPHERE's own
  // tessellated/approximated geometry.

  @Test
  void box_geo1_convertsLonLatToWorldXY_zUntouched () {
    float lon = -79.37f;
    float lat = 43.66f;
    float[] expectedXY = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon, lat);

    app.runScriptLine("Box x=" + lon + " y=" + lat + " z=12 dx=6 dy=6 dz=6 geo=1");

    assertEquals(expectedXY[0] + 3, app.allVertices[0][0], EPS);
    assertEquals(expectedXY[1] + 3, app.allVertices[0][1], EPS);
    assertEquals(15, app.allVertices[0][2], EPS); // z=12 + half of dz=6, untouched by geo
  }

  @Test
  void box_geoOmitted_behavesExactlyAsBefore_plainWorldXYZ () {
    app.runScriptLine("Box x=100 y=200 z=12 dx=6 dy=6 dz=6");

    assertEquals(103, app.allVertices[0][0], EPS);
    assertEquals(203, app.allVertices[0][1], EPS);
  }

  // ================= BOX2P (two corners, HashMap/getF style) ===========

  @Test
  void box2P_geo1_convertsBothCornersIndependently_zUntouched () {
    float lon1 = -79.37f;
    float lat1 = 43.66f;
    float lon2 = -79.36f;
    float lat2 = 43.67f;
    float[] expectedXY1 = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon1, lat1);
    float[] expectedXY2 = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon2, lat2);

    app.runScriptLine("Box2P x1=" + lon1 + " y1=" + lat1 + " z1=0 x2=" + lon2 + " y2=" + lat2 + " z2=10 geo=1");

    // add_Box_Corners' own first allPoints.create() call is (x2,y2,z2) -
    // see create3D.pde's own add_Box_Corners() - so vertex 0 is corner 2.
    assertEquals(expectedXY2[0], app.allVertices[0][0], EPS);
    assertEquals(expectedXY2[1], app.allVertices[0][1], EPS);
    assertEquals(10, app.allVertices[0][2], EPS);

    // t3 (third allPoints.create() call) is (x1,y1,z2).
    assertEquals(expectedXY1[0], app.allVertices[2][0], EPS);
    assertEquals(expectedXY1[1], app.allVertices[2][1], EPS);
  }

  // ================= BOXSELECT (two corners, world-space AABB) =========

  @Test
  void boxSelect_geo1_convertsBothCornersIndependently () {
    // A Face vertex placed at the plain-world-XY equivalent of a point
    // between the two geo corners below - BoxSelect only selects it if
    // the geo:1 conversion actually ran (an un-converted lon/lat box,
    // being tiny numbers, would miss this world-scale point entirely).
    float lon1 = -79.37f;
    float lat1 = 43.66f;
    float lon2 = -79.36f;
    float lat2 = 43.67f;
    float[] xy1 = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon1, lat1);
    float[] xy2 = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon2, lat2);
    float midX = (xy1[0] + xy2[0]) / 2f;
    float midY = (xy1[1] + xy2[1]) / 2f;

    app.allVertices = new float[][]{{midX, midY, 5}};
    app.allFaces.nodes = new int[][]{{0}};
    app.currentObjectCategory = app.ObjectCategory.FACE;

    app.runScriptLine("BoxSelect x1=" + lon1 + " y1=" + lat1 + " z1=0 x2=" + lon2 + " y2=" + lat2 + " z2=10 geo=1 mode=window");

    assertArrayEquals(new int[]{0}, app.Select3D.faceSelection);
  }

  // ================= POLYLINE (manual key:value-loop style) ============

  @Test
  void polyline_geo1_convertsEveryPointsXY_zUntouched () {
    float lon1 = -79.37f;
    float lat1 = 43.66f;
    float lon2 = -79.36f;
    float lat2 = 43.67f;
    float[] expectedXY1 = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon1, lat1);
    float[] expectedXY2 = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon2, lat2);

    app.runScriptLine("Polyline geo:1 " + lon1 + "," + lat1 + ",3 " + lon2 + "," + lat2 + ",7");

    assertEquals(1, app.allPolylines.nodes.length);
    assertEquals(2, app.allPolylines.nodes[0].length);

    int v0 = app.allPolylines.nodes[0][0];
    int v1 = app.allPolylines.nodes[0][1];

    assertEquals(expectedXY1[0], app.allVertices[v0][0], EPS);
    assertEquals(expectedXY1[1], app.allVertices[v0][1], EPS);
    assertEquals(3, app.allVertices[v0][2], EPS);

    assertEquals(expectedXY2[0], app.allVertices[v1][0], EPS);
    assertEquals(expectedXY2[1], app.allVertices[v1][1], EPS);
    assertEquals(7, app.allVertices[v1][2], EPS);
  }

  @Test
  void polyline_geoOmitted_behavesExactlyAsBefore_plainWorldXYZ () {
    app.runScriptLine("Polyline 0,0,0 100,200,0");

    assertEquals(1, app.allPolylines.nodes.length);
    int v0 = app.allPolylines.nodes[0][0];
    int v1 = app.allPolylines.nodes[0][1];
    assertEquals(100, app.allVertices[v1][0], EPS);
    assertEquals(200, app.allVertices[v1][1], EPS);
  }

  // ================= TREE1 (manual key:value-loop, single anchor) ======

  @Test
  void tree1_geo1_convertsLonLatToWorldXY_zUntouched () {
    float lon = -79.37f;
    float lat = 43.66f;
    float[] expectedXY = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon, lat);

    app.runScriptLine("Tree1 x:" + lon + " y:" + lat + " z:9 h:10 geo:1");

    assertEquals(1, app.allModel1Ds.num);
    assertEquals(expectedXY[0], app.allModel1Ds.f_data[0][0], EPS);
    assertEquals(expectedXY[1], app.allModel1Ds.f_data[0][1], EPS);
    assertEquals(9, app.allModel1Ds.f_data[0][2], EPS);
  }
}
