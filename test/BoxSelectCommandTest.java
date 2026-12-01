import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// __BOXSELECT__ (new) and __RECTSELECT__'s own new "mode" param
// (extraCommands.pde) - the command-string parsing layer in front of
// Select3D.selectBox()/selectRect(), which BoxSelectTest.java/
// SelectRectTest.java already cover directly. These tests go through
// app.runScriptLine(...) instead, the same way MouseClickedTest.java's
// own "LeftClick"/"RightClick" command tests do, to pin down: the
// "mode" param actually maps to the right mouseButton value, it's
// restored afterwards either way (same mouseButton-temporarily-
// overridden-then-restored trick __LEFTCLICK__ already uses), and
// BoxSelect's own "mode" default (window) kicks in only when the param
// is left out entirely.
class BoxSelectCommandTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.build_allActions(); // RectSelect/BoxSelect now dispatch through allActions' own three-tier match first (runScriptDispatch.pde) before reaching the switch-case
  }

  private void armOneVertexFace () {
    app.allVertices = new float[][]{{0, 0, 0}};
    app.allFaces.nodes = new int[][]{{0}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
  }

  // ================= BoxSelect: mode param -> mouseButton, then restored =====

  @Test
  void boxSelect_modeWindow_mapsToLeftButton_andIsRestoredAfter () {
    armOneVertexFace();
    app.mouseButton = app.RIGHT; // deliberately opposite of LEFT, to confirm restoration below

    app.runScriptLine("BoxSelect x1=-10 y1=-10 z1=-10 x2=10 y2=10 z2=10 mode=window");

    assertArrayEquals(new int[]{0}, app.Select3D.faceSelection);
    assertEquals(app.RIGHT, app.mouseButton, "mouseButton must be restored after the simulated box select");
  }

  @Test
  void boxSelect_modeCrossing_mapsToRightButton_andIsRestoredAfter () {
    // A 2-vertex Polyline straddling the box - window would exclude
    // it, crossing includes it (same setup BoxSelectTest.java's own
    // windowMode_/crossingMode_ tests use at the Select3D layer).
    app.allVertices = new float[][]{{0, 0, 0}, {20, 0, 0}};
    app.allPolylines.nodes = new int[][]{{0, 1}};
    app.currentObjectCategory = app.ObjectCategory.POLYLINE;
    app.mouseButton = app.LEFT; // deliberately opposite of RIGHT, to confirm restoration below

    app.runScriptLine("BoxSelect x1=-10 y1=-10 z1=-10 x2=10 y2=10 z2=10 mode=crossing");

    assertArrayEquals(new int[]{0}, app.Select3D.polylineSelection);
    assertEquals(app.LEFT, app.mouseButton, "mouseButton must be restored after the simulated box select");
  }

  @Test
  void boxSelect_modeOmitted_defaultsToWindow_notWhateverMouseButtonAlreadyWas () {
    // Same straddling Polyline as above - window excludes it. mouseButton
    // is deliberately left at RIGHT (crossing's own button) beforehand,
    // to prove the default comes from BoxSelect's own stated "window"
    // fallback, not from inheriting the current mouseButton the way a
    // mode-less RectSelect call does.
    app.allVertices = new float[][]{{0, 0, 0}, {20, 0, 0}};
    app.allPolylines.nodes = new int[][]{{0, 1}};
    app.currentObjectCategory = app.ObjectCategory.POLYLINE;
    app.mouseButton = app.RIGHT;

    app.runScriptLine("BoxSelect x1=-10 y1=-10 z1=-10 x2=10 y2=10 z2=10");

    assertEquals(0, app.Select3D.polylineSelection.length);
    assertEquals(app.RIGHT, app.mouseButton, "mouseButton must be restored after the simulated box select");
  }

  @Test
  void boxSelect_tooFewArgs_returnsHint_doesNotThrow () {
    String hint = app.runScriptLine("BoxSelect x1=0 y1=0");
    assertEquals("BoxSelect x1=? y1=? z1=? x2=? y2=? z2=? [mode=window|crossing]", hint);
  }

  // ================= RectSelect: new "mode" param, same restoration ==========
  // Screen-space, so these need the same WIN3D/camera setup
  // SelectRectTest.java's own tests do - a point at world-space
  // (0,0,0) projects to image-space (0,0) with this camera.

  private void armCameraAndOneVertexFace () {
    app.WIN3D.projectionTypeIndex = 1; // perspective
    app.WIN3D.scale = 1;
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.cameraX = 0;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 10;
    app.overallScale = 1;
    armOneVertexFace();
  }

  @Test
  void rectSelect_modeWindow_mapsToLeftButton_andIsRestoredAfter () {
    armCameraAndOneVertexFace();
    app.mouseButton = app.RIGHT; // deliberately opposite of LEFT, to confirm restoration below

    // (0,0) is strictly inside (-10,-10)-(10,10), same as SelectRectTest.java's own equivalent test.
    app.runScriptLine("RectSelect x1=-10 y1=-10 x2=10 y2=10 mode=window");

    assertArrayEquals(new int[]{0}, app.Select3D.faceSelection);
    assertEquals(app.RIGHT, app.mouseButton, "mouseButton must be restored after the simulated rect select");
  }

  @Test
  void rectSelect_modeOmitted_fallsBackToWhateverMouseButtonAlreadyWas () {
    // Unlike BoxSelect, a mode-less RectSelect call keeps relying on
    // the real mouseButton (performRectSelect()'s own live-drag call
    // never passes mode: at all) - this pins down that the new param
    // changes nothing when it's absent.
    armCameraAndOneVertexFace();
    app.mouseButton = app.LEFT;

    app.runScriptLine("RectSelect x1=-10 y1=-10 x2=10 y2=10");

    assertArrayEquals(new int[]{0}, app.Select3D.faceSelection);
    assertEquals(app.LEFT, app.mouseButton);
  }
}
