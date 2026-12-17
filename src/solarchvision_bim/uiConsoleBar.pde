class UI_consoleBar {

  final static String CLASS_STAMP = "uiConsoleBar";

  boolean update = true;

  int cycleCursor = 0;
  int editCursor = 0;
  String editText = "";

  // Ghost-text completion (optional): the REMAINDER of the shortest
  // registered command name (updateFolders.pde's commandDescriptions -
  // same source the menu/toolbar hover hints already use) that starts
  // with editText, case-insensitively - i.e. what would need to be
  // appended to editText to complete it, not the full name. Null/empty
  // whenever there's nothing to suggest. Recomputed by
  // computeGhostSuggestion() at the end of every dispatchEditKey() call,
  // so it's always in step with the current editText/editCursor by the
  // time draw() or a Tab press next looks at it - never cleared
  // separately on exiting typing mode, because both draw() (gated on
  // typeUserCommand==1) and acceptGhostSuggestionIfAny() (checks
  // typeUserCommand itself) already refuse to show or accept a stale
  // value while idle.
  String ghostSuggestionRemainder = null;

  // Recomputes ghostSuggestionRemainder for the current editText/
  // editCursor. Only suggests completing the word being typed from the
  // very start of the line - this app's commands are always typed as
  // the first token, and only while the cursor sits at the very end of
  // what's been typed (mid-line ghost text - as if the "rest" still
  // followed contiguously after an edit elsewhere in the line - would
  // misrepresent what Tab is about to insert). Picks the SHORTEST
  // matching registered name (the user's own call for breaking a tie
  // like ROTATE vs. ROTATEX/ROTATEY/ROTATEZ) that is strictly longer
  // than editText - an exact full match needs no suggestion. Silent
  // (null) if commandDescriptions never loaded, same policy as every
  // other commandDescriptions lookup in this codebase.
  void computeGhostSuggestion () {
    this.ghostSuggestionRemainder = null;

    if (commandDescriptions == null) return;
    if (this.editText.equals("")) return;
    if (this.editCursor != this.editText.length()) return;

    String typedLower = this.editText.toLowerCase();
    String bestMatch = null;

    for (Object keyObj : commandDescriptions.keys()) {
      String candidate = keyObj.toString();
      if (
        (candidate.length() > typedLower.length()) &&
        candidate.toLowerCase().startsWith(typedLower) &&
        ((bestMatch == null) || (candidate.length() < bestMatch.length()))
      ) {
        bestMatch = candidate;
      }
    }

    if (bestMatch != null) {
      this.ghostSuggestionRemainder = bestMatch.substring(this.editText.length());
    }
  }

  // Accepts the current ghost suggestion, if there is one, into
  // editText - called from solarchvision_bim.pde's own Tab handling,
  // BEFORE its existing "toggle typeUserCommand" behavior, so Tab only
  // takes over for completion while there's actually something to
  // complete; every other Tab press (opening/closing the command bar
  // when nothing's suggested) is untouched. Returns false (nothing
  // accepted - caller falls through to its own existing behavior)
  // whenever typing isn't even active (typeUserCommand != 1, checked
  // here rather than by clearing ghostSuggestionRemainder on every exit
  // path, of which there are several - extraCommands.pde, mouseClicked.pde,
  // and solarchvision_bim.pde's own Esc handling) or there's nothing to
  // accept.
  boolean acceptGhostSuggestionIfAny () {
    if (typeUserCommand != 1) return false;
    if (this.ghostSuggestionRemainder == null || this.ghostSuggestionRemainder.equals("")) return false;

    this.editText += this.ghostSuggestionRemainder;
    this.editCursor = this.editText.length();
    this.ghostSuggestionRemainder = null;
    this.revise();
    return true;
  }

  ArrayList<String> allCommands = new ArrayList<String>(Arrays.asList("Command Input:", ""));

  void emptyCommands() {
    this.allCommands = new ArrayList<String>();
    this.allCommands.add("");
  }

  final int maxDisplayLines = 2;
  final float hOne = pixel_D / (maxDisplayLines + 1);

  void drawEmptyDirective () {
    // empty background
    this.drawDirective("", true);
  }

  // --- Horizontal auto-scroll for text too long to fit --------------------
  // Only engages once a given call's txt actually overflows the available
  // width - short text (the overwhelming common case) draws exactly as
  // before, with no motion and no state touched at all. Keeps its own
  // small bit of state (the text currently scrolling, and the frame its
  // scroll sequence began) so a newly-arrived piece of overflowing text
  // always starts fully visible at its own beginning, rather than picking
  // up mid-cycle from a shared global clock - which would make it look
  // glitchy rather than readable whenever you hover a new long hint partway
  // through some other, unrelated cycle. Pacing is pause - scroll once -
  // stop (not loop): a beat to read the visible start, one steady pass to
  // the end, then it holds there - once the whole text has scrolled past,
  // continued motion would just be distracting, and moving off the control
  // and back onto it (or onto a different one) re-triggers a fresh cycle.
  //
  // Needs one more thing from its caller, though: this draw only ever
  // runs on frames something ELSE already revise()s the panel it's
  // drawn from (e.g. UI_rollout.draw() only runs when UI_rollout.update
  // is set - see applyRolloutUpdate.pde - and plain mouse hover never
  // sets it, confirmed against mouseMoved.pde, which only ever revises
  // UI_menuBar). Left alone, a scroll in progress would freeze the
  // instant nothing else happens to trigger a redraw - looking broken,
  // not paused. isScrollAnimating(), below, tells a caller whether THIS
  // call is still mid-pause-or-scroll (not yet holding at the end) right
  // after drawDirective() returns, so it can re-revise() its own panel
  // for exactly as long as that's true - see showOrClearSpinnerHelpHint()
  // (uiRollout.pde) for where that's actually done. Bounded: only while
  // a genuinely overflowing hint is actively animating, never forever,
  // and never for text that already fits.
  String scrollingText = null;
  int scrollStartFrame = 0;
  boolean scrollStillAnimating = false;
  static final int SCROLL_START_PAUSE_FRAMES = 24; // ~1s at this sketch's frameRate(24)
  // A whole-pixel step (not e.g. 1.5) so every drawn position stays an
  // exact integer while scrolling, same as it already is at rest (offset
  // always 0 there) - keeps the text pixel-crisp the entire time it's
  // moving, instead of antialiasing against a sub-pixel x each frame.
  static final float SCROLL_PIXELS_PER_FRAME = 2; // ~48px/s at frameRate(24)

  boolean isScrollAnimating () {
    return this.scrollStillAnimating;
  }

  void drawDirective (String txt, boolean b) {
    // g (the PGraphics context) is only non-null once setup()/size() has
    // actually run - never true in a headless JUnit test
    if (g == null) return;

    float x = 0;
    float y = pixel_A + pixel_B + 2 * pixel_H + pixel_C + pixel_D - hOne;

    noStroke();
    fill(0);
    rect(x, y, width, hOne + 1);

    if(b) { // blue for commands/actions
      fill(127, 127, 255);
    } else { // red for hint
      fill(255, 127, 127);
    }
    textAlign(LEFT, TOP);
    textSize(1.15 * MessageSize);

    float textX = x + 0.5 * MessageSize;
    float textY = y + 0.25 * MessageSize;
    float availableWidth = width - textX;
    float fullWidth = textWidth(txt);

    if (fullWidth <= availableWidth) {
      // Fits - draw exactly as always, and forget any scroll in progress,
      // so a later, different piece of overflowing text starts its own
      // cycle fresh rather than inheriting this one's elapsed time.
      this.scrollingText = null;
      this.scrollStillAnimating = false;
      text(txt, textX, textY);
      return;
    }

    if (!txt.equals(this.scrollingText)) {
      this.scrollingText = txt;
      this.scrollStartFrame = frameCount;
    }

    float scrollDistance = fullWidth - availableWidth;
    int scrollFrames = ceil(scrollDistance / SCROLL_PIXELS_PER_FRAME);
    int elapsed = frameCount - this.scrollStartFrame;

    float offset;
    if (elapsed < SCROLL_START_PAUSE_FRAMES) {
      offset = 0; // initial pause, fully visible at its own start
      this.scrollStillAnimating = true;
    } else if (elapsed < SCROLL_START_PAUSE_FRAMES + scrollFrames) {
      offset = (elapsed - SCROLL_START_PAUSE_FRAMES) * SCROLL_PIXELS_PER_FRAME;
      this.scrollStillAnimating = true;
    } else {
      offset = scrollDistance; // holds showing the tail end - no loop
      this.scrollStillAnimating = false; // done - caller stops re-revising
    }

    // Clip to the hint row's own rect so the scrolled text never bleeds
    // into neighboring rows above/below it - same clip()/noClip() pattern
    // uiRollout.pde's own scrolling rollout-panel content already uses in
    // this exact P2D renderer.
    clip(x, y, width, hOne + 1);
    text(txt, textX - offset, textY);
    noClip();
  }

  void draw () {
    if (this.update) {

      this.updated();

      if (typeUserCommand == 1) {
        fill(0, 0, 63);
      }
      else {
        fill(127);
      }
      noStroke();
      rect(0, pixel_A + pixel_B + 2 * pixel_H + pixel_C, width, pixel_D - hOne);

      noStroke();

      textSize(1.15 * MessageSize);


      pushMatrix();
      translate(0, 0.625 * MessageSize + pixel_A + pixel_B + 2 * pixel_H + pixel_C);

      for (int q = 0; q < maxDisplayLines; q++) {

        int n = this.allCommands.size() + q - maxDisplayLines;

        if ((0 <= n) && (n < this.allCommands.size())) {

          textAlign(LEFT, CENTER);
          fill(255);

          float x = 0.5 * MessageSize;
          float y = q * 1.5 * MessageSize;

          String txt = n < this.allCommands.size() - 1 ? this.allCommands.get(n) : this.editText;
          if(typeUserCommand == 0) {
            text(txt, x, y);
          } else {
            String txt_1 = txt;
            String txt_2 = "";
            String txt_3 = "";
            if(n == this.allCommands.size() - 1) {
              // text with cursor
              if(this.editCursor < this.editText.length()) {
                txt_1 = txt.substring(0, this.editCursor);
                txt_3 = txt.substring(this.editCursor);
              }
              txt_2 = "|";
            }
            text(txt_1, x, y);
            if(!txt_2.equals("")) {
              float offset = textWidth(txt_1); // measure previous text
              fill(255, 0, 0);
              text(txt_2, offset + x, y);

              if(!txt_3.equals("")) {
                offset += textWidth(txt_2); // measure previous text
                fill(255);
                text(txt_3, offset + x, y);
              }
              else if (
                (n == this.allCommands.size() - 1) &&
                (this.ghostSuggestionRemainder != null) &&
                !this.ghostSuggestionRemainder.equals("")
              ) {
                // Ghost-text completion (computeGhostSuggestion(), above) -
                // only ever reaches here when txt_3 is empty, i.e. the
                // cursor sits at the very end of what's typed, same
                // condition computeGhostSuggestion() itself requires -
                // dimmed so it reads as a suggestion, not already-typed
                // text.
                offset += textWidth(txt_2); // measure previous text
                fill(160);
                text(this.ghostSuggestionRemainder, offset + x, y);
              }
            }
          }
        }
      }

      popMatrix();

      X_clicked = -1;
      Y_clicked = -1;
    }
  }

  void revise () {
    this.update = true;
  }
  void updated () {
    this.update = false;
  }

  boolean isCurrentCommandEmpty() {
    if(this.editText.equals("")) {
      // Note here we clear the message as side effect
      this.drawEmptyDirective();

      return true;
    }
    return false;
  }

  String runCurrentCommand() {
    // record command
    this.allCommands.set(this.allCommands.size() - 1, this.editText);
    // reset editText
    this.editText = "";
    this.editCursor = 0;
    this.cycleCursor = this.allCommands.size();
    // run last command
    String lastCommand = this.allCommands.get(this.allCommands.size() - 1);
    if(lastCommand.equals("")) UI_consoleBar.drawEmptyDirective();
    return runScriptLine(lastCommand);
  }

  // --- Continuous key-hold repeat (see viewport3D.pde) -----------------------
  // Processing does not forward OS key-repeat events while a key stays
  // held, so the arrow keys and Backspace/Delete are re-run once per
  // frame (from draw(), via processHeldKey()) for as long as they remain
  // held. Enter, Ctrl+V and printable character typing stay single-press.
  boolean navKeyHeld = false;
  boolean navKeyCoded = false;
  char navKeyChar = 0;
  int navKeyCode = 0;
  // Delay-then-repeat, like an OS key-repeat setting, at frameRate(24):
  // ~0.25s before the first repeat, then one step every frame (~24/s).
  static final int NAV_KEY_INITIAL_DELAY_FRAMES = 6;
  static final int NAV_KEY_REPEAT_FRAMES = 1;
  int navKeyFrameCounter = 0;
  boolean navKeyRepeating = false;

  // Pure decision logic for a Ctrl+V paste, pulled out of keyPressed's
  // own real-clipboard branch (getClipboardText() hits the live system
  // clipboard, not unit-testable as-is - see test/README.md's own note
  // on this pattern) so it can be tested directly against a plain
  // String[], the same as RUN.SCRIPT and RUN=<file> are. Every line up
  // to (not including) the last one is a complete command once the
  // first has merged with whatever was already at the cursor - queued
  // together (see pendingScriptLines in runScript.pde) rather than run
  // immediately, one at a time right here, so a "=" section divider
  // among them defers correctly to a later draw() frame instead of
  // every line running synchronously, back to back, in this one
  // keyPressed() call. Running each line immediately (the old
  // behavior, via runCurrentCommand()) is exactly what silently
  // discarded every section but the last whenever a multi-section .svs
  // file got pasted in: each later section's dispatch - also
  // synchronous, also right here - overwrote the previous one's
  // camera/REC.png state before a draw() frame ever got a chance to
  // render and save it. The echoed console history (allCommands) still
  // reflects every pasted line immediately, even though its command may
  // not actually run until a later frame. The last pasted line stays
  // live in the editor, exactly as before the fix - the user can keep
  // typing/editing it, or press Enter themselves (cursor at its start,
  // matching runCurrentCommand()'s own editCursor = 0 reset, which the
  // old per-line loop relied on here too).
  void pasteLines (String[] allLines) {
    if (allLines.length > 0) {
      this.editText =
      this.editText.substring(0, this.editCursor) + allLines[0] +
      this.editText.substring(this.editCursor);
      this.editCursor += allLines[0].length();
    }

    if (allLines.length > 1) {
      String[] toQueue = new String[allLines.length - 1];
      toQueue[0] = this.editText; // line 0, merged with the cursor above
      for (int i = 1; i < allLines.length - 1; i++) toQueue[i] = allLines[i];

      for (String queuedLine : toQueue) {
        this.allCommands.set(this.allCommands.size() - 1, queuedLine);
        this.allCommands.add("");
      }

      queuePendingScriptLines(toQueue);

      this.editText = allLines[allLines.length - 1];
      this.editCursor = 0;
    }
  }

  void keyPressed (KeyEvent e) {
    if (e.isControlDown() && (!e.isAltDown()) && (e.getKeyCode() == 86)) { // key code 86 corresponds to V (Ctrl+V)
      this.navKeyHeld = false;

      pasteLines(split(getClipboardText(), '\n'));
    } else if ((!e.isAltDown()) && (!e.isControlDown())) {

      boolean isCoded = (key == CODED);
      char keyChar = key;
      int code = keyCode;

      boolean isRepeatableArrow = isCoded &&
        ((code == UP) || (code == DOWN) || (code == LEFT) || (code == RIGHT));
      boolean isRepeatableEdit = !isCoded && ((keyChar == BACKSPACE) || (keyChar == DELETE));

      this.navKeyHeld = isRepeatableArrow || isRepeatableEdit;
      this.navKeyCoded = isCoded;
      this.navKeyChar = keyChar;
      this.navKeyCode = code;
      this.navKeyFrameCounter = 0;
      this.navKeyRepeating = false;

      this.dispatchEditKey(isCoded, code, keyChar);
    }
  }

  // Applies one coded (arrow) or uncoded (Enter/Backspace/Delete/typed
  // character) key action. Shared by keyPressed() (first press) and
  // processHeldKey() (repeat).
  void dispatchEditKey (boolean isCoded, int code, char keyChar) {
    if (isCoded) {
      switch (code) {

        case UP:
          if (this.cycleCursor > 0) {
            if(this.cycleCursor == this.allCommands.size() - 1) {
              // keep edit text inside last this.allCommands
              this.allCommands.set(this.cycleCursor, this.editText);
            }

            this.cycleCursor--;
            this.editText = this.allCommands.get(this.cycleCursor);
            this.editCursor = this.editText.length();
          }
          break;

        case DOWN:
          if (this.cycleCursor < this.allCommands.size() - 1) {
            this.cycleCursor++;
            this.editText = this.allCommands.get(this.cycleCursor);
            this.editCursor = this.editText.length();
          }
          break;

        case LEFT:
          if (this.editCursor > 0) this.editCursor--;
          break;

        case RIGHT:
          if (this.editCursor < this.editText.length()) this.editCursor++;
          break;

        // Processing's own PConstants only names UP/DOWN/LEFT/RIGHT (and
        // a handful of others) as bare keyCode constants - Home/End have
        // no such shorthand. Worse, this sketch always runs on the P2D
        // renderer (settings(), solarchvision_bim.pde) - P2D/P3D get
        // their key events from JOGL/NEWT, not AWT, and NEWT's own
        // keyCode values for Home/End (com.jogamp.newt.event.KeyEvent.
        // VK_HOME/VK_END, 2/3) are NOT the same numbers as the familiar
        // java.awt.event.KeyEvent.VK_HOME/VK_END (36/35) - confirmed
        // against real P2D sketches, not just in theory (several
        // Processing forum/GitHub reports of exactly this NEWT-vs-AWT
        // keyCode mismatch for Home/End/Page Up/Page Down under P2D/P3D).
        // Both constants are fully-qualified rather than imported,
        // specifically to avoid colliding with the bare KeyEvent already
        // in scope everywhere in this sketch (processing.event.KeyEvent,
        // e.g. the keyPressed(KeyEvent e) parameter just above) - a plain
        // import of either would shadow one or the other. Both case
        // labels point at the same action (Java allows several labels to
        // share one case body) - the NEWT one because that's what this
        // sketch's own P2D renderer actually delivers, the AWT one kept
        // alongside it defensively, the same safety-net shape Processing
        // forum reports of this exact issue already reach for, in case a
        // future Processing/JOGL version or some other platform ever
        // reports the AWT numbers here instead.
        //
        // Not part of isRepeatableArrow (keyPressed(), above) the way the
        // arrows just above are - jumping straight to the start/end of
        // the line is a one-shot move (the very first press already gets
        // there; there's nothing further for a held repeat to do), not
        // an incremental one.
        case com.jogamp.newt.event.KeyEvent.VK_HOME:
        case java.awt.event.KeyEvent.VK_HOME:
          this.editCursor = 0;
          break;

        case com.jogamp.newt.event.KeyEvent.VK_END:
        case java.awt.event.KeyEvent.VK_END:
          this.editCursor = this.editText.length();
          break;
      }
    } else {
      switch(keyChar) {

        case ENTER:
          if(!isCurrentCommandEmpty()) {
            runCurrentCommand();
            this.allCommands.add("");
            this.editCursor = 0;
          }
          break;

        case BACKSPACE:
          if (this.editCursor > 0) {
            this.editText =
            this.editText.substring(0, this.editCursor - 1) +
            this.editText.substring(this.editCursor);

            this.editCursor--;
          }
          break;

        case DELETE:
          if (this.editCursor < this.editText.length()) {
            this.editText =
            this.editText.substring(0, this.editCursor) +
            this.editText.substring(this.editCursor + 1);
          }
          break;

        default:
          if ((31 < keyChar) && (keyChar < 127)) {
            this.editText =
            this.editText.substring(0, this.editCursor) + keyChar +
            this.editText.substring(this.editCursor);

            this.editCursor++;
          }
          break;
      }
    }

    this.computeGhostSuggestion();
    this.revise();
  }

  // Called once per frame from the sketch's draw(); re-fires the held
  // key's action for as long as it remains held.
  void processHeldKey () {
    if (this.navKeyHeld) {
      this.navKeyFrameCounter++;
      int threshold = this.navKeyRepeating ? NAV_KEY_REPEAT_FRAMES : NAV_KEY_INITIAL_DELAY_FRAMES;
      if (this.navKeyFrameCounter >= threshold) {
        this.navKeyFrameCounter = 0;
        this.navKeyRepeating = true;
        this.dispatchEditKey(this.navKeyCoded, this.navKeyCode, this.navKeyChar);
      }
    }
  }

  // Matches the global keyReleased() convention (no KeyEvent overload
  // needed): uses the sketch's global key/keyCode.
  void keyReleased () {
    if (!this.navKeyHeld) return;

    boolean releasedCoded = (key == CODED);
    if (releasedCoded != this.navKeyCoded) return;

    if (releasedCoded) {
      if (keyCode == this.navKeyCode) this.navKeyHeld = false;
    } else {
      if (key == this.navKeyChar) this.navKeyHeld = false;
    }
  }
}

