import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Faces'/Polylines' own getPhaseRatio()/setPhaseRatio()/ensurePhaseRatioLength()
// (a per-face/per-polyline completion fraction, 0..1 - faces.pde's own
// comment on the field explains why this is a dedicated typed field
// rather than extraParams), plus XML persistence and the Scene Explorer/
// Delete3D/modify3D lockstep machinery built on top of it. The lockstep
// compaction itself (delete/merge/split keeping phaseRatio[] aligned with
// nodes/options) is covered in DeleteGeometryTest.java instead, mirroring
// where the equivalent extraParams lockstep tests already live.
//
// Default is 1 (complete), not 0 - every brand-new face/polyline starts
// "already built" unless something explicitly lowers its phase ratio (e.g.
// Auto Phase Ratio Selected Faces). See faces.pde's/polylines.pde's own
// getPhaseRatio()/makeEmpty()/create() comments for why.
class PhaseRatioFieldTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= Faces ====================================

  @Test
  void faces_makeEmpty_defaultsPhaseRatioToOneForEveryRow () {
    app.allFaces.makeEmpty(3);
    assertEquals(3, app.allFaces.phaseRatio.length);
    assertEquals(1, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allFaces.getPhaseRatio(1), 0.0001f);
    assertEquals(1, app.allFaces.getPhaseRatio(2), 0.0001f);
  }

  @Test
  void faces_create_defaultsTheNewFacesPhaseRatioToOne () {
    app.allFaces.create(new int[]{0, 1, 2});
    assertEquals(1, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void faces_createBatch_defaultsEveryNewFacesPhaseRatioToOne () {
    int[] indices = app.allFaces.createBatch(new int[][]{{0}, {1}, {2}});
    for (int idx : indices) assertEquals(1, app.allFaces.getPhaseRatio(idx), 0.0001f);
  }

  @Test
  void faces_setPhaseRatio_roundTripsThroughGetPhaseRatio () {
    app.allFaces.makeEmpty(1);
    app.allFaces.setPhaseRatio(0, 0.42f);
    assertEquals(0.42f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void faces_setPhaseRatio_clampsAboveOneAndBelowZero () {
    app.allFaces.makeEmpty(1);

    app.allFaces.setPhaseRatio(0, 1.5f);
    assertEquals(1, app.allFaces.getPhaseRatio(0), 0.0001f);

    app.allFaces.setPhaseRatio(0, -0.5f);
    assertEquals(0, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void faces_getPhaseRatio_outOfRangeOrNull_defaultsToOne_ratherThanThrowing () {
    app.allFaces.makeEmpty(1);
    assertEquals(1, app.allFaces.getPhaseRatio(5), 0.0001f); // past the end
    assertEquals(1, app.allFaces.getPhaseRatio(-1), 0.0001f); // negative

    app.allFaces.phaseRatio = null;
    assertEquals(1, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void faces_ensurePhaseRatioLength_padsAShorterArrayWithOnes_keepingExistingValues () {
    app.allFaces.nodes = new int[][]{{0}, {1}, {2}};
    app.allFaces.phaseRatio = new float[]{0.9f}; // shorter than nodes - simulates a direct, non-lockstep assignment
    app.allFaces.ensurePhaseRatioLength();

    assertEquals(3, app.allFaces.phaseRatio.length);
    assertEquals(0.9f, app.allFaces.getPhaseRatio(0), 0.0001f); // preserved
    assertEquals(1, app.allFaces.getPhaseRatio(1), 0.0001f); // padded
    assertEquals(1, app.allFaces.getPhaseRatio(2), 0.0001f);
  }

  @Test
  void faces_ensurePhaseRatioLength_handlesANullArray () {
    app.allFaces.nodes = new int[][]{{0}, {1}};
    app.allFaces.phaseRatio = null;
    assertDoesNotThrow(() -> app.allFaces.ensurePhaseRatioLength());
    assertEquals(2, app.allFaces.phaseRatio.length);
    assertEquals(1, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allFaces.getPhaseRatio(1), 0.0001f);
  }

  @Test
  void faces_toXMLThenFromXML_roundTripsPhaseRatio () {
    app.allFaces.nodes = new int[][]{{5, 6, 7}};
    app.allFaces.options = new int[][]{{3, 2, 1, 1, 4, 1}};
    app.allFaces.phaseRatio = new float[]{0.65f};

    processing.data.XML root = new processing.data.XML("root");
    app.allFaces.to_XML(root);

    solarchvision_bim.Faces fresh = app.new Faces();
    fresh.from_XML(root);

    assertEquals(0.65f, fresh.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void faces_fromXML_missingPhaseRatioAttribute_fallsBackToOne () {
    // Simulates a save file written before phase ratio existed at all - no
    // "phaseRatio" attribute on the <item> element whatsoever, same
    // fallback convention as extraParams' own equivalent test.
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allFaces.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setContent("5,6,7");
    child.setInt("material", 0);
    child.setInt("tessellation", 0);
    child.setInt("layer", 0);
    child.setInt("visibility", 1);
    child.setInt("weight", 0);
    child.setInt("close", 0);
    // deliberately no "phaseRatio" attribute

    solarchvision_bim.Faces fresh = app.new Faces();
    fresh.from_XML(root);

    assertEquals(1, fresh.getPhaseRatio(0), 0.0001f);
  }

  // ================= Polylines ====================================

  @Test
  void polylines_makeEmpty_defaultsPhaseRatioToOneForEveryRow () {
    app.allPolylines.makeEmpty(2);
    assertEquals(2, app.allPolylines.phaseRatio.length);
    assertEquals(1, app.allPolylines.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allPolylines.getPhaseRatio(1), 0.0001f);
  }

  @Test
  void polylines_create_defaultsTheNewPolylinesPhaseRatioToOne () {
    app.allPolylines.create(new int[]{0, 1});
    assertEquals(1, app.allPolylines.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void polylines_setPhaseRatio_roundTripsAndClamps () {
    app.allPolylines.makeEmpty(1);

    app.allPolylines.setPhaseRatio(0, 0.33f);
    assertEquals(0.33f, app.allPolylines.getPhaseRatio(0), 0.0001f);

    app.allPolylines.setPhaseRatio(0, 2);
    assertEquals(1, app.allPolylines.getPhaseRatio(0), 0.0001f);

    app.allPolylines.setPhaseRatio(0, -1);
    assertEquals(0, app.allPolylines.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void polylines_getPhaseRatio_outOfRangeOrNull_defaultsToOne () {
    app.allPolylines.makeEmpty(1);
    assertEquals(1, app.allPolylines.getPhaseRatio(9), 0.0001f);

    app.allPolylines.phaseRatio = null;
    assertEquals(1, app.allPolylines.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void polylines_ensurePhaseRatioLength_padsAShorterArrayWithOnes () {
    app.allPolylines.nodes = new int[][]{{0}, {1}, {2}};
    app.allPolylines.phaseRatio = new float[]{0.7f};
    app.allPolylines.ensurePhaseRatioLength();

    assertEquals(3, app.allPolylines.phaseRatio.length);
    assertEquals(0.7f, app.allPolylines.getPhaseRatio(0), 0.0001f);
    assertEquals(1, app.allPolylines.getPhaseRatio(1), 0.0001f);
  }

  @Test
  void polylines_toXMLThenFromXML_roundTripsPhaseRatio () {
    app.allPolylines.nodes = new int[][]{{0, 1}};
    app.allPolylines.options = new int[][]{{0, 0, 0, 1, 0, 0, 0, 0}};
    app.allPolylines.phaseRatio = new float[]{0.8f};

    processing.data.XML root = new processing.data.XML("root");
    app.allPolylines.to_XML(root);

    solarchvision_bim.Polylines fresh = app.new Polylines();
    fresh.from_XML(root);

    assertEquals(0.8f, fresh.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void polylines_fromXML_missingPhaseRatioAttribute_fallsBackToOne () {
    processing.data.XML root = new processing.data.XML("root");
    processing.data.XML parent = root.addChild(app.allPolylines.CLASS_STAMP);
    parent.setInt("ni", 1);
    processing.data.XML child = parent.addChild("item");
    child.setInt("id", 0);
    child.setContent("0,1");
    child.setInt("material", 0);
    child.setInt("tessellation", 0);
    child.setInt("layer", 0);
    child.setInt("visibility", 1);
    child.setInt("weight", 0);
    child.setInt("close", 0);
    child.setInt("curveType", 0);
    child.setInt("isArc", 0);
    // deliberately no "phaseRatio" attribute

    solarchvision_bim.Polylines fresh = app.new Polylines();
    fresh.from_XML(root);

    assertEquals(1, fresh.getPhaseRatio(0), 0.0001f);
  }
}
