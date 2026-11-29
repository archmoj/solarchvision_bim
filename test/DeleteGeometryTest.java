import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import processing.core.PImage;

class DeleteGeometryTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // Builds a length-`len` float row with `first` in slot 0 and zeros
  // elsewhere - just enough to both satisfy an array's expected column
  // count and be individually distinguishable for order-preservation
  // assertions after a deletion.
  private float[] floatRow (int len, float first) {
    float[] row = new float[len];
    row[0] = first;
    return row;
  }

  // --- removeIndices ----------------------------------------------

  @Test
  void removeIndices_dropsTheGivenPositionsPreservingOrder () {
    int[] result = app.Delete3D.removeIndices(new int[]{10, 20, 30, 40}, new int[]{1, 3});
    assertArrayEquals(new int[]{10, 30}, result);
  }

  @Test
  void removeIndices_dedupesRepeatedIdsAndIgnoresOutOfRangeOnes () {
    // id 1 appears twice; id -1 and id 99 are out of range for a
    // length-3 array and should be silently ignored, not crash.
    int[] result = app.Delete3D.removeIndices(new int[]{10, 20, 30}, new int[]{1, 1, -1, 99});
    assertArrayEquals(new int[]{10, 30}, result);
  }

  @Test
  void removeIndices_returnsTheSameArrayUnchangedForAnEmptyIdList () {
    int[] original = {10, 20, 30};
    int[] result = app.Delete3D.removeIndices(original, new int[]{});
    assertSame(original, result); // the actual early-return identity, not just an equal copy
  }

  @Test
  void removeIndices_returnsTheSameArrayUnchangedWhenEveryIdIsOutOfRange () {
    int[] original = {10, 20, 30};
    int[] result = app.Delete3D.removeIndices(original, new int[]{-5, 99});
    assertSame(original, result);
  }

  @Test
  void removeIndices_worksOnTheInt2DOverloadToo () {
    int[][] result = app.Delete3D.removeIndices(new int[][]{{0}, {1}, {2}, {3}}, new int[]{0, 2});
    assertEquals(2, result.length);
    assertArrayEquals(new int[]{1}, result[0]);
    assertArrayEquals(new int[]{3}, result[1]);
  }

  @Test
  void removeIndices_worksOnTheFloat2DOverloadToo () {
    float[][] result = app.Delete3D.removeIndices(
      new float[][]{{0, 0, 0}, {1, 1, 1}, {2, 2, 2}}, new int[]{1});
    assertEquals(2, result.length);
    assertArrayEquals(new float[]{0, 0, 0}, result[0], 0.0001f);
    assertArrayEquals(new float[]{2, 2, 2}, result[1], 0.0001f);
  }

  @Test
  void removeIndices_worksOnTheFloat1DOverloadToo () {
    // Added for phaseRatio (faces.pde's/polylines.pde's own getPhaseRatio()
    // comment) - same dedupe/out-of-range/early-return behavior as every
    // other overload above, just for a plain float[].
    float[] result = app.Delete3D.removeIndices(new float[]{0.1f, 0.2f, 0.3f, 0.4f}, new int[]{1, 3});
    assertArrayEquals(new float[]{0.1f, 0.3f}, result, 0.0001f);
  }

  // --- isolatedVertices_Scene ---------------------------------------

  @Test
  void isolatedVerticesScene_removesEveryVertexNotReferencedByAnyFaceOrPolyline () {
    app.allVertices = new float[][]{{0, 0, 0}, {1, 1, 1}, {2, 2, 2}, {3, 3, 3}};
    app.allFaces.nodes = new int[][]{{0, 2}}; // points 1 and 3 are unused
    app.allPolylines.nodes = new int[0][];

    app.Delete3D.isolatedVertices_Scene();

    assertEquals(2, app.allVertices.length);
    assertArrayEquals(new float[]{0, 0, 0}, app.allVertices[0], 0.0001f);
    assertArrayEquals(new float[]{2, 2, 2}, app.allVertices[1], 0.0001f);

    // Point 2 survived but shifted down to index 1 (point 1, before it,
    // was removed) - the face's own reference must follow that shift.
    assertArrayEquals(new int[]{0, 1}, app.allFaces.nodes[0]);
  }

  // --- isolatedVertices_Selection ------------------------------------

  @Test
  void isolatedVerticesSelection_onlyConsidersVerticesWithinTheGivenSelection () {
    // Points 1, 2, and 3 are all genuinely unused - but only 1 and 2 are
    // in vertexSelection, so point 3 must survive untouched despite also
    // being unreferenced.
    app.allVertices = new float[][]{{0, 0, 0}, {1, 1, 1}, {2, 2, 2}, {3, 3, 3}};
    app.allFaces.nodes = new int[][]{{0}};
    app.allPolylines.nodes = new int[0][];
    app.Select3D.vertexSelection = new int[]{1, 2};

    app.Delete3D.isolatedVertices_Selection();

    assertEquals(2, app.allVertices.length); // only 1 and 2 removed, not 3
    assertArrayEquals(new float[]{0, 0, 0}, app.allVertices[0], 0.0001f);
    assertArrayEquals(new float[]{3, 3, 3}, app.allVertices[1], 0.0001f); // point 3, shifted down
    assertArrayEquals(new int[]{0}, app.allFaces.nodes[0]);
    assertEquals(0, app.Select3D.vertexSelection.length); // deselected afterward
  }

  @Test
  void isolatedVerticesSelection_isANoOpWhenNothingIsSelected () {
    app.allVertices = new float[][]{{0, 0, 0}, {1, 1, 1}};
    app.allFaces.nodes = new int[0][];
    app.allPolylines.nodes = new int[0][];
    app.Select3D.vertexSelection = new int[]{};

    app.Delete3D.isolatedVertices_Selection();

    assertEquals(2, app.allVertices.length); // untouched
  }

  // --- faceSelection (a full integration test) -----------------------

  @Test
  void selectedFaces_shrinksAndShiftsOwningGroupsThenCompactsTheFaceArrays () {
    app.allVertices = new float[4][3]; // just needs to be big enough for convert_Faces_to_Vertices' bookkeeping
    app.allFaces.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allFaces.options = new int[][]{{0}, {1}, {2}, {3}};

    app.allGroups.makeEmpty(2);
    app.allGroups.Faces[0] = new int[]{0, 1}; // group 0 owns faces 0-1
    app.allGroups.Faces[1] = new int[]{2, 3}; // group 1 owns faces 2-3, entirely after the deleted face

    app.Select3D.faceSelection = new int[]{1}; // delete face 1 (inside group 0's range)

    app.Delete3D.faceSelection();

    // group 0 shrinks by 1 (the deleted face was inside its range);
    // group 1 shifts down by 1 entirely (it came after the deleted face).
    assertArrayEquals(new int[]{0, 0}, app.allGroups.Faces[0]);
    assertArrayEquals(new int[]{1, 2}, app.allGroups.Faces[1]);

    assertEquals(3, app.allFaces.nodes.length);
    assertArrayEquals(new int[]{0}, app.allFaces.nodes[0]);
    assertArrayEquals(new int[]{2}, app.allFaces.nodes[1]);
    assertArrayEquals(new int[]{3}, app.allFaces.nodes[2]);
  }

  @Test
  void selectedFaces_compactsExtraParamsInLockstepWithNodesAndOptions () {
    app.allVertices = new float[4][3];
    app.allFaces.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allFaces.options = new int[][]{{0}, {1}, {2}, {3}};
    app.allFaces.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};

    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 3};

    app.Select3D.faceSelection = new int[]{1};

    app.Delete3D.faceSelection();

    assertEquals(3, app.allFaces.extraParams.length);
    assertEquals("{\"i\":0}", app.allFaces.getExtraParams(0));
    assertEquals("{\"i\":2}", app.allFaces.getExtraParams(1));
    assertEquals("{\"i\":3}", app.allFaces.getExtraParams(2));
  }

  @Test
  void selectedFaces_compactsPhaseRatioInLockstepWithNodesAndOptions () {
    // Same shape as selectedFaces_compactsExtraParamsInLockstepWithNodesAndOptions()
    // just above, for the other per-item parallel array (faces.pde's own
    // getPhaseRatio()/ensurePhaseRatioLength() comment).
    app.allVertices = new float[4][3];
    app.allFaces.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allFaces.options = new int[][]{{0}, {1}, {2}, {3}};
    app.allFaces.phaseRatio = new float[]{0.1f, 0.2f, 0.3f, 0.4f};

    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 3};

    app.Select3D.faceSelection = new int[]{1};

    app.Delete3D.faceSelection();

    assertEquals(3, app.allFaces.phaseRatio.length);
    assertEquals(0.1f, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(0.3f, app.allFaces.getPhaseRatio(1), 0.0001f);
    assertEquals(0.4f, app.allFaces.getPhaseRatio(2), 0.0001f);
  }

  // --- polylineSelection ---------------------------------------------
  //
  // Structurally identical to faceSelection above, just against
  // allPolylines/allGroups.Polylines - confirms it's wired to the right
  // arrays and not accidentally sharing logic with the Faces path.

  @Test
  void selectedPolylines_shrinksAndShiftsOwningGroupsThenCompactsThePolylineArrays () {
    app.allVertices = new float[4][3];
    app.allPolylines.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allPolylines.options = new int[][]{{0}, {1}, {2}, {3}};

    app.allGroups.makeEmpty(2);
    app.allGroups.Polylines[0] = new int[]{0, 1};
    app.allGroups.Polylines[1] = new int[]{2, 3};

    app.Select3D.polylineSelection = new int[]{1};

    app.Delete3D.polylineSelection();

    assertArrayEquals(new int[]{0, 0}, app.allGroups.Polylines[0]);
    assertArrayEquals(new int[]{1, 2}, app.allGroups.Polylines[1]);

    assertEquals(3, app.allPolylines.nodes.length);
    assertArrayEquals(new int[]{0}, app.allPolylines.nodes[0]);
    assertArrayEquals(new int[]{2}, app.allPolylines.nodes[1]);
    assertArrayEquals(new int[]{3}, app.allPolylines.nodes[2]);
  }

  @Test
  void selectedPolylines_compactsExtraParamsInLockstepWithNodesAndOptions () {
    app.allVertices = new float[4][3];
    app.allPolylines.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allPolylines.options = new int[][]{{0}, {1}, {2}, {3}};
    app.allPolylines.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};

    app.allGroups.makeEmpty(1);
    app.allGroups.Polylines[0] = new int[]{0, 3};

    app.Select3D.polylineSelection = new int[]{1};

    app.Delete3D.polylineSelection();

    assertEquals(3, app.allPolylines.extraParams.length);
    assertEquals("{\"i\":0}", app.allPolylines.getExtraParams(0));
    assertEquals("{\"i\":2}", app.allPolylines.getExtraParams(1));
    assertEquals("{\"i\":3}", app.allPolylines.getExtraParams(2));
  }

  @Test
  void selectedPolylines_compactsPhaseRatioInLockstepWithNodesAndOptions () {
    app.allVertices = new float[4][3];
    app.allPolylines.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allPolylines.options = new int[][]{{0}, {1}, {2}, {3}};
    app.allPolylines.phaseRatio = new float[]{0.1f, 0.2f, 0.3f, 0.4f};

    app.allGroups.makeEmpty(1);
    app.allGroups.Polylines[0] = new int[]{0, 3};

    app.Select3D.polylineSelection = new int[]{1};

    app.Delete3D.polylineSelection();

    assertEquals(3, app.allPolylines.phaseRatio.length);
    assertEquals(0.1f, app.allPolylines.getPhaseRatio(0), 0.0001f);
    assertEquals(0.3f, app.allPolylines.getPhaseRatio(1), 0.0001f);
    assertEquals(0.4f, app.allPolylines.getPhaseRatio(2), 0.0001f);
  }

  // --- groupSelection (a full integration test) -----------------------

  @Test
  void selectedGroups_cascadesIntoTheGroupsOwnFacesThenRemovesTheGroupItself () {
    app.allVertices = new float[4][3];
    app.allFaces.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allFaces.options = new int[][]{{0}, {1}, {2}, {3}};

    app.allGroups.makeEmpty(2);
    app.allGroups.Faces[0] = new int[]{0, 1}; // group 0 owns faces 0-1 - being deleted
    app.allGroups.Faces[1] = new int[]{2, 3}; // group 1 owns faces 2-3 - survives, shifted down

    // Explicitly mark every other object type as "empty" (start > stop)
    // for both groups, using the same convention beginNewGroup() itself
    // uses, so only the Faces cascade below is actually exercised.
    for (int[][] ranges : new int[][][]{
      app.allGroups.Polylines, app.allGroups.Model1Ds, app.allGroups.Model2Ds, app.allGroups.Solids
    }) {
      ranges[0] = new int[]{0, -1};
      ranges[1] = new int[]{0, -1};
    }

    app.Select3D.groupSelection = new int[]{0}; // delete group 0

    app.Delete3D.groupSelection();

    // Group 0's own faces (0-1) are spliced out of allFaces entirely.
    assertEquals(2, app.allFaces.nodes.length);
    assertArrayEquals(new int[]{2}, app.allFaces.nodes[0]);
    assertArrayEquals(new int[]{3}, app.allFaces.nodes[1]);

    // Group 0's row itself is removed; group 1's row survives with its
    // Faces range shifted down by the 2 faces removed ahead of it.
    assertEquals(1, app.allGroups.num);
    assertArrayEquals(new int[]{0, 1}, app.allGroups.Faces[0]); // this is (former) group 1's row
  }

  @Test
  void selectedGroups_cascadesIntoTheGroupsOwnPolylinesAndCompactsExtraParamsTheSameWay () {
    // Same splice as selectedGroups_cascadesIntoTheGroupsOwnFacesThenRemovesTheGroupItself
    // above, against allPolylines instead, confirming extraParams is kept
    // in lockstep by the subset()/concat() splice in groupSelection()'s
    // Polylines branch.
    app.allVertices = new float[4][3];
    app.allPolylines.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allPolylines.options = new int[][]{{0}, {1}, {2}, {3}};
    app.allPolylines.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};

    app.allGroups.makeEmpty(2);
    app.allGroups.Polylines[0] = new int[]{0, 1}; // group 0 owns polylines 0-1 - being deleted
    app.allGroups.Polylines[1] = new int[]{2, 3}; // group 1 owns polylines 2-3 - survives, shifted down

    for (int[][] ranges : new int[][][]{
      app.allGroups.Faces, app.allGroups.Model1Ds, app.allGroups.Model2Ds, app.allGroups.Solids
    }) {
      ranges[0] = new int[]{0, -1};
      ranges[1] = new int[]{0, -1};
    }

    app.Select3D.groupSelection = new int[]{0};

    app.Delete3D.groupSelection();

    assertEquals(2, app.allPolylines.nodes.length);
    assertEquals(2, app.allPolylines.extraParams.length);
    assertEquals("{\"i\":2}", app.allPolylines.getExtraParams(0));
    assertEquals("{\"i\":3}", app.allPolylines.getExtraParams(1));
  }

  @Test
  void selectedGroups_compactsTheGroupRowsOwnExtraParamsInLockstepWithTheRestOfItsRow () {
    // Same deletion as selectedGroups_cascadesIntoTheGroupsOwnFacesThenRemovesTheGroupItself
    // above, but confirming the GROUP ROW's own extraParams (allGroups.extraParams,
    // one entry per group) survives the removeIndices() compaction at the
    // end of groupSelection() in step with every other per-group array.
    app.allVertices = new float[4][3];
    app.allFaces.nodes = new int[][]{{0}, {1}, {2}, {3}};
    app.allFaces.options = new int[][]{{0}, {1}, {2}, {3}};

    app.allGroups.makeEmpty(2);
    app.allGroups.Faces[0] = new int[]{0, 1}; // group 0 - being deleted
    app.allGroups.Faces[1] = new int[]{2, 3}; // group 1 - survives
    app.allGroups.extraParams = new String[]{"{\"name\":\"first\"}", "{\"name\":\"second\"}"};

    for (int[][] ranges : new int[][][]{
      app.allGroups.Polylines, app.allGroups.Model1Ds, app.allGroups.Model2Ds, app.allGroups.Solids
    }) {
      ranges[0] = new int[]{0, -1};
      ranges[1] = new int[]{0, -1};
    }

    app.Select3D.groupSelection = new int[]{0};

    app.Delete3D.groupSelection();

    assertEquals(1, app.allGroups.num);
    assertEquals(1, app.allGroups.extraParams.length);
    assertEquals("{\"name\":\"second\"}", app.allGroups.getExtraParams(0));
  }

  @Test
  void selectedGroups_cascadesIntoTheGroupsOwnModel1DsAndCompactsExtraParamsTheSameWay () {
    // Same splice shape as the Faces/Polylines cascade tests above,
    // against allModel1Ds instead, confirming extraParams is kept in
    // lockstep by the subset()/concat() splice in groupSelection()'s
    // Model1Ds branch.
    app.allModel1Ds.f_data = new float[][]{new float[11], new float[11], new float[11], new float[11]};
    app.allModel1Ds.i_data = new int[][]{new int[3], new int[3], new int[3], new int[3]};
    app.allModel1Ds.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};
    app.allModel1Ds.num = 4;

    app.allGroups.makeEmpty(2);
    app.allGroups.Model1Ds[0] = new int[]{0, 1}; // group 0 owns trees 0-1 - being deleted
    app.allGroups.Model1Ds[1] = new int[]{2, 3}; // group 1 owns trees 2-3 - survives, shifted down

    for (int[][] ranges : new int[][][]{
      app.allGroups.Faces, app.allGroups.Polylines, app.allGroups.Model2Ds, app.allGroups.Solids
    }) {
      ranges[0] = new int[]{0, -1};
      ranges[1] = new int[]{0, -1};
    }

    app.Select3D.groupSelection = new int[]{0};

    app.Delete3D.groupSelection();

    assertEquals(2, app.allModel1Ds.f_data.length);
    assertEquals(2, app.allModel1Ds.extraParams.length);
    assertEquals("{\"i\":2}", app.allModel1Ds.getExtraParams(0));
    assertEquals("{\"i\":3}", app.allModel1Ds.getExtraParams(1));
  }

  @Test
  void selectedGroups_cascadesIntoTheGroupsOwnModel2DsAndCompactsExtraParamsTheSameWay () {
    app.allModel2Ds.XYZS = new float[][]{new float[4], new float[4], new float[4], new float[4]};
    app.allModel2Ds.Kind = new solarchvision_bim.Model2DKind[]{
      app.TREES_KIND, app.TREES_KIND, app.TREES_KIND, app.TREES_KIND
    };
    app.allModel2Ds.FileIndex = new int[]{0, 0, 0, 0};
    app.allModel2Ds.Mirror = new boolean[]{false, false, false, false};
    app.allModel2Ds.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};
    app.allModel2Ds.num = 4;

    app.allGroups.makeEmpty(2);
    app.allGroups.Model2Ds[0] = new int[]{0, 1}; // group 0 owns instances 0-1 - being deleted
    app.allGroups.Model2Ds[1] = new int[]{2, 3}; // group 1 owns instances 2-3 - survives, shifted down

    for (int[][] ranges : new int[][][]{
      app.allGroups.Faces, app.allGroups.Polylines, app.allGroups.Model1Ds, app.allGroups.Solids
    }) {
      ranges[0] = new int[]{0, -1};
      ranges[1] = new int[]{0, -1};
    }

    app.Select3D.groupSelection = new int[]{0};

    app.Delete3D.groupSelection();

    assertEquals(2, app.allModel2Ds.XYZS.length);
    assertEquals(2, app.allModel2Ds.extraParams.length);
    assertEquals("{\"i\":2}", app.allModel2Ds.getExtraParams(0));
    assertEquals("{\"i\":3}", app.allModel2Ds.getExtraParams(1));
  }

  // --- cameraSelection (a full integration test) ----------------------

  @Test
  void selectedCameras_shiftsCurrentCameraDownWhenAnEarlierOneIsDeleted () {
    app.allCameras.options = new float[][]{new float[9], new float[9], new float[9]};
    app.allCameras.Type = new int[]{0, 0, 0};
    app.allCameras.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}"};
    app.allCameras.num = 3;
    app.WIN3D.currentCameraIndex = 2;

    app.Select3D.cameraSelection = new int[]{0}; // delete camera 0, before the current one

    app.Delete3D.cameraSelection();

    assertEquals(1, app.WIN3D.currentCameraIndex); // shifted down by 1, not reset
    assertEquals(2, app.allCameras.num);
    assertEquals(2, app.allCameras.extraParams.length);
    assertEquals("{\"i\":1}", app.allCameras.getExtraParams(0));
    assertEquals("{\"i\":2}", app.allCameras.getExtraParams(1));
  }

  @Test
  void selectedCameras_resetsToCameraZeroWhenTheCurrentOneIsDeleted () {
    app.allCameras.options = new float[][]{new float[9], new float[9], new float[9]};
    app.allCameras.Type = new int[]{0, 0, 0};
    app.allCameras.num = 3;
    app.WIN3D.currentCameraIndex = 1;

    // Deletes camera 0 (before current) and camera 1 (the current one
    // itself) in the same call - the "current camera was deleted"
    // outcome takes priority over the plain shift-down outcome
    // regardless of how much shiftBefore had already accumulated.
    app.Select3D.cameraSelection = new int[]{0, 1};

    app.Delete3D.cameraSelection();

    assertEquals(0, app.WIN3D.currentCameraIndex);
    assertEquals(1, app.allCameras.num);
  }

  @Test
  void selectedCameras_addsABackDefaultCameraWhenTheLastOneIsDeleted () {
    app.allCameras.options = new float[][]{new float[9]};
    app.allCameras.Type = new int[]{0};
    app.allCameras.extraParams = new String[]{"{\"i\":0}"};
    app.allCameras.num = 1;
    app.WIN3D.currentCameraIndex = 0;

    app.Select3D.cameraSelection = new int[]{0};

    app.Delete3D.cameraSelection();

    // num dropped to 0, which triggers add_first() to put one back - the
    // re-seeded camera gets a fresh "" extraParams, same as any other
    // brand-new-from-scratch item (create()'s own default).
    assertEquals(1, app.allCameras.num);
    assertEquals(1, app.allCameras.extraParams.length);
    assertEquals("", app.allCameras.getExtraParams(0));
    assertEquals(1, app.allCameras.options.length);
  }

  // --- selection() dispatcher -----------------------------------------

  @Test
  void selectionDispatcher_onlyRunsTheBranchMatchingTheCurrentCategoryThenDeselectsAll () {
    // CAMERA category should run cameraSelection() and nothing else -
    // in particular, NOT isolatedVertices_Selection() (that only runs
    // for VERTEX/FACE/POLYLINE/GROUP categories), so a populated
    // vertexSelection should survive untouched right up until the final,
    // unconditional Select3D.deselectAll() at the end.
    app.allCameras.options = new float[][]{new float[9], new float[9]};
    app.allCameras.Type = new int[]{0, 0};
    app.allCameras.num = 2;
    app.WIN3D.currentCameraIndex = 0;

    app.allVertices = new float[][]{{0, 0, 0}};
    app.Select3D.vertexSelection = new int[]{0}; // would be examined by isolatedVertices_Selection if it ran

    app.currentObjectCategory = app.ObjectCategory.CAMERA;
    app.Select3D.cameraSelection = new int[]{0};

    app.Delete3D.selection();

    assertEquals(1, app.allCameras.num); // the CAMERA branch did run
    assertEquals(1, app.allVertices.length); // isolatedVertices_Selection did NOT run - vertex left alone
    assertEquals(0, app.Select3D.vertexSelection.length); // but deselectAll() at the end clears the selection anyway
  }

  // --- sectionSelection (a full integration test) ---------------------
  //
  // The one selected_* function with NO owning-group cascade at all -
  // sections aren't grouped, so this is just sort-ids-then-removeIndices
  // across its 4 backing arrays.

  @Test
  void selectedSections_compactsAllFourBackingArraysInLockstep () {
    app.allSections.f_data = new float[][]{
      floatRow(6, 100), floatRow(6, 200), floatRow(6, 300)
    };
    app.allSections.i_data = new int[][]{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}};
    app.allSections.SolidImpact = new PImage[3];
    app.allSections.SolarImpact = new PImage[3][1][1];
    app.allSections.num = 3;

    app.Select3D.sectionSelection = new int[]{1};

    app.Delete3D.sectionSelection();

    assertEquals(2, app.allSections.num);
    assertEquals(2, app.allSections.f_data.length);
    assertEquals(100f, app.allSections.f_data[0][0], 0.0001f);
    assertEquals(300f, app.allSections.f_data[1][0], 0.0001f);
    assertEquals(2, app.allSections.i_data.length);
    assertEquals(2, app.allSections.SolidImpact.length);
    assertEquals(2, app.allSections.SolarImpact.length);
  }

  @Test
  void selectedSections_compactsCornersInLockstepWithTheOtherFourArrays () {
    // Regression test for a pre-existing bug: corners (sections.pde) is
    // this class's 5th parallel array - one variable-length row of local
    // (x,y) corners per section - but sectionSelection() never compacted
    // it, so after a delete it silently drifted out of sync with
    // f_data/i_data/SolidImpact/SolarImpact (stayed at the old, pre-delete
    // length, and every surviving section after a deleted one ended up
    // reading the wrong row of corners). Distinct per-section corner
    // counts (3, 4, 5) make the post-delete mismatch impossible to miss.
    app.allSections.f_data = new float[][]{
      floatRow(6, 100), floatRow(6, 200), floatRow(6, 300)
    };
    app.allSections.i_data = new int[][]{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}};
    app.allSections.corners = new float[][]{
      {0, 0, 1, 0, 1, 1},          // section 0: a 3-corner triangle
      {0, 0, 1, 0, 1, 1, 0, 1},    // section 1: a 4-corner quad - being deleted
      {0, 0, 1, 0, 1, 1, 0, 1, 2, 2} // section 2: a 5-corner pentagon
    };
    app.allSections.SolidImpact = new PImage[3];
    app.allSections.SolarImpact = new PImage[3][1][1];
    app.allSections.num = 3;

    // Deliberately no extraParams set here - confirms sectionSelection()'s
    // own ensureExtraParamsLength() guard, not just the happy path in
    // selectedSections_compactsExtraParamsInLockstepWithTheOtherArrays
    // below.
    app.Select3D.sectionSelection = new int[]{1};

    app.Delete3D.sectionSelection();

    assertEquals(2, app.allSections.corners.length);
    assertEquals(3, app.allSections.getNumCorners(0)); // the triangle, untouched
    assertEquals(5, app.allSections.getNumCorners(1)); // the pentagon, shifted down from index 2
    assertEquals(2f, app.allSections.getCornerX(1, 4), 0.0001f);
    assertEquals(2f, app.allSections.getCornerY(1, 4), 0.0001f);
    assertEquals(2, app.allSections.extraParams.length);
  }

  @Test
  void selectedSections_compactsExtraParamsInLockstepWithTheOtherArrays () {
    app.allSections.f_data = new float[][]{
      floatRow(6, 100), floatRow(6, 200), floatRow(6, 300)
    };
    app.allSections.i_data = new int[][]{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}};
    app.allSections.corners = new float[][]{
      {0, 0, 1, 0, 1, 1}, {0, 0, 1, 0, 1, 1, 0, 1}, {0, 0, 1, 0, 1, 1, 0, 1, 2, 2}
    };
    app.allSections.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}"};
    app.allSections.SolidImpact = new PImage[3];
    app.allSections.SolarImpact = new PImage[3][1][1];
    app.allSections.num = 3;

    app.Select3D.sectionSelection = new int[]{1};

    app.Delete3D.sectionSelection();

    assertEquals(2, app.allSections.extraParams.length);
    assertEquals("{\"i\":0}", app.allSections.getExtraParams(0));
    assertEquals("{\"i\":2}", app.allSections.getExtraParams(1));
  }

  // --- model1DSelection (a full integration test) ----------------------
  //
  // Same owning-group cascade shape as faceSelection, but against
  // allGroups.Model1Ds/allModel1Ds - confirmed independently rather than
  // assumed identical.

  @Test
  void selectedModel1Ds_shiftsOwningGroupsThenCompactsItsOwnArrays () {
    app.allModel1Ds.f_data = new float[][]{
      floatRow(11, 100), floatRow(11, 200), floatRow(11, 300), floatRow(11, 400)
    };
    app.allModel1Ds.i_data = new int[][]{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}};
    app.allModel1Ds.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};
    app.allModel1Ds.num = 4;

    app.allGroups.makeEmpty(2);
    app.allGroups.Model1Ds[0] = new int[]{0, 1};
    app.allGroups.Model1Ds[1] = new int[]{2, 3};

    app.Select3D.model1DSelection = new int[]{1};

    app.Delete3D.model1DSelection();

    assertArrayEquals(new int[]{0, 0}, app.allGroups.Model1Ds[0]);
    assertArrayEquals(new int[]{1, 2}, app.allGroups.Model1Ds[1]);

    assertEquals(3, app.allModel1Ds.num);
    assertEquals(3, app.allModel1Ds.f_data.length);
    assertEquals(100f, app.allModel1Ds.f_data[0][0], 0.0001f);
    assertEquals(300f, app.allModel1Ds.f_data[1][0], 0.0001f);
    assertEquals(400f, app.allModel1Ds.f_data[2][0], 0.0001f);
    assertEquals(3, app.allModel1Ds.i_data.length);
    assertEquals(3, app.allModel1Ds.extraParams.length);
    assertEquals("{\"i\":0}", app.allModel1Ds.getExtraParams(0));
    assertEquals("{\"i\":2}", app.allModel1Ds.getExtraParams(1));
    assertEquals("{\"i\":3}", app.allModel1Ds.getExtraParams(2));
  }

  // --- model2DSelection (a full integration test) ----------------------

  @Test
  void selectedModel2Ds_shiftsOwningGroupsThenCompactsItsOwnArrays () {
    app.allModel2Ds.XYZS = new float[][]{
      floatRow(4, 100), floatRow(4, 200), floatRow(4, 300), floatRow(4, 400)
    };
    // Kind/FileIndex/Mirror are the three identity arrays that now move
    // in lockstep with XYZS (replacing the old single MAP array) -
    // distinct FileIndex values per row make the post-delete compaction
    // check meaningful.
    app.allModel2Ds.Kind = new solarchvision_bim.Model2DKind[]{
      app.PEOPLE_KIND, app.TREES_KIND, app.PEOPLE_KIND, app.TREES_KIND
    };
    app.allModel2Ds.FileIndex = new int[]{10, 20, 30, 40};
    app.allModel2Ds.Mirror = new boolean[]{false, true, false, true};
    app.allModel2Ds.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};
    app.allModel2Ds.num = 4;

    app.allGroups.makeEmpty(2);
    app.allGroups.Model2Ds[0] = new int[]{0, 1};
    app.allGroups.Model2Ds[1] = new int[]{2, 3};

    app.Select3D.model2DSelection = new int[]{1};

    app.Delete3D.model2DSelection();

    assertArrayEquals(new int[]{0, 0}, app.allGroups.Model2Ds[0]);
    assertArrayEquals(new int[]{1, 2}, app.allGroups.Model2Ds[1]);

    assertEquals(3, app.allModel2Ds.num);
    assertEquals(3, app.allModel2Ds.XYZS.length);
    assertEquals(100f, app.allModel2Ds.XYZS[0][0], 0.0001f);
    assertEquals(300f, app.allModel2Ds.XYZS[1][0], 0.0001f);
    assertEquals(400f, app.allModel2Ds.XYZS[2][0], 0.0001f);
    assertArrayEquals(new int[]{10, 30, 40}, app.allModel2Ds.FileIndex); // row 1 (value 20) removed, the rest compacted
    assertArrayEquals(new boolean[]{false, false, true}, app.allModel2Ds.Mirror);
    assertEquals(3, app.allModel2Ds.extraParams.length);
    assertEquals("{\"i\":0}", app.allModel2Ds.getExtraParams(0));
    assertEquals("{\"i\":2}", app.allModel2Ds.getExtraParams(1));
    assertEquals("{\"i\":3}", app.allModel2Ds.getExtraParams(2));
    assertSame(app.PEOPLE_KIND, app.allModel2Ds.Kind[0]);
    assertSame(app.PEOPLE_KIND, app.allModel2Ds.Kind[1]);
    assertSame(app.TREES_KIND, app.allModel2Ds.Kind[2]);
  }

  // --- solidSelection (a full integration test) ------------------------

  @Test
  void selectedSolids_shiftsOwningGroupsThenCompactsDEFWithNoSeparateNumField () {
    // Solids has no `num` field at all - DEF.length IS the
    // count everywhere else in the codebase, which is exactly why
    // solidSelection() (unlike every other selected_* function here)
    // has no "num -= ids.length" line at the end. Worth confirming
    // explicitly rather than assuming it's an oversight.
    app.allSolids.DEF = new float[][]{
      floatRow(13, 100), floatRow(13, 200), floatRow(13, 300), floatRow(13, 400)
    };
    app.allSolids.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};

    app.allGroups.makeEmpty(2);
    app.allGroups.Solids[0] = new int[]{0, 1};
    app.allGroups.Solids[1] = new int[]{2, 3};

    app.Select3D.solidSelection = new int[]{1};

    app.Delete3D.solidSelection();

    assertArrayEquals(new int[]{0, 0}, app.allGroups.Solids[0]);
    assertArrayEquals(new int[]{1, 2}, app.allGroups.Solids[1]);

    assertEquals(3, app.allSolids.DEF.length);
    assertEquals(100f, app.allSolids.DEF[0][0], 0.0001f);
    assertEquals(300f, app.allSolids.DEF[1][0], 0.0001f);
    assertEquals(400f, app.allSolids.DEF[2][0], 0.0001f);
    assertEquals(3, app.allSolids.extraParams.length);
    assertEquals("{\"i\":0}", app.allSolids.getExtraParams(0));
    assertEquals("{\"i\":2}", app.allSolids.getExtraParams(1));
    assertEquals("{\"i\":3}", app.allSolids.getExtraParams(2));
  }

  @Test
  void selectedGroups_cascadesIntoTheGroupsOwnSolidsAndCompactsExtraParamsTheSameWay () {
    // Same splice shape as the Model1Ds/Model2Ds cascade tests above,
    // against allSolids instead, confirming extraParams is kept in
    // lockstep by the subset()/concat() splice in groupSelection()'s
    // Solid branch.
    app.allSolids.DEF = new float[][]{
      floatRow(13, 100), floatRow(13, 200), floatRow(13, 300), floatRow(13, 400)
    };
    app.allSolids.extraParams = new String[]{"{\"i\":0}", "{\"i\":1}", "{\"i\":2}", "{\"i\":3}"};

    app.allGroups.makeEmpty(2);
    app.allGroups.Solids[0] = new int[]{0, 1}; // group 0 owns solids 0-1 - being deleted
    app.allGroups.Solids[1] = new int[]{2, 3}; // group 1 owns solids 2-3 - survives, shifted down

    for (int[][] ranges : new int[][][]{
      app.allGroups.Faces, app.allGroups.Polylines, app.allGroups.Model1Ds, app.allGroups.Model2Ds
    }) {
      ranges[0] = new int[]{0, -1};
      ranges[1] = new int[]{0, -1};
    }

    app.Select3D.groupSelection = new int[]{0};

    app.Delete3D.groupSelection();

    assertEquals(2, app.allSolids.DEF.length);
    assertEquals(300f, app.allSolids.DEF[0][0], 0.0001f);
    assertEquals(400f, app.allSolids.DEF[1][0], 0.0001f);
    assertEquals(2, app.allSolids.extraParams.length);
    assertEquals("{\"i\":2}", app.allSolids.getExtraParams(0));
    assertEquals("{\"i\":3}", app.allSolids.getExtraParams(1));
  }
}
