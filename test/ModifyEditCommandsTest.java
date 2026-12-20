import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Command-level coverage for the Modify/Edit matrix (command/docs/
// core-commands.md's own "Geometry editing" section: Copy/Move/Rotate[X|
// Y|Z]/Scale), verified against the actual compiled sketch, not just the
// literal command sequences in command/test/edits.svs or the test plan
// doc's own MOD-01/MOD-05 commands column.
//
// IMPORTANT CORRECTION found while verifying this (not a bug - this is
// the app's own documented, intentional "last" behavior, see __SELECT__'s
// own comment - but a real gotcha for anyone following edits.svs/the test
// plan literally): a bare "Select last" ALWAYS narrows the selection down
// to exactly the single most-recently-created object of the active
// category - even if the selection beforehand held several objects (e.g.
// an entire 6-face box). Confirmed directly: "Select faces all" (6
// faces) -> "Copy n:3 ..." (selection stays on the 18 new faces, the
// last copy's own 6) -> a bare "Select last" immediately narrows that
// down to just ONE face ([23], not [18..23]). So edits.svs's own
// Move/RotateZ/Scale lines, each preceded by a bare "Select last", only
// ever act on a single Face of the most recent box, not the whole box -
// every test below that wants to affect a whole object instead re-selects
// explicitly ("Select faces all" / "Select faces last N") rather than
// relying on a bare "Select last".
class ModifyEditCommandsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-modify-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  private float[] vertXYZ (int v) {
    return new float[]{(float) app.allPoints.getX(v), (float) app.allPoints.getY(v), (float) app.allPoints.getZ(v)};
  }

  private double minX (int faceIdx) {
    double mn = Double.POSITIVE_INFINITY;
    for (int v : app.allFaces.nodes[faceIdx]) mn = Math.min(mn, app.allPoints.getX(v));
    return mn;
  }

  // ================= MOD-01: Copy with an array offset =================

  @Test
  void copy_withArrayOffset_createsThreeBoxesSpacedApart_cumulatively () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all"); // the whole box (6 faces) - not a bare "Select last", see header
    assertEquals(6, app.Select3D.faceSelection.length, "setup check");

    app.runScriptLine("Copy n:3 dx:16 dy:0 dz:0");

    assertEquals(24, app.allFaces.nodes.length, "original 6 + 3 copies x 6 faces = 24");
    assertEquals(-4.0, minX(0), "the original box should be untouched");
    assertEquals(12.0, minX(6), "copy 1 should land 16 over from the original (-4 + 16)");
    assertEquals(28.0, minX(12), "copy 2 should land a further 16 over - offsets compound copy-to-copy, not all three landing at the same +16");
    assertEquals(44.0, minX(18), "copy 3 should land a further 16 over again (-4 + 3*16)");
    assertArrayEquals(new int[]{18, 19, 20, 21, 22, 23}, app.Select3D.faceSelection, "the selection should already be sitting on the newest copy's own faces after Copy - matches the test plan's own \"Select last after the copy selects only the newest copy\"");
  }

  // ================= The "Select last" narrowing gotcha itself =========

  @Test
  void bareSelectLast_afterAMultiFaceSelection_narrowsDownToJustOneFace () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Copy n:3 dx:16 dy:0 dz:0");
    assertEquals(6, app.Select3D.faceSelection.length, "setup check: selection is on the 3rd copy's own 6 faces");

    app.runScriptLine("Select last"); // bare, as edits.svs's own Move/RotateZ/Scale lines do

    assertEquals(1, app.Select3D.faceSelection.length, "a bare Select last always narrows to exactly one object, even starting from a 6-face selection - this is why a Move/Rotate/Scale run right after one only ever affects a single Face of the box, not the whole box");
  }

  // ================= MOD-02: Move on a selection ========================

  @Test
  void move_onASelection_shiftsExactlyThatSelection_leavesSiblingsUntouched () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:40 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces last 6"); // the "last N" extension - selects only the 2nd box's own 6 faces
    assertArrayEquals(new int[]{6, 7, 8, 9, 10, 11}, app.Select3D.faceSelection, "setup check");

    float[] firstBoxBefore = vertXYZ(app.allFaces.nodes[0][0]);
    float[] secondBoxBefore = vertXYZ(app.allFaces.nodes[6][0]);

    app.runScriptLine("Move dx:0 dy:0 dz:6");

    float[] firstBoxAfter = vertXYZ(app.allFaces.nodes[0][0]);
    float[] secondBoxAfter = vertXYZ(app.allFaces.nodes[6][0]);
    assertArrayEquals(firstBoxBefore, firstBoxAfter, 1e-6f, "the unselected sibling box must be completely untouched");
    assertEquals(secondBoxBefore[2] + 6, secondBoxAfter[2], 1e-9, "the selected box's Z should shift by exactly 6");
    assertEquals(secondBoxBefore[0], secondBoxAfter[0], 1e-9, "X should be unaffected by a Z-only move");
  }

  // ================= MOD-03: Rotate about an arbitrary pivot ============

  @Test
  void rotateZ_aboutAnArbitraryPivot_notTheObjectsOwnCenter () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    int v = app.allFaces.nodes[0][0];
    float[] before = vertXYZ(v);
    assertArrayEquals(new float[]{-4.0f, -4.0f, 4.0f}, before, 1e-6f, "setup check");

    app.runScriptLine("RotateZ r:90 x:10 y:0 z:0"); // pivot well away from the box's own center at the origin

    float[] after = vertXYZ(v);
    // Rotating (-4,-4) by +90 degrees about pivot (10,0): relative (-14,-4) -> (4,-14) -> absolute (14,-14)
    assertEquals(14.0, after[0], 1e-9, "X should land where rotating about the GIVEN pivot (10,0), not the box's own center, predicts");
    assertEquals(-14.0, after[1], 1e-9, "Y likewise");
    assertEquals(4.0, after[2], 1e-9, "Z is untouched by a Z-axis rotation");
  }

  // ================= MOD-04: Scale non-uniform vs uniform ===============

  @Test
  void scale_uniform_shrinksEvenlyAboutThePivot () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    int v = app.allFaces.nodes[0][0];

    app.runScriptLine("Scale s:0.5 x:0 y:0 z:0");

    assertArrayEquals(new float[]{-2.0f, -2.0f, 2.0f}, vertXYZ(v), 1e-6f, "every axis should shrink by the same 0.5 factor about the origin pivot");
  }

  @Test
  void scale_nonUniform_stretchesOnlyTheNamedAxis () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    int v = app.allFaces.nodes[0][0];

    app.runScriptLine("Scale sx:2 sy:1 sz:1 x:0 y:0 z:0");

    float[] after = vertXYZ(v);
    assertEquals(-8.0, after[0], 1e-9, "X should double (sx:2)");
    assertEquals(-4.0, after[1], 1e-9, "Y should be unaffected (sy:1)");
    assertEquals(4.0, after[2], 1e-9, "Z should be unaffected (sz:1)");
  }

  // ================= MOD-05: chained Copy -> Move -> Rotate -> Scale ===

  @Test
  void chainedEdits_eachStepActsOnTheCorrectMostRecentSelection () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    assertEquals(6, app.Select3D.faceSelection.length, "setup check");

    app.runScriptLine("Copy n:1 dx:16 dy:0 dz:0");
    assertEquals(12, app.allFaces.nodes.length, "setup check: original 6 + 1 copy's own 6");
    assertArrayEquals(new int[]{6, 7, 8, 9, 10, 11}, app.Select3D.faceSelection, "setup check: selection stays on the copy's own 6 faces, not narrowed - no bare Select last was run");

    int copyVertex = app.allFaces.nodes[6][0];
    float[] afterCopy = vertXYZ(copyVertex);
    assertEquals(12.0, afterCopy[0], 1e-9, "setup check: copy sits at -4+16=12");

    app.runScriptLine("Move dx:0 dy:0 dz:6");
    float[] afterMove = vertXYZ(copyVertex);
    assertEquals(afterCopy[0], afterMove[0], 1e-9, "Move only shifted Z - X should be unchanged by this step");
    assertEquals(afterCopy[2] + 6, afterMove[2], 1e-9, "Z should have shifted by exactly 6, continuing to act on the copy (the correct, most-recently-affected selection), not the untouched original box");

    // The original box must remain completely unaffected by any of this -
    // Copy/Move both ran against the selection (the copy), never the
    // original, which was never re-selected.
    float[] originalStillAt = vertXYZ(app.allFaces.nodes[0][0]);
    assertArrayEquals(new float[]{-4.0f, -4.0f, 4.0f}, originalStillAt, 1e-6f, "the original box must be untouched by the whole chain - it was selected only once, before the Copy, and never again");
  }

  // ================= MOD-11: Modify an empty selection ===================

  @Test
  void move_withNothingSelected_isANoOp_notASilentMoveOfTheLastRealSelection () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    int v = app.allFaces.nodes[0][0];
    float[] before = vertXYZ(v);

    app.runScriptLine("Select nothing");
    app.runScriptLine("Move dx:1 dy:0 dz:0");

    assertArrayEquals(before, vertXYZ(v), 1e-6f, "with nothing selected, Move must be a true no-op - not a silent move of whatever was last actually selected");
  }

  // ================= "Select ... last N" (undocumented-in-core-commands.md
  // extension, found reading __SELECT__ itself) ==========================

  @Test
  void selectLast_withATrailingCount_selectsThatManyMostRecentObjects () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:40 y:0 z:0 dx:8 dy:8 dz:8 r:0");

    app.runScriptLine("Select faces last 6");

    assertArrayEquals(new int[]{6, 7, 8, 9, 10, 11}, app.Select3D.faceSelection, "\"last N\" should select the N most-recently-created objects of the active category, not just one - lets a whole just-created multi-face object be selected without a Group");
  }
}
