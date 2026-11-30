import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

class Select3DTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= pure id-list utilities ==========================

  @Test
  void appendId_addsToTheEnd () {
    assertArrayEquals(new int[]{1, 2, 5}, app.Select3D.appendId(new int[]{1, 2}, 5));
  }

  @Test
  void removeIdAt_dropsThatPositionPreservingOrder () {
    assertArrayEquals(new int[]{1, 3}, app.Select3D.removeIdAt(new int[]{1, 2, 3}, 1));
  }

  @Test
  void toggleSelection_replaceModeAlwaysAppendsRegardlessOfPriorContent () {
    // Mode 0 ("replace") skips the search loop entirely and always
    // appends - this only produces correct "replace" semantics because
    // every caller (e.g. selectPick) clears the whole selection first;
    // called directly on a non-empty list, it can even duplicate an
    // already-present id. Documenting the actual mechanism, not an
    // idealized one.
    app.addNewSelectionToPreviousSelection = 0;
    assertArrayEquals(new int[]{1, 2, 5}, app.Select3D.toggleSelection(new int[]{1, 2}, 5));
    assertArrayEquals(new int[]{1, 2, 2}, app.Select3D.toggleSelection(new int[]{1, 2}, 2));
  }

  @Test
  void toggleSelection_addModeAppendsIfAbsentAndIsANoOpIfAlreadyPresent () {
    app.addNewSelectionToPreviousSelection = 1;
    assertArrayEquals(new int[]{1, 2, 5}, app.Select3D.toggleSelection(new int[]{1, 2}, 5));
    assertArrayEquals(new int[]{1, 2}, app.Select3D.toggleSelection(new int[]{1, 2}, 2)); // already there
  }

  @Test
  void toggleSelection_subtractModeRemovesIfPresentAndIsANoOpIfAbsent () {
    app.addNewSelectionToPreviousSelection = -1;
    assertArrayEquals(new int[]{1}, app.Select3D.toggleSelection(new int[]{1, 2}, 2));
    assertArrayEquals(new int[]{1, 2}, app.Select3D.toggleSelection(new int[]{1, 2}, 5)); // nothing to remove
  }

  @Test
  void rangeIds_buildsZeroToNMinusOne () {
    assertArrayEquals(new int[]{0, 1, 2, 3, 4}, app.Select3D.rangeIds(5));
  }

  @Test
  void rangeIds_isEmptyForZeroOrNegative () {
    assertArrayEquals(new int[]{}, app.Select3D.rangeIds(0));
    assertArrayEquals(new int[]{}, app.Select3D.rangeIds(-3));
  }

  @Test
  void invertedIds_returnsEverythingNotInTheSelection () {
    assertArrayEquals(new int[]{0, 2, 4}, app.Select3D.invertedIds(new int[]{1, 3}, 5));
  }

  @Test
  void lastId_isTheFinalIndexOrEmptyIfNoneExist () {
    assertArrayEquals(new int[]{4}, app.Select3D.lastId(5));
    assertArrayEquals(new int[]{}, app.Select3D.lastId(0));
  }

  @Test
  void idsToXMLAndBack_roundTrips () {
    int[] ids = {1, 2, 3};
    String xml = app.Select3D.idsToXML(ids);
    assertEquals("1|2|3", xml);
    assertArrayEquals(ids, app.Select3D.idsFromXML(xml));
    assertArrayEquals(new int[]{}, app.Select3D.idsFromXML(""));
  }

  @Test
  void floatsToXMLAndBack_roundTrips () {
    float[] values = {1.5f, 2.25f};
    String xml = app.Select3D.floatsToXML(values);
    assertArrayEquals(values, app.Select3D.floatsFromXML(xml), 0.0001f);
    assertArrayEquals(new float[]{}, app.Select3D.floatsFromXML(""), 0.0001f);
  }

  // ============ range/group/vertex lookup helpers =====================

  @Test
  void rangeUnion_expandsEachGroupsRangeAndDedupes () {
    int[] result = app.Select3D.rangeUnion(new int[][]{{0, 1}, {2, 3}}, new int[]{0, 1}, 4);
    assertArrayEquals(new int[]{0, 1, 2, 3}, result);
  }

  @Test
  void groupsContaining_findsWhichRangeAFaceFallsIn () {
    app.allGroups.makeEmpty(2); // appendGroupsContaining loops by allGroups.num, not rangeTable.length
    int[] result = app.Select3D.groupsContaining(new int[][]{{0, 1}, {2, 3}}, new int[]{3});
    assertArrayEquals(new int[]{1}, result);
  }

  @Test
  void nodesOf_collectsAndDedupesInFirstSeenOrder () {
    app.allVertices = new float[3][3]; // nodesOf sizes its `seen` array by allPoints.getLength()
    int[] result = app.Select3D.nodesOf(new int[][]{{2, 0, 1}}, new int[]{0});
    assertArrayEquals(new int[]{2, 0, 1}, result); // preserves the face's own node order, not sorted
  }

  @Test
  void objectsContainingVertices_findsEveryObjectTouchingAnyOfTheGivenVertices () {
    int[] result = app.Select3D.objectsContainingVertices(new int[][]{{0}, {1}, {2}}, new int[]{2, 0});
    assertArrayEquals(new int[]{2, 0}, result); // in the order the source vertices were given
  }

  // ============ softSelectionFunction ==============================

  @Test
  void softSelectionFunction_fallsOffFromOneAtZeroToZeroAtTheRadius () {
    // Defaults: softSelectionFalloffRadius=2, softSelectionFalloffPower=1.
    assertEquals(1f, app.Select3D.softSelectionFunction(0), 0.0001f);
    assertEquals((float) Math.cos(Math.toRadians(45)), app.Select3D.softSelectionFunction(1), 0.0001f);
    assertEquals(0f, app.Select3D.softSelectionFunction(2), 0.0001f);   // exactly at the radius
    assertEquals(0f, app.Select3D.softSelectionFunction(5), 0.0001f);   // well past it
  }

  // ============ deselect_* / deselectAll ============================

  @Test
  void deselectAll_clearsEveryCategorysSelection () {
    app.Select3D.terrainVertexSelection = new int[]{1};
    app.Select3D.cameraSelection = new int[]{1};
    app.Select3D.sectionSelection = new int[]{1};
    app.Select3D.solidSelection = new int[]{1};
    app.Select3D.model1DSelection = new int[]{1};
    app.Select3D.model2DSelection = new int[]{1};
    app.Select3D.faceSelection = new int[]{1};
    app.Select3D.polylineSelection = new int[]{1};
    app.Select3D.vertexSelection = new int[]{1};
    app.Select3D.groupSelection = new int[]{1};
    app.Select3D.softSelection = new int[]{1};
    app.Select3D.softSelectionFalloff = new float[]{1};

    app.Select3D.deselectAll();

    assertEquals(0, app.Select3D.terrainVertexSelection.length);
    assertEquals(0, app.Select3D.cameraSelection.length);
    assertEquals(0, app.Select3D.sectionSelection.length);
    assertEquals(0, app.Select3D.solidSelection.length);
    assertEquals(0, app.Select3D.model1DSelection.length);
    assertEquals(0, app.Select3D.model2DSelection.length);
    assertEquals(0, app.Select3D.faceSelection.length);
    assertEquals(0, app.Select3D.polylineSelection.length);
    assertEquals(0, app.Select3D.vertexSelection.length);
    assertEquals(0, app.Select3D.groupSelection.length);
    assertEquals(0, app.Select3D.softSelection.length); // deselect_Vertices cascades into this too
    assertEquals(0, app.Select3D.softSelectionFalloff.length);
  }

  // ============ selectAll / invertSelection / selectLast ===============
  //
  // All three dispatch identically on currentObjectCategory; FACE and
  // VERTEX are checked directly as representative samples of the
  // pattern (every other category just swaps in a different backing
  // count), plus GROUP for selectLast to vary which field gets touched.

  @Test
  void selectAll_populatesTheCurrentCategorysFullRange () {
    app.allFaces.nodes = new int[][]{{0}, {0}, {0}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.selectAll();
    assertArrayEquals(new int[]{0, 1, 2}, app.Select3D.faceSelection);
  }

  @Test
  void invertSelection_flipsTheCurrentCategorysSelection () {
    app.allFaces.nodes = new int[][]{{0}, {0}, {0}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.faceSelection = new int[]{1};
    app.Select3D.invertSelection();
    assertArrayEquals(new int[]{0, 2}, app.Select3D.faceSelection);
  }

  @Test
  void selectLast_picksTheHighestIndexOfTheCurrentCategory () {
    app.allGroups.makeEmpty(3);
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.selectLast();
    assertArrayEquals(new int[]{2}, app.Select3D.groupSelection);
  }

  // ============ selectLastN ==============================================
  // selectLast() above is just selectLastN(1) - these exercise the
  // general N case directly, the backing method for "Select <category>
  // last <N>" (extraCommands.pde's own __SELECT__): collapsing what used
  // to be N separate create -> Select <category> Last -> link cycles
  // (e.g. one per column just created) into a single select-and-link
  // pass over all N at once.

  @Test
  void selectLastN_picksTheNMostRecentIndicesInAscendingOrder () {
    app.allGroups.makeEmpty(6);
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.selectLastN(4);
    assertArrayEquals(new int[]{2, 3, 4, 5}, app.Select3D.groupSelection);
  }

  @Test
  void selectLastN_ofOne_matchesSelectLast () {
    app.allFaces.nodes = new int[][]{{0}, {0}, {0}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.selectLastN(1);
    assertArrayEquals(new int[]{2}, app.Select3D.faceSelection);
  }

  @Test
  void selectLastN_greaterThanTheTotal_clampsToSelectingEverything () {
    app.allGroups.makeEmpty(3);
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.selectLastN(10);
    assertArrayEquals(new int[]{0, 1, 2}, app.Select3D.groupSelection);
  }

  @Test
  void selectLastN_zeroOrNegative_selectsNothing () {
    app.allGroups.makeEmpty(3);
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.selectLastN(0);
    assertEquals(0, app.Select3D.groupSelection.length);

    app.Select3D.groupSelection = new int[]{1};
    app.Select3D.selectLastN(-2);
    assertEquals(0, app.Select3D.groupSelection.length);
  }

  @Test
  void selectLastN_withNothingCreatedYet_selectsNothing () {
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.selectLastN(4);
    assertEquals(0, app.Select3D.groupSelection.length);
  }

  // ============ convert_* family =====================================

  @Test
  void convertModel1DsToGroups_findsOwningGroups () {
    app.allGroups.makeEmpty(2);
    app.allGroups.Model1Ds[0] = new int[]{0, 1};
    app.allGroups.Model1Ds[1] = new int[]{2, 3};
    app.Select3D.model1DSelection = new int[]{3};
    app.Select3D.convert_Model1Ds_to_Groups();
    assertArrayEquals(new int[]{1}, app.Select3D.groupSelection);
  }

  @Test
  void convertModel2DsToGroups_findsOwningGroups () {
    app.allGroups.makeEmpty(2);
    app.allGroups.Model2Ds[0] = new int[]{0, 1};
    app.allGroups.Model2Ds[1] = new int[]{2, 3};
    app.Select3D.model2DSelection = new int[]{3};
    app.Select3D.convert_Model2Ds_to_Groups();
    assertArrayEquals(new int[]{1}, app.Select3D.groupSelection);
  }

  @Test
  void convertSolidsToGroups_findsOwningGroups () {
    app.allGroups.makeEmpty(2);
    app.allGroups.Solids[0] = new int[]{0, 1};
    app.allGroups.Solids[1] = new int[]{2, 3};
    app.Select3D.solidSelection = new int[]{3};
    app.Select3D.convert_Solids_to_Groups();
    assertArrayEquals(new int[]{1}, app.Select3D.groupSelection);
  }

  @Test
  void convertFacesToGroups_findsOwningGroups () {
    app.allGroups.makeEmpty(2);
    app.allGroups.Faces[0] = new int[]{0, 1};
    app.allGroups.Faces[1] = new int[]{2, 3};
    app.Select3D.faceSelection = new int[]{3};
    app.Select3D.convert_Faces_to_Groups();
    assertArrayEquals(new int[]{1}, app.Select3D.groupSelection);
  }

  @Test
  void convertPolylinesToGroups_findsOwningGroups () {
    app.allGroups.makeEmpty(2);
    app.allGroups.Polylines[0] = new int[]{0, 1};
    app.allGroups.Polylines[1] = new int[]{2, 3};
    app.Select3D.polylineSelection = new int[]{3};
    app.Select3D.convert_Polylines_to_Groups();
    assertArrayEquals(new int[]{1}, app.Select3D.groupSelection);
  }

  @Test
  void convertVerticesToGroups_findsGroupsWhoseFacesOrPolylinesTouchTheVertex () {
    app.allVertices = new float[6][3];
    app.allFaces.nodes = new int[][]{{5}};
    app.allPolylines.nodes = new int[0][];
    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 0};
    app.allGroups.Polylines[0] = new int[]{0, -1}; // empty range - avoids indexing an empty allPolylines.nodes

    app.Select3D.vertexSelection = new int[]{5};
    app.Select3D.convert_Vertices_to_Groups();

    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection);
  }

  @Test
  void convertVerticesToFaces_findsFacesTouchingTheVertex () {
    app.allFaces.nodes = new int[][]{{0, 1}, {2}};
    app.Select3D.vertexSelection = new int[]{2};
    app.Select3D.convert_Vertices_to_Faces();
    assertArrayEquals(new int[]{1}, app.Select3D.faceSelection);
  }

  @Test
  void convertVerticesToPolylines_findsPolylinesTouchingTheVertex () {
    app.allPolylines.nodes = new int[][]{{0, 1}, {2}};
    app.Select3D.vertexSelection = new int[]{2};
    app.Select3D.convert_Vertices_to_Polylines();
    assertArrayEquals(new int[]{1}, app.Select3D.polylineSelection);
  }

  @Test
  void convertGroupsToModel1Ds_expandsTheGroupsOwnRange () {
    app.allModel1Ds.f_data = new float[2][11]; // rangeUnion sizes its `seen` array by allModel1Ds.num
    app.allModel1Ds.num = 2;
    app.allGroups.makeEmpty(1);
    app.allGroups.Model1Ds[0] = new int[]{0, 1};
    app.Select3D.groupSelection = new int[]{0};
    app.Select3D.convert_Groups_to_Model1Ds();
    assertArrayEquals(new int[]{0, 1}, app.Select3D.model1DSelection);
  }

  @Test
  void convertGroupsToModel2Ds_expandsTheGroupsOwnRange () {
    app.allModel2Ds.XYZS = new float[2][4]; // rangeUnion sizes its `seen` array by allModel2Ds.num
    app.allModel2Ds.num = 2;
    app.allGroups.makeEmpty(1);
    app.allGroups.Model2Ds[0] = new int[]{0, 1};
    app.Select3D.groupSelection = new int[]{0};
    app.Select3D.convert_Groups_to_Model2Ds();
    assertArrayEquals(new int[]{0, 1}, app.Select3D.model2DSelection);
  }

  @Test
  void convertGroupsToSolids_expandsTheGroupsOwnRange () {
    app.allSolids.DEF = new float[2][13]; // rangeUnion sizes its `seen` array by allSolids.DEF.length (no num field)
    app.allGroups.makeEmpty(1);
    app.allGroups.Solids[0] = new int[]{0, 1};
    app.Select3D.groupSelection = new int[]{0};
    app.Select3D.convert_Groups_to_Solids();
    assertArrayEquals(new int[]{0, 1}, app.Select3D.solidSelection);
  }

  @Test
  void convertGroupsToFaces_expandsTheGroupsOwnRange () {
    app.allFaces.nodes = new int[2][0]; // rangeUnion sizes its `seen` array by allFaces.nodes.length
    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 1};
    app.Select3D.groupSelection = new int[]{0};
    app.Select3D.convert_Groups_to_Faces();
    assertArrayEquals(new int[]{0, 1}, app.Select3D.faceSelection);
  }

  @Test
  void convertGroupsToPolylines_expandsTheGroupsOwnRange () {
    app.allPolylines.nodes = new int[2][0]; // rangeUnion sizes its `seen` array by allPolylines.nodes.length
    app.allGroups.makeEmpty(1);
    app.allGroups.Polylines[0] = new int[]{0, 1};
    app.Select3D.groupSelection = new int[]{0};
    app.Select3D.convert_Groups_to_Polylines();
    assertArrayEquals(new int[]{0, 1}, app.Select3D.polylineSelection);
  }

  @Test
  void convertGroupsToVertices_collectsFromBothTheGroupsFacesAndPolylines () {
    app.allVertices = new float[8][3];
    app.allFaces.nodes = new int[][]{{7}};
    app.allPolylines.nodes = new int[0][];
    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 0};
    app.allGroups.Polylines[0] = new int[]{0, -1}; // empty

    app.Select3D.groupSelection = new int[]{0};
    app.Select3D.convert_Groups_to_Vertices();

    assertArrayEquals(new int[]{7}, app.Select3D.vertexSelection);
  }

  // convert_Faces_to_Vertices and convert_Polylines_to_Vertices are also
  // exercised as side effects in DeleteGeometryTest.java and
  // ModifyGeometryTest.java, but get their own direct checks here too.

  @Test
  void convertFacesToVertices_collectsTheFacesOwnNodes () {
    app.allVertices = new float[3][3]; // nodesOf sizes its `seen` array by allPoints.getLength()
    app.allFaces.nodes = new int[][]{{2, 0, 1}};
    app.Select3D.faceSelection = new int[]{0};
    app.Select3D.convert_Faces_to_Vertices();
    assertArrayEquals(new int[]{2, 0, 1}, app.Select3D.vertexSelection);
  }

  @Test
  void convertPolylinesToVertices_collectsThePolylinesOwnNodes () {
    app.allVertices = new float[3][3];
    app.allPolylines.nodes = new int[][]{{2, 0, 1}};
    app.Select3D.polylineSelection = new int[]{0};
    app.Select3D.convert_Polylines_to_Vertices();
    assertArrayEquals(new int[]{2, 0, 1}, app.Select3D.vertexSelection);
  }

  @Test
  void convertVertexToSoftSelection_expandsToTheOwningGroupWithDistanceFalloff () {
    // 3 collinear points, increasing distance from the selected one.
    app.allVertices = new float[][]{{0, 0, 0}, {1, 0, 0}, {3, 0, 0}};
    app.allFaces.nodes = new int[][]{{0, 1, 2}};
    app.allPolylines.nodes = new int[0][];
    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 0};
    app.allGroups.Polylines[0] = new int[]{0, -1};

    app.Select3D.vertexSelection = new int[]{0}; // only point 0 is hard-selected

    app.Select3D.convert_Vertex_to_softSelection();

    // The hard selection is restored to exactly what it was...
    assertArrayEquals(new int[]{0}, app.Select3D.vertexSelection);

    // ...but the soft selection expanded to the whole owning group (all
    // 3 points), each weighted by softSelectionFunction of its distance
    // to the nearest ORIGINALLY-selected point.
    assertArrayEquals(new int[]{0, 1, 2}, app.Select3D.softSelection);
    assertEquals(1f, app.Select3D.softSelectionFalloff[0], 0.0001f);                          // distance 0
    assertEquals((float) Math.cos(Math.toRadians(45)), app.Select3D.softSelectionFalloff[1], 0.0001f); // distance 1
    assertEquals(0f, app.Select3D.softSelectionFalloff[2], 0.0001f);                           // distance 3, past softSelectionFalloffRadius=2
  }

  // ============ isolatedVertices_Scene (Select3D's own version) ========
  //
  // Unlike Delete3D.isolatedVertices_Scene (which removes the unused
  // vertices outright), this one only SELECTS them - for the user to
  // review - and does not touch allVertices at all.

  @Test
  void isolatedVerticesScene_selectsUnusedVerticesWithoutDeletingThem () {
    app.allVertices = new float[][]{{0, 0, 0}, {1, 1, 1}, {2, 2, 2}};
    app.allFaces.nodes = new int[][]{{0}}; // only point 0 is used
    app.allPolylines.nodes = new int[0][];

    app.Select3D.isolatedVertices_Scene();

    assertArrayEquals(new int[]{2, 1}, app.Select3D.vertexSelection); // descending scan order
    assertEquals(3, app.allVertices.length); // nothing was actually removed
  }

  // ============ selectNearVertices ===================================

  @Test
  void selectNearVertices_growsTheSelectionToIncludeNearbyUnselectedVertices () {
    app.allVertices = new float[][]{{0, 0, 0}, {0.05f, 0, 0}, {5, 0, 0}};
    app.User3D.modifierWeldThreshold = 0.1f;
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.Select3D.vertexSelection = new int[]{0}; // only point 0 selected initially

    app.Select3D.selectNearVertices();

    // Point 1 is within the weld threshold of point 0 and gets pulled
    // in; point 2 is far away and is left out.
    int[] result = app.Select3D.vertexSelection;
    java.util.Arrays.sort(result);
    assertArrayEquals(new int[]{0, 1}, result);
  }

  // ============ selectPick ===========================================

  @Test
  void selectPick_missReturnsEarlyAfterClearingTheSelectionInReplaceMode () {
    app.addNewSelectionToPreviousSelection = 0; // replace mode: clears first
    app.Select3D.faceSelection = new int[]{5};
    app.Select3D.selectPick(new float[]{-1, 0, 0, 0});
    assertEquals(0, app.Select3D.faceSelection.length);
  }

  @Test
  void selectPick_landPointCategoryTogglesTheHitIndexDirectly () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.TERRAIN;
    app.Select3D.selectPick(new float[]{7, 0, 0, 0});
    assertArrayEquals(new int[]{7}, app.Select3D.terrainVertexSelection);
  }

  @Test
  void selectPick_groupCategoryLooksUpWhichGroupOwnsTheHitFace () {
    app.allGroups.makeEmpty(2);
    app.allGroups.Faces[0] = new int[]{0, 1};
    app.allGroups.Faces[1] = new int[]{2, 3};

    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.selectPick(new float[]{2, 0, 0, 0}); // hit face 2, owned by group 1

    assertArrayEquals(new int[]{1}, app.Select3D.groupSelection);
  }

  // Regression test: a right click on a fresh, empty scene used to crash
  // (ArrayIndexOutOfBoundsException in calculate_BoundingBox, the next
  // time WIN3D.draw() ran) because this left groupSelection as {0} even
  // though allGroups.num is 0 here - OBJ_ID defaulted to 0 instead of a
  // "no match" sentinel when the lookup loop never finds a group owning
  // the hit face (including, as here, when there are no groups at all;
  // currentObjectCategory defaults to GROUP on a fresh app, and
  // Terrain.intersect - used for right clicks - always "hits" something,
  // so RxP[0] >= 0 even on an empty scene, unlike allFaces.intersect().
  // Reproduced directly via runScriptLine("RightClick x=-50 y=50") in a
  // real sketch run before this fix; app.Select3D.calculate_BoundingBox()
  // is called directly here afterward as the more precise, minimal
  // reproduction of the actual crash site.
  @Test
  void selectPick_groupCategoryWithNoGroupsAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.GROUP;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0}); // a hit (RxP[0] >= 0), but allGroups.num is 0

    assertEquals(0, app.Select3D.groupSelection.length, "no group exists to select");
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  // Same root cause, same fix, for every other category selectPick(...)
  // handles - found right after the GROUP fix above, by setting
  // currentObjectCategory to each of these in turn before a simulated
  // right click (reported for FACE specifically, reproducing the exact
  // crash - get_Face_Vertices() inside calculate_BoundingBox() - directly
  // first; the rest checked systematically afterward rather than assumed
  // fixed by analogy). RxP[0]=5 here is never a valid index into any of
  // these collections on a fresh, empty scene (every collection here is
  // empty), so each category's own Selection array should stay empty
  // rather than silently accepting the land-cell index.

  @Test
  void selectPick_faceCategoryWithNoFacesAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.FACE;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0});

    assertEquals(0, app.Select3D.faceSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_polylineCategoryWithNoPolylinesAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.POLYLINE;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0});

    assertEquals(0, app.Select3D.polylineSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_vertexCategoryWithNoFacesAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.VERTEX;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0}); // f=5 would otherwise index allFaces.nodes[5] directly

    assertEquals(0, app.Select3D.vertexSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_model1DCategoryWithNoModel1DsAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.MODEL1D;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0});

    assertEquals(0, app.Select3D.model1DSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_model2DCategoryWithNoModel2DsAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.MODEL2D;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0});

    assertEquals(0, app.Select3D.model2DSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_solidCategoryWithNoSolidsAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.SOLID;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0});

    assertEquals(0, app.Select3D.solidSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_sectionCategoryWithNoSectionsAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.SECTION;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0});

    assertEquals(0, app.Select3D.sectionSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_cameraCategoryWithNoCamerasAtAll_leavesSelectionEmptyRatherThanCrashing () {
    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.CAMERA;

    app.Select3D.selectPick(new float[]{5, 0, 0, 0});

    assertEquals(0, app.Select3D.cameraSelection.length);
    assertDoesNotThrow(() -> app.Select3D.calculate_BoundingBox());
  }

  @Test
  void selectPick_vertexCategoryPicksTheClosestNodeOfTheHitFace () {
    app.allVertices = new float[][]{{0, 0, 0}, {5, 0, 0}, {10, 0, 0}};
    app.allFaces.nodes = new int[][]{{0, 1, 2}};

    app.addNewSelectionToPreviousSelection = 1;
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    // Hit face 0 at a point close to vertex 1 (5,0,0).
    app.Select3D.selectPick(new float[]{0, 4.5f, 0, 0});

    assertArrayEquals(new int[]{1}, app.Select3D.vertexSelection);
  }

  // ============ calculate_BoundingBox ================================

  @Test
  void calculateBoundingBox_computesMinMidMaxForTheSelectedVertices () {
    app.allVertices = new float[][]{{0, 0, 0}, {1, 0, 0}, {10, 0, 0}};
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.Select3D.vertexSelection = new int[]{0, 1, 2};

    app.Select3D.calculate_BoundingBox();

    assertEquals(0f, app.Select3D.BoundingBox[0][0], 0.0001f);  // min
    assertEquals(5f, app.Select3D.BoundingBox[1][0], 0.0001f);  // mid
    assertEquals(10f, app.Select3D.BoundingBox[2][0], 0.0001f); // max
  }

  @Test
  void calculateBoundingBox_worksForModel1DsToo () {
    app.allModel1Ds.f_data = new float[][]{{0, 0, 0, 1, 0, 0}, {4, 6, 0, 1, 0, 0}};
    app.currentObjectCategory = app.ObjectCategory.MODEL1D;
    app.Select3D.model1DSelection = new int[]{0, 1};

    app.Select3D.calculate_BoundingBox();

    assertEquals(0f, app.Select3D.BoundingBox[0][0], 0.0001f); // min X
    assertEquals(4f, app.Select3D.BoundingBox[2][0], 0.0001f); // max X
    assertEquals(0f, app.Select3D.BoundingBox[0][1], 0.0001f); // min Y
    assertEquals(6f, app.Select3D.BoundingBox[2][1], 0.0001f); // max Y
  }

  @Test
  void calculateBoundingBox_worksForModel2DsToo () {
    app.allModel2Ds.XYZS = new float[][]{{2, 0, 0, 0}, {8, 0, 0, 0}};
    app.currentObjectCategory = app.ObjectCategory.MODEL2D;
    app.Select3D.model2DSelection = new int[]{0, 1};

    app.Select3D.calculate_BoundingBox();

    assertEquals(2f, app.Select3D.BoundingBox[0][0], 0.0001f); // min X
    assertEquals(5f, app.Select3D.BoundingBox[1][0], 0.0001f); // mid X
    assertEquals(8f, app.Select3D.BoundingBox[2][0], 0.0001f); // max X
  }

  @Test
  void calculateBoundingBox_worksForSolidsToo_usingPositionDirectlyNotGetCorners () {
    // calculate_BoundingBox()'s own SOLID branch reads get_posX/Y/Z()
    // directly rather than calling allSolids.getCorners() and indexing
    // its own [0] entry (a performance fix - getCorners() computes
    // this.numdisplayAllDegree (16) other corners nobody here reads,
    // each with several pow()/trig calls for the superellipse
    // normalization, only to throw all but one away). Deliberately
    // nontrivial pow/scale/rotation values below (confirmed directly
    // against the real compiled app, across several such combinations,
    // that getCorners()'s own q==0 corner is always exactly the raw
    // position regardless of any of them - every q-dependent term it
    // computes is multiplied by qx/qy/qz, themselves 0 at q==0) - so if
    // a future change ever reintroduces a dependency on power/scale/
    // rotation here by mistake, picking trivial values (pow=2, scale=1,
    // rotation=0) would hide that mistake, not catch it.
    int id = app.allSolids.create(
      3, 0, 0,     // posX, posY, posZ
      5, 7, 2.5f,  // powX, powY, powZ
      4, 3, 2,     // scaleX, scaleY, scaleZ
      45, 30, 60,  // rotX, rotY, rotZ
      1            // value
    );
    app.allSolids.create(9, 0, 0, 2, 2, 2, 1, 1, 1, 0, 0, 0, 0); // a second solid, plain values

    app.currentObjectCategory = app.ObjectCategory.SOLID;
    app.Select3D.solidSelection = new int[]{id, id + 1};

    app.Select3D.calculate_BoundingBox();

    assertEquals(3f, app.Select3D.BoundingBox[0][0], 0.0001f); // min X
    assertEquals(6f, app.Select3D.BoundingBox[1][0], 0.0001f); // mid X
    assertEquals(9f, app.Select3D.BoundingBox[2][0], 0.0001f); // max X
  }

  @Test
  void calculateBoundingBox_worksForFacesTooViaGetFaceVertices () {
    // get_Face_Vertices() collects the distinct node indices of the
    // selected faces, then those indices are looked up through allPoints.
    app.allVertices = new float[][]{{0, 0, 0}, {6, 0, 0}, {6, 6, 0}};
    app.allFaces.nodes = new int[][]{{0, 1, 2}};
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.faceSelection = new int[]{0};

    app.Select3D.calculate_BoundingBox();

    assertEquals(0f, app.Select3D.BoundingBox[0][0], 0.0001f); // min X
    assertEquals(6f, app.Select3D.BoundingBox[2][0], 0.0001f); // max X
    assertEquals(0f, app.Select3D.BoundingBox[0][1], 0.0001f); // min Y
    assertEquals(6f, app.Select3D.BoundingBox[2][1], 0.0001f); // max Y
  }

  @Test
  void calculateBoundingBox_withNothingSelectedLeavesTheIdentityBoxInPlace () {
    // With an empty id list, the min/max accumulator loop never runs, so
    // posX_min/etc. never become defined and the is_defined() guard skips
    // the whole "shrink to the real min/max" block below it - the identity
    // box computed earlier (pos 0, scale 1, rotation 0) is what's left.
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.Select3D.vertexSelection = new int[0];
    app.allVertices = new float[0][3];

    app.Select3D.calculate_BoundingBox();

    for (float[] row : app.Select3D.BoundingBox) {
      assertArrayEquals(new float[]{0, 0, 0, 1, 1, 1, 0, 0, 0}, row, 0.0001f);
    }
  }

  @Test
  void calculateBoundingBox_restoresAlignmentFlagsAfterward () {
    app.Select3D.pivotAlignmentX = 1;
    app.Select3D.pivotAlignmentY = 2;
    app.Select3D.pivotAlignmentZ = 1;
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.Select3D.vertexSelection = new int[0];
    app.allVertices = new float[0][3];

    app.Select3D.calculate_BoundingBox();

    assertEquals(1, app.Select3D.pivotAlignmentX);
    assertEquals(2, app.Select3D.pivotAlignmentY);
    assertEquals(1, app.Select3D.pivotAlignmentZ);
  }

  // ============ saved-bounding-box / origin-reference-box ==============

  @Test
  void saveThenApplySavedBoundingBox_restoresAPreviouslySavedState () {
    // saved_BoundingBox starts out as the SAME array object as
    // Select3D.BoundingBox (see solarchvision_bim.pde's field
    // initializers) - reassigning BoundingBox to a fresh array here
    // breaks that aliasing, which is what makes "save now, mutate
    // later, restore" a meaningful round trip instead of a no-op.
    app.Select3D.BoundingBox = new float[][]{
      {0, 0, 0, 1, 1, 1, 0, 0, 0},
      {5, 5, 5, 1, 1, 1, 0, 0, 0},
      {10, 10, 10, 1, 1, 1, 0, 0, 0}
    };
    app.Select3D.pivotAlignmentX = 1;

    app.Select3D.save_current_BoundingBox();

    app.Select3D.BoundingBox[1][0] = 999; // mutate after saving
    app.Select3D.pivotAlignmentX = 0;

    app.Select3D.apply_saved_BoundingBox();

    assertEquals(5f, app.Select3D.BoundingBox[1][0], 0.0001f); // restored, not 999
    assertEquals(1, app.Select3D.pivotAlignmentX); // alignment restored too
  }

  @Test
  void applyOriginReferenceBox_resetsToAnIdentityBoxAtTheOrigin () {
    app.Select3D.BoundingBox = new float[][]{
      {1, 2, 3, 4, 5, 6, 7, 8, 9},
      {1, 2, 3, 4, 5, 6, 7, 8, 9},
      {1, 2, 3, 4, 5, 6, 7, 8, 9}
    };

    app.Select3D.apply_origin_ReferenceBox();

    for (float[] row : app.Select3D.BoundingBox) {
      assertArrayEquals(new float[]{0, 0, 0, 1, 1, 1, 0, 0, 0}, row, 0.0001f);
    }
  }

  @Test
  void resetSelectedRefValues_zeroesThePosRotScaleValues () {
    app.Select3D.position = 5;
    app.Select3D.rotation = 10;
    app.Select3D.scale = 2;
    app.Select3D.reset_selectedRefValues();
    assertEquals(0f, app.Select3D.position, 0.0001f);
    assertEquals(0f, app.Select3D.rotation, 0.0001f);
    assertEquals(0f, app.Select3D.scale, 0.0001f);
  }

  // ============ translateInside / translateOutside ReferencePivot =====

  @Test
  void translateOutsideThenInside_roundTripsBackToTheOriginalPoint () {
    app.Select3D.BoundingBox[1] = new float[]{5, 10, 15, 2, 3, 4, 30, 45, 60};

    float[] outside = app.Select3D.translateOutside_ReferencePivot(1, 2, 3);
    float[] back = app.Select3D.translateInside_ReferencePivot(outside[0], outside[1], outside[2]);

    assertArrayEquals(new float[]{1, 2, 3}, back, 0.001f);
  }

  // ============ getPivot ============================================

  @Test
  void getPivot_returnsTheWorldSpacePositionOfTheAlignedCorner () {
    // With no rotation and unit scale, aligning to the max corner
    // should give back exactly that corner's own world coordinates.
    app.Select3D.BoundingBox = new float[][]{
      {0, 0, 0, 1, 1, 1, 0, 0, 0},   // min
      {5, 5, 5, 1, 1, 1, 0, 0, 0},   // mid
      {10, 10, 10, 1, 1, 1, 0, 0, 0} // max
    };
    app.Select3D.pivotAlignmentX = 1;
    app.Select3D.pivotAlignmentY = 1;
    app.Select3D.pivotAlignmentZ = 1;

    float[] pivot = app.Select3D.getPivot();

    assertArrayEquals(new float[]{10, 10, 10}, pivot, 0.001f);
  }

  // ============ get_Face_Vertices / get_Polyline_Vertices / get_Group_Vertices ====

  @Test
  void getFaceVertices_collectsAndDedupesFromEverySelectedFace () {
    app.allVertices = new float[3][3]; // this function sizes `seen` by allPoints.getLength()
    app.allFaces.nodes = new int[][]{{0, 1}, {1, 2}};
    app.Select3D.faceSelection = new int[]{0, 1};
    int[] result = app.Select3D.get_Face_Vertices();
    java.util.Arrays.sort(result);
    assertArrayEquals(new int[]{0, 1, 2}, result);
  }

  @Test
  void getPolylineVertices_collectsAndDedupesFromEverySelectedPolyline () {
    app.allVertices = new float[3][3];
    app.allPolylines.nodes = new int[][]{{0, 1}, {1, 2}};
    app.Select3D.polylineSelection = new int[]{0, 1};
    int[] result = app.Select3D.get_Polyline_Vertices();
    java.util.Arrays.sort(result);
    assertArrayEquals(new int[]{0, 1, 2}, result);
  }

  @Test
  void getGroupVertices_collectsFromBothTheGroupsFacesAndPolylines () {
    app.allVertices = new float[2][3];
    app.allFaces.nodes = new int[][]{{0}};
    app.allPolylines.nodes = new int[][]{{1}};
    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 0};
    app.allGroups.Polylines[0] = new int[]{0, 0};

    app.Select3D.groupSelection = new int[]{0};
    int[] result = app.Select3D.get_Group_Vertices();
    java.util.Arrays.sort(result);

    assertArrayEquals(new int[]{0, 1}, result);
  }

  // ================= to_XML / from_XML round trip =========================

  @Test
  void toXMLThenFromXML_roundTripsEveryField () {
    solarchvision_bim.Select3D original = app.Select3D;

    original.positionVectorIndex = 1;
    original.rotationVectorIndex = 2;
    original.scaleVectorIndex = 0;
    original.position = 1.5f;
    original.rotation = 12.5f;
    original.scale = 0.5f;
    original.pivotAlignmentX = 1;
    original.pivotAlignmentY = -1;
    original.pivotAlignmentZ = 0;

    original.faceDisplayEdges = true;
    original.faceDisplayVertexSelection = true;
    original.polylineDisplayVertexSelection = false;
    original.vertexDisplayMarkers = true;
    original.polylineDisplayVertices = false;
    original.groupDisplayPivot = true;
    original.pivotDisplayReference = true;
    original.groupDisplayEdges = false;
    original.groupDisplayBox = true;
    original.model2DDisplayBounds = false;
    original.model1DDisplayBounds = true;
    original.solidDisplayEdges = false;
    original.sectionDisplayEdges = true;
    original.cameraDisplayFrustum = false;
    original.terrainDisplayVertices = true;

    original.softSelectionFalloffPower = 2.5f;
    original.softSelectionFalloffRadius = 3.5f;

    original.terrainVertexSelection = new int[]{1};
    original.model1DSelection = new int[]{2, 3};
    original.model2DSelection = new int[]{4};
    original.groupSelection = new int[]{5, 6};
    original.faceSelection = new int[]{7};
    original.polylineSelection = new int[]{8, 9};
    original.solidSelection = new int[]{10};
    original.sectionSelection = new int[]{11};
    original.cameraSelection = new int[]{12};
    original.vertexSelection = new int[]{13, 14, 15};
    original.softSelection = new int[]{16};
    original.softSelectionFalloff = new float[]{0.25f};

    processing.data.XML root = new processing.data.XML("root");
    original.to_XML(root);

    solarchvision_bim.Select3D fresh = app.new Select3D();
    fresh.from_XML(root);

    assertEquals(1, fresh.positionVectorIndex);
    assertEquals(2, fresh.rotationVectorIndex);
    assertEquals(0, fresh.scaleVectorIndex);
    assertEquals(1.5f, fresh.position, 0.0001f);
    assertEquals(12.5f, fresh.rotation, 0.0001f);
    assertEquals(0.5f, fresh.scale, 0.0001f);
    assertEquals(1, fresh.pivotAlignmentX);
    assertEquals(-1, fresh.pivotAlignmentY);
    assertEquals(0, fresh.pivotAlignmentZ);

    assertTrue(fresh.faceDisplayEdges);
    assertTrue(fresh.faceDisplayVertexSelection);
    assertFalse(fresh.polylineDisplayVertexSelection);
    assertTrue(fresh.vertexDisplayMarkers);
    assertFalse(fresh.polylineDisplayVertices);
    assertTrue(fresh.groupDisplayPivot);
    assertTrue(fresh.pivotDisplayReference);
    assertFalse(fresh.groupDisplayEdges);
    assertTrue(fresh.groupDisplayBox);
    assertFalse(fresh.model2DDisplayBounds);
    assertTrue(fresh.model1DDisplayBounds);
    assertFalse(fresh.solidDisplayEdges);
    assertTrue(fresh.sectionDisplayEdges);
    assertFalse(fresh.cameraDisplayFrustum);
    assertTrue(fresh.terrainDisplayVertices);

    assertEquals(2.5f, fresh.softSelectionFalloffPower, 0.0001f);
    assertEquals(3.5f, fresh.softSelectionFalloffRadius, 0.0001f);

    assertArrayEquals(new int[]{1}, fresh.terrainVertexSelection);
    assertArrayEquals(new int[]{2, 3}, fresh.model1DSelection);
    assertArrayEquals(new int[]{4}, fresh.model2DSelection);
    assertArrayEquals(new int[]{5, 6}, fresh.groupSelection);
    assertArrayEquals(new int[]{7}, fresh.faceSelection);
    assertArrayEquals(new int[]{8, 9}, fresh.polylineSelection);
    assertArrayEquals(new int[]{10}, fresh.solidSelection);
    assertArrayEquals(new int[]{11}, fresh.sectionSelection);
    assertArrayEquals(new int[]{12}, fresh.cameraSelection);
    assertArrayEquals(new int[]{13, 14, 15}, fresh.vertexSelection);
    assertArrayEquals(new int[]{16}, fresh.softSelection);
    assertArrayEquals(new float[]{0.25f}, fresh.softSelectionFalloff, 0.0001f);
  }

  @Test
  void toXMLThenFromXML_roundTripsEmptyIdListsAsEmptyArraysNotNull () {
    solarchvision_bim.Select3D original = app.Select3D;
    original.vertexSelection = new int[0];
    original.softSelectionFalloff = new float[0];

    processing.data.XML root = new processing.data.XML("root");
    original.to_XML(root);

    solarchvision_bim.Select3D fresh = app.new Select3D();
    fresh.from_XML(root);

    assertNotNull(fresh.vertexSelection);
    assertEquals(0, fresh.vertexSelection.length);
    assertNotNull(fresh.softSelectionFalloff);
    assertEquals(0, fresh.softSelectionFalloff.length);
  }

  @Test
  void calculateBoundingBox_groupPivot_worksForASingleSelectedGroup () {
    app.allVertices = new float[0][3];
    app.allGroups.Faces = new int[][]{{0, -1}}; // empty range - no vertices found
    app.allGroups.Pivots = new float[][]{
      {2, 3, 0, 1, 1, 1, 0, 0, 0}
    };
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.groupSelection = new int[]{0};

    app.Select3D.calculate_BoundingBox();

    assertEquals(2f, app.Select3D.BoundingBox[1][0], 0.0001f);
    assertEquals(3f, app.Select3D.BoundingBox[1][1], 0.0001f);
  }

  @Test
  void calculateBoundingBox_groupPivot_averagesAcrossEverySelectedGroupIncludingTheLast () {
    app.allVertices = new float[0][3];
    app.allGroups.Faces = new int[][]{{0, -1}, {0, -1}}; // both empty
    app.allGroups.Pivots = new float[][]{
      {0, 0, 0, 1, 1, 1, 0, 0, 0},
      {4, 0, 0, 1, 1, 1, 0, 0, 0}
    };
    app.currentObjectCategory = app.ObjectCategory.GROUP;
    app.Select3D.groupSelection = new int[]{0, 1};

    app.Select3D.calculate_BoundingBox();

    // (0 + 4) / 2 = 2 - the buggy version only averaged in group 0
    // (pivot X 0), since the loop dropped the last id (group 1) entirely.
    assertEquals(2f, app.Select3D.BoundingBox[1][0], 0.0001f);
  }

  // ============ softSelectionFunction - additional falloff shapes ======
  //
  // softSelectionFunction_fallsOffFromOneAtZeroToZeroAtTheRadius (above)
  // only ever exercises the default power=1. These two pin down the
  // other two knobs the UI exposes for it: a non-default power actually
  // changing the curve's shape (not just its radius), and the radius=0
  // edge case, which the function's own guard (`d_min < radius`) turns
  // into "always zero, even at distance zero" rather than a 0/0 NaN.

  @Test
  void softSelectionFunction_respectsANonDefaultFalloffPower () {
    app.Select3D.softSelectionFalloffPower = 2; // default radius=2 stays

    float cos45 = (float) Math.cos(Math.toRadians(45));

    // Same distance (1) as the power=1 case above, but now squared -
    // a different number, proving the live field is actually read,
    // not a power=1 baked into the formula.
    assertEquals(cos45 * cos45, app.Select3D.softSelectionFunction(1), 0.0001f);
  }

  @Test
  void softSelectionFunction_zeroRadius_isAlwaysZeroEvenAtDistanceZero () {
    app.Select3D.softSelectionFalloffRadius = 0;

    // The guard is `d_min < radius`; at radius=0 that's never true, even
    // for d_min=0, so this never reaches `90 * 0/0` (which would be NaN) -
    // confirming the guard order protects against that, not luck.
    assertEquals(0f, app.Select3D.softSelectionFunction(0), 0.0001f);
    assertEquals(0f, app.Select3D.softSelectionFunction(5), 0.0001f);
  }

  // ============ convert_Vertex_to_softSelection - additional cases =====

  @Test
  void convertVertexToSoftSelection_multipleSeeds_usesDistanceToTheNearestOne () {
    // 4 collinear points; two of them (0 and 2) are hard-selected, 3m
    // apart from each other. Point 1 is close to BOTH seeds (distance 1
    // from seed 0, distance 2 from seed 2) - its weight must come from
    // the nearer one (1), not the farther one, and not an average.
    app.allVertices = new float[][]{{0, 0, 0}, {1, 0, 0}, {3, 0, 0}, {10, 0, 0}};
    app.allFaces.nodes = new int[][]{{0, 1, 2, 3}};
    app.allPolylines.nodes = new int[0][];
    app.allGroups.makeEmpty(1);
    app.allGroups.Faces[0] = new int[]{0, 0};
    app.allGroups.Polylines[0] = new int[]{0, -1};

    app.Select3D.vertexSelection = new int[]{0, 2}; // two seeds

    app.Select3D.convert_Vertex_to_softSelection();

    assertArrayEquals(new int[]{0, 2}, app.Select3D.vertexSelection); // hard selection restored
    assertArrayEquals(new int[]{0, 1, 2, 3}, app.Select3D.softSelection);

    // Point 1: nearest seed is 0 at distance 1, not seed 2 at distance 2.
    assertEquals((float) Math.cos(Math.toRadians(45)), app.Select3D.softSelectionFalloff[1], 0.0001f);
    // Point 3 (at x=10): nearest seed is 2 at distance 7, past radius=2.
    assertEquals(0f, app.Select3D.softSelectionFalloff[3], 0.0001f);
  }

  @Test
  void convertVertexToSoftSelection_doesNotLeakIntoAnUnselectedGroup () {
    // Two separate groups, two vertices each. Only group 0's vertex 0 is
    // hard-selected; the bake expands to group 0's own vertices (0, 1)
    // but must not pick up group 1's vertices (2, 3) at all, however
    // close they might otherwise be in space.
    app.allVertices = new float[][]{{0, 0, 0}, {1, 0, 0}, {0, 0, 0}, {1, 0, 0}};
    app.allFaces.nodes = new int[][]{{0, 1}, {2, 3}};
    app.allPolylines.nodes = new int[0][];
    app.allGroups.makeEmpty(2);
    app.allGroups.Faces[0] = new int[]{0, 0};
    app.allGroups.Faces[1] = new int[]{1, 1};
    app.allGroups.Polylines[0] = new int[]{0, -1};
    app.allGroups.Polylines[1] = new int[]{0, -1};

    app.Select3D.vertexSelection = new int[]{0};

    app.Select3D.convert_Vertex_to_softSelection();

    assertArrayEquals(new int[]{0, 1}, app.Select3D.softSelection);
  }

  @Test
  void convertVertexToSoftSelection_withNoHardSelection_producesAnEmptySoftSelection () {
    // No seeds at all - exercises the otherwise-untested zero-selection
    // path through convert_Vertices_to_Groups/convert_Groups_to_Vertices
    // without hitting the FLOAT_undefined-as-d_min branch (the per-vertex
    // loop simply never runs when there's nothing to expand to).
    app.allVertices = new float[][]{{0, 0, 0}};
    app.allFaces.nodes = new int[0][];
    app.allPolylines.nodes = new int[0][];
    app.allGroups.makeEmpty(0);

    app.Select3D.vertexSelection = new int[0];

    app.Select3D.convert_Vertex_to_softSelection();

    assertEquals(0, app.Select3D.softSelection.length);
    assertEquals(0, app.Select3D.softSelectionFalloff.length);
  }

  // ============ vertexIdsExtents =======================================
  //
  // Shared by skewVertices_Selection()/twistVertices_Selection() (their
  // own pivot) and the Skew/Twist overlay gizmo, on purpose - see this
  // method's own comment in select3D.pde.

  @Test
  void vertexIdsExtents_returnsMinAndMaxPerAxisAcrossTheGivenIds () {
    app.allVertices = new float[][]{{-1, 5, 0}, {3, -2, 10}, {1, 1, 1}};

    float[] extents = app.Select3D.vertexIdsExtents(new int[]{0, 1, 2});

    assertArrayEquals(
      new float[]{-1, -2, 0, 3, 5, 10}, // minX,minY,minZ, maxX,maxY,maxZ
      extents, 0.0001f);
  }

  @Test
  void vertexIdsExtents_singleId_collapsesToThatVertexOnEveryAxis () {
    app.allVertices = new float[][]{{3, 7, 9}};

    float[] extents = app.Select3D.vertexIdsExtents(new int[]{0});

    assertArrayEquals(new float[]{3, 7, 9, 3, 7, 9}, extents, 0.0001f);
  }

  @Test
  void vertexIdsExtents_emptyIds_isAllZero () {
    app.allVertices = new float[][]{{3, 7, 9}}; // present but not referenced

    float[] extents = app.Select3D.vertexIdsExtents(new int[0]);

    assertArrayEquals(new float[]{0, 0, 0, 0, 0, 0}, extents, 0.0001f);
  }

  // ============ clampSoftSelectionToCurrentData ========================
  //
  // softSelection/softSelectionFalloff are a parallel pair. Using the
  // plain clampIds() on softSelection alone (as clampSelectionsToCurrentData
  // used to) drops stale ids from softSelection but leaves
  // softSelectionFalloff's length and contents untouched - once anything
  // in the MIDDLE is dropped, every weight after it ends up paired with
  // the wrong vertex. This confirms the dedicated parallel-clamp fixes that.

  @Test
  void clampSelectionsToCurrentData_keepsSoftSelectionAndItsFalloffPaired () {
    // id 5 is invalid (only vertices 0,1,2 exist) and sits in the middle -
    // exactly the case that shifts every later weight when the two
    // arrays aren't clamped together.
    app.allVertices = new float[][]{{0, 0, 0}, {1, 0, 0}, {2, 0, 0}};
    app.allFaces.nodes = new int[0][];
    app.allPolylines.nodes = new int[0][];
    app.allGroups.makeEmpty(0);
    app.Select3D.softSelection = new int[]{0, 5, 2};
    app.Select3D.softSelectionFalloff = new float[]{1.0f, 0.5f, 0.2f};

    app.Select3D.clampSelectionsToCurrentData();

    assertArrayEquals(new int[]{0, 2}, app.Select3D.softSelection);
    // Vertex 2 must keep its OWN weight (0.2), not inherit vertex 5's
    // weight (0.5) just because 5 was removed from in front of it.
    assertArrayEquals(new float[]{1.0f, 0.2f}, app.Select3D.softSelectionFalloff, 0.0001f);
  }

  // ============ deselect_softSelection ================================

  @Test
  void deselectSoftSelection_clearsOnlyTheSoftSelectionArrays () {
    app.Select3D.softSelection = new int[]{1, 2};
    app.Select3D.softSelectionFalloff = new float[]{0.5f, 0.8f};
    app.Select3D.vertexSelection = new int[]{3}; // a different selection - must survive untouched

    app.Select3D.deselect_softSelection();

    assertEquals(0, app.Select3D.softSelection.length);
    assertEquals(0, app.Select3D.softSelectionFalloff.length);
    assertArrayEquals(new int[]{3}, app.Select3D.vertexSelection);
  }

  // ============ to_XML / from_XML round trip ==========================
  //
  // Select3D's own persistence had no coverage at all before this -
  // soft selection's four fields included. A baked soft selection is
  // meant to survive a save/load cycle (unlike the transient per-frame
  // overlay markers that merely read it), so this is the thing that
  // actually guarantees that.

  @Test
  void toXMLThenFromXML_roundTripsSoftSelectionAndItsFalloffSettings () {
    app.Select3D.softSelection = new int[]{2, 5, 9};
    app.Select3D.softSelectionFalloff = new float[]{1f, 0.5f, 0f};
    app.Select3D.softSelectionFalloffPower = 3;
    app.Select3D.softSelectionFalloffRadius = 7.5f;

    processing.data.XML root = new processing.data.XML("root");
    app.Select3D.to_XML(root);

    solarchvision_bim.Select3D fresh = app.new Select3D();
    fresh.from_XML(root);

    assertArrayEquals(new int[]{2, 5, 9}, fresh.softSelection);
    assertArrayEquals(new float[]{1f, 0.5f, 0f}, fresh.softSelectionFalloff, 0.0001f);
    assertEquals(3f, fresh.softSelectionFalloffPower, 0.0001f);
    assertEquals(7.5f, fresh.softSelectionFalloffRadius, 0.0001f);
  }

  @Test
  void toXMLThenFromXML_roundTripsAnEmptySoftSelection () {
    app.Select3D.softSelection = new int[0];
    app.Select3D.softSelectionFalloff = new float[0];

    processing.data.XML root = new processing.data.XML("root");
    app.Select3D.to_XML(root);

    solarchvision_bim.Select3D fresh = app.new Select3D();
    fresh.from_XML(root);

    assertEquals(0, fresh.softSelection.length);
    assertEquals(0, fresh.softSelectionFalloff.length);
  }
}
