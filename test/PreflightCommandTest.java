import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.AfterEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.ByteArrayOutputStream;
import java.io.PrintStream;
import java.lang.reflect.Field;
import processing.data.JSONObject;

// __PREFLIGHT__ (preflight.pde) - the "Preflight <command...>" command.
// Exercised through app.runScriptLine("Preflight ..."), the same entry
// point a typed script line reaches, with System.out captured the same
// way ConsolePrintHelpersTest.java does (println()-based output, no
// drawing/file I/O). Covers: the real camera is left bit-identical after
// a supported sub-command runs (the entire point of this command),
// before/after image positions genuinely differ for a camera move that
// should move the selection on screen, and the two error paths
// (unsupported target, no selection) print one JSON error line each and
// touch nothing.
class PreflightCommandTest {

  private solarchvision_bim app;
  private final PrintStream realOut = System.out;
  private ByteArrayOutputStream captured;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.build_allActions(); // Preflight's allowed phrases ("Dolly to Fit Selection", ...) dispatch through allActions
    // A real running app always has renderFrame() (viewport3D.pde) keep
    // cameraX/Y/Z/cameraFieldOfView/scale/etc. in sync with
    // positionX/Y/Z/rotation/zoom/dX/dY before any command ever runs -
    // this bare app never renders a frame, so do that sync once here
    // too: a real screen size (renderFrame()'s own "this.scale =
    // this.dY / this.referenceScale" - WIN3D's raw construction-time
    // default of 0 would otherwise force every projected image
    // position to 0 regardless of camera position) and
    // transform_3DViewport() for cameraX/Y/Z/cameraFieldOfView.
    app.WIN3D.dX = 1280;
    app.WIN3D.dY = 720;
    app.WIN3D.scale = app.WIN3D.dY / app.WIN3D.referenceScale;
    app.WIN3D.transform_3DViewport();
    captured = new ByteArrayOutputStream();
    System.setOut(new PrintStream(captured));
  }

  @AfterEach
  void tearDown () {
    System.setOut(realOut);
  }

  // Three widely-spread vertices on one selected face, so a camera pan
  // visibly changes their projected image position (a single point at
  // the origin wouldn't show much under a translation-only move).
  private void armThreeVertexFaceSelection () {
    app.allVertices = new float[][]{{-15, -5, 28.5f}, {0, 0, 0}, {10, 2, -8}};
    app.allFaces.nodes = new int[][]{{0, 1, 2}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.faceSelection = new int[]{0};
  }

  private String out () {
    return captured.toString();
  }

  // ================= camera left unchanged ===================================

  @Test
  void preflight_leavesEveryWIN3DPrimitiveFieldBitIdentical_afterASupportedCommand () throws IllegalAccessException {
    armThreeVertexFaceSelection();

    Field[] fields = app.WIN3D.getClass().getDeclaredFields();
    java.util.HashMap<String, Object> before = new java.util.HashMap<>();
    for (Field f : fields) {
      Class<?> t = f.getType();
      boolean isPrimitive = t == float.class || t == int.class || t == boolean.class || t == double.class || t == long.class;
      if (isPrimitive && !java.lang.reflect.Modifier.isStatic(f.getModifiers())) {
        f.setAccessible(true);
        before.put(f.getName(), f.get(app.WIN3D));
      }
    }

    app.runScriptLine("Preflight +PanView dx=10 dy=3");

    for (Field f : fields) {
      Class<?> t = f.getType();
      boolean isPrimitive = t == float.class || t == int.class || t == boolean.class || t == double.class || t == long.class;
      if (isPrimitive && !java.lang.reflect.Modifier.isStatic(f.getModifiers())) {
        f.setAccessible(true);
        assertEquals(before.get(f.getName()), f.get(app.WIN3D),
          "WIN3D." + f.getName() + " must be restored exactly after Preflight");
      }
    }
  }

  @Test
  void preflight_leavesCameraUnchanged_forAMultiWordAllowedPhraseToo () throws IllegalAccessException {
    armThreeVertexFaceSelection();
    float posXBefore = app.WIN3D.positionX;
    float posYBefore = app.WIN3D.positionY;
    float posZBefore = app.WIN3D.positionZ;
    int currentCameraIndexBefore = app.WIN3D.currentCameraIndex;

    app.runScriptLine("Preflight Dolly to Fit Selection");

    assertEquals(posXBefore, app.WIN3D.positionX, 0.0001f);
    assertEquals(posYBefore, app.WIN3D.positionY, 0.0001f);
    assertEquals(posZBefore, app.WIN3D.positionZ, 0.0001f);
    assertEquals(currentCameraIndexBefore, app.WIN3D.currentCameraIndex);
  }

  // ================= real projection, before vs after ========================

  @Test
  void preflight_reportsDifferentImagePositions_forACameraPanThatMovesTheView () {
    armThreeVertexFaceSelection();

    app.runScriptLine("Preflight +PanView dx=10 dy=0");

    String[] jsonLines = jsonOnlyLines();
    assertTrue(jsonLines.length >= 5, "expected a header line, 3 vertex lines and a summary line, got:\n" + out());

    JSONObject header = JSONObject.parse(jsonLines[0]);
    assertEquals("Preflight", header.getString("command"));
    assertEquals(3, header.getInt("selectionCount"));

    JSONObject vertex0 = JSONObject.parse(jsonLines[1]);
    JSONObject beforeProj = vertex0.getJSONObject("before");
    JSONObject afterProj = vertex0.getJSONObject("after");
    assertTrue(beforeProj.getBoolean("inFront"));
    assertTrue(afterProj.getBoolean("inFront"));
    assertNotEquals(beforeProj.getFloat("imageX"), afterProj.getFloat("imageX"), 0.0001f,
      "a +PanView dx=10 pan should move the projected X position of a vertex in front of the camera");

    JSONObject summary = JSONObject.parse(jsonLines[jsonLines.length - 1]).getJSONObject("summary");
    assertEquals(3, summary.getInt("total"));
  }

  // Captures interleave Preflight's own JSON lines with the ordinary
  // "(Command): ..."/"Hint: ..." console directive runScriptLine()
  // prints around every command (displayDirective()/printFeedback(),
  // runScript.pde) - not something __PREFLIGHT__ controls or should
  // suppress, since every other command behaves the same way. Filter
  // down to just the '{'-leading JSON lines this command itself prints.
  private String[] jsonOnlyLines () {
    // printSameLine() (uiConsoleBar.pde) - used for every "(Command): ..."
    // directive line in USER_GUI mode (the default/test mode) - writes a
    // bare "\r" with no trailing "\n", so it and __PREFLIGHT__'s own
    // println() right after it land on the same raw \n-delimited line,
    // with the directive text (padded to terminalWidth) immediately
    // before the JSON. Split on bare "\r" too, then take each line from
    // its first '{' onward rather than requiring the whole line to BE
    // JSON.
    String stripped = out().replaceAll("\u001B\\[[;\\d]*m", "");
    java.util.ArrayList<String> kept = new java.util.ArrayList<>();
    for (String line : stripped.split("\r|\n")) {
      int idx = line.indexOf('{');
      if (idx >= 0) kept.add(line.substring(idx).trim());
    }
    return kept.toArray(new String[0]);
  }

  // ================= error paths ==============================================

  @Test
  void preflight_reportsNoSelection_andTouchesNothing () {
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.faceSelection = new int[0];
    float posXBefore = app.WIN3D.positionX;

    app.runScriptLine("Preflight +PanView dx=10 dy=0");

    String[] jsonLines = jsonOnlyLines();
    assertEquals(1, jsonLines.length, "expected exactly one JSON line (the error), got:\n" + out());
    JSONObject error = JSONObject.parse(jsonLines[0]);
    assertEquals("no selection", error.getString("error"));
    assertEquals(posXBefore, app.WIN3D.positionX, 0.0001f);
  }

  @Test
  void preflight_rejectsATargetNotOnTheAllowlist_withoutRunningIt () {
    armThreeVertexFaceSelection();
    float posXBefore = app.WIN3D.positionX;

    app.runScriptLine("Preflight Delete Selection");

    String[] jsonLines = jsonOnlyLines();
    assertEquals(1, jsonLines.length, "expected exactly one JSON line (the error), got:\n" + out());
    JSONObject error = JSONObject.parse(jsonLines[0]);
    assertTrue(error.getString("error").startsWith("unsupported target"));
    assertEquals(posXBefore, app.WIN3D.positionX, 0.0001f,
      "an unsupported target must never actually run - selection/geometry edits are out of Preflight's safe scope");
  }

  @Test
  void preflight_withNoArguments_returnsAUsageHintAndPrintsNoJson () {
    String hint = app.runScriptLine("Preflight");

    assertEquals("+Preflight <command...>", hint);
    assertEquals(0, jsonOnlyLines().length);
  }
}
