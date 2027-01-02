import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// load_gribForecast() (loadGribForecast.pde) was untested - parses a real
// grib2_solarchvision export: projects/test/data/GRIB2/2026120600_TORONTO_
// PEARSON_INTL_ON_CA_all-models.xml, trimmed from a real CI artifact
// (85f97218-all-models-xml-output-bim.zip, Toronto) down to its ring0
// samples at forecast_hour=6 only - ring1/ring2 and every other hour are
// read by nothing here, so dropping them shrinks the fixture ~380x
// (26.7MB -> ~69KB, comparable to LoadEnsembleForecastTest.java's own NAEFS
// fixture) without losing anything load_gribForecast() itself looks at.
// Confirmed by direct inspection before trimming: 47 distinct (model_id,
// member) combinations survive (5 deterministic domains + GEPS's and
// REPS's own 21 members each - the same 5+21+21=47 composition NAEFS's
// own 21+1+21=43 uses, just without a deterministic GEM/NCEP-style member
// baked into GEPS/REPS themselves), across all 16 of the file's own real
// <head> parameter ids - including the 2 ambiguous pressure ids and 3
// ambiguous cloud-cover ids this loader is supposed to skip (this run's
// own <head> also carries real samples for a few params - visibility,
// snow water-equivalent, precip rates - that an earlier fixture only had
// a hand-crafted synthetic case for; see synthetic_new_params_test.xml
// below, still kept as-is since it exercises precip *accumulation* ids
// this real run doesn't publish).
class LoadGribForecastTest {

