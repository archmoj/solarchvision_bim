import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

import processing.core.PShape;

// computeFrame()/buildSubFace() are plain trig/vector math - no
// WIN3D.graphics, no PImage - so, like import_objects_OBJ() (see
// ImportObjectsOBJTest.java), they're directly callable from a bare,
// never-setup()'d instance. Both are package-private (no modifier), and
// since none of these test files declare a package either, they're
// callable directly here with no reflection needed.
//
// draw() itself only builds/writes the sun disc (same self-contained
// shape as moon3D.pde's own draw()) - the grid/path/pattern/cycles
// drawing (drawGrid(), drawPath(), drawPattern(), drawCycles()) are
// separate methods viewport3D.pde calls directly, not reached through draw()
// at all, and all of them touch WIN3D.graphics/STUDY.graphics
// unconditionally - confirmed by hand against the real compiled app,
// same WIN3D.graphics boundary as everywhere else in this app (see
// test/README.md) - so only draw()'s own displaySurface guard is
// reachable here, same as Moon3DTest.java's equivalent test.
class Sun3DTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    // See Earth3DTest.java's own comment on why this isn't
    // app.locateBaseFolder().
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath(); // side effect: lazily caches into PApplet's own sketchPath field, which loadStrings()/loadImage()/createInput() check directly - without this they throw "Files must be loaded inside setup() or after it has been called." even though BaseFolder above is already set
    app.STATION.setLatitude(43.7f); // an arbitrary non-degenerate latitude -
                                    // avoids the lat=0 default, which isn't
                                    // wrong, just not representative.
  }

  // ================= computeFrame(): orthonormality ===========================
  // The tidal-locking fix depends entirely on (F, Rup, Rright) actually
  // being an orthonormal frame - if it ever stopped being one (e.g. a
  // future edit reintroducing the earlier, insufficient plain-shift
  // approach), the texture would silently warp rather than throw. Checked
  // at a few different hours/dates, not just one, since the construction
  // itself (cross products off the celestial pole) depends on tA/tB.

  private void assertOrthonormalFrame (solarchvision_bim.Sun3D.SkyFrame frame) {
    float Flen2 = frame.Fx*frame.Fx + frame.Fy*frame.Fy + frame.Fz*frame.Fz;
    float Ruplen2 = frame.Rupx*frame.Rupx + frame.Rupy*frame.Rupy + frame.Rupz*frame.Rupz;
    float Rrightlen2 = frame.Rrightx*frame.Rrightx + frame.Rrighty*frame.Rrighty + frame.Rrightz*frame.Rrightz;
    assertEquals(1f, Flen2, 0.001f, "F should be a unit vector");
    assertEquals(1f, Ruplen2, 0.001f, "Rup should be a unit vector");
    assertEquals(1f, Rrightlen2, 0.001f, "Rright should be a unit vector");

    float F_dot_Rup = frame.Fx*frame.Rupx + frame.Fy*frame.Rupy + frame.Fz*frame.Rupz;
    float F_dot_Rright = frame.Fx*frame.Rrightx + frame.Fy*frame.Rrighty + frame.Fz*frame.Rrightz;
    float Rup_dot_Rright = frame.Rupx*frame.Rrightx + frame.Rupy*frame.Rrighty + frame.Rupz*frame.Rrightz;
    assertEquals(0f, F_dot_Rup, 0.001f, "F and Rup should be perpendicular");
    assertEquals(0f, F_dot_Rright, 0.001f, "F and Rright should be perpendicular");
    assertEquals(0f, Rup_dot_Rright, 0.001f, "Rup and Rright should be perpendicular");
  }

  @Test
  void computeFrame_isOrthonormal_atVariousHoursAndDates () {
    for (int hour : new int[]{0, 6, 12, 18, 23}) {
      for (int dateAngle : new int[]{0, 90, 180, 270}) {
        app.SHADE_HOUR_ANGLE = hour;
        app.SHADE_DATE_ANGLE = dateAngle;
        assertOrthonormalFrame(app.Sun3D.computeFrame());
      }
    }
  }

  @Test
  void computeFrame_RupPointsTowardTheNorthCelestialPole_notSouth () {
    // A real, confirmed bug: Rup used to be built from the SOUTH
    // celestial pole instead of the north one (the pole reference's own
    // sign was backwards), which put the real Moon's north pole visibly
    // at the bottom of its own texture (same construction, shared bug -
    // see moon3D.pde's buildRightUp()). Checked here against an
    // independently-derived north direction - the difference between
    // funcs.SunPosition() at a genuinely high vs. low declination, not
    // read from the app's own pole variable - so this actually catches a
    // regression rather than re-asserting the same formula against itself.
    app.SHADE_HOUR_ANGLE = 9; // deliberately not noon, so F and north
    app.SHADE_DATE_ANGLE = 30; // aren't forced near-perpendicular by symmetry.
    solarchvision_bim.Sun3D.SkyFrame frame = app.Sun3D.computeFrame();

    float stationLat = ((float) app.STATION.getLatitude());
    float[] northish = app.funcs.SunPosition(stationLat, 90, 12);
    float[] southish = app.funcs.SunPosition(stationLat, 270, 12);
    float nx = northish[1] - southish[1];
    float ny = northish[2] - southish[2];
    float nz = northish[3] - southish[3];
    float len = (float) Math.sqrt(nx*nx + ny*ny + nz*nz);
    nx /= len; ny /= len; nz /= len;

    float dotRupNorth = frame.Rupx*nx + frame.Rupy*ny + frame.Rupz*nz;
    assertTrue(dotRupNorth > 0.5f, "Rup should be strongly aligned with true north, dot=" + dotRupNorth);
  }

  @Test
  void computeFrame_withDisplayTextureOff_skipsRupAndRrightButStillSetsF () {
    app.Sun3D.displayTexture = false;
    app.SHADE_HOUR_ANGLE = 12;
    app.SHADE_DATE_ANGLE = 0;

    solarchvision_bim.Sun3D.SkyFrame frame = app.Sun3D.computeFrame();

    // F is needed for the translation step regardless of displayTexture
    // (see buildSubFace's own comment on reusing -d*F there), so it's
    // always computed; Rup/Rright are only ever used for texture lookup,
    // so they're left at Java's default 0 when there's no texture to lock.
    float Flen2 = frame.Fx*frame.Fx + frame.Fy*frame.Fy + frame.Fz*frame.Fz;
    assertEquals(1f, Flen2, 0.001f);
    assertEquals(0f, frame.Rupx);
    assertEquals(0f, frame.Rupy);
    assertEquals(0f, frame.Rupz);
    assertEquals(0f, frame.Rrightx);
    assertEquals(0f, frame.Rrighty);
    assertEquals(0f, frame.Rrightz);
  }

  // ================= buildSubFace(): position tracks real time ===============

  @Test
  void buildSubFace_positionChangesWithHour () {
    app.SHADE_DATE_ANGLE = 0;

    app.SHADE_HOUR_ANGLE = 6;
    solarchvision_bim.Sun3D.FaceVertex[] morning = app.Sun3D.buildSubFace(0, 0, 1, 10, 0, 0, 1, 1, app.Sun3D.computeFrame());

    app.SHADE_HOUR_ANGLE = 18;
    solarchvision_bim.Sun3D.FaceVertex[] evening = app.Sun3D.buildSubFace(0, 0, 1, 10, 0, 0, 1, 1, app.Sun3D.computeFrame());

    // Any one coordinate differing is enough to prove the sphere actually
    // moved - not pinning down exact numbers here, just that it's not
    // permanently fixed (the bug this replaced).
    boolean moved = morning[0].x != evening[0].x || morning[0].y != evening[0].y || morning[0].z != evening[0].z;
    assertTrue(moved, "the sun's position should differ between morning and evening");
  }

  @Test
  void buildSubFace_positionChangesWithDate () {
    app.SHADE_HOUR_ANGLE = 12;

    app.SHADE_DATE_ANGLE = 0;
    solarchvision_bim.Sun3D.FaceVertex[] winter = app.Sun3D.buildSubFace(0, 0, 1, 10, 0, 0, 1, 1, app.Sun3D.computeFrame());

    app.SHADE_DATE_ANGLE = 180;
    solarchvision_bim.Sun3D.FaceVertex[] summer = app.Sun3D.buildSubFace(0, 0, 1, 10, 0, 0, 1, 1, app.Sun3D.computeFrame());

    boolean moved = winter[0].x != summer[0].x || winter[0].y != summer[0].y || winter[0].z != summer[0].z;
    assertTrue(moved, "the sun's position should differ between the two dates (seasonal altitude change)");
  }

  // ================= buildSubFace(): tidal-locked texture =====================
  // The real guarantee this whole fix is for: a fixed offset from the
  // station-facing point shows the same texture regardless of hour, and
  // genuinely different texture across dates (i.e. not just permanently
  // frozen either).

  // Inverts computeFrame()'s own F/ta construction to recover the body-
  // frame (Alpha, Beta) that's currently station-facing - the same
  // derivation used (and verified) while writing the fix itself.
  private float[] stationFacingAlphaBeta (solarchvision_bim.Sun3D.SkyFrame frame) {
    float dy1 = frame.Fy * app.funcs.cos_ang(frame.ta) - frame.Fz * app.funcs.sin_ang(frame.ta);
    float dz1 = frame.Fy * app.funcs.sin_ang(frame.ta) + frame.Fz * app.funcs.cos_ang(frame.ta);
    float lat = app.funcs.asin_ang(Math.max(-1f, Math.min(1f, dz1))); // constrain() is a
                                    // PApplet/Processing built-in, in scope inside the
                                    // .pde sketch classes via inheritance but not here -
                                    // this test file is a plain standalone Java class.
    float lon = app.funcs.atan2_ang(dy1, frame.Fx) + 90;
    return new float[]{lat, lon};
  }

  @Test
  void buildSubFace_textureStaysLocked_acrossHours_atAFixedDate () {
    app.SHADE_DATE_ANGLE = 0;
    Float firstU = null, firstV = null;

    for (int hour : new int[]{6, 9, 12, 15, 18}) {
      app.SHADE_HOUR_ANGLE = hour;
      solarchvision_bim.Sun3D.SkyFrame frame = app.Sun3D.computeFrame();
      float[] ab = stationFacingAlphaBeta(frame);

      // A fixed, arbitrary feature 20deg off the station-facing center.
      solarchvision_bim.Sun3D.FaceVertex[] subFace =
          app.Sun3D.buildSubFace(ab[0] + 20, ab[1] + 30, 1, 10, 0, 0, 1, 1, frame);

      if (firstU == null) {
        firstU = subFace[0].u;
        firstV = subFace[0].v;
      } else {
        assertEquals(firstU, subFace[0].u, 0.001f, "hour=" + hour);
        assertEquals(firstV, subFace[0].v, 0.001f, "hour=" + hour);
      }
    }
  }

  @Test
  void buildSubFace_textureDrifts_acrossDates_atAFixedHour () {
    app.SHADE_HOUR_ANGLE = 12;

    // The two solstices (declination at its extremes, ±23.45) rather than
    // the two equinoxes (DATE_ANGLE 0 and 180, both declination 0 under
    // 23.45*sin(DateAngle-180) - a pair that would show no real drift at
    // all, caught by hand before settling on 90/270 here instead).
    app.SHADE_DATE_ANGLE = 90;
    solarchvision_bim.Sun3D.SkyFrame winterFrame = app.Sun3D.computeFrame();
    float[] winterAB = stationFacingAlphaBeta(winterFrame);
    solarchvision_bim.Sun3D.FaceVertex[] winter =
        app.Sun3D.buildSubFace(winterAB[0] + 20, winterAB[1] + 30, 1, 10, 0, 0, 1, 1, winterFrame);

    app.SHADE_DATE_ANGLE = 270;
    solarchvision_bim.Sun3D.SkyFrame summerFrame = app.Sun3D.computeFrame();
    float[] summerAB = stationFacingAlphaBeta(summerFrame);
    solarchvision_bim.Sun3D.FaceVertex[] summer =
        app.Sun3D.buildSubFace(summerAB[0] + 20, summerAB[1] + 30, 1, 10, 0, 0, 1, 1, summerFrame);

    boolean differs = Math.abs(winter[0].u - summer[0].u) > 0.01f || Math.abs(winter[0].v - summer[0].v) > 0.01f;
    assertTrue(differs, "the same offset-from-center feature should show different texture across dates "
        + "(winter u=" + winter[0].u + " v=" + winter[0].v + ", summer u=" + summer[0].u + " v=" + summer[0].v + ")");
  }

  @Test
  void buildSubFace_withDisplayTextureOff_leavesUVAtZero () {
    app.Sun3D.displayTexture = false;
    app.SHADE_HOUR_ANGLE = 12;
    app.SHADE_DATE_ANGLE = 0;

    solarchvision_bim.Sun3D.FaceVertex[] subFace =
        app.Sun3D.buildSubFace(0, 0, 1, 10, 0, 0, 1, 1, app.Sun3D.computeFrame());

    assertEquals(0f, subFace[0].u);
    assertEquals(0f, subFace[0].v);
  }

  // ================= wrapDayIndex() ===============================================
  // Plain integer math, no dependencies at all.

  @Test
  void wrapDayIndex_leavesAnInRangeDayUnchanged () {
    assertEquals(10, app.Sun3D.wrapDayIndex(10));
    assertEquals(0, app.Sun3D.wrapDayIndex(0));
  }

  @Test
  void wrapDayIndex_wrapsValuesAtOrAbove366 () {
    assertEquals(0, app.Sun3D.wrapDayIndex(366));
    assertEquals(34, app.Sun3D.wrapDayIndex(400));
  }

  @Test
  void wrapDayIndex_wrapsNegativeValues () {
    assertEquals(365, app.Sun3D.wrapDayIndex(-1));
    // More than a single year below zero - confirmed by hand against the
    // real compiled app rather than just trusting the double-wrap
    // (+366, then a second +366 if still negative) actually covers this:
    // int(-367+366)=-1, then (-1+366)%366=365.
    assertEquals(365, app.Sun3D.wrapDayIndex(-367));
  }

  // ================= activePalette() ===============================================

  @Test
  void activePalette_readsSunsOwnSettings_whenNotUsingStudySettings () {
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.Sun3D.activeColorScaleIndex = 5;
    app.Sun3D.activeColorScaleDirection = 1;
    app.Sun3D.activeColorScaleFactor = 2;

    float[] palette = app.Sun3D.activePalette(false);

    assertEquals(5f, palette[0], 0.0001f);
    assertEquals(1f, palette[1], 0.0001f);
    assertEquals(2f, palette[2], 0.0001f);
  }

  @Test
  void activePalette_readsSTUDYsSettings_whenUsingStudySettings () {
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.STUDY.activeColorScaleIndex = 7;
    app.STUDY.activeColorScaleDirection = -1;
    app.STUDY.activeColorScaleFactor = 3;

    float[] palette = app.Sun3D.activePalette(true);

    assertEquals(7f, palette[0], 0.0001f);
    assertEquals(-1f, palette[1], 0.0001f);
    assertEquals(3f, palette[2], 0.0001f);
  }

  @Test
  void activePalette_readsThePassiveSettings_whenImpactTypeIsPassive () {
    app.WIN3D.impactTypeIndex = app.Impact_PASSIVE;
    app.Sun3D.passiveColorScaleIndex = 9;
    app.Sun3D.passiveColorScaleDirection = -2;
    app.Sun3D.passiveColorScaleFactor = 0.5f;

    float[] palette = app.Sun3D.activePalette(false);

    assertEquals(9f, palette[0], 0.0001f);
    assertEquals(-2f, palette[1], 0.0001f);
    assertEquals(0.5f, palette[2], 0.0001f);
  }

  // ================= paletteValueToColor() =========================================

  @Test
  void paletteValueToColor_returnsAFourComponentColor () {
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;

    // Not re-deriving PAINT's own palette math here (out of scope for
    // this file - it's paint.pde's own responsibility) - just confirming
    // paletteValueToColor() wires rawValue/palType/palDirection through
    // to it and back correctly, against a result confirmed by hand
    // against the real compiled app.
    float[] col = app.Sun3D.paletteValueToColor(0.5f, 15, 1);

    assertEquals(4, col.length);
    assertEquals(255f, col[0], 0.01f);
    assertEquals(255f, col[1], 0.01f);
    assertEquals(127.5f, col[2], 0.01f);
    assertEquals(0f, col[3], 0.01f);
  }

  // ================= load_images() =================================================

  @Test
  void loadImages_loadsTheRealBundledSunTexture () {
    // Same user.dir-based path override as Moon3DTest.java/Earth3DTest.java.
    app.Sun3D.Filename = System.getProperty("user.dir") + "/input/images/sun/Sun.jpg";

    app.Sun3D.load_images();

    assertEquals(3000, app.Sun3D.Map.width);
    assertEquals(1500, app.Sun3D.Map.height);
  }

  // ================= brightenLevel / brightenTexture() =============================
  // Same construction as moon3D.pde's own (see its own comment) - a
  // plain, one-time pixel multiply applied to the loaded texture itself,
  // duplicated here rather than shared, the same way the two files'
  // (right, up) frame construction already is. Same tests, mirrored.

  @Test
  void brightenLevel_defaultsToTwoPointFive () {
    assertEquals(2.5f, app.Sun3D.brightenLevel, 0.0001f);
  }

  @Test
  void brightenTexture_multipliesEachChannel_clampedAt255_alphaUntouched () {
    processing.core.PImage img = app.createImage(2, 1, processing.core.PConstants.ARGB);
    img.loadPixels();
    img.pixels[0] = 0xFF646464; // (100,100,100) * 1.5 -> (150,150,150), no clamping
    img.pixels[1] = 0x80C8C8C8; // alpha=128, (200,200,200) * 1.5 -> clamps to (255,255,255)
    img.updatePixels();

    app.Sun3D.brightenTexture(img, 1.5f);

    img.loadPixels();
    assertEquals(0xFF969696, img.pixels[0]);
    assertEquals(0x80FFFFFF, img.pixels[1]);
  }

  @Test
  void brightenTexture_atLevelOne_isATrueNoOp () {
    processing.core.PImage img = app.createImage(1, 1, processing.core.PConstants.ARGB);
    img.loadPixels();
    img.pixels[0] = 0xFF123456;
    img.updatePixels();

    app.Sun3D.brightenTexture(img, 1.0f);

    img.loadPixels();
    assertEquals(0xFF123456, img.pixels[0]);
  }

  @Test
  void loadImages_appliesTheDefaultBrighteningToTheRealBundledTexture () {
    app.Sun3D.Filename = System.getProperty("user.dir") + "/input/images/sun/Sun.jpg";
    float theDefault = app.Sun3D.brightenLevel; // read, not hardcoded.

    app.Sun3D.brightenLevel = 1.0f; // effectively raw, for comparison
    app.Sun3D.load_images();
    double rawAvg = averageChannelValue(app.Sun3D.Map);

    app.Sun3D.brightenLevel = theDefault;
    app.Sun3D.load_images();
    double brightAvg = averageChannelValue(app.Sun3D.Map);

    assertTrue(brightAvg > rawAvg, "raw=" + rawAvg + " brightened=" + brightAvg);
  }

  private double averageChannelValue (processing.core.PImage img) {
    img.loadPixels();
    long sum = 0;
    for (int px : img.pixels) sum += ((px >> 16) & 0xFF) + ((px >> 8) & 0xFF) + (px & 0xFF);
    return sum / (double) (img.pixels.length * 3);
  }

  // ================= draw(): the one part of this file that's off-limits ==========

  @Test
  void draw_withDisplaySurfaceOff_isANoOp () {
    app.Sun3D.displaySurface = false;

    assertDoesNotThrow(() -> app.Sun3D.draw());
  }

  // ================= win3DCache_gridIsValid / win3DCache_gridRecordState ===========
  // drawGrid() itself touches WIN3D.graphics unconditionally (see this
  // file's own header comment), so isn't callable here - but the cache
  // check/record pair it defers to is plain state, same boundary as
  // win3DCache_isValid()/win3DCache_recordState() above.
  //
  // Regression coverage for the "Enlarge 3D Viewport leaves the sun-path
  // grid at the old scale" bug: drawGridSegment() bakes WIN3D.scale into
  // each cached segment's own coordinates (see sun3D.pde's own comment on
  // this cache), but win3DCache_gridIsValid() never checks WIN3D.scale -
  // so nothing about the cache's own key notices a viewport resize.
  // update_frame_layout.pde already nulled the sun disc's win3DCache on
  // resize (for the exact same WIN3D.graphics-recreated reason, see that
  // file's own comment) but missed this second, separate cache entirely;
  // the fix nulls win3DCache_gridSegments there too. update_frame_layout()
  // itself isn't directly testable here (its createGraphics() call needs
  // a real sketch surface - see FileSelectedTest.java's own comment on
  // the identical limitation, and SolarImpactsTest.java's equivalent
  // "Enlarge 3D Viewport hides the solar-impact overlay" regression
  // tests), so this exercises the fix at the level it actually operates:
  // the cache's own null check.

  @Test
  void gridIsValid_isFalse_assoonAsTheSegmentsAreNull_evenIfEveryOtherKeyStillMatches () {
    app.Sun3D.win3DCache_gridSegments = new java.util.ArrayList<float[]>();
    app.Sun3D.win3DCache_gridRecordState(2.5f, 1, 365);

    assertTrue(app.Sun3D.win3DCache_gridIsValid(2.5f, 1, 365), "sanity: matching key with real segments must hit");

    app.Sun3D.win3DCache_gridSegments = null; // what update_frame_layout.pde's fix now does on a viewport resize

    assertFalse(app.Sun3D.win3DCache_gridIsValid(2.5f, 1, 365),
      "nulling the segments must force a rebuild even though station latitude/s_SunPath/start_j/end_j - the only fields win3DCache_gridIsValid() itself compares - never changed");
  }

  @Test
  void gridIsValid_missesOnAnyKeyMismatch_stationLatOrSSunPathOrDayRange () {
    // setUp() already set STATION's latitude to 43.7 - recorded here for
    // this test's own 10f/back-to-43.7 round trip to be self-contained
    // and readable without relying on that.
    app.STATION.setLatitude(43.7f);
    app.Sun3D.win3DCache_gridSegments = new java.util.ArrayList<float[]>();
    app.Sun3D.win3DCache_gridRecordState(2.5f, 1, 365);

    assertTrue(app.Sun3D.win3DCache_gridIsValid(2.5f, 1, 365), "sanity: matching key must hit");

    app.STATION.setLatitude(10f);
    assertFalse(app.Sun3D.win3DCache_gridIsValid(2.5f, 1, 365), "a station latitude change must miss");

    app.STATION.setLatitude(43.7f);
    assertFalse(app.Sun3D.win3DCache_gridIsValid(3.0f, 1, 365), "an s_SunPath change must miss");
    assertFalse(app.Sun3D.win3DCache_gridIsValid(2.5f, 2, 365), "a start_j change must miss");
    assertFalse(app.Sun3D.win3DCache_gridIsValid(2.5f, 1, 300), "an end_j change must miss");
  }

  // ================= win3DCache_pathIsValid / win3DCache_patternIsValid ============
  // drawPath()/drawPattern() themselves touch WIN3D.graphics unconditionally,
  // same reason drawGrid() isn't callable here either (see this file's
  // own header comment and the win3DCache_gridIsValid section above) -
  // these exercise the same cache check/record pair at the level that is
  // testable.
  //
  // Regression coverage for "Enlarge 3D Viewport shows narrower sun-path
  // segments for one frame, then self-corrects": drawPath() bakes both
  // WIN3D.scale (into each segment's x/y/z) and WIN3D.dY (into each
  // segment's own stroke weight, 0.01 * WIN3D.dY - see drawPath()'s own
  // comment on that cache entry's layout) into win3DCache_pathSegments;
  // drawPattern()/drawCycles() bakes WIN3D.scale into win3DCache_pattern
  // the same way. Neither is in win3DCache_dataIsValid()'s own key - both
  // instead rely on winCache_dataGeneration, the documented "safety net
  // for everything NOT cheaply enumerable" (see that field's own
  // comment), to catch exactly this kind of change. update_frame_layout.pde
  // used to bump that counter nowhere, so a viewport resize left a stale,
  // old-scale cache valid - it replayed once (the "narrower" frame) before
  // something unrelated called UI_caseBar.revise(), which bumps this same
  // counter as a side effect and made the bug look self-correcting rather
  // than simply delayed. update_frame_layout() itself isn't directly
  // testable here (see the grid section above), so this exercises the fix
  // at the level it actually operates: the generation check both caches
  // already shared before this fix, now actually reached on resize.

  @Test
  void pathIsValid_isFalse_assoonAsTheGenerationBumps_evenIfEveryOtherKeyStillMatches () {
    app.Sun3D.win3DCache_pathSegments = new java.util.ArrayList<float[]>();
    app.Sun3D.win3DCache_pathRecordState(3, 1, 0.625f);

    assertTrue(app.Sun3D.win3DCache_pathIsValid(3, 1, 0.625f), "sanity: matching key with real segments must hit");

    app.Sun3D.winCache_dataGeneration++; // what update_frame_layout.pde's fix now does on a viewport resize

    assertFalse(app.Sun3D.win3DCache_pathIsValid(3, 1, 0.625f),
      "bumping the generation must force a rebuild even though every field win3DCache_pathIsValid() itself compares (PAL_type/direction/multiplier, STUDY's fields, station latitude, TIME.beginDay, impactTypeIndex, impactDisplayDay) never changed");
  }

  @Test
  void patternIsValid_isFalse_assoonAsTheGenerationBumps_evenIfEveryOtherKeyStillMatches () {
    app.Sun3D.win3DCache_pattern = new PShape();
    app.Sun3D.win3DCache_patternRecordState(3, 1, 0.625f);

    assertTrue(app.Sun3D.win3DCache_patternIsValid(3, 1, 0.625f), "sanity: matching key with a real shape must hit");

    app.Sun3D.winCache_dataGeneration++; // what update_frame_layout.pde's fix now does on a viewport resize

    assertFalse(app.Sun3D.win3DCache_patternIsValid(3, 1, 0.625f),
      "bumping the generation must force a rebuild even though no other key field changed - same mechanism as win3DCache_pathIsValid() above");
  }

  @Test
  void pathIsValid_missesOnAPaletteMismatch_PalTypeOrDirectionOrMultiplier () {
    app.Sun3D.win3DCache_pathSegments = new java.util.ArrayList<float[]>();
    app.Sun3D.win3DCache_pathRecordState(3, 1, 0.625f);

    assertTrue(app.Sun3D.win3DCache_pathIsValid(3, 1, 0.625f), "sanity: matching key must hit");

    assertFalse(app.Sun3D.win3DCache_pathIsValid(5, 1, 0.625f), "a PAL_type change must miss");
    assertFalse(app.Sun3D.win3DCache_pathIsValid(3, -1, 0.625f), "a PAL_direction change must miss");
    assertFalse(app.Sun3D.win3DCache_pathIsValid(3, 1, 0.5f), "a PAL_multiplier change must miss");
  }

  // ================= to_XML / from_XML round trip ==================================

  @Test
  void toXMLThenFromXML_roundTripsDisplaySettings () {
    app.Sun3D.displaySurface = false;
    app.Sun3D.displayTexture = false;
    app.Sun3D.displayGrid = false;
    app.Sun3D.displayPath = false;
    app.Sun3D.displayPattern = true;
    app.Sun3D.fitInSkyDome = false;

    processing.data.XML root = new processing.data.XML("root");
    app.Sun3D.to_XML(root);

    solarchvision_bim.Sun3D fresh = app.new Sun3D();
    fresh.from_XML(root);

    assertFalse(fresh.displaySurface);
    assertFalse(fresh.displayTexture);
    assertFalse(fresh.displayGrid);
    assertFalse(fresh.displayPath);
    assertTrue(fresh.displayPattern);
    assertFalse(fresh.fitInSkyDome);
  }

  @Test
  void toXMLThenFromXML_roundTripsThePaletteSettings () {
    app.Sun3D.activeColorScaleIndex = 11;
    app.Sun3D.activeColorScaleDirection = -1;
    app.Sun3D.activeColorScaleFactor = 1.5f;
    app.Sun3D.passiveColorScaleIndex = 13;
    app.Sun3D.passiveColorScaleDirection = 2;
    app.Sun3D.passiveColorScaleFactor = 0.75f;

    processing.data.XML root = new processing.data.XML("root");
    app.Sun3D.to_XML(root);

    solarchvision_bim.Sun3D fresh = app.new Sun3D();
    fresh.from_XML(root);

    assertEquals(11, fresh.activeColorScaleIndex);
    assertEquals(-1, fresh.activeColorScaleDirection);
    assertEquals(1.5f, fresh.activeColorScaleFactor, 0.0001f);
    assertEquals(13, fresh.passiveColorScaleIndex);
    assertEquals(2, fresh.passiveColorScaleDirection);
    assertEquals(0.75f, fresh.passiveColorScaleFactor, 0.0001f);
  }
}
