import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Documents a real command-dispatch bug found while verifying the test
// plan's Select matrix against the actual compiled sketch (not just
// command/docs/core-commands.md's own description of SELECT).
//
// THE BUG: "Select model1ds all" (and the model2ds equivalent) silently
// drops the trailing action word and only switches category - it never
// actually selects anything - even though every other category word
// ("Select faces all", "Select groups all", "Select solids all", ...)
// works exactly as documented.
//
// ROOT CAUSE (runScriptDispatch.pde's resolveAction/matchTrailingWordRemoved,
// confirmed by reading it after finding this empirically, not the other
// way around): runScriptLine first tries 3 progressively looser matches
// against the named (putAction) menu commands in allActions before ever
// reaching the SELECT switch-case. Tier 2 ("the line with its last word
// removed") strips "Select model1ds all" down to "select model1ds" and
// finds that IS a registered bare menu action - "Select Model1Ds",
// actions.pde's own quick category-switch button, registered as a
// Runnable that only calls switch_category() and ignores any args. The
// trailing "all" is passed into that Runnable-based Action's own args
// array but never read, so it's silently discarded, and __SELECT__'s own
// switch-case (which would have handled "all" correctly) is never
// reached at all.
//
// This collision is possible only for "model1ds"/"model2ds": every
// other SELECT category word is plural (groups/faces/solids/sections/
// cameras/vertices/lines/landpoints) while its own quick-switch menu
// action is singular (Group/Face/Solid/Section/Camera/Vertex/Polyline/
// TerrainVertex) - different strings, so Tier 2 never matches. "model1ds"
// and "model2ds" are the only two category words that are spelled
// IDENTICALLY to their own quick-switch action's name ("Select Model1Ds"/
// "Select Model2Ds"), which is exactly what runScriptDispatch.pde's own
// bypassAllActionsFor set (its header comment: "Lowercase command names
// that must always reach the switch-case ... even though each also has a
// bare, zero-argument menu action of the same name") exists to prevent -
// but "model1ds"/"model2ds" are not in that set, unlike "move"/"scale"/
// "rotate"/etc., which face the identical risk and ARE listed there.
//
// WORKAROUNDS that do work (both confirmed here as regression guards
// too): splitting it into two separate command lines ("Select model1ds"
// then "Select all" on the next line), or writing the action word FIRST
// ("Select all model1ds" - word order the docs say is interchangeable,
// and which happens to dodge this collision because Tier 2's prefix-
// match, "select all", isn't itself a registered action).
class SelectCommandDispatchBugTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-select-bug-test").toString();
    app.sketchPath();

    // The bug only manifests through the allActions-first dispatch path
    // runScriptLine() uses - a fresh app never populates allActions
    // itself (see GroupSelectionWorkflowTest.java's own comment), so
    // without this, every one of these commands would hit __SELECT__'s
    // switch-case directly every time and the bug simply wouldn't
    // reproduce here.
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  private void oneModel1D () {
    app.runScriptLine("Tree1 m:1 seed:1 degree:3 x:0 y:0 z:0 h:5 r:0.2 tilt:20 twist:30 ratio:0.7 base:0.3 trunk:0.3 leaf:0.3");
    assertEquals(1, app.allModel1Ds.num, "setup check");
  }

  @Test
  void selectModel1dsAll_asOneLine_silentlyDropsAllAndSelectsNothing () {
    // KNOWN BUG, asserted as currently-observed behavior (not as
    // desired behavior) so a future fix to runScriptDispatch.pde's
    // bypassAllActionsFor set shows up here as an intentional,
    // reviewable test change rather than a silent regression either way.
    oneModel1D();

    app.runScriptLine("Select model1ds all");

    assertEquals(app.ObjectCategory.MODEL1D, app.currentObjectCategory, "the category switch half of the command DOES take effect");
    assertEquals(0, app.Select3D.model1DSelection.length, "BUG: the trailing \"all\" is silently swallowed - nothing actually gets selected, even though exactly 1 Model1D exists");
  }

  @Test
  void selectModel2dsAll_asOneLine_hasTheSameBug () {
    app.runScriptLine("Person m:0 x:0 y:0 z:0");
    assertEquals(1, app.allModel2Ds.num, "setup check");

    app.runScriptLine("Select model2ds all");

    assertEquals(app.ObjectCategory.MODEL2D, app.currentObjectCategory);
    assertEquals(0, app.Select3D.model2DSelection.length, "BUG: same collision, same silent drop");
  }

  @Test
  void selectFacesAll_theOrdinaryPluralCategoryWord_isUnaffected () {
    // Control case: "faces" has no same-named bare menu action
    // ("Select Face" is singular), so no collision - this is the
    // behavior "Select model1ds all" SHOULD have but doesn't.
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");

    app.runScriptLine("Select faces all");

    assertEquals(6, app.Select3D.faceSelection.length, "control: the ordinary case works correctly");
  }

  @Test
  void workaround_twoSeparateLines_correctlySelectsEverything () {
    oneModel1D();

    app.runScriptLine("Select model1ds");
    app.runScriptLine("Select all");

    assertArrayEquals(new int[]{0}, app.Select3D.model1DSelection, "splitting into two lines avoids the Tier-2 collision entirely");
  }

  @Test
  void workaround_actionWordFirst_alsoCorrectlySelectsEverything () {
    oneModel1D();

    app.runScriptLine("Select all model1ds");

    assertArrayEquals(new int[]{0}, app.Select3D.model1DSelection, "word order the docs say is interchangeable - and it happens to dodge this specific collision");
  }
}