  private solarchvision_bim app;
  private static final float EPS = 0.01f;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.sketchPath(); // see LoadClimateTypicalYearTest.java's own comment on why
  }

  private String realGribFixturePath () {
    return System.getProperty("user.dir") + "/projects/test/data/GRIB2/2026120600_TORONTO_PEARSON_INTL_ON_CA_all-models.xml";
  }

  @Test
  void loadsTheRealGribFile_withoutThrowing () {
    assertDoesNotThrow(() -> app.load_gribForecast(realGribFixturePath()));
  }

  @Test
  void growsTheSharedArray_toExactlyThe47DistinctModelMemberSlots () {
    assertNull(app.ensembleForecastValues); // nothing loaded yet in a fresh app

    app.load_gribForecast(realGribFixturePath());

    assertEquals(1, app.ensembleForecastStart);
    assertEquals(47, app.ensembleForecastEnd);
    assertEquals(47, app.ensembleForecastValues[0][0][0].length);
    assertEquals(47, app.ensembleForecastFlags[0][0][0].length);
  }

  @Test
  void firstComeFirstServed_GDPS_getsSlot0_GEPSMember0_getsSlot1 () {
    app.load_gribForecast(realGribFixturePath());

    // The fixture's own first <sample> is GDPS (deterministic, no
    // member=); its first GEPS sample is member="0" - both for
    // Temperature (param "0|0|0|103" -> LAYER_drybulb), valid_time
    // "2026120606" -> THE_YEAR=2026,MONTH=12,DAY=06,HOUR=06. Same
    // STATION.getTimezoneLongitude()-based shift load_NAEFS() (and this
    // loader) both use: now_i = 6 - int(-(-75)/15) = 6 - 5 = 1, for
    // STATION's own real bare-construction default (-75, Toronto).
    int i = 1;
    int j = app.TIME.convert2Date(12, 6);

    assertEquals(1.06f, app.ensembleForecastValues[i][j][app.LAYER_drybulb.id][0], EPS, "GDPS (k=0)");
    assertEquals(0.00f, app.ensembleForecastValues[i][j][app.LAYER_drybulb.id][1], EPS, "GEPS member 0 (k=1)");
  }

  @Test
  void windSpeed_isConvertedFromMetresPerSecondToKmPerHour () {
    app.load_gribForecast(realGribFixturePath());

    int i = 1;
    int j = app.TIME.convert2Date(12, 6);

    // The fixture's own first GDPS Wind Speed sample (param "0|2|1|103")
    // is 3.34 (its <head> declares unit="m s-1") - LAYER_windspd's own
    // declared unit is km/h (layers.pde), so this loader multiplies by
    // 3.6 rather than writing the raw m/s value straight through the
    // way the other 4 mapped params do.
    assertEquals(3.34f * 3.6f, app.ensembleForecastValues[i][j][app.LAYER_windspd.id][0], EPS);
  }

  @Test
  void ambiguousPressureParams_areNeverWritten () {
    app.load_gribForecast(realGribFixturePath());

    int i = 1;
    int j = app.TIME.convert2Date(12, 6);

    // "0|3|1|101"/"0|3|198|101" (both plausibly LAYER_pressure) are the
    // fixture's own 2 still-ambiguous ids - neither has a
    // _gribParamLayer() mapping, so every slot stays exactly as
    // setDataFlags'/update_NAEFS's own fresh-array default leaves it.
    for (int k = 0; k < app.ensembleForecastValues[i][j][app.LAYER_pressure.id].length; k++) {
      assertFalse(app.is_defined(app.ensembleForecastValues[i][j][app.LAYER_pressure.id][k]), "LAYER_pressure k=" + k);
    }
  }

  @Test
  void cloudCover_mapsAllThreeSurfaceTypeIds_convertedFromPercentToTenths () {
    app.load_gribForecast(realGribFixturePath());

    int i = 1;
    int j = app.TIME.convert2Date(12, 6);

    // "0|6|1|1"/"0|6|1|10"/"0|6|1|200" all three now map to
    // LAYER_cloudcover (_gribParamLayer()'s own comment: each id is used
    // by a disjoint set of models, never more than one id per model - not
    // three competing candidates for one slot), converted from the raw
    // file's declared "%" (0-100) to LAYER_cloudcover's own "tenth"
    // (0-10) unit. GDPS (k=0, "0|6|1|1") is 58.61%; GEPS member 0 (k=1,
    // "0|6|1|200") is 60.90% - same slot ordering
    // firstComeFirstServed_GDPS_getsSlot0_GEPSMember0_getsSlot1() already
    // established for LAYER_drybulb.
    assertEquals(5.861f, app.ensembleForecastValues[i][j][app.LAYER_cloudcover.id][0], EPS, "GDPS (k=0)");
    assertEquals(6.090f, app.ensembleForecastValues[i][j][app.LAYER_cloudcover.id][1], EPS, "GEPS member 0 (k=1)");
  }

  @Test
  void aSecondLoad_appendsANewSetOfSlots_ratherThanReplacingTheFirst () {
    // Known phase-1 limitation (loadGribForecast.pde's own comment on
    // load_gribForecast()): there's no k->(domain, member) legend yet to
    // recognize "this is the same file reloaded", so a second load just
    // keeps growing the array. Documented here as a test specifically so
    // a future fix either removes this test or changes what it asserts,
    // rather than this behavior silently drifting unnoticed.
    app.load_gribForecast(realGribFixturePath());
    assertEquals(47, app.ensembleForecastEnd);

    app.load_gribForecast(realGribFixturePath());
    assertEquals(94, app.ensembleForecastEnd);

    // The first load's own GDPS (k=0) value survives the second load's
    // growth untouched - growing copies forward every existing slot
    // rather than reallocating fresh.
    int i = 1;
    int j = app.TIME.convert2Date(12, 6);
    assertEquals(1.06f, app.ensembleForecastValues[i][j][app.LAYER_drybulb.id][0], EPS);
  }


  // --- Snow/rain/freezing-rain/ice-pellets accumulation + visibility ---
  //
  // synthetic_new_params_test.xml is hand-crafted, not real model output -
  // no real export containing these fields exists yet (see
  // GLOBAL_AND_HIGH_RESOLUTION_FORECASTS.md). These tests only confirm
  // _gribParamLayer()'s discipline|category|number-only matching (for the
  // one that has a mapping) and the deliberate non-matching (for the ones
  // that don't) are wired correctly on this side; they say nothing about
  // whether the vendor's own decode wiring for these fields is right -
  // that needs a real run against live data.

  private String syntheticNewParamsFixturePath () {
    return System.getProperty("user.dir") + "/projects/test/data/GRIB2/synthetic_new_params_test.xml";
  }

  @Test
  void loadsTheSyntheticNewParamsFile_withoutThrowing () {
    assertDoesNotThrow(() -> app.load_gribForecast(syntheticNewParamsFixturePath()));
  }

  @Test
  void snowAccumAndVisibility_matchByTripleAlone_ignoringTheFixturesOwnSurfaceType () {
    app.load_gribForecast(syntheticNewParamsFixturePath());

    int i = 1;
    int j = app.TIME.convert2Date(12, 5);

    // The fixture deliberately uses surface type "1" for both - different
    // from any of the already-confirmed params' own surface types - to
    // demonstrate the match isn't depending on a specific 4th component.
    // Both values pass straight through unconverted (decisions: "no
    // categorical", "maintain the unit").
    assertEquals(1.20f, app.ensembleForecastValues[i][j][app.LAYER_snowaccum.id][0], EPS, "snow accumulation (WEASD, 0|1|13)");
    assertEquals(24140.50f, app.ensembleForecastValues[i][j][app.LAYER_visibility.id][0], EPS, "visibility");

    // The fixture's one Temperature sample (an already-confirmed param,
    // exact-match on its own full id including surface type) still lands
    // correctly alongside these in the same load.
    assertEquals(11.04f, app.ensembleForecastValues[i][j][app.LAYER_drybulb.id][0], EPS, "drybulb (pre-existing mapping, unaffected)");
  }

  @Test
  void rainFreezingRainIcePelletsAccum_stayUnmapped_untilARealParamIdIsConfirmed () {
    app.load_gribForecast(syntheticNewParamsFixturePath());

    int i = 1;
    int j = app.TIME.convert2Date(12, 5);

    // The fixture's "0|1|196|1"/"0|1|197|1"/"0|1|198|1" placeholder ids
    // have no _gribParamLayer() mapping (see that method's own comment on
    // why) - every slot of all 3 layers stays exactly as setDataFlags'/
    // update_NAEFS's own fresh-array default leaves it, same treatment as
    // the real fixture's ambiguous pressure/cloud-cover ids.
    for (int k = 0; k < app.ensembleForecastValues[i][j][app.LAYER_rainaccum.id].length; k++) {
      assertFalse(app.is_defined(app.ensembleForecastValues[i][j][app.LAYER_rainaccum.id][k]), "LAYER_rainaccum k=" + k);
      assertFalse(app.is_defined(app.ensembleForecastValues[i][j][app.LAYER_freezingrainaccum.id][k]), "LAYER_freezingrainaccum k=" + k);
      assertFalse(app.is_defined(app.ensembleForecastValues[i][j][app.LAYER_icepelletsaccum.id][k]), "LAYER_icepelletsaccum k=" + k);
    }
  }
}