private static String getClipboardText () {
  try {
      Clipboard clipboard = Toolkit.getDefaultToolkit().getSystemClipboard();
      Transferable contents = clipboard.getContents(null);
      if (contents != null && contents.isDataFlavorSupported(DataFlavor.stringFlavor)) {
          return (String) contents.getTransferData(DataFlavor.stringFlavor);
      }
  } catch (UnsupportedFlavorException | IOException e) {
      e.printStackTrace();
  } catch (IllegalStateException e) {
      System.err.println("Clipboard is busy. Try again.");
  }

  return null;
}

final String ANSI_RESET  = "\u001B[0m";

final String ANSI_BLACK  = "\u001B[30m";
final String ANSI_RED    = "\u001B[31m";
final String ANSI_GREEN  = "\u001B[32m";
final String ANSI_YELLOW = "\u001B[33m";
final String ANSI_BLUE   = "\u001B[34m";
final String ANSI_PURPLE = "\u001B[35m";
final String ANSI_CYAN   = "\u001B[36m";
final String ANSI_WHITE  = "\u001B[37m";

final String ANSI_BLACK_BG  = "\u001B[40m";
final String ANSI_RED_BG    = "\u001B[41m";
final String ANSI_GREEN_BG  = "\u001B[42m";
final String ANSI_YELLOW_BG = "\u001B[43m";
final String ANSI_BLUE_BG   = "\u001B[44m";
final String ANSI_PURPLE_BG = "\u001B[45m";
final String ANSI_CYAN_BG   = "\u001B[46m";

