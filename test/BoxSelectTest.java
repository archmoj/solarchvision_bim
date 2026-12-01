import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Select3D.selectBox() (select3D.pde) - the world-space AABB
// counterpart to selectRect() (SelectRectTest.java's own target).
// Mirrors that file's own naturally-safe-vs-needs-an-explicit-empty-
// Faces-array category split (same reasoning, same classes), but needs
// none of SelectRectTest.java's own WIN3D/camera setup: boxTest_vertex()
// tests plain world coordinates directly, with no
// WIN3D.calculate_Perspective_Internally() projection step in between.
//
// GROUP is deliberately not covered here the way SelectRectTest.java
// covers it for selectRect() - selectBox() has no Group branch at all
// (select3D.pde's own header comment on selectBox() explains why), so
// there's nothing to test beyond "currentObjectCategory == GROUP selects
// nothing", which every other category already demonstrates implicitly
// via its own "wrong category selected" non-interference.
class BoxSelectTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= naturally-safe categories, empty scene ==================

  @Test
  void faceCategory_onAnEmptyScene_doesNotThrow_selectionStaysEmpty () {
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.mouseButton = app.LEFT;

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));

    assertEquals(0, app.Select3D.faceSelection.length);
  }

  @Test
  void polylineCategory_onAnEmptyScene_doesNotThrow_selectionStaysEmpty () {
    app.currentObjectCategory = app.ObjectCategory.POLYLINE;
    app.mouseButton = app.LEFT;

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));

    assertEquals(0, app.Select3D.polylineSelection.length);
  }

  @Test
  void vertexCategory_onAnEmptyScene_doesNotThrow_selectionStaysEmpty () {
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.mouseButton = app.LEFT;

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));

    assertEquals(0, app.Select3D.vertexSelection.length);
  }

  // ================= categories needing an explicit empty Faces array ========

  @Test
  void solidCategory_withNoFaces_doesNotThrow () {
    app.currentObjectCategory = app.ObjectCategory.SOLID;
    app.mouseButton = app.LEFT;
    app.allSolids.Faces = new int[0][];

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));
  }

  @Test
  void model2DCategory_withNoFaces_doesNotThrow () {
    app.currentObjectCategory = app.ObjectCategory.MODEL2D;
    app.mouseButton = app.LEFT;
    app.allModel2Ds.Faces = new int[0][];

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));
  }

  @Test
  void sectionCategory_withNoFaces_doesNotThrow () {
    app.currentObjectCategory = app.ObjectCategory.SECTION;
    app.mouseButton = app.LEFT;
    app.allSections.Faces = new int[0][];

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));
  }

  @Test
  void model1DCategory_withNoFaces_doesNotThrow () {
    app.currentObjectCategory = app.ObjectCategory.MODEL1D;
    app.mouseButton = app.LEFT;
    app.allModel1Ds.Faces = new int[0][];

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));
  }

  @Test
  void cameraCategory_withNoFaces_doesNotThrow () {
    app.currentObjectCategory = app.ObjectCategory.CAMERA;
    app.mouseButton = app.LEFT;
    app.allCameras.Faces = new int[0][];

    assertDoesNotThrow(() -> app.Select3D.selectBox(-10, -10, -10, 10, 10, 10));
  }

  // ================= GROUP: no branch at all - never selected by BoxSelect ===

  @Test
  void groupCategory_isNeverSelected_evenWithAQualifyingFaceMember () {
    // Same single-vertex face as armOneVertexFace() below, now also
    // made a Group's own sole member (Start_Face/Stop_Face = 0) - were
    // selectBox() to have a Group branch the way selectRect() does,
    // this exact setup would select it; it doesn't, by design.
    armOneVertexFace();
    app.allGroups.num = 1;
    app.allGroups.Faces = new int[][]{{0, 0}}; // {start,stop} = this one Face, the Groups class' own [n][0]/[n][1] convention
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.mouseButton = app.LEFT;

    app.Select3D.selectBox(-10, -10, -10, 10, 10, 10);

    assertEquals(0, app.Select3D.groupSelection.length);
  }

  // ================= FACE, with one real vertex: boxTest_vertex's own decision ====

  private void armOneVertexFace () {
    app.allVertices = new float[][]{{0, 0, 0}};
    app.allFaces.nodes = new int[][]{{0}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
  }

  @Test
  void leftClick_boxContainingTheVertex_selectsTheFace () {
    armOneVertexFace();
    app.mouseButton = app.LEFT;

    // (0,0,0) is strictly inside (-10,-10,-10)-(10,10,10).
    app.Select3D.selectBox(-10, -10, -10, 10, 10, 10);

    assertArrayEquals(new int[]{0}, app.Select3D.faceSelection);
  }

  @Test
  void leftClick_boxNotContainingTheVertex_doesNotSelectTheFace () {
    armOneVertexFace();
    app.mouseButton = app.LEFT;

    // (0,0,0) is outside (5,5,5)-(10,10,10).
    app.Select3D.selectBox(5, 5, 5, 10, 10, 10);

    assertEquals(0, app.Select3D.faceSelection.length);
  }

  @Test
  void reversedCorners_selectTheSameFaceAsTheirSortedEquivalent () {
    // isInsideBox() (globalFunctions.pde) sorts each axis itself, so a
    // box typed with its corners the "wrong" way round around still
    // behaves exactly like the sorted (-10,-10,-10)-(10,10,10) box
    // above - unlike RectSelect's own screen-space isInside(), which
    // leans on mouseReleased.pde's own pre-sorting and would silently
    // select nothing for reversed corners.
    armOneVertexFace();
    app.mouseButton = app.LEFT;

    app.Select3D.selectBox(10, 10, 10, -10, -10, -10);

    assertArrayEquals(new int[]{0}, app.Select3D.faceSelection);
  }

  // ================= window vs crossing: a 2-vertex Polyline straddling the box ===
  // One vertex (0,0,0) inside the test box, the other (20,0,0) well
  // outside it - window (LEFT) must exclude the whole Polyline since
  // not every vertex is inside; crossing (RIGHT) must include it since
  // at least one vertex is.

  private void armStraddlingPolyline () {
    app.allVertices = new float[][]{{0, 0, 0}, {20, 0, 0}};
    app.allPolylines.nodes = new int[][]{{0, 1}};
    app.currentObjectCategory = app.ObjectCategory.POLYLINE;
  }

  @Test
  void windowMode_excludesAnObjectWithOnlySomeVerticesInside () {
    armStraddlingPolyline();
    app.mouseButton = app.LEFT; // window

    app.Select3D.selectBox(-10, -10, -10, 10, 10, 10);

    assertEquals(0, app.Select3D.polylineSelection.length);
  }

  @Test
  void crossingMode_includesAnObjectWithOnlySomeVerticesInside () {
    armStraddlingPolyline();
    app.mouseButton = app.RIGHT; // crossing

    app.Select3D.selectBox(-10, -10, -10, 10, 10, 10);

    assertArrayEquals(new int[]{0}, app.Select3D.polylineSelection);
  }

  // ================= add/subtract/replace (toggleSelection(), reused as-is) =====

  @Test
  void replace_defaultMode_clearsWhateverWasSelectedBefore () {
    armOneVertexFace();
    app.mouseButton = app.LEFT;
    app.Select3D.faceSelection = new int[]{0}; // already selected, from some earlier action

    app.addNewSelectionToPreviousSelection = 0; // replace (default)
    // A box that misses the face entirely - still clears the prior
    // selection outright, same "replace" behavior selectRect() itself
    // already has (deselectAll() runs before anything else).
    app.Select3D.selectBox(5, 5, 5, 10, 10, 10);

    assertEquals(0, app.Select3D.faceSelection.length);
  }

  @Test
  void add_unionsWithWhateverWasSelectedBefore () {
    app.allVertices = new float[][]{{0, 0, 0}, {100, 100, 100}};
    app.allFaces.nodes = new int[][]{{0}, {1}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.mouseButton = app.LEFT;
    app.Select3D.faceSelection = new int[]{1}; // face 1 already selected

    app.addNewSelectionToPreviousSelection = 1; // add
    app.Select3D.selectBox(-10, -10, -10, 10, 10, 10); // only reaches face 0

    int[] sorted = sort(app.Select3D.faceSelection);
    assertArrayEquals(new int[]{0, 1}, sorted);
  }

  @Test
  void subtract_removesAQualifyingObjectFromWhatWasAlreadySelected () {
    armOneVertexFace();
    app.mouseButton = app.LEFT;
    app.Select3D.faceSelection = new int[]{0}; // already selected

    app.addNewSelectionToPreviousSelection = -1; // subtract
    app.Select3D.selectBox(-10, -10, -10, 10, 10, 10); // reaches face 0 again

    assertEquals(0, app.Select3D.faceSelection.length);
  }

  private int[] sort (int[] arr) {
    int[] copy = java.util.Arrays.copyOf(arr, arr.length);
    java.util.Arrays.sort(copy);
    return copy;
  }
}
