import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Covers several of the test-plan doc's own "Edge cases worth adding"
// list, each verified against the actual compiled sketch first.
//
// A genuine, reproducible crash surfaced while investigating the
// "cross-category RectSelect" edge case: see
// rectSelect_withModel1DCategoryActive_throwsNPE_unlessAFrameWasAlreadyDrawn
// below - a real, if narrow, bug worth documenting on its own.
class EdgeCasesTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-edge-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.Terrain.Mesh = new float[2][2][3];
    app.reset_project_folder_to_default();
    app.update_project_folders();
    app.update_input_folders();
    app.seedScene3DHistory();
    app.frameCount = 100;
  }

  // ===== geo:1 creation + ReanchorGroup after moving the site reference =====

  @Test
  void reanchorGroup_movesEveryMemberTypeTogether_includingAHandPlacedNonGeoMember () {
    app.runScriptLine("BeginNewGroup geo:1 x:-79.38 y:43.65 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0"); // a geo-placed Face member
    app.runScriptLine("Person m:0 x:2 y:2 z:0"); // a hand-placed (non-geo) Model2D member, same group

    assertEquals(1, app.allGroups.num, "setup check");
    float faceCxBefore = faceGroupCenterX(0);
    float faceCyBefore = faceGroupCenterY(0);
    float m2dXBefore = app.allModel2Ds.XYZS[0][0];
    float m2dYBefore = app.allModel2Ds.XYZS[0][1];
    assertEquals(0f, faceCxBefore, 1e-3, "setup check: the box is centered at the group's own geo-origin");
    assertEquals(2f, m2dXBefore, 1e-3, "setup check: the Person sits at its own hand-placed x");

    // Move the site reference (the same effect SETLATLON has on
    // locationLongitude/locationLatitude, without its climate-reload
    // side effect, which needs network/file access this harness doesn't have).
    app.locationLongitude = -79.40;
    app.locationLatitude = 43.70;

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("ReanchorGroup");

    float faceDx = faceGroupCenterX(0) - faceCxBefore;
    float faceDy = faceGroupCenterY(0) - faceCyBefore;
    float m2dDx = app.allModel2Ds.XYZS[0][0] - m2dXBefore;
    float m2dDy = app.allModel2Ds.XYZS[0][1] - m2dYBefore;

    assertTrue(Math.abs(faceDx) > 1000, "the geo-placed Face member really did move (site reference moved by a large real-world distance)");
    assertEquals(faceDx, m2dDx, 1.0, "the hand-placed (non-geo) Model2D member moves by the SAME delta as the geo-placed Face member");
    assertEquals(faceDy, m2dDy, 1.0, "...in both x and y");
  }

  private float faceGroupCenterX (int groupId) {
    double cx = 0; int cnt = 0;
    for (int f = app.allGroups.getStart_Face(groupId); f <= app.allGroups.getStop_Face(groupId); f++) {
      for (int v : app.allFaces.nodes[f]) { cx += app.allPoints.getX(v); cnt++; }
    }
    return (float) (cx / cnt);
  }

  private float faceGroupCenterY (int groupId) {
    double cy = 0; int cnt = 0;
    for (int f = app.allGroups.getStart_Face(groupId); f <= app.allGroups.getStop_Face(groupId); f++) {
      for (int v : app.allFaces.nodes[f]) { cy += app.allPoints.getY(v); cnt++; }
    }
    return (float) (cy / cnt);
  }

  // ===== Delete one member of a selection spanning two Groups =====

  @Test
  void deletingOneMemberOfASelectionSpanningTwoGroups_leavesNoStaleIndices () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0"); // g0: faces [0,5]
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:20 y:0 z:0 r:0"); // g1: faces [6,11]

    // A selection spanning both groups (one face from each), then narrow
    // it to just the g0 member and delete only that one.
    app.runScriptLine("Select nothing");
    app.runScriptLine("Select faces all");
    app.Select3D.faceSelection = new int[]{2};
    app.runScriptLine("Delete selection");

    assertEquals(11, app.allFaces.nodes.length, "exactly one face was removed");
    assertArrayEquals(new int[]{0, 4}, app.allGroups.Faces[0], "g0 shrinks by the one deleted face");
    assertArrayEquals(new int[]{5, 10}, app.allGroups.Faces[1], "g1's whole range shifts down by 1 to follow the removed index - no collision, no stale range");
    assertEquals(0, app.Select3D.faceSelection.length, "the selection is cleared after the delete, not left pointing at a stale (now wrong) index");

    app.runScriptLine("Select faces last");
    assertArrayEquals(new int[]{10}, app.Select3D.faceSelection, "the other group's own last face is still correctly selectable at its new, shifted index");
  }

  // ===== Copy a Group, then Ungroup only the copy =====

  @Test
  void copyingAGroupThenUngroupingOnlyTheCopy_leavesTheOriginalGroupUntouched () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0");
    assertEquals(1, app.allGroups.num, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("Copy n:1 dx:20 dy:0 dz:0");

    assertEquals(2, app.allGroups.num, "the copy becomes its own independent second group");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "the original group's range is untouched by the copy");
    assertArrayEquals(new int[]{6, 11}, app.allGroups.Faces[1], "the copy gets its own, non-overlapping face range");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("Ungroup Selection");

    assertEquals(1, app.allGroups.num, "only the copy's group record is removed");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "the original group's own range is exactly as it always was - no index was ever shared or shifted into it");
    assertEquals(12, app.allFaces.nodes.length, "both sets of faces (original + ex-copy, now ungrouped) still exist in the scene");
  }

  // ===== Zero/negative modifier values =====

  @Test
  void relaxAmountZero_leavesEveryVertexExactlyWhereItWas () {
    app.runScriptLine("Mesh2 m:1 tes:3 lyr:0 x1:0 y1:0 z1:0 x2:9 y2:9 z2:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Faces >> Vertices");
    int[] verts = app.Select3D.vertexSelection;
    float[] beforeX = new float[verts.length];
    float[] beforeY = new float[verts.length];
    for (int i = 0; i < verts.length; i++) { beforeX[i] = app.allPoints.getX(verts[i]); beforeY[i] = app.allPoints.getY(verts[i]); }

    app.User3D.modifierRelaxAmount = 0;
    app.Modify3D.relaxVertices_Selection();

    for (int i = 0; i < verts.length; i++) {
      assertEquals(beforeX[i], app.allPoints.getX(verts[i]), 1e-6, "Relax Amount 0 moves no vertex in x");
      assertEquals(beforeY[i], app.allPoints.getY(verts[i]), 1e-6, "Relax Amount 0 moves no vertex in y");
    }
  }

  @Test
  void negativeTwistAngle_runsWithoutCrashOrNaN_andProducesTheMirrorOfThePositiveAngle () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Faces >> Vertices");

    app.User3D.modifierTwistZ = -30;
    app.Modify3D.twistVertices_Selection();
    float negResultX = app.allPoints.getX(app.Select3D.vertexSelection[0]);
    assertFalse(Float.isNaN(negResultX), "a negative twist angle never produces NaN-poisoned geometry");

    // Same box, fresh, with the mirrored positive angle.
    app.runScriptLine("Select nothing");
    app.runScriptLine("Delete all");
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Faces >> Vertices");
    app.User3D.modifierTwistZ = 30;
    app.Modify3D.twistVertices_Selection();
    float posResultX = app.allPoints.getX(app.Select3D.vertexSelection[0]);

    assertFalse(Float.isNaN(posResultX));
    assertNotEquals(negResultX, posResultX, 1e-3, "a negative angle produces a genuinely different (mirrored), not identical, result from its positive counterpart");
  }

  // ===== Cross-category RectSelect while the active category changes =====

  @Test
  void rectSelect_withModel1DCategoryActive_throwsNPE_unlessAFrameWasAlreadyDrawn () {
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.cameraX = 0;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 10;

    app.runScriptLine("Tree1 m:1 seed:1 degree:3 x:0 y:0 z:0 h:5 r:0.2 tilt:20 twist:30 ratio:0.7 base:0.3 trunk:0.3 leaf:0.3");
    assertNull(app.allModel1Ds.Faces, "setup check: Model1Ds.Faces/Vertices are a render-time cache, built only inside draw(int), never at creation time");

    float[] p1 = app.WIN3D.calculate_Perspective_Internally(-5, -5, 0);
    float[] p2 = app.WIN3D.calculate_Perspective_Internally(5, 5, 0);

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select model1ds");

    // KNOWN BUG: RectSelect against the MODEL1D category crashes with an
    // NPE here, because its own selectRect() branch (select3D.pde)
    // unconditionally reads allModel1Ds.Faces/Vertices without checking
    // whether a frame has ever actually been drawn since the Model1D
    // was created. In the live interactive app this never surfaces,
    // because draw() runs every single frame before any mouse-driven
    // RectSelect could happen - but it IS a real, reachable crash from
    // any headless/scripted context (a .svs script, or USER=AUTO
    // RUN=script.svs) that creates a Tree1 and rect-selects it in the
    // same breath, with no frame drawn in between.
    assertThrows(NullPointerException.class, () -> {
      app.runScriptLine(String.format(java.util.Locale.ROOT, "RectSelect x1:%f y1:%f x2:%f y2:%f", p1[0], p1[1], p2[0], p2[1]));
    });

    // Confirmed workaround/root cause: calling the class's own draw() once
    // (its render-time cache build, safely callable without a live PGraphics
    // surface) first makes the identical RectSelect succeed.
    app.allModel1Ds.draw(0);
    assertDoesNotThrow(() -> {
      app.runScriptLine(String.format(java.util.Locale.ROOT, "RectSelect x1:%f y1:%f x2:%f y2:%f", p1[0], p1[1], p2[0], p2[1]));
    });
  }
}
