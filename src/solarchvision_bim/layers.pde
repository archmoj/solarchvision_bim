LAYER LAYER_ceilingsky = new LAYER(
  0.1,
  0,
  0,
  "m",
  "Ceiling Height",
  "Hauteur sous plafond",
  ""
);

LAYER LAYER_cloudcover = new LAYER(
  10.0,
  0,
  0,
  "tenth",
  "Total Cloud Cover",
  "Couvert nuageux total",
  "TCDC"
);

LAYER LAYER_winddir = new LAYER(
  100.0 / 360.0,
  0,
  0,
  "°",
  "Surface Wind Direction",
  "Direction du vent à la surface",
  "WDIR-SFC"
);

LAYER LAYER_windspd = new LAYER(
  2.5,
  0,
  0,
  "km/h",
  "Surface Wind Speed",
  "Vitesse du vent à la surface",
  "WIND-SFC"
);

LAYER LAYER_pressure = new LAYER(
  2.0,
  -1000,
  1,
  "hPa",
  "Mean Sea Level Pressure",
  "Pression moyenne au niveau de la mer",
  "MSLP"
);

LAYER LAYER_drybulb = new LAYER(
  2.5,
  0,
  1,
  "°C",
  "Surface Air Temperature",
  "Température de l'air à la surface",
  "TMP-SFC"
);

LAYER LAYER_relhum = new LAYER(
  1.0,
  0,
  0,
  "%",
  "Surface Relative Humidity",
  "Humidité relative à la surface",
  "RELH-SFC"
);

LAYER LAYER_dirnorrad = new LAYER(
  0.1,
  0,
  0,
  "W/m²",
  "Direct Normal Radiation",
  "Rayonnement direct normal",
  ""
);

LAYER LAYER_difhorrad = new LAYER(
  0.1,
  0,
  0,
  "W/m²",
  "Diffuse Horizontal Radiation",
  "Diffus rayonnement horizontal",
  ""
);

LAYER LAYER_glohorrad = new LAYER(
  0.1,
  0,
  0,
  "W/m²",
  "Global Horizontal Radiation",
  "Rayonnement global horizontal",
  ""
);

LAYER LAYER_direffect = new LAYER(
  0.0025,
  0,
  1,
  "W°C/m²",
  "Direct Normal Effect",
  "Effet direct normal",
  ""
);

LAYER LAYER_difeffect = new LAYER(
  0.0025,
  0,
  1,
  "W°C/m²",
  "Diffuse Normal Effect",
  "Effet diffus normal",
  ""
);

LAYER LAYER_precipitation = new LAYER(
  4.0,
  0,
  0,
  "mm",
  "Surface Accumulated Precipitation",
  "Précipitations accumulées à la surface",
  "APCP-SFC"
);

// The 5 layers below are grib2_solarchvision-only (via "Use Collection of
// Forecasts" / load_gribForecast() in loadGribForecast.pde) - NAEFS has no
// equivalent field for any of them. name="" for all 5, same convention as
// LAYER_ceilingsky/dirnorrad/difhorrad/glohorrad/direffect/difeffect above:
// downloadNAEFS.pde/updateNAEFS.pde both skip a layer whose name is empty,
// so this keeps NAEFS's own download/update loop from trying (and failing)
// to fetch a field that only exists in the grib2_solarchvision export.
// Units are the raw GRIB2 ones, unconverted, per design decision. The
// verticalUnitScale/Offset/NegativePadding values (display/graph-axis
// scaling only, no effect on decoded data) are a first-pass guess, not
// tuned against a real rendered chart yet.

// These 4 switched from a rate to a 3-hour accumulation (matching the
// app's existing 3h XML export/import step) after the rate fields
// (RPRATE/SPRATE/FPRATE/IPRATE) turned out to be a dead end - confirmed
// against NCEP's own table but not actually produced by any domain this
// project uses. A live MSC Datamart listing (2026-12-06, 00Z run, fcst
// hour 3) confirmed real accumulated-by-type fields do exist on GDPS/RDPS
// ("Rain-Accum3h"/"Snow-Accum3h"/"FreezingRain-Accum3h"/"IcePellets-
// Accum3h") and on HRDPS ("WEARN-Accum1h" etc. - no 3h variant exists
// there, so HRDPS falls back to its finest available window, 1h). See
// vendor App.java's DATA_ParameterLevel/getGrib2Filename for the per-
// domain field names. NOAA side has no confirmed per-type accumulation
// except snow (WEASD, wired to this same LAYER_snowaccum) - rain/
// freezing-rain/ice-pellets stay empty there, consistent with this
// project's "per domain, not unified" acceptance of uneven coverage.
LAYER LAYER_rainaccum = new LAYER(
  4.0,
  0,
  0,
  "mm",
  "Surface Accumulated Rain",
  "Pluie accumulée à la surface",
  ""
);

LAYER LAYER_snowaccum = new LAYER(
  4.0,
  0,
  0,
  "mm",
  "Surface Accumulated Snow",
  "Neige accumulée à la surface",
  ""
);

LAYER LAYER_freezingrainaccum = new LAYER(
  4.0,
  0,
  0,
  "mm",
  "Surface Accumulated Freezing Rain",
  "Pluie verglaçante accumulée à la surface",
  ""
);

LAYER LAYER_icepelletsaccum = new LAYER(
  4.0,
  0,
  0,
  "mm",
  "Surface Accumulated Ice Pellets",
  "Granules de glace accumulés à la surface",
  ""
);

LAYER LAYER_visibility = new LAYER(
  0.01,
  0,
  0,
  "m",
  "Surface Visibility",
  "Visibilité à la surface",
  ""
);

LAYER LAYER_developed = new LAYER(
  1,
  0,
  0,
  "",
  "",
  "",
  ""
);

LAYER[] allLayers = {
  LAYER_ceilingsky,
  LAYER_cloudcover,
  LAYER_winddir,
  LAYER_windspd,
  LAYER_pressure,
  LAYER_drybulb,
  LAYER_relhum,
  LAYER_dirnorrad,
  LAYER_difhorrad,
  LAYER_glohorrad,
  LAYER_direffect,
  LAYER_difeffect,
  LAYER_precipitation,
  LAYER_rainaccum,
  LAYER_snowaccum,
  LAYER_freezingrainaccum,
  LAYER_icepelletsaccum,
  LAYER_visibility,
  LAYER_developed
};

int developLayerId = 0;
int currentLayerId = 0;
String CurrentLayer_unit = allLayers[0].unit;
String CurrentLayer_name = allLayers[0].name;
String[] CurrentLayer_descriptions = {
  allLayers[0].descriptions[Language_EN],
  allLayers[0].descriptions[Language_FR]
};

void changeCurrentLayerTo (int new_id) {

  STUDY.verticalUnitScale = allLayers[new_id].verticalUnitScale;
  STUDY.verticalUnitOffset = allLayers[new_id].verticalUnitOffset;
  STUDY.verticalNegativePadding = allLayers[new_id].verticalNegativePadding;

  developLayerId = new_id;
  currentLayerId = new_id;

  CurrentLayer_unit = allLayers[new_id].unit;
  CurrentLayer_name = allLayers[new_id].name;
  CurrentLayer_descriptions[Language_EN] = allLayers[new_id].descriptions[Language_EN];
  CurrentLayer_descriptions[Language_FR] = allLayers[new_id].descriptions[Language_FR];

}
