import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// drawPropertiesModifySelectedTab()'s (uiRollout.pde) own per-category
// index union - modifySelectedCategoryUnion() (extraParamsSelection.
// pde) is the pure, non-drawing piece of "display the union of the
// spinners for editing selection", so that's what's covered here (the
// draw method itself isn't JUnit-reachable, same as every other
// Processing-drawn rollout page - see SceneExplorerTest.java's own
// class comment for why).
class ModifySelectedCategoryUnionTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
  }

  private int makeFace () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(1, 1, 0);
    return app.allFaces.create(new int[]{ p0, p1, p2 });
  }

  @Test
  void emptySelection_returnsEmptyMap () {
    assertEquals(0, app.modifySelectedCategoryUnion().size());
  }

  @Test
  void singleCategoryDirectSelection_oneEntry () {
    int f0 = makeFace();
    int f1 = makeFace();
    app.Select3D.faceSelection = new int[]{ f0, f1 };

    java.util.LinkedHashMap<String, java.util.ArrayList<Integer>> union = app.modifySelectedCategoryUnion();

    assertEquals(1, union.size());
    assertEquals(java.util.Arrays.asList(f0, f1), union.get("face"));
  }

  @Test
  void mixedDirectSelection_unionsEachCategorySeparately () {
    int f0 = makeFace();
    app.Select3D.faceSelection = new int[]{ f0 };
    app.Select3D.cameraSelection = new int[]{ 0 }; // a fresh scene already has camera 0

    java.util.LinkedHashMap<String, java.util.ArrayList<Integer>> union = app.modifySelectedCategoryUnion();

    assertEquals(2, union.size());
    assertEquals(java.util.Arrays.asList(f0), union.get("face"));
    assertEquals(java.util.Arrays.asList(0), union.get("camera"));
  }

  @Test
  void selectedGroup_expandsToItsMemberCategories () {
    int f0 = makeFace();
    int f1 = makeFace();
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, f0);
    app.allGroups.setStop_Face(0, f1); // group 0 owns both faces, nothing else
    app.Select3D.groupSelection = new int[]{ 0 };

    java.util.LinkedHashMap<String, java.util.ArrayList<Integer>> union = app.modifySelectedCategoryUnion();

    // Only "face" shows up - the group itself contributes no "group"
    // entry (Modify Selected has nothing typed to show for a group
    // entity), and the group has no polyline/model1d/model2d/solid
    // members here.
    assertEquals(1, union.size());
    assertEquals(java.util.Arrays.asList(f0, f1), union.get("face"));
  }

  @Test
  void directSelectionAndGroupMember_sameEntity_deduplicated () {
    int f0 = makeFace();
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, f0);
    app.allGroups.setStop_Face(0, f0);
    app.Select3D.faceSelection = new int[]{ f0 }; // f0 directly selected too
    app.Select3D.groupSelection = new int[]{ 0 };

    java.util.LinkedHashMap<String, java.util.ArrayList<Integer>> union = app.modifySelectedCategoryUnion();

    assertEquals(1, union.size());
    assertEquals(java.util.Arrays.asList(f0), union.get("face")); // f0 counted once, not twice
  }

  @Test
  void groupWithMembersAcrossCategories_unionCoversEachOne () {
    int f0 = makeFace();
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int poly0 = app.allPolylines.create(new int[]{ p0, p1 });

    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, f0);
    app.allGroups.setStop_Face(0, f0);
    app.allGroups.setStart_Polyline(0, poly0);
    app.allGroups.setStop_Polyline(0, poly0);
    app.Select3D.groupSelection = new int[]{ 0 };

    java.util.LinkedHashMap<String, java.util.ArrayList<Integer>> union = app.modifySelectedCategoryUnion();

    assertEquals(2, union.size());
    assertEquals(java.util.Arrays.asList(f0), union.get("face"));
    assertEquals(java.util.Arrays.asList(poly0), union.get("polyline"));
  }

  @Test
  void emptyGroupSelectedAlone_resolvesToEmptyUnion () {
    app.allGroups.makeEmpty(1); // no ranges set at all - nothing in any category
    app.Select3D.groupSelection = new int[]{ 0 };

    assertEquals(0, app.modifySelectedCategoryUnion().size());
  }
}