final String OSC8_START = "\u001B]8;;";
final String OSC8_END   = "\u001B\\";
final String OSC8_CLOSE = "\u001B]8;;\u001B\\";

String terminalLink (String path) {
  File file = new File(path);
  String linkText = path; // file.getName();
  String fileUri = "file://" + file.getAbsolutePath();

  return (OSC8_START + fileUri + OSC8_END + linkText + OSC8_CLOSE);
}

String terminalLinkColor (String path) {
  if (control == USER_GUI) {
    return (
      ANSI_BLACK +
      ANSI_YELLOW_BG +
      terminalLink(path)+
      ANSI_RESET
    );
  }

  return (ANSI_GREEN + path + ANSI_RESET);
}

void printlnSaving (String path) {
  println("\nSaving:", terminalLinkColor(path));
}

final String ERROR_HEAD   = "<Error>: ";
final String ACTION_HEAD  = "[Action]: ";
final String COMMAND_HEAD = "(Command): ";
final String HINT_HEAD    = "Hint: ";

void printSameLine(String txt) {
  int paddingLength = terminalWidth - txt.length();
  if (paddingLength > 0) {
    txt += " ".repeat(paddingLength);
  }

  print("\r" + txt);
}

void displayDirective(String txt) {
  printDirective(txt);
  UI_consoleBar.drawDirective(txt, true);
}

