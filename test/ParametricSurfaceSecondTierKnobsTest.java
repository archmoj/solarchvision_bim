import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers the second tier of ParametricSurfaceExtraKnobsTest.java's own
// idea: 5 more creator defaults promoted out of create3D.pde's
// add_ParametricSurface() own former hardcoded locals - except these 4
// shapes' own constants used to be bare, unnamed inline literals (the
// 0.5 in n==1's cos(0.5*u*PI), the 0.5 in n==2's 0.5*sin(u*PI)*sin(v*PI),
// the 3 in n==15's u^3-3uv^2, and n==13's hardcoded lineY=-1/archY=1)
// rather than top-of-function named locals like HELICOID_TURNS already
// was - see that function's own comment on all of these.
//
// Same stepsU=stepsV=2 full-domain indexing idea as the other file's own
// header comment describes (index 0 = (u=-1,v=-1); index 9 = (u=1,v=-1);
// index 14 = (u=1,v=1)) - except n==2 Egg-Crate Surface, whose own
// sin(u*PI)*sin(v*PI) formula is identically zero at every u/v in
// {-1,0,1} (sin of any integer multiple of PI), so that one test uses
// stepsU=stepsV=4 instead to land on a non-degenerate u=v=-0.5 corner.
class ParametricSurfaceSecondTierKnobsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // --- n==1 Dome Surface: creatorDomeFrequency ----------------------------

  @Test
  void n1_domeSurface_frequency_controlsHowManyRipplesAppearAcrossTheDomain () {
    // index 0 = (u=-1, v=-1): z = cos(freq*-1*PI) * cos(freq*-1*PI) =
    // cos(freq*PI)^2 (cos is even, so the sign of u/v doesn't matter).
    float freq = 1;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f,
      freq, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float cosTerm = (float) Math.cos(freq * Math.PI);
    float expectedZ = cosTerm * cosTerm;
    assertArrayEquals(new float[]{-1, -1, expectedZ}, app.allVertices[0], 0.01f);
  }

  // --- n==2 Egg-Crate Surface: creatorEggCrateAmplitude -------------------

  @Test
  void n2_eggCrateSurface_amplitude_scalesTheBumpHeight () {
    // index 20 = (u=-0.5, v=-0.5) with stepsU=stepsV=4 - see this file's
    // own header comment for why u=v=-1 (what stepsU=stepsV=2 would
    // land on) is unusable here. sin(-0.5*PI) = -1 exactly, so
    // z = amplitude * (-1) * (-1) = amplitude.
    float amplitude = 2;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 2, 0, 0, 4, 4,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f,
      0.5f, amplitude, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertArrayEquals(new float[]{-0.5f, -0.5f, amplitude}, app.allVertices[20], 0.01f);
  }

  // --- n==15 Monkey Saddle: creatorMonkeySaddleCoefficient ----------------

  @Test
  void n15_monkeySaddle_coefficient_controlsTheUTimesVSquaredTerm () {
    // index 0 = (u=-1, v=-1): z = u^3 - coefficient*u*v^2
    //                           = -1 - coefficient*(-1)*1 = coefficient - 1.
    float coefficient = 5;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 15, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f,
      0.5f, 0.5f, coefficient, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertArrayEquals(new float[]{-1, -1, coefficient - 1}, app.allVertices[0], 0.01f);
  }

  // --- n==13 Conoid: creatorConoidLineY and creatorConoidArchY -----------

  @Test
  void n13_conoid_lineYAndArchY_eachControlOneIndependentEndOfTheRuledSurface () {
    float lineY = -3;
    float archY = 5;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 13, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f,
      0.5f, 0.5f, 3, lineY, archY, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    // index 9 = (u=1, v=-1): t=(v+1)/2=0, so y=lineY+t*(archY-lineY)=
    // lineY exactly - archY has no effect here at all.
    assertArrayEquals(new float[]{1, lineY, 0}, app.allVertices[9], 0.01f,
      "at t=0 (the rail's own end) only lineY should show up, not archY");

    // index 14 = (u=1, v=1): t=1, so y=lineY+1*(archY-lineY)=archY
    // exactly - lineY has no effect here at all.
    assertArrayEquals(new float[]{1, archY, 0}, app.allVertices[14], 0.01f,
      "at t=1 (the arch's own end) only archY should show up, not lineY");
  }

  // --- wiring: every other new field survives being passed a stray value
  // alongside a preset that doesn't read it ------------------------------

  @Test
  void n1_domeSurface_respondsOnlyToItsOwnFrequency_ignoringTheOtherFourNewFields () {
    // Same cross-check idea as ParametricSurfaceExtraKnobsTest.java's own
    // "everyOtherParametricPreset_..." test, just for this second tier -
    // n==1 reads domeFrequency but none of the other 4.
    float freq = 1.5f;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f,
      freq, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withDefaults = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 2, 2,
      2, 2, 2, 2, 2, (float) (0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f,
      freq, 99, 99, 99, 99, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withStrayValues = app.allVertices[0];

    assertArrayEquals(withDefaults, withStrayValues, 0.0001f);
  }

  // --- wiring: Create menu -> script command -> User3D -------------------

  @Test
  void createDomeSurface_routesThroughTheSameParametricCreateConstantAsEveryOtherPreset () {
    app.UI_setTo_Create_Parametric(1);

    assertEquals(app.CREATE.Parametric, app.CreateObject);
    assertEquals(1, app.User3D.creatorParametricTypeIndex);
  }

  @Test
  void scriptCommand_domefreqArg_defaultsToTheOldHardcodedPointFive_thenActuallyChangesTheDomeWhenOverridden () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=1 r=0";

    app.runScriptLine(base); // no domefreq= at all - an older saved script line
    float[] noDomefreqArg = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " domefreq=0.5");
    float[] explicitOldDefault = app.allVertices[0].clone();

    assertArrayEquals(noDomefreqArg, explicitOldDefault, 0.0001f,
      "an older script line with no domefreq= at all should behave exactly like domefreq=0.5 (the old hardcoded literal)");

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " domefreq=2");
    float[] explicitTwo = app.allVertices[0];

    assertFalse(java.util.Arrays.equals(explicitOldDefault, explicitTwo),
      "domefreq=2 passed through the script command should actually change the dome, proving it reaches add_ParametricSurface");
  }

  // --- wiring: User3D fields, XML persistence -----------------------------

  @Test
  void theTwoConoidFields_roundTripThroughXMLWithoutCrossTalk () {
    app.User3D.creatorConoidLineY = -4.5f;
    app.User3D.creatorConoidArchY = 6.25f;

    processing.data.XML root = new processing.data.XML("root");
    app.User3D.to_XML(root);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(-4.5f, fresh.creatorConoidLineY, 0.0001f);
    assertEquals(6.25f, fresh.creatorConoidArchY, 0.0001f);
  }

  @Test
  void allFiveNewFields_fallBackToTheirOwnOldHardcodedLiteral_forAnOlderSaveFileMissingThem () {
    // Same "bare child, no attributes" simulation of an older save file as
    // TorusTest.java's own creatorTorusRatio_fallsBackToItsOwnCurrentFieldDeclarationDefault... test.
    processing.data.XML root = new processing.data.XML("root");
    root.addChild(app.User3D.CLASS_STAMP);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(0.5f, fresh.creatorDomeFrequency, 0.0001f);
    assertEquals(0.5f, fresh.creatorEggCrateAmplitude, 0.0001f);
    assertEquals(1, fresh.creatorMonkeySaddleCoefficient, 0.0001f);
    assertEquals(-1, fresh.creatorConoidLineY, 0.0001f);
    assertEquals(1, fresh.creatorConoidArchY, 0.0001f);
  }
}
