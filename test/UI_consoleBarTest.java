import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.util.ArrayList;
import java.util.Arrays;

// draw() touches live rendering state (fill(), text(), ...) and isn't
// unit-testable as-is (see test/README.md) - not covered here. What's
// covered instead: dispatchEditKey() (the coded Up/Down/Left/Right and
// uncoded Backspace/Delete branches, shared by keyPressed() and the
// held-key repeat) and the processHeldKey()/keyReleased() bookkeeping
// around it.
class UI_consoleBarTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= dispatchEditKey - cursor movement ========================

  @Test
  void dispatchEditKey_leftMovesCursorLeftWhenNotAtStart () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 2;
    app.UI_consoleBar.dispatchEditKey(true, app.LEFT, (char) 0);
    assertEquals(1, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_leftDoesNothingAtStart () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 0;
    app.UI_consoleBar.dispatchEditKey(true, app.LEFT, (char) 0);
    assertEquals(0, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_rightMovesCursorRightWhenNotAtEnd () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 1;
    app.UI_consoleBar.dispatchEditKey(true, app.RIGHT, (char) 0);
    assertEquals(2, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_rightDoesNothingAtEnd () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 3;
    app.UI_consoleBar.dispatchEditKey(true, app.RIGHT, (char) 0);
    assertEquals(3, app.UI_consoleBar.editCursor);
  }

  // Home/End are covered against BOTH keyCode namespaces dispatchEditKey()
  // itself handles (its own comment there, uiConsoleBar.pde) -
  // com.jogamp.newt.event.KeyEvent's, what this sketch's own always-P2D
  // renderer actually delivers at runtime (2/3, NOT the more familiar AWT
  // 36/35 - a real, confirmed P2D/P3D quirk, not a hypothetical), and
  // java.awt.event.KeyEvent's, kept as a defensive fallback. Both need
  // their own test: they're genuinely different int values reaching the
  // same case body, so a test against only one namespace could never
  // catch the other's case label going missing or silently drifting to
  // the wrong keyCode.
  //
  // The NEWT side is asserted here as a plain int literal, NOT
  // com.jogamp.newt.event.KeyEvent.VK_HOME/VK_END themselves - unlike the
  // app itself (built through Processing's own --build, which does put
  // the JOGL jars backing P2D/P3D on its classpath), test/run_tests.sh
  // compiles this file with plain javac against just core.jar - no JOGL
  // on that classpath at all - so referencing that class here, even only
  // to read a constant, fails this suite's own build with "package
  // com.jogamp.newt.event does not exist". The production code's own
  // comment (uiConsoleBar.pde) is the source of truth for where 2/3
  // actually come from; NEWT_VK_HOME/NEWT_VK_END below just name them for
  // readability here.

  static final int NEWT_VK_HOME = 2;
  static final int NEWT_VK_END = 3;

  @Test
  void dispatchEditKey_homeMovesCursorToTheStartOfTheLine_newtCode () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 2;
    app.UI_consoleBar.dispatchEditKey(true, NEWT_VK_HOME, (char) 0);
    assertEquals(0, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_homeMovesCursorToTheStartOfTheLine_awtCode () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 2;
    app.UI_consoleBar.dispatchEditKey(true, java.awt.event.KeyEvent.VK_HOME, (char) 0);
    assertEquals(0, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_homeDoesNothingAlreadyAtTheStart () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 0;
    app.UI_consoleBar.dispatchEditKey(true, NEWT_VK_HOME, (char) 0);
    assertEquals(0, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_endMovesCursorToTheEndOfTheLine_newtCode () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 1;
    app.UI_consoleBar.dispatchEditKey(true, NEWT_VK_END, (char) 0);
    assertEquals(3, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_endMovesCursorToTheEndOfTheLine_awtCode () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 1;
    app.UI_consoleBar.dispatchEditKey(true, java.awt.event.KeyEvent.VK_END, (char) 0);
    assertEquals(3, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_endDoesNothingAlreadyAtTheEnd () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 3;
    app.UI_consoleBar.dispatchEditKey(true, NEWT_VK_END, (char) 0);
    assertEquals(3, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_newtAndAwtHomeEndCodesAreGenuinelyDifferentNumbers () {
    // Guards the whole premise above: if a future JOGL/AWT version ever
    // made these equal, half of the dual-case-label coverage would
    // silently become redundant rather than meaningful - this fails
    // loudly instead.
    assertNotEquals(NEWT_VK_HOME, java.awt.event.KeyEvent.VK_HOME);
    assertNotEquals(NEWT_VK_END, java.awt.event.KeyEvent.VK_END);
  }

  // ================= dispatchEditKey - command history cycling ================

  @Test
  void dispatchEditKey_upStepsBackThroughCommandHistory () {
    app.UI_consoleBar.allCommands = new ArrayList<String>(Arrays.asList("Command Input:", "first", "second", ""));
    app.UI_consoleBar.cycleCursor = 3;
    app.UI_consoleBar.editText = "";

    app.UI_consoleBar.dispatchEditKey(true, app.UP, (char) 0);

    assertEquals(2, app.UI_consoleBar.cycleCursor);
    assertEquals("second", app.UI_consoleBar.editText);
    assertEquals("second".length(), app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_upDoesNothingAtTheOldestCommand () {
    app.UI_consoleBar.allCommands = new ArrayList<String>(Arrays.asList("Command Input:", "first", ""));
    app.UI_consoleBar.cycleCursor = 0;
    app.UI_consoleBar.editText = "";

    app.UI_consoleBar.dispatchEditKey(true, app.UP, (char) 0);

    assertEquals(0, app.UI_consoleBar.cycleCursor);
    assertEquals("", app.UI_consoleBar.editText);
  }

  @Test
  void dispatchEditKey_downStepsForwardThroughCommandHistory () {
    app.UI_consoleBar.allCommands = new ArrayList<String>(Arrays.asList("Command Input:", "first", "second", ""));
    app.UI_consoleBar.cycleCursor = 1;
    app.UI_consoleBar.editText = "first";

    app.UI_consoleBar.dispatchEditKey(true, app.DOWN, (char) 0);

    assertEquals(2, app.UI_consoleBar.cycleCursor);
    assertEquals("second", app.UI_consoleBar.editText);
  }

  @Test
  void dispatchEditKey_downDoesNothingAtTheNewestCommand () {
    app.UI_consoleBar.allCommands = new ArrayList<String>(Arrays.asList("Command Input:", "first", ""));
    app.UI_consoleBar.cycleCursor = app.UI_consoleBar.allCommands.size() - 1;
    app.UI_consoleBar.editText = "typing...";

    app.UI_consoleBar.dispatchEditKey(true, app.DOWN, (char) 0);

    assertEquals(app.UI_consoleBar.allCommands.size() - 1, app.UI_consoleBar.cycleCursor);
    assertEquals("typing...", app.UI_consoleBar.editText);
  }

  // ================= dispatchEditKey - Backspace / Delete =====================

  @Test
  void dispatchEditKey_backspaceRemovesCharacterBeforeCursor () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 2;
    app.UI_consoleBar.dispatchEditKey(false, 0, app.BACKSPACE);
    assertEquals("ac", app.UI_consoleBar.editText);
    assertEquals(1, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_backspaceDoesNothingAtStart () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 0;
    app.UI_consoleBar.dispatchEditKey(false, 0, app.BACKSPACE);
    assertEquals("abc", app.UI_consoleBar.editText);
  }

  @Test
  void dispatchEditKey_deleteRemovesCharacterAfterCursor () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 1;
    app.UI_consoleBar.dispatchEditKey(false, 0, app.DELETE);
    assertEquals("ac", app.UI_consoleBar.editText);
    assertEquals(1, app.UI_consoleBar.editCursor);
  }

  @Test
  void dispatchEditKey_deleteDoesNothingAtEnd () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 3;
    app.UI_consoleBar.dispatchEditKey(false, 0, app.DELETE);
    assertEquals("abc", app.UI_consoleBar.editText);
  }

  // ================= keyReleased / processHeldKey ==============================

  @Test
  void processHeldKey_doesNotFireBeforeTheInitialDelayElapses () {
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = true;
    app.UI_consoleBar.navKeyCode = app.LEFT;
    app.UI_consoleBar.navKeyFrameCounter = 0;
    app.UI_consoleBar.navKeyRepeating = false;
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 2;

    for (int i = 0; i < app.UI_consoleBar.NAV_KEY_INITIAL_DELAY_FRAMES - 1; i++) {
      app.UI_consoleBar.processHeldKey();
    }
    assertEquals(2, app.UI_consoleBar.editCursor);

    app.UI_consoleBar.processHeldKey(); // the delay-th call - now it fires
    assertEquals(1, app.UI_consoleBar.editCursor);
    assertTrue(app.UI_consoleBar.navKeyRepeating);
  }

  @Test
  void processHeldKey_repeatsEveryFrameAfterTheInitialDelay () {
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = true;
    app.UI_consoleBar.navKeyCode = app.LEFT;
    app.UI_consoleBar.navKeyFrameCounter = app.UI_consoleBar.NAV_KEY_INITIAL_DELAY_FRAMES - 1;
    app.UI_consoleBar.navKeyRepeating = false;
    app.UI_consoleBar.editText = "abcde";
    app.UI_consoleBar.editCursor = 4;

    app.UI_consoleBar.processHeldKey(); // crosses the initial delay - fires
    assertEquals(3, app.UI_consoleBar.editCursor);

    app.UI_consoleBar.processHeldKey(); // NAV_KEY_REPEAT_FRAMES == 1 - fires again immediately
    assertEquals(2, app.UI_consoleBar.editCursor);
  }

  @Test
  void processHeldKey_doesNothingWhenNotHeld () {
    app.UI_consoleBar.navKeyHeld = false;
    app.UI_consoleBar.navKeyCoded = false;
    app.UI_consoleBar.navKeyChar = app.BACKSPACE;
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 2;

    app.UI_consoleBar.processHeldKey();

    assertEquals("abc", app.UI_consoleBar.editText); // unchanged - not held
  }

  @Test
  void keyReleased_clearsNavKeyHeldOnlyWhenTheSameCodedKeyComesBackUp () {
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = true;
    app.UI_consoleBar.navKeyCode = app.LEFT;

    app.key = (char) app.CODED;
    app.keyCode = app.RIGHT; // a DIFFERENT key releasing
    app.UI_consoleBar.keyReleased();
    assertTrue(app.UI_consoleBar.navKeyHeld);

    app.keyCode = app.LEFT; // the actual held key releasing
    app.UI_consoleBar.keyReleased();
    assertFalse(app.UI_consoleBar.navKeyHeld);
  }

  @Test
  void keyReleased_clearsNavKeyHeldOnlyWhenTheSameUncodedKeyComesBackUp () {
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = false;
    app.UI_consoleBar.navKeyChar = app.BACKSPACE;

    app.key = app.DELETE; // a DIFFERENT key releasing
    app.UI_consoleBar.keyReleased();
    assertTrue(app.UI_consoleBar.navKeyHeld);

    app.key = app.BACKSPACE; // the actual held key releasing
    app.UI_consoleBar.keyReleased();
    assertFalse(app.UI_consoleBar.navKeyHeld);
  }

  @Test
  void keyReleased_ignoresAnUncodedKeyReleaseWhileACodedKeyIsHeld () {
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = true;
    app.UI_consoleBar.navKeyCode = app.LEFT;

    app.key = 'a'; // an uncoded key, while a coded arrow key is held
    app.UI_consoleBar.keyReleased();
    assertTrue(app.UI_consoleBar.navKeyHeld);
  }

  @Test
  void keyReleased_ignoresACodedKeyReleaseWhileAnUncodedKeyIsHeld () {
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = false;
    app.UI_consoleBar.navKeyChar = app.BACKSPACE;

    app.key = (char) app.CODED;
    app.keyCode = app.LEFT; // a coded key, while an uncoded Backspace is held
    app.UI_consoleBar.keyReleased();
    assertTrue(app.UI_consoleBar.navKeyHeld);
  }

  // ================= dispatchEditKey - command history, extra cases ============

  @Test
  void dispatchEditKey_upPreservesInProgressTextWhenLeavingTheLiveSlot () {
    app.UI_consoleBar.allCommands = new ArrayList<String>(Arrays.asList("Command Input:", "first", ""));
    app.UI_consoleBar.cycleCursor = 2; // the live, not-yet-run slot
    app.UI_consoleBar.editText = "draft";

    app.UI_consoleBar.dispatchEditKey(true, app.UP, (char) 0);

    assertEquals("draft", app.UI_consoleBar.allCommands.get(2)); // the in-progress text was saved first
    assertEquals("first", app.UI_consoleBar.editText);
  }

  // ================= boundary repeat regression =================================

  @Test
  void processHeldKey_repeatingLeftPastTheStartStaysClampedAndDoesNotThrow () {
    app.UI_consoleBar.editText = "abc";
    app.UI_consoleBar.editCursor = 0;
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = true;
    app.UI_consoleBar.navKeyCode = app.LEFT;
    app.UI_consoleBar.navKeyFrameCounter = 0;
    app.UI_consoleBar.navKeyRepeating = false;

    assertDoesNotThrow(() -> {
      for (int i = 0; i < 50; i++) app.UI_consoleBar.processHeldKey();
    });
    assertEquals(0, app.UI_consoleBar.editCursor);
    assertEquals("abc", app.UI_consoleBar.editText);
  }

  @Test
  void processHeldKey_repeatingBackspacePastTheStartStaysClampedAndDoesNotThrow () {
    app.UI_consoleBar.editText = "a";
    app.UI_consoleBar.editCursor = 0; // nothing before the cursor to delete
    app.UI_consoleBar.navKeyHeld = true;
    app.UI_consoleBar.navKeyCoded = false;
    app.UI_consoleBar.navKeyChar = app.BACKSPACE;
    app.UI_consoleBar.navKeyFrameCounter = 0;
    app.UI_consoleBar.navKeyRepeating = false;

    assertDoesNotThrow(() -> {
      for (int i = 0; i < 50; i++) app.UI_consoleBar.processHeldKey();
    });
    assertEquals("a", app.UI_consoleBar.editText); // untouched, never went negative
    assertEquals(0, app.UI_consoleBar.editCursor);
  }

  // ================= pasteLines (Ctrl+V): queues all but the live last line =====
  // Pulled out of keyPressed's own real-clipboard branch (getClipboardText()
  // hits the live system clipboard, not unit-testable as-is) precisely so
  // this - the actual bug fixed here - can be tested directly: pasting a
  // multi-section .svs file used to run each line synchronously, in that
  // one keyPressed() call, via runCurrentCommand() - which silently
  // discarded every section but the last (each later section's camera/
  // REC.png state overwrote the previous one's before a draw() frame ever
  // got a chance to render and save it). pasteLines queues instead (see
  // pendingScriptLines in runScript.pde), the same as RUN.SCRIPT and
  // RUN=<file>.

  @Test
  void pasteLines_aSingleLine_justInsertsItAtTheCursor_queuesNothing () {
    app.UI_consoleBar.editText = "ab";
    app.UI_consoleBar.editCursor = 1;

    app.UI_consoleBar.pasteLines(new String[]{"XY"});

    assertEquals("aXYb", app.UI_consoleBar.editText);
    assertEquals(3, app.UI_consoleBar.editCursor);
    assertTrue(app.pendingScriptLines.isEmpty());
  }

  @Test
  void pasteLines_mergesTheFirstLineAtTheCursor_beforeQueuingIt () {
    app.UI_consoleBar.editText = "ab";
    app.UI_consoleBar.editCursor = 1;

    app.UI_consoleBar.pasteLines(new String[]{"XY", "second"});

    assertEquals(java.util.List.of("aXYb"), app.pendingScriptLines);
    // the last line is left live, not queued:
    assertEquals("second", app.UI_consoleBar.editText);
    assertEquals(0, app.UI_consoleBar.editCursor);
  }

  @Test
  void pasteLines_queuesEveryLineExceptTheLast_leavesTheLastLineLiveForEditing () {
    app.UI_consoleBar.pasteLines(new String[]{"Top", "REC.png top", "=======", "Front"});

    assertEquals(
      java.util.List.of("Top", "REC.png top", "======="),
      app.pendingScriptLines
    );
    assertEquals("Front", app.UI_consoleBar.editText);
    assertEquals(0, app.UI_consoleBar.editCursor);
  }

  @Test
  void pasteLines_echoesEveryQueuedLine_intoTheConsoleHistory () {
    app.UI_consoleBar.pasteLines(new String[]{"one", "two", "three"});

    assertEquals(
      java.util.List.of("Command Input:", "one", "two", ""),
      app.UI_consoleBar.allCommands
    );
    assertEquals("three", app.UI_consoleBar.editText);
  }

  @Test
  void pasteLines_ofAFullMultiSectionScript_runsOneSectionPerSimulatedFrame () {
    // The exact scenario this fix is for: pasting a whole .svs-style
    // script straight into the console, ending with a trailing blank
    // line (as a real multi-line paste from a file normally would).
    app.allActions = new java.util.HashMap<>(); // fresh app never runs build_allActions() itself
    float defaultLatitude = ((float) app.STATION.getLatitude()); // STATION starts at a real default city, not 0,0

    app.UI_consoleBar.pasteLines(new String[]{
      "SETLAT 10", "=======", "SETLAT 20", "=======", "SETLAT 30", ""
    });

    assertEquals(defaultLatitude, app.STATION.getLatitude(), 0.001f); // nothing run yet

    app.runPendingScriptLines(); // "frame" 1
    assertEquals(10f, app.STATION.getLatitude(), 0.001f);

    app.runPendingScriptLines(); // "frame" 2
    assertEquals(20f, app.STATION.getLatitude(), 0.001f);

    app.runPendingScriptLines(); // "frame" 3
    assertEquals(30f, app.STATION.getLatitude(), 0.001f);
  }
}