void printDirective(String txt) {
  if (
    logLevel == LOGLEVEL_PRINT_ONLY ||
    logLevel == LOGLEVEL_GUI_AND_PRINT
  ) {
    if (control == USER_GUI) {
      printSameLine(ANSI_BLACK + ANSI_BLUE_BG + txt + ANSI_RESET);
    } else {
      println(txt);
    }
  }
}

void printFeedback(String txt, boolean isUnrecognizedCommand) {
  if (
    logLevel == LOGLEVEL_PRINT_ONLY ||
    logLevel == LOGLEVEL_GUI_AND_PRINT
  ) {
    if (isUnrecognizedCommand) {
      printError(txt);
    } else {
      println("\n" + ANSI_BLUE + ANSI_YELLOW_BG + HINT_HEAD + txt + ANSI_RESET);
    }
  }
}

void printError (String txt) {
  if (
    logLevel == LOGLEVEL_PRINT_ONLY ||
    logLevel == LOGLEVEL_GUI_AND_PRINT
  ) {
    println("\n" + ERROR_HEAD + ANSI_YELLOW + ANSI_RED_BG + txt + ANSI_RESET);
  }
}

// progressBarHeader() moved to progressWindow.pde - it's a shared
// progress-bar helper, not part of this file's own UI_consoleBar class.

