import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.util.ArrayList;

// this.Spinner(...)/_Spinner(...) touch live mouse/rendering state (stroke(),
// fill(), text(), mouse click position) and aren't unit-testable as-is (see
// test/README.md) - not covered here. What's covered instead: the plain
// bookkeeping around them (revise()/updated(), the rollout category
// structure buildAllRollouts()/pushParent()/pushChild() build, and
// formatSpinnerValue()), plus registerSpinnerActions() itself, whose own
// body is just a list of vm.<name>(0) calls with no rendering involved -
// exercised per-method in more detail in ValueModifierTest.java.
//
// The side scrollbar (drawRolloutScrollbar() and friends, added
// alongside the Properties/Modify Selected work) splits the same way:
// drawRolloutScrollbar()/drawRolloutScrollArrowButton() themselves draw
// (fill()/stroke()/text()) and aren't covered here either, but
// everything feeding them - the rect math (rolloutScrollbarOuterRect()/
// rolloutScrollUpButtonRect()/rolloutScrollDownButtonRect()/
// rolloutScrollTrackRect()/rolloutScrollThumbRect()/
// rolloutNeedsScrollbar()) and the click/drag/wheel handlers
// (handleRolloutScrollButtonClicks()/handleRolloutScrollTrackClick()/
// handleScrollDrag()/handleWheel()) - is plain arithmetic over fields
// and the same global click/drag state (X_clicked/Y_clicked/
// dragging_started/pmouseX/pmouseY/mouseY) MouseClickedTest.java/
// MouseDraggedTest.java already drive directly, so it's covered the
// same way those are.
//
// Properties/Modify Selected's own multi-entity support
// (modifySelectedIntField()/modifySelectedFloatField(),
// drawPropertiesModifySelectedTab() and friends) splits the same way
// again: those two themselves call this.Spinner(), so they're not
// covered here either, but the uniform-value/"various" check they rely
// on (isUniformIntField()/isUniformFloatField()) is plain iteration over
// a fake getter lambda with no canvas involved, so it is.
class UI_rolloutTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= revise / updated =======================================

  @Test
  void revise_setsUpdateTrue () {
    app.UI_rollout.update = false;
    app.UI_rollout.revise();
    assertTrue(app.UI_rollout.update);
  }

  @Test
  void updated_setsUpdateFalse () {
    app.UI_rollout.update = true;
    app.UI_rollout.updated();
    assertFalse(app.UI_rollout.update);
  }

  // ================= rollout structure (built by the constructor) ==========

  @Test
  void constructor_buildsANonEmptySetOfParentCategories_eachWithItsOwnLabel () {
    assertFalse(app.UI_rollout.allRollouts.isEmpty());
    for (java.util.ArrayList<String> category : app.UI_rollout.allRollouts) {
      assertFalse(category.isEmpty()); // index 0 is always the category's own label
    }
  }

  @Test
  void pushParent_thenPushChild_appendsIntoTheJustPushedCategory () {
    int sizeBefore = app.UI_rollout.allRollouts.size();

    int parentIndex = app.UI_rollout.pushParent("Test Parent");
    int childIndex = app.UI_rollout.pushChild("Test Child");

    assertEquals(sizeBefore, parentIndex); // the new category is appended at the end
    assertEquals(1, childIndex); // index 0 is the parent's own label, pushed by pushParent
    assertEquals("Test Parent", app.UI_rollout.allRollouts.get(parentIndex).get(0));
    assertEquals("Test Child", app.UI_rollout.allRollouts.get(parentIndex).get(childIndex));
  }

  @Test
  void pushChild_appendsASecondChildAfterTheFirst () {
    app.UI_rollout.pushParent("Test Parent");
    app.UI_rollout.pushChild("First Child");
    int secondIndex = app.UI_rollout.pushChild("Second Child");

    assertEquals(2, secondIndex);
  }

  // ================= formatSpinnerValue ======================================

  @Test
  void formatSpinnerValue_formatsWholeNumbersWithNoDecimalPlaces () {
    assertEquals("5", app.UI_rollout.formatSpinnerValue(5));
    assertEquals("31", app.UI_rollout.formatSpinnerValue(31));
    assertEquals("0", app.UI_rollout.formatSpinnerValue(0));
    assertEquals("-10", app.UI_rollout.formatSpinnerValue(-10));
  }

  // ================= spinner text-edit state =================================

  @Test
  void beginSpinnerEdit_activatesEditingWithTheGivenCaptionAndFormattedValue () {
    app.UI_rollout.beginSpinnerEdit("Begin day", 15);

    assertTrue(app.UI_rollout.isEditingSpinner());
    assertEquals("Begin day", app.UI_rollout.editCaption);
    assertEquals("15", app.UI_rollout.editText);
    assertEquals(2, app.UI_rollout.editCursor); // cursor starts after the last digit
    assertFalse(app.UI_rollout.editCommit);
  }

  @Test
  void isEditingSpinner_falseBeforeAnyEditBegins () {
    assertFalse(app.UI_rollout.isEditingSpinner());
  }

  // ================= registerSpinnerActions ==================================

  @Test
  void registerSpinnerActions_registersAllValueModifiersWithoutThrowing () {
    app.allActions = new java.util.HashMap<>();
    int before = app.allActions.size();

    assertDoesNotThrow(() -> app.UI_rollout.registerSpinnerActions());

    assertTrue(app.allActions.size() > before);
    assertTrue(app.allActions.containsKey("day"));
    assertTrue(app.allActions.containsKey("location_latitude"));
    assertTrue(app.allActions.containsKey("location_longitude"));
  }

  // ================= dispatchEditKey ==========================================

  @Test
  void dispatchEditKey_leftMovesCursorLeftWhenNotAtStart () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 2;
    app.UI_rollout.dispatchEditKey(true, app.LEFT, (char) 0);
    assertEquals(1, app.UI_rollout.editCursor);
  }

  @Test
  void dispatchEditKey_leftDoesNothingAtStart () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 0;
    app.UI_rollout.dispatchEditKey(true, app.LEFT, (char) 0);
    assertEquals(0, app.UI_rollout.editCursor);
  }

  @Test
  void dispatchEditKey_rightMovesCursorRightWhenNotAtEnd () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 1;
    app.UI_rollout.dispatchEditKey(true, app.RIGHT, (char) 0);
    assertEquals(2, app.UI_rollout.editCursor);
  }

  @Test
  void dispatchEditKey_rightDoesNothingAtEnd () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 3;
    app.UI_rollout.dispatchEditKey(true, app.RIGHT, (char) 0);
    assertEquals(3, app.UI_rollout.editCursor);
  }

  @Test
  void dispatchEditKey_backspaceRemovesCharacterBeforeCursor () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 2;
    app.UI_rollout.dispatchEditKey(false, 0, app.BACKSPACE);
    assertEquals("ac", app.UI_rollout.editText);
    assertEquals(1, app.UI_rollout.editCursor);
  }

  @Test
  void dispatchEditKey_backspaceDoesNothingAtStart () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 0;
    app.UI_rollout.dispatchEditKey(false, 0, app.BACKSPACE);
    assertEquals("abc", app.UI_rollout.editText);
  }

  @Test
  void dispatchEditKey_deleteRemovesCharacterAfterCursor () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 1;
    app.UI_rollout.dispatchEditKey(false, 0, app.DELETE);
    assertEquals("ac", app.UI_rollout.editText);
    assertEquals(1, app.UI_rollout.editCursor);
  }

  @Test
  void dispatchEditKey_deleteDoesNothingAtEnd () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 3;
    app.UI_rollout.dispatchEditKey(false, 0, app.DELETE);
    assertEquals("abc", app.UI_rollout.editText);
  }

  // ================= keyReleased / processHeldKey =============================

  @Test
  void processHeldKey_doesNothingWhenNotEditing () {
    app.UI_rollout.editActive = false;
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = true;
    app.UI_rollout.navKeyCode = app.LEFT;
    app.UI_rollout.navKeyFrameCounter = app.UI_rollout.NAV_KEY_INITIAL_DELAY_FRAMES; // already past threshold
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 2;

    app.UI_rollout.processHeldKey();

    assertEquals(2, app.UI_rollout.editCursor); // unchanged - not editing
  }

  @Test
  void processHeldKey_doesNotFireBeforeTheInitialDelayElapses () {
    app.UI_rollout.editActive = true;
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = true;
    app.UI_rollout.navKeyCode = app.LEFT;
    app.UI_rollout.navKeyFrameCounter = 0;
    app.UI_rollout.navKeyRepeating = false;
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 2;

    for (int i = 0; i < app.UI_rollout.NAV_KEY_INITIAL_DELAY_FRAMES - 1; i++) {
      app.UI_rollout.processHeldKey();
    }
    assertEquals(2, app.UI_rollout.editCursor);

    app.UI_rollout.processHeldKey(); // the delay-th call - now it fires
    assertEquals(1, app.UI_rollout.editCursor);
    assertTrue(app.UI_rollout.navKeyRepeating);
  }

  @Test
  void processHeldKey_repeatsEveryFrameAfterTheInitialDelay () {
    app.UI_rollout.editActive = true;
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = true;
    app.UI_rollout.navKeyCode = app.LEFT;
    app.UI_rollout.navKeyFrameCounter = app.UI_rollout.NAV_KEY_INITIAL_DELAY_FRAMES - 1;
    app.UI_rollout.navKeyRepeating = false;
    app.UI_rollout.editText = "abcde";
    app.UI_rollout.editCursor = 4;

    app.UI_rollout.processHeldKey(); // crosses the initial delay - fires
    assertEquals(3, app.UI_rollout.editCursor);

    app.UI_rollout.processHeldKey(); // NAV_KEY_REPEAT_FRAMES == 1 - fires again immediately
    assertEquals(2, app.UI_rollout.editCursor);
  }

  @Test
  void keyReleased_clearsNavKeyHeldOnlyWhenTheSameCodedKeyComesBackUp () {
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = true;
    app.UI_rollout.navKeyCode = app.LEFT;

    app.key = (char) app.CODED;
    app.keyCode = app.RIGHT; // a DIFFERENT key releasing
    app.UI_rollout.keyReleased();
    assertTrue(app.UI_rollout.navKeyHeld);

    app.keyCode = app.LEFT; // the actual held key releasing
    app.UI_rollout.keyReleased();
    assertFalse(app.UI_rollout.navKeyHeld);
  }

  @Test
  void keyReleased_clearsNavKeyHeldOnlyWhenTheSameUncodedKeyComesBackUp () {
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = false;
    app.UI_rollout.navKeyChar = app.BACKSPACE;

    app.key = app.DELETE; // a DIFFERENT key releasing
    app.UI_rollout.keyReleased();
    assertTrue(app.UI_rollout.navKeyHeld);

    app.key = app.BACKSPACE; // the actual held key releasing
    app.UI_rollout.keyReleased();
    assertFalse(app.UI_rollout.navKeyHeld);
  }

  @Test
  void keyReleased_ignoresAnUncodedKeyReleaseWhileACodedKeyIsHeld () {
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = true;
    app.UI_rollout.navKeyCode = app.LEFT;

    app.key = 'a'; // an uncoded key, while a coded arrow key is held
    app.UI_rollout.keyReleased();
    assertTrue(app.UI_rollout.navKeyHeld);
  }

  @Test
  void keyReleased_ignoresACodedKeyReleaseWhileAnUncodedKeyIsHeld () {
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = false;
    app.UI_rollout.navKeyChar = app.BACKSPACE;

    app.key = (char) app.CODED;
    app.keyCode = app.LEFT; // a coded key, while an uncoded Backspace is held
    app.UI_rollout.keyReleased();
    assertTrue(app.UI_rollout.navKeyHeld);
  }

  // ================= dispatchEditKey ignores keys it doesn't own ================

  @Test
  void dispatchEditKey_ignoresOtherCodedKeysLikeUp () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 1;
    app.UI_rollout.dispatchEditKey(true, app.UP, (char) 0); // only Left/Right are handled
    assertEquals(1, app.UI_rollout.editCursor);
  }

  @Test
  void dispatchEditKey_ignoresNonRepeatableUncodedKeysLikeEnter () {
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 1;
    app.UI_rollout.dispatchEditKey(false, 0, app.ENTER); // Enter is handled in keyPressed(), not here
    assertEquals("abc", app.UI_rollout.editText);
    assertEquals(1, app.UI_rollout.editCursor);
  }

  // ================= boundary repeat regression ==================================

  @Test
  void processHeldKey_repeatingRightPastTheEndStaysClampedAndDoesNotThrow () {
    app.UI_rollout.editActive = true;
    app.UI_rollout.editText = "abc";
    app.UI_rollout.editCursor = 3; // already at the end
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = true;
    app.UI_rollout.navKeyCode = app.RIGHT;
    app.UI_rollout.navKeyFrameCounter = 0;
    app.UI_rollout.navKeyRepeating = false;

    assertDoesNotThrow(() -> {
      for (int i = 0; i < 50; i++) app.UI_rollout.processHeldKey();
    });
    assertEquals(3, app.UI_rollout.editCursor);
  }

  @Test
  void processHeldKey_repeatingDeletePastTheEndStaysClampedAndDoesNotThrow () {
    app.UI_rollout.editActive = true;
    app.UI_rollout.editText = "a";
    app.UI_rollout.editCursor = 1; // nothing after the cursor to delete
    app.UI_rollout.navKeyHeld = true;
    app.UI_rollout.navKeyCoded = false;
    app.UI_rollout.navKeyChar = app.DELETE;
    app.UI_rollout.navKeyFrameCounter = 0;
    app.UI_rollout.navKeyRepeating = false;

    assertDoesNotThrow(() -> {
      for (int i = 0; i < 50; i++) app.UI_rollout.processHeldKey();
    });
    assertEquals("a", app.UI_rollout.editText); // untouched, never read past the end
  }

  // ================= renderViewportButtonBounds / handleRenderViewportButtonClick =========
  // ================= (the "SOLARCHVISION render" button) ===================
  // drawRenderButton() itself (rect()/fill()/text()) isn't covered here,
  // same reasoning as this class's other draw()-touching methods (top-of-
  // file comment) - what's covered is the pure geometry
  // (renderViewportButtonBounds()) and the click logic (handleRenderViewportButtonClick()),
  // which calls no graphics functions at all, by design (drawRenderButton()'s
  // own comment on why they're split).

  // cX/cY/dX/dY/view_S all ultimately derive from pixel_W/pixel_H/pixel_A/
  // pixel_B (globals.pde), which stay at their own Java-default 0 in a
  // bare `new solarchvision_bim()` test instance - only setup() computes
  // them for real. Left at their own field-initializer defaults, dY in
  // particular (2 * pixel_H) collapses to 0, which doesn't make
  // renderViewportButtonBounds() degenerate on its own (y1 still ends up < y2),
  // but isInside() (global_functions.pde) uses strict `<`, not `<=`, so
  // any other similarly-zeroed combination can silently produce a
  // bounds box no click position computed from those same zeroed values
  // could ever land strictly inside. Set explicitly here instead of
  // relying on those defaults, so every one of these tests' own click
  // targets are computed against real, known numbers.
  private void setExplicitRolloutBounds () {
    app.UI_rollout.cX = 100;
    app.UI_rollout.cY = 200;
    app.UI_rollout.dX = 300;
    app.UI_rollout.dY = 400;
    app.UI_rollout.view_S = 1;
  }

  @Test
  void renderViewportButtonBounds_isPinnedToTheBottomOfThePanel () {
    setExplicitRolloutBounds();

    float[] b = app.UI_rollout.renderViewportButtonBounds();

    assertEquals(105f, b[0], 0.01f); // x1
    assertEquals(395f, b[1], 0.01f); // x2
    assertEquals(570f, b[2], 0.01f); // y1 == cY + dY - 5 - 25
    assertEquals(595f, b[3], 0.01f); // y2 == cY + dY - 5, bottom-anchored
  }

  @Test
  void handleRenderViewportButtonClick_outsideTheButton_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    boolean[] ran = {false};
    app.allActions.put("prebake viewport", (args) -> ran[0] = true);

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderViewportButtonBounds();
    int clickedX = (int) (b[0] - 100); // well to the left of the button
    app.X_clicked = clickedX;
    app.Y_clicked = (int) b[2];

    app.UI_rollout.handleRenderViewportButtonClick();

    assertFalse(ran[0]);
    assertEquals(clickedX, app.X_clicked); // click NOT consumed
  }

  @Test
  void handleRenderViewportButtonClick_whileEditingASpinner_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    boolean[] ran = {false};
    app.allActions.put("prebake viewport", (args) -> ran[0] = true);
    app.UI_rollout.editActive = true;

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderViewportButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));

    app.UI_rollout.handleRenderViewportButtonClick();

    assertFalse(ran[0]);
  }

  @Test
  void handleRenderViewportButtonClick_insideTheButton_skipsUnshadeWhenShadingIsOff_andUsesSkinPotentialActive () {
    app.allActions = new java.util.HashMap<>();
    java.util.List<String> calledOrder = new java.util.ArrayList<>();
    app.allActions.put("prebake viewport", (args) -> calledOrder.add("prebake"));
    app.allActions.put("unshade viewport", (args) -> calledOrder.add("unshade"));
    app.allActions.put("skin potential (active)", (args) -> calledOrder.add("active"));
    app.allActions.put("skin potential (passive)", (args) -> calledOrder.add("passive"));

    app.WIN3D.showShading = false; // "if necessary" - not necessary here
    app.STUDY.impactTypeIndex = app.Impact_ACTIVE;

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderViewportButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));

    app.UI_rollout.handleRenderViewportButtonClick();

    assertEquals(java.util.Arrays.asList("prebake", "active"), calledOrder);
    assertEquals(-1, app.X_clicked); // click consumed, same as the generic rollout catch-all
    assertEquals(-1, app.Y_clicked);
  }

  @Test
  void handleRenderViewportButtonClick_alsoUnshadesWhenShadingIsOn_andUsesSkinPotentialPassive () {
    app.allActions = new java.util.HashMap<>();
    java.util.List<String> calledOrder = new java.util.ArrayList<>();
    app.allActions.put("prebake viewport", (args) -> calledOrder.add("prebake"));
    app.allActions.put("unshade viewport", (args) -> calledOrder.add("unshade"));
    app.allActions.put("skin potential (active)", (args) -> calledOrder.add("active"));
    app.allActions.put("skin potential (passive)", (args) -> calledOrder.add("passive"));

    app.WIN3D.showShading = true; // "if necessary" - it is, here
    app.STUDY.impactTypeIndex = app.Impact_PASSIVE;

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderViewportButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));

    app.UI_rollout.handleRenderViewportButtonClick();

    assertEquals(java.util.Arrays.asList("prebake", "unshade", "passive"), calledOrder);
  }

  // ================= renderSectionsButtonBounds / handleRenderSectionsButtonClick ====
  // ================= (the "SOLARCHVISION all sections" button) ====================
  // Same drawRenderButton()/handleRenderViewportButtonClick() split and reasoning
  // as that section's own header comment above - only the geometry
  // (renderSectionsButtonBounds()) and the pure click logic
  // (handleRenderSectionsButtonClick()) are covered here.

  @Test
  void renderSectionsButtonBounds_isStackedDirectlyAboveTheViewportButton () {
    setExplicitRolloutBounds();

    float[] viewportButton = app.UI_rollout.renderViewportButtonBounds();
    float[] b = app.UI_rollout.renderSectionsButtonBounds();

    assertEquals(viewportButton[0], b[0], 0.01f); // x1 - same width as the viewport button
    assertEquals(viewportButton[1], b[1], 0.01f); // x2
    assertEquals(viewportButton[2] - 5f, b[3], 0.01f); // y2 - same 5 * view_S margin above the viewport button's own y1
    assertEquals(viewportButton[2] - 5f - 25f, b[2], 0.01f); // y1 - same 25 * view_S height
  }

  // render_ShadowsOnSections()/calculate_ImpactOnSections()
  // (solarImpacts.pde) now take their section ids as a plain int[]
  // argument rather than being reached through the action registry, so
  // (unlike handleRenderViewportButtonClick()'s own tests above) there's no
  // allActions map to install spies into here - instead these call the
  // real functions directly, the same way the handler itself does.
  // allSections.num is kept at 0 in the "inside the button" tests below
  // so Select3D.rangeIds(allSections.num) comes back empty and both
  // functions' own per-section loops are a guaranteed no-op - same
  // reasoning SolarImpactsTest.java's own calculateImpactSelectedSections
  // _isANoOpWhenNothingIsSelected() test already relies on, since a
  // non-empty loop would reach calculate_Impact_CurrentPreBaked()'s own
  // cursor()/loadImage() calls, which throw outside a real running
  // sketch.

  @Test
  void handleRenderSectionsButtonClick_outsideTheButton_doesNothing () {
    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderSectionsButtonBounds();
    int clickedX = (int) (b[0] - 100); // well to the left of the button

    app.allSections.num = 4; // would be a real, non-empty bake if this fired
    int[] originalSelection = new int[]{5, 7};
    app.Select3D.sectionSelection = originalSelection;
    app.X_clicked = clickedX;
    app.Y_clicked = (int) b[2];

    app.UI_rollout.handleRenderSectionsButtonClick();

    assertEquals(clickedX, app.X_clicked); // click NOT consumed
    assertSame(originalSelection, app.Select3D.sectionSelection); // Select3D.sectionSelection is never read or written by this handler at all now, let alone left untouched only because the click missed
  }

  @Test
  void handleRenderSectionsButtonClick_whileEditingASpinner_doesNothing () {
    app.UI_rollout.editActive = true;
    app.allSections.num = 4; // would be a real, non-empty bake if this fired

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderSectionsButtonBounds();
    int clickedX = (int) (0.5f * (b[0] + b[1]));
    app.X_clicked = clickedX;
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));

    assertDoesNotThrow(() -> app.UI_rollout.handleRenderSectionsButtonClick());

    assertEquals(clickedX, app.X_clicked); // click NOT consumed
  }

  @Test
  void handleRenderSectionsButtonClick_insideTheButton_setsActiveImpactGraphAndConsumesClick_leavingTheRealSelectionAlone () {
    app.STUDY.impactTypeIndex = app.Impact_ACTIVE;
    app.allSections.num = 0; // see this class's own comment just above

    int[] originalSelection = new int[]{1}; // never touched by this click, whatever it is
    app.Select3D.sectionSelection = originalSelection;

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderSectionsButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));

    assertDoesNotThrow(() -> app.UI_rollout.handleRenderSectionsButtonClick());

    assertEquals(app.impactGraphIndex_URBAN_ACTIVE, app.STUDY.impactGraphIndex); // same assignment "Process Active Impact on Selected Sections" (actions.pde) itself makes
    assertSame(originalSelection, app.Select3D.sectionSelection); // the whole point of sections now being an argument - this never gets touched
    assertEquals(-1, app.X_clicked); // click consumed, same as the viewport button's own identical reasoning
    assertEquals(-1, app.Y_clicked);
  }

  @Test
  void handleRenderSectionsButtonClick_insideTheButton_usesPassiveWhenStudyIsPassive () {
    app.STUDY.impactTypeIndex = app.Impact_PASSIVE;
    app.allSections.num = 0; // see this class's own comment above

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.renderSectionsButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));

    assertDoesNotThrow(() -> app.UI_rollout.handleRenderSectionsButtonClick());

    assertEquals(app.impactGraphIndex_URBAN_PASSIVE, app.STUDY.impactGraphIndex);
  }

  // ================= side scrollbar ==========================================
  // Shared numbers for every test below (view_S=1 from setExplicitRolloutBounds()
  // above, cX=100, dX=300): rolloutContentTopY=200, rolloutContentBottomY=600
  // (visible height 400) and rolloutContentHeight=1000 (needs scrolling,
  // maxScroll=600) unless a test says otherwise. Worked out by hand once
  // here, then reused as the expected values across the rect/thumb/drag
  // tests below:
  //   rolloutScrollbarWidth() = 8.5
  //   outer bar: x=389.5, y=200, w=8.5, h=400
  //   up button: x=389.5, y=200, w=8.5, h=8.5 (side == bar width)
  //   down button: x=389.5, y=591.5, w=8.5, h=8.5
  //   track: x=389.5, y=208.5, w=8.5, h=383 (bar height minus both buttons)
  //   thumb height: min(383, max(20, 383*(400/1000))) = 153.2
  //   thumb travel: 383 - 153.2 = 229.8
  //   thumb y at scrollY=0: 208.5 (track top); at scrollY=600 (max): 438.3

  private void setScrollableContent () {
    setExplicitRolloutBounds();
    app.UI_rollout.rolloutContentTopY = 200;
    app.UI_rollout.rolloutContentBottomY = 600;
    app.UI_rollout.rolloutContentHeight = 1000; // taller than the 400 visible - needs a scrollbar
  }

  @Test
  void rolloutScrollbarWidth_isTheSameSquareSizeAsASpinnersOwnArrowButtons () {
    setExplicitRolloutBounds();
    assertEquals(8.5f, app.UI_rollout.rolloutScrollbarWidth(), 0.001f);
  }

  @Test
  void rolloutNeedsScrollbar_falseWhenContentFitsWithinTheVisibleArea () {
    setExplicitRolloutBounds();
    app.UI_rollout.rolloutContentTopY = 200;
    app.UI_rollout.rolloutContentBottomY = 600;
    app.UI_rollout.rolloutContentHeight = 400; // exactly fits
    assertFalse(app.UI_rollout.rolloutNeedsScrollbar());
  }

  @Test
  void rolloutNeedsScrollbar_trueWhenContentIsTallerThanTheVisibleArea () {
    setScrollableContent();
    assertTrue(app.UI_rollout.rolloutNeedsScrollbar());
  }

  @Test
  void rolloutScrollbarOuterRect_isRightAlignedAndSpansTheVisibleContentHeight () {
    setScrollableContent();
    float[] bar = app.UI_rollout.rolloutScrollbarOuterRect();
    assertEquals(389.5f, bar[0], 0.01f);
    assertEquals(200f, bar[1], 0.01f);
    assertEquals(8.5f, bar[2], 0.01f);
    assertEquals(400f, bar[3], 0.01f);
  }

  @Test
  void rolloutScrollUpButtonRect_isASquareAtTheTopOfTheBar () {
    setScrollableContent();
    float[] up = app.UI_rollout.rolloutScrollUpButtonRect();
    assertEquals(389.5f, up[0], 0.01f);
    assertEquals(200f, up[1], 0.01f);
    assertEquals(8.5f, up[2], 0.01f);
    assertEquals(8.5f, up[3], 0.01f);
  }

  @Test
  void rolloutScrollDownButtonRect_isASquareAtTheBottomOfTheBar () {
    setScrollableContent();
    float[] down = app.UI_rollout.rolloutScrollDownButtonRect();
    assertEquals(389.5f, down[0], 0.01f);
    assertEquals(591.5f, down[1], 0.01f);
    assertEquals(8.5f, down[2], 0.01f);
    assertEquals(8.5f, down[3], 0.01f);
  }

  @Test
  void rolloutScrollTrackRect_isTheBarMinusBothButtons () {
    setScrollableContent();
    float[] track = app.UI_rollout.rolloutScrollTrackRect();
    assertEquals(389.5f, track[0], 0.01f);
    assertEquals(208.5f, track[1], 0.01f);
    assertEquals(8.5f, track[2], 0.01f);
    assertEquals(383f, track[3], 0.01f);
  }

  @Test
  void rolloutScrollThumbRect_sizedProportionallyToTheVisibleFraction_atTheTrackTopWhenUnscrolled () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 0;
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    assertEquals(208.5f, thumb[1], 0.01f); // track top
    assertEquals(153.2f, thumb[3], 0.1f);
  }

  @Test
  void rolloutScrollThumbRect_atTheTrackBottomWhenScrolledToTheMax () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 600; // maxScroll
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    assertEquals(438.3f, thumb[1], 0.1f); // 208.5 + travel (229.8)
  }

  @Test
  void rolloutScrollThumbRect_neverShrinksBelowTheMinimumHandleSize () {
    setScrollableContent();
    app.UI_rollout.rolloutContentHeight = 100000; // tiny visible fraction of a huge tab
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    assertEquals(20f, thumb[3], 0.01f); // 20 * view_S, view_S == 1 here
  }

  // --- handleRolloutScrollButtonClicks ---------------------------------------

  @Test
  void handleRolloutScrollButtonClicks_onTheUpButton_stepsUpAndConsumesTheClick () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 300;
    float[] up = app.UI_rollout.rolloutScrollUpButtonRect();
    app.X_clicked = (int) (up[0] + 0.5f * up[2]);
    app.Y_clicked = (int) (up[1] + 0.5f * up[3]);

    app.UI_rollout.handleRolloutScrollButtonClicks(up, app.UI_rollout.rolloutScrollDownButtonRect());

    assertEquals(276f, app.UI_rollout.rolloutScrollY, 0.01f); // 300 - 24*view_S
    assertEquals(-1, app.X_clicked);
    assertEquals(-1, app.Y_clicked);
  }

  @Test
  void handleRolloutScrollButtonClicks_onTheUpButton_clampsAtZero () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 10; // less than one step from zero
    float[] up = app.UI_rollout.rolloutScrollUpButtonRect();
    app.X_clicked = (int) (up[0] + 0.5f * up[2]);
    app.Y_clicked = (int) (up[1] + 0.5f * up[3]);

    app.UI_rollout.handleRolloutScrollButtonClicks(up, app.UI_rollout.rolloutScrollDownButtonRect());

    assertEquals(0f, app.UI_rollout.rolloutScrollY, 0.01f);
  }

  @Test
  void handleRolloutScrollButtonClicks_onTheDownButton_stepsDownAndClampsAtMaxScroll () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 590; // less than one step from the 600 max
    float[] down = app.UI_rollout.rolloutScrollDownButtonRect();
    app.X_clicked = (int) (down[0] + 0.5f * down[2]);
    app.Y_clicked = (int) (down[1] + 0.5f * down[3]);

    app.UI_rollout.handleRolloutScrollButtonClicks(app.UI_rollout.rolloutScrollUpButtonRect(), down);

    assertEquals(600f, app.UI_rollout.rolloutScrollY, 0.01f);
  }

  @Test
  void handleRolloutScrollButtonClicks_outsideBothButtons_doesNothing () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 300;
    app.X_clicked = 0; // nowhere near either button
    app.Y_clicked = 0;

    app.UI_rollout.handleRolloutScrollButtonClicks(app.UI_rollout.rolloutScrollUpButtonRect(), app.UI_rollout.rolloutScrollDownButtonRect());

    assertEquals(300f, app.UI_rollout.rolloutScrollY, 0.01f);
    assertEquals(0, app.X_clicked); // left alone - this click wasn't ours to consume
  }

  @Test
  void handleRolloutScrollButtonClicks_whileEditingASpinner_doesNothing () {
    setScrollableContent();
    app.UI_rollout.editActive = true;
    app.UI_rollout.rolloutScrollY = 300;
    float[] up = app.UI_rollout.rolloutScrollUpButtonRect();
    app.X_clicked = (int) (up[0] + 0.5f * up[2]);
    app.Y_clicked = (int) (up[1] + 0.5f * up[3]);

    app.UI_rollout.handleRolloutScrollButtonClicks(up, app.UI_rollout.rolloutScrollDownButtonRect());

    assertEquals(300f, app.UI_rollout.rolloutScrollY, 0.01f);
    assertEquals((int) (up[0] + 0.5f * up[2]), app.X_clicked); // click left untouched/unconsumed
  }

  // --- handleRolloutScrollTrackClick ------------------------------------------

  @Test
  void handleRolloutScrollTrackClick_aboveTheThumb_pagesUp () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 600; // thumb sits at the track's own bottom
    float[] track = app.UI_rollout.rolloutScrollTrackRect();
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    app.X_clicked = (int) (track[0] + 0.5f * track[2]);
    app.Y_clicked = (int) (track[1] + 10); // above the thumb, inside the track

    app.UI_rollout.handleRolloutScrollTrackClick(track, thumb);

    assertEquals(224f, app.UI_rollout.rolloutScrollY, 0.5f); // 600 - page (376)
    assertEquals(-1, app.X_clicked);
  }

  @Test
  void handleRolloutScrollTrackClick_belowTheThumb_pagesDown () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 0; // thumb sits at the track's own top
    float[] track = app.UI_rollout.rolloutScrollTrackRect();
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    app.X_clicked = (int) (track[0] + 0.5f * track[2]);
    app.Y_clicked = (int) (track[1] + track[3] - 10); // below the thumb, inside the track

    app.UI_rollout.handleRolloutScrollTrackClick(track, thumb);

    assertEquals(376f, app.UI_rollout.rolloutScrollY, 0.5f); // 0 + page (376)
  }

  @Test
  void handleRolloutScrollTrackClick_onTheThumbItself_doesNothing_leftToHandleScrollDragInstead () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 300;
    float[] track = app.UI_rollout.rolloutScrollTrackRect();
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    app.X_clicked = (int) (thumb[0] + 0.5f * thumb[2]);
    app.Y_clicked = (int) (thumb[1] + 0.5f * thumb[3]);

    app.UI_rollout.handleRolloutScrollTrackClick(track, thumb);

    assertEquals(300f, app.UI_rollout.rolloutScrollY, 0.01f);
    assertNotEquals(-1, app.X_clicked); // not consumed - a drag may still claim it
  }

  @Test
  void handleRolloutScrollTrackClick_whileEditingASpinner_doesNothing () {
    setScrollableContent();
    app.UI_rollout.editActive = true;
    app.UI_rollout.rolloutScrollY = 0;
    float[] track = app.UI_rollout.rolloutScrollTrackRect();
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    app.X_clicked = (int) (track[0] + 0.5f * track[2]);
    app.Y_clicked = (int) (track[1] + track[3] - 10);

    app.UI_rollout.handleRolloutScrollTrackClick(track, thumb);

    assertEquals(0f, app.UI_rollout.rolloutScrollY, 0.01f);
  }

  // --- handleScrollDrag ---------------------------------------------------------

  @Test
  void handleScrollDrag_returnsFalseWhenThisTabDoesNotNeedAScrollbar () {
    setExplicitRolloutBounds();
    app.UI_rollout.rolloutContentTopY = 200;
    app.UI_rollout.rolloutContentBottomY = 600;
    app.UI_rollout.rolloutContentHeight = 400; // fits - no scrollbar
    assertFalse(app.UI_rollout.handleScrollDrag());
  }

  @Test
  void handleScrollDrag_returnsFalseWhenThisTabIsNotIncluded () {
    setScrollableContent();
    app.UI_rollout.include = false;
    assertFalse(app.UI_rollout.handleScrollDrag());
  }

  @Test
  void handleScrollDrag_returnsFalseWhenAnotherGestureAlreadyClaimedThisDrag () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollThumbDragging = false;
    app.dragging_started = 1; // some other drag (e.g. WORLD panning) already claimed it

    assertFalse(app.UI_rollout.handleScrollDrag());
    assertFalse(app.UI_rollout.rolloutScrollThumbDragging);
  }

  @Test
  void handleScrollDrag_mouseDownOutsideTheThumb_doesNotStartADrag () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollThumbDragging = false;
    app.dragging_started = 0;
    app.pmouseX = 0; // nowhere near the thumb
    app.pmouseY = 0;

    assertFalse(app.UI_rollout.handleScrollDrag());
    assertFalse(app.UI_rollout.rolloutScrollThumbDragging);
    assertEquals(0, app.dragging_started); // never claimed
  }

  @Test
  void handleScrollDrag_mouseDownOnTheThumb_claimsTheDragAndStartsFromTheCurrentScroll () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 300;
    app.UI_rollout.rolloutScrollThumbDragging = false;
    app.dragging_started = 0;
    float[] thumb = app.UI_rollout.rolloutScrollThumbRect();
    app.pmouseX = (int) (thumb[0] + 0.5f * thumb[2]);
    app.pmouseY = (int) (thumb[1] + 0.5f * thumb[3]);
    app.mouseY = app.pmouseY; // no movement yet this same frame

    assertTrue(app.UI_rollout.handleScrollDrag());

    assertTrue(app.UI_rollout.rolloutScrollThumbDragging);
    assertEquals(1, app.dragging_started);
    assertEquals(app.pmouseX, app.X_click1);
    assertEquals(app.pmouseY, app.Y_click1);
    assertEquals(300f, app.UI_rollout.rolloutScrollY, 0.01f); // unchanged - zero delta so far
  }

  @Test
  void handleScrollDrag_alreadyDragging_movesScrollYProportionallyToMouseMovement () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollThumbDragging = true; // mid-drag already - skips the "start" branch
    app.UI_rollout.rolloutScrollDrag_startMouseY = 100;
    app.UI_rollout.rolloutScrollDrag_startScrollY = 0;
    app.mouseY = 100 + 115; // mouseY is int - close to half the thumb's own travel (229.8)

    assertTrue(app.UI_rollout.handleScrollDrag());

    assertEquals(300f, app.UI_rollout.rolloutScrollY, 5f); // roughly half of maxScroll (600)
  }

  @Test
  void handleScrollDrag_alreadyDragging_clampsAtTheMaxScroll () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollThumbDragging = true;
    app.UI_rollout.rolloutScrollDrag_startMouseY = 100;
    app.UI_rollout.rolloutScrollDrag_startScrollY = 0;
    app.mouseY = 100 + 1000; // far past the thumb's own travel

    assertTrue(app.UI_rollout.handleScrollDrag());

    assertEquals(600f, app.UI_rollout.rolloutScrollY, 0.01f);
  }

  // --- handleWheel ---------------------------------------------------------------

  @Test
  void handleWheel_returnsFalseWhenThisTabIsNotIncluded () {
    setScrollableContent();
    app.UI_rollout.include = false;
    assertFalse(app.UI_rollout.handleWheel(1));
  }

  @Test
  void handleWheel_returnsFalseWhenThisTabDoesNotNeedAScrollbar () {
    setExplicitRolloutBounds();
    app.UI_rollout.rolloutContentTopY = 200;
    app.UI_rollout.rolloutContentBottomY = 600;
    app.UI_rollout.rolloutContentHeight = 400; // fits
    assertFalse(app.UI_rollout.handleWheel(1));
  }

  @Test
  void handleWheel_returnsFalseWhenTheMouseIsNotOverThePanel () {
    setScrollableContent();
    app.X_clicked = 0; // nowhere near the panel
    app.Y_clicked = 0;
    assertFalse(app.UI_rollout.handleWheel(1));
  }

  @Test
  void handleWheel_positiveValue_scrollsDownByOneStepAndConsumesTheEvent () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 300;
    app.X_clicked = (int) (app.UI_rollout.cX + 0.5f * app.UI_rollout.dX);
    app.Y_clicked = (int) (0.5f * (app.UI_rollout.rolloutContentTopY + app.UI_rollout.rolloutContentBottomY));

    assertTrue(app.UI_rollout.handleWheel(1));

    assertEquals(324f, app.UI_rollout.rolloutScrollY, 0.01f); // 300 + 24*view_S
  }

  @Test
  void handleWheel_negativeValue_scrollsUpByOneStep () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 300;
    app.X_clicked = (int) (app.UI_rollout.cX + 0.5f * app.UI_rollout.dX);
    app.Y_clicked = (int) (0.5f * (app.UI_rollout.rolloutContentTopY + app.UI_rollout.rolloutContentBottomY));

    assertTrue(app.UI_rollout.handleWheel(-1));

    assertEquals(276f, app.UI_rollout.rolloutScrollY, 0.01f); // 300 - 24*view_S
  }

  @Test
  void handleWheel_clampsAtTheScrollBounds () {
    setScrollableContent();
    app.UI_rollout.rolloutScrollY = 590;
    app.X_clicked = (int) (app.UI_rollout.cX + 0.5f * app.UI_rollout.dX);
    app.Y_clicked = (int) (0.5f * (app.UI_rollout.rolloutContentTopY + app.UI_rollout.rolloutContentBottomY));

    assertTrue(app.UI_rollout.handleWheel(1));

    assertEquals(600f, app.UI_rollout.rolloutScrollY, 0.01f);
  }

  // ================= isUniformIntField / isUniformFloatField (Properties/Modify Selected multi-entity support) ====

  @Test
  void isUniformIntField_trueForASingleEntity () {
    ArrayList<Integer> indices = new ArrayList<Integer>();
    indices.add(5);
    assertTrue(app.UI_rollout.isUniformIntField(indices, (idx) -> 42));
  }

  @Test
  void isUniformIntField_trueWhenEveryEntityAgrees () {
    ArrayList<Integer> indices = new ArrayList<Integer>();
    indices.add(0);
    indices.add(1);
    indices.add(2);
    assertTrue(app.UI_rollout.isUniformIntField(indices, (idx) -> 7));
  }

  @Test
  void isUniformIntField_falseWhenAnyEntityDiffersFromTheFirst () {
    ArrayList<Integer> indices = new ArrayList<Integer>();
    indices.add(0);
    indices.add(1);
    indices.add(2);
    assertFalse(app.UI_rollout.isUniformIntField(indices, (idx) -> (idx == 2) ? 99 : 7));
  }

  @Test
  void isUniformFloatField_trueForASingleEntity () {
    ArrayList<Integer> indices = new ArrayList<Integer>();
    indices.add(3);
    assertTrue(app.UI_rollout.isUniformFloatField(indices, (idx) -> 1.5f));
  }

  @Test
  void isUniformFloatField_trueWhenEveryEntityAgrees () {
    ArrayList<Integer> indices = new ArrayList<Integer>();
    indices.add(0);
    indices.add(1);
    indices.add(2);
    assertTrue(app.UI_rollout.isUniformFloatField(indices, (idx) -> 2.5f));
  }

  @Test
  void isUniformFloatField_falseWhenAnyEntityDiffersFromTheFirst () {
    ArrayList<Integer> indices = new ArrayList<Integer>();
    indices.add(0);
    indices.add(1);
    indices.add(2);
    assertFalse(app.UI_rollout.isUniformFloatField(indices, (idx) -> (idx == 1) ? 9.9f : 2.5f));
  }

  // ================= Properties > Defaults staging ===========================
  // drawPropertiesDefaultsTab() itself calls this.modifySelectedMessage()/
  // vm.creatorXxx(1), which draw, so it's not covered here (same
  // reasoning as this file's own header comment) - what's covered
  // instead: isStageableOperation()'s own curated set, stageOperation()'s
  // plain field assignment, and the button's own rect math
  // (stagedOperationButtonHeight()/stagedOperationButtonBounds()), the
  // same split drawRolloutScrollbar()'s own rect helpers already get.

  @Test
  void isStageableOperation_trueForAssignModel1dsprops () {
    assertTrue(app.UI_rollout.isStageableOperation("assign model1dsprops"));
  }

  @Test
  void isStageableOperation_trueFor1dTree () {
    // "1D-Tree" (Create's own menu) - UI_setTo_Create_allModel1Ds(), the
    // procedural branching tree, not "2D-Tree"'s billboard image.
    assertTrue(app.UI_rollout.isStageableOperation("1d-tree"));
  }

  @Test
  void isStageableOperation_falseForAnythingElse () {
    assertFalse(app.UI_rollout.isStageableOperation("copy"));
    assertFalse(app.UI_rollout.isStageableOperation("vertex")); // no creator defaults at all
    assertFalse(app.UI_rollout.isStageableOperation("camera")); // no creator defaults at all
    assertFalse(app.UI_rollout.isStageableOperation("solid")); // no creator defaults at all
    assertFalse(app.UI_rollout.isStageableOperation("section")); // no creator defaults at all
    assertFalse(app.UI_rollout.isStageableOperation("assign pivot")); // reads from the current selection's pivot at click time, not a stored creator default
    assertFalse(app.UI_rollout.isStageableOperation(""));
    // Disjoint from isPickOperation()'s own set - a "Pick *" key is
    // never also stageable, since staging and tracking are two
    // different, mutually-exclusive interceptions in runSelectedItem().
    assertFalse(app.UI_rollout.isStageableOperation("pick degreemax"));
    assertFalse(app.UI_rollout.isStageableOperation("pick seed/material"));
  }

  @Test
  void isStageableOperation_trueForTheSuperOBJPresets () {
    // Octahedron/Sphere/Cylinder/Cushion (plus Box, already covered by
    // the broader-batch test above) used to be excluded here because
    // their own UI_setTo_Create_*() functions stamp fixed
    // superellipsoid powers on arm, clobbering anything staged -
    // stageOperation()/handleStagedOperationButtonClick() now seed and
    // preserve those edits instead (see uiSetTo.pde's
    // armCreateSuperOBJ()), so all 4 are genuinely stageable.
    assertTrue(app.UI_rollout.isStageableOperation("octahedron"));
    assertTrue(app.UI_rollout.isStageableOperation("sphere"));
    assertTrue(app.UI_rollout.isStageableOperation("cylinder"));
    assertTrue(app.UI_rollout.isStageableOperation("cushion"));
  }

  @Test
  void stageOperation_seedsSuperellipsoidPowers_toEachPresetsOwnStartingShape () {
    // Mirrors UiSetToCreateTest's own assertions for the real
    // UI_setTo_Create_Octahedron()/Sphere()/Cylinder()/Cushion()/Box()
    // functions - stageOperation() seeds the same values WITHOUT
    // arming the tool (CreateObject is left alone here), since arming
    // only happens on confirm.
    app.User3D.creatorSuperellipsoidPowerX = -999;
    app.User3D.creatorSuperellipsoidPowerY = -999;
    app.User3D.creatorSuperellipsoidPowerZ = -999;
    app.UI_rollout.stageOperation("octahedron", "Octahedron");
    assertEquals(1f, app.User3D.creatorSuperellipsoidPowerX, 0.0001f);
    assertEquals(1f, app.User3D.creatorSuperellipsoidPowerY, 0.0001f);
    assertEquals(1f, app.User3D.creatorSuperellipsoidPowerZ, 0.0001f);

    app.UI_rollout.stageOperation("sphere", "Sphere");
    assertEquals(2f, app.User3D.creatorSuperellipsoidPowerX, 0.0001f);
    assertEquals(2f, app.User3D.creatorSuperellipsoidPowerY, 0.0001f);
    assertEquals(2f, app.User3D.creatorSuperellipsoidPowerZ, 0.0001f);

    app.UI_rollout.stageOperation("cylinder", "Cylinder");
    assertEquals(2f, app.User3D.creatorSuperellipsoidPowerX, 0.0001f);
    assertEquals(2f, app.User3D.creatorSuperellipsoidPowerY, 0.0001f);
    assertEquals(app.CubePower, app.User3D.creatorSuperellipsoidPowerZ, 0.0001f);

    app.UI_rollout.stageOperation("cushion", "Cushion");
    assertEquals(app.CubePower, app.User3D.creatorSuperellipsoidPowerX, 0.0001f);
    assertEquals(app.CubePower, app.User3D.creatorSuperellipsoidPowerY, 0.0001f);
    assertEquals(2f, app.User3D.creatorSuperellipsoidPowerZ, 0.0001f);

    app.UI_rollout.stageOperation("box", "Box");
    assertEquals(app.CubePower, app.User3D.creatorSuperellipsoidPowerX, 0.0001f);
    assertEquals(app.CubePower, app.User3D.creatorSuperellipsoidPowerY, 0.0001f);
    assertEquals(app.CubePower, app.User3D.creatorSuperellipsoidPowerZ, 0.0001f);
  }

  @Test
  void stageOperation_forANonSuperOBJKey_leavesSuperellipsoidPowersAlone () {
    app.User3D.creatorSuperellipsoidPowerX = 42;
    app.UI_rollout.stageOperation("1d-tree", "1D-Tree");
    assertEquals(42f, app.User3D.creatorSuperellipsoidPowerX, 0.0001f);
  }

  @Test
  void handleStagedOperationButtonClick_forOctahedron_armsWithoutReStampingEditedPowers () {
    // The whole point of this batch: stage Octahedron, edit the powers
    // away from its (1,1,1) preset, confirm, and see those edits
    // survive instead of being clobbered by a re-run of the full
    // UI_setTo_Create_Octahedron() action.
    app.allActions = new java.util.HashMap<>();
    boolean[] ranFullAction = {false};
    app.allActions.put("octahedron", (args) -> {
      ranFullAction[0] = true;
      app.UI_setTo_Create_Octahedron(); // would re-stamp (1,1,1) if this ran
    });

    app.UI_rollout.stageOperation("octahedron", "Octahedron");

    // Simulate the user editing the staged fields away from the
    // freshly-seeded (1,1,1) preset.
    app.User3D.creatorSuperellipsoidPowerX = 1.7f;
    app.User3D.creatorSuperellipsoidPowerY = 1.3f;
    app.User3D.creatorSuperellipsoidPowerZ = 0.9f;

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.stagedOperationButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));
    app.UI_rollout.editActive = false;

    app.UI_rollout.handleStagedOperationButtonClick();

    assertFalse(ranFullAction[0]); // the registered action itself never ran
    assertEquals(app.CREATE.SuperOBJ, app.CreateObject); // but the tool is armed all the same
    assertEquals(1.7f, app.User3D.creatorSuperellipsoidPowerX, 0.0001f);
    assertEquals(1.3f, app.User3D.creatorSuperellipsoidPowerY, 0.0001f);
    assertEquals(0.9f, app.User3D.creatorSuperellipsoidPowerZ, 0.0001f);
    assertNull(app.UI_rollout.stagedOperationLabel);
    assertNull(app.UI_rollout.stagedOperationActionKey);
  }

  @Test
  void handleStagedOperationButtonClick_forARegularStagedOperation_runsTheRegisteredAction () {
    // The "else" branch of the SuperOBJ special-case above - everything
    // staged that ISN'T one of the 5 SuperOBJ presets still goes
    // through the registered action itself, same as it always did
    // before that special case existed.
    boolean[] ran = {false};
    app.allActions = new java.util.HashMap<>();
    app.allActions.put("assign model1dsprops", (args) -> ran[0] = true);

    app.UI_rollout.stageOperation("assign model1dsprops", "Assign Model1DsProps");

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.stagedOperationButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));
    app.UI_rollout.editActive = false;

    app.UI_rollout.handleStagedOperationButtonClick();

    assertTrue(ran[0]);
    assertNull(app.UI_rollout.stagedOperationLabel);
    assertNull(app.UI_rollout.stagedOperationActionKey);
    assertEquals(-1, app.X_clicked); // click consumed
    assertEquals(-1, app.Y_clicked);
  }

  @Test
  void handleStagedOperationButtonClick_outsideTheButton_doesNothing () {
    boolean[] ran = {false};
    app.allActions = new java.util.HashMap<>();
    app.allActions.put("assign model1dsprops", (args) -> ran[0] = true);

    app.UI_rollout.stageOperation("assign model1dsprops", "Assign Model1DsProps");

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.stagedOperationButtonBounds();
    int clickedX = (int) (b[0] - 100); // well to the left of the button
    app.X_clicked = clickedX;
    app.Y_clicked = (int) b[2];
    app.UI_rollout.editActive = false;

    app.UI_rollout.handleStagedOperationButtonClick();

    assertFalse(ran[0]);
    assertEquals("Assign Model1DsProps", app.UI_rollout.stagedOperationLabel); // still staged
    assertEquals(clickedX, app.X_clicked); // click NOT consumed
  }

  @Test
  void handleStagedOperationButtonClick_whileEditingASpinner_doesNothing () {
    boolean[] ran = {false};
    app.allActions = new java.util.HashMap<>();
    app.allActions.put("assign model1dsprops", (args) -> ran[0] = true);

    app.UI_rollout.stageOperation("assign model1dsprops", "Assign Model1DsProps");
    app.UI_rollout.editActive = true;

    setExplicitRolloutBounds();
    float[] b = app.UI_rollout.stagedOperationButtonBounds();
    app.X_clicked = (int) (0.5f * (b[0] + b[1]));
    app.Y_clicked = (int) (0.5f * (b[2] + b[3]));

    app.UI_rollout.handleStagedOperationButtonClick();

    assertFalse(ran[0]);
    assertEquals("Assign Model1DsProps", app.UI_rollout.stagedOperationLabel); // still staged
  }

  @Test
  void handleStagedOperationButtonClick_whenNothingIsStaged_doesNothing () {
    app.UI_rollout.stagedOperationLabel = null;
    app.UI_rollout.stagedOperationActionKey = null;
    app.UI_rollout.editActive = false;

    // No exception, no button-bounds math run against a null key.
    app.UI_rollout.handleStagedOperationButtonClick();

    assertNull(app.UI_rollout.stagedOperationLabel);
  }

  @Test
  void isStageableOperation_trueForTheBroaderCreateAndModifyBatch () {
    String[] keys = {
      "box", "pyramid", "plane", "surface",
      "icosahedron", "tetrahedron", "dodecahedron",
      "house1", "house2", "house3",
      "polyline", "spline",
      "cone", "polygon", "crown", "extrude", "arc",
      "person", "2d-tree",
      "assign seed/material", "assign tessellation", "assign layer", "assign visibility",
      "assign degreemax", "assign trunksize", "assign leafsize",
      "torus", "dome surface", "egg-crate surface", "saddle surface", "monkey saddle",
      "scherk's surface", "tetra wave surface", "tetra sphere", "grid sphere",
      "seashell", "hyperbolic disc", "paraboloid dome", "hyperboloid of revolution",
      "catenoid", "tractricoid", "dini's surface", "helicoid", "conoid"
    };
    for (String key : keys) {
      assertTrue(app.UI_rollout.isStageableOperation(key), key + " should be stageable");
    }
  }

  @Test
  void isStageableOperation_falseForParametricTypeIndexItself () {
    // Sanity check against the one wrong turn this family invites: the
    // menu ITEMS ("Torus", "Dome Surface", ...) are stageable, but a
    // bare parametric type index is not itself a menu item or action
    // key, so it must never accidentally match.
    assertFalse(app.UI_rollout.isStageableOperation("parametric"));
    assertFalse(app.UI_rollout.isStageableOperation("f(x,y)"));
  }

  @Test
  void stageOperation_setsBothFieldsAndRevises () {
    app.UI_rollout.update = false;
    app.UI_rollout.stageOperation("assign model1dsprops", "Assign Model1DsProps");

    assertEquals("assign model1dsprops", app.UI_rollout.stagedOperationActionKey);
    assertEquals("Assign Model1DsProps", app.UI_rollout.stagedOperationLabel);
    assertTrue(app.UI_rollout.update);
  }

  @Test
  void stagedOperationButtonBounds_sitsRightBelowTheShrunkContentArea () {
    app.UI_rollout.view_S = 1;
    app.UI_rollout.cX = 100;
    app.UI_rollout.dX = 300;
    app.UI_rollout.rolloutContentBottomY = 200; // already shrunk, same as draw()'s own gate does before this is ever read

    float[] b = app.UI_rollout.stagedOperationButtonBounds();

    assertEquals(105f, b[0], 0.01f); // x1: cX + 5*view_S
    assertEquals(395f, b[1], 0.01f); // x2: cX + dX - 5*view_S
    assertEquals(203f, b[2], 0.01f); // y1: rolloutContentBottomY + 3*view_S
    assertEquals(227f, b[3], 0.01f); // y2: stripBottom (230) - 3*view_S
  }

  // ================= Properties > Defaults: tracked Pick operations =======
  // "Pick *" has nothing to stage before running (unlike
  // isStageableOperation()'s set) - UI_menuBar.runSelectedItem() runs
  // the real action immediately and only additionally calls
  // trackPickOperation() so this tab knows to watch for the result.
  // The one rule under test throughout this section: the picked field
  // is shown only AFTER notePickCompleted() reports a matching pick,
  // never before.

  @Test
  void isPickOperation_trueForExactlyTheEightMenuItems () {
    String[] keys = {
      "pick seed/material", "pick tessellation", "pick layer", "pick visibility",
      "pick degreemax", "pick trunksize", "pick leafsize", "pick model1dsprops"
    };
    for (String key : keys) {
      assertTrue(app.UI_rollout.isPickOperation(key), key + " should be a pick operation");
    }
  }

  @Test
  void isPickOperation_falseForItemsWithNoMenuEntryOfTheirOwn () {
    // Same reasoning as isStageableOperation()'s own equivalent check:
    // these exist as actions (actions.pde) but aren't reachable from
    // any menu item, so there's nothing for runSelectedItem() to ever
    // intercept under these keys.
    assertFalse(app.UI_rollout.isPickOperation("pick weight"));
    assertFalse(app.UI_rollout.isPickOperation("pick branchtilt"));
    assertFalse(app.UI_rollout.isPickOperation("pick branchtwist"));
    assertFalse(app.UI_rollout.isPickOperation("pick branchratio"));
    assertFalse(app.UI_rollout.isPickOperation("pick treebase"));
    assertFalse(app.UI_rollout.isPickOperation("pick pivot"));
    // And sanity checks that this is a disjoint set from the "Assign
    // *"/Create keys isStageableOperation() owns.
    assertFalse(app.UI_rollout.isPickOperation("assign seed/material"));
    assertFalse(app.UI_rollout.isPickOperation("box"));
    assertFalse(app.UI_rollout.isPickOperation(""));
  }

  @Test
  void trackPickOperation_setsTheKeyButNotYetHasHappened_andClearsAnyStagedOperation () {
    app.UI_rollout.stageOperation("box", "Box"); // something staged beforehand

    app.UI_rollout.update = false;
    app.UI_rollout.trackPickOperation("pick degreemax", "Pick DegreeMax");

    assertEquals("pick degreemax", app.UI_rollout.trackedPickActionKey);
    assertFalse(app.UI_rollout.trackedPickHasHappened); // nothing picked yet
    assertTrue(app.UI_rollout.update);

    // Arming a Pick re-arms away from whatever was staged.
    assertNull(app.UI_rollout.stagedOperationLabel);
    assertNull(app.UI_rollout.stagedOperationActionKey);
  }

  @Test
  void stageOperation_clearsAnyTrackedPickOperation () {
    app.UI_rollout.trackPickOperation("pick degreemax", "Pick DegreeMax");

    app.UI_rollout.stageOperation("box", "Box");

    assertNull(app.UI_rollout.trackedPickActionKey);
    assertFalse(app.UI_rollout.trackedPickHasHappened);
  }

  @Test
  void notePickCompleted_onlyFlipsHasHappened_whenTheKeyMatchesWhatIsTracked () {
    app.UI_rollout.trackPickOperation("pick degreemax", "Pick DegreeMax");

    app.UI_rollout.notePickCompleted("pick trunksize"); // an unrelated pick
    assertFalse(app.UI_rollout.trackedPickHasHappened);

    app.UI_rollout.update = false;
    app.UI_rollout.notePickCompleted("pick degreemax"); // the one actually tracked
    assertTrue(app.UI_rollout.trackedPickHasHappened);
    assertTrue(app.UI_rollout.update);
  }

  @Test
  void notePickCompleted_doesNothing_whenNothingIsTracked () {
    app.UI_rollout.trackedPickActionKey = null;
    app.UI_rollout.trackedPickHasHappened = false;

    app.UI_rollout.notePickCompleted("pick degreemax");

    assertFalse(app.UI_rollout.trackedPickHasHappened);
  }
}
