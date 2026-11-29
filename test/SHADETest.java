import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Every method here is pure computation (no fill()/stroke()/text() or other
// rendering calls), unlike most of the WIN3D/UI_* classes this suite is
// otherwise careful about. get_SkyBucket()/vertexU_Global_Solar() and
// vertexU_Vertex_Solid() pull in PVector cross products and
// allSolidImpacts/GlobalSolar array setup that's easy to get subtly wrong
// without deeper knowledge of those data shapes, so they're left for a
// follow-up rather than guessed at here.
class SHADETest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= impactValueToU ========================================

  @Test
  void impactValueToU_activeImpact_usesASimpleLinearFormula () {
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    float u = app.SHADE.impactValueToU(2, 3); // 0.2 * 3 * 2
    assertEquals(1.2f, u, 0.0001f);
  }

  @Test
  void impactValueToU_passiveImpact_usesAnOffsetFormula () {
    app.WIN3D.impactTypeIndex = app.Impact_PASSIVE;
    float u = app.SHADE.impactValueToU(2, 3); // 0.5 + 0.5 * (0.2 * 3 * 2)
    assertEquals(1.1f, u, 0.0001f);
  }

  // ================= vertexRender_Surface_White / _Materials ===============

  @Test
  void vertexRenderSurfaceWhite_repeatsTheSameGrayInAllFourChannels () {
    float[] col = app.SHADE.vertexRender_Surface_White(200);
    assertArrayEquals(new float[]{200, 200, 200, 200}, col, 0.0001f);
  }

  @Test
  void vertexRenderSurfaceMaterials_returnsTheFixedColorForMaterialZero () {
    float[] col = app.SHADE.vertexRender_Surface_Materials(0);
    assertArrayEquals(new float[]{255, 255, 127, 0}, col, 0.0001f);
  }

  // ================= findID_SolarImpact_atXYZ / get_SolarImpact_atXYZ ======

  @Test
  void findIDSolarImpactAtXYZ_returnsTheMatchingRowIndex () {
    app.VertexSolar_XYZ = new float[][] {
      {1, 2, 3, 4, 5, 6, 7, 8, 9},
      {0, 0, 0, 0, 0, 0, 0, 0, 0}
    };

    int id = app.SHADE.findID_SolarImpact_atXYZ(0, 0, 0, 0, 0, 0, 0, 0, 0);

    assertEquals(1, id);
  }

  @Test
  void findIDSolarImpactAtXYZ_returnsMinusOneWhenNoRowMatches () {
    app.VertexSolar_XYZ = new float[][] { {1, 2, 3, 4, 5, 6, 7, 8, 9} };

    int id = app.SHADE.findID_SolarImpact_atXYZ(9, 9, 9, 9, 9, 9, 9, 9, 9);

    assertEquals(-1, id);
  }

  @Test
  void getSolarImpactAtXYZ_returnsTheStoredAmountForAMatchingVertex () {
    app.VertexSolar_XYZ = new float[][] { {1, 2, 3, 4, 5, 6, 7, 8, 9} };
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.impactDisplayDay = 0;
    app.VertexSolar_amounts = new float[][][] { { {42} }, { {0} } }; // [impactTypeIndex][displayDay][q]

    float v = app.SHADE.get_SolarImpact_atXYZ(1, 2, 3, 4, 5, 6, 7, 8, 9);

    assertEquals(42f, v, 0.0001f);
  }

  @Test
  void getSolarImpactAtXYZ_returnsUndefinedWhenNoVertexMatches () {
    app.VertexSolar_XYZ = new float[0][9];

    float v = app.SHADE.get_SolarImpact_atXYZ(1, 2, 3, 4, 5, 6, 7, 8, 9);

    assertFalse(app.is_defined(v));
  }

  // ================= vertexU_Vertex_Elevation ===============================

  @Test
  void vertexUVertexElevation_computesFromZWithNoDirectionChange () {
    float[] v = {0, 0, 4};
    // 0.5 + 0.5 * (0.5 * 4) = 1.5, PAL_direction 1 leaves it unchanged
    float u = app.SHADE.vertexU_Vertex_Elevation(v, 0, 1, 0.5f);
    assertEquals(1.5f, u, 0.0001f);
  }

  @Test
  void vertexUVertexElevation_appliesTheInvertedDirection () {
    float[] v = {0, 0, 4};
    // base is 1.5 as above, PAL_direction -1 maps it to 1 - 1.5
    float u = app.SHADE.vertexU_Vertex_Elevation(v, 0, -1, 0.5f);
    assertEquals(-0.5f, u, 0.0001f);
  }

  // ================= vertexU_Vertex_Area / vertexRender_Vertex_Area ========
  // Unlike vertexU_Vertex_Elevation, this takes a single face-level area
  // scalar (not a per-vertex position), AND - unlike Elevation's own
  // "0.5 + 0.5*multiplier*val" sandwich - is a DIRECT mapping ("_u =
  // 0.5*multiplier*area", no centering offset): area is never negative,
  // so there's no "below zero" half of the palette to reserve for it. See
  // vertexU_Vertex_Area's own comment (shade.pde) for why.

  @Test
  void vertexUVertexArea_computesFromAreaWithNoDirectionChange () {
    // 0.5 * (0.5 * 4) = 1.0, PAL_direction 1 leaves it unchanged
    float u = app.SHADE.vertexU_Vertex_Area(4, 0, 1, 0.5f);
    assertEquals(1.0f, u, 0.0001f);
  }

  @Test
  void vertexUVertexArea_appliesTheInvertedDirection () {
    // base is 1.0 as above, PAL_direction -1 maps it to 1 - 1.0
    float u = app.SHADE.vertexU_Vertex_Area(4, 0, -1, 0.5f);
    assertEquals(0.0f, u, 0.0001f);
  }

  @Test
  void vertexRenderVertexArea_returnsAColorFromThePalette () {
    float[] col = app.SHADE.vertexRender_Vertex_Area(4, 0, 1, 0.5f);
    assertEquals(4, col.length);
  }

  // ================= vertexU_Vertex_PhaseRatio / vertexRender_Vertex_PhaseRatio =
  // Unlike Area/Elevation, this is a DIRECT mapping ("_u = multiplier *
  // phaseRatio", no 0.5-centered sandwich) - see vertexU_Vertex_PhaseRatio's
  // own comment (shade.pde) for why: phase ratio is already naturally in
  // [0, 1], so the sandwich formula would waste half the palette.

  @Test
  void vertexUVertexPhaseRatio_computesDirectlyFromPhaseRatioWithNoDirectionChange () {
    // 2 * 0.5 = 1, PAL_direction 1 leaves it unchanged
    float u = app.SHADE.vertexU_Vertex_PhaseRatio(0.5f, 0, 1, 2f);
    assertEquals(1f, u, 0.0001f);
  }

  @Test
  void vertexUVertexPhaseRatio_appliesTheInvertedDirection () {
    // base is 1 as above, PAL_direction -1 maps it to 1 - 1
    float u = app.SHADE.vertexU_Vertex_PhaseRatio(0.5f, 0, -1, 2f);
    assertEquals(0f, u, 0.0001f);
  }

  @Test
  void vertexUVertexPhaseRatio_defaultMultiplierIsADirectPassthrough () {
    float u = app.SHADE.vertexU_Vertex_PhaseRatio(0.75f, 0, 1, 1f);
    assertEquals(0.75f, u, 0.0001f);
  }

  @Test
  void vertexRenderVertexPhaseRatio_returnsAColorFromThePalette () {
    float[] col = app.SHADE.vertexRender_Vertex_PhaseRatio(0.5f, 0, 1, 1f);
    assertEquals(4, col.length);
  }

  // ================= isSolarImpactShade ====================================

  @Test
  void isSolarImpactShade_trueForGlobalSolar () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    assertTrue(app.SHADE.isSolarImpactShade());
  }

  @Test
  void isSolarImpactShade_trueForVertexSolar () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solar;
    assertTrue(app.SHADE.isSolarImpactShade());
  }

  @Test
  void isSolarImpactShade_falseForAnyOtherShadeMode () {
    app.WIN3D.shadingMode = app.SHADE.Surface_Materials;
    assertFalse(app.SHADE.isSolarImpactShade());
  }

  // ================= get_PAL_type / direction / multiplier =================

  @Test
  void getPALType_usesTheActivePaletteForSolarShadeAndActiveImpact () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.allFaces.activeColorScaleIndex = 19;

    assertEquals(19, app.SHADE.get_PAL_type());
  }

  @Test
  void getPALType_usesThePassivePaletteForSolarShadeAndPassiveImpact () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_PASSIVE;
    app.allFaces.passiveColorScaleIndex = 1;

    assertEquals(1, app.SHADE.get_PAL_type());
  }

  @Test
  void getPALType_usesTheSolidsPaletteForVertexSolidShade () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solid;
    app.allSolids.colorScaleIndex = 17;

    assertEquals(17, app.SHADE.get_PAL_type());
  }

  @Test
  void getPALType_usesTheTerrainPaletteForVertexElevationShade () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Elevation;
    app.Terrain.colorScaleIndex = 3;

    assertEquals(3, app.SHADE.get_PAL_type());
  }

  @Test
  void getPALType_usesTheFacesAreaPaletteForVertexAreaShade () {
    app.WIN3D.shadingMode = app.SHADE.Face_Area;
    app.allFaces.areaColorScaleIndex = 9;

    assertEquals(9, app.SHADE.get_PAL_type());
  }

  @Test
  void getPALType_usesTheFacesPhaseRatioPaletteForVertexPhaseRatioShade () {
    app.WIN3D.shadingMode = app.SHADE.Face_PhaseRatio;
    app.allFaces.phaseRatioColorScaleIndex = 12;

    assertEquals(12, app.SHADE.get_PAL_type());
  }

  // Face_PhaseRatioOverlay shares the exact same colorScale triple as
  // Face_PhaseRatio above (shade.pde's own comment on why) - only the
  // geometry it's painted onto differs (build_win3DCache(), faces.pde),
  // nothing this class is responsible for.
  @Test
  void getPALType_usesTheFacesPhaseRatioPaletteForPhaseRatioOverlayShadeToo () {
    app.WIN3D.shadingMode = app.SHADE.Face_PhaseRatioOverlay;
    app.allFaces.phaseRatioColorScaleIndex = 12;

    assertEquals(12, app.SHADE.get_PAL_type());
  }

  @Test
  void getPALType_isZeroForAPlainSurfaceShadeMode () {
    app.WIN3D.shadingMode = app.SHADE.Surface_White;
    assertEquals(0, app.SHADE.get_PAL_type());
  }

  @Test
  void getPALDirection_usesTheActivePaletteForSolarShadeAndActiveImpact () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.allFaces.activeColorScaleDirection = 1;

    assertEquals(1, app.SHADE.get_PAL_direction());
  }

  @Test
  void getPALDirection_usesTheSolidsPaletteForVertexSolidShade () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solid;
    app.allSolids.colorScaleDirection = -1;

    assertEquals(-1, app.SHADE.get_PAL_direction());
  }

  @Test
  void getPALDirection_usesTheFacesAreaPaletteForVertexAreaShade () {
    app.WIN3D.shadingMode = app.SHADE.Face_Area;
    app.allFaces.areaColorScaleDirection = -1;

    assertEquals(-1, app.SHADE.get_PAL_direction());
  }

  @Test
  void getPALDirection_usesTheFacesPhaseRatioPaletteForVertexPhaseRatioShade () {
    app.WIN3D.shadingMode = app.SHADE.Face_PhaseRatio;
    app.allFaces.phaseRatioColorScaleDirection = -1;

    assertEquals(-1, app.SHADE.get_PAL_direction());
  }

  @Test
  void getPALDirection_usesTheFacesPhaseRatioPaletteForPhaseRatioOverlayShadeToo () {
    app.WIN3D.shadingMode = app.SHADE.Face_PhaseRatioOverlay;
    app.allFaces.phaseRatioColorScaleDirection = -1;

    assertEquals(-1, app.SHADE.get_PAL_direction());
  }

  @Test
  void getPALDirection_defaultsToOneForAPlainSurfaceShadeMode () {
    app.WIN3D.shadingMode = app.SHADE.Surface_White;
    assertEquals(1, app.SHADE.get_PAL_direction());
  }

  @Test
  void getPALMultiplier_usesTheActivePaletteForSolarShadeAndActiveImpact () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.allFaces.activeColorScaleFactor = 1;

    assertEquals(1f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_usesTheSolidsPaletteForVertexSolidShade () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solid;
    app.allSolids.colorScaleFactor = 0.5f;

    assertEquals(0.5f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_usesTheFacesAreaPaletteForVertexAreaShade () {
    app.WIN3D.shadingMode = app.SHADE.Face_Area;
    app.allFaces.areaColorScaleFactor = 0.02f;

    assertEquals(0.02f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_usesTheFacesPhaseRatioPaletteForVertexPhaseRatioShade () {
    app.WIN3D.shadingMode = app.SHADE.Face_PhaseRatio;
    app.allFaces.phaseRatioColorScaleFactor = 1.5f;

    assertEquals(1.5f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_usesTheFacesPhaseRatioPaletteForPhaseRatioOverlayShadeToo () {
    app.WIN3D.shadingMode = app.SHADE.Face_PhaseRatioOverlay;
    app.allFaces.phaseRatioColorScaleFactor = 1.5f;

    assertEquals(1.5f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_defaultsToOneForAPlainSurfaceShadeMode () {
    app.WIN3D.shadingMode = app.SHADE.Surface_White;
    assertEquals(1f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  // ================= get_PAL_multiplier (hour-range scaling) =============
  // The vertex/face coloring counterpart to WIN3D's own palette legend -
  // both read the same allFaces colorScale fields and must apply the same
  // restricted-hour-range adjustment (STUDY.paletteColorScaleMultiplier())
  // so a surface's actual color and the legend it's read against never
  // drift apart.

  @Test
  void getPALMultiplier_solarShade_defaultRange_isUnchanged () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.STUDY.startHour = 0;
    app.STUDY.endHour = 23;
    app.allFaces.activeColorScaleFactor = 0.625f;

    assertEquals(0.625f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_solarShade_singleHourRange_isScaledUp () {
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    app.STUDY.startHour = 12;
    app.STUDY.endHour = 12;
    app.allFaces.activeColorScaleFactor = 0.625f;

    assertEquals(0.625f * 12f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_globalSolar_passive_threeHourRange_isScaledUp () {
    app.WIN3D.shadingMode = app.SHADE.Global_Solar;
    app.WIN3D.impactTypeIndex = app.Impact_PASSIVE;
    app.STUDY.startHour = 11;
    app.STUDY.endHour = 13; // 3 hours
    app.allFaces.passiveColorScaleFactor = 0.16f;

    assertEquals(0.16f * 4f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }

  @Test
  void getPALMultiplier_nonSolarShadeMode_unaffectedByARestrictedHourRange () {
    // Vertex_Solid's own colorScaleFactor has nothing to do with solar
    // energy, so a restricted hour range (which only matters for the
    // day-extrapolated solar quantities) must leave it untouched.
    app.WIN3D.shadingMode = app.SHADE.Vertex_Solid;
    app.STUDY.startHour = 12;
    app.STUDY.endHour = 12;
    app.allSolids.colorScaleFactor = 2.0f;

    assertEquals(2.0f, app.SHADE.get_PAL_multiplier(), 0.0001f);
  }
}