String asciiArt = ("""
   _______  _______  ___      _______  ______   _______  __   __  __   __ _______ _______ _______ _______  __   __ 
  |SSSSSSS+|OOOOOOO||lll|    |aaaaaaa||rrrrrr+ |ccccccc||hh| |hh||vv| |vv|+IIIII/|sssssss++IIIII/|ooooooo||nn+ |nn|
  |S _____/|OO _ OO||lll|    |aa _ aa||rr() rr||cc ____||hh|_|hh||vv|_|vv| |III| |s _____/ |iii| |oo _ oo||nnn+|nn|
  |S|_____ |OO| |OO||lll|    |aa|_|aa||rrrr r/ |cc|     |hhhhhhh||vvvvvvv| |III| |s|_____  |iii| |oo| |oo||nnnnnnn|
  |____ SS||OO|_|OO||lll|___ |aaaaaaa||rr _ r+ |cc|     |hh _ hh||vvvvvvv| |III| |____ ss| |iii| |oo|_|oo||nnnnnnn|
   ____|SS||OOOOOOO||lllllll||aa _ aa||rr| + r+|cc|____ |hh| |hh| |vvvvv|  |III|  ____|ss| |iii| |ooooooo||nn|+nnn|
  |_______||_______||_______||__| |__||__|  +_/|_______||__| |__|  |___|  /_____+|_______|/_____+|_______||__| +__|
""")
  .replace("+", "\\")
  .replace("S", "\u001B[2;31m$\u001B[0m") // S = Dim Red
  .replace("O", "\u001B[2;31m$\u001B[0m") // O = Dim Red
  .replace("l", "\u001B[2;33m$\u001B[0m") // l = Dim Yellow
  .replace("a", "\u001B[2;33m$\u001B[0m") // a = Dim Yellow
  .replace("r", "\u001B[2;32m$\u001B[0m") // r = Dim Green
  .replace("c", "\u001B[2;32m$\u001B[0m") // c = Dim Green
  .replace("h", "\u001B[2;36m$\u001B[0m") // h = Dim Cyan
  .replace("v", "\u001B[2;36m$\u001B[0m") // v = Dim Cyan
  .replace("I", "\u001B[2;34m$\u001B[0m") // I = Dim Blue
  .replace("s", "\u001B[2;34m$\u001B[0m") // s = Dim Blue
  .replace("i", "\u001B[2;35m$\u001B[0m") // i = Dim Purple
  .replace("o", "\u001B[2;35m$\u001B[0m") // o = Dim Purple
  .replace("n", "\u001B[90m$\u001B[0m");  // n = Gray
