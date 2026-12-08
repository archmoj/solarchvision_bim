package grib2_solarchvision;


import processing.core.*;
import processing.data.*;
import processing.event.*;
import processing.pdf.*;

import gifAnimation.*;

import java.util.Arrays;
import java.util.Calendar;
import java.util.LinkedHashSet;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.awt.image.DataBufferByte;

import java.nio.ByteBuffer;
import com.sun.jna.Memory;

import edu.ucar.unidata.compression.jna.libaec.LibAec;
import edu.ucar.unidata.compression.jna.libaec.LibAec.AecStream;

import ucar.jpeg.jj2000.j2k.decoder.Grib2JpegDecoder;

import java.io.File;
import java.io.IOException;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;

public class App extends PApplet {

  static int SOLARCHVISION_H_Pixel = 750;
  static int SOLARCHVISION_W_Pixel = PApplet.parseInt(SOLARCHVISION_H_Pixel * 2.0f);

  static float MessageSize =  12.0f;

  static int SOLARCHVISION_A_Pixel = 0; // menu bar
  static int SOLARCHVISION_B_Pixel = PApplet.parseInt(3.0f * MessageSize); // tool bar
  static int SOLARCHVISION_C_Pixel = PApplet.parseInt(3.0f * MessageSize); // command bar
  static int SOLARCHVISION_D_Pixel = PApplet.parseInt(7.5f * MessageSize); // time bar

  static float initialZoom = 1; //2;
  static float initialCenX = 0; //0.5f;
  static float initialCenY = 0; //0.25f;

  public void settings() {
    size(
      SOLARCHVISION_W_Pixel,
      SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel + SOLARCHVISION_D_Pixel,
      P2D
    );
  }

  static public void main(String[] passedArgs) {
    String[] appletArgs = new String[] { "grib2_solarchvision.App" };

    if (passedArgs == null || passedArgs.length == 0) {
      passedArgs = new String[] {
        //"domain=NAM11",
        //"domain=NAM12",
        //"domain=NAM32",
        //"domain=HRRR",
        //"domain=GFS",
        //"domain=GEFS",
        //"domain=GEPS",
        //"domain=REPS",
        //"domain=GDPS",
        "domain=RDPS",
        //"domain=HRDPS",
        //"domain=GDWPS",
        //"domain=Lake-Erie",
        //"domain=Lake-Huron-Michigan",
        //"domain=Lake-Ontario",
        //"domain=Lake-Superior",
        //"domain=RDWPS",
        //"domain=RDPA",
        //"domain=HRDPA",

        //"year="  + nf(year() , 4),
        //"month=" + nf(month(), 2),
        //"day="   + nf(day()  , 2)

        "run=00Z",
        "begin=0",
        "end=3",
        "step=24",

        //"layers+=swellwavesheight",
        //"layers+=windwavesheight",
        //"layers+=swellwavesheight",
        //"layers+=combwavesheight",
        //"layers+=peakwaveperiod",
        //"layers+=windwaveperiod",
        //"layers+=swellwaveperiod",

        //"layers+=flowXmeanpressure",
        "layers+=flowXprecipitation",

        "layers:=windU",
        "layers:=windV",

        "layers+=precipitation",
        //"layers+=drybulb",
        //"layers:=meanpressure",
        //"layers+=cloudcover",
        //"layers+=albedo",
        //"layers+=glohorrad",
        //"layers+=difhorrad",
        //"layers+=dirnorrad",
        //"layers+=dirnoreff",
        //"layers+=south00",
        //"layers+=windspd",

        //"layers+=pastprecip",

        "levels+=surface",

        "auto=USER",
        //"auto=GIF",

        //"tmpdir=/home/solarch/org/grib2_solarchvision/temp/",
        //"outdir=/home/solarch/org/grib2_solarchvision/screenshot/",

        //"DEBUG=1",
      };
    }

    println("BaseFolder: " + BaseFolder);

    println("args:");
    println(Arrays.toString(passedArgs));

    parseArgs(passedArgs);

    println("Launching app...");

    PApplet.main(concat(appletArgs, passedArgs));
  }

  static String BaseFolder = System.getProperty("user.dir") + "/..";

  boolean log = false;

  String[] asciiTable = {"NUL", "SOH", "STX", "ETX", "EOT", "ENQ", "ACK", "BEL", "BS", "HT", "LF", "VT", "FF", "CR", "SO", "SI", "DLE", "DC1", "DC2", "DC3", "DC4", "NAK", "SYN", "ETB", "CAN", "EM", "SUB", "ESC", "FS", "GS", "RS", "US"};

  void cout (int c) {
    if (!log) return;
    if (c > 31) {
      _print(PApplet.parseChar(c));
    }
    else {
      // _print("[" + asciiTable[c] + "]");
      _print("_");
    }
  }

  void sout(String a) {
    if (log) {
      _println(a);
    }
  }

  String[] getfiles (String _Folder) {
    sout("IN='" + _Folder + "'");

    File dir = new File(_Folder);

    String[] filenames = dir.list();

    if (filenames == null) {
      filenames = new String [0];
    }

    sout("[");
    for (int i = 0; i < filenames.length; i++) {
      sout("\t'" + filenames[i] + "'");
    }
    sout("]");

    return filenames;
  }

  static String CITIES_Coordinates = BaseFolder + "/input/coordinate/cities.txt";
  static String COUNTRY_Coordinates = BaseFolder + "/input/coordinate/boundaries.txt";
  static String SHOP_Coordinates = BaseFolder + "/input/coordinate/shop.csv";

  static String TempFolder = BaseFolder + "/temp/";
  static String OutputFolder = BaseFolder + "/output/";

  static String Jpeg2000Folder = TempFolder + "jp2/";
  static String PngFolder = TempFolder + "png/";
  static String CcsdsFolder = TempFolder + "ccsds/";

  static String RECENT_OBSERVED_directory = TempFolder + "swob/";
  String[] RECENT_OBSERVED_XML_Files = getfiles(RECENT_OBSERVED_directory);
  int Download_RECENT_OBSERVED = 1;

  int numberOfNearestStations_RECENT_OBSERVED = 1063; // <<<<<<<
  int[] nearest_Station_RECENT_OBSERVED_id = new int [numberOfNearestStations_RECENT_OBSERVED];
  float[] nearest_Station_RECENT_OBSERVED_dist = new float [numberOfNearestStations_RECENT_OBSERVED];

  PImage[] EARTH_IMAGES;
  float[][] EARTH_IMAGES_BoundariesX;
  float[][] EARTH_IMAGES_BoundariesY;
  String EARTH_IMAGES_Path = BaseFolder + "/input/earth_map";
  String[] EARTH_IMAGES_Filenames = sort(getfiles(EARTH_IMAGES_Path));

  final int STAT_N_Base = 0;

  final int STAT_N_MidLow = 1;
  final int STAT_N_Middle = 2;
  final int STAT_N_MidHigh = 3;

  final int STAT_N_M25 = 4;
  final int STAT_N_M50 = 5;
  final int STAT_N_M75 = 6;

  final int STAT_N_Min = 7;
  final int STAT_N_Ave = 8;
  final int STAT_N_Max = 9;

  final int STAT_N_SpecialMention = 10;

  String[] STAT_N_Title = {
    "Base Scenarios ",

    "Mid-LOW*       ",
    "MIDDLE*        ",
    "Mid-HIGH*      ",

    "25th Percentile",
    "50th P.(Median)",
    "75th Percentile",

    "MINIMUM        ",
    "AVERAGE        ",
    "MAXIMUM        ",

    "SPECIAL-MENTION"
  };

  PGraphics pdfExport;
  GifMaker gifExport;

  static final int USER_INT = 0; // User interface
  static final int AUTO_PDF = 1; // Auto PDF
  static final int AUTO_GIF = 2; // Auto GIF
  static final int AUTO_BMP = 3; // Auto BMP
  static final int AUTO_JPG = 4; // Auto JPG
  static final int AUTO_PNG = 5; // Auto PNG
  static final int AUTO_TIF = 6; // Auto TIF
  static final int AUTO_XML = 7; // Auto XML point-sample export

  static int automated = USER_INT;

  static String dataCentre = "";
  static int dataCentreID = 0; // raw GRIB2 Section 1 originating/generating centre code (e.g. 54=CMC, 7=NOAA)

  static int DATA_ModelYear = year();
  static int DATA_ModelMonth = month();
  static int DATA_ModelDay = day();

  static int DATA_ModelRun = -1;
  static int DATA_ModelTime = -1; // i.e. forecast hour
  static int DATA_ModelBegin = -1;
  static int DATA_ModelStep = -1;
  static int DATA_ModelEnd = -1;
  // Defaults for the optional-layer retry/giveup mechanism (see the
  // ATTEMPT/GIVEUP config parsing and DOWNLOAD_DATA_GRID below) -
  // overridable per run via "attempt="/"giveup=" config lines, added
  // 2026-12-06.
  static int DATA_OptionalAttempt = 2;
  static int DATA_OptionalGiveup = 3;

  static int[] DATA_allStatistics = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10}; // 0:Base 1:Mid-Low 2:Middle 3:Mid-High 4:25th-Percentile 5:Median 6:75th-Percentile 7:Minimum 8:Average 9:Maximum 10:Spetial-Mention

  static int DATA_numLevels = -1;
  static int DATA_numLayers = -1;
  static int DATA_numMembers = -1;
  static int DATA_numTimes = -1; // download n grib2 files in front

  static final int DOMAIN_PROPERTY00 = 0; // desirable name for model outside program
  static final int DOMAIN_PROPERTY01 = 1; // type of model
  static final int DOMAIN_PROPERTY02 = 2;
  static final int DOMAIN_PROPERTY03 = 3;
  static final int DOMAIN_PROPERTY04 = 4;
  static final int DOMAIN_PROPERTY05 = 5;
  static final int DOMAIN_PROPERTY06 = 6;
  static final int DOMAIN_PROPERTY07 = 7;
  static final int DOMAIN_PROPERTY08 = 8;
  static final int DOMAIN_PROPERTY09 = 9;
  static final int DOMAIN_PROPERTY10 = 10;
  static final int DOMAIN_PROPERTY11 = 11;

  static String[][] DATA_allDomains = {
    { "CanSIPS", "CanSIPS", "CMC", "https://dd.weather.gc.ca/", "model_cansips/100km/forecast", "MSC_CanSIPS", "LatLon1.0", ".grib2", "100", "40", "1", "1" },

    { "GEPS", "GEPS", "CMC", "https://dd.weather.gc.ca/", "ensemble/geps/grib2/raw", "CMC_geps-raw", "latlon0p5x0p5", "_allmbrs.grib2", "100", "21", "6", "384" },

    { "REPS", "REPS", "CMC", "https://dd.weather.gc.ca/", "ensemble/reps/10km/grib2", "MSC_REPS", "RLatLon0.09x0.09", ".grib2", "15", "21", "3", "72" },

    { "GDPS", "GDPS", "CMC", "https://dd.weather.gc.ca/", "model_gdps/15km", "MSC_GDPS", "LatLon0.15", ".grib2", "25", "1", "1", "240" },

    // Forecast length updated 54 -> 84 (2026-12-06): confirmed live on
    // the MSC Datamart - today's 00Z RDPS run has forecast-hour folders
    // 000 through 084, not capped at 54. The old 54 was stale relative
    // to what CMC actually publishes now.
    { "RDPS", "RDPS", "CMC", "https://dd.weather.gc.ca/", "model_rdps/10km", "MSC_RDPS", "RLatLon0.09", ".grib2", "10", "1", "1", "84" },

    { "HRDPS", "HRDPS", "CMC", "https://dd.weather.gc.ca/", "model_hrdps/continental/2.5km", "MSC_HRDPS", "RLatLon0.0225", ".grib2", "2.5", "1", "1", "48" },

    { "GDWPS", "GDWPS", "CMC", "https://dd.weather.gc.ca/", "model_gdwps/25km", "MSC_GDWPS", "LatLon0.25", ".grib2", "25", "1", "1", "48" },

    { "Lake-Erie", "RDWPS", "CMC", "https://dd.weather.gc.ca/", "model_rdwps/erie/1km", "MSC_RDWPS-Lake-Erie", "LatLon0.009x0.012", ".grib2", "5", "1", "1", "48" },
    { "Lake-Huron-Michigan", "RDWPS", "CMC", "https://dd.weather.gc.ca/", "model_rdwps/huron-michigan/1km", "MSC_RDWPS-Lake-Huron-Michigan", "LatLon0.009x0.012", ".grib2", "5", "1", "1", "48" },
    { "Lake-Ontario", "RDWPS", "CMC", "https://dd.weather.gc.ca/", "model_rdwps/ontario/1km", "MSC_RDWPS-Lake-Ontario", "LatLon0.009x0.012", ".grib2", "5", "1", "1", "48" },
    { "Lake-Superior", "RDWPS", "CMC", "https://dd.weather.gc.ca/", "model_rdwps/superior/1km", "MSC_RDWPS-Lake-Superior", "LatLon0.009x0.012", ".grib2", "5", "1", "1", "48" },
    { "RDWPS", "RDWPS", "CMC", "https://dd.weather.gc.ca/", "model_rdwps/national/2.5km", "MSC_RDWPS", "RLatLon0.0225", ".grib2", "5", "1", "1", "48" },

    { "RDPA", "RDPA", "CMC", "https://dd.weather.gc.ca/", "model_rdpa/10km", "MSC_RDPA", "RLatLon0.09", ".grib2", "5", "1", "6", "1" },

    { "HRDPA", "HRDPA", "CMC", "https://dd.weather.gc.ca/", "model_hrdpa/2.5km", "MSC_HRDPA", "RLatLon0.0225", ".grib2", "5", "1", "6", "1" },

    { "Montreal-TroisRivieres",               "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres", ".csv", "1", "1", "24", "0" },
/*
    { "Montreal-TroisRivieres-Assomption",    "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-Assomption", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-DuLoup",        "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-DuLoup", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-GreatLakes",    "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-GreatLakes", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-Maskinonge",    "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-Maskinonge", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-Mip",           "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-Mip", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-Nicolet",       "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-Nicolet", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-Richelieu",     "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-Richelieu", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-RiveSudCanal",  "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-RiveSudCanal", ".csv", "1", "1", "24", "0" },
    { "Montreal-TroisRivieres-SaintFrancois", "SHOP", "CMC", "https://collaboration.cmc.ec.gc.ca/cmc/cmoi/", "SHOP/data/csv", "CMC_shop-analysis", "Montreal-TroisRivieres-SaintFrancois", ".csv", "1", "1", "24", "0" },
*/

    { "IFS", "IFS", "ECMWF", "https://data.ecmwf.int/forecasts", "ifs/0p25/oper", "oper", "fc", ".grib2", "9", "1", "3", "360" },

    { "GEFS", "GEFS", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", "_gefs_atmos_0p25s.pl", "gefs", "0p25", "pgrb2s.0p25", "100", "1", "6", "384" },

    { "GFS", "GFS", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", ".pl", "gfs", "0p25", "pgrb2", "25", "1", "1", "384" },

    { "NAM11", "NAM11", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", "_ak.pl", "nam", "awak3d", "grib2", "11", "1", "3", "60" },

    { "NAM12", "NAM12", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", "_conusnest.pl", "nam", "conusnest.hiresf", "grib2", "11", "1", "1", "60" },

    { "NAM32", "NAM32", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", "_na.pl", "nam", "awip32", "grib2", "32", "1", "1", "84" },

    { "RAP", "RAP", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", ".pl", "rap", "awp130pgrbf", "grib2", "13", "1", "1", "18" },

    // Forecast length updated 15 -> 48 (2026-12-06): confirmed live on
    // NOAA's NOMADS directory - today's 00Z HRRR run has hourly files
    // f00 through f48, not capped at 15. The old 15 was stale relative
    // to what NOAA actually publishes for this cycle (48 is HRRR's
    // normal reach on 00/06/12/18Z; other cycles are shorter, but the
    // app always hardcodes run=00Z here anyway - see xml-export.yml).
    { "HRRR", "HRRR", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", "_2d.pl", "hrrr", "wrfsfcf", "grib2", "3", "1", "1", "48" },

    { "GLWU", "GLWU", "NOAA", "https://nomads.ncep.noaa.gov/cgi-bin/filter", ".pl", "glwu", "glwu.grlr_500m", "grib2", "0.5", "1", "1", "23"}
  };

  static int Current_domainID = -1;

  static String[][] DATA_ParameterLevel = {
    // Fixed 2026-12-06: was "APCP-Accum6h_Sfc" (hyphen before "Accum"),
    // which the GDPS/RDPS .replace() chain below never matches (it only
    // matches "APCP_", underscore) - this row passed through unchanged
    // and never matched the real file. Confirmed live on RDPS the same
    // day: the real file is "Precip-Accum6h_Sfc". Renamed to match the
    // naming convention already used for the 3h rows below it
    // ("ARAIN3H_" etc.) - a number+H suffix glued onto the prefix with
    // no hyphen - and paired with a new .replace() rule
    // ("APCP6H_"->"Precip-Accum6h_") in the GDPS/RDPS chain.
    {"APCP6H_Sfc", "", "", "", "", "", "", "", ""},

    {"PRATE_Sfc", "", "", "", "", "", "", "", ""},
    {"APCP_Sfc", "", "", "", "", "", "", "", ""}, // accumuative
    {"ARAIN_Sfc", "", "", "", "", "", "", "", ""}, // accumuative
    {"AFRAIN_Sfc", "", "", "", "", "", "", "", ""}, // accumuative
    {"AICEP_Sfc", "", "", "", "", "", "", "", ""}, // accumuative
    {"ASNOW_Sfc", "", "", "", "", "", "", "", ""}, // accumuative

    // Superseded the RPRATE/SPRATE/FPRATE/IPRATE rate fields that used to
    // be here: those were NCEP's own official field abbreviations
    // (confirmed against
    // nco.ncep.noaa.gov/pmb/docs/grib2/grib2_doc/grib2_table4-2-0-1.shtml)
    // but turned out not to be produced by any domain this project uses
    // (checked against HRRR/NAM/SREF/NARRE's own published inventories).
    // Switched to a 3-hour accumulation instead (matching this app's own
    // 3h XML export/import step), after a live MSC Datamart directory
    // listing (2026-12-06, 00Z run, forecast hour 3) confirmed real
    // accumulated-by-type fields do exist:
    //   - GDPS/RDPS: Rain-Accum3h / FreezingRain-Accum3h /
    //     IcePellets-Accum3h / Snow-Accum3h (confirmed live, this run)
    //   - HRDPS: WEARN-Accum1h / WEAFR-Accum1h / WEAPE-Accum1h /
    //     WEASN-Accum1h (confirmed live, this run - HRDPS has no 3h
    //     variant of these, only 1h or the full since-forecast-start
    //     "-Accum", so it falls back to 1h, the finest available window)
    // The default rows below ("ARAIN3H_Sfc" etc.) are placeholder tokens
    // in this same family as the pre-existing ARAIN_Sfc/AFRAIN_Sfc/
    // AICEP_Sfc/ASNOW_Sfc rows above (LAYER_rain etc.'s own defaults) -
    // getGrib2Filename()'s GDPS/RDPS .replace() chain turns them into the
    // real "...-Accum3h_" names, and its CMC/HRDPS branch overrides F_L
    // outright to the real "WEARN-Accum1h_Sfc" etc. names, the same way
    // it already does for LAYER_rain/freezingrain/icepellets/snow.
    //
    // NOAA side: no equivalent accumulated-by-type field was found for
    // rain/freezing-rain/ice-pellets specifically on any NOAA domain, so
    // those 3 rows are left as-is (will come back empty on NOAA, same as
    // before) - consistent with this project's "per domain, not
    // unified" acceptance of uneven coverage. Snow is the one exception:
    // NOAA's WEASD ("Water Equivalent of Accumulated Snow Depth",
    // 0|1|13) is real and confirmed, so the NOAA substitution block
    // below wires it in for that one row.
    {"ARAIN3H_Sfc", "", "", "", "", "", "", "", ""},
    {"ASNOW3H_Sfc", "", "", "", "", "", "", "", ""},
    {"AFRAIN3H_Sfc", "", "", "", "", "", "", "", ""},
    {"AICEP3H_Sfc", "", "", "", "", "", "", "", ""},

    // VIS is NCEP's own real field (surface, meters) - confirmed present
    // in actual GFS/HRRR inventories, so this one row should work for
    // those 2 domains. CMC's raw GDPS/RDPS/HRDPS downloads (the
    // model_gdps/model_rdps/model_hrdps product line this project
    // actually pulls from) carry no plain Visibility field at all - CMC
    // only publishes it as two separate fields, "Visibility through
    // liquid fog" and "Visibility through ice fog", and only in their
    // separate WEonG product, which isn't what's being downloaded here.
    // So expect this populated for GFS/HRRR, missing for the other 5.
    {"VIS_Sfc", "", "", "", "", "", "", "", ""},

    {"DSWRF_NTAtm", "", "", "", "", "", "", "", ""}, // accumuative
    {"NLWRS_Sfc", "", "", "", "", "", "", "", ""}, // accumuative
    {"NSWRS_Sfc", "", "", "", "", "", "", "", ""}, // accumuative
    {"DLWRF_Sfc", "", "", "", "", "", "", "", ""}, // accumuative
    {"DSWRF_Sfc", "", "", "", "", "", "", "", ""}, // accumuative

    // These 2 rows are positional (this array is indexed by layer ID, in
    // addLayer() declaration order) - LAYER_solaruplong comes before
    // LAYER_solarupshort, so this row (not the next one) is the one that
    // feeds solaruplong. Previously this row was "USWRF_NTAtm" (upward
    // SHORTwave) even though it feeds the "uplong" layer, and the next
    // row was "ULWRF_NTAtm" (upward LONGwave) feeding "upshort" - the two
    // were swapped relative to their names. Fixed 2026-12-06.
    {"ULWRF_NTAtm", "", "", "", "", "", "", "", ""}, // not accumuative W/m2
    {"USWRF_NTAtm", "", "", "", "", "", "", "", ""}, // not accumuative W/m2
    {"SHTFL_Sfc", "", "", "", "", "", "", "", ""}, // not accumuative W/m2
    {"LHTFL_Sfc", "", "", "", "", "", "", "", ""}, // not accumuative W/m2

    {"SHOWA_Sfc", "", "", "", "", "", "", "", ""},
    {"4LFTX_Sfc", "", "", "", "", "", "", "", ""},
    // CAPE/HLCY level fixed 2026-12-06: was "ETAL_10000", a placeholder
    // that never matched anything real. Confirmed live on MSC Datamart
    // the same day that CAPE is "Sfc" on all 3 of GDPS/RDPS/HRDPS, and
    // HLCY is "Sfc" too on HRDPS (not confirmed present at all on
    // GDPS/RDPS - same uneven-per-domain-coverage situation as VIS_Sfc
    // above, so leaving it as "Sfc" is harmless there: still empty, but
    // because the field doesn't exist, not because of a bad level name).
    // Neither CAPE_ nor HLCY_ has a GDPS/RDPS .replace() rule below, so
    // they pass through to the filename unchanged on every CMC domain.
    {"CAPE_Sfc", "", "", "", "", "", "", "", ""},
    {"HLCY_Sfc", "", "", "", "", "", "", "", ""},

    {"WTMP_Sfc", "", "", "", "", "", "", "", ""},
    {"ICEC_Sfc", "", "", "", "", "", "", "", ""},
    {"LAND_Sfc", "", "", "", "", "", "", "", ""},

    {"SNOD_Sfc", "", "", "", "", "", "", "", ""},
    {"WEASD_Sfc", "", "", "", "", "", "", "", ""},

    // TSOIL/VSOILM fixed 2026-12-06: were "DBLL_10c", a level string that
    // doesn't match anything on any domain (also missing the trailing
    // "m"). Confirmed live on MSC Datamart the same day:
    // - GDPS/RDPS publish these translated, as "SoilTemp_DBS-0to10cm"
    //   and "SoilVolumetricWaterContent_DBS-0to10cm" (note "0to10cm",
    //   not a hyphen) - see the 2 new .replace() rules below that turn
    //   this row's "TSOIL_"/"VSOILM_" prefix into those real names.
    // - HRDPS does NOT translate these (its filename branch uses F_L
    //   directly) and uses a different level-string format, "DBS-0-10cm"
    //   (hyphen, not "to"), plus a different field name for soil
    //   moisture, "SOILW_" rather than "VSOILM_" - see the HRDPS-specific
    //   overrides below for both rows.
    {"TSOIL_DBS-0to10cm", "", "", "", "", "", "", "", ""},
    {"VSOILM_DBS-0to10cm", "", "", "", "", "", "", "", ""},

    {""         ,             "",             "",             "", "ABSV_ISBL_1000", "ABSV_ISBL_0850", "ABSV_ISBL_0700", "ABSV_ISBL_0500", "ABSV_ISBL_0250"},
    {""         ,             "",             "",             "", "VVEL_ISBL_1000", "VVEL_ISBL_0850", "VVEL_ISBL_0700", "VVEL_ISBL_0500", "VVEL_ISBL_0250"},
    {"HGT_Sfc",             "",             "",             "",  "HGT_ISBL_1000",  "HGT_ISBL_0850",  "HGT_ISBL_0700",  "HGT_ISBL_0500",  "HGT_ISBL_0250"},

    {"TMP_AGL-2m",    "TMP_AGL-40m",  "TMP_AGL-80m",  "TMP_AGL-120m",  "TMP_ISBL_1000", "TMP_ISBL_0850",  "TMP_ISBL_0700",  "TMP_ISBL_0500",  "TMP_ISBL_0250"},
    {"DPT_AGL-2m",    "DPT_AGL-40m",  "DPT_AGL-80m",  "DPT_AGL-120m",               "",              "",               "",               "",               ""},
    {"DEPR_AGL-2m",  "DEPR_AGL-40m", "DEPR_AGL-80m", "DEPR_AGL-120m", "DEPR_ISBL_1000", "DEPR_ISBL_0850", "DEPR_ISBL_0700", "DEPR_ISBL_0500", "DEPR_ISBL_0250"},
    {"SPFH_AGL-2m",  "SPFH_AGL-40m", "SPFH_AGL-80m", "SPFH_AGL-120m", "SPFH_ISBL_1000", "SPFH_ISBL_0850", "SPFH_ISBL_0700", "SPFH_ISBL_0500", "SPFH_ISBL_0250"},
    {"RH_AGL-2m",      "RH_AGL-40m",   "RH_AGL-80m",   "RH_AGL-120m",   "RH_ISBL_1000",   "RH_ISBL_0850",   "RH_ISBL_0700",   "RH_ISBL_0500",   "RH_ISBL_0250"},

    {"UGRD_AGL-10m", "UGRD_AGL-40m", "UGRD_AGL-80m", "UGRD_AGL-120m", "UGRD_ISBL_1000", "UGRD_ISBL_0850", "UGRD_ISBL_0700", "UGRD_ISBL_0500", "UGRD_ISBL_0250"},
    {"VGRD_AGL-10m", "VGRD_AGL-40m", "VGRD_AGL-80m", "VGRD_AGL-120m", "VGRD_ISBL_1000", "VGRD_ISBL_0850", "VGRD_ISBL_0700", "VGRD_ISBL_0500", "VGRD_ISBL_0250"},
    {"WIND_AGL-10m", "WIND_AGL-40m", "WIND_AGL-80m", "WIND_AGL-120m", "WIND_ISBL_1000", "WIND_ISBL_0850", "WIND_ISBL_0700", "WIND_ISBL_0500", "WIND_ISBL_0250"},
    {"WDIR_AGL-10m", "WDIR_AGL-40m", "WDIR_AGL-80m", "WDIR_AGL-120m", "WDIR_ISBL_1000", "WDIR_ISBL_0850", "WDIR_ISBL_0700", "WDIR_ISBL_0500", "WDIR_ISBL_0250"},

    {"WVDIR_Sfc", "", "", "", "", "", "", "", ""},
    // Fixed 2026-12-06: was "SWDIR_Sfc", which doesn't exist anywhere
    // in GDWPS's live listing. GDWPS/WAVEWATCH III's swell fields use
    // "first swell" (FSWEL) partition naming, confirmed by the real
    // SWHFSWEL (height) and PWPFSWEL (period) rows below - the matching
    // direction field is MWDFSWEL ("MSC_GDWPS_MWDFSWEL_Sfc_..."
    // confirmed live), not SWDIR.
    {"MWDFSWEL_Sfc", "", "", "", "", "", "", "", ""},
    {"WVHGT_Sfc", "", "", "", "", "", "", "", ""},
    {"SWHFSWEL_Sfc", "", "", "", "", "", "", "", ""},
    {"HTSGW_Sfc", "", "", "", "", "", "", "", ""},
    {"PWPER_Sfc", "", "", "", "", "", "", "", ""},
    {"PPERWW_Sfc", "", "", "", "", "", "", "", ""},
    {"PWPFSWEL_Sfc", "", "", "", "", "", "", "", ""},

    {"HG_TGL_0", "", "", "", "", "", "", "", ""},
    {"WVX_TGL_0", "", "", "", "", "", "", "", ""},
    {"WVY_TGL_0", "", "", "", "", "", "", "", ""},
    {"WVMD_TGL_0", "", "", "", "", "", "", "", ""},
    {"WVDR_TGL_0", "", "", "", "", "", "", "", ""},
    {"FRO_TGL_0", "", "", "", "", "", "", "", ""},
    {"VCIS_TGL_0", "", "", "", "", "", "", "", ""},
    {"QSP_TGL_0", "", "", "", "", "", "", "", ""},
    {"TDI_TGL_0", "", "", "", "", "", "", "", ""},
    {"TMPIL_TGL_0", "", "", "", "", "", "", "", ""},

    {"PRMSL_MSL", "", "", "", "", "", "", "", ""},
    {"PRES_Sfc", "", "", "", "", "", "", "", ""},
    {"HGT", "", "", "", "", "", "", "", ""}, // cloud ceiling
    {"HGT", "", "", "", "", "", "", "", ""}, // cloud top
    {"HCDC_Sfc", "", "", "", "", "", "", "", ""},
    {"MCDC_Sfc", "", "", "", "", "", "", "", ""},
    {"LCDC_Sfc", "", "", "", "", "", "", "", ""},
    {"TCDC_Sfc", "", "", "", "", "", "", "", ""},
    {"ALBDO_Sfc", "", "", "", "", "", "", "", ""},

    {"SOLAR_HOR", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_DIF", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_DIR", "", "", "", "", "", "", "", ""}, // to be post-processed

    {"EFFECT_DIR", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"EFFECT_DIF", "", "", "", "", "", "", "", ""}, // to be post-processed

    {"SOLAR_TRK", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_LAT", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_S45", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_S00", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_N00", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_E00", "", "", "", "", "", "", "", ""}, // to be post-processed
    {"SOLAR_W00", "", "", "", "", "", "", "", ""}, // to be post-processed

    {"WPOW_AGL-10m", "WPOW_AGL-40m", "WPOW_AGL-80m", "WPOW_AGL-120m", "WPOW_ISBL_1000", "WPOW_ISBL_0850", "WPOW_ISBL_0700", "WPOW_ISBL_0500", "WPOW_ISBL_0250"}, // to be post-processed

    {"FLOWxONLY_AGL-10m", "FLOWxONLY_AGL-40m", "FLOWxONLY_AGL-80m", "FLOWxONLY_AGL-120m", "FLOWxONLY_ISBL_1000", "FLOWxONLY_ISBL_0850", "FLOWxONLY_ISBL_0700", "FLOWxONLY_ISBL_0500", "FLOWxONLY_ISBL_0250"}, // to be post-processed
    {"FLOWxPRM_AGL-10m",  "FLOWxPRM_AGL-40m",  "FLOWxPRM_AGL-80m",  "FLOWxPRM_AGL-120m",  "FLOWxPRM_ISBL_1000",  "FLOWxPRM_ISBL_0850",   "FLOWxPRM_ISBL_0700",  "FLOWxPRM_ISBL_0500",  "FLOWxPRM_ISBL_0250"}, // to be post-processed
    {"FLOWxPCP_AGL-10m",  "FLOWxPCP_AGL-40m",  "FLOWxPCP_AGL-80m",  "FLOWxPCP_AGL-120m",  "FLOWxPCP_ISBL_1000",  "FLOWxPCP_ISBL_0850",   "FLOWxPCP_ISBL_0700",  "FLOWxPCP_ISBL_0500",  "FLOWxPCP_ISBL_0250"}, // to be post-processed
    {"FLOWxEFF_AGL-10m",  "FLOWxEFF_AGL-40m",  "FLOWxEFF_AGL-80m",  "FLOWxEFF_AGL-120m",  "FLOWxEFF_ISBL_1000",  "FLOWxEFF_ISBL_0850",   "FLOWxEFF_ISBL_0700",  "FLOWxEFF_ISBL_0500",  "FLOWxEFF_ISBL_0250"}, // to be post-processed

  };

  static int num_Levels = 0;
  static int addLevel () {
    num_Levels += 1;
    return(num_Levels - 1);
  }

  static int LEVEL_surface    = addLevel();
  static int LEVEL_40m        = addLevel();
  static int LEVEL_80m        = addLevel();
  static int LEVEL_120m       = addLevel();
  static int LEVEL_ISBL_1000  = addLevel();
  static int LEVEL_ISBL_0850  = addLevel();
  static int LEVEL_ISBL_0650  = addLevel();
  static int LEVEL_ISBL_0450  = addLevel();
  static int LEVEL_ISBL_0250  = addLevel();

  static int num_Layers = 0;
  static int addLayer () {
    num_Layers += 1;
    return(num_Layers - 1);
  }

  static int LAYER_pastprecip         = addLayer();
  static int LAYER_preciprate         = addLayer();
  static int LAYER_precipitation      = addLayer();
  static int LAYER_rain               = addLayer();
  static int LAYER_freezingrain       = addLayer();
  static int LAYER_icepellets         = addLayer();
  static int LAYER_snow               = addLayer();

  // Accumulated precipitation BY TYPE (kg m-2 over a 3-hour window,
  // matching this app's own 3h XML export/import step) - distinct from
  // LAYER_rain/freezingrain/icepellets/snow just above, which are the 0/1
  // categorical "is it happening right now" flags (Code table 4.222,
  // CRAIN/CFRZR/CICEP/CSNOW on NOAA domains, WEARN/WEAFR/WEAPE/WEASN-style
  // codes on CMC ones). These 4 started as a precipitation-RATE-by-type
  // attempt (kg m-2 s-1, WMO numbers 65-68) that turned out not to be
  // produced by any domain this project uses; switched to accumulation
  // after a live MSC Datamart directory listing (2026-12-06) confirmed
  // real accumulated-by-type fields exist on GDPS/RDPS ("Rain-Accum3h"
  // etc.) and HRDPS ("WEARN-Accum1h" etc. - no 3h variant there, so it
  // falls back to 1h). See DATA_ParameterLevel's own comment on these 4
  // rows and getGrib2Filename()'s CMC branch for the real per-domain
  // field names. NOAA side stays unmapped for rain/freezing-rain/ice-
  // pellets (no equivalent field found there); snow is wired to NOAA's
  // own real WEASD field via the NOAA substitution block.
  static int LAYER_rainaccum          = addLayer();
  static int LAYER_snowaccum          = addLayer();
  static int LAYER_freezingrainaccum  = addLayer();
  static int LAYER_icepelletsaccum    = addLayer();

  // Visibility (m, WMO GRIB2 discipline 0 / category 19 / number 0) - same
  // unverified-default caveat as the 4 rate layers above.
  static int LAYER_visibility         = addLayer();

  static int LAYER_solarcomingshort   = addLayer();
  static int LAYER_solarabsrbdlong    = addLayer();
  static int LAYER_solarabsrbdshort   = addLayer();
  static int LAYER_solardownlong      = addLayer();
  static int LAYER_solardownshort     = addLayer();
  static int LAYER_solaruplong        = addLayer();
  static int LAYER_solarupshort       = addLayer();
  static int LAYER_surfsensibleheat   = addLayer();
  static int LAYER_surflatentheat     = addLayer();

  static int LAYER_surfshowalter      = addLayer();
  static int LAYER_surflifted         = addLayer();

  static int LAYER_convpotenergy      = addLayer();
  static int LAYER_surfhelicity       = addLayer();

  static int LAYER_watertemperature   = addLayer();
  static int LAYER_ice                = addLayer();
  static int LAYER_land               = addLayer();

  static int LAYER_depthsnow          = addLayer();
  static int LAYER_watersnow          = addLayer();
  static int LAYER_soiltemperature    = addLayer();
  static int LAYER_soilmoisture       = addLayer();

  static int LAYER_absolutevorticity  = addLayer();
  static int LAYER_verticalvelocity   = addLayer();
  static int LAYER_height             = addLayer();

  static int LAYER_drybulb            = addLayer();
  static int LAYER_dewpoint           = addLayer();
  static int LAYER_depression         = addLayer();
  static int LAYER_spchum             = addLayer();
  static int LAYER_relhum             = addLayer();

  static int LAYER_windU              = addLayer();
  static int LAYER_windV              = addLayer();
  static int LAYER_windspd            = addLayer();
  static int LAYER_winddir            = addLayer();

  static int LAYER_windwavedirtrue    = addLayer();
  static int LAYER_swellwavedirtrue   = addLayer();
  static int LAYER_windwavesheight    = addLayer();
  static int LAYER_swellwavesheight   = addLayer();
  static int LAYER_combwavesheight    = addLayer();
  static int LAYER_peakwaveperiod     = addLayer();
  static int LAYER_windwaveperiod     = addLayer();
  static int LAYER_swellwaveperiod    = addLayer();

  static int LAYER_Water_level_above_mean_sea_level  = addLayer();
  static int LAYER_X_component_of_the_water_velocity = addLayer();
  static int LAYER_Y_component_of_the_water_velocity = addLayer();
  static int LAYER_Modulus_of_the_water_velocity     = addLayer();
  static int LAYER_Direction_of_the_water_velocity   = addLayer();
  static int LAYER_Froude_number                     = addLayer();
  static int LAYER_Shear_of_the_water_velocity       = addLayer();
  static int LAYER_Specific_discharge                = addLayer();
  static int LAYER_Water_Transport_Diffusion_Index   = addLayer();
  static int LAYER_Water_temperature                 = addLayer();

  static int LAYER_meanpressure       = addLayer();
  static int LAYER_surfpressure       = addLayer();
  static int LAYER_cloudceiling       = addLayer();
  static int LAYER_cloudtop           = addLayer();
  static int LAYER_cloudhigh          = addLayer();
  static int LAYER_cloudmiddle        = addLayer();
  static int LAYER_cloudlow           = addLayer();
  static int LAYER_cloudcover         = addLayer();
  static int LAYER_albedo             = addLayer();
  //---------------------------
  static int NumberOfRawDataLayers = LAYER_albedo;
  //---------------------------
  static int LAYER_glohorrad          = addLayer();
  static int LAYER_difhorrad          = addLayer();
  static int LAYER_dirnorrad          = addLayer();
  static int LAYER_dirnoreff          = addLayer();
  static int LAYER_difhoreff          = addLayer();
  static int LAYER_tracker            = addLayer();
  static int LAYER_fixlat             = addLayer();
  static int LAYER_south45            = addLayer();
  static int LAYER_south00            = addLayer();
  static int LAYER_north00            = addLayer();
  static int LAYER_east00             = addLayer();
  static int LAYER_west00             = addLayer();

  static int LAYER_windpower          = addLayer();
  static int LAYER_flowXonly          = addLayer();
  static int LAYER_flowXmeanpressure  = addLayer();
  static int LAYER_flowXprecipitation = addLayer();
  static int LAYER_flowXdirecteffect  = addLayer();

  static boolean[] DATA_recLayers = new boolean[0];
  // Parallel to DATA_allLayers: true for a layer requested as
  // "layers+=?name" / "layers:=?name" (leading "?" right after "=",
  // same position "+="/":=" already occupy as a compound operator). An
  // optional layer whose GRIB2 fetch fails is filled with
  // FLOAT_undefined and logged instead of aborting the whole run -
  // level and time stay non-optional by design, since domain coverage
  // varies by layer, not by level or time. See the fetch loop below
  // (search DATA_optionalLayers) and DATA_skippedOptionalLayers for
  // the end-of-run summary.
  static boolean[] DATA_optionalLayers = new boolean[0];
  // One entry per optional-layer fetch that actually got skipped during
  // this run, built up as the download proceeds and printed as one
  // summary block at the end (search printSkippedOptionalLayersSummary).
  static String[] DATA_skippedOptionalLayers = new String[0];
  static int[] DATA_allLayers = new int[0];
  static int[] DATA_allLevels = new int[0];

  // XML export request stations (auto=XML), one entry per
  // stationAndNearbyPoints+= occurrence: KM search radius, the station's own
  // lat/lon, and its human-readable name (used for the per-location
  // output file and the XML root's own name="..." attribute - see
  // exportRunSamplesXML).
  static float[] DATA_allStationKm  = new float[0];
  static float[] DATA_allStationLat = new float[0];
  static float[] DATA_allStationLon = new float[0];
  static String[] DATA_allStationName = new String[0];

  // cash for ECMWF index files
  static String prev_indexLink = "";
  static String[] prev_indexLines = new String[0];

  static void parseArgs(String[] args) {
    for (int i = 0 ; i < args.length ; i++) {
      String CAP_arg = args[i].toUpperCase();

      int _at = 0;
      int input_int = 0;
      float input_float = 0;
      String input_str = "";
      String[] _tokens;

      _at = CAP_arg.indexOf("DEBUG");
      if (_at == 0) {
        _tokens = split(args[i], '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          debug = input_int;
          println("debug is set to: '" + debug + "'");
        }
      }

      _at = CAP_arg.indexOf("TMPDIR");
      if (_at == 0) {
        _tokens = split(args[i], '=');
        if (_tokens.length > 1) {
          input_str = _tokens[1];
          TempFolder = input_str;
          println("TempFolder is set to: '" + TempFolder + "'");
        }
      }

      _at = CAP_arg.indexOf("OUTDIR");
      if (_at == 0) {
        _tokens = split(args[i], '=');
        if (_tokens.length > 1) {
          input_str = _tokens[1];
          OutputFolder = input_str;
          println("OutputFolder is set to: '" + OutputFolder + "'");
        }
      }

      _at = CAP_arg.indexOf("PREFIX");
      if (_at == 0) {
        _tokens = split(args[i], '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          if(input_int >= 0) {
            outputPrefixDigits = input_int;
            println("outputPrefixDigits is set to: '" + outputPrefixDigits + "'");
          }
        }
      }

      _at = CAP_arg.indexOf("DOMAIN");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_str = _tokens[1];

          Current_domainID = -1;
          for (int q = 0; q < DATA_allDomains.length; q++) {
            if (input_str.equals(DATA_allDomains[q][DOMAIN_PROPERTY00].toUpperCase())) {
              Current_domainID = q;
              println("Domain is set to:", DATA_allDomains[q][DOMAIN_PROPERTY00]);
              break;
            }
          }
        }
      }

      _at = CAP_arg.indexOf("LEVELS+");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_str = _tokens[1];

          int[] newLevel = {-1};

              if (input_str.equals("surface".toUpperCase())) {
                  newLevel[0] = LEVEL_surface;
          }
          else if (input_str.equals("40m".toUpperCase())) {
                  newLevel[0] = LEVEL_40m;
          }
          else if (input_str.equals("80m".toUpperCase())) {
                  newLevel[0] = LEVEL_80m;
          }
          else if (input_str.equals("120m".toUpperCase())) {
                  newLevel[0] = LEVEL_120m;
          }
          else if (input_str.equals("ISBL_1000".toUpperCase())) {
                  newLevel[0] = LEVEL_ISBL_1000;
          }
          else if (input_str.equals("ISBL_0850".toUpperCase())) {
                  newLevel[0] = LEVEL_ISBL_0850;
          }
          else if (input_str.equals("ISBL_0650".toUpperCase())) {
                  newLevel[0] = LEVEL_ISBL_0650;
          }
          else if (input_str.equals("ISBL_0450".toUpperCase())) {
                  newLevel[0] = LEVEL_ISBL_0450;
          }
          else if (input_str.equals("ISBL_0250".toUpperCase())) {
                  newLevel[0] = LEVEL_ISBL_0250;
          }

          if (newLevel[0] != -1) {
            DATA_allLevels = (int[]) concat (DATA_allLevels, newLevel);
          }
        }
      }

      // stationAndNearbyPoints+=KM,LAT,LON[,NAME] - one XML export request
      // station per occurrence. KM first (not LAT,LON,KM) so it can't be
      // misread as an elevation third field. KM=0 collapses that station
      // to its single nearest grid point (ring0 only); KM=-1 is a
      // sentinel requesting ring0+ring1 but never ring2, even on a
      // deterministic domain (see exportRunSamplesXML - ring2 is
      // otherwise included automatically for any KM>0 on a deterministic
      // domain). Any other negative value behaves the same as KM=0 -
      // -1 is the one recognized sentinel, not "any negative". NAME
      // is optional and human-readable (e.g. "Toronto") - every
      // station now gets its own output file (see exportRunSamplesXML)
      // and NAME is what names it and fills the XML root's own
      // name="..." attribute. When omitted, a lat/lon-derived name is
      // used instead so every station still gets a distinct,
      // filesystem-safe name.
      _at = CAP_arg.indexOf("STATIONANDNEARBYPOINTS+");
      if (_at == 0) {
        _tokens = split(args[i], '='); // args[i], not CAP_arg: keep original case/sign of the numbers and the name's own case
        if (_tokens.length > 1) {
          String[] stationTokens = split(_tokens[1], ',');
          if ((stationTokens.length == 3) || (stationTokens.length == 4)) {
            float[] newStationKm  = { PApplet.parseFloat(stationTokens[0]) };
            float[] newStationLat = { PApplet.parseFloat(stationTokens[1]) };
            float[] newStationLon = { PApplet.parseFloat(stationTokens[2]) };
            String[] newStationName = { (stationTokens.length == 4) ?
              stationTokens[3] :
              (stationTokens[1] + "_" + stationTokens[2]) };

            DATA_allStationKm  = (float[]) concat(DATA_allStationKm,  newStationKm);
            DATA_allStationLat = (float[]) concat(DATA_allStationLat, newStationLat);
            DATA_allStationLon = (float[]) concat(DATA_allStationLon, newStationLon);
            DATA_allStationName = (String[]) concat(DATA_allStationName, newStationName);

            println("Added station: name=" + newStationName[0] + " km=" + newStationKm[0] + " lat=" + newStationLat[0] + " lon=" + newStationLon[0]);
          }
          else {
            println("stationAndNearbyPoints+= expects 3 or 4 comma-separated values (KM,LAT,LON[,NAME]), got: " + _tokens[1]);
          }
        }
      }

      String[] layerOptions = {"LAYERS+", "LAYERS:"};
      for (String q : layerOptions) {
        _at = CAP_arg.indexOf(q);
        if (_at == 0) {
          _tokens = split(CAP_arg, '=');
          if (_tokens.length > 1) {
            input_str = _tokens[1];

            // "?" right after "=" marks this layer optional (e.g.
            // "layers+=?cloudhigh") - strip it before matching the
            // name below, same as the rest of this block does.
            boolean layerIsOptional = input_str.startsWith("?");
            if (layerIsOptional) {
              input_str = input_str.substring(1);
            }

            int[] newLayer = {-1};

            if (input_str.equals("pastprecip".toUpperCase())) {
                    newLayer[0] = LAYER_pastprecip;
            }
            else if (input_str.equals("preciprate".toUpperCase())) {
                    newLayer[0] = LAYER_preciprate;
            }
            else if (input_str.equals("precipitation".toUpperCase())) {
                    newLayer[0] = LAYER_precipitation;
            }
            else if (input_str.equals("rain".toUpperCase())) {
                    newLayer[0] = LAYER_rain;
            }
            else if (input_str.equals("freezingrain".toUpperCase())) {
                    newLayer[0] = LAYER_freezingrain;
            }
            else if (input_str.equals("icepellets".toUpperCase())) {
                    newLayer[0] = LAYER_icepellets;
            }
            else if (input_str.equals("snow".toUpperCase())) {
                    newLayer[0] = LAYER_snow;
            }
            else if (input_str.equals("rainaccum".toUpperCase())) {
                    newLayer[0] = LAYER_rainaccum;
            }
            else if (input_str.equals("snowaccum".toUpperCase())) {
                    newLayer[0] = LAYER_snowaccum;
            }
            else if (input_str.equals("freezingrainaccum".toUpperCase())) {
                    newLayer[0] = LAYER_freezingrainaccum;
            }
            else if (input_str.equals("icepelletsaccum".toUpperCase())) {
                    newLayer[0] = LAYER_icepelletsaccum;
            }
            else if (input_str.equals("visibility".toUpperCase())) {
                    newLayer[0] = LAYER_visibility;
            }
            else if (input_str.equals("solarcomingshort".toUpperCase())) {
                    newLayer[0] = LAYER_solarcomingshort;
            }
            else if (input_str.equals("solarabsrbdlong".toUpperCase())) {
                    newLayer[0] = LAYER_solarabsrbdlong;
            }
            else if (input_str.equals("solarabsrbdshort".toUpperCase())) {
                    newLayer[0] = LAYER_solarabsrbdshort;
            }
            else if (input_str.equals("solardownlong".toUpperCase())) {
                    newLayer[0] = LAYER_solardownlong;
            }
            else if (input_str.equals("solardownshort".toUpperCase())) {
                    newLayer[0] = LAYER_solardownshort;
            }
            else if (input_str.equals("solaruplong".toUpperCase())) {
                    newLayer[0] = LAYER_solaruplong;
            }
            else if (input_str.equals("solarupshort".toUpperCase())) {
                    newLayer[0] = LAYER_solarupshort;
            }
            else if (input_str.equals("surfsensibleheat".toUpperCase())) {
                    newLayer[0] = LAYER_surfsensibleheat;
            }
            else if (input_str.equals("surflatentheat".toUpperCase())) {
                    newLayer[0] = LAYER_surflatentheat;
            }
            else if (input_str.equals("surfshowalter".toUpperCase())) {
                    newLayer[0] = LAYER_surfshowalter;
            }
            else if (input_str.equals("surflifted".toUpperCase())) {
                    newLayer[0] = LAYER_surflifted;
            }
            else if (input_str.equals("convpotenergy".toUpperCase())) {
                    newLayer[0] = LAYER_convpotenergy;
            }
            else if (input_str.equals("surfhelicity".toUpperCase())) {
                    newLayer[0] = LAYER_surfhelicity;
            }
            else if (input_str.equals("watertemperature".toUpperCase())) {
                    newLayer[0] = LAYER_watertemperature;
            }
            else if (input_str.equals("ice".toUpperCase())) {
                    newLayer[0] = LAYER_ice;
            }
            else if (input_str.equals("land".toUpperCase())) {
                    newLayer[0] = LAYER_land;
            }
            else if (input_str.equals("depthsnow".toUpperCase())) {
                    newLayer[0] = LAYER_depthsnow;
            }
            else if (input_str.equals("watersnow".toUpperCase())) {
                    newLayer[0] = LAYER_watersnow;
            }
            else if (input_str.equals("soiltemperature".toUpperCase())) {
                    newLayer[0] = LAYER_soiltemperature;
            }
            else if (input_str.equals("soilmoisture".toUpperCase())) {
                    newLayer[0] = LAYER_soilmoisture;
            }
            else if (input_str.equals("absolutevorticity".toUpperCase())) {
                    newLayer[0] = LAYER_absolutevorticity;
            }
            else if (input_str.equals("verticalvelocity".toUpperCase())) {
                    newLayer[0] = LAYER_verticalvelocity;
            }
            else if (input_str.equals("height".toUpperCase())) {
                    newLayer[0] = LAYER_height;
            }
            else if (input_str.equals("drybulb".toUpperCase())) {
                    newLayer[0] = LAYER_drybulb;
            }
            else if (input_str.equals("dewpoint".toUpperCase())) {
                    newLayer[0] = LAYER_dewpoint;
            }
            else if (input_str.equals("depression".toUpperCase())) {
                    newLayer[0] = LAYER_depression;
            }
            else if (input_str.equals("spchum".toUpperCase())) {
                    newLayer[0] = LAYER_spchum;
            }
            else if (input_str.equals("relhum".toUpperCase())) {
                    newLayer[0] = LAYER_relhum;
            }
            else if (input_str.equals("windU".toUpperCase())) {
                    newLayer[0] = LAYER_windU;
            }
            else if (input_str.equals("windV".toUpperCase())) {
                    newLayer[0] = LAYER_windV;
            }
            else if (input_str.equals("windspd".toUpperCase())) {
                    newLayer[0] = LAYER_windspd;
            }
            else if (input_str.equals("winddir".toUpperCase())) {
                    newLayer[0] = LAYER_winddir;
            }
            else if (input_str.equals("windwavedirtrue".toUpperCase())) {
                    newLayer[0] = LAYER_windwavedirtrue;
            }
            else if (input_str.equals("swellwavedirtrue".toUpperCase())) {
                    newLayer[0] = LAYER_swellwavedirtrue;
            }
            else if (input_str.equals("windwavesheight".toUpperCase())) {
                    newLayer[0] = LAYER_windwavesheight;
            }
            else if (input_str.equals("swellwavesheight".toUpperCase())) {
                    newLayer[0] = LAYER_swellwavesheight;
            }
            else if (input_str.equals("combwavesheight".toUpperCase())) {
                    newLayer[0] = LAYER_combwavesheight;
            }
            else if (input_str.equals("peakwaveperiod".toUpperCase())) {
                    newLayer[0] = LAYER_peakwaveperiod;
            }
            else if (input_str.equals("windwaveperiod".toUpperCase())) {
                    newLayer[0] = LAYER_windwaveperiod;
            }
            else if (input_str.equals("swellwaveperiod".toUpperCase())) {
                    newLayer[0] = LAYER_swellwaveperiod;
            }
            else if (input_str.equals("Water_level_above_mean_sea_level".toUpperCase())) {
                    newLayer[0] = LAYER_Water_level_above_mean_sea_level;
            }
            else if (input_str.equals("X_component_of_the_water_velocity".toUpperCase())) {
                    newLayer[0] = LAYER_X_component_of_the_water_velocity;
            }
            else if (input_str.equals("Y_component_of_the_water_velocity".toUpperCase())) {
                    newLayer[0] = LAYER_Y_component_of_the_water_velocity;
            }
            else if (input_str.equals("Modulus_of_the_water_velocity".toUpperCase())) {
                    newLayer[0] = LAYER_Modulus_of_the_water_velocity;
            }
            else if (input_str.equals("Direction_of_the_water_velocity".toUpperCase())) {
                    newLayer[0] = LAYER_Direction_of_the_water_velocity;
            }
            else if (input_str.equals("Froude_number".toUpperCase())) {
                    newLayer[0] = LAYER_Froude_number;
            }
            else if (input_str.equals("Shear_of_the_water_velocity".toUpperCase())) {
                    newLayer[0] = LAYER_Shear_of_the_water_velocity;
            }
            else if (input_str.equals("Specific_discharge".toUpperCase())) {
                    newLayer[0] = LAYER_Specific_discharge;
            }
            else if (input_str.equals("Water_Transport_Diffusion_Index".toUpperCase())) {
                    newLayer[0] = LAYER_Water_Transport_Diffusion_Index;
            }
            else if (input_str.equals("Water_temperature".toUpperCase())) {
                    newLayer[0] = LAYER_Water_temperature;
            }
            else if (input_str.equals("meanpressure".toUpperCase())) {
                    newLayer[0] = LAYER_meanpressure;
            }
            else if (input_str.equals("surfpressure".toUpperCase())) {
                    newLayer[0] = LAYER_surfpressure;
            }
            else if (input_str.equals("cloudceiling".toUpperCase())) {
                    newLayer[0] = LAYER_cloudceiling;
            }
            else if (input_str.equals("cloudtop".toUpperCase())) {
                    newLayer[0] = LAYER_cloudtop;
            }
            else if (input_str.equals("cloudhigh".toUpperCase())) {
                    newLayer[0] = LAYER_cloudhigh;
            }
            else if (input_str.equals("cloudmiddle".toUpperCase())) {
                    newLayer[0] = LAYER_cloudmiddle;
            }
            else if (input_str.equals("cloudlow".toUpperCase())) {
                    newLayer[0] = LAYER_cloudlow;
            }
            else if (input_str.equals("cloudcover".toUpperCase())) {
                    newLayer[0] = LAYER_cloudcover;
            }
            else if (input_str.equals("albedo".toUpperCase())) {
                    newLayer[0] = LAYER_albedo;
            }
            else if (input_str.equals("glohorrad".toUpperCase())) {
                    newLayer[0] = LAYER_glohorrad;
            }
            else if (input_str.equals("difhorrad".toUpperCase())) {
                    newLayer[0] = LAYER_difhorrad;
            }
            else if (input_str.equals("dirnorrad".toUpperCase())) {
                    newLayer[0] = LAYER_dirnorrad;
            }
            else if (input_str.equals("dirnoreff".toUpperCase())) {
                    newLayer[0] = LAYER_dirnoreff;
            }
            else if (input_str.equals("difhoreff".toUpperCase())) {
                    newLayer[0] = LAYER_difhoreff;
            }
            else if (input_str.equals("tracker".toUpperCase())) {
                    newLayer[0] = LAYER_tracker;
            }
            else if (input_str.equals("fixlat".toUpperCase())) {
                    newLayer[0] = LAYER_fixlat;
            }
            else if (input_str.equals("south45".toUpperCase())) {
                    newLayer[0] = LAYER_south45;
            }
            else if (input_str.equals("south00".toUpperCase())) {
                    newLayer[0] = LAYER_south00;
            }
            else if (input_str.equals("north00".toUpperCase())) {
                    newLayer[0] = LAYER_north00;
            }
            else if (input_str.equals("east00".toUpperCase())) {
                    newLayer[0] = LAYER_east00;
            }
            else if (input_str.equals("west00".toUpperCase())) {
                    newLayer[0] = LAYER_west00;
            }
            else if (input_str.equals("windpower".toUpperCase())) {
                    newLayer[0] = LAYER_windpower;
            }
            else if (input_str.equals("flowXonly".toUpperCase())) {
                    newLayer[0] = LAYER_flowXonly;
            }
            else if (input_str.equals("flowXmeanpressure".toUpperCase())) {
                    newLayer[0] = LAYER_flowXmeanpressure;
            }
            else if (input_str.equals("flowXprecipitation".toUpperCase())) {
                    newLayer[0] = LAYER_flowXprecipitation;
            }
            else if (input_str.equals("flowXdirecteffect".toUpperCase())) {
                    newLayer[0] = LAYER_flowXdirecteffect;
            }

            if (newLayer[0] != -1) {
              DATA_allLayers = (int[]) concat (DATA_allLayers, newLayer);
              DATA_recLayers = (boolean[]) concat (DATA_recLayers,
                new boolean[] {(q == "LAYERS:") ? false : true}
              );
              DATA_optionalLayers = (boolean[]) concat (DATA_optionalLayers,
                new boolean[] {layerIsOptional}
              );
            }
          }
        }
      }

      _at = CAP_arg.indexOf("RUN");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1].replace("Z", ""));
          DATA_ModelRun = input_int;
          println("ModelRun is set to:", DATA_ModelRun);
        }
      }

      _at = CAP_arg.indexOf("BEGIN");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_ModelBegin = input_int;
          println("ModelBegin is set to:", DATA_ModelBegin);
        }
      }

      _at = CAP_arg.indexOf("END");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_ModelEnd = input_int;
          println("ModelEnd is set to:", DATA_ModelEnd);
        }
      }

      _at = CAP_arg.indexOf("STEP");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_ModelStep = input_int;
          println("ModelStep is set to:", DATA_ModelStep);
        }
      }

      // Global, run-wide settings for how optional ("layers+=?name")
      // layers are retried and eventually given up on - added
      // 2026-12-06. ATTEMPT is how many times a single forecast
      // hour's fetch is tried before it counts as a real miss (rules
      // out a one-off network blip). GIVEUP is how many consecutive
      // forecast-hour misses (after ATTEMPT retries each) a given
      // (layer, level) pair tolerates before DOWNLOAD_DATA_GRID stops
      // even trying it for the rest of the run (search
      // DATA_consecutiveFailures). Not config-file-required: both
      // default to sensible values (see the same defaults set where
      // DATA_OptionalAttempt/DATA_OptionalGiveup are declared) when
      // these lines are absent.
      _at = CAP_arg.indexOf("ATTEMPT");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_OptionalAttempt = input_int;
          println("OptionalAttempt is set to:", DATA_OptionalAttempt);
        }
      }

      _at = CAP_arg.indexOf("GIVEUP");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_OptionalGiveup = input_int;
          println("OptionalGiveup is set to:", DATA_OptionalGiveup);
        }
      }

      _at = CAP_arg.indexOf("DAY");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_ModelDay = input_int;
          println("ModelDay is set to:", DATA_ModelDay);
        }
      }

      _at = CAP_arg.indexOf("MONTH");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_ModelMonth = input_int;
          println("ModelMonth is set to:", DATA_ModelMonth);
        }
      }

      _at = CAP_arg.indexOf("YEAR");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_int = PApplet.parseInt(_tokens[1]);
          DATA_ModelYear = input_int;
          println("ModelYear is set to:", DATA_ModelYear);
        }
      }

      _at = CAP_arg.indexOf("AUTO");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_str = _tokens[1];
          if (input_str.equals("USER")) automated = USER_INT;
          else if (input_str.equals("PDF")) automated = AUTO_PDF;
          else if (input_str.equals("GIF")) automated = AUTO_GIF;
          else if (input_str.equals("BMP")) automated = AUTO_BMP;
          else if (input_str.equals("JPG")) automated = AUTO_JPG;
          else if (input_str.equals("PNG")) automated = AUTO_PNG;
          else if (input_str.equals("TIF")) automated = AUTO_TIF;
          else if (input_str.equals("XML")) automated = AUTO_XML;
        }
      }

      _at = CAP_arg.indexOf("ZOOM");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_float = PApplet.parseFloat(_tokens[1]);
          initialZoom = input_float;
          println("initialZoom is set to:", initialZoom);
        }
      }

      _at = CAP_arg.indexOf("CENX");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_float = PApplet.parseFloat(_tokens[1]);
          initialCenX = input_float;
          println("initialCenX is set to:", initialCenX);
        }
      }

      _at = CAP_arg.indexOf("CENY");
      if (_at == 0) {
        _tokens = split(CAP_arg, '=');
        if (_tokens.length > 1) {
          input_float = PApplet.parseFloat(_tokens[1]);
          initialCenY = input_float;
          println("initialCenY is set to:", initialCenY);
        }
      }
    }


    DATA_numLevels = DATA_allLevels.length;
    DATA_numLayers = DATA_allLayers.length;
    DATA_numMembers = PApplet.parseInt(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY09]);
    if (DATA_ModelStep == -1) { // use the default interval value of the model, if the interval is not defined by the arguments
      DATA_ModelStep = PApplet.parseInt(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY10]);
    }
    DATA_numTimes = 1 + floor((DATA_ModelEnd - DATA_ModelBegin) / DATA_ModelStep);

    if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("NOAA")) {
      for (int i = 0; i < DATA_ParameterLevel.length; i++) {
        for (int j = 0; j < DATA_ParameterLevel[i].length; j++) {
          // RAP doesn't publish PRMSL either, same as HRRR - confirmed
          // live, 2026-12-06 ("PRMSL: Not present. The closest entry is
          // ... MSLMA M, at mean sea level").
          if(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRRR") ||
             DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RAP")) {
            if (DATA_ParameterLevel[i][j].equals("PRMSL_MSL")) { DATA_ParameterLevel[i][j] = "MSLMA_MSL"; }
          }

          // GLWU (NOAA's Great Lakes Wave model) doesn't use CMC's
          // WAVEWATCH III "FSWEL"/"SSWEL" swell-partition naming at
          // all - it uses the plain WMO/NCEP wave abbreviations
          // instead, confirmed live against its own real inventory,
          // 2026-12-06 ("glwu.grlr_500m.t00z.grib2": WVPER, SWELL,
          // SWPER, SWDIR, PERPW all present at "surface" or
          // "N in sequence", none of the CMC names present at all).
          if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GLWU")) {
            if (DATA_ParameterLevel[i][j].equals("PPERWW_Sfc")) { DATA_ParameterLevel[i][j] = "WVPER_Sfc"; }
            if (DATA_ParameterLevel[i][j].equals("PWPER_Sfc")) { DATA_ParameterLevel[i][j] = "PERPW_Sfc"; }
            if (DATA_ParameterLevel[i][j].equals("SWHFSWEL_Sfc")) { DATA_ParameterLevel[i][j] = "SWELL_Sfc"; }
            if (DATA_ParameterLevel[i][j].equals("PWPFSWEL_Sfc")) { DATA_ParameterLevel[i][j] = "SWPER_Sfc"; }
            if (DATA_ParameterLevel[i][j].equals("MWDFSWEL_Sfc")) { DATA_ParameterLevel[i][j] = "SWDIR_Sfc"; }
          }

          if (DATA_ParameterLevel[i][j].equals("ARAIN_Sfc")) { DATA_ParameterLevel[i][j] = "CRAIN_Sfc"; }
          if (DATA_ParameterLevel[i][j].equals("AFRAIN_Sfc")) { DATA_ParameterLevel[i][j] = "CFRZR_Sfc"; }
          if (DATA_ParameterLevel[i][j].equals("AICEP_Sfc")) { DATA_ParameterLevel[i][j] = "CICEP_Sfc"; }
          if (DATA_ParameterLevel[i][j].equals("ASNOW_Sfc")) { DATA_ParameterLevel[i][j] = "CSNOW_Sfc"; }

          // LAYER_snowaccum's default ("ASNOW3H_Sfc") has a real NOAA
          // counterpart, unlike its 3 accum siblings (no equivalent
          // found for rain/freezing-rain/ice-pellets on any NOAA domain -
          // those stay unmapped here, same as the dead RPRATE/SPRATE/
          // FPRATE/IPRATE guesses they replaced): WEASD, "Water
          // Equivalent of Accumulated Snow Depth" (0|1|13), confirmed
          // real and in active use via HRRR's own published field table
          // and the hi-res window models' inventories.
          if (DATA_ParameterLevel[i][j].equals("ASNOW3H_Sfc")) { DATA_ParameterLevel[i][j] = "WEASD_Sfc"; }
        }
      }
    }

    // copying surface definitaion for levels above in case they were empty
    for (int i = 0; i < DATA_ParameterLevel.length; i++) {
      for (int j = 1; j < DATA_ParameterLevel[i].length; j++) {
        if (DATA_ParameterLevel[i][j].equals("")) {
          DATA_ParameterLevel[i][j] = DATA_ParameterLevel[i][0];
        }
      }
    }

    if (automated != USER_INT) { // remove upper and lower bars
      SOLARCHVISION_A_Pixel = 0;
      SOLARCHVISION_D_Pixel = 0;
    }
  }

  int SavedScreenShots = 0;

  int Current_statisticID = 0;
  int Current_layerID = 0;
  int Current_levelID = 0;
  int Current_memberID = 0;
  int Current_timeID = 0;

  int pre_Current_statisticID = -1;
  int pre_Current_layerID = -1;
  int pre_Current_levelID = -1;
  int pre_Current_memberID = -1;
  int pre_Current_timeID = -1;

  String[] downloadList;
  String[] postprocessList;

  public void setup () {
    // Must run here, not in the static parseArgs() that originally
    // set DATA_numLayers - this calls getGrib2Filename()/getGrib2Link()
    // /printSkipped(), all non-static, which need an App instance that
    // doesn't exist yet while parseArgs() is still running in main().
    // A handful of small instance fields keyed by DATA_numLayers
    // (DATA_consecutiveFailures, gridPalettes, the gridYear/Month/...
    // family, allParameterNamesAndUnits and its siblings) were already
    // allocated at construction time, just before setup() runs, using
    // the pre-drop count set in parseArgs() - harmlessly oversized,
    // never indexed past the smaller count set here. The one array
    // actually sized to matter, allDataValues (and its allDataTitles/
    // allDataMembers siblings), is allocated later, inside
    // DOWNLOAD_DATA_GRID, by which point DATA_numLayers below is
    // already final for this domain.
    dropOptionalLayersUnavailableForThisDomain();
    DATA_numLayers = DATA_allLayers.length;

    // Set a global handler for any thread that encounters an unhandled runtime error
    Thread.setDefaultUncaughtExceptionHandler(new Thread.UncaughtExceptionHandler() {
      @Override
      public void uncaughtException(Thread t, Throwable e) {
        // Print the error details to the console log
        System.err.println("Fatal error in thread " + t.getName() + ": " + e.getMessage());
        e.printStackTrace();

        // Force terminate the entire Processing application immediately
        System.exit(1);
      }
    });

    windowTitle("grib2_solarchvision");

    LOAD_EARTH_IMAGES();

    LOAD_COUNTRIES();

    LOAD_LOCATIONS();

    if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP")) {
      LOAD_SHOP_POSITIONS();
    }

    downloadList    = DOWNLOAD_DATA_GRID(-1);          // passing with -1 to create the list
    postprocessList = POST_PROCESS_WIND_AND_SOLAR(-1); // passing with -1 to create the list

    textSize(80); // help initialization of fonts

    for (int layerID = 0; layerID < DATA_numLayers; layerID += 1) {
      create_gridPalettes(layerID);
    }

    for (int layerID = 0; layerID < DATA_numLayers; layerID += 1) {
      for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
        allParameterNamesAndUnits[layerID][levelID] = "";
      }
    }
  }

  float DATA_Viewport_Zoom = initialZoom;
  float DATA_Viewport_Width = SOLARCHVISION_W_Pixel;;
  float DATA_Viewport_Height = SOLARCHVISION_H_Pixel;;
  float DATA_Viewport_CenX = initialCenX * DATA_Viewport_Width;
  float DATA_Viewport_CenY = initialCenY * DATA_Viewport_Height;

  int DATA_Viewport_CornerX = 0;
  int DATA_Viewport_CornerY = SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel;

  boolean DATA_Viewport_Update = true;

  boolean DATA_Downloaded = false;
  boolean DATA_Postprocessed = false;

  int progressID = -1;

  public void draw () {
    if ((DATA_Downloaded == false) || (DATA_Postprocessed == false)) {
      background(223);

      noStroke();
      textAlign(CENTER, CENTER);
      fill(191,191,63);
      textSize(80);
      text("SOLARCHVISION", width / 2, height / 2);
      fill(0);
      textSize(30);
      text("GRIB2 Data Processing & Visualization\ndeveloped by Mojtaba Samimi (© 2016-2026)", width / 2, height / 4);

      noStroke();
      fill(255);
      rect(0, 3 * height / 4 - 20, width, 40);

      float progressRatio = 1.0f;
      if (DATA_Downloaded == false) {
        if (downloadList.length != 0) {
          progressRatio = (progressID + 1) / PApplet.parseFloat(downloadList.length);
        }
        fill(0, 127, 255);
      }
      else if (DATA_Postprocessed == false) {
        if (postprocessList.length != 0) {
          progressRatio = (progressID + 1) / PApplet.parseFloat(postprocessList.length);
        }
        fill(255, 127, 0);
      }
      if (progressRatio > 1.0f) progressRatio = 1.0f;
      rect(0 , 3 * height / 4 - 20, width * progressRatio, 40);

      textAlign(CENTER, CENTER);
      textSize(20);
      if (progressRatio < 1) {
        if (progressID + 1 >= 0) {
          if (DATA_Downloaded == false) {
            if (progressID + 1 < downloadList.length) {
              fill(0);
              text(downloadList[progressID + 1], width / 2, 3 * height / 4);
            }
          }
          else if (DATA_Postprocessed == false) {
            if (progressID + 1 < postprocessList.length) {
              fill(0);
              text(postprocessList[progressID + 1], width / 2, 3 * height / 4);
            }
          }
        }
      }
      else {
        fill(255);
        text("Please wait...", width / 2, 3 * height / 4);
      }

      if (DATA_Downloaded == false) {
        if ((progressID >= 0) && (progressID < downloadList.length)) {
          DOWNLOAD_DATA_GRID(progressID);
        }
      }
      else if (DATA_Postprocessed == false) {
        if ((progressID >= 0) && (progressID < postprocessList.length)) {
          SCALE_PERCENT_LAYERS_ECMWF();
          POST_PROCESS_WIND_AND_SOLAR(progressID);
        }
      }
      progressID++;

      if (DATA_Downloaded == false) {
        if (progressID == downloadList.length) {
          DATA_Downloaded = true;
          progressID = -1;

          printSkippedOptionalLayersSummary();

          POST_PROCESS_RATES_FROM_ACCUMULATIONS();
        }
      }
      else if (DATA_Postprocessed == false) {
        if (progressID == postprocessList.length) {
          DATA_Postprocessed = true;

          FILL_INFO_FOR_POST_PROCESSED_LAYERS();
        }
      }
    }
    else {
      if (DATA_Viewport_Update == true) {
        if (automated == AUTO_PDF) {
          pdfExport = createGraphics(width, height, PDF,
            getOutputFolder(Current_timeID, Current_layerID, Current_levelID, Current_memberID) + "/" +
                  FileStamp(Current_timeID, Current_layerID, Current_levelID, Current_memberID) + ".pdf");

          beginRecord(pdfExport);
        }

        // _println(frameCount);

        pushMatrix();
        translate(DATA_Viewport_CornerX, DATA_Viewport_CornerY);

        tint(255);

        noStroke();

        fill(0);
        rect(0, 0, DATA_Viewport_Width, DATA_Viewport_Height);

        noFill();

        SOLARCHVISION_draw_EARTH();

        int scenarios_DisplayOption = 0; // 0: (loop) single 1: overlay <<<<<<<< Note: overlay now only works well with interactive window! should modify the cases in the draw function

        int num_forecastOverlay = 1;
        int num_memberOverlay = 1;
        int num_levelOverlay = 1;

        int memberDir = 1;

        if (STUDY_memberBegin != STUDY_memberEnd) scenarios_DisplayOption = 1;

        if (scenarios_DisplayOption == 1) {
          if (STUDY_memberBegin < STUDY_memberEnd) {
            num_memberOverlay = 1 + STUDY_memberEnd - STUDY_memberBegin;
            memberDir = 1;
          }
          else if (STUDY_memberBegin > STUDY_memberEnd) {
            num_memberOverlay = 1 + STUDY_memberEnd - STUDY_memberBegin + DATA_numMembers;
            memberDir = -1;
          }
        }

        int timeDir = 1;

        if (STUDY_timeBegin != STUDY_timeEnd) scenarios_DisplayOption = 1;

        if (scenarios_DisplayOption == 1) {
          if (STUDY_timeBegin < STUDY_timeEnd) {
            num_forecastOverlay = 1 + STUDY_timeEnd - STUDY_timeBegin;
            timeDir = 1;
          }
          else if (STUDY_timeBegin > STUDY_timeEnd) {
            num_forecastOverlay = 1 + STUDY_timeEnd - STUDY_timeBegin + DATA_numTimes;
            timeDir = -1;
          }
        }

        int levelDir = 1;

        if (STUDY_levelBegin != STUDY_levelEnd) scenarios_DisplayOption = 1;

        if (scenarios_DisplayOption == 1) {
          if (STUDY_levelBegin < STUDY_levelEnd) {
            num_levelOverlay = 1 + STUDY_levelEnd - STUDY_levelBegin;
            levelDir = 1;
          }
          else if (STUDY_levelBegin > STUDY_levelEnd) {
            num_levelOverlay = 1 + STUDY_levelEnd - STUDY_levelBegin + DATA_numLevels;
            levelDir = -1;
          }
        }

        if (pre_Current_timeID != Current_timeID) {
          pre_Current_timeID = Current_timeID;
        }
        if (pre_Current_memberID != Current_memberID) {
          pre_Current_memberID = Current_memberID;
        }
        if (pre_Current_levelID != Current_levelID) {
          pre_Current_levelID = Current_levelID;
        }
        if (pre_Current_layerID != Current_layerID) {
          pre_Current_layerID = Current_layerID;
        }
        if (pre_Current_statisticID != Current_statisticID) {
          pre_Current_statisticID = Current_statisticID;
        }

        int num_overlay = num_forecastOverlay * num_memberOverlay * num_levelOverlay;

        int[] timeIDs = new int[num_overlay];
        int[] memberIDs = new int[num_overlay];
        int[] levelIDs = new int[num_overlay];

        {
          int nDrw = 0;

          for (int f = 0; f < num_forecastOverlay; f += 1) {
            for (int m = 0; m < num_memberOverlay; m += 1) {
              for (int l = 0; l < num_levelOverlay; l += 1) {
                timeIDs[nDrw] = Current_timeID;
                memberIDs[nDrw] = Current_memberID;
                levelIDs[nDrw] = Current_levelID;

                nDrw += 1;

                Current_levelID += levelDir;
                if ((Current_levelID > DATA_numLevels - 1) || (Current_levelID < 0)) {
                  Current_levelID = (Current_levelID + DATA_numLevels) % DATA_numLevels;
                }
              }
              Current_levelID = pre_Current_levelID;

              Current_memberID += memberDir;
              if ((Current_memberID > DATA_numMembers - 1) || (Current_memberID < 0)) {
                Current_memberID = (Current_memberID + DATA_numMembers) % DATA_numMembers;
              }
            }
            Current_memberID = pre_Current_memberID;

            Current_timeID += timeDir;
            if ((Current_timeID > DATA_numTimes - 1) || (Current_timeID < 0)) {
              Current_timeID = (Current_timeID + DATA_numTimes) % DATA_numTimes;
            }
          }
          Current_timeID = pre_Current_timeID;

        }

        for (int nDrw = 0; nDrw < num_overlay; nDrw += 1) {
          Current_timeID = timeIDs[nDrw];
          Current_memberID = memberIDs[nDrw];
          Current_levelID = levelIDs[nDrw];

          boolean write_map_info_now = false;
          if (nDrw == num_overlay - 1) write_map_info_now = true;

          PImage img;

          imageMode(CENTER);
          if (DATA_allStatistics[Current_statisticID] == 0) {
            tint(255, 255 / PApplet.parseFloat(num_overlay));

            if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP")) {
              img = create_gridImage_SHOP(Current_timeID, Current_layerID, Current_levelID, Current_memberID);
            }
            else {
              img = create_gridImage_basic(Current_timeID, Current_layerID, Current_levelID, Current_memberID);
            }

            image(img, DATA_Viewport_CenX + DATA_Viewport_Width / 2, DATA_Viewport_CenY + DATA_Viewport_Height / 2, DATA_Viewport_Width * DATA_Viewport_Zoom, DATA_Viewport_Height * DATA_Viewport_Zoom);
          }
          else {
            if (nDrw == 0) {
              tint(255, 255);

              img = create_gridImage_statistics(timeIDs, Current_layerID, levelIDs, memberIDs, num_overlay);

              image(img, DATA_Viewport_CenX + DATA_Viewport_Width / 2, DATA_Viewport_CenY + DATA_Viewport_Height / 2, DATA_Viewport_Width * DATA_Viewport_Zoom, DATA_Viewport_Height * DATA_Viewport_Zoom);
            }
          }
          imageMode(CORNER);

          if ((DATA_allLayers[Current_layerID] == LAYER_flowXonly) ||
              (DATA_allLayers[Current_layerID] == LAYER_flowXmeanpressure) ||
              (DATA_allLayers[Current_layerID] == LAYER_flowXprecipitation) ||
              (DATA_allLayers[Current_layerID] == LAYER_flowXdirecteffect)) {
            int AirTemperature_layerID = -1;
            int WindU_layerID = -1;
            int WindV_layerID = -1;
            int MeanPressure_layerID = -1;
            int Precipitation_layerID = -1;
            int DirectEffect_layerID = -1;

            for (int id = 0; id < DATA_numLayers; id++) {
              if (DATA_allLayers[id] == LAYER_drybulb) AirTemperature_layerID = id;
              if (DATA_allLayers[id] == LAYER_windU) WindU_layerID = id;
              if (DATA_allLayers[id] == LAYER_windV) WindV_layerID = id;
              if (DATA_allLayers[id] == LAYER_meanpressure) MeanPressure_layerID = id;
              if (DATA_allLayers[id] == LAYER_precipitation) Precipitation_layerID = id;
              if (DATA_allLayers[id] == LAYER_dirnoreff) DirectEffect_layerID = id;
            }

            if ((WindU_layerID != -1) && (WindV_layerID != -1)) {
              float Aspect = (gridNy / PApplet.parseFloat(gridNx)) / (DATA_Viewport_Width / (float) DATA_Viewport_Height);

              int stp = 16;

              if (Precipitation_layerID != -1) {
                if ((DATA_allLayers[Current_layerID] == LAYER_flowXmeanpressure) ||
                    (DATA_allLayers[Current_layerID] == LAYER_flowXdirecteffect)) {
                  strokeWeight(1);
                  stroke(0);

                  int PAL_TYPE = 1;

                  for (int Px = 0; Px < DATA_Viewport_Width; Px += stp / 2) {
                    for (int Py = 0; Py < DATA_Viewport_Height;  Py += stp / 2) {
                      float x = (Px - DATA_Viewport_Width / 2 - DATA_Viewport_CenX) / DATA_Viewport_Zoom + DATA_Viewport_Width / 2;
                      float y = (Py - DATA_Viewport_Height / 2 - DATA_Viewport_CenY) / DATA_Viewport_Zoom + DATA_Viewport_Height / 2;

                      int ix = PApplet.parseInt(roundTo(gridNx * x / (float) DATA_Viewport_Width, 1));
                      int iy = PApplet.parseInt(roundTo(screenYToGridIy(y), 1));

                      if ((0 <= ix) && (ix < gridNx) && (0 <= iy) && (iy < gridNy)) {
                        pushMatrix();
                        translate(Px, Py);

                        float PRECIPITATION = allDataValues[Current_timeID][Precipitation_layerID][Current_levelID][Current_memberID][iy * gridNx + ix];

                        if (is_undefined_FLOAT(PRECIPITATION) == false) {
                          float _val = -0.15f * PRECIPITATION;

                          if (DATA_allLayers[Current_layerID] == LAYER_flowXdirecteffect) _val *= -1;

                          float _u = 0.5f + 0.5f * 0.75f * _val;

                          float[] COL = SOLARCHVISION_GET_COLOR_STYLE(PAL_TYPE, _u);

                          //fill(COL[1], COL[2], COL[3], COL[0]);
                          //fill(COL[1], COL[2], COL[3], 127);
                          fill(COL[1], COL[2], COL[3], 255 / PApplet.parseFloat(num_overlay));

                          float d = 0.2f * stp * pow(PRECIPITATION, 0.5f);

                          ellipse(0, 0, d, d);
                        }

                        popMatrix();

                      }
                    }
                  }
                }
              }

              {
                strokeWeight(1);
                stroke(127);

                int PAL_TYPE = 1;

                for (int Px = 0; Px < DATA_Viewport_Width; Px += stp) {
                  for (int Py = 0; Py < DATA_Viewport_Height;  Py += stp) {
                    float x = (Px - DATA_Viewport_Width / 2 - DATA_Viewport_CenX) / DATA_Viewport_Zoom + DATA_Viewport_Width / 2;
                    float y = (Py - DATA_Viewport_Height / 2 - DATA_Viewport_CenY) / DATA_Viewport_Zoom + DATA_Viewport_Height / 2;

                    int ix = PApplet.parseInt(roundTo(gridNx * x / (float) DATA_Viewport_Width, 1));
                    int iy = PApplet.parseInt(roundTo(screenYToGridIy(y), 1));

                    if ((0 <= ix) && (ix < gridNx) && (0 <= iy) && (iy < gridNy)) {
                      pushMatrix();
                      translate(Px, Py);

                      float AIR_TEMPERATURE = 0;
                      if (DATA_allLayers[Current_layerID] == LAYER_flowXdirecteffect) AIR_TEMPERATURE = allDataValues[Current_timeID][AirTemperature_layerID][Current_levelID][Current_memberID][iy * gridNx + ix];

                      float WIND_U = allDataValues[Current_timeID][WindU_layerID][Current_levelID][Current_memberID][iy * gridNx + ix];
                      float WIND_V = allDataValues[Current_timeID][WindV_layerID][Current_levelID][Current_memberID][iy * gridNx + ix];

                      if (is_undefined_FLOAT(WIND_U) == false) {
                        float WIND_SPEED = pow(WIND_U * WIND_U + WIND_V * WIND_V, 0.5f);

                        float teta = 180 + atan2_ang(WIND_U, WIND_V * Aspect);
                        float D_teta = 15;
                        float R = WIND_SPEED * 0.15f * stp; // <<<<<<<<<<<<

                        if (R > 2) {
                          float R_in = 0.0f * R;
                          float x1 = (R_in * cos_ang(90 - (teta - 0.5f * D_teta)));
                          float y1 = (R_in * -sin_ang(90 - (teta - 0.5f * D_teta)));
                          float x2 = (R_in * cos_ang(90 - (teta + 0.5f * D_teta)));
                          float y2 = (R_in * -sin_ang(90 - (teta + 0.5f * D_teta)));

                          float x4 = (R * cos_ang(90 - (teta - 0.5f * D_teta)));
                          float y4 = (R * -sin_ang(90 - (teta - 0.5f * D_teta)));
                          float x3 = (R * cos_ang(90 - (teta + 0.5f * D_teta)));
                          float y3 = (R * -sin_ang(90 - (teta + 0.5f * D_teta)));

                          float ox = -2 * (R * cos_ang(90 - teta)) / 3.0f;
                          float oy = -2 * (R * -sin_ang(90 - teta)) / 3.0f;

                          float _val = 0.2f * WIND_SPEED;

                          if (DATA_allLayers[Current_layerID] == LAYER_flowXdirecteffect) _val *= 0.2f * (AIR_TEMPERATURE - 18);

                          float _u = 0.5f + 0.5f * 0.75f * _val;

                          float[] COL = SOLARCHVISION_GET_COLOR_STYLE(PAL_TYPE, _u);

                          //fill(COL[1], COL[2], COL[3], COL[0]);
                          fill(COL[1], COL[2], COL[3], 255 / PApplet.parseFloat(num_overlay));

                          quad(x1 + ox, y1 + oy, x2 + ox, y2 + oy, x3 + ox, y3 + oy, x4 + ox, y4 + oy);
                        }
                      }

                      popMatrix();
                    }
                  }
                }
              }
            }
          }

          if (write_map_info_now == true) {
            strokeWeight(1);
            stroke(127);

            for (float lat = 90 - 5; lat > -90; lat -= 5) {
              for (float lon = 180; lon > -180; lon -= 2.5f) {
                float[] Pa = getIxIy(lon, lat);
                float[] Pb = getIxIy(lon - 2.5f, lat);

                float ix1 = Pa[0];
                float iy1 = Pa[1];

                float ix2 = Pb[0];
                float iy2 = Pb[1];

                float x1 = ix1 * DATA_Viewport_Width / gridNx;
                float y1 = gridIyToScreenY(iy1);

                float x2 = ix2 * DATA_Viewport_Width / gridNx;
                float y2 = gridIyToScreenY(iy2);

                x1 = (x1 - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;
                x2 = (x2 - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;

                y1 = (y1 - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;
                y2 = (y2 - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;

                if ((isInside (x1, y1, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) ||
                    (isInside (x2, y2, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1)) {
                  if (dist(x1, y1, x2, y2) < DATA_Viewport_Height) {
                      line(x1, y1, x2, y2);
                  }
                }
              }
            }

            for (float lon = 180; lon > -180; lon -= 5) {
              for (float lat = 90 - 5; lat > -90; lat -= 5) {
                float[] Pa = getIxIy(lon, lat);
                float[] Pb = getIxIy(lon, lat - 5);

                float ix1 = Pa[0];
                float iy1 = Pa[1];

                float ix2 = Pb[0];
                float iy2 = Pb[1];

                float x1 = ix1 * DATA_Viewport_Width / gridNx;
                float y1 = gridIyToScreenY(iy1);

                float x2 = ix2 * DATA_Viewport_Width / gridNx;
                float y2 = gridIyToScreenY(iy2);

                x1 = (x1 - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;
                x2 = (x2 - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;

                y1 = (y1 - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;
                y2 = (y2 - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;

                if ((isInside (x1, y1, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) ||
                    (isInside (x2, y2, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1)) {
                  if (dist(x1, y1, x2, y2) < DATA_Viewport_Height) {
                    line(x1, y1, x2, y2);
                  }
                }
              }
            }

            stroke(255, 127);
            fill(0);
            strokeWeight(1);

            for (int n_Countries = 0; n_Countries < COUNTRIES_NUMBER; n_Countries += 1){
              //stroke(random(255));

              for (int f = PApplet.parseInt(COUNTRIES_INFO[n_Countries][0]); f < PApplet.parseInt(COUNTRIES_INFO[n_Countries][1]) - 1; f += 1){
                float lon1 = COUNTRIES_SEGMENTS[f][0];
                float lat1 = COUNTRIES_SEGMENTS[f][1];

                float lon2 = COUNTRIES_SEGMENTS[f + 1][0];
                float lat2 = COUNTRIES_SEGMENTS[f + 1][1];

                if (dist_lon_lat(lon1, lat1, lon2, lat2) < 400) {
                  float[] Pa = getIxIy(lon1, lat1);
                  float[] Pb = getIxIy(lon2, lat2);

                  float ix1 = Pa[0];
                  float iy1 = Pa[1];

                  float ix2 = Pb[0];
                  float iy2 = Pb[1];

                  float x1 = ix1 * DATA_Viewport_Width / gridNx;
                  float y1 = gridIyToScreenY(iy1);

                  float x2 = ix2 * DATA_Viewport_Width / gridNx;
                  float y2 = gridIyToScreenY(iy2);

                  if (dist(ix1, iy1, ix2, iy2) < 150) // not the best way of doing it!
                  {
                    x1 = (x1 - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;
                    x2 = (x2 - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;

                    y1 = (y1 - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;
                    y2 = (y2 - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;

                    if ((isInside (x1, y1, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) ||
                        (isInside (x2, y2, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1)) {
                        line(x1, y1, x2, y2);

                    }
                  }
                }
              }
            }

            strokeWeight(0);
            noStroke();
            fill(0);



            textAlign(CENTER, CENTER);

            float[] drawnX1 = new float[0];
            float[] drawnY1 = new float[0];
            float[] drawnX2 = new float[0];
            float[] drawnY2 = new float[0];

            for (int pass = 0; pass < 10; pass++) { // draw cities in order of scaleRank
              for (int q = 0; q < LOCATIONS_NUMBER; q++) {
                int scaleRank = PApplet.parseInt(LOCATIONS_INFO[q][5]);
                if(scaleRank != pass) continue;

                float lat = PApplet.parseFloat(LOCATIONS_INFO[q][3]);
                float lon = PApplet.parseFloat(LOCATIONS_INFO[q][4]);

                float[] P = getIxIy(lon, lat);

                float ix = P[0];
                float iy = P[1];

                float x = ix * DATA_Viewport_Width / gridNx;
                float y = gridIyToScreenY(iy);

                x = (x - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;
                y = (y - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;

                if (isInside(x, y, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) {
                  float[] P2 = getIxIy(
                    lon,
                    lat + 0.1f // pick a point close to the city to calculate refScale
                  );

                  float ix2 = P2[0];
                  float iy2 = P2[1];

                  float x2 = ix2 * DATA_Viewport_Width / gridNx;
                  float y2 = gridIyToScreenY(iy2);

                  x2 = (x2 - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;
                  y2 = (y2 - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;

                  float refScale = pow(pow(x2 - x, 2) + pow(y2 - y, 2), 0.5f);
                  float rankEffect = pow(11 - scaleRank, 2);
                  float text_size = 1.0f * rankEffect * refScale;
                  if (text_size < 10.0f) continue;
                  if (text_size > 20.0f) text_size = 20.0f;

                  String label = LOCATIONS_INFO[q][0];
                  float h = text_size;
                  float w = text_size * label.length();

                  // adjust spacing needed
                  h *= 1.5f;
                  w *= 0.6f;

                  boolean display_it = true;
                  for (int i = 0; i < drawnX1.length; i++) {
                    for (int k = 0; k < 5; k++) {
                      float testX =
                        (k == 1) ? x - w / 2 :
                        (k == 2) ? x - w / 2 :
                        (k == 3) ? x + w / 2 :
                        (k == 4) ? x + w / 2 :
                        x;

                      float testY =
                        (k == 1) ? y - h / 2 :
                        (k == 2) ? y + h / 2 :
                        (k == 3) ? y - h / 2 :
                        (k == 4) ? y + h / 2 :
                        y;

                      if (isInside(testX, testY, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 0) {
                        display_it = false;
                        break;
                      }

                      if (isInside(testX, testY, drawnX1[i], drawnY1[i], drawnX2[i], drawnY2[i]) == 1) {
                        display_it = false;
                        break;
                      }
                    }
                    if(display_it == false) break;
                  }

                  if (display_it == true) {
                    //fill(255);
                    //rect(x - w / 2, y - h / 2, w, h);
                    //fill(0);

                    textSize(text_size);
                    text(label, x, y);

                    drawnX1 = (float[]) concat (drawnX1, new float[] {x - w / 2});
                    drawnY1 = (float[]) concat (drawnY1, new float[] {y - h / 2});
                    drawnX2 = (float[]) concat (drawnX2, new float[] {x + w / 2});
                    drawnY2 = (float[]) concat (drawnY2, new float[] {y + h / 2});
                  }
                }
              }
            }

            if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00].startsWith("Lake-")) {
              float x = DATA_Viewport_Width / 2;
              float y = DATA_Viewport_Height / 2;

              x = (x - DATA_Viewport_Width / 2) * DATA_Viewport_Zoom + DATA_Viewport_Width / 2 + DATA_Viewport_CenX;
              y = (y - DATA_Viewport_Height / 2) * DATA_Viewport_Zoom + DATA_Viewport_Height / 2 + DATA_Viewport_CenY;

              if (isInside (x, y, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) {
                textSize(50.0f);
                textAlign(CENTER, CENTER);

                text(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00].replace("Lake-", "Lake "), x, y);
              }
            }

            strokeWeight(0);
            noStroke();
            fill(0);
          }
        }

        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP")) {
        }
        else {
          if (automated == USER_INT) {
            float x = (get_GRID_Mouse_X() - DATA_Viewport_Width / 2 - DATA_Viewport_CenX) / DATA_Viewport_Zoom + DATA_Viewport_Width / 2;
            float y = (get_GRID_Mouse_Y() - DATA_Viewport_Height / 2 - DATA_Viewport_CenY) / DATA_Viewport_Zoom + DATA_Viewport_Height / 2;

            int ix = PApplet.parseInt(roundTo(gridNx * x / (float) DATA_Viewport_Width, 1));
            int iy = PApplet.parseInt(roundTo(screenYToGridIy(y), 1));

            float[] P = getLonLat(ix, iy);

            float lon = P[0];
            float lat = P[1];

            textSize(20);

            textAlign(CENTER, BOTTOM);
            text(nf(lon, 0, 2) + "X" + nf(lat, 0, 2), mouseX, mouseY);

            if ((0 <= ix) && (ix < gridNx) && (0 <= iy) && (iy < gridNy)) {
              textAlign(CENTER, BOTTOM);
              text("[" + nf(ix, 0) + "][" + nf(iy, 0) + "]\n", mouseX, mouseY);

              textAlign(RIGHT, TOP);

              float _val = 0;

              if (DATA_allStatistics[Current_statisticID] == 0) {
                _val = allDataValues[Current_timeID][Current_layerID][Current_levelID][Current_memberID][iy * gridNx + ix];
              }
              else {
                float[] _values = new float[num_overlay];

                for (int nDrw = 0; nDrw < num_overlay; nDrw += 1) {
                  Current_timeID = timeIDs[nDrw];
                  Current_memberID = memberIDs[nDrw];
                  Current_levelID = levelIDs[nDrw];

                  _values[nDrw] = allDataValues[Current_timeID][Current_layerID][Current_levelID][Current_memberID][iy * gridNx + ix];
                }

                float[] normals = SOLARCHVISION_NORMAL(_values);

                _val = normals[DATA_allStatistics[Current_statisticID]];

              }

              String txt = STRING_undefined;

              if (is_undefined_FLOAT(_val) == false) txt = nf(_val, 0, 3);
              text(txt, mouseX, mouseY);
            }
          }
        }

        Current_timeID = pre_Current_timeID;
        Current_memberID = pre_Current_memberID;
        Current_levelID = pre_Current_levelID;

        popMatrix();
      }

      if ((DATA_Viewport_Update == true)) {
        tint(255);

        noStroke();
        fill(63);
        rect(0, SOLARCHVISION_A_Pixel, width, SOLARCHVISION_B_Pixel);

        noStroke();
        fill(255);
        textSize(1.75f * MessageSize);
        textAlign(LEFT, CENTER);
        text("SOLARCHVISION-GRIB2 Data Processing & Visualization:", 10, SOLARCHVISION_A_Pixel + 0.5f * SOLARCHVISION_B_Pixel);

        noStroke();
        fill(255);
        textSize(1.5f * MessageSize);
        textAlign(RIGHT, CENTER);

        String attribution = "Based on data of the ";
        String id = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02];
        if (id.equals("CMC")) attribution += "Canadian Meteorological Centre";
        else if (id.equals("NOAA")) attribution += "National Centers for Environmental Prediction";
        else if (id.equals("ECMWF")) attribution += "European Centre for Medium-Range Weather Forecasts (ECMWF)";
        else attribution += dataCentre;

        String title = allDataTitles[Current_timeID][Current_layerID][Current_levelID][Current_memberID];
        if (title != null) {
          if(id.equals("NOAA")) {
            // adjust long titles
            title = title.substring(0, title.indexOf("&left"));
          }

          attribution += " | " + title;
        }

        text(attribution, SOLARCHVISION_W_Pixel - 10, SOLARCHVISION_A_Pixel + 0.5f * SOLARCHVISION_B_Pixel);

        noStroke();
        fill(191);
        rect(0, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel, width, SOLARCHVISION_C_Pixel);

        imageMode(CENTER);
        image(gridPalettes[Current_layerID], 0.5f * SOLARCHVISION_W_Pixel, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + 0.5f * SOLARCHVISION_C_Pixel);
        imageMode(CORNER);

        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP")) {
        }
        else {
          noStroke();
          fill(0);
          textSize(2.0f * MessageSize);
          textAlign(LEFT, CENTER);
          text(allParameterNamesAndUnits[Current_layerID][Current_levelID], 10, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + 0.5f * SOLARCHVISION_C_Pixel);

          noStroke();
          fill(0);
          textSize(2.0f * MessageSize);
          textAlign(RIGHT, CENTER);
          /*
          text(
              nf(gridYear                 [Current_timeID][Current_layerID][Current_levelID][Current_memberID], 4) + "-" +
              nf(gridMonth                [Current_timeID][Current_layerID][Current_levelID][Current_memberID], 2) + "-" +
              nf(gridDay                  [Current_timeID][Current_layerID][Current_levelID][Current_memberID], 2) + "T" +
              nf(gridHour                 [Current_timeID][Current_layerID][Current_levelID][Current_memberID], 2) + ":" +
              nf(gridMinute               [Current_timeID][Current_layerID][Current_levelID][Current_memberID], 2) + ":" +
              nf(gridSecond               [Current_timeID][Current_layerID][Current_levelID][Current_memberID], 2) + "Z-P" +
              nf(gridForecastConvertedTime[Current_timeID][Current_layerID][Current_levelID][Current_memberID], 3, 2),
                SOLARCHVISION_W_Pixel - 10, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + 0.5f * SOLARCHVISION_C_Pixel);
          */

          Calendar timeNow = Calendar.getInstance();
          timeNow.set(Calendar.YEAR,   gridYear  [Current_timeID][Current_layerID][Current_levelID][Current_memberID]);
          timeNow.set(Calendar.MONTH,  gridMonth [Current_timeID][Current_layerID][Current_levelID][Current_memberID] - 1);
          timeNow.set(Calendar.DATE,   gridDay   [Current_timeID][Current_layerID][Current_levelID][Current_memberID]);

          timeNow.set(Calendar.HOUR_OF_DAY,       gridHour                 [Current_timeID][Current_layerID][Current_levelID][Current_memberID]);
          timeNow.add(Calendar.HOUR_OF_DAY, (int) gridForecastConvertedTime[Current_timeID][Current_layerID][Current_levelID][Current_memberID]);

          timeNow.set(Calendar.MINUTE, gridMinute[Current_timeID][Current_layerID][Current_levelID][Current_memberID]);
          timeNow.add(Calendar.MINUTE, (int) (
            (gridForecastConvertedTime[Current_timeID][Current_layerID][Current_levelID][Current_memberID] % 1.0) * 60
          ));

          timeNow.set(Calendar.SECOND, gridSecond[Current_timeID][Current_layerID][Current_levelID][Current_memberID]);
          // TODO: add remainder of gridForecastConvertedTime when needed

          text(
              nf(timeNow.get(Calendar.YEAR), 4) + "-" +
              nf(timeNow.get(Calendar.MONTH) + 1, 2) + "-" +
              nf(timeNow.get(Calendar.DATE), 2) + " " +
              nf(timeNow.get(Calendar.HOUR_OF_DAY), 2) + ":" +
              nf(timeNow.get(Calendar.MINUTE), 2) +
              // ":" + nf(timeNow.get(Calendar.SECOND), 2) +
              "Z",
              SOLARCHVISION_W_Pixel - 10, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + 0.5f * SOLARCHVISION_C_Pixel);

        }
      }

      if (DATA_Viewport_Update == true) {
        UI_BAR_d_Update = true;
      }

      if (automated == USER_INT) {
        DATA_Viewport_Update = false;

        frameRate(16);

    /*
        if (frameCount % 16 == 0) {
          Current_timeID += 1;
          Current_timeID %= DATA_numTimes;

          if (DATA_numTimes > 1) {
            DATA_Viewport_Update = true;
            UI_BAR_d_Update = true;
          }
        }

        if (scenarios_DisplayOption == 0) {
          if (frameCount % 1 == 0) {
            Current_memberID += 1;
            Current_memberID %= DATA_numMembers;

            if (DATA_numMembers > 1) {
              DATA_Viewport_Update = true;
              UI_BAR_d_Update = true;
            }
          }
        }

    */

      }
      else if ((automated == AUTO_BMP) ||
              (automated == AUTO_JPG) ||
              (automated == AUTO_PNG) ||
              (automated == AUTO_TIF) ||
              (automated == AUTO_PDF)) {
        if (automated == AUTO_PDF) {
          endRecord();
        }
        else {
          if (DATA_recLayers[Current_layerID]) {
            recordFrame(Current_timeID, Current_layerID, Current_levelID, Current_memberID);
          }
        }

        Current_timeID += 1;
        if (Current_timeID == DATA_numTimes) {
          Current_timeID = 0;
        /*
          Current_memberID += 1;
        }
        if (Current_memberID == DATA_numMembers) {
          Current_memberID = 0;
        */
          Current_layerID += 1;
        }
        if (Current_layerID == DATA_numLayers) {
          Current_layerID = 0;
          Current_levelID += 1;
        }
        if (Current_levelID == DATA_numLevels) exit();
      }

      else if (automated == AUTO_GIF) {
        if (Current_timeID == 0) {
          gifExport = new GifMaker(this,
            getOutputFolder(Current_timeID, Current_layerID, Current_levelID, Current_memberID) + "/" +
                  FileStamp(Current_timeID, Current_layerID, Current_levelID, Current_memberID) + ".gif");

          gifExport.setQuality(255);               // default: 10
          gifExport.setRepeat(0);                  // make it an "endless" animation
          //gifExport.setTransparent(255,255,255);   // white is transparent
        }

        // we decided not to add the very first frame to solve the issue with the display of zero values of the accumulative layers.
        if (Current_timeID > 0) {
          gifExport.setDelay(1000);
          gifExport.addFrame();
        }

        Current_timeID += 1;
        if (Current_timeID == DATA_numTimes) {
          gifExport.finish();

          Current_timeID = 0;
          Current_layerID += 1;
        }
        if (Current_layerID == DATA_numLayers) {
          Current_layerID = 0;
          Current_levelID += 1;
        }
        if (Current_levelID == DATA_numLevels) exit();

      }

      else if (automated == AUTO_XML) {
        // Unlike the image AUTO_* modes above, this doesn't need to
        // advance Current_timeID/layerID/levelID frame by frame -
        // exportRunSamplesXML loops every loaded time/layer/level/
        // member itself in one pass. By the time this branch is
        // reachable, DATA_Downloaded and DATA_Postprocessed are both
        // already true (same gate the image AUTO_* modes rely on),
        // so allDataValues is fully populated. One file per
        // stationAndNearbyPoints+= location (not one shared file for all of
        // them), so fire once per station and exit.
        for (int c = 0; c < DATA_allStationLat.length; c++) {
          String outFile = OutputFolder +
            runTimeString() + "_" +
            DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01] + "_" +
            DATA_allStationName[c] + ".xml";

          exportRunSamplesXML(DATA_allStationKm[c], DATA_allStationLat[c], DATA_allStationLon[c], DATA_allStationName[c], outFile);
        }

        exit();
      }

      if (UI_BAR_d_Update == true) {
        if (automated == USER_INT) {
          //////////////////////////////////////

          UI_BAR_d_Update = true; //<<<<
          SOLARCHVISION_draw_window_BAR_d(); // <<<<<<<<<<<<<<<

          //////////////////////////////////////
        }
      }
    }

/*
    gridSouthLat = -(90.0f - 180.0f * (mouseY - (SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel)) / (1.0f * SOLARCHVISION_H_Pixel));
    gridSouthLon = -180.0f + 360.0f * mouseX / (1.0f * SOLARCHVISION_W_Pixel);

    DATA_Viewport_Update = true;

    textSize(25);
    text("gridSouthLat = " + nf(gridSouthLat, 0, 0) + "\n" +
        "gridSouthLon = " + nf(gridSouthLon, 0, 0) + "\n" +
        "gridRotation = " + nf(gridRotation, 0, 0), width/2, height/2);
*/

  }

  String DATA_Filename = "";

  String getGrib2Link () {
    String l = "";

    if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("CMC")) {
      String b = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY03];
      if (!(
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPA")) ||
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPA")) ||
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP"))
      )) {
        b += nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "/WXO-DD/";
      }

      if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP")) {
        l = b + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "/" + DATA_Filename;
      }
      else if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPA")) ||
              (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPA"))) {
        Calendar timeNow = Calendar.getInstance();
        timeNow.set(Calendar.YEAR,  DATA_ModelYear);
        timeNow.set(Calendar.MONTH, DATA_ModelMonth - 1);
        timeNow.set(Calendar.DATE,  DATA_ModelDay);
        timeNow.set(Calendar.HOUR_OF_DAY, DATA_ModelRun);
        timeNow.add(Calendar.HOUR_OF_DAY, DATA_ModelTime);

        b += nf(timeNow.get(Calendar.YEAR), 4) + nf(timeNow.get(Calendar.MONTH) + 1, 2) + nf(timeNow.get(Calendar.DATE), 2) + "/WXO-DD/";

        l = b + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "/" + nf(timeNow.get(Calendar.HOUR_OF_DAY), 2) + "/" + DATA_Filename;
      }
      else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("CanSIPS")) {
        l = b + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "/" + nf(DATA_ModelYear, 2) + "/" + nf(DATA_ModelMonth, 2) + "/" + DATA_Filename;
      }
      else if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GDWPS")) ||
              (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDWPS"))) {
        l = b + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "/" + nf(DATA_ModelRun, 2) + "/" + DATA_Filename;
      }
      else {
        l = b + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "/" + nf(DATA_ModelRun, 2) + "/" + nf(DATA_ModelTime, 3) + "/" + DATA_Filename;
      }
    }
    else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("NOAA")) {
      if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEFS")) {
        l = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY03] + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "?file=" + DATA_Filename;
        l += "&dir=%2F" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "." + nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "%2F" + nf(DATA_ModelRun, 2) + "%2Fatmos%2Fpgrb2sp25";
      }
      else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GFS")) {
        l = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY03] + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "?file=" + DATA_Filename;
        l += "&dir=%2F" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "." + nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "%2F" + nf(DATA_ModelRun, 2) + "%2Fatmos";
      }
      else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GLWU")) {
        l = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY03] + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "?file=" + DATA_Filename;
        l += "&dir=%2F" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "." + nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2);
      }
      else {
        l = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY03] + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "?file=" + DATA_Filename;
        l += "&dir=%2F" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "." + nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2);
      }

      if(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRRR")) {
        l += "%2Fconus";
      }
    }
    else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("ECMWF")) {
      l =
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY03] + "/" +
        nf(DATA_ModelYear, 4) +
        nf(DATA_ModelMonth, 2) +
        nf(DATA_ModelDay, 2) + "/" +
        nf(DATA_ModelRun, 2) + "z/" +
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY04] + "/" +
        DATA_Filename;
    }

    return l;
  }

  // CMC/NOAA only - ECMWF's own per-hour .index lookup already
  // covers every layer in one shared, cheap request, so there's
  // nothing to pre-check there. Rebuilds DATA_allLayers/DATA_recLayers
  // /DATA_optionalLayers in place, dropping any optional layer absent
  // at every one of a few probed forecast hours (not just the first -
  // forecast hour 0 itself is known to lack proper files for several
  // accumulation-type fields even on domains that publish them
  // reliably from hour 1 onward, so a single-hour check could wrongly
  // drop a layer we'll actually need). Required layers are never
  // probed or dropped - a required layer missing entirely still
  // aborts the run via the usual fetchFailed handling, as before.
  void dropOptionalLayersUnavailableForThisDomain () {
    if (!DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("CMC") &&
        !DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("NOAA")) {
      return;
    }

    LinkedHashSet<Integer> probeHours = new LinkedHashSet<Integer>();
    probeHours.add(DATA_ModelBegin);
    probeHours.add(min(DATA_ModelBegin + DATA_ModelStep, DATA_ModelEnd));
    probeHours.add(min(DATA_ModelBegin + 2 * DATA_ModelStep, DATA_ModelEnd));

    int savedModelTime = DATA_ModelTime;
    String savedFilename = DATA_Filename;

    int[] newAllLayers = new int[0];
    boolean[] newRecLayers = new boolean[0];
    boolean[] newOptionalLayers = new boolean[0];

    for (int layerID = 0; layerID < DATA_allLayers.length; layerID++) {
      boolean keep = true;

      if (DATA_optionalLayers[layerID]) {
        boolean foundAtAnyProbeHour = false;
        String lastTriedFilename = "";

        for (int levelID = 0; (levelID < DATA_allLevels.length) && !foundAtAnyProbeHour; levelID++) {
          for (int hour : probeHours) {
            DATA_ModelTime = hour;
            DATA_Filename = getGrib2Filename(hour, DATA_allLayers[layerID], DATA_allLevels[levelID]);
            lastTriedFilename = DATA_Filename;

            if (probeUrlExists(getGrib2Link())) {
              foundAtAnyProbeHour = true;
              break;
            }
          }
        }

        if (!foundAtAnyProbeHour) {
          keep = false;
          printSkipped("domain=" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01] +
            " file=" + lastTriedFilename +
            " - optional layer not available at any of " + probeHours.size() +
            " probed forecast hour(s) for this domain - excluded from this run entirely, no memory allocated for it");
        }
      }

      if (keep) {
        newAllLayers = (int[]) concat(newAllLayers, new int[] { DATA_allLayers[layerID] });
        newRecLayers = (boolean[]) concat(newRecLayers, new boolean[] { DATA_recLayers[layerID] });
        newOptionalLayers = (boolean[]) concat(newOptionalLayers, new boolean[] { DATA_optionalLayers[layerID] });
      }
    }

    DATA_allLayers = newAllLayers;
    DATA_recLayers = newRecLayers;
    DATA_optionalLayers = newOptionalLayers;

    DATA_ModelTime = savedModelTime;
    DATA_Filename = savedFilename;
  }

  // A 1-byte ranged GET rather than HEAD: some of these URLs (NOAA's
  // grib-filter CGI endpoints in particular) are dynamic, not static
  // files, and a HEAD request isn't reliably honored by every such
  // endpoint the way a plain ranged GET is. 200 (server ignored the
  // range, sent the whole thing) or 206 (partial content) both mean
  // the file exists; anything else, or a thrown exception, means it
  // doesn't - same "absent" treatment either way.
  boolean probeUrlExists (String link) {
    try {
      HttpClient client = HttpClient.newHttpClient();

      HttpRequest request = HttpRequest.newBuilder()
        .uri(URI.create(link))
        .header("Range", "bytes=0-0")
        .GET()
        .build();

      HttpResponse<byte[]> response = client.send(request, HttpResponse.BodyHandlers.ofByteArray());
      int status = response.statusCode();
      return (status == 200) || (status == 206);
    }
    catch (Exception e) {
      return false;
    }
  }

  String getGrib2Filename (int k, int l, int h) {
    String return_txt = "";

    String F_L = DATA_ParameterLevel[l][h];

    if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("CMC")) {
      if (l == LAYER_rain) {
        if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS"))) {
          F_L = "WEARN_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_freezingrain) {
        if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS"))) {
          F_L = "WEAFR_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_icepellets) {
        if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS"))) {
          F_L = "WEAPE_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_snow) {
        if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPS")) ||
            (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS"))) {
          F_L = "WEASN_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      // GDPS/RDPS don't need an override here - their generic
      // DATA_ParameterLevel default ("ARAIN3H_Sfc" etc.) is turned into
      // the real "Rain-Accum3h_" etc. name by the .replace() chain
      // further below, the same way ARAIN_Sfc already becomes
      // "Rain-Accum_" for LAYER_rain. HRDPS needs an explicit override
      // (not a .replace(), since its own filename branch below uses F_L
      // directly) because its real field only exists at a 1h window, not
      // 3h: confirmed via a live MSC Datamart listing, 2026-12-06.
      if (l == LAYER_rainaccum) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "WEARN-Accum1h_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_freezingrainaccum) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "WEAFR-Accum1h_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_icepelletsaccum) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "WEAPE-Accum1h_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_snowaccum) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "WEASN-Accum1h_Sfc";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      // The 3 top-of-atmosphere radiation rows default to level "NTAtm"
      // (matches GDPS's and RDPS's real filenames, confirmed live on MSC
      // Datamart, 2026-12-06: e.g.
      // "..._DownwardShortwaveRadiationFlux-Accum_NTAtm_..." for GDPS/RDPS,
      // and "..._UpwardLongwaveRadiationFlux_NTAtm_..." for RDPS). HRDPS
      // uses a different level string for the same level, "NTAT" (no
      // lowercase "tm") - also confirmed live the same day, e.g.
      // "..._DSWRF_NTAT_...". HRDPS's filename branch below uses F_L
      // directly (no .replace() chain), so without this override these 3
      // rows would build a filename MSC Datamart never actually serves.
      if (l == LAYER_solarcomingshort) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "DSWRF_NTAT";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_solaruplong) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "ULWRF_NTAT";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_solarupshort) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "USWRF_NTAT";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_windU) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "UGRD_TGL_10m";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_windV) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "VGRD_TGL_10m";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_soilmoisture) {
        // GEPS and REPS turned out to need 2 DIFFERENT fixes, confirmed
        // live on MSC Datamart, 2026-12-06 - they were wrongly sharing
        // one override:
        // - GEPS's real field isn't named "VSOILM_" at all - it's
        //   "SWAT_", at level "DBLL_10cm" (matches GEPS's own TSOIL
        //   level below), e.g.
        //   "CMC_geps-raw_SWAT_DBLL_10cm_latlon0p5x0p5_..._allmbrs.grib2".
        // - REPS does use "VSOILM_", but at level "DBS-10cm" (hyphen,
        //   no leading "0-"), not "DBLL_10cm" - e.g.
        //   "..._MSC_REPS_VSOILM_DBS-10cm_RLatLon0.09x0.09_PT006H.grib2".
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "SWAT_DBLL_10cm";
          DATA_ParameterLevel[l][h] = F_L;
        }
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("REPS")) {
          F_L = "VSOILM_DBS-10cm";
          DATA_ParameterLevel[l][h] = F_L;
        }
        // HRDPS doesn't translate this row (its filename branch uses F_L
        // directly) and its real field is named "SOILW_", not "VSOILM_",
        // at level "DBS-0-10cm" (hyphen, not "to") - confirmed live on
        // MSC Datamart, 2026-12-06.
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "SOILW_DBS-0-10cm";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_soiltemperature) {
        // GEPS's real TSOIL level is "DBLL_10cm" (matches the default
        // row already, confirmed live 2026-12-06) - kept here anyway for
        // symmetry/clarity with the soilmoisture block above. REPS's
        // real level is "DBS-10cm" (hyphen, no leading "0-"), not
        // "DBLL_10cm" - confirmed live the same day, e.g.
        // "..._MSC_REPS_TSOIL_DBS-10cm_RLatLon0.09x0.09_PT006H.grib2".
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "TSOIL_DBLL_10cm";
          DATA_ParameterLevel[l][h] = F_L;
        }
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("REPS")) {
          F_L = "TSOIL_DBS-10cm";
          DATA_ParameterLevel[l][h] = F_L;
        }
        // HRDPS keeps the "TSOIL_" name but uses level "DBS-0-10cm"
        // (hyphen, not "to") rather than the GDPS/RDPS-style
        // "DBS-0to10cm" - confirmed live on MSC Datamart, 2026-12-06.
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) {
          F_L = "TSOIL_DBS-0-10cm";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_drybulb) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "TMP_TGL_2m";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_dewpoint) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "DPT_TGL_2m";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_depression) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "DEPR_TGL_2m";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_relhum) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "RH_TGL_2m";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_spchum) {
        // GEPS's SPFH is at level "TGL_2" (no trailing "m"), unlike
        // TMP/RH's "TGL_2m" - confirmed live on MSC Datamart, 2026-12-06
        // ("CMC_geps-raw_SPFH_TGL_2_latlon0p5x0p5_..."). DPT and DEPR
        // (dewpoint/depression) don't appear anywhere in GEPS's own
        // listing at all, confirmed absent the same day, so those 2
        // overrides are left as-is - empty either way.
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "SPFH_TGL_2";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_meanpressure) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "PRMSL_MSL_0";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_precipitation) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "APCP_SFC_0";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_precipitation) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("REPS")) {
          F_L = "APCP_SFC";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_cloudcover) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "TCDC_SFC_0";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (l == LAYER_cloudcover) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("REPS")) {
          F_L = "TCDC_SFC";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      // REPS doesn't translate this row (uses F_L directly, like
      // HRDPS) and its real level string is all-caps "SFC", not the
      // shared default row's "Sfc" - confirmed live on MSC Datamart,
      // 2026-12-06 ("..._MSC_REPS_PRES_SFC_RLatLon0.09x0.09_..."). A
      // case mismatch like this would silently 404 since the server is
      // case-sensitive.
      if (l == LAYER_surfpressure) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("REPS")) {
          F_L = "PRES_SFC";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      // GEPS uses the same "_SFC_0" ensemble-style level suffix as
      // PRMSL/APCP/TCDC above for CAPE too, not the plain "Sfc" the
      // shared default row uses - confirmed live on MSC Datamart,
      // 2026-12-06 ("CMC_geps-raw_CAPE_SFC_0_latlon0p5x0p5_..."). HLCY
      // wasn't found at all in GEPS's own listing, so it's left as-is
      // (comes back empty either way, same as GDPS/RDPS).
      if (l == LAYER_convpotenergy) {
        if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) {
          F_L = "CAPE_SFC_0";
          DATA_ParameterLevel[l][h] = F_L;
        }
      }

      if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP")) {
        Calendar timeNow = Calendar.getInstance();
        timeNow.set(Calendar.YEAR,  DATA_ModelYear);
        timeNow.set(Calendar.MONTH, DATA_ModelMonth - 1);
        timeNow.set(Calendar.DATE,  DATA_ModelDay);
        timeNow.set(Calendar.HOUR_OF_DAY, DATA_ModelRun);
        timeNow.add(Calendar.HOUR_OF_DAY, DATA_ModelTime);

        return_txt = nf(timeNow.get(Calendar.YEAR), 4) + nf(timeNow.get(Calendar.MONTH) + 1, 2) + nf(timeNow.get(Calendar.DATE), 2) + nf(timeNow.get(Calendar.HOUR_OF_DAY), 2) + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "_" + F_L + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + "_000" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("CanSIPS")) {
        return_txt = nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "_" +
          F_L
            .replace("TMP_", "AirTemp_")
        + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + "_P" + nf(DATA_ModelTime, 2) + "M" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPA")) ||
              (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPA"))) {
        Calendar timeNow = Calendar.getInstance();
        timeNow.set(Calendar.YEAR,  DATA_ModelYear);
        timeNow.set(Calendar.MONTH, DATA_ModelMonth - 1);
        timeNow.set(Calendar.DATE,  DATA_ModelDay);
        timeNow.set(Calendar.HOUR_OF_DAY, DATA_ModelRun);
        timeNow.add(Calendar.HOUR_OF_DAY, DATA_ModelTime);

        // RDPA/HRDPA's raw F_L branch needs 2 fixes, both confirmed
        // live, 2026-12-06:
        // 1) This row's default ("APCP6H_Sfc") never matches anything
        //    real here - RDPA/HRDPA don't translate it like
        //    GDPS/RDPS do, they publish it literally as
        //    "APCP-Accum6h_Sfc" (hyphenated), so it needs the same
        //    override as the dedicated LAYER_rain/freezingrain/
        //    icepellets/snow overrides already use elsewhere.
        // 2) Every recent run (the only kind this app actually
        //    fetches) is published as "MSC_HRDPA-Prelim_..."/
        //    "MSC_RDPA-Prelim_..." - the plain "MSC_HRDPA_"/
        //    "MSC_RDPA_" name (no "-Prelim") only appears once MSC
        //    finalizes that hour, roughly 6 hours later - so the
        //    domain name needs the "-Prelim" suffix added here to
        //    match what is actually available for anything recent.
        String F_L_RDPA_HRDPA = F_L;
        if (F_L_RDPA_HRDPA.equals("APCP6H_Sfc")) { F_L_RDPA_HRDPA = "APCP-Accum6h_Sfc"; }
        return_txt = nf(timeNow.get(Calendar.YEAR), 4) + nf(timeNow.get(Calendar.MONTH) + 1, 2) + nf(timeNow.get(Calendar.DATE), 2) + "T" + nf(timeNow.get(Calendar.HOUR_OF_DAY), 2) + "Z_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "-Prelim_" + F_L_RDPA_HRDPA + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + "_PT0H" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else if (
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("REPS")) ||
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS"))
      ) {
        // The 4 accum layers below are confirmed (live MSC Datamart
        // listing, 2026-12-06) to live under HRDPS's separate "Weather
        // Elements on Grid" (WEonG) product, whose model-name segment is
        // "MSC_HRDPS-WEonG" rather than plain "MSC_HRDPS" - e.g.
        // 20261206T00Z_MSC_HRDPS-WEonG_WEARN-Accum1h_Sfc_RLatLon0.0225_PT003H.grib2
        // The pre-existing LAYER_rain/freezingrain/icepellets/snow
        // WEARN_Sfc/etc. wiring above likely has this same gap (it was
        // never WEonG-prefixed either) - left alone here since it's
        // outside what was asked this round, but worth the identical fix
        // if it's revisited.
        String domainNamePrefix = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05];
        if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("HRDPS")) &&
            ((l == LAYER_rainaccum) || (l == LAYER_snowaccum) ||
             (l == LAYER_freezingrainaccum) || (l == LAYER_icepelletsaccum))) {
          domainNamePrefix += "-WEonG";
        }
        return_txt = nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "T" + nf(DATA_ModelRun, 2) + "Z_" + domainNamePrefix + "_" + F_L + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + "_PT" + nf(k, 3) + "H" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else if (
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GDPS")) ||
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDPS"))
      ) {
        return_txt = nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "T" + nf(DATA_ModelRun, 2) + "Z_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "_" + 
          F_L
            .replace("UGRD_", "WindU_")
            .replace("VGRD_", "WindV_")
            .replace("WIND_", "WindSpeed_")
            .replace("WDIR_", "WindDir_")
            .replace("TCDC_", "TotalCloudCover_")
            .replace("ALBDO_", "Albedo_")
            .replace("PRMSL_", "Pressure_")
            .replace("PRATE_", "PrecipRate_")
            .replace("APCP_", "Precip-Accum_")
            .replace("APCP6H_", "Precip-Accum6h_")
            .replace("ARAIN_", "Rain-Accum_")
            .replace("AFRAIN_", "FreezingRain-Accum_")
            .replace("AICEP_", "IcePellets-Accum_")
            .replace("ASNOW_", "Snow-Accum_")
            .replace("ARAIN3H_", "Rain-Accum3h_")
            .replace("AFRAIN3H_", "FreezingRain-Accum3h_")
            .replace("AICEP3H_", "IcePellets-Accum3h_")
            .replace("ASNOW3H_", "Snow-Accum3h_")
            .replace("DSWRF_", "DownwardShortwaveRadiationFlux-Accum_")
            .replace("NLWRS_", "NetLongwaveRadiationFlux-Accum_")
            .replace("NSWRS_", "NetShortwaveRadiationFlux-Accum_")
            .replace("DLWRF_", "DownwardLongwaveRadiationFlux-Accum_")
            .replace("DSWRF_", "DownwardShortwaveRadiationFlux-Accum_")
            .replace("ULWRF_", "UpwardLongwaveRadiationFlux_")
            .replace("USWRF_", "UpwardShortwaveRadiationFlux_")
            .replace("HGT_", "GeopotentialHeight_")
            .replace("RH_", "RelativeHumidity_")
            .replace("SPFH_", "SpecificHumidity_")
            .replace("DPT_", "DewPoint_")
            .replace("DEPR_", "DewPointDepression_")
            .replace("TMP_", "AirTemp_")
            // Confirmed live on GDPS/RDPS, 2026-12-06.
            .replace("TSOIL_", "SoilTemp_")
            .replace("VSOILM_", "SoilVolumetricWaterContent_")
          + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + "_PT" + nf(k, 3) + "H" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else if (
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("RDWPS")) ||
        (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GDWPS"))
      ) {
        return_txt = nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "T" + nf(DATA_ModelRun, 2) + "Z_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "_" + F_L + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + "_PT" + nf(k, 3) + "H" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else {
        return_txt = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "_" + F_L + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + "_" + nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + nf(DATA_ModelRun, 2) + "_P" + nf(k, 3) + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
    }

    else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("NOAA")) {
      if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEFS")) {
        //"gec00", "gep01", "gep02", ... "gep20"

        return_txt = "gep01" + ".t" + nf(DATA_ModelRun, 2) + "z." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07] + ".f" + nf(k, 3);
      }
      else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GFS")) {
        return_txt = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + ".t" + nf(DATA_ModelRun, 2) + "z." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07] + "." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + ".f" + nf(k, 3);
      }
      else if (
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("NAM11") ||
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("NAM12") ||
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("NAM32")
      ) {
        return_txt = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + ".t" + nf(DATA_ModelRun, 2) + "z." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + nf(k, 2) + ".tm" + nf(DATA_ModelRun, 2) + "." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GLWU")) {
        return_txt = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + ".t" + nf(DATA_ModelRun, 2) + "z." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }
      else {
        return_txt = DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + ".t" + nf(DATA_ModelRun, 2) + "z." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] + nf(k, 2) + "." + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
      }

      // LAYER_soilmoisture's row carries the CMC-side name "VSOILM_..."
      // (for GDPS/RDPS's .replace() chain) or the HRDPS-side "SOILW_..."
      // override, but GFS's own real var is "SOILW" too, not "VSOILM" -
      // confirmed live on GFS's pgrb2 inventory, 2026-12-06 ("0-0.1 m
      // below ground | SOILW | Volumetric Soil Moisture Content"). HRRR
      // doesn't publish any soil temperature/moisture field at all in
      // its main surface product (confirmed absent the same day), so no
      // override is added for it here - it stays empty either way.
      // GEFS's pgrb2s product carries the same TSOIL/SOILW pair at the
      // same 0-0.1 m below ground level as GFS - confirmed live on
      // gep01, 2026-12-06 - so it needs this same var override too.
      // All 3 NAM products (awip32/conusnest.hiresf/awak3d) confirmed
      // the same TSOIL/SOILW naming at the same depth, 2026-12-06.
      if ((l == LAYER_soilmoisture) && (
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GFS") ||
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEFS") ||
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("NAM11") ||
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("NAM12") ||
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("NAM32")
      )) {
        return_txt += "&var_SOILW=on";
      }
      else {
        return_txt += "&var_" + split(F_L, "_")[0] +"=on";
      }

      if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GLWU")) {
        // The 3 swell fields (now SWELL/SWPER/SWDIR after the rename
        // above) aren't at "surface" on GLWU like the rest of its wave
        // fields - they're at "1 in sequence" (the first/dominant
        // swell partition), confirmed live, 2026-12-06, same as every
        // other NCEP WAVEWATCH III wave product (gfswave, gwes, akw).
        if ((l == LAYER_swellwavesheight) || (l == LAYER_swellwaveperiod) || (l == LAYER_swellwavedirtrue)) {
          return_txt += "&lev_1_in_sequence=on";
        }
        else {
          return_txt += "&lev_surface=on";
        }
      }
      else {
        if (l == LAYER_cloudcover) {
          return_txt += "&lev_entire_atmosphere=on";
        }
        else if (l == LAYER_cloudhigh) {
          return_txt += "&lev_high_cloud_layer=on";
        }
        else if (l == LAYER_cloudmiddle) {
          return_txt += "&lev_middle_cloud_layer=on";
        }
        else if (l == LAYER_cloudlow) {
          return_txt += "&lev_low_cloud_layer=on";
        }
        else if (l == LAYER_cloudceiling) {
          return_txt += "&lev_cloud_ceiling=on";
        }
        else if (l == LAYER_cloudtop) {
          return_txt += "&lev_cloud_top=on";
        }
        // GFS's TSOIL/SOILW are at "0-0.1 m below ground" for the
        // shallowest layer, not "surface" - confirmed live, 2026-12-06.
        else if ((l == LAYER_soiltemperature) || (l == LAYER_soilmoisture)) {
          return_txt += "&lev_0-0.1_m_below_ground=on";
        }
        else if (l == LAYER_meanpressure) {
          return_txt += "&lev_mean_sea_level=on";
        }
        // HLCY (storm relative helicity) was falling through to the
        // generic "surface" default below, but it isn't published at
        // the surface on NOAA domains - confirmed live on HRRR,
        // 2026-12-06 ("row 134: 3000-0 m above ground, row 135:
        // 1000-0 m above ground"); this wires in the standard 0-3km
        // layer, the one commonly used for storm-relative helicity.
        else if (l == LAYER_surfhelicity) {
          return_txt += "&lev_3000-0_m_above_ground=on";
        }

        else {
          if (h == 0) {
            if ((l == LAYER_windU) ||
                (l == LAYER_windV) ||
                (l == LAYER_windspd) ||
                (l == LAYER_winddir)) {
              return_txt += "&lev_10_m_above_ground=on";
            }
            if ((l == LAYER_drybulb) ||
                (l == LAYER_dewpoint) ||
                (l == LAYER_depression) ||
                (l == LAYER_spchum) ||
                (l == LAYER_relhum)) {
              return_txt += "&lev_2_m_above_ground=on";
            }
            else {
              return_txt += "&lev_surface=on";
            }
          }
          else if ((h == 1) || (h == 2)) {
            return_txt += "&lev_80_m_above_ground=on";
          }
          else if (h == 3) {
            // Fixed 2026-12-06: was missing the trailing "n"
            // ("=o" instead of "=on"), which built an invalid
            // query parameter.
            return_txt += "&lev_100_m_above_ground=on";
          }
          else if (h == 4) {
            return_txt += "&lev_850_mb=on";
          }
          else if (h == 5) {
            return_txt += "&lev_700_mb=on";
          }
          else if (h == 6) {
            return_txt += "&lev_500_mb=on";
          }
          else if (h == 7) {
            return_txt += "&lev_250_mb=on";
          }
        }

        return_txt += "&leftlon=0&rightlon=360&toplat=90&bottomlat=-90";
      }
    }
    else if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("ECMWF")) {
      return_txt =
        nf(DATA_ModelYear, 4) +
        nf(DATA_ModelMonth, 2) +
        nf(DATA_ModelDay, 2) + "000000-" + DATA_ModelTime + "h-" +
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY05] + "-" +
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY06] +
        DATA_allDomains[Current_domainID][DOMAIN_PROPERTY07];
    }

    return return_txt;
  }

  void setAdjustParameters (int layerID) {
    PAL_Multiplier = 1;
    PAL_Offset = 0;
    PAL_Scale = 1;
    Impact_TYPE = Impact_PASSIVE;

    if (DATA_allLayers[layerID] == LAYER_flowXonly) {
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_flowXmeanpressure) {
      PAL_Offset = 101325;
      PAL_Scale = 0.0005f;
    }

    else if (DATA_allLayers[layerID] == LAYER_meanpressure) {
      PAL_Offset = 101325;
      PAL_Scale = 0.0005f;
    }

    else if (DATA_allLayers[layerID] == LAYER_surfpressure) {
      PAL_Offset = 101325;
      PAL_Scale = 0.00005f;
    }

    else if (DATA_allLayers[layerID] == LAYER_surfshowalter) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.1f;
    }

    else if (DATA_allLayers[layerID] == LAYER_surflifted) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.1f;
    }

    else if (DATA_allLayers[layerID] == LAYER_convpotenergy) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.001f;
    }

    else if (DATA_allLayers[layerID] == LAYER_surfhelicity) {
      PAL_Scale = 0.01f;
    }

    else if (DATA_allLayers[layerID] == LAYER_surfsensibleheat) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_surflatentheat) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_solarcomingshort) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_solarabsrbdshort) {
      PAL_Scale = 0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_solarabsrbdlong) {
      PAL_Scale = 0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_solarupshort) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_solaruplong) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_solardownshort) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_solardownlong) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_glohorrad) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_difhorrad) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_dirnorrad) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_tracker) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_fixlat) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_south45) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_south00) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_north00) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_east00) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_west00) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.002f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_difhoreff) {
      PAL_Scale = 0.0001f;
    }

    else if (DATA_allLayers[layerID] == LAYER_dirnoreff) {
      PAL_Scale = 0.0001f;
    }

    else if (DATA_allLayers[layerID] == LAYER_flowXdirecteffect) {
      PAL_Scale = 0.0001f;
    }

    else if (DATA_allLayers[layerID] == LAYER_windpower) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.001f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_flowXprecipitation) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.4f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if ((DATA_allLayers[layerID] == LAYER_precipitation) ||
            (DATA_allLayers[layerID] == LAYER_rain) ||
            (DATA_allLayers[layerID] == LAYER_freezingrain) ||
            (DATA_allLayers[layerID] == LAYER_icepellets) ||
            (DATA_allLayers[layerID] == LAYER_snow)) {
      PAL_Scale = 0.4f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_preciprate) {
      PAL_Scale = 0.4f * 3600;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_pastprecip) {
      PAL_Scale = 0.4f * 1 / 6.0f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_cloudcover) {
      PAL_Multiplier = 0.5f;
      PAL_Scale = 0.01f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_cloudhigh) {
      PAL_Multiplier = 0.5f;
      PAL_Scale = 0.01f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_cloudmiddle) {
      PAL_Multiplier = 0.5f;
      PAL_Scale = 0.01f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_cloudlow) {
      PAL_Multiplier = 0.5f;
      PAL_Scale = 0.01f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_relhum) {
      PAL_Scale = 0.04f;
      PAL_Offset = 50;
    }

    else if (DATA_allLayers[layerID] == LAYER_albedo) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.04f;
      PAL_Offset = 50;
    }

    else if (DATA_allLayers[layerID] == LAYER_land) {
      PAL_Offset = 0.5f;
      PAL_Multiplier = -1;
      PAL_Scale = -2.5f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_ice) {
      PAL_Offset = 0.5f;
      PAL_Scale = 2.5f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_depthsnow) {
      PAL_Offset = 0;
      PAL_Scale = 0.125f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_watersnow) {
      PAL_Offset = 0;
      PAL_Scale = 0.001f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_height) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.00075f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_cloudtop) {
      PAL_Scale = 0.001f;
    }

    else if (DATA_allLayers[layerID] == LAYER_cloudceiling) {
      PAL_Scale = 0.001f;
    }
    else if (DATA_allLayers[layerID] == LAYER_combwavesheight) {
      PAL_Scale = 0.4f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_swellwavesheight) {
      PAL_Scale = 0.4f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_windwavesheight) {
      PAL_Scale = 0.4f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_windwaveperiod) {
      PAL_Scale = 0.1f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_swellwaveperiod) {
      PAL_Scale = 0.1f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_peakwaveperiod) {
      PAL_Scale = 0.1f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_spchum) {
      PAL_Scale = 200;
      PAL_Offset = 0.01f;
    }

    else if (DATA_allLayers[layerID] == LAYER_soilmoisture) {
      PAL_Scale = 2;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_soiltemperature) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.05f;
    }

    else if (DATA_allLayers[layerID] == LAYER_watertemperature) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.05f;
    }

    else if (DATA_allLayers[layerID] == LAYER_drybulb) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.05f;
    }

    else if (DATA_allLayers[layerID] == LAYER_dewpoint) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.05f;
    }

    else if (DATA_allLayers[layerID] == LAYER_depression) {
      PAL_Multiplier = -1;
      PAL_Scale = -0.05f;
    }

    else if (DATA_allLayers[layerID] == LAYER_swellwavedirtrue) {
      PAL_Offset = 180;
      PAL_Multiplier = -1;
      PAL_Scale = -0.01f;
    }

    else if (DATA_allLayers[layerID] == LAYER_windwavedirtrue) {
      PAL_Offset = 180;
      PAL_Multiplier = -1;
      PAL_Scale = -0.01f;
    }

    else if (DATA_allLayers[layerID] == LAYER_winddir) {
      PAL_Offset = 180;
      PAL_Multiplier = -1;
      PAL_Scale = -1 / 90.0f;
    }

    else if (DATA_allLayers[layerID] == LAYER_windspd) {
      PAL_Scale = 0.1f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_windU) {
      PAL_Scale = 0.1f;
    }

    else if (DATA_allLayers[layerID] == LAYER_windV) {
      PAL_Scale = 0.1f;
    }

    else if (DATA_allLayers[layerID] == LAYER_verticalvelocity) {
    }

    else if (DATA_allLayers[layerID] == LAYER_absolutevorticity) {
      PAL_Scale = 3600.0f;
    }

    else if (DATA_allLayers[layerID] == LAYER_Water_level_above_mean_sea_level) {
      PAL_Offset = 5;
      PAL_Multiplier = -1;
      PAL_Scale = -1;
    }

    else if (DATA_allLayers[layerID] == LAYER_X_component_of_the_water_velocity) {
      PAL_Scale = 2;
    }

    else if (DATA_allLayers[layerID] == LAYER_Y_component_of_the_water_velocity) {
      PAL_Scale = 2;
    }

    else if (DATA_allLayers[layerID] == LAYER_Modulus_of_the_water_velocity) {
      PAL_Scale = 2;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_Direction_of_the_water_velocity) {
      PAL_Offset = 180;
      PAL_Scale = 1 / 90.0f;
    }

    else if (DATA_allLayers[layerID] == LAYER_Froude_number) {
      PAL_Scale = 10;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_Shear_of_the_water_velocity) {
      PAL_Scale = 50;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_Specific_discharge) {
      PAL_Scale = 0.25f;
      Impact_TYPE = Impact_ACTIVE;
    }

    else if (DATA_allLayers[layerID] == LAYER_Water_Transport_Diffusion_Index) {
      PAL_Scale = 100.0f;
      Impact_TYPE = Impact_ACTIVE;
    }

    if(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00].startsWith("Lake-")) {
      if(!(
        (DATA_allLayers[layerID] == LAYER_windU) ||
        (DATA_allLayers[layerID] == LAYER_windV) ||
        (DATA_allLayers[layerID] == LAYER_flowXonly)
      )) {
        PAL_Scale *= 2;
      }
    }
  }

  float AdjustValue (float _val) {
    float _u = PAL_Scale * (_val - PAL_Offset);

    _u = 0.5f + 0.5f * _u;

    if (PAL_DIR == -1) _u = 1 - _u;
    if (PAL_DIR == -2) _u = 0.5f - 0.5f * _u;
    if (PAL_DIR == 2) _u =  0.5f * _u;

    return _u;

  }

  void create_gridPalettes (int layerID) {
    int pal_length = SOLARCHVISION_W_Pixel / 3;

    int RES1 = pal_length;
    int RES2 = PApplet.parseInt(0.05f * pal_length);

    PGraphics tmpGraphics = createGraphics(RES1, RES2);

    tmpGraphics.beginDraw();

    tmpGraphics.background(0);

    setAdjustParameters(layerID);

    for (int q = 0; q < 11; q += 1) {
      float _val = (q - 5) * 0.4f;

      if (Impact_TYPE == Impact_ACTIVE) _val = q * 0.2f;

      _val *= PAL_Multiplier;

      _val /= PAL_Scale;
      _val += PAL_Offset;

      float _u = AdjustValue(_val);

      float[] COL = SOLARCHVISION_GET_COLOR_STYLE(PAL_TYPE, _u);

      tmpGraphics.strokeWeight(0);
      tmpGraphics.stroke(COL[1], COL[2], COL[3], COL[0]);
      tmpGraphics.fill(COL[1], COL[2], COL[3], COL[0]);

      float x1 = q * (pal_length / 11.0f);
      float x2 = x1 + pal_length / 11.0f;
      float y1 = 0;
      float y2 = RES2;

      tmpGraphics.beginShape();
      tmpGraphics.vertex(x1, y1);
      tmpGraphics.vertex(x1, y2);
      tmpGraphics.vertex(x2, y2);
      tmpGraphics.vertex(x2, y1);
      tmpGraphics.endShape(CLOSE);

      if (COL[1] + COL[2] + COL[3] > 1.75f * 255) {
        tmpGraphics.stroke(127);
        tmpGraphics.fill(127);
        tmpGraphics.strokeWeight(0);
      } else {
        tmpGraphics.stroke(255);
        tmpGraphics.fill(255);
        tmpGraphics.strokeWeight(2);
      }

      String txtNumber = "";

      if (abs(_val) < 1) txtNumber = nf((roundTo(_val, 0.001f)), 1, 3);
      else if (abs(_val) < 100) txtNumber = nf((roundTo(_val, 0.1f)), 1, 1);
      else txtNumber = nf(PApplet.parseInt(roundTo(_val, 1)), 0);

      float txtSize = 0.5f * (y2 - y1);
      if (abs(_val) > 1000) txtSize *= 0.75f;

      tmpGraphics.textSize(txtSize);
      tmpGraphics.textAlign(CENTER, CENTER);

      tmpGraphics.text(txtNumber, 0.5f * (x1 + x2), 0.5f * (y1 + y2) - 0.1f * txtSize, 0);

    }

    tmpGraphics.endDraw();

    gridPalettes[layerID] = tmpGraphics;

  }

  float[][] gridPositions; // used for SHOP models

  float[][][][][] allDataValues;
  boolean Allocated_allDataValues = false;

  PImage[] gridPalettes = new PImage[DATA_numLayers];

  PImage gridStatistics;

  int Impact_ACTIVE = 1;
  int Impact_PASSIVE = 2;

  int Impact_TYPE = Impact_PASSIVE;

  int PAL_TYPE = 1;
  int PAL_DIR = 1;

  float PAL_Multiplier = 1;
  float PAL_Scale = 1;
  float PAL_Offset = 0;

  PImage create_gridImage_basic (int timeID, int layerID, int levelID, int memberID) {
    int RES1 = gridNx;
    int RES2 = gridNy;

    PImage img = createImage(RES1, RES2, ARGB);

    img.loadPixels();

    setAdjustParameters(layerID);

    boolean isLake = (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00].startsWith("Lake-"));

    for (int i = 0; i < gridNx * gridNy; i++) {
      int x = i % RES1;
      int y = i / RES1;

      float _val = allDataValues[timeID][layerID][levelID][memberID][i];

      if (is_undefined_FLOAT(_val) == false) {
        float _u = AdjustValue(_val);

        float[] COL = SOLARCHVISION_GET_COLOR_STYLE(PAL_TYPE, _u);

        if (!isLake && (COL[1] > 254) && (COL[2] > 254) && (COL[3] > 254)) COL[0] = 0;

        img.pixels[(RES2 - y - 1) * RES1 + x] = color(COL[1], COL[2], COL[3], COL[0]);
      }
      else {
        img.pixels[(RES2 - y - 1) * RES1 + x] = isLake ?
          color(255, 255, 255, 255) :
          color(0, 0, 0, 0);
      }
    }

    img.updatePixels();

    return img;
  }

  PImage create_gridImage_statistics (int[] timeIDs, int layerID, int[] levelIDs, int[] memberIDs, int num_overlay) {
    int RES1 = gridNx;
    int RES2 = gridNy;

    // note: there is no need to process when n==0 i.e. case of Base Scenarios

    PImage img = createImage(RES1, RES2, ARGB);

    img.loadPixels();

    setAdjustParameters(Current_layerID);

    boolean isLake = (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00].startsWith("Lake-"));

    for (int i = 0; i < gridNx * gridNy; i++) {
      int x = i % RES1;
      int y = i / RES1;

      float[] _values = new float[num_overlay];

      for (int nDrw = 0; nDrw < num_overlay; nDrw += 1) {
        Current_timeID = timeIDs[nDrw];
        Current_memberID = memberIDs[nDrw];
        Current_levelID = levelIDs[nDrw];

        _values[nDrw] = allDataValues[Current_timeID][Current_layerID][Current_levelID][Current_memberID][i];
      }

      float[] normals = SOLARCHVISION_NORMAL(_values);

      float _val = normals[DATA_allStatistics[Current_statisticID]];

      if (is_undefined_FLOAT(_val) == false) {
        float _u = AdjustValue(_val);

        float[] COL = SOLARCHVISION_GET_COLOR_STYLE(PAL_TYPE, _u);

        if (!isLake && (COL[1] > 254) && (COL[2] > 254) && (COL[3] > 254)) COL[0] = 0;

        img.pixels[(RES2 - y - 1) * RES1 + x] = color(COL[1], COL[2], COL[3], COL[0]);
      }
      else {
        img.pixels[(RES2 - y - 1) * RES1 + x] = isLake ?
          color(255, 255, 255, 255) :
          color(0, 0, 0, 0);

      }
    }

    img.updatePixels();

    return img;
  }

  PImage create_gridImage_SHOP (int timeID, int layerID, int levelID, int memberID) {
    int RES1 = gridNx;
    int RES2 = gridNy;

    PGraphics graphic = createGraphics(RES1, RES2);

    graphic.beginDraw();

    setAdjustParameters(layerID);

    for (int i = 0; i < SHOP_num_points; i++) {
      float _val = allDataValues[timeID][layerID][levelID][memberID][i];

      if (is_undefined_FLOAT(_val) == false) {
        float _u = AdjustValue(_val);

        float[] COL = SOLARCHVISION_GET_COLOR_STYLE(PAL_TYPE, _u);

        graphic.fill(COL[1], COL[2], COL[3], COL[0]);
        graphic.noStroke();

        float lon = gridPositions[i][0];
        float lat = gridPositions[i][1];

        float x = RES1 * (lon - SHOP_min_lon) / (SHOP_max_lon - SHOP_min_lon);
        float y = RES2 * (lat - SHOP_min_lat) / (SHOP_max_lat - SHOP_min_lat);

        graphic.ellipse(x, (RES2 - 1) - y, 3, 3);

      }
      else {
      }
    }

    graphic.endDraw();

    return graphic;
  }

  float[] getLonLat (float ix , float iy) {
    float lon = 0;
    float lat = 0;

    if (gridTypeOfProjection == 0) { // Latitude/longitude

      float lat1 = gridLa1;
      float lon1 = gridLo1;

      float lat2 = gridLa2;
      float lon2 = gridLo2;

      lon = ix * (lon2 - lon1) / PApplet.parseFloat(gridNx) + lon1;
      lat = iy * (lat2 - lat1) / PApplet.parseFloat(gridNy) + lat1;
    }

    if (gridTypeOfProjection == 1) { // Rotated latitude/longitude

      float lat1 = gridLa1;
      float lon1 = gridLo1;

      float lat2 = gridLa2;
      float lon2 = gridLo2;

      lon = ix * (lon2 - lon1) / PApplet.parseFloat(gridNx) + lon1;
      lat = iy * (lat2 - lat1) / PApplet.parseFloat(gridNy) + lat1;

      float t1 = 90 - gridSouthLon;
      float t2 = -gridSouthLat - 90;
      float t3 = gridRotation - 90;

      float x = cos_ang(lat) * cos_ang(lon);
      float y = cos_ang(lat) * sin_ang(lon);
      float z = sin_ang(lat);

      float t;

      t = -t3;
      {
        float tmp_x = x * cos_ang(t) - y * sin_ang(t);
        float tmp_y = y * cos_ang(t) + x * sin_ang(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = -t2;
      {
        float tmp_y = y * cos_ang(t) - z * sin_ang(t);
        float tmp_z = z * cos_ang(t) + y * sin_ang(t);
        float tmp_x = x;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = -t1;
      {
        float tmp_x = x * cos_ang(t) - y * sin_ang(t);
        float tmp_y = y * cos_ang(t) + x * sin_ang(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      lat = asin_ang(z);
      lon = atan2_ang(y, x);

      if (lon < lon1) lon += 360;
      else if (lon > lon2) lon -= 360;

    }

    if (gridTypeOfProjection == 20) { // Polar Stereographic Projection

      float Lat1 = gridLa1;
      float Lon1 = gridLo1;

      float LatD = gridLaD;
      float LonV = gridLoV;

      float dx = gridDx;
      float dy = gridDy;

      if (gridScanX == 0) dx = -dx;
      if (gridScanY == 0) dy = -dy;

      float h = 1.0f;
      if (gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float de = (1.0f + sin_ang(abs(LatD))) * FLOAT_r_Earth_km;
      float dr = de * cos_ang(Lat1) / (1 + h * sin_ang(Lat1));

      float xp = -h * (sin_ang(Lon1 - LonV)) * dr / dx;
      float yp = (cos_ang(Lon1 - LonV)) * dr / dy;

      float de2 = de * de;

      float di = (ix - xp) * dx;
      float dj = (-iy - yp) * dy;
      float dr2 = di * di + dj * dj;

      lat = h * asin_ang((de2 - dr2) / (de2 + dr2));
      lon = LonV + h * atan2_ang(di, -dj);

      lon = (lon + 360) % 360;
      if (lon > 180) lon -= 360;
    }

    if (gridTypeOfProjection == 30) { // Lambert Conformal Projection

      float Lat1 = gridLa1;
      float Lon1 = gridLo1;

      float LatD = gridLaD;
      float LonV = gridLoV;

      float dx = gridDx;
      float dy = gridDy;

      if (gridScanX == 0) dx = -dx;
      if (gridScanY == 0) dy = -dy;

      float h = 1.0f;
      if (gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float latin1r = gridFirstLatIn;
      float latin2r = gridSecondLatIn;

      float n = 0;
      if (abs(latin1r - latin2r) < 0.000000001f) {
        n = sin_ang(latin1r);
      }
      else {
        n = log(cos_ang(latin1r) / cos_ang(latin2r)) / log(tan_ang(45 + 0.5f * latin2r) / tan_ang(45 + 0.5f * latin1r));
      }

      float f = (cos_ang(latin1r) * pow(tan_ang(45 + 0.5f * latin1r), n)) / n;

      float rho_ooo = FLOAT_r_Earth_km * f * pow(tan_ang(45 + 0.5f * Lat1), -n);
      float rho_ref = FLOAT_r_Earth_km * f * pow(tan_ang(45 + 0.5f * LatD), -n);

      float d_lon = Lon1 - LonV;

      float theta_ooo = n * d_lon;

      float startx = rho_ooo * sin_ang(theta_ooo);
      float starty = rho_ref - rho_ooo * cos_ang(theta_ooo);

      float y = starty - iy * dy;
      float tmp = rho_ref - y;

      float x = startx + ix * dx;
      float theta_new = atan2_ang(x, tmp);
      float rho_new = sqrt(x * x + tmp * tmp);
      if (n < 0) rho_new *= -1;

      lat = 2.0f * atan_ang(pow(FLOAT_r_Earth_km * f / rho_new, 1.0f / n)) - 90;
      lon = LonV + theta_new / n;

      lon = (lon + 360) % 360;
      if (lon > 180) lon -= 360;
    }

    float[] P = {lon, lat};

    return P;
  }

  // true when Section 3's "Resolution and component flags" byte for the
  // most recently decoded message says u/v wind components are resolved
  // relative to the grid's own x/y axes rather than already relative to
  // true east/north. Read per message (gridResolutionAndComponentFlags),
  // never assumed from the domain name - empirical checks against SpotWX
  // and NAEFS showed the domain name is not a reliable predictor of this.
  boolean windVectorsAreGridRelative () {
    String flagBits = binary(gridResolutionAndComponentFlags, 8);
    return flagBits.substring(4, 5).equals("1");
  }

  // Rotates a wind vector from grid-relative (u along the grid's local
  // "increasing x" axis, v along its local "increasing y" axis) to
  // earth-relative (u along true east, v along true north), at grid
  // point (ix, iy). Only meaningful - and only ever called - when
  // windVectorsAreGridRelative() is true for the message these came from.
  //
  // Rather than deriving a separate analytic rotation-angle formula per
  // projection (rotated lat-lon, polar stereographic and Lambert
  // conformal each have their own), this reuses the grid's own
  // already-implemented, already-validated getLonLat(ix,iy) coordinate
  // transform: it takes one small step in the +iy direction and measures
  // the true compass bearing of that step with bearingBetween (the same
  // helper already validated against destinationPoint for the ring1/
  // ring2 dist_angle feature). That bearing is exactly the angle between
  // the grid's local north (+y) axis and true north at this point, for
  // any of the conformal projections this decoder supports - so one
  // generic formula covers all of them, and naturally comes out at ~0 on
  // a plain (unrotated) lat-lon grid, where no correction is needed.
  float[] gridRelativeToEarthRelativeWind (float ix, float iy, float u_grid, float v_grid) {
    float step = 0.01f;
    float[] P0 = getLonLat(ix, iy);
    float[] P1 = getLonLat(ix, iy + step);

    float theta = bearingBetween(P0[0], P0[1], P1[0], P1[1]);

    float u_earth =  u_grid * cos_ang(theta) + v_grid * sin_ang(theta);
    float v_earth = -u_grid * sin_ang(theta) + v_grid * cos_ang(theta);

    float[] result = {u_earth, v_earth};
    return result;
  }

  float[] getIxIy (float lon, float lat) {
    float ix = 0;
    float iy = 0;

    if (gridTypeOfProjection == 0) { // Latitude/longitude

      float lat1 = gridLa1;
      float lon1 = gridLo1;

      float lat2 = gridLa2;
      float lon2 = gridLo2;

      // to work with something like GEPS
      if (lon2 > 180) {
        if (lon < 0) lon += 360;
      }

      ix = (lon - lon1) * gridNx / (lon2 - lon1);
      iy = (lat - lat1) * gridNy / (lat2 - lat1);
    }

    if (gridTypeOfProjection == 1) { // Rotated latitude/longitude

      float lat1 = gridLa1;
      float lon1 = gridLo1;

      float lat2 = gridLa2;
      float lon2 = gridLo2;

      float t1 = 90 - gridSouthLon;
      float t2 = -gridSouthLat - 90;
      float t3 = gridRotation - 90;

      float x = cos_ang(lat) * cos_ang(lon);
      float y = cos_ang(lat) * sin_ang(lon);
      float z = sin_ang(lat);

      float t;

      t = t1;
      {
        float tmp_x = x * cos_ang(t) - y * sin_ang(t);
        float tmp_y = y * cos_ang(t) + x * sin_ang(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = t2;
      {
        float tmp_y = y * cos_ang(t) - z * sin_ang(t);
        float tmp_z = z * cos_ang(t) + y * sin_ang(t);
        float tmp_x = x;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      t = t3;
      {
        float tmp_x = x * cos_ang(t) - y * sin_ang(t);
        float tmp_y = y * cos_ang(t) + x * sin_ang(t);
        float tmp_z = z;
        x = tmp_x;
        y = tmp_y;
        z = tmp_z;
      }

      lat = asin_ang(z);
      lon = atan2_ang(y, x);

      if (lon < lon1) lon += 360;
      else if (lon > lon2) lon -= 360;

      ix = (lon - lon1) * gridNx / (lon2 - lon1);
      iy = (lat - lat1) * gridNy / (lat2 - lat1);
    }

    if (gridTypeOfProjection == 20) { // Polar Stereographic Projection

      float Lat1 = gridLa1;
      float Lon1 = gridLo1;

      float LatD = gridLaD;
      float LonV = gridLoV;

      float h = 1.0f;
      if (gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float dx = gridDx;
      float dy = gridDy;

      if (gridScanX == 0) dx = -dx;
      if (gridScanY == 0) dy = -dy;

      float de = (1.0f + sin_ang(abs(LatD))) * FLOAT_r_Earth_km;
      float dr = de * cos_ang(Lat1) / (1 + h * sin_ang(Lat1));

      float xp = -h * (sin_ang(Lon1 - LonV)) * dr / dx;
      float yp = (cos_ang(Lon1 - LonV)) * dr / dy;

      float de2 = de * de;

      float M = sin_ang(lat / h);
      float dr2 = de2 * (1 - M) / (1 + M);

      float N = tan_ang((lon - LonV) / h);
      float dj = -pow(dr2 / (N * N + 1), 0.5f);

      float LonQ = (lon + 180) % 360;

      if ((LonQ - LonV > -90) && (LonQ - LonV < 90)) dj *= -1;

      float di = N * (-dj);

      ix = (di / dx) + xp;
      iy = -((dj / dy) + yp);
    }

    if (gridTypeOfProjection == 30) { // Lambert Conformal Projection

      float Lat1 = gridLa1;
      float Lon1 = gridLo1;

      float LatD = gridLaD;
      float LonV = gridLoV;

      float dx = gridDx;
      float dy = gridDy;

      if (gridScanX == 0) dx = -dx;
      if (gridScanY == 0) dy = -dy;

      float h = 1.0f;
      if (gridPCF != 0) {
        h = -1.0f;
        LonV -= 180;
      }

      float latin1r = gridFirstLatIn;
      float latin2r = gridSecondLatIn;

      float n = 0;
      if (abs(latin1r - latin2r) < 0.000000001f) {
        n = sin_ang(latin1r);
      }
      else {
        n = log(cos_ang(latin1r) / cos_ang(latin2r)) / log(tan_ang(45 + 0.5f * latin2r) / tan_ang(45 + 0.5f * latin1r));
      }

      float f = (cos_ang(latin1r) * pow(tan_ang(45 + 0.5f * latin1r), n)) / n;

      float rho_ooo = FLOAT_r_Earth_km * f * pow(tan_ang(45 + 0.5f * Lat1), -n);
      float rho_ref = FLOAT_r_Earth_km * f * pow(tan_ang(45 + 0.5f * LatD), -n);

      float d_lon = Lon1 - LonV;

      float theta_ooo = n * d_lon;

      float startx = rho_ooo * sin_ang(theta_ooo);
      float starty = rho_ref - rho_ooo * cos_ang(theta_ooo);

      lon = (lon + 180) % 360 + 180; // <<<<<<<<<<

      float theta_new = n * (lon - LonV);

      float rho_new = FLOAT_r_Earth_km * f / pow(tan_ang(0.5f * (lat + 90)), n);

      if (n < 0) rho_new *= -1;

      float tmp = rho_new * cos_ang(theta_new);

      float x = tmp * tan_ang(theta_new);

      ix = (x - startx) / dx;

      float y = rho_ref - tmp;

      iy = -(y - starty) / dy;
    }

    float[] P = {ix, iy};

    return P;

  }

  // Debug-viewport-only screen<->grid-row helpers (used only by the local
  // interactive GUI/visualizer, never by the XML point-sample export path,
  // which samples via getIxIy(lon, lat) directly). Screen y runs
  // top-to-bottom; geographic latitude must run north-to-south as y
  // increases, regardless of which grid happens to be loaded in the
  // viewer. getLonLat computes lat = iy*(gridLa2-gridLa1)/gridNy + gridLa1,
  // so lat increases with iy when gridLa2 > gridLa1 (south-first grids,
  // e.g. GDPS/GEPS/RDPS/HRDPS/REPS: La1 is the south pole) and decreases
  // with iy when gridLa2 < gridLa1 (north-first grids, e.g. GFS/GEFS: La1
  // is the north pole). The screen<->iy flip direction must match that
  // sign or a north-first grid renders upside down while a south-first one
  // happens to look correct - confirmed via a GEFS debug run (La1=90,
  // La2=-90) rendering with Antarctica at the top of the map. Never assume
  // either direction from the domain name; always read gridLa1/gridLa2 of
  // whichever grid is actually loaded.
  float screenYToGridIy (float y) {
    if (gridLa2 >= gridLa1) {
      return (gridNy - 1) - gridNy * y / (float) DATA_Viewport_Height;
    } else {
      return gridNy * y / (float) DATA_Viewport_Height;
    }
  }

  float gridIyToScreenY (float iy) {
    if (gridLa2 >= gridLa1) {
      return (gridNy - 1 - iy) * DATA_Viewport_Height / (float) gridNy;
    } else {
      return iy * DATA_Viewport_Height / (float) gridNy;
    }
  }

  float asin_ang (float a) {
    return ((asin(a)) * 180/PI);
  }

  float acos_ang (float a) {
    return ((acos(a)) * 180/PI);
  }

  float atan_ang (float a) {
    return ((atan(a)) * 180/PI);
  }

  float atan2_ang (float a, float b) {
    return ((atan2(a, b)) * 180/PI);
  }

  float sin_ang (float a) {
    return sin(a * PI / 180);
  }

  float cos_ang (float a) {
    return cos(a * PI / 180);
  }

  float tan_ang (float a) {
    return tan(a * PI / 180);
  }

  float roundTo (float a, float b) {
    float a_floor = (floor (a / (1.0f * b))) * b;
    float a_ceil =  (ceil (a / (1.0f * b))) * b;
    float c;
    if ((a - a_floor) > (a_ceil - a)) {
      c = a_ceil;
    } else {
      c = a_floor;
    }
    return c;
  }

  String STRING_undefined = "N/A";
  float FLOAT_undefined = 2000000000; // it must be a positive big number that is not included in any data
  float FLOAT_max_defined = 0.95f * FLOAT_undefined;

  boolean is_undefined_FLOAT (float a) {
    boolean b = false;
    if (a > FLOAT_max_defined) {
      b = true;
    }
    return b;
  }

  // Central console logging - same ANSI constants and printError()
  // styling as solarchvision_bim's own uiConsoleBar.pde (the sibling
  // repo this is vendored into), kept to just the subset this tool
  // actually needs (no logLevel/GUI gating here, since this is a
  // plain command-line fetch tool, not the BIM app's windowed UI).
  // Added 2026-12-06 for the optional-layer retry/giveup messages
  // below (search printSkipped/printGiveup/printError in
  // DOWNLOAD_DATA_GRID). Always emits the ANSI codes, same as
  // solarchvision_bim's own printError()/printFeedback() do (they
  // gate on logLevel/GUI mode, not on terminal type) - deliberately
  // not gated on System.console() here either, since that returns
  // null under "./gradlew run" even in a normal interactive
  // terminal, which would have silently disabled color in the most
  // common way this tool gets invoked. If output is ever piped to a
  // log file, the raw escape codes will show up as literal text
  // there - same trade-off the sibling app already accepts.
  final String ANSI_RESET    = "\u001B[0m";
  final String ANSI_RED      = "\u001B[31m";
  final String ANSI_YELLOW   = "\u001B[33m";
  final String ANSI_RED_BG   = "\u001B[41m";

  final String ERROR_HEAD = "<Error>: ";
  final String SKIP_HEAD  = "Skipped: ";
  final String GIVEUP_HEAD = "Giveup: ";

  // Fatal/required-layer failures - red text on a red background,
  // same combination solarchvision_bim's own printError() uses, so a
  // crash reads the same way in either app's console output.
  void printError (String txt) {
    println("\n" + ERROR_HEAD + ANSI_YELLOW + ANSI_RED_BG + txt + ANSI_RESET);
  }

  // A single optional-layer forecast hour miss, or a quiet
  // already-given-up skip - plain yellow, nothing alarming.
  void printSkipped (String txt) {
    println(ANSI_YELLOW + SKIP_HEAD + txt + ANSI_RESET);
  }

  // The one-time event of a (layer, level) crossing the giveup
  // threshold - same yellow family as printSkipped but on a red
  // background, to stand out from the routine single-hour misses
  // around it without being as alarming as a full printError().
  void printGiveup (String txt) {
    println(ANSI_YELLOW + ANSI_RED_BG + GIVEUP_HEAD + txt + ANSI_RESET);
  }

  float FLOAT_r_Earth_km = 6367.470f;

  int STUDY_O_scale = 127;

  float[] SOLARCHVISION_WBGRW (float _variable) {
    _variable *= 600.0f;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };

    if (_variable < 0) {
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255;
    } else if (_variable < 100) {
      v = ((_variable) * 2.55f);
      COL[1] = (255 - v);
      COL[2] = (255 - v);
      COL[3] = 255;
    } else if (_variable < 200) {
      v = ((_variable - 100) * 2.55f);
      COL[1] = 0;
      COL[2] = v;
      COL[3] = 255;
    } else if (_variable < 300) {
      v = ((_variable - 200) * 2.55f);
      COL[1] = 0;
      COL[2] = 255;
      COL[3] = (255 - v);
    } else if (_variable < 400) {
      v = ((_variable - 300) * 2.55f);
      COL[1] = v;
      COL[2] = 255;
      COL[3] = 0;
    } else if (_variable < 500) {
      v = ((_variable - 400) * 2.55f);
      COL[1] = 255;
      COL[2] = (255 - v);
      COL[3] = 0;
    } else if (_variable < 600) {
      v = ((_variable - 500) * 2.55f);
      COL[1] = 255;
      COL[2] = v;
      COL[3] = v;
    } else {
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255;
    }

    return COL;
  }

  float[] SOLARCHVISION_BGR (float _variable) {
    _variable *= 400.0f;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };

    if (_variable < 0) {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 255;
    } else if (_variable < 100) {
      v = ((_variable) * 2.55f);
      COL[1] = 0;
      COL[2] = v;
      COL[3] = 255;
    } else if (_variable < 200) {
      v = ((_variable - 100) * 2.55f);
      COL[1] = 0;
      COL[2] = 255;
      COL[3] = (255 - v);
    } else if (_variable < 300) {
      v = ((_variable - 200) * 2.55f);
      COL[1] = v;
      COL[2] = 255;
      COL[3] = 0;
    } else if (_variable < 400) {
      v = ((_variable - 300) * 2.55f);
      COL[1] = 255;
      COL[2] = (255 - v);
      COL[3] = 0;
    } else {
      COL[1] = 255;
      COL[2] = 0;
      COL[3] = 0;
    }

    return COL;
  }

  float[] SOLARCHVISION_DBGR (float _variable) {
    _variable *= 500.0f;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable < 0) {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < 100) {
      v = ((_variable) * 2.55f);
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = v;
    } else if (_variable < 200) {
      v = ((_variable - 100) * 2.55f);
      COL[1] = 0;
      COL[2] = v;
      COL[3] = 255;
    } else if (_variable < 300) {
      v = ((_variable - 200) * 2.55f);
      COL[1] = 0;
      COL[2] = 255;
      COL[3] = (255 - v);
    } else if (_variable < 400) {
      v = ((_variable - 300) * 2.55f);
      COL[1] = v;
      COL[2] = 255;
      COL[3] = 0;
    } else if (_variable < 500) {
      v = ((_variable - 400) * 2.55f);
      COL[1] = 255;
      COL[2] = (255 - v);
      COL[3] = 0;
    } else {
      COL[1] = 255;
      COL[2] = 0;
      COL[3] = 0;
    }

    return COL;
  }

  float[] SOLARCHVISION_DWBGR (float _variable) {
    _variable *= 600.0f;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable < 0) {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < 100) {
      v = ((_variable) * 2.55f);
      COL[1] = v;
      COL[2] = v;
      COL[3] = v;
    } else if (_variable < 200) {
      v = ((_variable - 100) * 2.55f);
      COL[1] = (255 - v);
      COL[2] = (255 - v);
      COL[3] = 255;
    } else if (_variable < 300) {
      v = ((_variable - 200) * 2.55f);
      COL[1] = 0;
      COL[2] = v;
      COL[3] = 255;
    } else if (_variable < 400) {
      v = ((_variable - 300) * 2.55f);
      COL[1] = 0;
      COL[2] = 255;
      COL[3] = (255 - v);
    } else if (_variable < 500) {
      v = ((_variable - 400) * 2.55f);
      COL[1] = v;
      COL[2] = 255;
      COL[3] = 0;
    } else if (_variable < 600) {
      v = ((_variable - 500) * 2.55f);
      COL[1] = 255;
      COL[2] = (255 - v);
      COL[3] = 0;
    } else {
      COL[1] = 255;
      COL[2] = 0;
      COL[3] = 0;
    }

    return COL;
  }

  float[] SOLARCHVISION_DWYR (float _variable) {
    _variable *= 400.0f;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable < 0) {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < 100) {
      v = ((_variable) * 2.55f);
      COL[1] = v;
      COL[2] = v;
      COL[3] = v;
    } else if (_variable < 200) {
      v = ((_variable - 100) * 2.55f);
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = (255 - v);
    } else if (_variable < 300) {
      v = ((_variable - 200) * 2.55f);
      COL[1] = 255;
      COL[2] = (255 - v);
      COL[3] = 0;
    } else if (_variable < 400) {
      v = ((_variable - 300) * 2.55f);
      COL[1] = 255 - 0.5f * v;
      COL[2] = 0;
      COL[3] = 0;
    } else {
      COL[1] = 127;
      COL[2] = 0;
      COL[3] = 0;
    }

    return COL;
  }

  float[] SOLARCHVISION_VDWBGR (float _variable) {
    _variable *= 700.0f;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable < 0) {
      COL[1] = 255;
      COL[2] = 0;
      COL[3] = 255;
    } else if (_variable < 100) {
      v = ((_variable - 0) * 2.55f);
      COL[1] = (255 - v);
      COL[2] = 0;
      COL[3] = (255 - v);
    } else if (_variable < 200) {
      v = ((_variable - 100) * 2.55f);
      COL[1] = v;
      COL[2] = v;
      COL[3] = v;
    } else if (_variable < 300) {
      v = ((_variable - 200) * 2.55f);
      COL[1] = (255 - v);
      COL[2] = (255 - v);
      COL[3] = 255;
    } else if (_variable < 400) {
      v = ((_variable - 300) * 2.55f);
      COL[1] = 0;
      COL[2] = v;
      COL[3] = 255;
    } else if (_variable < 500) {
      v = ((_variable - 400) * 2.55f);
      COL[1] = 0;
      COL[2] = 255;
      COL[3] = (255 - v);
    } else if (_variable < 600) {
      v = ((_variable - 500) * 2.55f);
      COL[1] = v;
      COL[2] = 255;
      COL[3] = 0;
    } else if (_variable < 700) {
      v = ((_variable - 600) * 2.55f);
      COL[1] = 255;
      COL[2] = (255 - v);
      COL[3] = 0;
    } else {
      COL[1] = 255;
      COL[2] = 0;
      COL[3] = 0;
    }

    return COL;
  }

  float[] SOLARCHVISION_DRYWCBD (float _variable) {
    _variable *= 1.5f;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable <= -2.75f) {
      COL[1] = 63;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -2) {
      v = (-(_variable + 2) * 255);
      COL[1] = 255 - v;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -1) {
      v = (-(_variable + 1) * 255);
      COL[1] = 255;
      COL[2] = 255 - v;
      COL[3] = 0;
    } else if (_variable < 0) {
      v = (-_variable * 255);
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255 - v;
    } else if (_variable < 1) {
      v = (_variable * 255);
      COL[1] = 255 - v;
      COL[2] = 255;
      COL[3] = 255;
    } else if (_variable < 2) {
      v = ((_variable - 1) * 255);
      COL[1] = 0;
      COL[2] = 255 - v;
      COL[3] = 255;
    } else if (_variable < 2.75f) {
      v = ((_variable - 2) * 255);
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 255 - v;
    } else {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 63;
    }

    return COL;
  }

  float[] SOLARCHVISION_DBCW (float _variable) {
    _variable = 1 - _variable;
    _variable *= -3;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable < -3) {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -2) {
      v = (-(_variable + 2) * 255);
      COL[1] = 255 - v;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -1) {
      v = (-(_variable + 1) * 255);
      COL[1] = 255;
      COL[2] = 255 - v;
      COL[3] = 0;
    } else if (_variable < 0) {
      v = (-_variable * 255);
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255 - v;
    } else {
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255;
    }

    float r, g, b;
    r = COL[3];
    g = COL[2];
    b = COL[1];
    COL[1] = r;
    COL[2] = g;
    COL[3] = b;

    return COL;
  }

  float[] SOLARCHVISION_GET_COLOR_STYLE (int COLOR_STYLE_Active, float j) {
    float[] c = {
      255, 0, 0, 0
    };

    if (COLOR_STYLE_Active == 0) {
      c[0] = 255;
      c[1] = 0;
      c[2] = 0;
      c[3] = 0;
    } else if (COLOR_STYLE_Active == 19) {
      float[] COL = SOLARCHVISION_DWYR(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 18) {
      float[] COL = SOLARCHVISION_DRYWCBD(2.0f * (j - 0.5f));
      c[0] = 255;
      c[1] = COL[3];
      c[2] = COL[2];
      c[3] = COL[1];
    } else if (COLOR_STYLE_Active == 17) {
      float[] COL = SOLARCHVISION_DRYWCBD(2.0f * (j - 0.5f));
      c[0] = 255;
      c[1] = 255 - COL[3];
      c[2] = 255 - COL[2];
      c[3] = 255 - COL[1];
    } else if (COLOR_STYLE_Active == 16) {
      float[] COL = SOLARCHVISION_DBCW(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 15) {
      float[] COL = SOLARCHVISION_DRYW(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 14) {
      float[] COL = SOLARCHVISION_DBGR(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 13) {
      float[] COL = SOLARCHVISION_DWBGR(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 12) {
      float[] COL = SOLARCHVISION_BGR(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 11) {
      float[] COL = SOLARCHVISION_BGR(j);
      c[0] = 127;
      c[1] = 255 - 0.5f * COL[1];
      c[2] = 255 - 0.5f * COL[2];
      c[3] = 255 - 0.5f * COL[3];
    } else if (COLOR_STYLE_Active == 10) {
      float[] COL = SOLARCHVISION_BGR(j);
      c[0] = 255;
      c[1] = 255 - COL[1];
      c[2] = 255 - COL[2];
      c[3] = 255 - COL[3];
    } else if (COLOR_STYLE_Active == 9) {
      float[] COL = SOLARCHVISION_WBGRW(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 8) {
      float[] COL = SOLARCHVISION_BGR(j);
      c[0] = 255;
      c[1] = 255 - COL[1];
      c[2] = 255 - COL[2];
      c[3] = 255 - COL[3];
    } else if (COLOR_STYLE_Active == 7) {
      float[] COL = SOLARCHVISION_WBGRW(j);
      c[0] = 255;
      c[1] = 255 - COL[1];
      c[2] = 255 - COL[2];
      c[3] = 255 - COL[3];
    } else if (COLOR_STYLE_Active == 6) {
      float[] COL = SOLARCHVISION_BGR(j);
      c[0] = 255;
      c[1] = COL[3];
      c[2] = COL[2];
      c[3] = COL[1];
    } else if (COLOR_STYLE_Active == 4) {
      float[] COL = SOLARCHVISION_VDWBGR(j);
      c[0] = STUDY_O_scale;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 3) {
      float[] COL = SOLARCHVISION_VDWBGR(j);
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 2) {
      float[] COL = SOLARCHVISION_DRYWCBD(2.0f * (j - 0.5f));
      c[0] = STUDY_O_scale;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 1) {
      float[] COL = SOLARCHVISION_DRYWCBD(2.0f * (j - 0.5f));
      c[0] = 255;
      c[1] = COL[1];
      c[2] = COL[2];
      c[3] = COL[3];
    } else if (COLOR_STYLE_Active == 5) {
      c[0] = 255;
      c[1] = 0;
      c[2] = 0;
      c[3] = 0;
    } else if (COLOR_STYLE_Active == -1) {
      float[] COL = SOLARCHVISION_DRYWCBD(2.0f * (j - 0.5f));
      c[0] = 255;
      c[1] = 255 - COL[3];
      c[2] = 255 - COL[2];
      c[3] = 255 - COL[1];
    }

    return c;
  }

  float[] SOLARCHVISION_DRYW (float _variable) {
    _variable = 1 - _variable;
    _variable *= -3;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable < -3) {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -2) {
      v = (-(_variable + 2) * 255);
      COL[1] = 255 - v;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -1) {
      v = (-(_variable + 1) * 255);
      COL[1] = 255;
      COL[2] = 255 - v;
      COL[3] = 0;
    } else if (_variable < 0) {
      v = (-_variable * 255);
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255 - v;
    } else {
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255;
    }

    return COL;
  }

  float[] SOLARCHVISION_WYRD (float _variable) {
    _variable *= -3;

    float v;
    float[] COL = {
      255, 0, 0, 0
    };
    if (_variable < -3) {
      COL[1] = 0;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -2) {
      v = (-(_variable + 2) * 255);
      COL[1] = 255 - v;
      COL[2] = 0;
      COL[3] = 0;
    } else if (_variable < -1) {
      v = (-(_variable + 1) * 255);
      COL[1] = 255;
      COL[2] = 255 - v;
      COL[3] = 0;
    } else if (_variable < 0) {
      v = (-_variable * 255);
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255 - v;
    } else {
      COL[1] = 255;
      COL[2] = 255;
      COL[3] = 255;
    }

    return COL;
  }

  float EquationOfTime (float DateAngle) {
    float b = DateAngle;

    return 0.01f  * (9.87f * sin_ang(2 * b) - 7.53f * cos_ang(b) - 1.5f * sin_ang(b));
  }

  float FLOAT_e = 2.7182818284f;

  float[] SOLARCHVISION_SunPositionRadiation (float DateAngle, float HourAngleOrigin, float LocationLatitude, float SurfacePressure, float CloudCover) {
  // note the input variables are differnet from the other tools!

    float HourAngle = HourAngleOrigin + EquationOfTime(DateAngle);

    float Declination = 23.45f * sin_ang(DateAngle - 180.0f);

    float a = sin_ang(Declination);
    float b = cos_ang(Declination) * -cos_ang(15.0f * HourAngleOrigin);
    float c = cos_ang(Declination) *  sin_ang(15.0f * HourAngleOrigin);

    float x = c;
    float y = -(a * cos_ang(LocationLatitude) + b * sin_ang(LocationLatitude));
    float z = -a * sin_ang(LocationLatitude) + b * cos_ang(LocationLatitude);

    float Io = 1367.0f; // W/m²
    Io = Io * (1.0f - (0.0334f * sin_ang(DateAngle)));

    float ALT_ = (asin_ang(z)) * PI / 180;
    float ALT_true = ALT_ + 0.061359f * (0.1594f + 1.1230f * ALT_ + 0.065656f * ALT_ * ALT_) / (1 + 28.9344f * ALT_ + 277.3971f * ALT_ * ALT_);

    //////////////////////////////////////////////
    float LocationElevation = 0; //<<<<<<<<<<<<<<<<<<<<<< should compute elevation from pressure!
    //////////////////////////////////////////////

    float PPo = pow(FLOAT_e, (-LocationElevation / 8435.2f));

    float Bb = ((sin_ang (ALT_true * 180 / PI)) + (0.50572f * pow((57.29578f * ALT_true + 6.07995f), -1.6364f)));
    float m = PPo / Bb;

    float StationTurbidity;

    //StationTurbidity = (2.0 - 0.2) * (0.01 * CloudCover) + 0.2;
    //StationTurbidity = (1.0 - 0.2) * (0.01 * CloudCover) + 0.2;
    //StationTurbidity = (2.0 - 0.4) * (0.01 * CloudCover) + 0.4;
    StationTurbidity = (2.0f - 0.3f) * (0.01f * CloudCover) + 0.3f;

    float AtmosphereRatio;
    if (z < 0.01f) AtmosphereRatio = 0.0f;
    else AtmosphereRatio = pow(FLOAT_e, (-m * StationTurbidity));

    float Idirect = Io * AtmosphereRatio; // Optical air mass: global Meteorological Database for Engineers, Planners and Education; Version 5.00 - Edition 2003

    float Idiffuse;
    if (z < 0.01f) Idiffuse = 0.0f;
    //else Idiffuse = ((0.5 + 0.5 * (0.01 * CloudCover)) * z * (Io - Idirect)) / (1.0 - 1.4 * z * log(Idirect / Io));
    else Idiffuse = (0.5f * z * (Io - Idirect)) / (1.0f - 1.4f * z * log(Idirect / Io));

    float[] return_array = {
      0, x, y, z, Idirect, Idiffuse
    };
    return return_array;
  }

  float SolarAtSurface (float SunR1, float SunR2, float SunR3, float SunR4, float SunR5, float Alpha, float Beta, float THE_ALBEDO) {
    float return_value = 0;

    float[] VECT = {0, 0, 0};

    if (abs(Alpha) > 89.99f) {
      VECT[0] = 0;
      VECT[1] = 0;
      VECT[2] = 1;
    } else if (Alpha < -89.99f) {
      VECT[0] = 0;
      VECT[1] = 0;
      VECT[2] = -1;
    } else {
      VECT[0] = sin_ang(Beta);
      VECT[1] = -cos_ang(Beta);
      VECT[2] = tan_ang(Alpha);
    }

    VECT = fn_normalize(VECT);

    float[] SunV = {SunR1, SunR2, SunR3};

    float SunMask = fn_dot(fn_normalize(SunV), fn_normalize(VECT));
    if (SunMask <= 0) SunMask = 0; // removes backing faces

    float SkyMask = (0.5f * (1.0f + (Alpha / 90.0f)));

    return_value = (SunR4 * SunMask) + (SunR5 * SkyMask);

    float[] REF_SunV = {SunR1, SunR2, -SunR3};

    float REF_SunMask = fn_dot(fn_normalize(REF_SunV), fn_normalize(VECT));
    if (REF_SunMask <= 0) REF_SunMask = 0; // removes backing faces

    float REF_SkyMask = 1 - (0.5f * (1.0f + (Alpha / 90.0f)));

    return_value += THE_ALBEDO * ((SunR4 * REF_SunMask) + (SunR5 * REF_SkyMask));

    return (return_value);
  }

  float[] fn_normalize (float[] a) {
    float[] b = a;
    float d = 0;
    for (int i = 0; i < a.length; i++) {
      d += pow(a[i], 2);
    }
    d = pow(d, 0.5f);

    for (int i = 0; i < a.length; i++) {
      if (d != 0) b[i] = a[i]/d;
      else {
        b[i] = 0;
        //b[1] = 1; // << to have a normal vector.
      }
    }
    return b;
  }

  float fn_dot (float[] a, float b[]) {
    float d = 0;
    for (int i = 0; i < min (a.length, b.length); i++) {
      d += a[i] * b[i];
    }
    return d;
  }

  int isInside (float x, float y, float x1, float y1, float x2, float y2) {
    if ((x1 < x) && (x < x2) && (y1 < y) && (y < y2)) return 1;
    else return 0;
  }

  float dist_lon_lat (double lon1, double lat1, double lon2, double lat2) {
    float dLon = (float) (lon2 - lon1);
    float dLat = (float) (lat2 - lat1);

    float a = sin_ang(dLon / 2.0f);
    float b = sin_ang(dLat / 2.0f) * sin_ang(dLat / 2.0f) + cos_ang((float) lat1) * cos_ang((float) lat2) * a * a;
    float d = 2 * atan2(sqrt(b), sqrt(1 - b)) * FLOAT_r_Earth_km;

    return(d);
  }

  int LOCATIONS_NUMBER = 0;

  String[][] LOCATIONS_INFO;

  void LOAD_LOCATIONS () {
    int n_Locations = 0;

    String[] FileALL = loadStrings(CITIES_Coordinates);

    String lineSTR;
    String[] input;

    int pre_LOCATIONS_NUMBER = LOCATIONS_NUMBER;
    LOCATIONS_NUMBER += FileALL.length - 1; // to skip the first description line

    LOCATIONS_INFO = new String[LOCATIONS_NUMBER][8];

    for (int f = pre_LOCATIONS_NUMBER; f < LOCATIONS_NUMBER; f += 1) {
      lineSTR = FileALL[f + 1 - pre_LOCATIONS_NUMBER]; // to skip the first description line

      String[] parts = split(lineSTR, '\t');

      if (23 < parts.length) {
        LOCATIONS_INFO[n_Locations][0] = parts[8];
        LOCATIONS_INFO[n_Locations][1] = parts[18];
        LOCATIONS_INFO[n_Locations][2] = parts[15]; //14, 15, 19
        LOCATIONS_INFO[n_Locations][3] = parts[21].replace(",", ".");
        LOCATIONS_INFO[n_Locations][4] = parts[22].replace(",", ".");
        LOCATIONS_INFO[n_Locations][5] = parts[0]; // ScaleRank

        n_Locations += 1;

      }
    }

    LOCATIONS_NUMBER = n_Locations;

  }

  float SHOP_min_lon = 360;
  float SHOP_min_lat = 90;
  float SHOP_max_lon = -360;
  float SHOP_max_lat = -90;

  float SHOP_num_points = 0;

  void LOAD_SHOP_POSITIONS () {
    String[] fileStrings = loadStrings(SHOP_Coordinates); // loading the data as String array

    gridPositions = new float[fileStrings.length][2];

    int n = 0;

    for (int i = 0; i < fileStrings.length; i++) {
      String[] parts = split(fileStrings[i], ',');

      float lon = PApplet.parseFloat(parts[2]);
      float lat = PApplet.parseFloat(parts[1]);

      gridPositions[n][0] = lon;
      gridPositions[n][1] = lat;

      n += 1;

      if (SHOP_min_lon > lon) SHOP_min_lon = lon;
      if (SHOP_max_lon < lon) SHOP_max_lon = lon;
      if (SHOP_min_lat > lat) SHOP_min_lat = lat;
      if (SHOP_max_lat < lat) SHOP_max_lat = lat;
    }

    SHOP_num_points = n;

    allDataValues = new float[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers][n];

    allDataTitles = new String[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];

    allDataMembers = new int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];
    for (int[][][] t : allDataMembers) for (int[][] l : t) for (int[] v : l) java.util.Arrays.fill(v, -1);

    gridTypeOfProjection = 0; //Latitude/longitude

    gridLo1 = SHOP_min_lon;
    gridLo2 = SHOP_max_lon;

    gridLa1 = SHOP_min_lat;
    gridLa2 = SHOP_max_lat;

    gridNx = 4 * SOLARCHVISION_W_Pixel;
    gridNy = 4 * SOLARCHVISION_H_Pixel;

  }

  // Prints the collected "layers+=?name" skip messages (built up by
  // DOWNLOAD_DATA_GRID, search DATA_skippedOptionalLayers) as one
  // block once the whole download finishes, so a run with several
  // optional misses doesn't scatter them across thousands of
  // in-progress console lines. Added 2026-12-06.
  void printSkippedOptionalLayersSummary () {
    if (DATA_skippedOptionalLayers.length == 0) {
      return;
    }
    println("=============================================================");
    println(DATA_skippedOptionalLayers.length + " optional layer fetch(es) were skipped during this run:");
    for (int i = 0; i < DATA_skippedOptionalLayers.length; i++) {
      // printSkipped() already prefixes its own SKIP_HEAD marker, so
      // each summary line reads the same as it did live, just grouped
      // together here instead of scattered through the console.
      printSkipped(DATA_skippedOptionalLayers[i]);
    }
    println("=============================================================");
  }

  String [] DOWNLOAD_DATA_GRID (int progressID) {
    String[] progressList = new String[0];

    int itemNumber = -1;

    // downloads required GRIB files and then load the values into memory.

    // Forward order (Begin -> End, oldest forecast hour first) -
    // changed from backward (End -> Begin) on 2026-12-06. Backward
    // order's original purpose was to fail fast on a required layer
    // if the model run was still mid-upload (the newest hour 404s
    // immediately instead of downloading everything first). But it
    // interacts badly with a changing publish cadence (e.g. 0.25deg
    // GFS: hourly to F120, 3-hourly to F240, 12-hourly to F384): an
    // optional layer's consecutive-failure giveup counter (see
    // DATA_consecutiveFailures/DATA_OptionalGiveup below) would hit
    // its threshold almost immediately in the sparse tail and
    // blacklist the layer before ever reaching the dense data close
    // to now. Forward order collects all the dense, valid data first
    // and only gives up once it reaches a genuinely sparse/missing
    // tail, so the giveup mechanism self-adapts to cadence changes
    // instead of being tripped by the coarsest part of the range.
    DATA_ModelTime = DATA_ModelBegin - DATA_ModelStep;

    for (int timeID = 0; timeID < DATA_numTimes; timeID += 1) {
      DATA_ModelTime += DATA_ModelStep;

      for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
        for (int layerID = 0; layerID < DATA_numLayers; layerID += 1) {
          if ((DATA_allLayers[layerID] > NumberOfRawDataLayers) ||
              (DATA_allLayers[layerID] == LAYER_windspd) ||
              (DATA_allLayers[layerID] == LAYER_winddir)) {
            // windspd/winddir are always derived from windU/windV in
            // post-processing now (see DERIVE_DATA_GRID's windVectorsAreGridRelative/
            // gridRelativeToEarthRelativeWind rotation + WindSpeed_layerID/
            // WindDir_layerID writes) - never fetched as their own GRIB2
            // message. They sit below NumberOfRawDataLayers (declared
            // alongside windU/windV) so without this explicit check the
            // loop would otherwise try a real network fetch for them,
            // which: (a) is redundant, since post-processing overwrites
            // whatever it got anyway, and (b) has no graceful fallback if
            // the fetch/decode fails (would propagate as an uncaught
            // exception - see getGrib2Filename/loadBytes/GRIB2CLASS below).

          }
          else {
            DATA_Filename = getGrib2Filename(DATA_ModelTime, DATA_allLayers[layerID], DATA_allLevels[levelID]);

            if (progressID == -1) {
              String[] newItem = {DATA_Filename};
              progressList = (String[]) concat(progressList, newItem);
            }
            else {
              itemNumber++;
              if (itemNumber == progressID) {
                if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("SHOP")) {
                  String[] fileStrings = loadStrings(getGrib2Link());
                  for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
                    for (int i = 0; i < fileStrings.length; i++) {
                      allDataValues[timeID][layerID][levelID][memberID][i] = PApplet.parseFloat(fileStrings[i]);
                    }

                    allDataTitles[timeID][layerID][levelID][memberID] = DATA_Filename;
                  }
                  println("SHOP model loaded");
                }
                else {
                  if ((DATA_ModelTime == 0) && (isAccumulativeLayer(layerID) == true)) {
                    for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
                      for (int q = 0; q < gridNx * gridNy; q++) {
                        allDataValues[timeID][layerID][levelID][memberID][q] = 0;
                      }
                      allDataTitles[timeID][layerID][levelID][memberID] = FileStamp(timeID, layerID, levelID, memberID); // <<<< should add title here!
                    }
                  }
                  else {
                    String grib2Link = getGrib2Link();

                    // If this (layer, level) is optional and already
                    // hit DATA_OptionalGiveup consecutive misses on
                    // an earlier forecast hour this run, don't even
                    // attempt the network call - go straight to the
                    // "skip" handling below. Required layers are
                    // never given up on (DATA_optionalLayers[layerID]
                    // guards this), so they always try. Added
                    // 2026-12-06.
                    boolean alreadyGivenUp = DATA_optionalLayers[layerID] &&
                      (DATA_consecutiveFailures[layerID][levelID] >= DATA_OptionalGiveup);

                    byte fileBytes[] = new byte[0];

                    // Retry a single forecast hour's fetch up to
                    // DATA_OptionalAttempt times before counting it as
                    // a real miss, to rule out a one-off network blip
                    // rather than a genuinely missing field - applies
                    // to every fetch, required or optional, since it's
                    // a pure robustness improvement either way. For
                    // ECMWF, only the final ranged HTTP GET is re-done
                    // on a retry (the index lookup above this block is
                    // already cached via prev_indexLink/prev_indexLines,
                    // and the param/level match it feeds from is cheap
                    // CPU work, not a network call). Added 2026-12-06.
                    for (int attemptNum = 1; attemptNum <= max(1, DATA_OptionalAttempt); attemptNum += 1) {
                      if (alreadyGivenUp) {
                        break;
                      }

                    if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("ECMWF")) {
                      String indexLink = grib2Link.replace(".grib2", ".index");

                      String[] indexLines = prev_indexLines;
                      if(!prev_indexLink.equals(indexLink)) {
                        prev_indexLink = indexLink;
                        println(indexLink);
                        indexLines = loadStrings(indexLink);
                        prev_indexLines = indexLines;
                      }

                      String jsonString = "[" + join(indexLines, ", ") + "]";

                      JSONArray jsonArray = parseJSONArray(jsonString);

                      long _offset = -1;
                      long _length = -1;

                      if (jsonArray == null) {
                        println("Error: Could not parse the JSON string:", jsonString);
                      } else {
                        for (int i = 0; i < jsonArray.size(); i++) {
                          JSONObject item = jsonArray.getJSONObject(i);

                          String param = item.getString("param");
                          String levtype = item.getString("levtype");

                          // "levelist" (a quoted string, e.g. "850",
                          // "2") only appears on pl/sol records -
                          // confirmed absent on sfc records like "2t"
                          // in the live index checked 2026-12-06.
                          String levelist = item.hasKey("levelist") ? item.getString("levelist") : "";

                          boolean foundParam = false;
                          boolean foundLevel = false;

                          // Soil layers don't have height/pressure
                          // variants in this app, so they always
                          // target the shallowest soil layer
                          // (levelist "1", ECMWF's 0-7cm layer,
                          // matching the "0 to ~10cm" convention used
                          // for soil on every other domain) regardless
                          // of which height bucket (DATA_allLevels[
                          // levelID]) is actually being requested.
                          if ((DATA_allLayers[layerID] == LAYER_soiltemperature) ||
                              (DATA_allLayers[layerID] == LAYER_soilmoisture)) {
                            if (levtype.equals("sol") && levelist.equals("1")) foundLevel = true;
                          }
                          else if (DATA_allLevels[levelID] == LEVEL_surface) {
                            if (levtype.equals("sfc")) foundLevel = true;
                          }
                          // IFS's pressure-level ("pl") fields, added
                          // 2026-12-06 - confirmed live against the
                          // real index for today's 00z run: 14 real
                          // levels exist (10/50/100/150/200/250/300/
                          // 400/500/600/700/850/925/1000 mb), not the
                          // literal numbers in these bucket names
                          // (there is no 650 or 450 mb level), so this
                          // mirrors the same 850/700/500/250 mb
                          // substitution already used for GFS/HRRR's
                          // own same-named buckets.
                          else if (DATA_allLevels[levelID] == LEVEL_ISBL_1000) {
                            if (levtype.equals("pl") && levelist.equals("1000")) foundLevel = true;
                          }
                          else if (DATA_allLevels[levelID] == LEVEL_ISBL_0850) {
                            if (levtype.equals("pl") && levelist.equals("850")) foundLevel = true;
                          }
                          else if (DATA_allLevels[levelID] == LEVEL_ISBL_0650) {
                            if (levtype.equals("pl") && levelist.equals("700")) foundLevel = true;
                          }
                          else if (DATA_allLevels[levelID] == LEVEL_ISBL_0450) {
                            if (levtype.equals("pl") && levelist.equals("500")) foundLevel = true;
                          }
                          else if (DATA_allLevels[levelID] == LEVEL_ISBL_0250) {
                            if (levtype.equals("pl") && levelist.equals("250")) foundLevel = true;
                          }
                          // LEVEL_40m/80m/120m have no real IFS
                          // equivalent (its only above-surface,
                          // below-pressure-level wind field is 100m,
                          // already a near-miss for all 3 buckets and
                          // not worth guessing which one it should
                          // stand in for) - left unmatched, same as
                          // every other field this sweep found
                          // genuinely absent elsewhere.

                          if ((DATA_allLayers[layerID] == LAYER_cloudcover) && (param.equals("tcc"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_precipitation) && (param.equals("tp"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_surfpressure) && (param.equals("sp"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_meanpressure) && (param.equals("msl"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_drybulb) && (param.equals("2t"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_dewpoint) && (param.equals("2d"))) foundParam = true;
                          // Was flagged 2026-12-06 as permanently dead
                          // (no "r" field existed at levtype "sfc" at
                          // all) - now reachable via the new pl levels
                          // added below, since "r" does exist there.
                          // Still comes back empty for a plain surface
                          // request, same as before.
                          if ((DATA_allLayers[layerID] == LAYER_relhum) && (param.equals("r"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_windU) && (param.equals("10u"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_windV) && (param.equals("10v"))) foundParam = true;
                          // Pressure-level fields, added 2026-12-06 -
                          // all confirmed present at levtype "pl" with
                          // all 14 levels in the live index.
                          if ((DATA_allLayers[layerID] == LAYER_drybulb) && (param.equals("t"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_windU) && (param.equals("u"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_windV) && (param.equals("v"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_spchum) && (param.equals("q"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_height) && (param.equals("gh"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_verticalvelocity) && (param.equals("w"))) foundParam = true;
                          // ECMWF's "vo" is relative vorticity, not
                          // absolute (= relative + Coriolis term) -
                          // the closest available field, same kind of
                          // substitution as mucape for CAPE below, but
                          // worth noting since the two aren't the same
                          // physical quantity.
                          if ((DATA_allLayers[layerID] == LAYER_absolutevorticity) && (param.equals("vo"))) foundParam = true;
                          // Soil fields, added 2026-12-06 - confirmed
                          // present at levtype "sol", levelist 1-4.
                          if ((DATA_allLayers[layerID] == LAYER_soiltemperature) && (param.equals("sot"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_soilmoisture) && (param.equals("vsw"))) foundParam = true;
                          // The rest of these are new, added 2026-12-06
                          // to complete IFS's links - all confirmed
                          // present at levtype "sfc" in the same live
                          // index file used above.
                          if ((DATA_allLayers[layerID] == LAYER_cloudhigh) && (param.equals("hcc"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_cloudmiddle) && (param.equals("mcc"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_cloudlow) && (param.equals("lcc"))) foundParam = true;
                          // Downward components map 1:1 (ssrd/strd are
                          // literally "surface solar/thermal radiation
                          // downwards"). The "absorbed" layers are
                          // mapped to ECMWF's *net* radiation fields
                          // (ssr/str = down minus up) as the closest
                          // available equivalent - ECMWF's open data
                          // doesn't expose the upward component on its
                          // own, so LAYER_solaruplong/solarupshort have
                          // no equivalent here and are left unmapped,
                          // same as on domains that don't publish them.
                          if ((DATA_allLayers[layerID] == LAYER_solardownshort) && (param.equals("ssrd"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_solardownlong) && (param.equals("strd"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_solarabsrbdshort) && (param.equals("ssr"))) foundParam = true;
                          if ((DATA_allLayers[layerID] == LAYER_solarabsrbdlong) && (param.equals("str"))) foundParam = true;
                          // ECMWF open data's only CAPE field is
                          // "mucape" (most-unstable CAPE, not a plain
                          // surface-based CAPE) - confirmed it's the
                          // only "cape"-family param in the live index,
                          // so it's the closest available fit for this
                          // layer.
                          if ((DATA_allLayers[layerID] == LAYER_convpotenergy) && (param.equals("mucape"))) foundParam = true;
                          // "sf" (snowfall water equivalent, accumulated
                          // since forecast start) is ECMWF's direct
                          // counterpart to the accumulated-snow layer.
                          if ((DATA_allLayers[layerID] == LAYER_snowaccum) && (param.equals("sf"))) foundParam = true;
                          // "sd" (snow depth) is documented by ECMWF as
                          // being in metres of water equivalent, not
                          // physical snow depth - so it matches this
                          // app's "water equivalent of snow" layer, not
                          // LAYER_depthsnow (which has no equivalent
                          // field here and is left unmapped).
                          if ((DATA_allLayers[layerID] == LAYER_watersnow) && (param.equals("sd"))) foundParam = true;

                          if (foundLevel && foundParam) {
                            _offset = item.getLong("_offset");
                            _length = item.getLong("_length");
                            break;
                          }
                        }
                      }

                      if(_offset >= 0 && _length > 0) {
                        long startByte = _offset;
                        long endByte = _offset + _length;

                        try {
                          println("Requesting bytes from " + startByte + " to " + endByte);

                          HttpClient client = HttpClient.newHttpClient();

                          HttpRequest request = HttpRequest.newBuilder()
                            .uri(URI.create(grib2Link))
                            .header("Range", "bytes=" + startByte + "-" + endByte)
                            .GET()
                            .build();

                          HttpResponse<byte[]> response = client.send(request, HttpResponse.BodyHandlers.ofByteArray());

                          // Status 206 means "Partial Content"
                          if (response.statusCode() == 206) {
                              fileBytes = response.body();
                              println("Successfully loaded " + fileBytes.length + " bytes.");
                          } else {
                              println("Server returned status: " + response.statusCode());
                          }
                        } catch (Exception e) {
                            e.printStackTrace();
                        }
                      }
                    } else {
                      // A plain HTTP GET, not Processing's own
                      // loadBytes() - loadBytes() prints a verbose,
                      // uncolored "is missing or inaccessible" line
                      // straight to stderr on any 404/unreachable URL
                      // before returning null, which happens on every
                      // single miss an optional layer's retry/giveup
                      // mechanism produces (the common, expected case,
                      // not an error worth its own console line). The
                      // fetchFailed handling below already reports
                      // every miss with a clear, colored message sized
                      // to whether the layer is optional or required
                      // (printSkipped/printGiveup/printError) - a
                      // second, Processing-internal message for the
                      // same miss would only be noise. Left null (not
                      // normalized to byte[0] here) on any non-200
                      // status or network-level failure (DNS,
                      // connection refused, timeout, etc.) - the
                      // "fileBytes = new byte[0]" normalization right
                      // after this if/else block already covers that.
                      try {
                        HttpClient client = HttpClient.newHttpClient();

                        HttpRequest request = HttpRequest.newBuilder()
                          .uri(URI.create(grib2Link))
                          .GET()
                          .build();

                        HttpResponse<byte[]> response = client.send(request, HttpResponse.BodyHandlers.ofByteArray());

                        if (response.statusCode() == 200) {
                          fileBytes = response.body();
                        }
                      }
                      catch (Exception e) {
                        // Swallowed deliberately - see the comment
                        // above this try/catch: fetchFailed's own
                        // handling below is what reports this miss.
                      }
                    }

                      if ((fileBytes != null) && (fileBytes.length > 0)) {
                        break; // got real data, no need to retry further
                      }
                      fileBytes = new byte[0]; // normalize a null result so the next attempt (or the failure handling below) has a consistent empty-but-non-null value
                    } // for (attemptNum)

                    // fileBytes is null on a 404/unreachable fetch for
                    // CMC/NOAA (loadBytes' own behaviour), or a
                    // present-but-empty byte[0] for ECMWF when the
                    // param/level pair was never found in the live
                    // .index (search "_offset >= 0 && _length > 0"
                    // above). Either way, handing this to
                    // readGrib2Members would throw (NPE or an
                    // array-index exception reading the header off a
                    // null/0-length array) - added 2026-12-06 so an
                    // optional layer ("layers+=?name") degrades
                    // gracefully instead of aborting the whole run,
                    // while a required layer still aborts, now with a
                    // clear message first instead of a raw exception.
                    boolean fetchFailed = (fileBytes == null) || (fileBytes.length == 0);

                    if (fetchFailed) {
                      String what = "domain=" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01] +
                        " file=" + DATA_Filename +
                        " hour=" + DATA_ModelTime;

                      if (DATA_optionalLayers[layerID]) {
                        String msg;
                        boolean crossedGiveupThreshold = false;

                        if (alreadyGivenUp) {
                          // No network call was even made this time
                          // (see the "for (attemptNum)" loop above) -
                          // just a quiet, cheap skip, still counted in
                          // the end-of-run summary.
                          msg = what + " - gave up on this layer+level after " +
                            DATA_OptionalGiveup + " consecutive misses, not retrying";
                          printSkipped(msg);
                        }
                        else {
                          DATA_consecutiveFailures[layerID][levelID] += 1;
                          crossedGiveupThreshold =
                            DATA_consecutiveFailures[layerID][levelID] >= DATA_OptionalGiveup;

                          msg = what + " - optional layer fetch failed after " +
                            max(1, DATA_OptionalAttempt) + " attempt(s) (" +
                            DATA_consecutiveFailures[layerID][levelID] + "/" + DATA_OptionalGiveup +
                            " consecutive misses for this layer+level)";

                          if (crossedGiveupThreshold) {
                            msg += " - giving up on this layer+level for the rest of this run";
                            printGiveup(msg);
                          }
                          else {
                            printSkipped(msg);
                          }
                        }

                        // Stored plain (no ANSI codes) so the
                        // end-of-run summary can re-color it itself
                        // (search printSkippedOptionalLayersSummary) -
                        // keeps color a presentation concern, not
                        // baked into the data.
                        DATA_skippedOptionalLayers = (String[]) concat(DATA_skippedOptionalLayers, new String[] {msg});

                        // Sized by DATA_numLayers/DATA_numLevels (known
                        // from config parsing, unlike gridNx/gridNy),
                        // so this is safe even on the very-first-fetch
                        // edge case below. Needed so the K->C / J->W /
                        // gpm->m unit-conversion blocks further down,
                        // which call .replace(...) on this string,
                        // don't NPE on its otherwise-null default.
                        allParameterNamesAndUnits[layerID][levelID] = STRING_undefined;

                        if (Allocated_allDataValues) {
                          for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
                            for (int q = 0; q < gridNx * gridNy; q++) {
                              allDataValues[timeID][layerID][levelID][memberID][q] = FLOAT_undefined;
                            }
                            allDataTitles[timeID][layerID][levelID][memberID] = STRING_undefined;
                          }
                        }
                        else {
                          // This is the very first fetch of the whole
                          // run (grid size isn't known yet, since it
                          // only ever comes from a successful fetch's
                          // own header), and it happened to be an
                          // optional layer that failed - there's
                          // nothing to size the fill array to yet, so
                          // this slot is simply left at its Java
                          // default (0) rather than FLOAT_undefined.
                          println("NOTE: this was the first fetch of the run, so grid size isn't known yet - this slot stays at its default value rather than FLOAT_undefined.");
                        }
                      }
                      else {
                        // Required layers are never retried-and-given-up
                        // (alreadyGivenUp is always false for them, see
                        // its definition above) - they already got
                        // DATA_OptionalAttempt tries from the retry loop
                        // above, and a required layer genuinely missing
                        // data must stop the run rather than silently
                        // produce incomplete output. Wrapping the real
                        // fetch/decode below in "if (!fetchFailed)" means
                        // the exception readGrib2Members used to throw on
                        // null/empty bytes no longer happens on its own,
                        // so this now throws explicitly instead - added
                        // 2026-12-06, fixing what would otherwise be a
                        // silent-failure regression from that change.
                        String msg = "REQUIRED LAYER FAILED: " + what + " - aborting after " +
                          max(1, DATA_OptionalAttempt) + " attempt(s).";
                        printError(msg);
                        throw new RuntimeException(msg);
                      }
                    }
                    else if (DATA_optionalLayers[layerID]) {
                      // A later forecast hour for this layer+level
                      // succeeded after an earlier one failed - don't
                      // let a transient miss count toward giveup.
                      DATA_consecutiveFailures[layerID][levelID] = 0;
                    }

                    if (!fetchFailed) {
                    GRIB2CLASS myGrid = new GRIB2CLASS();

                    myGrid.fileBytes = fileBytes;

                    myGrid.readGrib2Members(DATA_numMembers);

                    dataCentreID = myGrid.IdentificationOfCentre;

                    gridTypeOfProjection = myGrid.TypeOfProjection;

                    gridLa1 = myGrid.La1;
                    gridLo1 = myGrid.Lo1;
                    gridLa2 = myGrid.La2;
                    gridLo2 = myGrid.Lo2;

                    gridLaD = myGrid.LaD;
                    gridLoV = myGrid.LoV;
                    gridDx = myGrid.Dx;
                    gridDy = myGrid.Dy;

                    gridFirstLatIn = myGrid.FirstLatIn;
                    gridSecondLatIn = myGrid.SecondLatIn;
                    gridSouthLat = myGrid.SouthLat;
                    gridSouthLon = myGrid.SouthLon;
                    gridRotation = myGrid.Rotation;

                    gridPCF = myGrid.PCF;

                    gridResolutionAndComponentFlags = myGrid.ResolutionAndComponentFlags;

                    gridScanX = myGrid.ScanX;
                    gridScanY = myGrid.ScanY;

                    gridScanningModeRaw = myGrid.ScanningMode;
                    gridDataRepresentationTemplateNumber = myGrid.DataRepresentationTemplateNumber;

                    gridNx = myGrid.Nx;
                    gridNy = myGrid.Ny;

                    if (Allocated_allDataValues == false) {
                      println("*****************************************");
                      println("*** Allocating memory to main data... ***");
                      allDataValues = new float [DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers][gridNx * gridNy];
                      Allocated_allDataValues = true;
                      println("*** Memory is allocated to main data. ***");
                      println("*****************************************");
                    }

                    for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
                      gridYear                 [timeID][layerID][levelID][memberID] = myGrid.Year;
                      gridMonth                [timeID][layerID][levelID][memberID] = myGrid.Month;
                      gridDay                  [timeID][layerID][levelID][memberID] = myGrid.Day;
                      gridHour                  [timeID][layerID][levelID][memberID] = myGrid.Hour;
                      gridMinute               [timeID][layerID][levelID][memberID] = myGrid.Minute;
                      gridSecond               [timeID][layerID][levelID][memberID] = myGrid.Second;
                      gridForecastConvertedTime[timeID][layerID][levelID][memberID] = myGrid.ForecastConvertedTime;

                      for (int q = 0; q < gridNx * gridNy; q++) {
                        allDataValues[timeID][layerID][levelID][memberID][q] = myGrid.DataValues[memberID][q];
                      }

                      allDataTitles[timeID][layerID][levelID][memberID] = myGrid.DataTitles[memberID];
                      if ((myGrid.DataPerturbationNumbers != null) && (memberID < myGrid.DataPerturbationNumbers.length)) {
                        allDataMembers[timeID][layerID][levelID][memberID] = myGrid.DataPerturbationNumbers[memberID];
                      }
                    }

                    allParameterNamesAndUnits[layerID][levelID] = myGrid.ParameterNameAndUnit;

                    allParameterDiscipline[layerID][levelID]  = myGrid.DisciplineOfProcessedData;
                    allParameterCategory[layerID][levelID]    = myGrid.CategoryOfParametersByProductDiscipline;
                    allParameterNumber[layerID][levelID]      = myGrid.ParameterNumberByProductDisciplineAndParameterCategory;
                    allParameterSurfaceType[layerID][levelID] = myGrid.TypeOfFirstFixedSurface;
                    } // if (!fetchFailed)
                  }

                  if ((DATA_allLayers[layerID] == LAYER_drybulb) ||
                      (DATA_allLayers[layerID] == LAYER_dewpoint) ||
                      (DATA_allLayers[layerID] == LAYER_watertemperature) ||
                      (DATA_allLayers[layerID] == LAYER_soiltemperature)) {
                    for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
                      for (int q = 0; q < gridNx * gridNy; q++) {
                        allDataValues[timeID][layerID][levelID][memberID][q] -= 273.15f; // °K > °C
                      }
                    }
                    allParameterNamesAndUnits[layerID][levelID] = allParameterNamesAndUnits[layerID][levelID].replace("(K)", "(C)");
                  }

                  if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("CMC")) {
                    if ((DATA_allLayers[layerID] == LAYER_solardownshort) ||
                        (DATA_allLayers[layerID] == LAYER_solardownlong) ||
                        (DATA_allLayers[layerID] == LAYER_solarcomingshort) ||
                        (DATA_allLayers[layerID] == LAYER_solarabsrbdshort) ||
                        (DATA_allLayers[layerID] == LAYER_solarabsrbdlong)) {
                      for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
                        for (int q = 0; q < gridNx * gridNy; q++) {
                          if (is_undefined_FLOAT(allDataValues[timeID][layerID][levelID][memberID][q]) == false) {
                            allDataValues[timeID][layerID][levelID][memberID][q] *= 0.001f / 3.6f; // J > W
                          }
                        }
                      }
                      // no need to change the unit text here!
                    }
                  }

                  if ((DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("GEPS")) ||
                      (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01].equals("REPS"))) {
                    if (DATA_allLayers[layerID] == LAYER_height) {
                      for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
                        for (int q = 0; q < gridNx * gridNy; q++) {
                          if (is_undefined_FLOAT(allDataValues[timeID][layerID][levelID][memberID][q]) == false) {
                            allDataValues[timeID][layerID][levelID][memberID][q] *= 9.80665f; // gpm > m
                          }
                        }
                      }
                    }
                    allParameterNamesAndUnits[layerID][levelID] = allParameterNamesAndUnits[layerID][levelID].replace("(gpm)", "(m)");
                  }
                }
              }
            }
          }
        }
      }
    }

    return progressList;
  }

  void POST_PROCESS_RATES_FROM_ACCUMULATIONS () {
    for (int timeID = DATA_numTimes - 1; timeID >= 0; timeID -= 1) {
      for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
        for (int layerID = 0; layerID < DATA_numLayers; layerID += 1) {
          for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
            if (isAccumulativeLayer(layerID) == true) {
              if ((DATA_allLayers[layerID] == LAYER_precipitation) ||
                  (DATA_allLayers[layerID] == LAYER_rain) ||
                  (DATA_allLayers[layerID] == LAYER_freezingrain) ||
                  (DATA_allLayers[layerID] == LAYER_icepellets) ||
                  (DATA_allLayers[layerID] == LAYER_snow) ||
                  (DATA_allLayers[layerID] == LAYER_solardownshort) ||
                  (DATA_allLayers[layerID] == LAYER_solardownlong) ||
                  (DATA_allLayers[layerID] == LAYER_solarcomingshort) ||
                  (DATA_allLayers[layerID] == LAYER_solarabsrbdshort) ||
                  (DATA_allLayers[layerID] == LAYER_solarabsrbdlong)) {
                if (timeID > 0) {
                  for (int q = 0; q < gridNx * gridNy; q++) {
                    if (is_undefined_FLOAT(allDataValues[timeID][layerID][levelID][memberID][q]) == false) {
                      if (is_undefined_FLOAT(allDataValues[timeID - 1][layerID][levelID][memberID][q]) == false) {
                        allDataValues[timeID][layerID][levelID][memberID][q] -= allDataValues[timeID - 1][layerID][levelID][memberID][q]; // converting from total accumolation to interval acculolation
                      }
                    }
                  }

                  for (int q = 0; q < gridNx * gridNy; q++) {
                    if (is_undefined_FLOAT(allDataValues[timeID][layerID][levelID][memberID][q]) == false) {
                      allDataValues[timeID][layerID][levelID][memberID][q] /= PApplet.parseFloat(DATA_ModelStep); // converting to hourly rate
                    }
                  }

                  //allDataTitles[timeID][layerID][levelID][memberID] += " - " + allDataTitles[timeID - 1][layerID][levelID][memberID] ;
                  //allDataTitles[timeID][layerID][levelID][memberID] += " devided by " + nf(DATA_ModelStep, 0);
                }
                else {
                  for (int q = 0; q < gridNx * gridNy; q++) {
                    allDataValues[timeID][layerID][levelID][memberID][q] = 0;
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  void FILL_INFO_FOR_POST_PROCESSED_LAYERS () {
    int layerID_withTime = -1;
    for (int timeID = 0; timeID < DATA_numTimes; timeID += 1) {
      for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
        for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
          for (int layerID = 0; layerID < DATA_numLayers; layerID += 1) {
            if (gridYear[timeID][layerID][levelID][memberID] != 0) {
              layerID_withTime = layerID;
              break;
            }
          }
          if(layerID_withTime != -1) break;
        }
        if(layerID_withTime != -1) break;
      }
      if(layerID_withTime != -1) break;
    }

    if(layerID_withTime == -1) return;

    for (int timeID = 0; timeID < DATA_numTimes; timeID += 1) {
      for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
        for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
          for (int layerID = 0; layerID < DATA_numLayers; layerID += 1) {
            if (gridYear[timeID][layerID][levelID][memberID] == 0) {
              gridYear                 [timeID][layerID][levelID][memberID] = gridYear                 [timeID][layerID_withTime][levelID][memberID];
              gridMonth                [timeID][layerID][levelID][memberID] = gridMonth                [timeID][layerID_withTime][levelID][memberID];
              gridDay                  [timeID][layerID][levelID][memberID] = gridDay                  [timeID][layerID_withTime][levelID][memberID];
              gridHour                 [timeID][layerID][levelID][memberID] = gridHour                 [timeID][layerID_withTime][levelID][memberID];
              gridMinute               [timeID][layerID][levelID][memberID] = gridMinute               [timeID][layerID_withTime][levelID][memberID];
              gridSecond               [timeID][layerID][levelID][memberID] = gridSecond               [timeID][layerID_withTime][levelID][memberID];
              gridForecastConvertedTime[timeID][layerID][levelID][memberID] = gridForecastConvertedTime[timeID][layerID_withTime][levelID][memberID];
            }
          }
        }
      }
    }
  }

  void SCALE_PERCENT_LAYERS_ECMWF () {
    if (!DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("ECMWF")) return;

    for (int layerID = 0; layerID < DATA_numLayers; layerID += 1) {
      if (
        (layerID == LAYER_cloudcover) ||
        (layerID == LAYER_cloudhigh) ||
        (layerID == LAYER_cloudmiddle) ||
        (layerID == LAYER_cloudlow)
        // TODO: Possibly add all the layers using (%)
      ) {
        for (int timeID = 0; timeID < DATA_numTimes; timeID += 1) {
          for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
            for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {

              for (int q = 0; q < gridNx * gridNy; q++) {
                if (allDataValues[timeID][layerID][levelID][memberID][q] != FLOAT_undefined) {
                  allDataValues[timeID][layerID][levelID][memberID][q] *= 100;
                }
              }
            }
          }
        }
      }
    }
  }

  String[] POST_PROCESS_WIND_AND_SOLAR (int progressID) {
    String[] progressList = new String[0];

    int itemNumber = -1;

    int AirTemperature_layerID = -1;
    int MeanPressure_layerID = -1;
    int SurfacePressure_layerID = -1;
    int Precipitation_layerID = -1;
    int SurfaceAlbedo_layerID = -1;
    int CloudCover_layerID = -1;
    int GlobalHorizontal_layerID = -1;
    int DiffuseHorizontal_layerID = -1;
    int DirectNormal_layerID = -1;
    int DiffuseEffect_layerID = -1;
    int DirectEffect_layerID = -1;
    int SolarTracker_layerID = -1;
    int SolarFixLatitude_layerID = -1;
    int SolarSouth45_layerID = -1;
    int SolarSouth00_layerID = -1;
    int SolarNorth00_layerID = -1;
    int SolarEast00_layerID = -1;
    int SolarWest00_layerID = -1;
    int WindU_layerID = -1;
    int WindV_layerID = -1;
    int WindSpeed_layerID = -1;
    int WindDir_layerID = -1;
    int WindPower_layerID = -1;
    int FlowXOnly_layerID = -1;
    int FlowXMeanPressure_layerID = -1;
    int FlowXPrecipitation_layerID = -1;
    int FlowXDirectEffect_layerID = -1;

    boolean run_solar = false;
    boolean run_wind = false;

    for (int id = 0; id < DATA_numLayers; id++) {
      if (DATA_allLayers[id] == LAYER_drybulb) { AirTemperature_layerID = id; }
      if (DATA_allLayers[id] == LAYER_meanpressure) { MeanPressure_layerID = id; }
      if (DATA_allLayers[id] == LAYER_surfpressure) { SurfacePressure_layerID = id; }
      if (DATA_allLayers[id] == LAYER_precipitation) { Precipitation_layerID = id; }
      if (DATA_allLayers[id] == LAYER_albedo) { SurfaceAlbedo_layerID = id; }
      if (DATA_allLayers[id] == LAYER_cloudcover) { CloudCover_layerID = id; }
      if (DATA_allLayers[id] == LAYER_glohorrad) { GlobalHorizontal_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_difhorrad) { DiffuseHorizontal_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_dirnorrad) { DirectNormal_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_difhoreff) { DiffuseEffect_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_dirnoreff) { DirectEffect_layerID = id; run_solar = true; }

      if (DATA_allLayers[id] == LAYER_tracker) { SolarTracker_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_fixlat) { SolarFixLatitude_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_south45) { SolarSouth45_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_south00) { SolarSouth00_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_north00) { SolarNorth00_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_east00) { SolarEast00_layerID = id; run_solar = true; }
      if (DATA_allLayers[id] == LAYER_west00) { SolarWest00_layerID = id; run_solar = true; }

      if (DATA_allLayers[id] == LAYER_windU) { WindU_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_windV) { WindV_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_windspd) { WindSpeed_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_winddir) { WindDir_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_windpower) { WindPower_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_flowXonly) { FlowXOnly_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_flowXmeanpressure) { FlowXMeanPressure_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_flowXprecipitation) { FlowXPrecipitation_layerID = id; run_wind = true; }
      if (DATA_allLayers[id] == LAYER_flowXdirecteffect) { FlowXDirectEffect_layerID = id; run_wind = true; }
    }

    if (run_wind == true) {
      if ((WindU_layerID != -1) && (WindV_layerID != -1)) {
        for (int timeID = 0; timeID < DATA_numTimes; timeID += 1) {
          for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
            for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
              if (progressID == -1) {
                String[] newItem = {"Post-processing wind data..."};
                progressList = (String[]) concat(progressList, newItem);
              }
              else {
                itemNumber++;
                if (itemNumber == progressID) {
                  // _println("post-processing wind energy data for progressID:", progressID);

                  for (int q = 0; q < gridNx * gridNy; q++) {
                    int ix = q % gridNx;
                    int iy = q / gridNx;

                    float WIND_U = allDataValues[timeID][WindU_layerID][levelID][memberID][iy * gridNx + ix];
                    float WIND_V = allDataValues[timeID][WindV_layerID][levelID][memberID][iy * gridNx + ix];

                    // The decoded U/V may still be grid-relative rather than
                    // earth-relative - per-message, not per-domain (see
                    // windVectorsAreGridRelative/gridRelativeToEarthRelativeWind
                    // above). Rotate once here so every downstream wind
                    // quantity (speed, direction, power) is consistent and
                    // correct, instead of leaving that to callers downstream
                    // who don't have the grid's own projection metadata.
                    if (windVectorsAreGridRelative()) {
                      float[] earthWind = gridRelativeToEarthRelativeWind((float) ix, (float) iy, WIND_U, WIND_V);
                      WIND_U = earthWind[0];
                      WIND_V = earthWind[1];
                    }

                    float WIND_SPEED = pow(WIND_U * WIND_U + WIND_V * WIND_V, 0.5f);

                    // Meteorological convention: the direction the wind is
                    // blowing FROM, 0-360 degrees clockwise from true north.
                    float WIND_DIR = (atan2_ang(-WIND_U, -WIND_V) + 360) % 360;

                    if (WindSpeed_layerID != -1) {
                      allDataValues[timeID][WindSpeed_layerID][levelID][memberID][q] = WIND_SPEED;
                      if (q == 0) {
                        allDataTitles[timeID][WindSpeed_layerID][levelID][memberID] = FileStamp(timeID, WindSpeed_layerID, levelID, memberID);
                        allParameterNamesAndUnits[WindSpeed_layerID][levelID] = "Wind Speed (m s-1)";
                        // windspd is derived here, not fetched from its own GRIB2
                        // message, so its composite param id (used in the XML
                        // export's param="discipline|category|number|surfaceType"
                        // attribute) is never populated by the normal per-layer
                        // download path. Mirror windU's discipline/category/
                        // surface type (same message family, category 2 =
                        // Momentum) and set its own GRIB2 parameter number
                        // (1 = Wind Speed) directly.
                        allParameterDiscipline[WindSpeed_layerID][levelID]  = allParameterDiscipline[WindU_layerID][levelID];
                        allParameterCategory[WindSpeed_layerID][levelID]    = allParameterCategory[WindU_layerID][levelID];
                        allParameterNumber[WindSpeed_layerID][levelID]      = 1; // Wind Speed
                        allParameterSurfaceType[WindSpeed_layerID][levelID] = allParameterSurfaceType[WindU_layerID][levelID];
                      }
                    }

                    if (WindDir_layerID != -1) {
                      allDataValues[timeID][WindDir_layerID][levelID][memberID][q] = WIND_DIR;
                      if (q == 0) {
                        allDataTitles[timeID][WindDir_layerID][levelID][memberID] = FileStamp(timeID, WindDir_layerID, levelID, memberID);
                        allParameterNamesAndUnits[WindDir_layerID][levelID] = "Wind Direction (from which blowing)(true)";
                        // Same reasoning as windspd above - set the composite
                        // param id directly (0 = Wind Direction).
                        allParameterDiscipline[WindDir_layerID][levelID]  = allParameterDiscipline[WindU_layerID][levelID];
                        allParameterCategory[WindDir_layerID][levelID]    = allParameterCategory[WindU_layerID][levelID];
                        allParameterNumber[WindDir_layerID][levelID]      = 0; // Wind Direction
                        allParameterSurfaceType[WindDir_layerID][levelID] = allParameterSurfaceType[WindU_layerID][levelID];
                      }
                    }

                    if (WindPower_layerID != -1) {
                      allDataValues[timeID][WindPower_layerID][levelID][memberID][q] = 0.5f * 1.23f * 1 * pow(WIND_SPEED, 3);
                      if (q == 0) {
                        allDataTitles[timeID][WindPower_layerID][levelID][memberID] = FileStamp(timeID, WindPower_layerID, levelID, memberID); // <<<< should add title here!
                        allParameterNamesAndUnits[WindPower_layerID][levelID] = "Wind Power (W m-2)";
                      }
                    }

                    if (FlowXOnly_layerID != -1) {
                      allDataValues[timeID][FlowXOnly_layerID][levelID][memberID][q] = FLOAT_undefined;
                      if (q == 0) {
                        allDataTitles[timeID][FlowXOnly_layerID][levelID][memberID] = allDataTitles[timeID][WindU_layerID][levelID][memberID].replace("UGRD", "UVGRD");
                        allParameterNamesAndUnits[FlowXOnly_layerID][levelID] = "Wind Direction and Speed";
                      }
                    }

                    if (FlowXMeanPressure_layerID != -1) {
                      allDataValues[timeID][FlowXMeanPressure_layerID][levelID][memberID][q] = allDataValues[timeID][MeanPressure_layerID][levelID][memberID][q];
                      if (q == 0) {
                        allDataTitles[timeID][FlowXMeanPressure_layerID][levelID][memberID] = allDataTitles[timeID][MeanPressure_layerID][levelID][memberID];
                        allParameterNamesAndUnits[FlowXMeanPressure_layerID][levelID] = allParameterNamesAndUnits[MeanPressure_layerID][levelID];
                      }
                    }

                    if (FlowXPrecipitation_layerID != -1) {
                      allDataValues[timeID][FlowXPrecipitation_layerID][levelID][memberID][q] = allDataValues[timeID][Precipitation_layerID][levelID][memberID][q];
                      if (q == 0) {
                        allDataTitles[timeID][FlowXPrecipitation_layerID][levelID][memberID] = allDataTitles[timeID][Precipitation_layerID][levelID][memberID];
                        allParameterNamesAndUnits[FlowXPrecipitation_layerID][levelID] = allParameterNamesAndUnits[Precipitation_layerID][levelID];
                      }
                    }

                    if (FlowXDirectEffect_layerID != -1) {
                      allDataValues[timeID][FlowXDirectEffect_layerID][levelID][memberID][q] = allDataValues[timeID][DirectEffect_layerID][levelID][memberID][q];
                      if (q == 0) {
                        allDataTitles[timeID][FlowXDirectEffect_layerID][levelID][memberID] = allDataTitles[timeID][DirectEffect_layerID][levelID][memberID];
                        allParameterNamesAndUnits[FlowXDirectEffect_layerID][levelID] = allParameterNamesAndUnits[DirectEffect_layerID][levelID];
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }

    if (run_solar == true) {
      if (CloudCover_layerID != -1) {
        for (int timeID = 0; timeID < DATA_numTimes; timeID += 1) {
          for (int levelID = 0; levelID < DATA_numLevels; levelID += 1) {
            for (int memberID = 0; memberID < DATA_numMembers; memberID += 1) {
              if (progressID == -1) {
                String[] newItem = {"Post-processing solar data..."};
                progressList = (String[]) concat(progressList, newItem);
              }
              else {
                itemNumber++;
                if (itemNumber == progressID) {
                  // _println("post-processing solar energy data for progressID:", progressID);

                  int NOW_MONTH = DATA_ModelMonth;
                  int NOW_DAY = DATA_ModelDay;

                  //int ElapsedTime = timeID * DATA_ModelStep + DATA_ModelBegin + DATA_ModelRun;
                  float ElapsedTime = (timeID + 0.5f) * DATA_ModelStep + DATA_ModelBegin + DATA_ModelRun;

                  if (PApplet.parseInt(roundTo((ElapsedTime / 24), 1)) > 0) {
                    NOW_DAY += ElapsedTime / 24;

                    if (NOW_DAY > CalendarLength[NOW_MONTH - 1]) {
                      NOW_DAY -= CalendarLength[NOW_MONTH - 1];
                      NOW_MONTH += 1;
                      if (NOW_MONTH == 12) NOW_MONTH = 0;
                    }
                  }
                  // above we assumed long-term forecast is not available more than two months.

                  float DATE_ANGLE = (360 * ((286 + Convert2Date(NOW_MONTH, NOW_DAY)) % 365) / 365.0f);

                  for (int q = 0; q < gridNx * gridNy; q++) {
                    int ix = q % gridNx;
                    int iy = q / gridNx;

                    float[] P = getLonLat(ix, iy);

                    float lon = P[0];
                    float lat = P[1];

                    float HOUR_ANGLE = ElapsedTime + (((lon + 360) % 360) / 15);

                    float CLOUD_COVER = allDataValues[timeID][CloudCover_layerID][levelID][memberID][iy * gridNx + ix];

                    if (is_undefined_FLOAT(CLOUD_COVER) == true) {
                      if (DirectEffect_layerID != -1) {
                        allDataValues[timeID][DirectEffect_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (DiffuseEffect_layerID != -1) {
                        allDataValues[timeID][DiffuseEffect_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (DirectNormal_layerID != -1) {
                        allDataValues[timeID][DirectNormal_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (DiffuseHorizontal_layerID != -1) {
                        allDataValues[timeID][DiffuseHorizontal_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (GlobalHorizontal_layerID != -1) {
                        allDataValues[timeID][GlobalHorizontal_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (SolarTracker_layerID != -1) {
                        allDataValues[timeID][SolarTracker_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (SolarFixLatitude_layerID != -1) {
                        allDataValues[timeID][SolarFixLatitude_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (SolarSouth45_layerID != -1) {
                        allDataValues[timeID][SolarSouth45_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (SolarSouth00_layerID != -1) {
                        allDataValues[timeID][SolarSouth00_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (SolarNorth00_layerID != -1) {
                        allDataValues[timeID][SolarNorth00_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (SolarEast00_layerID != -1) {
                        allDataValues[timeID][SolarEast00_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                      if (SolarWest00_layerID != -1) {
                        allDataValues[timeID][SolarWest00_layerID][levelID][memberID][q] = FLOAT_undefined;
                      }
                    }
                    else {
                      float SURFACE_ALBEDO = 0;
                      if (SurfaceAlbedo_layerID != -1) SURFACE_ALBEDO = 0.01f * allDataValues[timeID][SurfaceAlbedo_layerID][levelID][memberID][iy * gridNx + ix];

                      float SURFACE_PRESSURE = 101325;
                      if (SurfacePressure_layerID != -1) SURFACE_PRESSURE = allDataValues[timeID][SurfacePressure_layerID][levelID][memberID][iy * gridNx + ix];

                      float AIR_TEMPERATURE = 18;
                      if (AirTemperature_layerID != -1) AIR_TEMPERATURE = allDataValues[timeID][AirTemperature_layerID][levelID][memberID][iy * gridNx + ix];

                      float[] SunR = SOLARCHVISION_SunPositionRadiation(DATE_ANGLE, HOUR_ANGLE, lat, SURFACE_PRESSURE, CLOUD_COVER);

                      if (DirectEffect_layerID != -1) {
                        allDataValues[timeID][DirectEffect_layerID][levelID][memberID][q] = SunR[4] * (18 - AIR_TEMPERATURE);
                        if (q == 0) {
                          allDataTitles[timeID][DirectEffect_layerID][levelID][memberID] = FileStamp(timeID, DirectEffect_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[DirectEffect_layerID][levelID] = "Direct Normal Effect (C W m-2)";
                        }
                      }

                      if (DiffuseEffect_layerID != -1) {
                        allDataValues[timeID][DiffuseEffect_layerID][levelID][memberID][q] = SunR[5] * (18 - AIR_TEMPERATURE);
                        if (q == 0) {
                          allDataTitles[timeID][DiffuseEffect_layerID][levelID][memberID] = FileStamp(timeID, DiffuseEffect_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[DiffuseEffect_layerID][levelID] = "Diffuse Horizontal Effect (C W m-2)";
                        }
                      }

                      if (DirectNormal_layerID != -1) {
                        allDataValues[timeID][DirectNormal_layerID][levelID][memberID][q] = SunR[4];
                        if (q == 0) {
                          allDataTitles[timeID][DirectNormal_layerID][levelID][memberID] = FileStamp(timeID, DirectNormal_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[DirectNormal_layerID][levelID] = "Direct Normal Radiation (W m-2)";
                        }
                      }
                      if (DiffuseHorizontal_layerID != -1) {
                        allDataValues[timeID][DiffuseHorizontal_layerID][levelID][memberID][q] = SunR[5];
                        if (q == 0) {
                          allDataTitles[timeID][DiffuseHorizontal_layerID][levelID][memberID] = FileStamp(timeID, DiffuseHorizontal_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[DiffuseHorizontal_layerID][levelID] = "Diffuse Horizontal Radiation (W m-2)";
                        }
                      }
                      if (GlobalHorizontal_layerID != -1) {
                        allDataValues[timeID][GlobalHorizontal_layerID][levelID][memberID][q] = SunR[5] + SunR[4] * SunR[3];
                        if (q == 0) {
                          allDataTitles[timeID][GlobalHorizontal_layerID][levelID][memberID] = FileStamp(timeID, GlobalHorizontal_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[GlobalHorizontal_layerID][levelID] = "Global Horizontal Radiation (W m-2)";
                        }
                      }

                      float Alpha = asin_ang(SunR[3]);
                      float Beta = atan2_ang(SunR[2], SunR[1]) + 90;

                      if (SolarTracker_layerID != -1) {
                        allDataValues[timeID][SolarTracker_layerID][levelID][memberID][q] = SolarAtSurface(SunR[1], SunR[2], SunR[3], SunR[4], SunR[5], Alpha, Beta, SURFACE_ALBEDO);
                        if (q == 0) {
                          allDataTitles[timeID][SolarTracker_layerID][levelID][memberID] = FileStamp(timeID, SolarTracker_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[SolarTracker_layerID][levelID] = "Solar Tracker Radiation (W m-2)";
                        }
                      }

                      if (SolarFixLatitude_layerID != -1) {
                        float angle1 = 90 - lat;
                        float angle2 = 0;

                        if (lat < 0) {
                          angle1 = 90 + lat;
                          angle2 = 180;
                        }

                        allDataValues[timeID][SolarFixLatitude_layerID][levelID][memberID][q] = SolarAtSurface(SunR[1], SunR[2], SunR[3], SunR[4], SunR[5], angle1, angle2, SURFACE_ALBEDO);
                        if (q == 0) {
                          allDataTitles[timeID][SolarFixLatitude_layerID][levelID][memberID] = FileStamp(timeID, SolarFixLatitude_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[SolarFixLatitude_layerID][levelID] = "Solar Fix Latitude Radiation (W m-2)";
                        }
                      }

                      if (SolarSouth45_layerID != -1) {
                        allDataValues[timeID][SolarSouth45_layerID][levelID][memberID][q] = SolarAtSurface(SunR[1], SunR[2], SunR[3], SunR[4], SunR[5], 90 - 45, 0, SURFACE_ALBEDO);
                        if (q == 0) {
                          allDataTitles[timeID][SolarSouth45_layerID][levelID][memberID] = FileStamp(timeID, SolarSouth45_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[SolarSouth45_layerID][levelID] = "Solar South45 Radiation (W m-2)";
                        }
                      }

                      if (SolarSouth00_layerID != -1) {
                        allDataValues[timeID][SolarSouth00_layerID][levelID][memberID][q] = SolarAtSurface(SunR[1], SunR[2], SunR[3], SunR[4], SunR[5], 0, 0, SURFACE_ALBEDO);
                        if (q == 0) {
                          allDataTitles[timeID][SolarSouth00_layerID][levelID][memberID] = FileStamp(timeID, SolarSouth00_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[SolarSouth00_layerID][levelID] = "Solar South00 Radiation (W m-2)";
                        }
                      }

                      if (SolarNorth00_layerID != -1) {
                        allDataValues[timeID][SolarNorth00_layerID][levelID][memberID][q] = SolarAtSurface(SunR[1], SunR[2], SunR[3], SunR[4], SunR[5], 0, 180, SURFACE_ALBEDO);
                        if (q == 0) {
                          allDataTitles[timeID][SolarNorth00_layerID][levelID][memberID] = FileStamp(timeID, SolarNorth00_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[SolarNorth00_layerID][levelID] = "Solar North00 Radiation (W m-2)";
                        }
                      }

                      if (SolarEast00_layerID != -1) {
                        allDataValues[timeID][SolarEast00_layerID][levelID][memberID][q] = SolarAtSurface(SunR[1], SunR[2], SunR[3], SunR[4], SunR[5], 0, 90, SURFACE_ALBEDO);
                        if (q == 0) {
                          allDataTitles[timeID][SolarEast00_layerID][levelID][memberID] = FileStamp(timeID, SolarEast00_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[SolarEast00_layerID][levelID] = "Solar East00 Radiation (W m-2)";
                        }
                      }

                      if (SolarWest00_layerID != -1) {
                        allDataValues[timeID][SolarWest00_layerID][levelID][memberID][q] = SolarAtSurface(SunR[1], SunR[2], SunR[3], SunR[4], SunR[5], 0, 270, SURFACE_ALBEDO);
                        if (q == 0) {
                          allDataTitles[timeID][SolarWest00_layerID][levelID][memberID] = FileStamp(timeID, SolarWest00_layerID, levelID, memberID); // <<<< should add title here!
                          allParameterNamesAndUnits[SolarWest00_layerID][levelID] = "Solar West00 Radiation (W m-2)";
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }

    return progressList;
  }

  int X_click1 = -1;
  int Y_click1 = -1;
  int X_click2 = -1;
  int Y_click2 = -1;

  int dragging_started = 0;

  public void mouseDragged () {
    if (automated == USER_INT) {
      if (dragging_started == 0) {
        int x = get_GRID_PastMouse_X();
        int y = get_GRID_PastMouse_Y();

        if (isInside (x, y, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) {
          X_click1 = x;
          Y_click1 = y;

          dragging_started = 1;
        }
      }

      if (isInside (mouseX, mouseY, 0, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel, width, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel + SOLARCHVISION_D_Pixel) == 1) {
        UI_BAR_d_Update = true;
      }
    }
  }

  public void mouseReleased () {
    if (automated == USER_INT) {
      int x = get_GRID_Mouse_X();
      int y = get_GRID_Mouse_Y();

      if (isInside (x, y, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) {
        if (dragging_started != 0) {
          X_click2 = x;
          Y_click2 = y;

          DATA_Viewport_CenX += X_click2 - X_click1;
          DATA_Viewport_CenY += Y_click2 - Y_click1;

          dragging_started = 0;
        }

        DATA_Viewport_Update = true;
        EARTH_Background_Update = true;
      }

      if (isInside (mouseX, mouseY, 0, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel, width, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel + SOLARCHVISION_D_Pixel) == 1) {
        UI_BAR_d_Update = true;
      }
    }
  }

  float Wheel_Value = 0;

  int mouseWheelConsume = 0;

  public void mouseWheel (MouseEvent event) {
    if (automated == USER_INT) {
      mouseWheelConsume += 1;
      if (mouseWheelConsume % 2 == 0) {
        mouseWheelConsume = 0;

        Wheel_Value = event.getCount();

        if (isInside (get_GRID_Mouse_X(), get_GRID_Mouse_Y(), 0, 0, DATA_Viewport_Width, DATA_Viewport_Height) == 1) {
          float refZoom = 1;

          if (Wheel_Value > 0) refZoom = 1.1f;
          if (Wheel_Value < 0) refZoom = 1 / 1.1f;

          if (refZoom != 1) {
            float x0 = get_GRID_Mouse_X() - DATA_Viewport_Width / 2;
            float y0 = get_GRID_Mouse_Y() - DATA_Viewport_Height / 2;

            float dx = x0 - DATA_Viewport_CenX;
            float dy = y0 - DATA_Viewport_CenY;

            float x1 = DATA_Viewport_CenX + dx * refZoom;
            float y1 = DATA_Viewport_CenY + dy * refZoom;

            DATA_Viewport_CenX += x0 - x1;
            DATA_Viewport_CenY += y0 - y1;

            DATA_Viewport_Zoom *= refZoom;

            DATA_Viewport_Update = true;
            EARTH_Background_Update = true;

          }
        }

        if (isInside (mouseX, mouseY, 0, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel, width, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel + SOLARCHVISION_D_Pixel) == 1) {
          UI_BAR_d_Update = true;
        }
      }
    }
  }

  int get_GRID_Mouse_X () {
    return mouseX - DATA_Viewport_CornerX;
  }

  int get_GRID_Mouse_Y () {
    return mouseY - DATA_Viewport_CornerY;
  }

  int get_GRID_PastMouse_X () {
    return pmouseX - DATA_Viewport_CornerX;
  }

  int get_GRID_PastMouse_Y () {
    return pmouseY - DATA_Viewport_CornerY;
  }

  public void keyPressed (KeyEvent e) {
    if (automated == USER_INT) {
      if (e.isAltDown() == true) {
        if (key == CODED) {
          switch(keyCode) {
          }
        } else {
          switch(key) {
          }
        }
      } else if (e.isControlDown() == true) {
        if (key == CODED) {
          switch(keyCode) {
          }
        } else {
          switch(key) {
          }
        }
      } else if (e.isShiftDown() == true) {
        if (key == CODED) {
          switch(keyCode) {
          }
        }
      }

      if ((e.isAltDown() != true) && (e.isControlDown() != true) && (e.isShiftDown() != true)) {
        if (key == CODED) {
          switch(keyCode) {
            case RIGHT: Current_timeID = (Current_timeID + 1) % DATA_numTimes; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;
            case LEFT: Current_timeID = (Current_timeID - 1 + DATA_numTimes) % DATA_numTimes; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;

            case UP: Current_layerID = (Current_layerID + 1) % DATA_numLayers; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;
            case DOWN: Current_layerID = (Current_layerID - 1 + DATA_numLayers) % DATA_numLayers; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;

            case 33: Current_levelID = (Current_levelID + 1) % DATA_numLevels; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;
            case 34: Current_levelID = (Current_levelID - 1 + DATA_numLevels) % DATA_numLevels; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;

            case 35: Current_memberID = (Current_memberID + 1) % DATA_numMembers; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;
            case 36: Current_memberID = (Current_memberID - 1 + DATA_numMembers) % DATA_numMembers; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;

          }
        } else {
          switch(key) {
            case '0':
              DATA_Viewport_CenX = 0;
              DATA_Viewport_CenY = 0;
              DATA_Viewport_Zoom = 1;

              DATA_Viewport_Update = true;
              EARTH_Background_Update = true;
              break;

            case ']': Current_statisticID = (Current_statisticID + 1) % DATA_allStatistics.length; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;
            case '[': Current_statisticID = (Current_statisticID - 1 + DATA_allStatistics.length) % DATA_allStatistics.length; DATA_Viewport_Update = true; UI_BAR_d_Update = true; break;

            case ' ':

              SavedScreenShots += 1;

              recordFrame(Current_timeID, Current_layerID, Current_levelID, Current_memberID);
              break;

            case '+':
              //gridRotation += 5;
              gridSouthLon += 90;
              DATA_Viewport_Update = true;
              break;
            case '-':
              //gridRotation -= 5;
              gridSouthLon -= 90;
              DATA_Viewport_Update = true;
              break;

          }
        }
      }
    }
  }

  String getOutputFolder (int timeID, int layerID, int levelID, int memberID) {
    String s = OutputFolder;

    s += nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00] + nf(DATA_ModelRun, 2) + "Z";

    return s;
  }

  static int outputPrefixDigits = 0;

  int recorded = 0;

  void recordFrame (int timeID, int layerID, int levelID, int memberID) {
    String s = getOutputFolder(Current_timeID, Current_layerID, Current_levelID, Current_memberID) + "/";
    if (outputPrefixDigits > 0) {
      s += nf(recorded, outputPrefixDigits) + "_";
      recorded++;
    }
    s += FileStamp(Current_timeID, Current_layerID, Current_levelID, Current_memberID);

        if (automated == AUTO_BMP) s += ".bmp";
    else if (automated == AUTO_JPG) s += ".jpg";
    else if (automated == AUTO_TIF) s += ".tif";
    else if (automated == AUTO_PNG) s += ".png";
    else s += ".jpg"; // default

    println(s);
    saveFrame(s);
  }

  String FileStamp (int timeID, int layerID, int levelID, int memberID) {
    String b = nf(DATA_ModelYear, 4) + nf(DATA_ModelMonth, 2) + nf(DATA_ModelDay, 2) + "_" + DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00] + nf(DATA_ModelRun, 2) + "Z" + "_" + DATA_ParameterLevel[DATA_allLayers[layerID]][DATA_allLevels[levelID]];

    if (automated != AUTO_GIF) {
      if(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY00].equals("CanSIPS")) {
        b += "_P" + nf(timeID * DATA_ModelStep + DATA_ModelBegin, 2) + "M";
      } else {
        b += "_Fhr" + nf(timeID * DATA_ModelStep + DATA_ModelBegin, 3);
      }
    }

    if (PApplet.parseInt(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY09]) > 1) {
      if (STUDY_memberBegin == STUDY_memberEnd) {
        b += "_Mbr" + nf(Current_memberID, 2);
      }
    }
    return b;
  }

  float[][] COUNTRIES_SEGMENTS;
  String[][] COUNTRIES_INFO;
  int COUNTRIES_NUMBER = 0;
  int SEGMENTS_NUMBER = 0;

  void LOAD_COUNTRIES () {
    int MAX_COUNTRIES_NUMBER = 1100;
    int MAX_SEGMENTS_NUMBER = 26000;
    COUNTRIES_INFO = new String[MAX_COUNTRIES_NUMBER][4];
    COUNTRIES_SEGMENTS = new float[MAX_SEGMENTS_NUMBER][2];

    COUNTRIES_NUMBER = 0;
    int n_Countries = -1;
    int n_Segments = -1;
    int pre_n_Segments = 0;

    String lineSTR;
    float pre_X = 0;
    float pre_Y = 0;
    int get_first_point = 0;

    String[] FileALL = loadStrings(COUNTRY_Coordinates);
    for (int f = 1; f < FileALL.length; f += 1){ // to skip the first description line
      lineSTR = FileALL[f];

      String[] parts = split(lineSTR, ',');

      if (lineSTR.equals("{")) {
        n_Countries += 1;

        get_first_point = 1;

      }

      if (1 < parts.length) {
        if (n_Segments < MAX_SEGMENTS_NUMBER) {
          n_Segments += 1;

          COUNTRIES_SEGMENTS[n_Segments][0] = PApplet.parseFloat(parts[0]); // Longitude
          COUNTRIES_SEGMENTS[n_Segments][1] = PApplet.parseFloat(parts[1]); // Latitude

          if (get_first_point == 1){
            pre_X = COUNTRIES_SEGMENTS[n_Segments][0];
            pre_Y = COUNTRIES_SEGMENTS[n_Segments][1];

            get_first_point = 0;
          }
        }
      }

      if (lineSTR.equals("}")) {
        if (n_Segments < MAX_SEGMENTS_NUMBER) {
          n_Segments += 1;

          COUNTRIES_SEGMENTS[n_Segments][0] = pre_X;
          COUNTRIES_SEGMENTS[n_Segments][1] = pre_Y;

          COUNTRIES_INFO[n_Countries][0] = String.valueOf(pre_n_Segments); // First // ??????????
          COUNTRIES_INFO[n_Countries][1] = String.valueOf(n_Segments); // Last // ??????????

          pre_n_Segments = n_Segments;

        }
      }
    }

    COUNTRIES_NUMBER = n_Countries;
    SEGMENTS_NUMBER = n_Segments;

    println("COUNTRIES_NUMBER =", COUNTRIES_NUMBER);
    println("SEGMENTS_NUMBER =", SEGMENTS_NUMBER);
  }

  void LOAD_EARTH_IMAGES () {
    int n = EARTH_IMAGES_Filenames.length;

    EARTH_IMAGES = new PImage [n];

    EARTH_IMAGES_BoundariesX = new float [n][2];
    EARTH_IMAGES_BoundariesY = new float [n][2];

    for (int i = 0; i < EARTH_IMAGES_Filenames.length; i++) {
      String MapFilename = EARTH_IMAGES_Path + "/" + EARTH_IMAGES_Filenames[i];

      String[] Parts = split(EARTH_IMAGES_Filenames[i], '_');

      EARTH_IMAGES_BoundariesX[i][0] = -PApplet.parseFloat(Parts[1]) * 0.001f;
      EARTH_IMAGES_BoundariesY[i][0] =  PApplet.parseFloat(Parts[2]) * 0.001f;
      EARTH_IMAGES_BoundariesX[i][1] = -PApplet.parseFloat(Parts[3]) * 0.001f;
      EARTH_IMAGES_BoundariesY[i][1] =  PApplet.parseFloat(Parts[4]) * 0.001f;

      println("Loading:", MapFilename);

      EARTH_IMAGES[i] = loadImage(MapFilename);

    }
  }

  PImage EARTH_Background_Image;

  boolean EARTH_Background_Update = true;

  void SOLARCHVISION_draw_EARTH () {
    if (EARTH_Background_Update == true) {
      EARTH_Background_Image = create_EARTH_Background();

      EARTH_Background_Update = false;
    }

    image(EARTH_Background_Image, 0, 0, DATA_Viewport_Width, DATA_Viewport_Height);

  }

  int BACKGROUND_TILE_PIXELS = 5; // in pixel

  PImage create_EARTH_Background() {
    PGraphics graphic = createGraphics(PApplet.parseInt(DATA_Viewport_Width), PApplet.parseInt(DATA_Viewport_Height), P2D);

    graphic.beginDraw();

    int n = 0; // First Bitmap Choice

    float EARTH_IMAGES_ScaleX = (EARTH_IMAGES_BoundariesX[n][1] - EARTH_IMAGES_BoundariesX[n][0]) / 360.0f;
    float EARTH_IMAGES_ScaleY = (EARTH_IMAGES_BoundariesY[n][1] - EARTH_IMAGES_BoundariesY[n][0]) / 180.0f;

    float CEN_lon = 0.5f * (EARTH_IMAGES_BoundariesX[n][0] + EARTH_IMAGES_BoundariesX[n][1]);
    float CEN_lat = 0.5f * (EARTH_IMAGES_BoundariesY[n][0] + EARTH_IMAGES_BoundariesY[n][1]);

    int stp_i = BACKGROUND_TILE_PIXELS;
    int stp_j = stp_i;
    for (int i = 0; i < DATA_Viewport_Width; i += stp_i) {
      for (int j = 0; j < DATA_Viewport_Height; j += stp_j) {
        int[][] corners = {{i, j}, {i + stp_i, j}, {i + stp_i, j + stp_j}, {i, j + stp_j}};
        float[][] UV = {{0, 0}, {0, 0}, {0, 0}, {0, 0}};

        for (int k = 0; k < 4; k++)  {
          float x = (corners[k][0] - 0.5f * DATA_Viewport_Width - DATA_Viewport_CenX) / DATA_Viewport_Zoom + 0.5f * DATA_Viewport_Width;
          float y = (corners[k][1] - 0.5f * DATA_Viewport_Height - DATA_Viewport_CenY) / DATA_Viewport_Zoom + 0.5f * DATA_Viewport_Height;

          float ix = gridNx * x / (float) DATA_Viewport_Width;
          float iy = screenYToGridIy(y);

          float[] P = getLonLat(ix, iy);
          float lon = P[0];
          float lat = P[1];

          float u = ((lon - CEN_lon) / EARTH_IMAGES_ScaleX / 360.0f + 0.5f);
          float v = (-(lat - CEN_lat) / EARTH_IMAGES_ScaleY / 180.0f + 0.5f);

          if (u > 1) u %= 1;
          else if (u < 0) u = 1 - (-u % 1);

          if (v > 1) v %= 1;
          else if (v < 0) v = 1 - (-v % 1);

          UV[k][0] = u;
          UV[k][1] = v;
        }

        graphic.beginShape();
        graphic.noStroke();

        int EARTH_BitmapChoice = 0;
        for (int k = 0; k < 4; k++)  {
          float u = UV[k][0];

          // detect points close to Antimeridian
          if ((u > 0.9f) || (u < 0.1f)) { 
            // Second Bitmap Choice
            EARTH_BitmapChoice = 1;
          }
        }

        graphic.texture(EARTH_IMAGES[EARTH_BitmapChoice]);
        int w = EARTH_IMAGES[EARTH_BitmapChoice].width;
        int h = EARTH_IMAGES[EARTH_BitmapChoice].height;

        for (int k = 0; k < 4; k++)  {
          float u = UV[k][0];
          float v = UV[k][1];
          if(EARTH_BitmapChoice == 1) {
            u += 0.5f;
            u %= 1.0f;
          }
          graphic.vertex(corners[k][0], corners[k][1], w * u, h * v);
        }

        graphic.endShape(CLOSE);
      }
    }

    graphic.endDraw();

    return graphic;
  }

  // ForecastHour
  int STUDY_timeBegin = 0;
  int STUDY_timeEnd = 0; //DATA_numTimes - 1;

  // ForecastLayer
  int STUDY_layerBegin = 0;
  int STUDY_layerEnd = 0; //DATA_numLayers - 1;

  // ForecastLevel
  int STUDY_levelBegin = 0;
  int STUDY_levelEnd = 0; //DATA_numLevels - 1;

  // ForecastMember
  int STUDY_memberBegin = 0;
  int STUDY_memberEnd = DATA_numMembers - 1;

  // ForecastStatistic
  int STUDY_statisticBegin = 0;
  {
    //if (DATA_numMembers > 1) STUDY_statisticBegin = STAT_N_M50;
  }
  int STUDY_statisticEnd = STUDY_statisticBegin; //DATA_allStatistics.length - 1;

  float STUDY_X_control;
  float STUDY_Y_control;

  boolean UI_BAR_d_Update = true;

  float UI_BAR_d_tab;

  String[][] UI_BAR_d_Items = {
    {
      "ForecastLayer"
    }
    ,
    {
      "ForecastLevel"
    }
    ,
    {
      "ForecastMember"
    }
    ,
    {
      "ForecastHour"
    }

    ,
    {
      "ForecastStatistic"
    }
  };

  void SOLARCHVISION_draw_window_BAR_d () {
    ///// requires in case hot-keys pressed /////
    ////////////////////////////////////////////
    STUDY_timeBegin = Current_timeID;

    STUDY_layerBegin = Current_layerID;

    STUDY_levelBegin = Current_levelID;

    STUDY_memberBegin = Current_memberID;

    STUDY_statisticBegin = Current_statisticID;
    STUDY_statisticEnd = Current_statisticID;
    ////////////////////////////////////////////

    int SOLARCHVISION_X_clicked = mouseX;
    int SOLARCHVISION_Y_clicked = mouseY;

    if (UI_BAR_d_Update == true) {
      UI_BAR_d_Update = false;

      UI_BAR_d_tab = SOLARCHVISION_D_Pixel / PApplet.parseFloat(UI_BAR_d_Items.length);

      fill(191);
      noStroke();
      rect(0, SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel, SOLARCHVISION_W_Pixel, SOLARCHVISION_D_Pixel);

      float displayBarHeight = MessageSize;
      float displayBarWidth = SOLARCHVISION_W_Pixel;

      STUDY_X_control = 0.5f * displayBarWidth;
      STUDY_Y_control = SOLARCHVISION_A_Pixel + SOLARCHVISION_B_Pixel + SOLARCHVISION_H_Pixel + SOLARCHVISION_C_Pixel + 0.5f * UI_BAR_d_tab;

      for (int i = 0; i < UI_BAR_d_Items.length; i++) {
        float x1 = STUDY_X_control - 0.5f * displayBarWidth;
        float x2 = STUDY_X_control + 0.5f * displayBarWidth;
        float y1 = STUDY_Y_control - 0.5f * displayBarHeight;
        float y2 = STUDY_Y_control + 0.5f * displayBarHeight;

        fill(127);
        noStroke();
        rect(x1, y1, x2 - x1, y2 - y1);

        textAlign(RIGHT, CENTER);
        stroke(0);
        fill(0);
        textSize(1.25f * MessageSize);

        text(UI_BAR_d_Items[i][0] + ": ", x1, STUDY_Y_control - 0.2f * MessageSize);

        if (UI_BAR_d_Items[i][0].equals("ForecastHour")) {
          if (isInside(SOLARCHVISION_X_clicked, SOLARCHVISION_Y_clicked, x1, y1, x2, y2) == 1) {
            if (mouseButton == LEFT) {
              STUDY_timeBegin = PApplet.parseInt(roundTo(DATA_numTimes * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (mouseButton == RIGHT) {
              STUDY_timeEnd = PApplet.parseInt(roundTo(DATA_numTimes * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (Wheel_Value > 0) {
              STUDY_timeBegin += 1;
              STUDY_timeEnd += 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }
            if (Wheel_Value < 0) {
              STUDY_timeBegin -= 1;
              STUDY_timeEnd -= 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }

            if (STUDY_timeBegin > DATA_numTimes - 1) STUDY_timeBegin -= DATA_numTimes;
            if (STUDY_timeBegin < 0) STUDY_timeBegin += DATA_numTimes;

            if (STUDY_timeEnd > DATA_numTimes - 1) STUDY_timeEnd -= DATA_numTimes;
            if (STUDY_timeEnd < 0) STUDY_timeEnd += DATA_numTimes;

            Current_timeID = STUDY_timeBegin;
          }

          float x_begin = x1 + (x2 - x1) * (STUDY_timeBegin) / PApplet.parseFloat(DATA_numTimes);
          float x_end = x1 + (x2 - x1) * (STUDY_timeEnd + 1) / PApplet.parseFloat(DATA_numTimes);

          fill(0, 191, 0, 191);
          noStroke();

          if (STUDY_timeBegin <= STUDY_timeEnd) {
            rect(x_begin, y1, x_end - x_begin, y2 - y1);
          }
          else {
            rect(x1, y1, x_end - x1, y2 - y1);
            rect(x_begin, y1, x2 - x_begin, y2 - y1);
          }

          textAlign(CENTER, CENTER);
          stroke(0);
          fill(0);
          textSize(1.25f * MessageSize);

          for (int j = 0; j < DATA_numTimes; j += 1) {
            String txt = nf(j * DATA_ModelStep + DATA_ModelBegin, 0) + ":00";
            text(txt, x1 + (x2 - x1) * (j + 0.5f) / PApplet.parseFloat(DATA_numTimes), STUDY_Y_control - 0.2f * MessageSize);
          }
        }

        if (UI_BAR_d_Items[i][0].equals("ForecastMember")) {
          if (isInside(SOLARCHVISION_X_clicked, SOLARCHVISION_Y_clicked, x1, y1, x2, y2) == 1) {
            if (mouseButton == LEFT) {
              STUDY_memberBegin = PApplet.parseInt(roundTo(DATA_numMembers * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (mouseButton == RIGHT) {
              STUDY_memberEnd = PApplet.parseInt(roundTo(DATA_numMembers * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (Wheel_Value > 0) {
              STUDY_memberBegin += 1;
              STUDY_memberEnd += 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }
            if (Wheel_Value < 0) {
              STUDY_memberBegin -= 1;
              STUDY_memberEnd -= 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }

            if (STUDY_memberBegin > DATA_numMembers - 1) STUDY_memberBegin -= DATA_numMembers;
            if (STUDY_memberBegin < 0) STUDY_memberBegin += DATA_numMembers;

            if (STUDY_memberEnd > DATA_numMembers - 1) STUDY_memberEnd -= DATA_numMembers;
            if (STUDY_memberEnd < 0) STUDY_memberEnd += DATA_numMembers;

            Current_memberID = STUDY_memberBegin;
          }

          float x_begin = x1 + (x2 - x1) * (STUDY_memberBegin) / PApplet.parseFloat(DATA_numMembers);
          float x_end = x1 + (x2 - x1) * (STUDY_memberEnd + 1) / PApplet.parseFloat(DATA_numMembers);

          fill(0, 191, 0, 191);
          noStroke();

          if (STUDY_memberBegin <= STUDY_memberEnd) {
            rect(x_begin, y1, x_end - x_begin, y2 - y1);
          }
          else {
            rect(x1, y1, x_end - x1, y2 - y1);
            rect(x_begin, y1, x2 - x_begin, y2 - y1);
          }

          textAlign(CENTER, CENTER);
          stroke(0);
          fill(0);
          textSize(1.25f * MessageSize);

          for (int j = 0; j < DATA_numMembers; j += 1) {
            String txt = nf(j, 0);
            text(txt, x1 + (x2 - x1) * (j + 0.5f) / PApplet.parseFloat(DATA_numMembers), STUDY_Y_control - 0.2f * MessageSize);
          }
        }

        if (UI_BAR_d_Items[i][0].equals("ForecastLevel")) {
          if (isInside(SOLARCHVISION_X_clicked, SOLARCHVISION_Y_clicked, x1, y1, x2, y2) == 1) {
            if (mouseButton == LEFT) {
              STUDY_levelBegin = PApplet.parseInt(roundTo(DATA_numLevels * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (mouseButton == RIGHT) {
              STUDY_levelEnd = PApplet.parseInt(roundTo(DATA_numLevels * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (Wheel_Value > 0) {
              STUDY_levelBegin += 1;
              STUDY_levelEnd += 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }
            if (Wheel_Value < 0) {
              STUDY_levelBegin -= 1;
              STUDY_levelEnd -= 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }

            if (STUDY_levelBegin > DATA_numLevels - 1) STUDY_levelBegin -= DATA_numLevels;
            if (STUDY_levelBegin < 0) STUDY_levelBegin += DATA_numLevels;

            if (STUDY_levelEnd > DATA_numLevels - 1) STUDY_levelEnd -= DATA_numLevels;
            if (STUDY_levelEnd < 0) STUDY_levelEnd += DATA_numLevels;

            Current_levelID = STUDY_levelBegin;

          }

          float x_begin = x1 + (x2 - x1) * (STUDY_levelBegin) / PApplet.parseFloat(DATA_numLevels);
          float x_end = x1 + (x2 - x1) * (STUDY_levelEnd + 1) / PApplet.parseFloat(DATA_numLevels);

          fill(0, 191, 0, 191);
          noStroke();

          if (STUDY_levelBegin <= STUDY_levelEnd) {
            rect(x_begin, y1, x_end - x_begin, y2 - y1);
          }
          else {
            rect(x1, y1, x_end - x1, y2 - y1);
            rect(x_begin, y1, x2 - x_begin, y2 - y1);
          }

          textAlign(CENTER, CENTER);
          stroke(0);
          fill(0);
          textSize(1.25f * MessageSize);

          for (int j = 0; j < DATA_numLevels; j += 1) {
            String txt = "Level " + nf(j, 0);
            text(txt, x1 + (x2 - x1) * (j + 0.5f) / PApplet.parseFloat(DATA_numLevels), STUDY_Y_control - 0.2f * MessageSize);
          }
        }

        if (UI_BAR_d_Items[i][0].equals("ForecastLayer")) {
          if (isInside(SOLARCHVISION_X_clicked, SOLARCHVISION_Y_clicked, x1, y1, x2, y2) == 1) {
            if (mouseButton == LEFT) {
              STUDY_layerBegin = PApplet.parseInt(roundTo(DATA_numLayers * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (mouseButton == RIGHT) {
              STUDY_layerEnd = PApplet.parseInt(roundTo(DATA_numLayers * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (Wheel_Value > 0) {
              STUDY_layerBegin += 1;
              STUDY_layerEnd += 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }
            if (Wheel_Value < 0) {
              STUDY_layerBegin -= 1;
              STUDY_layerEnd -= 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }

            if (STUDY_layerBegin > DATA_numLayers - 1) STUDY_layerBegin -= DATA_numLayers;
            if (STUDY_layerBegin < 0) STUDY_layerBegin += DATA_numLayers;

            if (STUDY_layerEnd > DATA_numLayers - 1) STUDY_layerEnd -= DATA_numLayers;
            if (STUDY_layerEnd < 0) STUDY_layerEnd += DATA_numLayers;

            Current_layerID = STUDY_layerBegin;
            STUDY_layerEnd = STUDY_layerBegin; // <<<<<<<<<<<<<<<<<< force it to only use one!
          }

          float x_begin = x1 + (x2 - x1) * (STUDY_layerBegin) / PApplet.parseFloat(DATA_numLayers);
          float x_end = x1 + (x2 - x1) * (STUDY_layerEnd + 1) / PApplet.parseFloat(DATA_numLayers);

          fill(0, 191, 0, 191);
          noStroke();

          if (STUDY_layerBegin <= STUDY_layerEnd) {
            rect(x_begin, y1, x_end - x_begin, y2 - y1);
          }
          else {
            rect(x1, y1, x_end - x1, y2 - y1);
            rect(x_begin, y1, x2 - x_begin, y2 - y1);
          }

          textAlign(CENTER, CENTER);
          stroke(0);
          fill(0);
          textSize(1.25f * MessageSize);

          for (int j = 0; j < DATA_numLayers; j += 1) {
            String txt = DATA_ParameterLevel[DATA_allLayers[j]][DATA_allLevels[Current_levelID]];
            text(txt, x1 + (x2 - x1) * (j + 0.5f) / PApplet.parseFloat(DATA_numLayers), STUDY_Y_control - 0.2f * MessageSize);
          }
        }

        if (UI_BAR_d_Items[i][0].equals("ForecastStatistic")) {
          if (isInside(SOLARCHVISION_X_clicked, SOLARCHVISION_Y_clicked, x1, y1, x2, y2) == 1) {
            if (mouseButton == LEFT) {
              STUDY_statisticBegin = PApplet.parseInt(roundTo(DATA_allStatistics.length * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (mouseButton == RIGHT) {
              STUDY_statisticEnd = PApplet.parseInt(roundTo(DATA_allStatistics.length * (SOLARCHVISION_X_clicked - x1) / (x2 - x1) - 0.5f, 1));

              DATA_Viewport_Update = true;
            }

            if (Wheel_Value > 0) {
              STUDY_statisticBegin += 1;
              STUDY_statisticEnd += 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }
            if (Wheel_Value < 0) {
              STUDY_statisticBegin -= 1;
              STUDY_statisticEnd -= 1;

              DATA_Viewport_Update = true;
              Wheel_Value = 0;
            }

            if (STUDY_statisticBegin > DATA_allStatistics.length - 1) STUDY_statisticBegin -= DATA_allStatistics.length;
            if (STUDY_statisticBegin < 0) STUDY_statisticBegin += DATA_allStatistics.length;

            if (STUDY_statisticEnd > DATA_allStatistics.length - 1) STUDY_statisticEnd -= DATA_allStatistics.length;
            if (STUDY_statisticEnd < 0) STUDY_statisticEnd += DATA_allStatistics.length;

            Current_statisticID = STUDY_statisticBegin;
            STUDY_statisticEnd = STUDY_statisticBegin; // <<<<<<<<<<<<<<<<<< force it to only use one!

          }

          float x_begin = x1 + (x2 - x1) * (STUDY_statisticBegin) / PApplet.parseFloat(DATA_allStatistics.length);
          float x_end = x1 + (x2 - x1) * (STUDY_statisticEnd + 1) / PApplet.parseFloat(DATA_allStatistics.length);

          fill(0, 191, 0, 191);
          noStroke();

          if (STUDY_statisticBegin <= STUDY_statisticEnd) {
            rect(x_begin, y1, x_end - x_begin, y2 - y1);
          }
          else {
            rect(x1, y1, x_end - x1, y2 - y1);
            rect(x_begin, y1, x2 - x_begin, y2 - y1);
          }

          textAlign(CENTER, CENTER);
          stroke(0);
          fill(0);
          textSize(1.25f * MessageSize);

          for (int j = 0; j < DATA_allStatistics.length; j += 1) {
            String txt = STAT_N_Title[DATA_allStatistics[j]];
            text(txt, x1 + (x2 - x1) * (j + 0.5f) / PApplet.parseFloat(DATA_allStatistics.length), STUDY_Y_control - 0.2f * MessageSize);
          }
        }

        STUDY_Y_control += UI_BAR_d_tab;
      }

      SOLARCHVISION_X_clicked = -1;
      SOLARCHVISION_Y_clicked = -1;
    }
  }

  float[] SOLARCHVISION_NORMAL (float[] _values) {
    float[] weight_array = {
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    };
    float[] return_array = {
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    };

    int NV = 0; // the number of values without counting undefined values
    float _weight = 0;

    _values = sort(_values);
    for (int i = 0; i < _values.length; i += 1) {
      if (is_undefined_FLOAT(_values[i]) == false) NV += 1;
    }

    if (NV > 0) {
      for (int i = 0; i < NV; i += 1) {
        if (is_undefined_FLOAT(_values[i]) == false) {
          _weight = 1;
          weight_array[STAT_N_Ave] += _weight;
          return_array[STAT_N_Ave] += _values[i];

          _weight = (0.5f * (NV + 1)) - abs((0.5f * (NV + 1)) - (i + 1));
          weight_array[STAT_N_Middle] += _weight;
          return_array[STAT_N_Middle] += _values[i] * _weight;

          _weight = (i + 1);
          weight_array[STAT_N_MidHigh] += _weight;
          return_array[STAT_N_MidHigh] += _values[i] * _weight;

          _weight = (NV + 1 - i);
          weight_array[STAT_N_MidLow] += _weight;
          return_array[STAT_N_MidLow] += _values[i] * _weight;
        }
      }

      return_array[STAT_N_Ave] /= weight_array[STAT_N_Ave];
      return_array[STAT_N_Middle] /= weight_array[STAT_N_Middle];
      return_array[STAT_N_MidHigh] /= weight_array[STAT_N_MidHigh];
      return_array[STAT_N_MidLow] /= weight_array[STAT_N_MidLow];

      return_array[STAT_N_Max] = _values[(NV - 1)];
      return_array[STAT_N_Min] = _values[0];

      if (abs(return_array[STAT_N_Min] - return_array[STAT_N_Middle]) > abs(return_array[STAT_N_Max] - return_array[STAT_N_Middle])) {
        return_array[STAT_N_SpecialMention] = return_array[STAT_N_Min];
      }
      else {
        return_array[STAT_N_SpecialMention] = return_array[STAT_N_Max];
      }

      if ((NV % 2) == 1) {
        return_array[STAT_N_M50] = _values[(floor(NV / 2))];
      } else {
        return_array[STAT_N_M50] = 0.5f * (_values[(floor(NV / 2))] + _values[(floor(NV / 2) - 1)]);
      }

      int q;

      q = PApplet.parseInt(roundTo((NV * 0.75f), 1));
      if (q > NV - 1) q = NV - 1;
      return_array[STAT_N_M75] = _values[q];

      q = PApplet.parseInt(roundTo((NV * 0.25f), 1));
      if (q < 0) q = 0;
      return_array[STAT_N_M25] = _values[q];
    } else {
      for (int i = 0; i < return_array.length; i += 1) {
        return_array[i] = FLOAT_undefined;
      }
    }

    return return_array;
  }

  boolean isAccumulativeLayer (int layerID) {
    if ((DATA_allLayers[layerID] == LAYER_precipitation) ||
        (DATA_allLayers[layerID] == LAYER_rain) ||
        (DATA_allLayers[layerID] == LAYER_freezingrain) ||
        (DATA_allLayers[layerID] == LAYER_icepellets) ||
        (DATA_allLayers[layerID] == LAYER_snow)) {
      return true;
    }

    if (DATA_allDomains[Current_domainID][DOMAIN_PROPERTY02].equals("CMC")) {
      if ((DATA_allLayers[layerID] == LAYER_solardownshort) ||
          (DATA_allLayers[layerID] == LAYER_solardownlong) ||
          (DATA_allLayers[layerID] == LAYER_solarcomingshort) ||
          (DATA_allLayers[layerID] == LAYER_solarabsrbdshort) ||
          (DATA_allLayers[layerID] == LAYER_solarabsrbdlong)) {
        return true;
      }
    }

    return false;

  }

  int U_NUMx2 (int m2, int m1) {
  return ((m2 << 8) + m1);
  }

  int S_NUMx2 (int m2, int m1) {
  long v = 0;

  if (m2 < 128) {
    v = (m2 << 8) + m1;
  }
  else {
    m2 -= 128;
    v = (m2 << 8) + m1;
    v *= -1;
  }

  return (int) v;
  }

  int U_NUMx4 (int m4, int m3, int m2, int m1) {
  return ((m4 << 24) + (m3 << 16) + (m2 << 8) + m1);
  }

  int S_NUMx4 (int m4, int m3, int m2, int m1) {
  long v = 0;

  if (m4 < 128) {
    v = ((m4 << 24) + (m3 << 16) + (m2 << 8) + m1);
  }
  else {
    m4 -= 128;
    v = ((m4 << 24) + (m3 << 16) + (m2 << 8) + m1);
    v *= -1;
  }

  return (int) v;
  }

  long U_NUMx8 (int m8, int m7, int m6, int m5, int m4, int m3, int m2, int m1) {
  return ((long) (m8 << 56) + (m7 << 48) + (m6 << 40) + (m5 << 32) + (m4 << 24) + (m3 << 16) + (m2 << 8) + m1);
  }

  int U_NUMxI (int[] m) { // note: follows reverse rule as this: int m[0], int m[1], int m[2] ...

  // _println(m);

  long v = 0;

  for (int i = 0; i < m.length; i++) {
    v += m[i] << (m.length - 1 - i);
  }

  // _println(v);

  return (int) v;
  }

  int S_NUMxI (int[] m) { // note: follows reverse rule as this: int m[0], int m[1], int m[2] ...

  // _println(m);

  long v = 0;
  int v_sign = 1;

  if (m[0] < 1) {
    v += m[0] << (m.length - 1);
  }
  else {
    v += (m[0] - 1) << (m.length - 1);
    v_sign = -1;
  }

  for (int i = 1; i < m.length; i++) {
    v += m[i] << (m.length - 1 - i);
  }

  v *= v_sign;

  // _println(v);

  return (int) v;
  }

  int getNthBit (Byte valByte, int posBit) {
    int valInt = valByte >> (8 - (posBit + 1)) & 0x0001;

    return valInt;

  }

  String IntToBinary32 (int n) {
    String s1 = Integer.toBinaryString(n);

    String s2 = "";
    for (int i = 0; i < 32 - s1.length(); i++) {
      s2 += "0";
    }
    for (int i = 0; i < s1.length(); i++) {
      s2 += s1.substring(i, i + 1);
    }

    return s2;
  }

  float IEEE32 (String s) {
    float v_sign = pow(-1, Integer.parseInt(s.substring(0, 1), 2));
    // _println("v_sign", v_sign);

    float v_exponent = Integer.parseInt(s.substring(1, 9), 2) - 127;
    // _println("v_exponent", v_exponent);

    float v_fraction = 0;
    for (int i = 0; i < 23; i++) {
      int q = Integer.parseInt(s.substring(9 + i, 10 + i), 2);
      v_fraction += q * pow(2, -(i + 1));
    }
    v_fraction += 1;
    // _println("v_fraction", v_fraction);

    return v_sign * v_fraction * pow(2, v_exponent);

  }

  int gridTypeOfProjection = 0;

  int gridNx = 0;
  int gridNy = 0;

  float gridLa1 = -90;
  float gridLo1 = -180;
  float gridLa2 = 90;
  float gridLo2 = 180;

  float gridLaD = 0;
  float gridLoV = 0;
  float gridDx = 1;
  float gridDy = 1;

  float gridFirstLatIn = 0;
  float gridSecondLatIn = 0;
  float gridSouthLat = 0;
  float gridSouthLon = 0;
  float gridRotation = 0;

  int gridPCF = 0;

  // Section 3 "Resolution and component flags" byte for the most recently decoded
  // message. Bit 5 (0-indexed from the left, i.e. Flag_BitNumbers.substring(4,5))
  // tells us whether the decoded u/v wind components are already earth-relative
  // ("0": relative to easterly/northerly directions) or still grid-relative
  // ("1": relative to the grid's own x/y axes, which only line up with true
  // east/north when TypeOfProjection == 0, plain lat-lon). We read this per
  // message rather than assuming it from the domain name, since the empirical
  // GEPS/HRDPS checks showed the domain name is not a reliable predictor.
  int gridResolutionAndComponentFlags = 0;

  int gridScanX = 0;
  int gridScanY = 0;

  // Raw Section 3 "Scanning mode" byte (before it's reduced to the derived
  // gridScanX/gridScanY 0/1 bits) and the Section 5 "Data representation
  // template number" (0/2/3 = simple/complex packing, 40 = JPEG2000,
  // 41 = PNG, 42 = CCSDS) for the most recently decoded message. Logged
  // alongside the wind diagnostic because the x-axis scan-direction
  // row-reversal that normalizes decoded values onto a canonical
  // west-to-east ix ordering (see the ScanningMode handling right before
  // DataValues gets populated) only runs inside the simple/complex-packing
  // (0/2/3) branch - the JPEG2000/PNG/CCSDS branches (40/41/42) never
  // apply it. If a domain uses one of those templates with a non-default
  // scan mode, its decoded grid could be mirrored or row-order-flipped
  // relative to what getLonLat (and the La1/Lo1/La2/Lo2 interpolation for
  // plain lat-lon grids) assumes, without ever being caught by the
  // u/v-rotation fix, which only corrects wind-vector frame, not grid
  // indexing. Read per message, never assumed from the domain name.
  int gridScanningModeRaw = 0;
  int gridDataRepresentationTemplateNumber = 0;

  int[][][][] gridYear = new int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];
  int[][][][] gridMonth = new int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];
  int[][][][] gridDay = new int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];
  int[][][][] gridHour = new int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];
  int[][][][] gridMinute = new int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];
  int[][][][] gridSecond = new int[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];

  float[][][][] gridForecastConvertedTime = new float[DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];

  String[][][][] allDataTitles = new String [DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];

  // Real ensemble member id, read out of each GRIB2 message's own Section 4
  // Template 4.1 "Perturbation number" octet (see GRIB2CLASS.PerturbationNumber
  // / readGrib2Members). -1 means it wasn't parsed (not an ensemble template,
  // or the message was read from a non-GRIB2 source such as a cached .txt
  // grid) - the XML export falls back to the member loop index in that case.
  int[][][][] allDataMembers = new int [DATA_numTimes][DATA_numLayers][DATA_numLevels][DATA_numMembers];

  String[][] allParameterNamesAndUnits = new String [DATA_numLayers][DATA_numLevels];

  // Raw GRIB2 identity codes behind each layer/level slot's decoded
  // values, retained for the XML point-sample export (not otherwise
  // read anywhere - allParameterNamesAndUnits above is the existing,
  // human-readable sibling of these). Composite "param" id for a
  // slot is "discipline|category|paramNumber|surfaceType".
  int[][] allParameterDiscipline   = new int [DATA_numLayers][DATA_numLevels];
  int[][] allParameterCategory     = new int [DATA_numLayers][DATA_numLevels];
  int[][] allParameterNumber       = new int [DATA_numLayers][DATA_numLevels];
  int[][] allParameterSurfaceType  = new int [DATA_numLayers][DATA_numLevels];

  // Consecutive forecast-hour fetch failures for each (layer, level)
  // pair, used only for optional ("layers+=?name") layers - once a
  // pair hits DATA_OptionalGiveup in a row, DOWNLOAD_DATA_GRID stops
  // attempting it for the rest of this run (search
  // DATA_consecutiveFailures in DOWNLOAD_DATA_GRID). Reset to 0 for
  // every slot each time this object is (re)built, i.e. once per
  // domain run, same lifetime as allParameterNamesAndUnits above.
  // Added 2026-12-06.
  int[][] DATA_consecutiveFailures = new int [DATA_numLayers][DATA_numLevels];

  class GRIB2CLASS {
    String ParameterNameAndUnit;
    String[] DataTitles;
    float[][] DataValues = new float[0][0];
    boolean DataAllocated = false;

    int DisciplineOfProcessedData = 0;
    long LengthOfMessage = 0;
    int IdentificationOfCentre = 0;
    int IdentificationOfSubCentre = 0;
    int MasterTablesVersionNumber = 0;
    int LocalTablesVersionNumber = 0;
    int SignificanceOfReferenceTime = 0;
    int Year;
    int Month;
    int Day;
    int Hour;
    int Minute;
    int Second;
    int ProductionStatusOfData = 0;
    int TypeOfData = 0;

    int TypeOfProjection = 0;

    int Np = 0;
    int Nx = 0;
    int Ny = 0;

    int ResolutionAndComponentFlags = 0;

    float La1 = -90;
    float Lo1 = -180;
    float La2 = 90;
    float Lo2 = 180;

    float LaD = 0;
    float LoV = 0;
    float Dx = 1;
    float Dy = 1;

    float FirstLatIn = 0;
    float SecondLatIn = 0;
    float SouthLat = 0;
    float SouthLon = 0;
    float Rotation = 0;

    int PCF = 0;

    int ScanX = 0;
    int ScanY = 0;

    String Flag_BitNumbers = "00000000";
    int ScanningMode = 0;
    String Mode_BitNumbers = "00000000";

    int NumberOfCoordinateValuesAfterTemplate = 0;
    int ProductDefinitionTemplateNumber = 0;
    int CategoryOfParametersByProductDiscipline = 0;
    int ParameterNumberByProductDisciplineAndParameterCategory = 0;
    int IndicatorOfUnitOfTimeRange = 0;
    int ForecastTimeInDefinedUnits = 0;

    float ForecastConvertedTime;

    int TypeOfFirstFixedSurface = 0;
    int NumberOfDataPoints = 0;
    int DataRepresentationTemplateNumber = 0;

    // Real ensemble member identifier read straight out of GRIB2 Section 4,
    // Product Definition Template 4.1 ("Individual ensemble forecast, control
    // and perturbed"), which GEPS/REPS use. Per the WMO GRIB2 spec, Template
    // 4.1 is Template 4.0's fields (through the second fixed surface, ending
    // at the file's own octet 34) plus 3 extra octets: Type of ensemble
    // forecast (35), Perturbation number (36), Number of forecasts in the
    // ensemble (37). -1 means "not parsed" (not Template 4.1, or the section
    // was too short to contain those octets) so callers can fall back to the
    // file-order loop counter.
    int PerturbationNumber = -1;
    int[] DataPerturbationNumbers;

    float ReferenceValue;
    int BinaryScaleFactor;
    int DecimalScaleFactor;
    int NumberOfBitsUsedForEachPackedValue;
    int TypeOfOriginalFieldValues;

    int[] NullBitmapFlags;

    byte[] fileBytes;
    int nPointer;

    void printMore (int startN, int displayMORE) {
      for (int i = 0; i < displayMORE; i++) {
        cout(fileBytes[startN + i]);
      }
      _println();

      for (int i = 0; i < displayMORE; i++) {
        _print("(" + hex(fileBytes[startN + i], 2) + ")");
      }
      _println();

      for (int i = 0; i < displayMORE; i++) {
        _print("[" + fileBytes[startN + i] + "]");
      }
      _println();
    }

    int[] getGrib2Section (int SectionNumber) {
      _println("-----------------------------");

      _print("Section:\t");
      _println(SectionNumber);

      int nFirstBytes = 6;
      if (SectionNumber == 8) nFirstBytes = 4;

      int[] SectionNumbers = new int[nFirstBytes];
      SectionNumbers[0] = 0;

      for (int j = 1; j < nFirstBytes; j += 1) {
        int c = fileBytes[nPointer + j];
        if (c < 0) c += 256;

        SectionNumbers[j] = c;

        cout(c);
      }
      _println();

      int lengthOfSection = -1;
      if (SectionNumber == 0) lengthOfSection = 16;
      else if (SectionNumber == 8) lengthOfSection = 4;
      else lengthOfSection = U_NUMx4(SectionNumbers[1], SectionNumbers[2], SectionNumbers[3], SectionNumbers[4]);

      int new_SectionNumber = -1;
      if (SectionNumber == 0) new_SectionNumber = 0;
      else if (SectionNumber == 8) new_SectionNumber = 8;
      else new_SectionNumber = SectionNumbers[5];

      if (new_SectionNumber == SectionNumber) {
        SectionNumbers = new int[1 + lengthOfSection];
        SectionNumbers[0] = 0;

        for (int j = 1; j <= lengthOfSection; j += 1) {
          int c = fileBytes[nPointer + j];
          if (c < 0) c += 256;

          SectionNumbers[j] = c;

          cout(c);

        }
        _println();
      }
      else {
        _println();
        _println("Not available section", SectionNumber);

        lengthOfSection = 0;

        SectionNumbers = new int[1];
        SectionNumbers[0] = 0;
      }

      for (int j = 1; j < SectionNumbers.length; j += 1) {
        // _print("(" + SectionNumbers[j] +  ")");
        // _print("(" + hex(SectionNumbers[j], 2) +  ")");
      }
      // _println();

      _print("Length of section:\t");
      _println(lengthOfSection);

      nPointer += lengthOfSection;

      return SectionNumbers;
    }

    void readGrib2Members (int numberOfMembers) {
      final int GridDEF_NumberOfDataPoints = 7;
      final int GridDEF_NumberOfPointsAlongTheXaxis = 31;
      final int GridDEF_NumberOfPointsAlongTheYaxis = 35;

      final int GridDEF_LatLon_LatitudeOfFirstGridPoint = 47;
      final int GridDEF_LatLon_LongitudeOfFirstGridPoint = 51;
      final int GridDEF_LatLon_ResolutionAndComponentFlags = 55;
      final int GridDEF_LatLon_LatitudeOfLastGridPoint = 56;
      final int GridDEF_LatLon_LongitudeOfLastGridPoint = 60;
      // for Rotated latitude/longitude :
      final int GridDEF_LatLon_SouthPoleLatitude = 73;
      final int GridDEF_LatLon_SouthPoleLongitude = 77;
      final int GridDEF_LatLon_RotationOfProjection = 81;

      final int GridDEF_Polar_LatitudeOfFirstGridPoint = 39;
      final int GridDEF_Polar_LongitudeOfFirstGridPoint = 43;
      final int GridDEF_Polar_ResolutionAndComponentFlags = 47;
      final int GridDEF_Polar_DeclinationOfTheGrid = 48;
      final int GridDEF_Polar_OrientationOfTheGrid = 52;
      final int GridDEF_Polar_XDirectionGridLength = 56;
      final int GridDEF_Polar_YDirectionGridLength = 60;
      final int GridDEF_Polar_ProjectionCenterFlag = 64;

      final int GridDEF_Lambert_LatitudeOfFirstGridPoint = 39;
      final int GridDEF_Lambert_LongitudeOfFirstGridPoint = 43;
      final int GridDEF_Lambert_ResolutionAndComponentFlags = 47;
      final int GridDEF_Lambert_DeclinationOfTheGrid = 48;
      final int GridDEF_Lambert_OrientationOfTheGrid = 52;
      final int GridDEF_Lambert_XDirectionGridLength = 56;
      final int GridDEF_Lambert_YDirectionGridLength = 60;
      final int GridDEF_Lambert_ProjectionCenterFlag = 64;
      final int GridDEF_Lambert_1stLatitudeIn = 66;
      final int GridDEF_Lambert_2ndLatitudeIn = 70;
      final int GridDEF_Lambert_SouthPoleLatitude = 74;
      final int GridDEF_Lambert_SouthPoleLongitude = 78;

      int GridDEF_ScanningMode = 72;

      int ComplexPacking_GroupSplittingMethodUsed = 0;
      int ComplexPacking_MissingValueManagementUsed = 0;
      float ComplexPacking_PrimaryMissingValueSubstitute = 0;
      float ComplexPacking_SecondaryMissingValueSubstitute = 0;
      int ComplexPacking_NumberOfGroupsOfDataValues = 0;
      int ComplexPacking_ReferenceForGroupWidths = 0;
      int ComplexPacking_NumberOfBitsUsedForGroupWidths = 0;
      int ComplexPacking_ReferenceForGroupLengths = 0;
      int ComplexPacking_LengthIncrementForTheGroupLengths = 0;
      int ComplexPacking_TrueLengthOfLastGroup = 0;
      int ComplexPacking_NumberOfBitsUsedForTheScaledGroupLengths = 0;
      int ComplexPacking_OrderOfSpatialDifferencing = 0;
      int ComplexPacking_NumberOfExtraOctetsRequiredInDataSection = 0;

      int Bitmap_Indicator = 0;
      int Bitmap_beginPointer = 0;
      int Bitmap_endPointer = 0;
      int Bitmap_FileLength = 0;
      String Bitmap_FileName = "";

      int JPEG2000_TypeOfCompression = 0;
      int JPEG2000_TargetCompressionRatio = 0;

      int CCSDS_CompressionOptionsMask = 0;
      int CCSDS_BlockSize = 0;
      int CCSDS_ReferenceSampleInterval = 0;

      nPointer = -1;

      for (int memberID = 0; memberID < numberOfMembers; memberID += 1) {
        int[] SectionNumbers = getGrib2Section(0); // Section 0: Indicator Section

        if (SectionNumbers.length > 1) {
          _print("Discipline of processed data:\t");
          this.DisciplineOfProcessedData = SectionNumbers[7];
          switch (this.DisciplineOfProcessedData) {
            case 0: _println("Meteorological products"); break;
            case 1: _println("Hydrological products"); break;
            case 2: _println("Land surface products"); break;
            case 3: _println("Space products"); break;
            case 4: _println("Space Weather Products "); break;
            case 10: _println("Oceanographic products"); break;
            case 255: _println("Missing"); break;
            default : _println(this.DisciplineOfProcessedData); break;
          }

          _print("Length of message:\t");
          this.LengthOfMessage = U_NUMx8(SectionNumbers[9], SectionNumbers[10], SectionNumbers[11], SectionNumbers[12], SectionNumbers[13], SectionNumbers[14], SectionNumbers[15], SectionNumbers[16]);
          _println(this.LengthOfMessage);
        }

        SectionNumbers = getGrib2Section(1); // Section 1: Identification Section

        if (SectionNumbers.length > 1) {
          _print("Identification of originating/generating centre: ");
          this.IdentificationOfCentre = U_NUMx2(SectionNumbers[6], SectionNumbers[7]);
          switch (this.IdentificationOfCentre) {
            case 0: dataCentre = "WMO Secretariat"; break;
            case 1: dataCentre = "Melbourne"; break;
            case 2: dataCentre = "Melbourne"; break;
            case 3: dataCentre = "Melbourne"; break;
            case 4: dataCentre = "Moscow"; break;
            case 5: dataCentre = "Moscow"; break;
            case 6: dataCentre = "Moscow"; break;
            case 7: dataCentre = "US National Weather Service - National Centres for Environmental Prediction (NCEP)"; break;
            case 8: dataCentre = "US National Weather Service Telecommunications Gateway (NWSTG)"; break;
            case 9: dataCentre = "US National Weather Service - Other"; break;
            case 10: dataCentre = "Cairo (RSMC)"; break;
            case 11: dataCentre = "Cairo (RSMC)"; break;
            case 12: dataCentre = "Dakar (RSMC)"; break;
            case 13: dataCentre = "Dakar (RSMC)"; break;
            case 14: dataCentre = "Nairobi (RSMC)"; break;
            case 15: dataCentre = "Nairobi (RSMC)"; break;
            case 16: dataCentre = "Casablanca (RSMC)"; break;
            case 17: dataCentre = "Tunis (RSMC)"; break;
            case 18: dataCentre = "Tunis-Casablanca (RSMC)"; break;
            case 19: dataCentre = "Tunis-Casablanca (RSMC)"; break;
            case 20: dataCentre = "Las Palmas"; break;
            case 21: dataCentre = "Algiers (RSMC)"; break;
            case 22: dataCentre = "ACMAD"; break;
            case 23: dataCentre = "Mozambique (NMC)"; break;
            case 24: dataCentre = "Pretoria (RSMC)"; break;
            case 25: dataCentre = "La Réunion (RSMC)"; break;
            case 26: dataCentre = "Khabarovsk (RSMC)"; break;
            case 27: dataCentre = "Khabarovsk (RSMC)"; break;
            case 28: dataCentre = "New Delhi (RSMC)"; break;
            case 29: dataCentre = "New Delhi (RSMC)"; break;
            case 30: dataCentre = "Novosibirsk (RSMC)"; break;
            case 31: dataCentre = "Novosibirsk (RSMC)"; break;
            case 32: dataCentre = "Tashkent (RSMC)"; break;
            case 33: dataCentre = "Jeddah (RSMC)"; break;
            case 34: dataCentre = "Tokyo (RSMC), Japan Meteorological Agency"; break;
            case 35: dataCentre = "Tokyo (RSMC), Japan Meteorological Agency"; break;
            case 36: dataCentre = "Bangkok"; break;
            case 37: dataCentre = "Ulaanbaatar"; break;
            case 38: dataCentre = "Beijing (RSMC)"; break;
            case 39: dataCentre = "Beijing (RSMC)"; break;
            case 40: dataCentre = "Seoul"; break;
            case 41: dataCentre = "Buenos Aires (RSMC)"; break;
            case 42: dataCentre = "Buenos Aires (RSMC)"; break;
            case 43: dataCentre = "Brasilia (RSMC)"; break;
            case 44: dataCentre = "Brasilia (RSMC)"; break;
            case 45: dataCentre = "Santiago"; break;
            case 46: dataCentre = "Brazilian Space Agency - INPE"; break;
            case 47: dataCentre = "Colombia (NMC)"; break;
            case 48: dataCentre = "Ecuador (NMC)"; break;
            case 49: dataCentre = "Peru (NMC)"; break;
            case 50: dataCentre = "Venezuela (Bolivarian Republic of) (NMC)"; break;
            case 51: dataCentre = "Miami (RSMC)"; break;
            case 52: dataCentre = "Miami (RSMC), National Hurricane Center"; break;
            case 53: dataCentre = "MSC Monitoring"; break;
            case 54: dataCentre = "Montreal (RSMC)"; break;
            case 55: dataCentre = "San Francisco"; break;
            case 56: dataCentre = "ARINC Center"; break;
            case 57: dataCentre = "US Air Force - Air Force Global Weather Center"; break;
            case 58: dataCentre = "Fleet Numerical Meteorology and Oceanography Center, Monterey, CA, United States"; break;
            case 59: dataCentre = "The NOAA Forecast Systems Laboratory, Boulder, CO, United States"; break;
            case 60: dataCentre = "United States National Center for Atmospheric Research (NCAR)"; break;
            case 61: dataCentre = "Service ARGOS - Landover"; break;
            case 62: dataCentre = "US Naval Oceanographic Office"; break;
            case 63: dataCentre = "International Research Institute for Climate and Society (IRI)"; break;
            case 64: dataCentre = "Honolulu (RSMC)"; break;
            case 65: dataCentre = "Darwin (RSMC)"; break;
            case 66: dataCentre = "Darwin (RSMC)"; break;
            case 67: dataCentre = "Melbourne (RSMC)"; break;
            case 69: dataCentre = "Wellington (RSMC)"; break;
            case 70: dataCentre = "Wellington (RSMC)"; break;
            case 71: dataCentre = "Nadi (RSMC)"; break;
            case 72: dataCentre = "Singapore"; break;
            case 73: dataCentre = "Malaysia (NMC)"; break;
            case 74: dataCentre = "UK Meteorological Office - Exeter (RSMC)"; break;
            case 75: dataCentre = "UK Meteorological Office - Exeter (RSMC)"; break;
            case 76: dataCentre = "Moscow (RSMC)"; break;
            case 78: dataCentre = "Offenbach (RSMC)"; break;
            case 79: dataCentre = "Offenbach (RSMC)"; break;
            case 80: dataCentre = "Rome (RSMC)"; break;
            case 81: dataCentre = "Rome (RSMC)"; break;
            case 82: dataCentre = "Norrköping"; break;
            case 83: dataCentre = "Norrköping"; break;
            case 84: dataCentre = "Toulouse (RSMC)"; break;
            case 85: dataCentre = "Toulouse (RSMC)"; break;
            case 86: dataCentre = "Helsinki"; break;
            case 87: dataCentre = "Belgrade"; break;
            case 88: dataCentre = "Oslo"; break;
            case 89: dataCentre = "Prague"; break;
            case 90: dataCentre = "Episkopi"; break;
            case 91: dataCentre = "Ankara"; break;
            case 92: dataCentre = "Frankfurt/Main"; break;
            case 93: dataCentre = "London (WAFC)"; break;
            case 94: dataCentre = "Copenhagen"; break;
            case 95: dataCentre = "Rota"; break;
            case 96: dataCentre = "Athens"; break;
            case 97: dataCentre = "European Space Agency (ESA)"; break;
            case 98: dataCentre = "European Center for Medium-Range Weather Forecasts (ECMWF) (RSMC)"; break;
            case 99: dataCentre = "De Bilt"; break;
            case 100: dataCentre = "Brazzaville"; break;
            case 101: dataCentre = "Abidjan"; break;
            case 102: dataCentre = "Libya (NMC)"; break;
            case 103: dataCentre = "Madagascar (NMC)"; break;
            case 104: dataCentre = "Mauritius (NMC)"; break;
            case 105: dataCentre = "Niger (NMC)"; break;
            case 106: dataCentre = "Seychelles (NMC)"; break;
            case 107: dataCentre = "Uganda (NMC)"; break;
            case 108: dataCentre = "United Republic of Tanzania (NMC)"; break;
            case 109: dataCentre = "Zimbabwe (NMC)"; break;
            case 110: dataCentre = "Hong Kong, China"; break;
            case 111: dataCentre = "Afghanistan (NMC)"; break;
            case 112: dataCentre = "Bahrain (NMC)"; break;
            case 113: dataCentre = "Bangladesh (NMC)"; break;
            case 114: dataCentre = "Bhutan (NMC)"; break;
            case 115: dataCentre = "Cambodia (NMC)"; break;
            case 116: dataCentre = "Democratic People's Republic of Korea (NMC)"; break;
            case 117: dataCentre = "Islamic Republic of Iran (NMC)"; break;
            case 118: dataCentre = "Iraq (NMC)"; break;
            case 119: dataCentre = "Kazakhstan (NMC)"; break;
            case 120: dataCentre = "Kuwait (NMC)"; break;
            case 121: dataCentre = "Kyrgyzstan (NMC)"; break;
            case 122: dataCentre = "Lao People's Democratic Republic (NMC)"; break;
            case 123: dataCentre = "Macao, China"; break;
            case 124: dataCentre = "Maldives (NMC)"; break;
            case 125: dataCentre = "Myanmar (NMC)"; break;
            case 126: dataCentre = "Nepal (NMC)"; break;
            case 127: dataCentre = "Oman (NMC)"; break;
            case 128: dataCentre = "Pakistan (NMC)"; break;
            case 129: dataCentre = "Qatar (NMC)"; break;
            case 130: dataCentre = "Yemen (NMC)"; break;
            case 131: dataCentre = "Sri Lanka (NMC)"; break;
            case 132: dataCentre = "Tajikistan (NMC)"; break;
            case 133: dataCentre = "Turkmenistan (NMC)"; break;
            case 134: dataCentre = "United Arab Emirates (NMC)"; break;
            case 135: dataCentre = "Uzbekistan (NMC)"; break;
            case 136: dataCentre = "Vietnam (NMC)"; break;
            case 140: dataCentre = "Bolivia (Plurinational State of) (NMC)"; break;
            case 141: dataCentre = "Guyana (NMC)"; break;
            case 142: dataCentre = "Paraguay (NMC)"; break;
            case 143: dataCentre = "Suriname (NMC)"; break;
            case 144: dataCentre = "Uruguay (NMC)"; break;
            case 145: dataCentre = "French Guiana"; break;
            case 146: dataCentre = "Brazilian Navy Hydrographic Center"; break;
            case 147: dataCentre = "National Commission on Space Activities (CONAE) - Argentina"; break;
            case 148: dataCentre = "Brazilian Department of Airspace Control - DECEA"; break;
            case 150: dataCentre = "Antigua and Barbuda (NMC)"; break;
            case 151: dataCentre = "Bahamas (NMC)"; break;
            case 152: dataCentre = "Barbados (NMC)"; break;
            case 153: dataCentre = "Belize (NMC)"; break;
            case 154: dataCentre = "British Caribbean Territories Center"; break;
            case 155: dataCentre = "San José"; break;
            case 156: dataCentre = "Cuba (NMC)"; break;
            case 157: dataCentre = "Dominica (NMC)"; break;
            case 158: dataCentre = "Dominican Republic (NMC)"; break;
            case 159: dataCentre = "El Salvador (NMC)"; break;
            case 160: dataCentre = "US NOAA/NESDIS"; break;
            case 161: dataCentre = "US NOAA Office of Oceanic and Atmospheric Research"; break;
            case 162: dataCentre = "Guatemala (NMC)"; break;
            case 163: dataCentre = "Haiti (NMC)"; break;
            case 164: dataCentre = "Honduras (NMC)"; break;
            case 165: dataCentre = "Jamaica (NMC)"; break;
            case 166: dataCentre = "Mexico City"; break;
            case 167: dataCentre = "Curaçao and Sint Maarten (NMC)"; break;
            case 168: dataCentre = "Nicaragua (NMC)"; break;
            case 169: dataCentre = "Panama (NMC)"; break;
            case 170: dataCentre = "Saint Lucia (NMC)"; break;
            case 171: dataCentre = "Trinidad and Tobago (NMC)"; break;
            case 172: dataCentre = "French Departments in RA IV"; break;
            case 173: dataCentre = "US National Aeronautics and Space Administration (NASA)"; break;
            case 174: dataCentre = "Integrated Science Data Management/Marine Environmental Data Service (ISDM/MEDS) - Canada"; break;
            case 175: dataCentre = "University Corporation for Atmospheric Research (UCAR) - United States"; break;
            case 176: dataCentre = "Cooperative Institute for Meteorological Satellite Studies (CIMSS) - United States"; break;
            case 177: dataCentre = "NOAA National Ocean Service - United States"; break;
            case 178: dataCentre = "Spire Global, Inc."; break;
            case 179: dataCentre = "GeoOptics, Inc."; break;
            case 180: dataCentre = "PlanetiQ"; break;
            case 181: dataCentre = "Atmospheric and Environmental Research (AER)"; break;
            case 182: dataCentre = "tomorrow.io"; break;
            case 183: dataCentre = "Scripps Institute of Oceanography (UC San Diego - United States)"; break;
            case 190: dataCentre = "Cook Islands (NMC)"; break;
            case 191: dataCentre = "French Polynesia (NMC)"; break;
            case 192: dataCentre = "Tonga (NMC)"; break;
            case 193: dataCentre = "Vanuatu (NMC)"; break;
            case 194: dataCentre = "Brunei Darussalam (NMC)"; break;
            case 195: dataCentre = "Indonesia (NMC)"; break;
            case 196: dataCentre = "Kiribati (NMC)"; break;
            case 197: dataCentre = "Federated States of Micronesia (NMC)"; break;
            case 198: dataCentre = "New Caledonia (NMC)"; break;
            case 199: dataCentre = "Niue"; break;
            case 200: dataCentre = "Papua New Guinea (NMC)"; break;
            case 201: dataCentre = "Philippines (NMC)"; break;
            case 202: dataCentre = "Samoa (NMC)"; break;
            case 203: dataCentre = "Solomon Islands (NMC)"; break;
            case 204: dataCentre = "National Institute of Water and Atmospheric Research (NIWA - New Zealand)"; break;
            case 205: dataCentre = "Tianmu"; break;
            case 210: dataCentre = "Frascati (ESA/ESRIN)"; break;
            case 211: dataCentre = "Lannion"; break;
            case 212: dataCentre = "Lisbon"; break;
            case 213: dataCentre = "Reykjavik"; break;
            case 214: dataCentre = "Madrid"; break;
            case 215: dataCentre = "Zurich"; break;
            case 216: dataCentre = "Service ARGOS - Toulouse"; break;
            case 217: dataCentre = "Bratislava"; break;
            case 218: dataCentre = "Budapest"; break;
            case 219: dataCentre = "Ljubljana"; break;
            case 220: dataCentre = "Warsaw"; break;
            case 221: dataCentre = "Zagreb"; break;
            case 222: dataCentre = "Albania (NMC)"; break;
            case 223: dataCentre = "Armenia (NMC)"; break;
            case 224: dataCentre = "Austria (NMC)"; break;
            case 225: dataCentre = "Azerbaijan (NMC)"; break;
            case 226: dataCentre = "Belarus (NMC)"; break;
            case 227: dataCentre = "Belgium (NMC)"; break;
            case 228: dataCentre = "Bosnia and Herzegovina (NMC)"; break;
            case 229: dataCentre = "Bulgaria (NMC)"; break;
            case 230: dataCentre = "Cyprus (NMC)"; break;
            case 231: dataCentre = "Estonia (NMC)"; break;
            case 232: dataCentre = "Georgia (NMC)"; break;
            case 233: dataCentre = "Dublin"; break;
            case 234: dataCentre = "Israel (NMC)"; break;
            case 235: dataCentre = "Jordan (NMC)"; break;
            case 236: dataCentre = "Latvia (NMC)"; break;
            case 237: dataCentre = "Lebanon (NMC)"; break;
            case 238: dataCentre = "Lithuania (NMC)"; break;
            case 239: dataCentre = "Luxembourg"; break;
            case 240: dataCentre = "Malta (NMC)"; break;
            case 241: dataCentre = "Monaco"; break;
            case 242: dataCentre = "Romania (NMC)"; break;
            case 243: dataCentre = "Syrian Arab Republic (NMC)"; break;
            case 244: dataCentre = "The former Yugoslav Republic of Macedonia (NMC)"; break;
            case 245: dataCentre = "Ukraine (NMC)"; break;
            case 246: dataCentre = "Republic of Moldova (NMC)"; break;
            case 247: dataCentre = "Operational Programme for the Exchange of weather RAdar information (OPERA) - EUMETNET"; break;
            case 248: dataCentre = "Montenegro (NMC)"; break;
            case 249: dataCentre = "Barcelona Dust Forecast Center"; break;
            case 250: dataCentre = "COnsortium for Small scale MOdelling (COSMO)"; break;
            case 251: dataCentre = "Meteorological Cooperation on Operational NWP (MetCoOp)"; break;
            case 252: dataCentre = "Max Planck Institute for Meteorology (MPI-M)"; break;
            case 253: dataCentre = "Alfred Wegener Institute"; break;
            case 254: dataCentre = "EUMETSAT Operation Center"; break;
            case 255: dataCentre = "Not to be Used"; break;
            case 256: dataCentre = "Angola (NMC)"; break;
            case 257: dataCentre = "Benin (NMC)"; break;
            case 258: dataCentre = "Botswana (NMC)"; break;
            case 259: dataCentre = "Burkina Faso (NMC)"; break;
            case 260: dataCentre = "Burundi (NMC)"; break;
            case 261: dataCentre = "Cameroon (NMC)"; break;
            case 262: dataCentre = "Cabo Verde (NMC)"; break;
            case 263: dataCentre = "Central African Republic (NMC)"; break;
            case 264: dataCentre = "Chad (NMC)"; break;
            case 265: dataCentre = "Comoros (NMC)"; break;
            case 266: dataCentre = "Democratic Republic of the Congo (NMC)"; break;
            case 267: dataCentre = "Djibouti (NMC)"; break;
            case 268: dataCentre = "Eritrea (NMC)"; break;
            case 269: dataCentre = "Ethiopia (NMC)"; break;
            case 270: dataCentre = "Gabon (NMC)"; break;
            case 271: dataCentre = "The Gambia (NMC)"; break;
            case 272: dataCentre = "Ghana (NMC)"; break;
            case 273: dataCentre = "Guinea (NMC)"; break;
            case 274: dataCentre = "Guinea-Bissau (NMC)"; break;
            case 275: dataCentre = "Lesotho (NMC)"; break;
            case 276: dataCentre = "Liberia (NMC)"; break;
            case 277: dataCentre = "Malawi (NMC)"; break;
            case 278: dataCentre = "Mali (NMC)"; break;
            case 279: dataCentre = "Mauritania (NMC)"; break;
            case 280: dataCentre = "Namibia (NMC)"; break;
            case 281: dataCentre = "Nigeria (NMC)"; break;
            case 282: dataCentre = "Rwanda (NMC)"; break;
            case 283: dataCentre = "São Tomé and Príncipe (NMC)"; break;
            case 284: dataCentre = "Sierra Leone (NMC)"; break;
            case 285: dataCentre = "Somalia (NMC)"; break;
            case 286: dataCentre = "Sudan (NMC)"; break;
            case 287: dataCentre = "Eswatini (NMC)"; break;
            case 288: dataCentre = "Togo (NMC)"; break;
            case 289: dataCentre = "Zambia (NMC)"; break;
            case 290: dataCentre = "EUMETNET E-Profile"; break;
            case 291: dataCentre = "Institute of Atmospheric Physics (IAP) of the Chinese Academy of Sciences (CAS)"; break;
            case 292: dataCentre = "Helmholtz Centre for Environmental Research (UFZ)"; break;
            case 293: dataCentre = "University of Bremen"; break;
            case 294: dataCentre = "Netherlands Institute for Space Research (SRON)"; break;
            case 295: dataCentre = "Royal Belgian Institute for Space Aeronomy (BIRA-IASB)"; break;
            case 296: dataCentre = "French National Centre for Scientific Research (CNRS)"; break;
            case 297: dataCentre = "Nanjing Institute of Environmental Sciences (NIES)"; break;
            case 298: dataCentre = "Dynamic Meteorology Laboratory (LMD)"; break;
            case 299: dataCentre = "The Rutherford Appleton Laboratory (RAL)"; break;
            case 300: dataCentre = "Greek Atomic Energy Commission (Greece)"; break;
            case 301: dataCentre = "United States Environmental Protection Agency (USA)"; break;
            case 302: dataCentre = "Australian Radiation Protection and Nuclear Safety (Australia)"; break;
            case 303: dataCentre = "Authority for Nuclear Safety and Radiation Protection (Kingdom of the Netherlands)"; break;
            case 304: dataCentre = "Autorité de sûreté nucléaire (France)"; break;
            case 305: dataCentre = "Bundesamt für Strahlenschutz (Germany)"; break;
            case 306: dataCentre = "National Commission for Nuclear Activities Control (Romania)"; break;
            case 307: dataCentre = "Consejo de Seguridad Nuclear (Spain)"; break;
            case 308: dataCentre = "Danish Emergency Management Agency (Denmark)"; break;
            case 309: dataCentre = "Norwegian Radiation Protection Agency (Norway)"; break;
            case 310: dataCentre = "Federal Agency for Nuclear Control (Belgium)"; break;
            case 311: dataCentre = "Institute of Radiation Protection and Dosimetry (Brazil)"; break;
            case 312: dataCentre = "National Inspectorate for Nuclear Safety and Radiation Protection (Italy)"; break;
            case 313: dataCentre = "Nuclear Regulatory Authority (Turkey)"; break;
            case 314: dataCentre = "Nuclear Regulation Authority (Japan)"; break;
            case 315: dataCentre = "Nuclear Regulatory Authority (Bulgaria)"; break;
            case 316: dataCentre = "Ukrainian Radiation Protection Institute (Ukraine)"; break;
            case 317: dataCentre = "Health Canada Radio Protection Bureau (Canada)"; break;
            case 318: dataCentre = "Portuguese Society for Radiation Protection (Portugal)"; break;
            case 319: dataCentre = "Swedish Radiation Safety Authority (Sweden)"; break;
            case 320: dataCentre = "Radiation and Nuclear Safety Authority (Finland)"; break;
            case 321: dataCentre = "State Office for Nuclear Safety (Czech Republic)"; break;
            case 322: dataCentre = "Nuclear Regulation Authority (Slovakia)"; break;
            case 323: dataCentre = "Weather Prediction Model Intercomparison Project (WP-MIP)"; break;
            case 65535: dataCentre = "Missing Value"; break;
          }
          _println(dataCentre);

          _print("Sub-centre:\t");
          this.IdentificationOfSubCentre = U_NUMx2(SectionNumbers[8], SectionNumbers[9]);
          switch (this.IdentificationOfSubCentre) {
            case 255: _println("Missing"); break;
            default: _println(this.IdentificationOfSubCentre); break;
          }

          _print("Master Tables Version Number:\t");
          this.MasterTablesVersionNumber = SectionNumbers[10];
          switch (this.MasterTablesVersionNumber) {
            case 0: _println("Experimental"); break;
            case 1: _println("Version implemented on 7 November 2001"); break;
            case 2: _println("Version implemented on 4 November 2003"); break;
            case 3: _println("Version implemented on 2 November 2005"); break;
            case 4: _println("Version implemented on 7 November 2007"); break;
            case 5: _println("Version Implemented on 4 November 2009"); break;
            case 6: _println("Version Implemented on 15 September 2010"); break;
            case 7: _println("Version Implemented on 4 May 2011"); break;
            case 8: _println("Version Implemented on 8 November 2011"); break;
            case 9: _println("Version Implemented on 2 May 2012"); break;
            case 10: _println("Version Implemented on 7 November 2012 "); break;
            case 11: _println("Version Implemented on 8 May 2013"); break;
            case 12: _println("Version Implemented on 14 November 2013"); break;
            case 13: _println("Version Implemented on 7 May 2014"); break;
            case 14: _println("Version Implemented on 5 November 2014"); break;
            case 15: _println("Version Implemented on 6 May 2015"); break;
            case 16: _println("Pre-operational to be implemented by next amendment"); break;
            case 255: _println("Missing"); break;
            default: _println(this.MasterTablesVersionNumber); break;
          }

          _print("Local Tables Version Number:\t");
          this.LocalTablesVersionNumber = SectionNumbers[11];
          switch (this.LocalTablesVersionNumber) {
            case 0: _println("Local tables not used. Only table entries and templates from the current Master table are valid."); break;
            case 255: _println("Missing"); break;
            default: _println(this.LocalTablesVersionNumber); break;
          }

          _print("Significance of Reference Time:\t");
          this.SignificanceOfReferenceTime = SectionNumbers[12];
          switch (this.SignificanceOfReferenceTime) {
            case 0: _println("Analysis"); break;
            case 1: _println("Start of forecast"); break;
            case 2: _println("Verifying time of forecast"); break;
            case 3: _println("Observation time"); break;
            case 255: _println("Missing"); break;
            default: _println(this.SignificanceOfReferenceTime); break;
          }

          _print("Year:\t");
          this.Year = U_NUMx2(SectionNumbers[13], SectionNumbers[14]);
          _println(this.Year);

          _print("Month:\t");
          this.Month = SectionNumbers[15];
          _println(this.Month);

          _print("Day:\t");
          this.Day = SectionNumbers[16];
          _println(this.Day);

          _print("Hour:\t");
          this.Hour = SectionNumbers[17];
          _println(this.Hour);

          _print("Minute:\t");
          this.Minute = SectionNumbers[18];
          _println(this.Minute);

          _print("Second:\t");
          this.Second = SectionNumbers[19];
          _println(this.Second);

          _print("Production status of data:\t");
          this.ProductionStatusOfData = SectionNumbers[20];
          switch (this.ProductionStatusOfData) {
            case 0: _println("Operational products"); break;
            case 1: _println("Operational test products"); break;
            case 2: _println("Research products"); break;
            case 3: _println("Re-analysis products"); break;
            case 255: _println("Missing"); break;
            default:  _println(this.ProductionStatusOfData); break;
          }

          _print("Type of data:\t");
          this.TypeOfData = SectionNumbers[20];
          switch (this.TypeOfData) {
            case 0: _println("Analysis products"); break;
            case 1: _println("Forecast products"); break;
            case 2: _println("Analysis and forecast products"); break;
            case 3: _println("Control forecast products"); break;
            case 4: _println("Perturbed forecast products"); break;
            case 5: _println("Control and perturbed forecast products"); break;
            case 6: _println("Processed satellite observations"); break;
            case 7: _println("Processed radar observations"); break;
            case 255: _println("Missing"); break;
            default: _println(this.TypeOfData); break;
          }
        }

        SectionNumbers = getGrib2Section(2); // Section 2: Local Use Section (optional)
        if (SectionNumbers.length > 1) {
        }

        SectionNumbers = getGrib2Section(3); // Section 3: Grid Definition Section

        if (SectionNumbers.length > 1) {
          _print("Grid Definition Template Number:\t");
          this.TypeOfProjection = U_NUMx2(SectionNumbers[13], SectionNumbers[14]);
          switch (this.TypeOfProjection) {
            case 0: GridDEF_ScanningMode = 72; _println("Latitude/longitude (equidistant cylindrical)"); break;
            case 1: GridDEF_ScanningMode = 72; _println("Rotated latitude/longitude"); break;
            case 2: GridDEF_ScanningMode = 72; _println("Stretched latitude/longitude"); break;
            case 3: GridDEF_ScanningMode = 72; _println("Stretched and rotated latitude/longitude"); break;
            case 4: GridDEF_ScanningMode = 48; _println("Variable resolution latitude/longitude"); break;
            case 5: GridDEF_ScanningMode = 48; _println("Variable resolution rotated latitude/longitude"); break;
            case 10: GridDEF_ScanningMode = 60; _println("Mercator"); break;
            case 12: GridDEF_ScanningMode = 60; _println("Transverse Mercator"); break;
            case 20: GridDEF_ScanningMode = 65; _println("Polar Stereographic Projection (can be north or south)"); GridDEF_ScanningMode = 65; break;
            case 30: GridDEF_ScanningMode = 65; _println("Lambert conformal (can be secant, tangent, conical, or bipolar)"); break;
            case 31: GridDEF_ScanningMode = 65; _println("Albers equal area"); break;
            case 40: GridDEF_ScanningMode = 72; _println("Gaussian latitude/longitude"); break;
            case 41: GridDEF_ScanningMode = 72; _println("Rotated Gaussian latitude/longitude"); break;
            case 42: GridDEF_ScanningMode = 72; _println("Stretched Gaussian latitude/longitude"); break;
            case 43:GridDEF_ScanningMode = 72;  _println("Stretched and rotated Gaussian latitude/longitude"); break;
            case 50: _println("Spherical harmonic coefficients"); break;
            case 51: _println("Rotated spherical harmonic coefficients"); break;
            case 52: _println("Stretched spherical harmonic coefficients"); break;
            case 53: _println("Stretched and rotated spherical harmonic coefficients"); break;
            case 90: GridDEF_ScanningMode = 64; _println("Space view perspective orthographic"); break;
            case 100: GridDEF_ScanningMode = 34; _println("Triangular grid based on an icosahedron"); break;
            case 110: GridDEF_ScanningMode = 57; _println("Equatorial azimuthal equidistant projection"); break;
            case 120: GridDEF_ScanningMode = 39; _println("Azimuth-range projection"); break;
            case 140: GridDEF_ScanningMode = 64; _println("Lambert azimuthal equal area projection"); break;
            case 204: GridDEF_ScanningMode = 72; _println("Curvilinear orthogonal grids"); break;
            case 1000: _println("Cross-section grid, with points equally spaced on the horizontal"); break;
            case 1100: GridDEF_ScanningMode = 51; _println("Hovmöller diagram grid, with points equally spaced on the horizontal"); break;
            case 1200: _println("Time section grid"); break;
            case 32768: GridDEF_ScanningMode = 72; _println("Rotated latitude/longitude (arakawa staggered E-grid)"); break;
            case 32769: GridDEF_ScanningMode = 72; _println("Rotated latitude/longitude (arakawa non-E staggered grid)"); break;
            case 65535: _println("Missing"); break;
            default : _println(this.TypeOfProjection); break;
          }

          _print("Number of data points (Nx * Ny):\t");
          this.Np = U_NUMx4(SectionNumbers[GridDEF_NumberOfDataPoints], SectionNumbers[GridDEF_NumberOfDataPoints + 1], SectionNumbers[GridDEF_NumberOfDataPoints + 2], SectionNumbers[GridDEF_NumberOfDataPoints + 3]);
          _println(this.Np);

          _print("Number of points along the X-axis:\t");
          this.Nx = U_NUMx4(SectionNumbers[GridDEF_NumberOfPointsAlongTheXaxis], SectionNumbers[GridDEF_NumberOfPointsAlongTheXaxis + 1], SectionNumbers[GridDEF_NumberOfPointsAlongTheXaxis + 2], SectionNumbers[GridDEF_NumberOfPointsAlongTheXaxis + 3]);
          _println(this.Nx);

          _print("Number of points along the Y-axis:\t");
          this.Ny = U_NUMx4(SectionNumbers[GridDEF_NumberOfPointsAlongTheYaxis], SectionNumbers[GridDEF_NumberOfPointsAlongTheYaxis + 1], SectionNumbers[GridDEF_NumberOfPointsAlongTheYaxis + 2], SectionNumbers[GridDEF_NumberOfPointsAlongTheYaxis + 3]);
          _println(this.Ny);

          if (this.TypeOfProjection == 0) { // Latitude/longitude

            this.ResolutionAndComponentFlags = SectionNumbers[GridDEF_LatLon_ResolutionAndComponentFlags];
            _println("Resolution and component flags:\t" + this.ResolutionAndComponentFlags);

            this.La1 = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint], SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint + 3]);
            _println("Latitude of first grid point:\t" + this.La1);

            this.Lo1 = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint], SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint + 3]);
            if (this.Lo1 == 180) this.Lo1 = -180;
            _println("Longitude of first grid point:\t" + this.Lo1);

            this.La2 = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint], SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint + 1], SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint + 2], SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint + 3]);
            _println("Latitude of last grid point:\t" + this.La2);

            this.Lo2 = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint], SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint + 1], SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint + 2], SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint + 3]);
            if (this.Lo2 < this.Lo1) this.Lo2 += 360;
            _println("Longitude of last grid point:\t" + this.Lo2);

          }
          else if (this.TypeOfProjection == 1) { // Rotated latitude/longitude

            this.ResolutionAndComponentFlags = SectionNumbers[GridDEF_LatLon_ResolutionAndComponentFlags];
            _println("Resolution and component flags:\t" + this.ResolutionAndComponentFlags);

            this.La1 = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint], SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_LatLon_LatitudeOfFirstGridPoint + 3]);
            _println("Latitude of first grid point:\t" + this.La1);

            this.Lo1 = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint], SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_LatLon_LongitudeOfFirstGridPoint + 3]);
            if (this.Lo1 == 180) this.Lo1 = -180;
            _println("Longitude of first grid point:\t" + this.Lo1);

            this.La2 = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint], SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint + 1], SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint + 2], SectionNumbers[GridDEF_LatLon_LatitudeOfLastGridPoint + 3]);
            _println("Latitude of last grid point:\t" + this.La2);

            this.Lo2 = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint], SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint + 1], SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint + 2], SectionNumbers[GridDEF_LatLon_LongitudeOfLastGridPoint + 3]);
            if (this.Lo2 < this.Lo1) this.Lo2 += 360;
            _println("Longitude of last grid point:\t" + this.Lo2);

            this.SouthLat = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_LatLon_SouthPoleLatitude], SectionNumbers[GridDEF_LatLon_SouthPoleLatitude + 1], SectionNumbers[GridDEF_LatLon_SouthPoleLatitude + 2], SectionNumbers[GridDEF_LatLon_SouthPoleLatitude + 3]);
            _println("Latitude of the southern pole of projection:\t" + this.SouthLat);

            this.SouthLon = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_LatLon_SouthPoleLongitude], SectionNumbers[GridDEF_LatLon_SouthPoleLongitude + 1], SectionNumbers[GridDEF_LatLon_SouthPoleLongitude + 2], SectionNumbers[GridDEF_LatLon_SouthPoleLongitude + 3]);
            _println("Longitude of the southern pole of projection:\t" + this.SouthLon);

            this.Rotation = S_NUMx4(SectionNumbers[GridDEF_LatLon_RotationOfProjection], SectionNumbers[GridDEF_LatLon_RotationOfProjection + 1], SectionNumbers[GridDEF_LatLon_RotationOfProjection + 2], SectionNumbers[GridDEF_LatLon_RotationOfProjection + 3]);
            _println("Angle of rotation of projection:\t" + this.Rotation);

          }
          else if (this.TypeOfProjection == 20) { // Polar Stereographic Projection

            this.ResolutionAndComponentFlags = SectionNumbers[GridDEF_Polar_ResolutionAndComponentFlags];
            _println("Resolution and component flags:\t" + this.ResolutionAndComponentFlags);

            this.La1 = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_Polar_LatitudeOfFirstGridPoint], SectionNumbers[GridDEF_Polar_LatitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_Polar_LatitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_Polar_LatitudeOfFirstGridPoint + 3]);
            _println("Latitude of first grid point:\t" + this.La1);

            this.Lo1 = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Polar_LongitudeOfFirstGridPoint], SectionNumbers[GridDEF_Polar_LongitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_Polar_LongitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_Polar_LongitudeOfFirstGridPoint + 3]);
            _println("Longitude of first grid point:\t" + this.Lo1);

            this.LaD = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_Polar_DeclinationOfTheGrid], SectionNumbers[GridDEF_Polar_DeclinationOfTheGrid + 1], SectionNumbers[GridDEF_Polar_DeclinationOfTheGrid + 2], SectionNumbers[GridDEF_Polar_DeclinationOfTheGrid + 3]);
            _println("Latitude where Dx and Dy are specified:\t" + this.LaD);

            this.LoV = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Polar_OrientationOfTheGrid], SectionNumbers[GridDEF_Polar_OrientationOfTheGrid + 1], SectionNumbers[GridDEF_Polar_OrientationOfTheGrid + 2], SectionNumbers[GridDEF_Polar_OrientationOfTheGrid + 3]);
            _println("Orientation of the grid:\t" + this.LoV);

            this.Dx = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Polar_XDirectionGridLength], SectionNumbers[GridDEF_Polar_XDirectionGridLength + 1], SectionNumbers[GridDEF_Polar_XDirectionGridLength + 2], SectionNumbers[GridDEF_Polar_XDirectionGridLength + 3]);
            _println("X-direction grid length (km):\t" + this.Dx);

            this.Dy = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Polar_YDirectionGridLength], SectionNumbers[GridDEF_Polar_YDirectionGridLength + 1], SectionNumbers[GridDEF_Polar_YDirectionGridLength + 2], SectionNumbers[GridDEF_Polar_YDirectionGridLength + 3]);
            _println("Y-direction grid length (km):\t" + this.Dy);

            this.PCF = SectionNumbers[GridDEF_Polar_ProjectionCenterFlag];
            _println("Projection center flag:\t" + this.PCF);

          }
          else if (this.TypeOfProjection == 30) { // Lambert Conformal Projection

            this.ResolutionAndComponentFlags = SectionNumbers[GridDEF_Lambert_ResolutionAndComponentFlags];
            _println("Resolution and component flags:\t" + this.ResolutionAndComponentFlags);

            this.La1 = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_Lambert_LatitudeOfFirstGridPoint], SectionNumbers[GridDEF_Lambert_LatitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_Lambert_LatitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_Lambert_LatitudeOfFirstGridPoint + 3]);
            _println("Latitude of first grid point:\t" + this.La1);

            this.Lo1 = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Lambert_LongitudeOfFirstGridPoint], SectionNumbers[GridDEF_Lambert_LongitudeOfFirstGridPoint + 1], SectionNumbers[GridDEF_Lambert_LongitudeOfFirstGridPoint + 2], SectionNumbers[GridDEF_Lambert_LongitudeOfFirstGridPoint + 3]);
            _println("Longitude of first grid point:\t" + this.Lo1);

            this.LaD = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_Lambert_DeclinationOfTheGrid], SectionNumbers[GridDEF_Lambert_DeclinationOfTheGrid + 1], SectionNumbers[GridDEF_Lambert_DeclinationOfTheGrid + 2], SectionNumbers[GridDEF_Lambert_DeclinationOfTheGrid + 3]);
            _println("Latitude where Dx and Dy are specified:\t" + this.LaD);

            this.LoV = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Lambert_OrientationOfTheGrid], SectionNumbers[GridDEF_Lambert_OrientationOfTheGrid + 1], SectionNumbers[GridDEF_Lambert_OrientationOfTheGrid + 2], SectionNumbers[GridDEF_Lambert_OrientationOfTheGrid + 3]);
            _println("Orientation of the grid:\t" + this.LoV);

            this.Dx = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Lambert_XDirectionGridLength], SectionNumbers[GridDEF_Lambert_XDirectionGridLength + 1], SectionNumbers[GridDEF_Lambert_XDirectionGridLength + 2], SectionNumbers[GridDEF_Lambert_XDirectionGridLength + 3]);
            _println("X-direction grid length (km):\t" + this.Dx);

            this.Dy = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Lambert_YDirectionGridLength], SectionNumbers[GridDEF_Lambert_YDirectionGridLength + 1], SectionNumbers[GridDEF_Lambert_YDirectionGridLength + 2], SectionNumbers[GridDEF_Lambert_YDirectionGridLength + 3]);
            _println("Y-direction grid length (km):\t" + this.Dy);

            this.PCF = SectionNumbers[GridDEF_Lambert_ProjectionCenterFlag];
            _println("Projection center flag:\t" + this.PCF);

            this.FirstLatIn = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_Lambert_1stLatitudeIn], SectionNumbers[GridDEF_Lambert_1stLatitudeIn + 1], SectionNumbers[GridDEF_Lambert_1stLatitudeIn + 2], SectionNumbers[GridDEF_Lambert_1stLatitudeIn + 3]);
            _println("First latitude from the pole at which the secant cone cuts the sphere:\t" + this.FirstLatIn);

            this.SecondLatIn = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_Lambert_2ndLatitudeIn], SectionNumbers[GridDEF_Lambert_2ndLatitudeIn + 1], SectionNumbers[GridDEF_Lambert_2ndLatitudeIn + 2], SectionNumbers[GridDEF_Lambert_2ndLatitudeIn + 3]);
            _println("Second latitude from the pole at which the secant cone cuts the sphere:\t" + this.SecondLatIn);

            this.SouthLat = 0.000001f * S_NUMx4(SectionNumbers[GridDEF_Lambert_2ndLatitudeIn], SectionNumbers[GridDEF_Lambert_2ndLatitudeIn + 1], SectionNumbers[GridDEF_Lambert_2ndLatitudeIn + 2], SectionNumbers[GridDEF_Lambert_2ndLatitudeIn + 3]);
            _println("Latitude of the southern pole of projection:\t" + this.SouthLat);

            this.SouthLon = 0.000001f * U_NUMx4(SectionNumbers[GridDEF_Lambert_SouthPoleLongitude], SectionNumbers[GridDEF_Lambert_SouthPoleLongitude + 1], SectionNumbers[GridDEF_Lambert_SouthPoleLongitude + 2], SectionNumbers[GridDEF_Lambert_SouthPoleLongitude + 3]);
            _println("Longitude of the southern pole of projection:\t" + this.SouthLon);

          }

          _print("Flag bit numbers:\n");
          this.Flag_BitNumbers = binary(this.ResolutionAndComponentFlags, 8);
          {
            if (this.Flag_BitNumbers.substring(2, 3).equals("0")) {
              _println("\ti direction increments not given");
            }
            else {
              _println("\ti direction increments given");
            }

            if (this.Flag_BitNumbers.substring(3, 4).equals("0")) {
              _println("\tj direction increments not given");
            }
            else {
              _println("\tj direction increments given");
            }

            if (this.Flag_BitNumbers.substring(4, 5).equals("0")) {
              _println("\tResolved u- and v- components of vector quantities relative to easterly and northerly directions");
            }
            else {
              _println("\tResolved u- and v- components of vector quantities relative to the defined grid in the direction of increasing x and y (or i and j) coordinates respectively");
            }
          }

          _print("Scanning mode:\t");
          this.ScanningMode = SectionNumbers[GridDEF_ScanningMode];
          _println(this.ScanningMode);

          this.ScanX = 1;
          this.ScanY = 1;

          _print("Mode bit numbers:\n");
          this.Mode_BitNumbers = binary(this.ScanningMode, 8);
          {
            if (this.Mode_BitNumbers.substring(0, 1).equals("0")) {
              _println("\tPoints of first row or column scan in the +i (+x) direction");
            }
            else {
              _println("\tPoints of first row or column scan in the -i (-x) direction");
              this.ScanX = 0;
            }

            if (this.Mode_BitNumbers.substring(1, 2).equals("0")) {
              _println("\tPoints of first row or column scan in the -j (-y) direction");
            }
            else {
              _println("\tPoints of first row or column scan in the +j (+y) direction");
              this.ScanY = 0;
            }

            if (this.Mode_BitNumbers.substring(2, 3).equals("0")) {
              _println("\tAdjacent points in i (x) direction are consecutive");
            }
            else {
              _println("\tAdjacent points in j (y) direction is consecutive");
            }

            if (this.Mode_BitNumbers.substring(3, 4).equals("0")) {
              _println("\tAll rows scan in the same direction");
            }
            else {
              _println("\tAdjacent rows scan in opposite directions");
            }
          }
        }

        SectionNumbers = getGrib2Section(4); // Section 4: Product Definition Section

        if (SectionNumbers.length > 1) {
          _print("Number of coordinate values after Template:\t");
          this.NumberOfCoordinateValuesAfterTemplate = U_NUMx2(SectionNumbers[6], SectionNumbers[7]);
          _println(this.NumberOfCoordinateValuesAfterTemplate);

          _print("Number of coordinate values after Template:\t");
          this.ProductDefinitionTemplateNumber = U_NUMx2(SectionNumbers[8], SectionNumbers[9]);
          switch (this.ProductDefinitionTemplateNumber) {
            case 0: _println("Analysis or forecast at a horizontal level or in a horizontal layer at a point in time. (see Template 4.0)"); break;
            case 1: _println("Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer at a point in time. (see Template 4.1)"); break;
            case 2: _println("Derived forecasts based on all ensemble members at a horizontal level or in a horizontal layer at a point in time. (see Template 4.2)"); break;
            case 3: _println("Derived forecasts based on a cluster of ensemble members over a rectangular area at a horizontal level or in a horizontal layer at a point in time. (see Template 4.3)"); break;
            case 4: _println("Derived forecasts based on a cluster of ensemble members over a circular area at a horizontal level or in a horizontal layer at a point in time. (see Template 4.4)"); break;
            case 5: _println("Probability forecasts at a horizontal level or in a horizontal layer at a point in time. (see Template 4.5)"); break;
            case 6: _println("Percentile forecasts at a horizontal level or in a horizontal layer at a point in time. (see Template 4.6)"); break;
            case 7: _println("Analysis or forecast error at a horizontal level or in a horizontal layer at a point in time. (see Template 4.7)"); break;
            case 8: _println("Average, accumulation, extreme values or other statistically processed values at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval. (see Template 4.8)"); break;
            case 9: _println("Probability forecasts at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval. (see Template 4.9)"); break;
            case 10: _println("Percentile forecasts at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval. (see Template 4.10)"); break;
            case 11: _println("Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.11)"); break;
            case 12: _println("Derived forecasts based on all ensemble members at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.12)"); break;
            case 13: _println("Derived forecasts based on a cluster of ensemble members over a rectangular area at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.13)"); break;
            case 14: _println("Derived forecasts based on a cluster of ensemble members over a circular area at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.14)"); break;
            case 15: _println("Average, accumulation, extreme values or other statistically-processed values over a spatial area at a horizontal level or in a horizontal layer at a point in time. (see Template 4.15)"); break;
            case 20: _println("Radar product (see Template 4.20)"); break;
            case 30: _println("Satellite product (see Template 4.30) NOTE:This template is deprecated. Template 4.31 should be used instead."); break;
            case 31: _println("Satellite product (see Template 4.31)"); break;
            case 32: _println("Analysis or forecast at a horizontal level or in a horizontal layer at a point in time for simulate (synthetic) staellite data (see Template 4.32)"); break;
            case 40: _println("Analysis or forecast at a horizontal level or in a horizontal layer at a point in time for atmospheric chemical constituents. (see Template 4.40)"); break;
            case 41: _println("Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer at a point in time for atmospheric chemical constituents. (see Template 4.41)"); break;
            case 42: _println("Average, accumulation, and/or extreme values or other statistically processed values at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval for atmospheric chemical constituents. (see Template 4.42)"); break;
            case 43: _println("Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval for atmospheric chemical constituents. (see Template 4.43)"); break;
            case 44: _println("Analysis or forecast at a horizontal level or in a horizontal layer at a point in time for aerosol. (see Template 4.44)"); break;
            case 45: _println("Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval for aerosol. (see Template 4.45)"); break;
            case 46: _println("Average, accumulation, and/or extreme values or other statistically processed values at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval for aerosol. (see Template 4.46)"); break;
            case 47: _println("Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval for aerosol. (see Template 4.47)"); break;
            case 48: _println("Analysis or forecast at a horizontal level or in a horizontal layer at a point in time for aerosol. (see Template 4.48)"); break;
            case 51: _println("Categorical forecast at a horizontal level or in a horizontal layer at a point in time. (see Template 4.51)"); break;
            case 91: _println("Categorical forecast at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval. (see Template 4.91)"); break;
            case 254: _println("CCITT IA5 character string (see Template 4.254)"); break;
            case 1000: _println("Cross-section of analysis and forecast at a point in time. (see Template 4.1000)"); break;
            case 1001: _println("Cross-section of averaged or otherwise statistically processed analysis or forecast over a range of time. (see Template 4.1001)"); break;
            case 1002: _println("Cross-section of analysis and forecast, averaged or otherwise statistically-processed over latitude or longitude. (see Template 4.1002)"); break;
            case 1100: _println("Hovmoller-type grid with no averaging or other statistical processing (see Template 4.1100)"); break;
            case 1101: _println("Hovmoller-type grid with averaging or other statistical processing (see Template 4.1101)"); break;
            case 65535: _println("Missing"); break;
            default : _println(this.ProductDefinitionTemplateNumber); break;
          }

          _print("Category of parameters by product discipline:\t");
          this.CategoryOfParametersByProductDiscipline = SectionNumbers[10];
          if (this.DisciplineOfProcessedData == 0) { // Meteorological
            switch (this.CategoryOfParametersByProductDiscipline) {
              case 0: _println("Temperature"); break;
              case 1: _println("Moisture"); break;
              case 2: _println("Momentum"); break;
              case 3: _println("Mass"); break;
              case 4: _println("Short-wave Radiation"); break;
              case 5: _println("Long-wave Radiation"); break;
              case 6: _println("Cloud"); break;
              case 7: _println("Thermodynamic Stability indices"); break;
              case 8: _println("Kinematic Stability indices"); break;
              case 9: _println("Temperature Probabilities"); break;
              case 10: _println("Moisture Probabilities"); break;
              case 11: _println("Momentum Probabilities"); break;
              case 12: _println("Mass Probabilities"); break;
              case 13: _println("Aerosols"); break;
              case 14: _println("Trace gases (e.g., ozone, CO2)"); break;
              case 15: _println("Radar"); break;
              case 16: _println("Forecast Radar Imagery"); break;
              case 17: _println("Electro-dynamics"); break;
              case 18: _println("Nuclear/radiology"); break;
              case 19: _println("Physical atmospheric properties"); break;
              case 190: _println("CCITT IA5 string"); break;
              case 191: _println("Miscellaneous"); break;
              case 255: _println("Missing"); break;
              default : _println(this.CategoryOfParametersByProductDiscipline); break;
            }
          }
          else {
            _println(this.CategoryOfParametersByProductDiscipline);
          }

          _print("Parameter number by product discipline and parameter category:\t");
          this.ParameterNumberByProductDisciplineAndParameterCategory = SectionNumbers[11];

          if (this.DisciplineOfProcessedData == 0) { // Meteorological
            if (this.CategoryOfParametersByProductDiscipline == 0) { // Temperature
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Temperature(K)"; break;
                case 1: this.ParameterNameAndUnit = "Virtual Temperature(K)"; break;
                case 2: this.ParameterNameAndUnit = "Potential Temperature(K)"; break;
                case 3: this.ParameterNameAndUnit = "Pseudo-Adiabatic Potential Temperature (or Equivalent Potential Temperature)(K)"; break;
                case 4: this.ParameterNameAndUnit = "Maximum Temperature*(K)"; break;
                case 5: this.ParameterNameAndUnit = "Minimum Temperature*(K)"; break;
                case 6: this.ParameterNameAndUnit = "Dew Point Temperature(K)"; break;
                case 7: this.ParameterNameAndUnit = "Dew Point Depression (or Deficit)(K)"; break;
                case 8: this.ParameterNameAndUnit = "Lapse Rate(K m-1)"; break;
                case 9: this.ParameterNameAndUnit = "Temperature Anomaly(K)"; break;
                case 10: this.ParameterNameAndUnit = "Latent Heat Net Flux(W m-2)"; break;
                case 11: this.ParameterNameAndUnit = "Sensible Heat Net Flux(W m-2)"; break;
                case 12: this.ParameterNameAndUnit = "Heat Index(K)"; break;
                case 13: this.ParameterNameAndUnit = "Wind Chill Factor(K)"; break;
                case 14: this.ParameterNameAndUnit = "Minimum Dew Point Depression*(K)"; break;
                case 15: this.ParameterNameAndUnit = "Virtual Potential Temperature(K)"; break;
                case 16: this.ParameterNameAndUnit = "Snow Phase Change Heat Flux(W m-2)"; break;
                case 17: this.ParameterNameAndUnit = "Skin Temperature(K)"; break;
                case 18: this.ParameterNameAndUnit = "Snow Temperature (top of snow)(K)"; break;
                case 19: this.ParameterNameAndUnit = "Turbulent Transfer Coefficient for Heat(Numeric)"; break;
                case 20: this.ParameterNameAndUnit = "Turbulent Diffusion Coefficient for Heat(m2s-1)"; break;
                case 21: this.ParameterNameAndUnit = "Apparent Temperature(K)"; break;
                case 22: this.ParameterNameAndUnit = "Temperature Tendency due to Shortwave Radiation(K s-1)"; break;
                case 23: this.ParameterNameAndUnit = "Temperature Tendency due to Longwave Radiation(K s-1)"; break;
                case 24: this.ParameterNameAndUnit = "Temperature Tendency due to Shortwave Radiation, Clear Sky(K s-1)"; break;
                case 25: this.ParameterNameAndUnit = "Temperature Tendency due to Longwave Radiation, Clear Sky(K s-1)"; break;
                case 26: this.ParameterNameAndUnit = "Temperature Tendency due to parameterizations(K s-1)"; break;
                case 27: this.ParameterNameAndUnit = "Wet-Bulb Temperature(K)"; break;
                case 28: this.ParameterNameAndUnit = "Unbalanced Component of Temperature(K)"; break;
                case 29: this.ParameterNameAndUnit = "Temperature Advection(K s-1)"; break;
                case 30: this.ParameterNameAndUnit = "Latent Heat Net Flux Due to Evaporation(W m-2)"; break;
                case 31: this.ParameterNameAndUnit = "Latent Heat Net Flux Due to Sublimation(W m-2)"; break;
                case 32: this.ParameterNameAndUnit = "Wet-Bulb Potential Temperature(K)"; break;
                case 192: this.ParameterNameAndUnit = "Snow Phase Change Heat Flux(W m-2)"; break;
                case 193: this.ParameterNameAndUnit = "Temperature Tendency by All Radiation(K s-1)"; break;
                case 194: this.ParameterNameAndUnit = "Relative Error Variance()"; break;
                case 195: this.ParameterNameAndUnit = "Large Scale Condensate Heating Rate(K/s)"; break;
                case 196: this.ParameterNameAndUnit = "Deep Convective Heating Rate(K/s)"; break;
                case 197: this.ParameterNameAndUnit = "Total Downward Heat Flux at Surface(W m-2)"; break;
                case 198: this.ParameterNameAndUnit = "Temperature Tendency by All Physics(K s-1)"; break;
                case 199: this.ParameterNameAndUnit = "Temperature Tendency by Non-radiation Physics(K s-1)"; break;
                case 200: this.ParameterNameAndUnit = "Standard Dev. of IR Temp. over 1x1 deg. area(K)"; break;
                case 201: this.ParameterNameAndUnit = "Shallow Convective Heating Rate(K/s)"; break;
                case 202: this.ParameterNameAndUnit = "Vertical Diffusion Heating rate(K/s)"; break;
                case 203: this.ParameterNameAndUnit = "Potential Temperature at Top of Viscous Sublayer(K)"; break;
                case 204: this.ParameterNameAndUnit = "Tropical Cyclone Heat Potential(J/m2K)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 1) { // Moisture
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Specific Humidity(kg kg-1)"; break;
                case 1: this.ParameterNameAndUnit = "Relative Humidity(%)"; break;
                case 2: this.ParameterNameAndUnit = "Humidity Mixing Ratio(kg kg-1)"; break;
                case 3: this.ParameterNameAndUnit = "Precipitable Water(kg m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Vapour Pressure(Pa)"; break;
                case 5: this.ParameterNameAndUnit = "Saturation Deficit(Pa)"; break;
                case 6: this.ParameterNameAndUnit = "Evaporation(kg m-2)"; break;
                case 7: this.ParameterNameAndUnit = "Precipitation Rate *(kg m-2 s-1)"; break;
                case 8: this.ParameterNameAndUnit = "Total Precipitation ***(kg m-2)"; break;
                case 9: this.ParameterNameAndUnit = "Large-Scale Precipitation (non-convective) ***(kg m-2)"; break;
                case 10: this.ParameterNameAndUnit = "Convective Precipitation ***(kg m-2)"; break;
                case 11: this.ParameterNameAndUnit = "Snow Depth(m)"; break;
                case 12: this.ParameterNameAndUnit = "Snowfall Rate Water Equivalent *(kg m-2 s-1)"; break;
                case 13: this.ParameterNameAndUnit = "Water Equivalent of Accumulated Snow Depth ***(kg m-2)"; break;
                case 14: this.ParameterNameAndUnit = "Convective Snow ***(kg m-2)"; break;
                case 15: this.ParameterNameAndUnit = "Large-Scale Snow ***(kg m-2)"; break;
                case 16: this.ParameterNameAndUnit = "Snow Melt(kg m-2)"; break;
                case 17: this.ParameterNameAndUnit = "Snow Age(day)"; break;
                case 18: this.ParameterNameAndUnit = "Absolute Humidity(kg m-3)"; break;
                case 19: this.ParameterNameAndUnit = "Precipitation Type(See Table 4.201)"; break;
                case 20: this.ParameterNameAndUnit = "Integrated Liquid Water(kg m-2)"; break;
                case 21: this.ParameterNameAndUnit = "Condensate(kg kg-1)"; break;
                case 22: this.ParameterNameAndUnit = "Cloud Mixing Ratio(kg kg-1)"; break;
                case 23: this.ParameterNameAndUnit = "Ice Water Mixing Ratio(kg kg-1)"; break;
                case 24: this.ParameterNameAndUnit = "Rain Mixing Ratio(kg kg-1)"; break;
                case 25: this.ParameterNameAndUnit = "Snow Mixing Ratio(kg kg-1)"; break;
                case 26: this.ParameterNameAndUnit = "Horizontal Moisture Convergence(kg kg-1 s-1)"; break;
                case 27: this.ParameterNameAndUnit = "Maximum Relative Humidity *(%)"; break;
                case 28: this.ParameterNameAndUnit = "Maximum Absolute Humidity *(kg m-3)"; break;
                case 29: this.ParameterNameAndUnit = "Total Snowfall ***(m)"; break;
                case 30: this.ParameterNameAndUnit = "Precipitable Water Category(See Table 4.202)"; break;
                case 31: this.ParameterNameAndUnit = "Hail(m)"; break;
                case 32: this.ParameterNameAndUnit = "Graupel(kg kg-1)"; break;
                case 33: this.ParameterNameAndUnit = "Categorical Rain(Code table 4.222)"; break;
                case 34: this.ParameterNameAndUnit = "Categorical Freezing Rain(Code table 4.222)"; break;
                case 35: this.ParameterNameAndUnit = "Categorical Ice Pellets(Code table 4.222)"; break;
                case 36: this.ParameterNameAndUnit = "Categorical Snow(Code table 4.222)"; break;
                case 37: this.ParameterNameAndUnit = "Convective Precipitation Rate(kg m-2 s-1)"; break;
                case 38: this.ParameterNameAndUnit = "Horizontal Moisture Divergence(kg kg-1 s-1)"; break;
                case 39: this.ParameterNameAndUnit = "Percent frozen precipitation(%)"; break;
                case 40: this.ParameterNameAndUnit = "Potential Evaporation(kg m-2)"; break;
                case 41: this.ParameterNameAndUnit = "Potential Evaporation Rate(W m-2)"; break;
                case 42: this.ParameterNameAndUnit = "Snow Cover(%)"; break;
                case 43: this.ParameterNameAndUnit = "Rain Fraction of Total Cloud Water(Proportion)"; break;
                case 44: this.ParameterNameAndUnit = "Rime Factor(Numeric)"; break;
                case 45: this.ParameterNameAndUnit = "Total Column Integrated Rain(kg m-2)"; break;
                case 46: this.ParameterNameAndUnit = "Total Column Integrated Snow(kg m-2)"; break;
                case 47: this.ParameterNameAndUnit = "Large Scale Water Precipitation (Non-Convective) ***(kg m-2)"; break;
                case 48: this.ParameterNameAndUnit = "Convective Water Precipitation ***(kg m-2)"; break;
                case 49: this.ParameterNameAndUnit = "Total Water Precipitation ***(kg m-2)"; break;
                case 50: this.ParameterNameAndUnit = "Total Snow Precipitation ***(kg m-2)"; break;
                case 51: this.ParameterNameAndUnit = "Total Column Water (Vertically integrated total water (vapour+cloud water/ice)(kg m-2)"; break;
                case 52: this.ParameterNameAndUnit = "Total Precipitation Rate **(kg m-2 s-1)"; break;
                case 53: this.ParameterNameAndUnit = "Total Snowfall Rate Water Equivalent **(kg m-2 s-1)"; break;
                case 54: this.ParameterNameAndUnit = "Large Scale Precipitation Rate(kg m-2 s-1)"; break;
                case 55: this.ParameterNameAndUnit = "Convective Snowfall Rate Water Equivalent(kg m-2 s-1)"; break;
                case 56: this.ParameterNameAndUnit = "Large Scale Snowfall Rate Water Equivalent(kg m-2 s-1)"; break;
                case 57: this.ParameterNameAndUnit = "Total Snowfall Rate(m s-1)"; break;
                case 58: this.ParameterNameAndUnit = "Convective Snowfall Rate(m s-1)"; break;
                case 59: this.ParameterNameAndUnit = "Large Scale Snowfall Rate(m s-1)"; break;
                case 60: this.ParameterNameAndUnit = "Snow Depth Water Equivalent(kg m-2)"; break;
                case 61: this.ParameterNameAndUnit = "Snow Density(kg m-3)"; break;
                case 62: this.ParameterNameAndUnit = "Snow Evaporation(kg m-2)"; break;
                case 64: this.ParameterNameAndUnit = "Total Column Integrated Water Vapour(kg m-2)"; break;
                case 65: this.ParameterNameAndUnit = "Rain Precipitation Rate(kg m-2 s-1)"; break;
                case 66: this.ParameterNameAndUnit = "Snow Precipitation Rate(kg m-2 s-1)"; break;
                case 67: this.ParameterNameAndUnit = "Freezing Rain Precipitation Rate(kg m-2 s-1)"; break;
                case 68: this.ParameterNameAndUnit = "Ice Pellets Precipitation Rate(kg m-2 s-1)"; break;
                case 69: this.ParameterNameAndUnit = "Total Column Integrate Cloud Water(kg m-2)"; break;
                case 70: this.ParameterNameAndUnit = "Total Column Integrate Cloud Ice(kg m-2)"; break;
                case 71: this.ParameterNameAndUnit = "Hail Mixing Ratio(kg kg-1)"; break;
                case 72: this.ParameterNameAndUnit = "Total Column Integrate Hail(kg m-2)"; break;
                case 73: this.ParameterNameAndUnit = "Hail Prepitation Rate(kg m-2 s-1)"; break;
                case 74: this.ParameterNameAndUnit = "Total Column Integrate Graupel(kg m-2)"; break;
                case 75: this.ParameterNameAndUnit = "Graupel (Snow Pellets) Prepitation Rate(kg m-2 s-1)"; break;
                case 76: this.ParameterNameAndUnit = "Convective Rain Rate(kg m-2 s-1)"; break;
                case 77: this.ParameterNameAndUnit = "Large Scale Rain Rate(kg m-2 s-1)"; break;
                case 78: this.ParameterNameAndUnit = "Total Column Integrate Water (All components including precipitation)(kg m-2)"; break;
                case 79: this.ParameterNameAndUnit = "Evaporation Rate(kg m-2 s-1)"; break;
                case 80: this.ParameterNameAndUnit = "Total Condensatea(kg kg-1)"; break;
                case 81: this.ParameterNameAndUnit = "Total Column-Integrate Condensate(kg m-2)"; break;
                case 82: this.ParameterNameAndUnit = "Cloud Ice Mixing Ratio(kg kg-1)"; break;
                case 83: this.ParameterNameAndUnit = "Specific Cloud Liquid Water Content(kg kg-1)"; break;
                case 84: this.ParameterNameAndUnit = "Specific Cloud Ice Water Content(kg kg-1)"; break;
                case 85: this.ParameterNameAndUnit = "Specific Rain Water Content(kg kg-1)"; break;
                case 86: this.ParameterNameAndUnit = "Specific Snow Water Content(kg kg-1)"; break;
                case 90: this.ParameterNameAndUnit = "Total Kinematic Moisture Flux(kg kg-1 m s-1)"; break;
                case 91: this.ParameterNameAndUnit = "U-component (zonal) Kinematic Moisture Flux(kg kg-1 m s-1)"; break;
                case 92: this.ParameterNameAndUnit = "V-component (meridional) Kinematic Moisture Flux(kg kg-1 m s-1)"; break;
                case 93: this.ParameterNameAndUnit = "Relative Humidity With Respect to Water(%)"; break;
                case 94: this.ParameterNameAndUnit = "Relative Humidity With Respect to Ice(%)"; break;
                case 95: this.ParameterNameAndUnit = "Freezing or Frozen Precipitation Rate(kg m-2 s-1)"; break;
                case 96: this.ParameterNameAndUnit = "Mass Density of Rain(kg m-3)"; break;
                case 97: this.ParameterNameAndUnit = "Mass Density of Snow(kg m-3)"; break;
                case 98: this.ParameterNameAndUnit = "Mass Density of Graupel(kg m-3)"; break;
                case 99: this.ParameterNameAndUnit = "Mass Density of Hail(kg m-3)"; break;
                case 100: this.ParameterNameAndUnit = "Specific Number Concentration of Rain(kg-1)"; break;
                case 101: this.ParameterNameAndUnit = "Specific Number Concentration of Snow(kg-1)"; break;
                case 102: this.ParameterNameAndUnit = "Specific Number Concentration of Graupel(kg-1)"; break;
                case 103: this.ParameterNameAndUnit = "Specific Number Concentration of Hail(kg-1)"; break;
                case 104: this.ParameterNameAndUnit = "Number Density of Rain(m-3)"; break;
                case 105: this.ParameterNameAndUnit = "Number Density of Snow(m-3)"; break;
                case 106: this.ParameterNameAndUnit = "Number Density of Graupel(m-3)"; break;
                case 107: this.ParameterNameAndUnit = "Number Density of Hail(m-3)"; break;
                case 108: this.ParameterNameAndUnit = "Specific Humidity Tendency due to Parameterizations(kg kg-1 s-1)"; break;
                case 109: this.ParameterNameAndUnit = "Mass Density of Liquid Water Coating on Hail Expressed as Mass of Liquid Water per Unit Volume of Air(kg m-3)"; break;
                case 110: this.ParameterNameAndUnit = "Specific Mass of Liquid Water Coating on Hail Expressed as Mass of Liquid Water per Unit Mass of Moist Air(kg kg-1)"; break;
                case 111: this.ParameterNameAndUnit = "Mass Mixing Ratio of Liquid Water Coating on Hail Expressed as Mass of Liquid Water per Unit Mass of Dry Air(kg kg-1)"; break;
                case 112: this.ParameterNameAndUnit = "Mass Density of Liquid Water Coating on Graupel Expressed as Mass of Liquid Water per Unit Volume of Air(kg m-3)"; break;
                case 113: this.ParameterNameAndUnit = "Specific Mass of Liquid Water Coating on Graupel Expressed as Mass of Liquid Water per Unit Mass of Moist Air(kg kg-1)"; break;
                case 114: this.ParameterNameAndUnit = "Mass Mixing Ratio of Liquid Water Coating on Graupel Expressed as Mass of Liquid Water per Unit Mass of Dry Air(kg kg-1)"; break;
                case 115: this.ParameterNameAndUnit = "Mass Density of Liquid Water Coating on Snow Expressed as Mass of Liquid Water per Unit Volume of Air(kg m-3)"; break;
                case 116: this.ParameterNameAndUnit = "Specific Mass of Liquid Water Coating on Snow Expressed as Mass of Liquid Water per Unit Mass of Moist Air(kg kg-1)"; break;
                case 117: this.ParameterNameAndUnit = "Mass Mixing Ratio of Liquid Water Coating on Snow Expressed as Mass of Liquid Water per Unit Mass of Dry Air(kg kg-1)"; break;
                case 118: this.ParameterNameAndUnit = "Unbalanced Component of Specific Humidity(kg kg-1)"; break;
                case 119: this.ParameterNameAndUnit = "Unbalanced Component of Specific Cloud Liquid Water content(kg kg-1)"; break;
                case 120: this.ParameterNameAndUnit = "Unbalanced Component of Specific Cloud Ice Water content(kg kg-1)"; break;
                case 121: this.ParameterNameAndUnit = "Fraction of Snow Cover(Proportion)"; break;
                case 122: this.ParameterNameAndUnit = "Precipitation intensity index(See Table 4.247)"; break;
                case 123: this.ParameterNameAndUnit = "Dominant precipitation type(See Table 4.201)"; break;
                case 124: this.ParameterNameAndUnit = "Presence of showers(See Table 4.222)"; break;
                case 125: this.ParameterNameAndUnit = "Presence of blowing snow(See Table 4.222)"; break;
                case 126: this.ParameterNameAndUnit = "Presence of blizzard(See Table 4.222)"; break;
                case 127: this.ParameterNameAndUnit = "Ice pellets (non-water equivalent) precipitation rate(m s-1)"; break;
                case 128: this.ParameterNameAndUnit = "Total solid precipitation rate(kg m-2 s-1)"; break;
                case 129: this.ParameterNameAndUnit = "Effective Radius of Cloud Water(m)"; break;
                case 130: this.ParameterNameAndUnit = "Effective Radius of Rain(m)"; break;
                case 131: this.ParameterNameAndUnit = "Effective Radius of Cloud Ice(m)"; break;
                case 132: this.ParameterNameAndUnit = "Effective Radius of Snow(m)"; break;
                case 133: this.ParameterNameAndUnit = "Effective Radius of Graupel(m)"; break;
                case 134: this.ParameterNameAndUnit = "Effective Radius of Hail(m)"; break;
                case 135: this.ParameterNameAndUnit = "Effective Radius of Subgrid Liquid Clouds(m)"; break;
                case 136: this.ParameterNameAndUnit = "Effective Radius of Subgrid Ice Clouds(m)"; break;
                case 137: this.ParameterNameAndUnit = "Effective Aspect Ratio of Rain)"; break;
                case 138: this.ParameterNameAndUnit = "Effective Aspect Ratio of Cloud Ice)"; break;
                case 139: this.ParameterNameAndUnit = "Effective Aspect Ratio of Snow)"; break;
                case 140: this.ParameterNameAndUnit = "Effective Aspect Ratio of Graupel)"; break;
                case 141: this.ParameterNameAndUnit = "Effective Aspect Ratio of Hail)"; break;
                case 142: this.ParameterNameAndUnit = "Effective Aspect Ratio of Subgrid Ice Clouds)"; break;
                case 143: this.ParameterNameAndUnit = "Potential evaporation rate(kg m-2 s-1)"; break;
                case 144: this.ParameterNameAndUnit = "Specific rain water content (convective)(kg kg-1)"; break;
                case 145: this.ParameterNameAndUnit = "Specific snow water content (convective)(kg kg-1)"; break;
                case 146: this.ParameterNameAndUnit = "Cloud ice precipitation rate(kg m-2 s-1)"; break;
                case 147: this.ParameterNameAndUnit = "Character of precipitation(See Table 4.249)"; break;
                case 148: this.ParameterNameAndUnit = "Snow evaporation rate(kg m-2 s-1)"; break;
                case 149: this.ParameterNameAndUnit = "Cloud water mixing ratio(kg kg-1)"; break;
                case 150: this.ParameterNameAndUnit = "Column integrated eastward water vapor mass flux(kg m-1s-1)"; break;
                case 151: this.ParameterNameAndUnit = "Column integrated northward water vapor mass flux(kg m-1s-1)"; break;
                case 152: this.ParameterNameAndUnit = "Column integrated eastward cloud liquid water mass flux(kg m-1s-1)"; break;
                case 153: this.ParameterNameAndUnit = "Column integrated northward cloud liquid water mass flux(kg m-1s-1)"; break;
                case 154: this.ParameterNameAndUnit = "Column integrated eastward cloud ice mass flux(kg m-1s-1)"; break;
                case 155: this.ParameterNameAndUnit = "Column integrated northward cloud ice mass flux(kg m-1s-1)"; break;
                case 156: this.ParameterNameAndUnit = "Column integrated eastward rain mass flux(kg m-1s-1)"; break;
                case 157: this.ParameterNameAndUnit = "Column integrated northward rain mass flux(kg m-1s-1)"; break;
                case 158: this.ParameterNameAndUnit = "Column integrated eastward snow mass flux(kg m-1s-1)"; break;
                case 159: this.ParameterNameAndUnit = "Column integrated northward snow mass flux(kg m-1s-1)"; break;
                case 160: this.ParameterNameAndUnit = "Column integrated divergence of water vapor mass flux(kg m-1s-1)"; break;
                case 161: this.ParameterNameAndUnit = "Column integrated divergence of cloud liquid water mass flux(kg m-1s-1)"; break;
                case 162: this.ParameterNameAndUnit = "Column integrated divergence of cloud ice mass flux(kg m-1s-1)"; break;
                case 163: this.ParameterNameAndUnit = "Column integrated divergence of rain mass flux(kg m-1s-1)"; break;
                case 164: this.ParameterNameAndUnit = "Column integrated divergence of snow mass flux(kg m-1s-1)"; break;
                case 165: this.ParameterNameAndUnit = "Column integrated divergence of total water mass flux(kg m-1s-1)"; break;
                case 166: this.ParameterNameAndUnit = "Column integrated water vapor flux(kg m-1s-1)"; break;
                case 167: this.ParameterNameAndUnit = "Total column supercooled liquid water(kg m-2)"; break;
                case 168: this.ParameterNameAndUnit = "Saturation specific humidity with respect to water(kg m-3)"; break;
                case 169: this.ParameterNameAndUnit = "Total column integrated saturation specific humidity with respect to water(kg m-2)"; break;
                case 170: this.ParameterNameAndUnit = "Mean Mass Diameter of Hail(m)"; break;
                case 171: this.ParameterNameAndUnit = "Estimated Maximum Diameter of Hail(m)"; break;
                case 192: this.ParameterNameAndUnit = "Categorical Rain(Code table 4.222)"; break;
                case 193: this.ParameterNameAndUnit = "Categorical Freezing Rain(Code table 4.222)"; break;
                case 194: this.ParameterNameAndUnit = "Categorical Ice Pellets(Code table 4.222)"; break;
                case 195: this.ParameterNameAndUnit = "Categorical Snow(Code table 4.222)"; break;
                case 196: this.ParameterNameAndUnit = "Convective Precipitation Rate(kg m-2 s-1)"; break;
                case 197: this.ParameterNameAndUnit = "Horizontal Moisture Divergence(kg kg-1 s-1)"; break;
                case 198: this.ParameterNameAndUnit = "Minimum Relative Humidity(%)"; break;
                case 199: this.ParameterNameAndUnit = "Potential Evaporation(kg m-2)"; break;
                case 200: this.ParameterNameAndUnit = "Potential Evaporation Rate(W m-2)"; break;
                case 201: this.ParameterNameAndUnit = "Snow Cover(%)"; break;
                case 202: this.ParameterNameAndUnit = "Rain Fraction of Total Liquid Water(non-dim)"; break;
                case 203: this.ParameterNameAndUnit = "Rime Factor(non-dim)"; break;
                case 204: this.ParameterNameAndUnit = "Total Column Integrated Rain(kg m-2)"; break;
                case 205: this.ParameterNameAndUnit = "Total Column Integrated Snow(kg m-2)"; break;
                case 206: this.ParameterNameAndUnit = "Total Icing Potential Diagnostic(non-dim)"; break;
                case 207: this.ParameterNameAndUnit = "Number concentration for ice particles(non-dim)"; break;
                case 208: this.ParameterNameAndUnit = "Snow temperature(K)"; break;
                case 209: this.ParameterNameAndUnit = "Total column-integrated supercooled liquid water(kg m-2)"; break;
                case 210: this.ParameterNameAndUnit = "Total column-integrated melting ice(kg m-2)"; break;
                case 211: this.ParameterNameAndUnit = "Evaporation - Precipitation(cm/day)"; break;
                case 212: this.ParameterNameAndUnit = "Sublimation (evaporation from snow)(W m-2)"; break;
                case 213: this.ParameterNameAndUnit = "Deep Convective Moistening Rate(kg kg-1 s-1)"; break;
                case 214: this.ParameterNameAndUnit = "Shallow Convective Moistening Rate(kg kg-1 s-1)"; break;
                case 215: this.ParameterNameAndUnit = "Vertical Diffusion Moistening Rate(kg kg-1 s-1)"; break;
                case 216: this.ParameterNameAndUnit = "Condensation Pressure of Parcali Lifted From Indicate Surface(Pa)"; break;
                case 217: this.ParameterNameAndUnit = "Large scale moistening rate(kg kg-1 s-1)"; break;
                case 218: this.ParameterNameAndUnit = "Specific humidity at top of viscous sublayer(kg kg-1)"; break;
                case 219: this.ParameterNameAndUnit = "Maximum specific humidity at 2m(kg kg-1)"; break;
                case 220: this.ParameterNameAndUnit = "Minimum specific humidity at 2m(kg kg-1)"; break;
                case 221: this.ParameterNameAndUnit = "Liquid precipitation (Rainfall)(kg m-2)"; break;
                case 222: this.ParameterNameAndUnit = "Snow temperature, depth-avg(K)"; break;
                case 223: this.ParameterNameAndUnit = "Total precipitation (nearest grid point)(kg m-2)"; break;
                case 224: this.ParameterNameAndUnit = "Convective precipitation (nearest grid point)(kg m-2)"; break;
                case 225: this.ParameterNameAndUnit = "Freezing Rain(kg m-2)"; break;
                case 226: this.ParameterNameAndUnit = "Predominant Weather(Numeric)"; break;
                case 227: this.ParameterNameAndUnit = "Frozen Rain(kg m-2)"; break;
                case 228: this.ParameterNameAndUnit = "Flat Ice Accumulation (FRAM)(kg m-2)"; break;
                case 229: this.ParameterNameAndUnit = "Line Ice Accumulation (FRAM)(kg m-2)"; break;
                case 230: this.ParameterNameAndUnit = "Sleet Accumulation(kg m-2)"; break;
                case 231: this.ParameterNameAndUnit = "Precipitation Potential Index(%)"; break;
                case 232: this.ParameterNameAndUnit = "Probability Cloud Ice Present(%)"; break;
                case 233: this.ParameterNameAndUnit = "Snow Liquid Ratio(kg kg-1)"; break;
                case 234: this.ParameterNameAndUnit = "Precipitation Duration(hour)"; break;
                case 235: this.ParameterNameAndUnit = "Cloud Liquid Mixing Ratio(kg kg-1)"; break;
                case 236: this.ParameterNameAndUnit = "Hail Accumulation(m)"; break;
                case 237: this.ParameterNameAndUnit = "Total Column Integrated Precipitation(kg m-2)"; break;
                case 238: this.ParameterNameAndUnit = "Hourly Maximum of 1-minute Average Precipitation Rate(kg m-2 s-1)"; break;
                case 239: this.ParameterNameAndUnit = "Hourly Maximum of 5-minute Average Precipitation Rate(kg m-2 s-1)"; break;
                case 240: this.ParameterNameAndUnit = "Hourly Maximum of 10-minute Average Precipitation Rate(kg m-2 s-1)"; break;
                case 241: this.ParameterNameAndUnit = "Total Snow(kg m-2)"; break;
                case 242: this.ParameterNameAndUnit = "Relative Humidity with Respect to Precipitable Water(%)"; break;
                case 245: this.ParameterNameAndUnit = "Hourly Maximum of Column Vertical Integrated Graupel on Entire Atmosphere(kg m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 2) { // Momentum
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Wind Direction (from which blowing)(true)"; break;
                case 1: this.ParameterNameAndUnit = "Wind Speed(m s-1)"; break;
                case 2: this.ParameterNameAndUnit = "U-Component of Wind(m s-1)"; break;
                case 3: this.ParameterNameAndUnit = "V-Component of Wind(m s-1)"; break;
                case 4: this.ParameterNameAndUnit = "Stream Function(m2 s-1)"; break;
                case 5: this.ParameterNameAndUnit = "Velocity Potential(m2 s-1)"; break;
                case 6: this.ParameterNameAndUnit = "Montgomery Stream Function(m2 s-2)"; break;
                case 7: this.ParameterNameAndUnit = "Sigma Coordinate Vertical Velocity(s-1)"; break;
                case 8: this.ParameterNameAndUnit = "Vertical Velocity (Pressure)(Pa s-1)"; break;
                case 9: this.ParameterNameAndUnit = "Vertical Velocity (Geometric)(m s-1)"; break;
                case 10: this.ParameterNameAndUnit = "Absolute Vorticity(s-1)"; break;
                case 11: this.ParameterNameAndUnit = "Absolute Divergence(s-1)"; break;
                case 12: this.ParameterNameAndUnit = "Relative Vorticity(s-1)"; break;
                case 13: this.ParameterNameAndUnit = "Relative Divergence(s-1)"; break;
                case 14: this.ParameterNameAndUnit = "Potential Vorticity(K m2 kg-1 s-1)"; break;
                case 15: this.ParameterNameAndUnit = "Vertical U-Component Shear(s-1)"; break;
                case 16: this.ParameterNameAndUnit = "Vertical V-Component Shear(s-1)"; break;
                case 17: this.ParameterNameAndUnit = "Momentum Flux, U-Component(N m-2)"; break;
                case 18: this.ParameterNameAndUnit = "Momentum Flux, V-Component(N m-2)"; break;
                case 19: this.ParameterNameAndUnit = "Wind Mixing Energy(J)"; break;
                case 20: this.ParameterNameAndUnit = "Boundary Layer Dissipation(W m-2)"; break;
                case 21: this.ParameterNameAndUnit = "Maximum Wind Speed *(m s-1)"; break;
                case 22: this.ParameterNameAndUnit = "Wind Speed (Gust)(m s-1)"; break;
                case 23: this.ParameterNameAndUnit = "U-Component of Wind (Gust)(m s-1)"; break;
                case 24: this.ParameterNameAndUnit = "V-Component of Wind (Gust)(m s-1)"; break;
                case 25: this.ParameterNameAndUnit = "Vertical Speed Shear(s-1)"; break;
                case 26: this.ParameterNameAndUnit = "Horizontal Momentum Flux(N m-2)"; break;
                case 27: this.ParameterNameAndUnit = "U-Component Storm Motion(m s-1)"; break;
                case 28: this.ParameterNameAndUnit = "V-Component Storm Motion(m s-1)"; break;
                case 29: this.ParameterNameAndUnit = "Drag Coefficient(Numeric)"; break;
                case 30: this.ParameterNameAndUnit = "Frictional Velocity(m s-1)"; break;
                case 31: this.ParameterNameAndUnit = "Turbulent Diffusion Coefficient for Momentum(m2 s-1)"; break;
                case 32: this.ParameterNameAndUnit = "Eta Coordinate Vertical Velocity(s-1)"; break;
                case 33: this.ParameterNameAndUnit = "Wind Fetch(m)"; break;
                case 34: this.ParameterNameAndUnit = "Normal Wind Component **(m s-1)"; break;
                case 35: this.ParameterNameAndUnit = "Tangential Wind Component **(m s-1)"; break;
                case 36: this.ParameterNameAndUnit = "Amplitude Function for Rossby Wave Envelope for Meridional Wind(m s-1)"; break;
                case 37: this.ParameterNameAndUnit = "Northward Turbulent Surface Stress(N m-2 s)"; break;
                case 38: this.ParameterNameAndUnit = "Eastward Turbulent Surface Stress(N m-2 s)"; break;
                case 39: this.ParameterNameAndUnit = "Eastward Wind Tendency Due to Parameterizations(m s-2)"; break;
                case 40: this.ParameterNameAndUnit = "Northward Wind Tendency Due to Parameterizations(m s-2)"; break;
                case 41: this.ParameterNameAndUnit = "U-Component of Geostrophic Wind(m s-1)"; break;
                case 42: this.ParameterNameAndUnit = "V-Component of Geostrophic Wind(m s-1)"; break;
                case 43: this.ParameterNameAndUnit = "Geostrophic Wind Direction(°)"; break;
                case 44: this.ParameterNameAndUnit = "Geostrophic Wind Speed(m s-1)"; break;
                case 45: this.ParameterNameAndUnit = "Unbalanced Component of Divergence(s-1)"; break;
                case 46: this.ParameterNameAndUnit = "Vorticity Advection(s-2)"; break;
                case 47: this.ParameterNameAndUnit = "Surface roughness for heat(m)"; break;
                case 48: this.ParameterNameAndUnit = "Surface roughness for moisture(m)"; break;
                case 49: this.ParameterNameAndUnit = "Wind stress(N m-2)"; break;
                case 50: this.ParameterNameAndUnit = "Eastward wind stress(N m-2)"; break;
                case 51: this.ParameterNameAndUnit = "Northward wind stress(N m-2)"; break;
                case 52: this.ParameterNameAndUnit = "U-component of wind stress(N m-2)"; break;
                case 53: this.ParameterNameAndUnit = "V-component of wind stress(N m-2)"; break;
                case 54: this.ParameterNameAndUnit = "Natural logarithm of surface roughness length for heat(m)"; break;
                case 55: this.ParameterNameAndUnit = "Natural logarithm of surface roughness length for moisture(m)"; break;
                case 56: this.ParameterNameAndUnit = "U-component of neutral wind(m s-1)"; break;
                case 57: this.ParameterNameAndUnit = "V-component of neutral wind(m s-1)"; break;
                case 58: this.ParameterNameAndUnit = "Magnitude of turbulent surface stress(N m-2)"; break;
                case 59: this.ParameterNameAndUnit = "Vertical divergence(s-1)"; break;
                case 60: this.ParameterNameAndUnit = "Drag thermal coefficient(Numeric)"; break;
                case 61: this.ParameterNameAndUnit = "Drag evaporation coefficient(Numeric)"; break;
                case 62: this.ParameterNameAndUnit = "Eastward turbulent surface stress(N m-2)"; break;
                case 63: this.ParameterNameAndUnit = "Northward turbulent surface stress(N m-2)"; break;
                case 64: this.ParameterNameAndUnit = "Eastward turbulent surface stress due to orographic form drag(N m-2)"; break;
                case 65: this.ParameterNameAndUnit = "Northward turbulent surface stress due to orographic form drag(N m-2)"; break;
                case 66: this.ParameterNameAndUnit = "Eastward turbulent surface stress due to surface roughness(N m-2)"; break;
                case 67: this.ParameterNameAndUnit = "Northward turbulent surface stress due to surface roughness(N m-2)"; break;
                case 68: this.ParameterNameAndUnit = "Convective Gust(m s-1)"; break;
                case 69: this.ParameterNameAndUnit = "Turbulent Gust(m s-1)"; break;
                case 70: this.ParameterNameAndUnit = "Wind Speed Threshold for Wind Erosion(m)"; break;
                case 192: this.ParameterNameAndUnit = "Vertical Speed Shear(s-1)"; break;
                case 193: this.ParameterNameAndUnit = "Horizontal Momentum Flux(N m-2)"; break;
                case 194: this.ParameterNameAndUnit = "U-Component Storm Motion(m s-1)"; break;
                case 195: this.ParameterNameAndUnit = "V-Component Storm Motion(m s-1)"; break;
                case 196: this.ParameterNameAndUnit = "Drag Coefficient(non-dim)"; break;
                case 197: this.ParameterNameAndUnit = "Frictional Velocity(m s-1)"; break;
                case 198: this.ParameterNameAndUnit = "Latitude of U Wind Component of Velocity(deg)"; break;
                case 199: this.ParameterNameAndUnit = "Longitude of U Wind Component of Velocity(deg)"; break;
                case 200: this.ParameterNameAndUnit = "Latitude of V Wind Component of Velocity(deg)"; break;
                case 201: this.ParameterNameAndUnit = "Longitude of V Wind Component of Velocity(deg)"; break;
                case 202: this.ParameterNameAndUnit = "Latitude of Presure Point(deg)"; break;
                case 203: this.ParameterNameAndUnit = "Longitude of Presure Point(deg)"; break;
                case 204: this.ParameterNameAndUnit = "Vertical Eddy Diffusivity Heat exchange(m2 s-1)"; break;
                case 205: this.ParameterNameAndUnit = "Covariance between Meridional and Zonal Components of the wind.(m2 s-2)"; break;
                case 206: this.ParameterNameAndUnit = "Covariance between Temperature and Zonal Components of the wind.(K*m s-1)"; break;
                case 207: this.ParameterNameAndUnit = "Covariance between Temperature and Meridional Components of the wind.(K*m s-1)"; break;
                case 208: this.ParameterNameAndUnit = "Vertical Diffusion Zonal Acceleration(m s-2)"; break;
                case 209: this.ParameterNameAndUnit = "Vertical Diffusion Meridional Acceleration(m s-2)"; break;
                case 210: this.ParameterNameAndUnit = "Gravity wave drag zonal acceleration(m s-2)"; break;
                case 211: this.ParameterNameAndUnit = "Gravity wave drag meridional acceleration(m s-2)"; break;
                case 212: this.ParameterNameAndUnit = "Convective zonal momentum mixing acceleration(m s-2)"; break;
                case 213: this.ParameterNameAndUnit = "Convective meridional momentum mixing acceleration(m s-2)"; break;
                case 214: this.ParameterNameAndUnit = "Tendency of vertical velocity(m s-2)"; break;
                case 215: this.ParameterNameAndUnit = "Omega (Dp/Dt) divide by density(K)"; break;
                case 216: this.ParameterNameAndUnit = "Convective Gravity wave drag zonal acceleration(m s-2)"; break;
                case 217: this.ParameterNameAndUnit = "Convective Gravity wave drag meridional acceleration(m s-2)"; break;
                case 218: this.ParameterNameAndUnit = "Velocity Point Model Surface()"; break;
                case 219: this.ParameterNameAndUnit = "Potential Vorticity (Mass-Weighted)(1/s/m)"; break;
                case 220: this.ParameterNameAndUnit = "Hourly Maximum of Upward Vertical Velocity in the lowest 400hPa(m s-1)"; break;
                case 221: this.ParameterNameAndUnit = "Hourly Maximum of Downward Vertical Velocity in the lowest 400hPa(m s-1)"; break;
                case 222: this.ParameterNameAndUnit = "U Component of Hourly Maximum 10m Wind Speed(m s-1)"; break;
                case 223: this.ParameterNameAndUnit = "V Component of Hourly Maximum 10m Wind Speed(m s-1)"; break;
                case 224: this.ParameterNameAndUnit = "Ventilation Rate(m2 s-1)"; break;
                case 225: this.ParameterNameAndUnit = "Transport Wind Speed(m s-1)"; break;
                case 226: this.ParameterNameAndUnit = "Transport Wind Direction(Deg)"; break;
                case 227: this.ParameterNameAndUnit = "Earliest Reasonable Arrival Time (10% exceedance)(s)"; break;
                case 228: this.ParameterNameAndUnit = "Most Likely Arrival Time (50% exceedance)(s)"; break;
                case 229: this.ParameterNameAndUnit = "Most Likely Departure Time (50% exceedance)(s)"; break;
                case 230: this.ParameterNameAndUnit = "Latest Reasonable Departure Time (90% exceedance)(s)"; break;
                case 231: this.ParameterNameAndUnit = "Tropical Wind Direction(°)"; break;
                case 232: this.ParameterNameAndUnit = "Tropical Wind Speed(m s-1)"; break;
                case 233: this.ParameterNameAndUnit = "Effective Layer Bulk Shear Magnitude (Inflow Base to 50% of EL)(kt)"; break;
                case 234: this.ParameterNameAndUnit = "U Component Effective Layer Bulk Shear (Inflow Base to 50% of EL)(kt)"; break;
                case 235: this.ParameterNameAndUnit = "V Component Effective Layer Bulk Shear (Inflow Base to 50% of EL)(kt)"; break;
                case 236: this.ParameterNameAndUnit = "U Component Bunkers Effective Right Motion(kt)"; break;
                case 237: this.ParameterNameAndUnit = "V Component Bunkers Effective Right Motion(kt)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 3) { // Mass
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Pressure(Pa)"; break;
                case 1: this.ParameterNameAndUnit = "Pressure Reduced to MSL(Pa)"; break;
                case 2: this.ParameterNameAndUnit = "Pressure Tendency(Pa s-1)"; break;
                case 3: this.ParameterNameAndUnit = "ICAO Standard Atmosphere Reference Height(m)"; break;
                case 4: this.ParameterNameAndUnit = "Geopotential(m2 s-2)"; break;
                case 5: this.ParameterNameAndUnit = "Geopotential Height(gpm)"; break;
                case 6: this.ParameterNameAndUnit = "Geometric Height(m)"; break;
                case 7: this.ParameterNameAndUnit = "Standard Deviation of Height(m)"; break;
                case 8: this.ParameterNameAndUnit = "Pressure Anomaly(Pa)"; break;
                case 9: this.ParameterNameAndUnit = "Geopotential Height Anomaly(gpm)"; break;
                case 10: this.ParameterNameAndUnit = "Density(kg m-3)"; break;
                case 11: this.ParameterNameAndUnit = "Altimeter Setting(Pa)"; break;
                case 12: this.ParameterNameAndUnit = "Thickness(m)"; break;
                case 13: this.ParameterNameAndUnit = "Pressure Altitude(m)"; break;
                case 14: this.ParameterNameAndUnit = "Density Altitude(m)"; break;
                case 15: this.ParameterNameAndUnit = "5-Wave Geopotential Height(gpm)"; break;
                case 16: this.ParameterNameAndUnit = "Zonal Flux of Gravity Wave Stress(N m-2)"; break;
                case 17: this.ParameterNameAndUnit = "Meridional Flux of Gravity Wave Stress(N m-2)"; break;
                case 18: this.ParameterNameAndUnit = "Planetary Boundary Layer Height(m)"; break;
                case 19: this.ParameterNameAndUnit = "5-Wave Geopotential Height Anomaly(gpm)"; break;
                case 20: this.ParameterNameAndUnit = "Standard Deviation of Sub-Grid Scale Orography(m)"; break;
                case 21: this.ParameterNameAndUnit = "Angle of Sub-Grid Scale Orography(rad)"; break;
                case 22: this.ParameterNameAndUnit = "Slope of Sub-Grid Scale Orography(Numeric)"; break;
                case 23: this.ParameterNameAndUnit = "Gravity Wave Dissipation(W m-2)"; break;
                case 24: this.ParameterNameAndUnit = "Anisotropy of Sub-Grid Scale Orography(Numeric)"; break;
                case 25: this.ParameterNameAndUnit = "Natural Logarithm of Pressure in Pa(Numeric)"; break;
                case 26: this.ParameterNameAndUnit = "Exner Pressure(Numeric)"; break;
                case 27: this.ParameterNameAndUnit = "Updraught Mass Flux(kg m-2 s-1)"; break;
                case 28: this.ParameterNameAndUnit = "Downdraught Mass Flux(kg m-2 s-1)"; break;
                case 29: this.ParameterNameAndUnit = "Updraught Detrainment Rate(kg m-3 s-1)"; break;
                case 30: this.ParameterNameAndUnit = "Downdraught Detrainment Rate(kg m-3 s-1)"; break;
                case 31: this.ParameterNameAndUnit = "Unbalanced Component of Logarithm of Surface Pressure(-)"; break;
                case 32: this.ParameterNameAndUnit = "Saturation water vapour pressure(Pa)"; break;
                case 33: this.ParameterNameAndUnit = "Geometric altitude above mean sea level(m)"; break;
                case 34: this.ParameterNameAndUnit = "Geometric height above ground level(m)"; break;
                case 35: this.ParameterNameAndUnit = "Column integrated divergence of total mass flux(kg m-2 s-1)"; break;
                case 36: this.ParameterNameAndUnit = "Column integrated eastward total mass flux(kg m-2 s-1)"; break;
                case 37: this.ParameterNameAndUnit = "Column integrated northward total mass flux(kg m-2 s-1)"; break;
                case 38: this.ParameterNameAndUnit = "Standard deviation of filtered subgrid orography(m)"; break;
                case 39: this.ParameterNameAndUnit = "Column integrated mass of atmosphere(kg m-2 s-1)"; break;
                case 40: this.ParameterNameAndUnit = "Column integrated eastward geopotential flux(W m-1)"; break;
                case 41: this.ParameterNameAndUnit = "Column integrated northward geopotential flux(W m-1)"; break;
                case 42: this.ParameterNameAndUnit = "Column integrated divergence of water geopotential flux(W m-2)"; break;
                case 43: this.ParameterNameAndUnit = "Column integrated divergence of geopotential flux(W m-2)"; break;
                case 44: this.ParameterNameAndUnit = "Height of zero-degree wet-bulb temperature(m)"; break;
                case 45: this.ParameterNameAndUnit = "Height of one-degree wet-bulb temperature(m)"; break;
                case 46: this.ParameterNameAndUnit = "Pressure departure from hydrostatic state(Pa)"; break;
                case 192: this.ParameterNameAndUnit = "MSLP (Eta model reduction)(Pa)"; break;
                case 193: this.ParameterNameAndUnit = "5-Wave Geopotential Height(gpm)"; break;
                case 194: this.ParameterNameAndUnit = "Zonal Flux of Gravity Wave Stress(N m-2)"; break;
                case 195: this.ParameterNameAndUnit = "Meridional Flux of Gravity Wave Stress(N m-2)"; break;
                case 196: this.ParameterNameAndUnit = "Planetary Boundary Layer Height(m)"; break;
                case 197: this.ParameterNameAndUnit = "5-Wave Geopotential Height Anomaly(gpm)"; break;
                case 198: this.ParameterNameAndUnit = "MSLP (MAPS System Reduction)(Pa)"; break;
                case 199: this.ParameterNameAndUnit = "3-hr pressure tendency (Std. Atmos. Reduction)(Pa s-1)"; break;
                case 200: this.ParameterNameAndUnit = "Pressure of level from which parcel was lifted(Pa)"; break;
                case 201: this.ParameterNameAndUnit = "X-gradient of Log Pressure(m-1)"; break;
                case 202: this.ParameterNameAndUnit = "Y-gradient of Log Pressure(m-1)"; break;
                case 203: this.ParameterNameAndUnit = "X-gradient of Height(m-1)"; break;
                case 204: this.ParameterNameAndUnit = "Y-gradient of Height(m-1)"; break;
                case 205: this.ParameterNameAndUnit = "Layer Thickness(m)"; break;
                case 206: this.ParameterNameAndUnit = "Natural Log of Surface Pressure(ln (kPa))"; break;
                case 207: this.ParameterNameAndUnit = "Convective updraft mass flux(kg m-2 s-1)"; break;
                case 208: this.ParameterNameAndUnit = "Convective downdraft mass flux(kg m-2 s-1)"; break;
                case 209: this.ParameterNameAndUnit = "Convective detrainment mass flux(kg m-2 s-1)"; break;
                case 210: this.ParameterNameAndUnit = "Mass Point Model Surface()"; break;
                case 211: this.ParameterNameAndUnit = "Geopotential Height (nearest grid point)(gpm)"; break;
                case 212: this.ParameterNameAndUnit = "Pressure (nearest grid point)(Pa)"; break;
                case 213: this.ParameterNameAndUnit = "Orographic Convexity"; break;
                case 214: this.ParameterNameAndUnit = "Orographic Asymmetry, W Component"; break;
                case 215: this.ParameterNameAndUnit = "Orographic Asymmetry, S Component"; break;
                case 216: this.ParameterNameAndUnit = "Orographic Asymmetry, SW Component"; break;
                case 217: this.ParameterNameAndUnit = "Orographic Asymmetry, NW Component"; break;
                case 218: this.ParameterNameAndUnit = "Orographic Length Scale, W Component"; break;
                case 219: this.ParameterNameAndUnit = "Orographic Length Scale, S Component"; break;
                case 220: this.ParameterNameAndUnit = "Orographic Length Scale, SW Component"; break;
                case 221: this.ParameterNameAndUnit = "Orographic Length Scale, NW Component"; break;
                case 222: this.ParameterNameAndUnit = "Effective Surface Height(m)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 4) { // Short wave radiation
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Net Short-Wave Radiation Flux (Surface)*(W m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Net Short-Wave Radiation Flux (Top of Atmosphere)*(W m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Short-Wave Radiation Flux*(W m-2)"; break;
                case 3: this.ParameterNameAndUnit = "Global Radiation Flux(W m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Brightness Temperature(K)"; break;
                case 5: this.ParameterNameAndUnit = "Radiance (with respect to wave number)(W m-1 sr-1)"; break;
                case 6: this.ParameterNameAndUnit = "Radiance (with respect to wavelength)(W m-3 sr-1)"; break;
                case 7: this.ParameterNameAndUnit = "Downward Short-Wave Radiation Flux(W m-2)"; break;
                case 8: this.ParameterNameAndUnit = "Upward Short-Wave Radiation Flux(W m-2)"; break;
                case 9: this.ParameterNameAndUnit = "Net Short Wave Radiation Flux(W m-2)"; break;
                case 10: this.ParameterNameAndUnit = "Photosynthetically Active Radiation(W m-2)"; break;
                case 11: this.ParameterNameAndUnit = "Net Short-Wave Radiation Flux, Clear Sky(W m-2)"; break;
                case 12: this.ParameterNameAndUnit = "Downward UV Radiation(W m-2)"; break;
                case 13: this.ParameterNameAndUnit = "Direct Shortwave Radiation Flux(W m-2)"; break;
                case 14: this.ParameterNameAndUnit = "Diffuse Shortwave Radiation Flux(W m-2)"; break;
                case 15: this.ParameterNameAndUnit = "Upward UV radiation emitted/reflected from the Earth's surface(W m-2)"; break;
                case 50: this.ParameterNameAndUnit = "UV Index (Under Clear Sky)**(Numeric)"; break;
                case 51: this.ParameterNameAndUnit = "UV Index**(W m-2)"; break;
                case 52: this.ParameterNameAndUnit = "Downward Shortwave Radiation Flux, Clear Sky(W m-2)"; break;
                case 53: this.ParameterNameAndUnit = "Upward Shortwave Radiation Flux, Clear Sky(W m-2)"; break;
                case 54: this.ParameterNameAndUnit = "Direct normal shortwave radiation flux(W m-2)"; break;
                case 55: this.ParameterNameAndUnit = "UV visible albedo for diffuse radiation(%)"; break;
                case 56: this.ParameterNameAndUnit = "UV visible albedo for direct radiation(%)"; break;
                case 57: this.ParameterNameAndUnit = "UV visible albedo for direct radiation, geometric component(%)"; break;
                case 58: this.ParameterNameAndUnit = "UV visible albedo for direct radiation, isotropic component(%)"; break;
                case 59: this.ParameterNameAndUnit = "UV visible albedo for direct radiation, volumetric component(%)"; break;
                case 60: this.ParameterNameAndUnit = "Photosynthetically active radiation flux, clear sky(W m-2)"; break;
                case 61: this.ParameterNameAndUnit = "Direct shortwave radiation flux, clear sky(W m-2)"; break;
                case 62: this.ParameterNameAndUnit = "Direct Normal Shortwave Radiation Flux, Clear Sky(W m-2)"; break;
                case 63: this.ParameterNameAndUnit = "Diffuse Shortwave Radiation Flux, Clear Sky(W m-2)"; break;
                case 192: this.ParameterNameAndUnit = "Downward Short-Wave Radiation Flux(W m-2)"; break;
                case 193: this.ParameterNameAndUnit = "Upward Short-Wave Radiation Flux(W m-2)"; break;
                case 194: this.ParameterNameAndUnit = "UV-B Downward Solar Flux(W m-2)"; break;
                case 195: this.ParameterNameAndUnit = "Clear sky UV-B Downward Solar Flux(W m-2)"; break;
                case 196: this.ParameterNameAndUnit = "Clear Sky Downward Solar Flux(W m-2)"; break;
                case 197: this.ParameterNameAndUnit = "Solar Radiative Heating Rate(K s-1)"; break;
                case 198: this.ParameterNameAndUnit = "Clear Sky Upward Solar Flux(W m-2)"; break;
                case 199: this.ParameterNameAndUnit = "Cloud Forcing Net Solar Flux(W m-2)"; break;
                case 200: this.ParameterNameAndUnit = "Visible Beam Downward Solar Flux(W m-2)"; break;
                case 201: this.ParameterNameAndUnit = "Visible Diffuse Downward Solar Flux(W m-2)"; break;
                case 202: this.ParameterNameAndUnit = "Near IR Beam Downward Solar Flux(W m-2)"; break;
                case 203: this.ParameterNameAndUnit = "Near IR Diffuse Downward Solar Flux(W m-2)"; break;
                case 204: this.ParameterNameAndUnit = "Downward Total Radiation Flux(W m-2)"; break;
                case 205: this.ParameterNameAndUnit = "Upward Total Radiation Flux(W m-2)"; break;
                case 206: this.ParameterNameAndUnit = "Diffuse Shortwave Radiation Flux, Clear Sky(W m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 5) { // Long wave radiation
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Net Long-Wave Radiation Flux (Surface)*(W m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Net Long-Wave Radiation Flux (Top of Atmosphere)*(W m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Long-Wave Radiation Flux*(W m-2)"; break;
                case 3: this.ParameterNameAndUnit = "Downward Long-Wave Rad. Flux(W m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Upward Long-Wave Rad. Flux(W m-2)"; break;
                case 5: this.ParameterNameAndUnit = "Net Long-Wave Radiation Flux(W m-2)"; break;
                case 6: this.ParameterNameAndUnit = "Net Long-Wave Radiation Flux, Clear Sky(W m-2)"; break;
                case 7: this.ParameterNameAndUnit = "Brightness Temperature(K)"; break;
                case 8: this.ParameterNameAndUnit = "Downward Longwave Radiation Flux, Clear Sky(W m-2)"; break;
                case 9: this.ParameterNameAndUnit = "Near IR albedo for diffuse radiation(%)"; break;
                case 10: this.ParameterNameAndUnit = "Near IR albedo for direct radiation(%)"; break;
                case 11: this.ParameterNameAndUnit = "Near IR albedo for direct radiation, geometric component(%)"; break;
                case 12: this.ParameterNameAndUnit = "Near IR albedo for direct radiation, isotropic component(%)"; break;
                case 13: this.ParameterNameAndUnit = "Near IR albedo for direct radiation, volumetric component(%)"; break;
                case 192: this.ParameterNameAndUnit = "Downward Long-Wave Rad. Flux(W m-2)"; break;
                case 193: this.ParameterNameAndUnit = "Upward Long-Wave Rad. Flux(W m-2)"; break;
                case 194: this.ParameterNameAndUnit = "Long-Wave Radiative Heating Rate(K s-1)"; break;
                case 195: this.ParameterNameAndUnit = "Clear Sky Upward Long Wave Flux(W m-2)"; break;
                case 196: this.ParameterNameAndUnit = "Clear Sky Downward Long Wave Flux(W m-2)"; break;
                case 197: this.ParameterNameAndUnit = "Cloud Forcing Net Long Wave Flux(W m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 6) { // Cloud
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Cloud Ice(kg m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Total Cloud Cover(%)"; break;
                case 2: this.ParameterNameAndUnit = "Convective Cloud Cover(%)"; break;
                case 3: this.ParameterNameAndUnit = "Low Cloud Cover(%)"; break;
                case 4: this.ParameterNameAndUnit = "Medium Cloud Cover(%)"; break;
                case 5: this.ParameterNameAndUnit = "High Cloud Cover(%)"; break;
                case 6: this.ParameterNameAndUnit = "Cloud Water(kg m-2)"; break;
                case 7: this.ParameterNameAndUnit = "Cloud Amount(%)"; break;
                case 8: this.ParameterNameAndUnit = "Cloud Type(See Table 4.203)"; break;
                case 9: this.ParameterNameAndUnit = "Thunderstorm Maximum Tops(m)"; break;
                case 10: this.ParameterNameAndUnit = "Thunderstorm Coverage(See Table 4.204)"; break;
                case 11: this.ParameterNameAndUnit = "Cloud Base(m)"; break;
                case 12: this.ParameterNameAndUnit = "Cloud Top(m)"; break;
                case 13: this.ParameterNameAndUnit = "Ceiling(m)"; break;
                case 14: this.ParameterNameAndUnit = "Non-Convective Cloud Cover(%)"; break;
                case 15: this.ParameterNameAndUnit = "Cloud Work Function(J kg-1)"; break;
                case 16: this.ParameterNameAndUnit = "Convective Cloud Efficiency(Proportion)"; break;
                case 17: this.ParameterNameAndUnit = "Total Condensate *(kg kg-1)"; break;
                case 18: this.ParameterNameAndUnit = "Total Column-Integrated Cloud Water *(kg m-2)"; break;
                case 19: this.ParameterNameAndUnit = "Total Column-Integrated Cloud Ice *(kg m-2)"; break;
                case 20: this.ParameterNameAndUnit = "Total Column-Integrated Condensate *(kg m-2)"; break;
                case 21: this.ParameterNameAndUnit = "Ice fraction of total condensate(Proportion)"; break;
                case 22: this.ParameterNameAndUnit = "Cloud Cover(%)"; break;
                case 23: this.ParameterNameAndUnit = "Cloud Ice Mixing Ratio *(kg kg-1)"; break;
                case 24: this.ParameterNameAndUnit = "Sunshine(Numeric)"; break;
                case 25: this.ParameterNameAndUnit = "Horizontal Extent of Cumulonimbus (CB)(%)"; break;
                case 26: this.ParameterNameAndUnit = "Height of Convective Cloud Base(m)"; break;
                case 27: this.ParameterNameAndUnit = "Height of Convective Cloud Top(m)"; break;
                case 28: this.ParameterNameAndUnit = "Number Concentration of Cloud Droplets(kg-1)"; break;
                case 29: this.ParameterNameAndUnit = "Number Concentration of Cloud Ice(kg-1)"; break;
                case 30: this.ParameterNameAndUnit = "Number Density of Cloud Droplets(m-3)"; break;
                case 31: this.ParameterNameAndUnit = "Number Density of Cloud Ice(m-3)"; break;
                case 32: this.ParameterNameAndUnit = "Fraction of Cloud Cover(Numeric)"; break;
                case 33: this.ParameterNameAndUnit = "Sunshine Duration(s)"; break;
                case 34: this.ParameterNameAndUnit = "Surface Long Wave Effective Total Cloudiness(Numeric)"; break;
                case 35: this.ParameterNameAndUnit = "Surface Short Wave Effective Total Cloudiness(Numeric)"; break;
                case 36: this.ParameterNameAndUnit = "Fraction of Stratiform Precipitation Cover(Proportion)"; break;
                case 37: this.ParameterNameAndUnit = "Fraction of Convective Precipitation Cover(Proportion)"; break;
                case 38: this.ParameterNameAndUnit = "Mass Density of Cloud Droplets(kg m-3)"; break;
                case 39: this.ParameterNameAndUnit = "Mass Density of Cloud Ice(kg m-3)"; break;
                case 40: this.ParameterNameAndUnit = "Mass Density of Convective Cloud Water Droplets(kg m-3)"; break;
                case 47: this.ParameterNameAndUnit = "Volume Fraction of Cloud Water Droplets(Numeric)"; break;
                case 48: this.ParameterNameAndUnit = "Volume Fraction of Cloud Ice Particles(Numeric)"; break;
                case 49: this.ParameterNameAndUnit = "Volume Fraction of Cloud (Ice and/or Water)(Numeric)"; break;
                case 50: this.ParameterNameAndUnit = "Fog(%)"; break;
                case 51: this.ParameterNameAndUnit = "Sunshine Duration Fraction(Proportion)"; break;
                case 192: this.ParameterNameAndUnit = "Non-Convective Cloud Cover(%)"; break;
                case 193: this.ParameterNameAndUnit = "Cloud Work Function(J kg-1)"; break;
                case 194: this.ParameterNameAndUnit = "Convective Cloud Efficiency(non-dim)"; break;
                case 195: this.ParameterNameAndUnit = "Total Condensate(kg kg-1)"; break;
                case 196: this.ParameterNameAndUnit = "Total Column-Integrated Cloud Water(kg m-2)"; break;
                case 197: this.ParameterNameAndUnit = "Total Column-Integrated Cloud Ice(kg m-2)"; break;
                case 198: this.ParameterNameAndUnit = "Total Column-Integrated Condensate(kg m-2)"; break;
                case 199: this.ParameterNameAndUnit = "Ice fraction of total condensate(non-dim)"; break;
                case 200: this.ParameterNameAndUnit = "Convective Cloud Mass Flux(Pa s-1)"; break;
                case 201: this.ParameterNameAndUnit = "Sunshine Duration(s)"; break;
                case 202: this.ParameterNameAndUnit = "Fog (LWC)(g kg-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 7) { // Thermodynamic stability indices
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Parcel Lifted Index (to 500 hPa)(K)"; break;
                case 1: this.ParameterNameAndUnit = "Best Lifted Index (to 500 hPa)(K)"; break;
                case 2: this.ParameterNameAndUnit = "K Index(K)"; break;
                case 3: this.ParameterNameAndUnit = "KO Index(K)"; break;
                case 4: this.ParameterNameAndUnit = "Total Totals Index(K)"; break;
                case 5: this.ParameterNameAndUnit = "Sweat Index(Numeric)"; break;
                case 6: this.ParameterNameAndUnit = "Convective Available Potential Energy(J kg-1)"; break;
                case 7: this.ParameterNameAndUnit = "Convective Inhibition(J kg-1)"; break;
                case 8: this.ParameterNameAndUnit = "Storm Relative Helicity(m2 s-2)"; break;
                case 9: this.ParameterNameAndUnit = "Energy Helicity Index(Numeric)"; break;
                case 10: this.ParameterNameAndUnit = "Surface Lifted Index(K)"; break;
                case 11: this.ParameterNameAndUnit = "Best (4 layer) Lifted Index(K)"; break;
                case 12: this.ParameterNameAndUnit = "Richardson Number(Numeric)"; break;
                case 13: this.ParameterNameAndUnit = "Showalter Index(K)"; break;
                case 15: this.ParameterNameAndUnit = "Updraft Helicity(m2 s-2)"; break;
                case 16: this.ParameterNameAndUnit = "Bulk Richardson Number(Numeric)"; break;
                case 17: this.ParameterNameAndUnit = "Gradient Richardson Number(Numeric)"; break;
                case 18: this.ParameterNameAndUnit = "Flux Richardson Number(Numeric)"; break;
                case 19: this.ParameterNameAndUnit = "Convective Available Potential Energy - Shear(m2 s-2)"; break;
                case 20: this.ParameterNameAndUnit = "Thunderstorm Intensity Index(See Table 4.246"; break;
                case 21: this.ParameterNameAndUnit = "Storm Severity Index(Numeric(SSI)"; break;
                case 22: this.ParameterNameAndUnit = "Reciprocal Obukhov Length(m-1)"; break;
                case 23: this.ParameterNameAndUnit = "Storm Relative Helicity - Right Moving Storm(J kg-1)"; break;
                case 24: this.ParameterNameAndUnit = "Storm Relative Helicity - Left Moving Storm(J kg-1)"; break;
                case 25: this.ParameterNameAndUnit = "Effective Storm Relative Helicity - Mean Flow(J kg-1)"; break;
                case 26: this.ParameterNameAndUnit = "Effective Storm Relative Helicity - Right Moving Storm(J kg-1)"; break;
                case 27: this.ParameterNameAndUnit = "Effective Storm Relative Helicity - Left Moving Storm(J kg-1)"; break;
                case 192: this.ParameterNameAndUnit = "Surface Lifted Index(K)"; break;
                case 193: this.ParameterNameAndUnit = "Best (4 layer) Lifted Index(K)"; break;
                case 194: this.ParameterNameAndUnit = "Richardson Number(Numeric)"; break;
                case 195: this.ParameterNameAndUnit = "Convective Weather Detection Index()"; break;
                case 196: this.ParameterNameAndUnit = "Ultra Violet Index(W m-2)"; break;
                case 197: this.ParameterNameAndUnit = "Updraft Helicity(m2 s-2)"; break;
                case 198: this.ParameterNameAndUnit = "Leaf Area Index()"; break;
                case 199: this.ParameterNameAndUnit = "Hourly Maximum of Updraft Helicity over Layer 2km to 5 km AGL(m2 s-2)"; break;
                case 200: this.ParameterNameAndUnit = "Hourly Minimum of Updraft Helicity(m2 s-2)"; break;
                case 201: this.ParameterNameAndUnit = "Bourgoiun Negative Energy Layer (surface to freezing level)(J kg-1)"; break;
                case 202: this.ParameterNameAndUnit = "Bourgoiun Positive Energy Layer (2k ft AGL to 400 hPa)(J kg-1)"; break;
                case 203: this.ParameterNameAndUnit = "Downdraft CAPE(J kg-1)"; break;
                case 204: this.ParameterNameAndUnit = "Effective Storm Relative Helicity(m2 s-2)"; break;
                case 205: this.ParameterNameAndUnit = "Enhanced Stretching Potential(Numeric)"; break;
                case 206: this.ParameterNameAndUnit = "Critical Angle(Degree)"; break;
                case 207: this.ParameterNameAndUnit = "Effective Surface Helicity(m2 s-2)"; break;
                case 208: this.ParameterNameAndUnit = "Significant Tornado Parameter with CIN - Effective Layer(numeric)"; break;
                case 209: this.ParameterNameAndUnit = "Significant Hail Parameter(numeric)"; break;
                case 210: this.ParameterNameAndUnit = "Supercell Composite Parameter - Effective Layer(numeric)"; break;
                case 211: this.ParameterNameAndUnit = "Significant Tornado Parameter - Fixed Layer(numeric)"; break;
                case 212: this.ParameterNameAndUnit = "Mixed Layer (100 mb) Virtual LFC(numeric)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 13) { // Aerosols
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Aerosol Type(See Table 4.205)"; break;
                case 192: this.ParameterNameAndUnit = "Particulate matter (coarse)(g m-3)"; break;
                case 193: this.ParameterNameAndUnit = "Particulate matter (fine)(g m-3)"; break;
                case 194: this.ParameterNameAndUnit = "Particulate matter (fine)(log10 (g m-3))"; break;
                case 195: this.ParameterNameAndUnit = "Integrated column particulate matter (fine)(log10 (g m-3))"; break;

                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 14) { // Trace gases
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Total Ozone(DU)"; break;
                case 1: this.ParameterNameAndUnit = "Ozone Mixing Ratio(kg kg-1)"; break;
                case 2: this.ParameterNameAndUnit = "Total Column Integrated Ozone(DU)"; break;
                case 192: this.ParameterNameAndUnit = "Ozone Mixing Ratio(kg kg-1)"; break;
                case 193: this.ParameterNameAndUnit = "Ozone Concentration(ppb)"; break;
                case 194: this.ParameterNameAndUnit = "Categorical Ozone Concentration(Non-Dim)"; break;
                case 195: this.ParameterNameAndUnit = "Ozone Vertical Diffusion(kg kg-1 s-1)"; break;
                case 196: this.ParameterNameAndUnit = "Ozone Production(kg kg-1 s-1)"; break;
                case 197: this.ParameterNameAndUnit = "Ozone Tendency(kg kg-1 s-1)"; break;
                case 198: this.ParameterNameAndUnit = "Ozone Production from Temperature Term(kg kg-1 s-1)"; break;
                case 199: this.ParameterNameAndUnit = "Ozone Production from Column Ozone Term(kg kg-1 s-1)"; break;
                case 200: this.ParameterNameAndUnit = "Ozone Daily Max from 1-hour Average(ppbV)"; break;
                case 201: this.ParameterNameAndUnit = "Ozone Daily Max from 8-hour Average(ppbV)"; break;
                case 202: this.ParameterNameAndUnit = "PM 2.5 Daily Max from 1-hour Average(g m-3)"; break;
                case 203: this.ParameterNameAndUnit = "PM 2.5 Daily Max from 24-hour Average(g m-3)"; break;
                case 204: this.ParameterNameAndUnit = "Acetaldehyde & Higher Aldehydes(ppbV)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 15) { // Radar
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Base Spectrum Width(m s-1)"; break;
                case 1: this.ParameterNameAndUnit = "Base Reflectivity(dB)"; break;
                case 2: this.ParameterNameAndUnit = "Base Radial Velocity(m s-1)"; break;
                case 3: this.ParameterNameAndUnit = "Vertically-Integrated Liquid Water(kg m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Layer Maximum Base Reflectivity(dB)"; break;
                case 5: this.ParameterNameAndUnit = "Precipitation(kg m-2)"; break;
                case 6: this.ParameterNameAndUnit = "Radar Spectra (1)()"; break;
                case 7: this.ParameterNameAndUnit = "Radar Spectra (2)()"; break;
                case 8: this.ParameterNameAndUnit = "Radar Spectra (3)()"; break;
                case 9: this.ParameterNameAndUnit = "Reflectivity of Cloud Droplets(dB)"; break;
                case 10: this.ParameterNameAndUnit = "Reflectivity of Cloud Ice(dB)"; break;
                case 11: this.ParameterNameAndUnit = "Reflectivity of Snow(dB)"; break;
                case 12: this.ParameterNameAndUnit = "Reflectivity of Rain(dB)"; break;
                case 13: this.ParameterNameAndUnit = "Reflectivity of Graupel(dB)"; break;
                case 14: this.ParameterNameAndUnit = "Reflectivity of Hail(dB)"; break;
                case 15: this.ParameterNameAndUnit = "Hybrid Scan Reflectivity(dB)"; break;
                case 16: this.ParameterNameAndUnit = "Hybrid Scan Reflectivity Height(m)"; break;
                case 17: this.ParameterNameAndUnit = "Precipitation Rate(kg m-2 s-1)"; break;
                case 18: this.ParameterNameAndUnit = "Radar Data Quality Index(Proportion)"; break;
                case 19: this.ParameterNameAndUnit = "Radar Data Quality Flag(See Table 4.106)"; break;
                case 20: this.ParameterNameAndUnit = "Layer Maximum Precipitation Rate(kg m-2 s-1)"; break;
                case 192: this.ParameterNameAndUnit = "Vertically-Integrated Liquid Water(kg m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 16) { // Forecast Radar Imagery
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Equivalent radar reflectivity factor for rain(m m6 m-3)"; break;
                case 1: this.ParameterNameAndUnit = "Equivalent radar reflectivity factor for snow(m m6 m-3)"; break;
                case 2: this.ParameterNameAndUnit = "Equivalent radar reflectivity factor for parameterized convection(m m6 m-3)"; break;
                case 3: this.ParameterNameAndUnit = "Echo Top(m)"; break;
                case 4: this.ParameterNameAndUnit = "Reflectivity(dB)"; break;
                case 5: this.ParameterNameAndUnit = "Composite reflectivity(dB)"; break;
                case 6: this.ParameterNameAndUnit = "Precipitation Rate(kg m-2 s-1)"; break;
                case 7: this.ParameterNameAndUnit = "Layer Maximum Precipitation Rate(kg m-2 s-1)"; break;
                case 8: this.ParameterNameAndUnit = "Layer Maximum Reflectivity(dB)"; break;
                case 192: this.ParameterNameAndUnit = "Equivalent radar reflectivity factor for rain(m m6 m-3)"; break;
                case 193: this.ParameterNameAndUnit = "Equivalent radar reflectivity factor for snow(m m6 m-3)"; break;
                case 194: this.ParameterNameAndUnit = "Equivalent radar reflectivity factor for parameterized convection(m m6 m-3)"; break;
                case 195: this.ParameterNameAndUnit = "Reflectivity(dB)"; break;
                case 196: this.ParameterNameAndUnit = "Composite reflectivity(dB)"; break;
                case 197: this.ParameterNameAndUnit = "Echo Top(m)"; break;
                case 198: this.ParameterNameAndUnit = "Hourly Maximum of Simulated Reflectivity at 1 km AGL(dB)"; break;
                case 199: this.ParameterNameAndUnit = "Hourly Maximum of Composite Reflectivity(dB)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }

            else if (this.CategoryOfParametersByProductDiscipline == 17) { // Electrodynamics
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Lightning Strike Density(m-2 s-1)"; break;
                case 1: this.ParameterNameAndUnit = "Lightning Potential Index (LPI)(J kg-1)"; break;
                case 2: this.ParameterNameAndUnit = "Cloud-to-Ground Lightning Flash Density(km-2 day-1)"; break;
                case 3: this.ParameterNameAndUnit = "Cloud-to-Cloud Lightning Flash Density(km-2 day-1)"; break;
                case 4: this.ParameterNameAndUnit = "Total Lightning Flash Density(km-2 day-1)"; break;
                case 5: this.ParameterNameAndUnit = "Subgrid-scale Lightning Potential Index(J kg-1)"; break;
                case 192: this.ParameterNameAndUnit = "Lightning(non-dim)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 18) { // Nuclear/radiology
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Air Concentration of Caesium 137(Bq m-3)"; break;
                case 1: this.ParameterNameAndUnit = "Air Concentration of Iodine 131(Bq m-3)"; break;
                case 2: this.ParameterNameAndUnit = "Air Concentration of Radioactive Pollutant(Bq m-3)"; break;
                case 3: this.ParameterNameAndUnit = "Ground Deposition of Caesium 137(Bq m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Ground Deposition of Iodine 131(Bq m-2)"; break;
                case 5: this.ParameterNameAndUnit = "Ground Deposition of Radioactive Pollutant(Bq m-2)"; break;
                case 6: this.ParameterNameAndUnit = "Time Integrated Air Concentration of Cesium Pollutant(Bq s m-3)"; break;
                case 7: this.ParameterNameAndUnit = "Time Integrated Air Concentration of Iodine Pollutant(Bq s m-3)"; break;
                case 8: this.ParameterNameAndUnit = "Time Integrated Air Concentration of Radioactive Pollutant(Bq s m-3)"; break;
                case 10: this.ParameterNameAndUnit = "Air Concentration(Bq m-3)"; break;
                case 11: this.ParameterNameAndUnit = "Wet Deposition(Bq m-2)"; break;
                case 12: this.ParameterNameAndUnit = "Dry Deposition(Bq m-2)"; break;
                case 13: this.ParameterNameAndUnit = "Total Deposition (Wet + Dry)(Bq m-2)"; break;
                case 14: this.ParameterNameAndUnit = "Specific Activity Concentration(Bq kg-1)"; break;
                case 15: this.ParameterNameAndUnit = "Maximum of Air Concentration in Layer(Bq m-3)"; break;
                case 16: this.ParameterNameAndUnit = "Height of Maximum of Air Concentration(m)"; break;
                case 17: this.ParameterNameAndUnit = "Column Integrated Air Concentration(Bq m-2)"; break;
                case 18: this.ParameterNameAndUnit = "Column Averaged Air Concentration in Layer(Bq m-3)"; break;
                case 19: this.ParameterNameAndUnit = "Deposition activity arrival(s)"; break;
                case 20: this.ParameterNameAndUnit = "Deposition activity ended(s)"; break;
                case 21: this.ParameterNameAndUnit = "Cloud activity arrival(s)"; break;
                case 22: this.ParameterNameAndUnit = "Cloud activity ended(s)"; break;
                case 23: this.ParameterNameAndUnit = "Effective dose rate(nSv h-1)"; break;
                case 24: this.ParameterNameAndUnit = "Thyroid dose rate (adult)(nSv h-1)"; break;
                case 25: this.ParameterNameAndUnit = "Gamma dose rate (adult)(nSv h-1)"; break;
                case 26: this.ParameterNameAndUnit = "Activity emission(Bq s-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 19) { // Physical atmospheric Properties
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Visibility(m)"; break;
                case 1: this.ParameterNameAndUnit = "Albedo(%)"; break;
                case 2: this.ParameterNameAndUnit = "Thunderstorm Probability(%)"; break;
                case 3: this.ParameterNameAndUnit = "Mixed Layer Depth(m)"; break;
                case 4: this.ParameterNameAndUnit = "Volcanic Ash(See Table 4.206)"; break;
                case 5: this.ParameterNameAndUnit = "Icing Top(m)"; break;
                case 6: this.ParameterNameAndUnit = "Icing Base(m)"; break;
                case 7: this.ParameterNameAndUnit = "Icing(See Table 4.207)"; break;
                case 8: this.ParameterNameAndUnit = "Turbulence Top(m)"; break;
                case 9: this.ParameterNameAndUnit = "Turbulence Base(m)"; break;
                case 10: this.ParameterNameAndUnit = "Turbulence(See Table 4.208)"; break;
                case 11: this.ParameterNameAndUnit = "Turbulent Kinetic Energy(J kg-1)"; break;
                case 12: this.ParameterNameAndUnit = "Planetary Boundary Layer Regime(See Table 4.209)"; break;
                case 13: this.ParameterNameAndUnit = "Contrail Intensity(See Table 4.210)"; break;
                case 14: this.ParameterNameAndUnit = "Contrail Engine Type(See Table 4.211)"; break;
                case 15: this.ParameterNameAndUnit = "Contrail Top(m)"; break;
                case 16: this.ParameterNameAndUnit = "Contrail Base(m)"; break;
                case 17: this.ParameterNameAndUnit = "Maximum Snow Albedo(%)"; break;
                case 18: this.ParameterNameAndUnit = "Snow-Free Albedo(%)"; break;
                case 19: this.ParameterNameAndUnit = "Snow Albedo(%)"; break;
                case 20: this.ParameterNameAndUnit = "Icing(%)"; break;
                case 21: this.ParameterNameAndUnit = "In-Cloud Turbulence(%)"; break;
                case 22: this.ParameterNameAndUnit = "Clear Air Turbulence (CAT)(%)"; break;
                case 23: this.ParameterNameAndUnit = "Supercooled Large Droplet Probability(%)"; break;
                case 24: this.ParameterNameAndUnit = "Convective Turbulent Kinetic Energy(J kg-1)"; break;
                case 25: this.ParameterNameAndUnit = "Weather(See Table 4.225)"; break;
                case 26: this.ParameterNameAndUnit = "Convective Outlook(See Table 4.224)"; break;
                case 27: this.ParameterNameAndUnit = "Icing Scenario(See Table 4.227)"; break;
                case 28: this.ParameterNameAndUnit = "Mountain Wave Turbulence (Eddy Dissipation Rate)(m2/3 s-1)"; break;
                case 29: this.ParameterNameAndUnit = "Clear Air Turbulence (CAT) (Eddy Dissipation Rate)(m2/3 s-1)"; break;
                case 30: this.ParameterNameAndUnit = "Eddy Dissipation Parameter(m2/3 s-1)"; break;
                case 31: this.ParameterNameAndUnit = "Maximum of Eddy Dissipation Parameter in Layer(m2/3 s-1)"; break;
                case 32: this.ParameterNameAndUnit = "Highest Freezing Level(m)"; break;
                case 33: this.ParameterNameAndUnit = "Visibility Through Liquid Fog(m)"; break;
                case 34: this.ParameterNameAndUnit = "Visibility Through Ice Fog(m)"; break;
                case 35: this.ParameterNameAndUnit = "Visibility Through Blowing Snow(m)"; break;
                case 36: this.ParameterNameAndUnit = "Presence of Snow Squalls(See Table 4.222)"; break;
                case 37: this.ParameterNameAndUnit = "Icing Severity(See Table 4.228)"; break;
                case 38: this.ParameterNameAndUnit = "Sky transparency index(See Table 4.214)"; break;
                case 39: this.ParameterNameAndUnit = "Seeing index(See Table 4.214)"; break;
                case 40: this.ParameterNameAndUnit = "Snow level(m)"; break;
                case 41: this.ParameterNameAndUnit = "Duct base height(m)"; break;
                case 42: this.ParameterNameAndUnit = "Trapping layer base height(m)"; break;
                case 43: this.ParameterNameAndUnit = "Trapping layer top height(m)"; break;
                case 44: this.ParameterNameAndUnit = "Mean vertical gradient of refractivity inside trapping layer(m-1)"; break;
                case 45: this.ParameterNameAndUnit = "Minimum vertical gradient of refractivity inside trapping layer(m-1)"; break;
                case 46: this.ParameterNameAndUnit = "Net radiation flux(W m-2)"; break;
                case 47: this.ParameterNameAndUnit = "Global irradiance on tilted surfaces(W m-2)"; break;
                case 48: this.ParameterNameAndUnit = "Top of persistent contrails(m)"; break;
                case 49: this.ParameterNameAndUnit = "Base of persistent contrails(m)"; break;
                case 50: this.ParameterNameAndUnit = "Convectively-induced turbulence (CIT) (eddy dissipation rate)(m2/3 s-1)"; break;
                case 51: this.ParameterNameAndUnit = "Visibility Through Precipitation(m)"; break;
                case 52: this.ParameterNameAndUnit = "Hail Kinetic Energy Flux(J m-2 s-1)"; break;
                case 192: this.ParameterNameAndUnit = "Maximum Snow Albedo(%)"; break;
                case 193: this.ParameterNameAndUnit = "Snow-Free Albedo(%)"; break;
                case 194: this.ParameterNameAndUnit = "Slight risk convective outlook(categorical)"; break;
                case 195: this.ParameterNameAndUnit = "Moderate risk convective outlook(categorical)"; break;
                case 196: this.ParameterNameAndUnit = "High risk convective outlook(categorical)"; break;
                case 197: this.ParameterNameAndUnit = "Tornado probability(%)"; break;
                case 198: this.ParameterNameAndUnit = "Hail probability(%)"; break;
                case 199: this.ParameterNameAndUnit = "Wind probability(%)"; break;
                case 200: this.ParameterNameAndUnit = "Significant Tornado probability(%)"; break;
                case 201: this.ParameterNameAndUnit = "Significant Hail probability(%)"; break;
                case 202: this.ParameterNameAndUnit = "Significant Wind probability(%)"; break;
                case 203: this.ParameterNameAndUnit = "Categorical Thunderstorm(Code table 4.222)"; break;
                case 204: this.ParameterNameAndUnit = "Number of mixed layers next to surface(integer)"; break;
                case 205: this.ParameterNameAndUnit = "Flight Category()"; break;
                case 206: this.ParameterNameAndUnit = "Confidence - Ceiling()"; break;
                case 207: this.ParameterNameAndUnit = "Confidence - Visibility()"; break;
                case 208: this.ParameterNameAndUnit = "Confidence - Flight Category()"; break;
                case 209: this.ParameterNameAndUnit = "Low-Level aviation interest()"; break;
                case 210: this.ParameterNameAndUnit = "High-Level aviation interest()"; break;
                case 211: this.ParameterNameAndUnit = "Visible, Black Sky Albedo(%)"; break;
                case 212: this.ParameterNameAndUnit = "Visible, White Sky Albedo(%)"; break;
                case 213: this.ParameterNameAndUnit = "Near IR, Black Sky Albedo(%)"; break;
                case 214: this.ParameterNameAndUnit = "Near IR, White Sky Albedo(%)"; break;
                case 215: this.ParameterNameAndUnit = "Total Probability of Severe Thunderstorms (Days 2,3)(%)"; break;
                case 216: this.ParameterNameAndUnit = "Total Probability of Extreme Severe Thunderstorms (Days 2,3)(%)"; break;
                case 217: this.ParameterNameAndUnit = "Supercooled Large Droplet (SLD) Icing(See Table 4.207)"; break;
                case 218: this.ParameterNameAndUnit = "Radiative emissivity()"; break;
                case 219: this.ParameterNameAndUnit = "Turbulence Potential Forecast Index()"; break;
                case 220: this.ParameterNameAndUnit = "Categorical Severe Thunderstorm(Code table 4.222)"; break;
                case 221: this.ParameterNameAndUnit = "Probability of Convection(%)"; break;
                case 222: this.ParameterNameAndUnit = "Convection Potential(Code table 4.222)"; break;
                case 223: this.ParameterNameAndUnit = "Tornado Conditional Intensity Groups(Numeric)"; break;
                case 224: this.ParameterNameAndUnit = "Hail Conditional Intensity Groups(Numeric)"; break;
                case 225: this.ParameterNameAndUnit = "Wind Conditional Intensity Groups(Numeric)"; break;
                case 226: this.ParameterNameAndUnit = "Total Severe Conditional Intensity Groups(Numeric)"; break;
                case 232: this.ParameterNameAndUnit = "Volcanic Ash Forecast Transport and Dispersion(log10 (kg m-3))"; break;
                case 233: this.ParameterNameAndUnit = "Icing probability(non-dim)"; break;
                case 234: this.ParameterNameAndUnit = "Icing severity(non-dim)"; break;
                case 235: this.ParameterNameAndUnit = "Joint Fire Weather Probability(%)"; break;
                case 236: this.ParameterNameAndUnit = "Snow Level(m)"; break;
                case 237: this.ParameterNameAndUnit = "Dry Thunderstorm Probability(%)"; break;
                case 238: this.ParameterNameAndUnit = "Ellrod Index"; break;
                case 239: this.ParameterNameAndUnit = "Craven-Wiedenfeld Aggregate Severe Parameter(Numeric)"; break;
                case 240: this.ParameterNameAndUnit = "Continuous Icing Severity(non-dim)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 20) { // Atmospheric Chemical Constituents
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Mass Density (Concentration)(kg m-3)"; break;
                case 1: this.ParameterNameAndUnit = "Column-Integrated Mass Density(kg m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Mass Mixing Ratio (Mass Fraction in Air)(kg kg-1)"; break;
                case 3: this.ParameterNameAndUnit = "Atmosphere Emission Mass Flux(kg m-2s-1)"; break;
                case 4: this.ParameterNameAndUnit = "Atmosphere Net Production Mass Flux(kg m-2s-1)"; break;
                case 5: this.ParameterNameAndUnit = "Atmosphere Net Production And Emision Mass Flux(kg m-2s-1)"; break;
                case 6: this.ParameterNameAndUnit = "Surface Dry Deposition Mass Flux(kg m-2s-1)"; break;
                case 7: this.ParameterNameAndUnit = "Surface Wet Deposition Mass Flux(kg m-2s-1)"; break;
                case 8: this.ParameterNameAndUnit = "Atmosphere Re-Emission Mass Flux(kg m-2s-1)"; break;
                case 9: this.ParameterNameAndUnit = "Wet Deposition by Large-Scale Precipitation Mass Flux(kg m-2s-1)"; break;
                case 10: this.ParameterNameAndUnit = "Wet Deposition by Convective Precipitation Mass Flux(kg m-2s-1)"; break;
                case 11: this.ParameterNameAndUnit = "Sedimentation Mass Flux(kg m-2s-1)"; break;
                case 12: this.ParameterNameAndUnit = "Dry Deposition Mass Flux(kg m-2s-1)"; break;
                case 13: this.ParameterNameAndUnit = "Transfer From Hydrophobic to Hydrophilic(kg kg-1s-1)"; break;
                case 14: this.ParameterNameAndUnit = "Transfer From SO2 (Sulphur Dioxide) to SO4 (Sulphate)(kg kg-1s-1)"; break;
                case 15: this.ParameterNameAndUnit = "Dry deposition velocity(m s-1)"; break;
                case 16: this.ParameterNameAndUnit = "Mass mixing ratio with respect to dry air(kg kg-1)"; break;
                case 17: this.ParameterNameAndUnit = "Mass mixing ratio with respect to wet air(kg kg-1)"; break;
                case 18: this.ParameterNameAndUnit = "Potential of hydrogen (pH)(pH)"; break;
                case 19: this.ParameterNameAndUnit = "Loss Rate Due to Reaction with Hydroxyl Radical (OH)(kg kg-1 s-1)"; break;
                case 20: this.ParameterNameAndUnit = "Photolysis Rate(s-1)"; break;
                case 21: this.ParameterNameAndUnit = "Emission Potential(kg m-2 s-1)"; break;
                case 50: this.ParameterNameAndUnit = "Amount in Atmosphere(mol)"; break;
                case 51: this.ParameterNameAndUnit = "Concentration In Air(mol m-3)"; break;
                case 52: this.ParameterNameAndUnit = "Volume Mixing Ratio (Fraction in Air)(mol mol-1)"; break;
                case 53: this.ParameterNameAndUnit = "Chemical Gross Production Rate of Concentration(mol m-3s-1)"; break;
                case 54: this.ParameterNameAndUnit = "Chemical Gross Destruction Rate of Concentration(mol m-3s-1)"; break;
                case 55: this.ParameterNameAndUnit = "Surface Flux(mol m-2s-1)"; break;
                case 56: this.ParameterNameAndUnit = "Changes Of Amount in Atmosphere(mol s-1)"; break;
                case 57: this.ParameterNameAndUnit = "Total Yearly Average Burden of The Atmosphere>(mol)"; break;
                case 58: this.ParameterNameAndUnit = "Total Yearly Average Atmospheric Loss(mol s-1)"; break;
                case 59: this.ParameterNameAndUnit = "Aerosol Number Concentration(m-3)"; break;
                case 60: this.ParameterNameAndUnit = "Aerosol Specific Number Concentration(kg-1)"; break;
                case 61: this.ParameterNameAndUnit = "Maximum of Mass Density(kg m-3)"; break;
                case 62: this.ParameterNameAndUnit = "Height of Mass Density(m)"; break;
                case 63: this.ParameterNameAndUnit = "Column-Averaged Mass Density in Layer(kg m-3)"; break;
                case 64: this.ParameterNameAndUnit = "Mole fraction with respect to dry air(mol mol-1)"; break;
                case 65: this.ParameterNameAndUnit = "Mole fraction with respect to wet air(mol mol-1)"; break;
                case 66: this.ParameterNameAndUnit = "Column-integrated in-cloud scavenging rate by precipitation(kg m-2 s-1)"; break;
                case 67: this.ParameterNameAndUnit = "Column-integrated below-cloud scavenging rate by precipitation(kg m-2 s-1)"; break;
                case 68: this.ParameterNameAndUnit = "Column-integrated release rate from evaporating precipitation(kg m-2 s-1)"; break;
                case 69: this.ParameterNameAndUnit = "Column-integrated in-cloud scavenging rate by large-scale precipitation(kg m-2 s-1)"; break;
                case 70: this.ParameterNameAndUnit = "Column-integrated below-cloud scavenging rate by large-scale precipitation(kg m-2 s-1)"; break;
                case 71: this.ParameterNameAndUnit = "Column-integrated release rate from evaporating large-scale precipitation(kg m-2 s-1)"; break;
                case 72: this.ParameterNameAndUnit = "Column-integrated in-cloud scavenging rate by convective precipitation(kg m-2 s-1)"; break;
                case 73: this.ParameterNameAndUnit = "Column-integrated below-cloud scavenging rate by convective precipitation(kg m-2 s-1)"; break;
                case 74: this.ParameterNameAndUnit = "Column-integrated release rate from evaporating convective precipitation(kg m-2 s-1)"; break;
                case 75: this.ParameterNameAndUnit = "Wildfire flux(kg m-2 s-1)"; break;
                case 76: this.ParameterNameAndUnit = "Emission Rate(kg kg-1 s-1)"; break;
                case 77: this.ParameterNameAndUnit = "Surface Emission flux(kg m-2 s-1)"; break;
                case 78: this.ParameterNameAndUnit = "Column integrated eastward mass flux(kg m-2 s-1)"; break;
                case 79: this.ParameterNameAndUnit = "Column integrated northward mass flux(kg m-2 s-1)"; break;
                case 80: this.ParameterNameAndUnit = "Column integrated divergence of mass flux(kg m-2 s-1)"; break;
                case 81: this.ParameterNameAndUnit = "Column integrated net source(kg m-2 s-1)"; break;
                case 82: this.ParameterNameAndUnit = "Sink mass flux(kg m-2 s-1)"; break;
                case 83: this.ParameterNameAndUnit = "Source mass flux(kg m-2 s-1)"; break;
                case 84: this.ParameterNameAndUnit = "Volume-mean total column mixing ratio(mol mol-1)"; break;
                case 100: this.ParameterNameAndUnit = "Surface Area Density (Aerosol)(m-1)"; break;
                case 101: this.ParameterNameAndUnit = "Vertical Visual Range(m)"; break;
                case 102: this.ParameterNameAndUnit = "Aerosol Optical Thickness(Numeric)"; break;
                case 103: this.ParameterNameAndUnit = "Single Scattering Albedo(Numeric)"; break;
                case 104: this.ParameterNameAndUnit = "Asymmetry Factor(Numeric)"; break;
                case 105: this.ParameterNameAndUnit = "Aerosol Extinction Coefficient(m-1)"; break;
                case 106: this.ParameterNameAndUnit = "Aerosol Absorption Coefficient(m-1)"; break;
                case 107: this.ParameterNameAndUnit = "Aerosol Lidar Backscatter from Satellite(m-1sr-1)"; break;
                case 108: this.ParameterNameAndUnit = "Aerosol Lidar Backscatter from the Ground(m-1sr-1)"; break;
                case 109: this.ParameterNameAndUnit = "Aerosol Lidar Extinction from Satellite(m-1)"; break;
                case 110: this.ParameterNameAndUnit = "Aerosol Lidar Extinction from the Ground(m-1)"; break;
                case 112: this.ParameterNameAndUnit = "Absorption Aerosol Optical Thickness(Numeric)"; break;
                case 113: this.ParameterNameAndUnit = "Aerosol Backscatter Coefficient(m-1 sr-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 21) { // Thermodynamic Properties
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Column Integrated Potential + Internal Energy(J m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Column Integrated Kinetic Energy(J m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Column Integrated Total Energy(J m-2)"; break;
                case 3: this.ParameterNameAndUnit = "Column Integrated Enthalpy(J m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Column Integrated Water Enthalpy(J m-2)"; break;
                case 5: this.ParameterNameAndUnit = "Column Integrated Eastward Enthalpy Flux(W m-1)"; break;
                case 6: this.ParameterNameAndUnit = "Column Integrated Northward Enthalpy Flux(W m-1)"; break;
                case 7: this.ParameterNameAndUnit = "Column Integrated Eastward Potential Energy Flux(W m-1)"; break;
                case 8: this.ParameterNameAndUnit = "Column Integrated Northward Potential Energy Flux(W m-1)"; break;
                case 9: this.ParameterNameAndUnit = "Column Integrated Eastward Kinetic Energy Flux(W m-1)"; break;
                case 10: this.ParameterNameAndUnit = "Column Integrated Northward Kinetic Energy Flux(W m-1)"; break;
                case 11: this.ParameterNameAndUnit = "Column Integrated Eastward Total Energy Flux(W m-1)"; break;
                case 12: this.ParameterNameAndUnit = "Column Integrated Northward Total Energy Flux(W m-1)"; break;
                case 13: this.ParameterNameAndUnit = "Divergence of Column Integrated Enthalpy Flux(W m-1)"; break;
                case 14: this.ParameterNameAndUnit = "Divergence of Column Integrated Potential Energy Flux(W m-1)"; break;
                case 15: this.ParameterNameAndUnit = "Divergence of Column Integrated Water Potential Energy Flux(W m-1)"; break;
                case 16: this.ParameterNameAndUnit = "Divergence of Column Integrated Kinetic Energy Flux(W m-1)"; break;
                case 17: this.ParameterNameAndUnit = "Divergence of Column Integrated Total Energy Flux(W m-1)"; break;
                case 18: this.ParameterNameAndUnit = "Divergence of Column Integrated Water Enthalpy Flux(W m-1)"; break;
                case 19: this.ParameterNameAndUnit = "Column Integrated Eastward Heat Flux(W m-1)"; break;
                case 20: this.ParameterNameAndUnit = "Column Integrated Northward Heat Flux(W m-1)"; break;
                case 21: this.ParameterNameAndUnit = "Column Integrated Potential+Internal+Latent Energy(J m-2)"; break;
                case 22: this.ParameterNameAndUnit = "Eady Growth Rate(day-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 22) { // Drought Indicies
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Standard Precipitation Index (SPI)(dimensionless)"; break;
                case 1: this.ParameterNameAndUnit = "Standardized Precipitation Evapotranspiration Index (SPEI)(dimensionless)"; break;
                case 2: this.ParameterNameAndUnit = "Standardized Streamflow Index (SSFI)(dimensionless)"; break;
                case 3: this.ParameterNameAndUnit = "Standardized Reservoir Supply Index (SRSI)(dimensionless)"; break;
                case 4: this.ParameterNameAndUnit = "Standardized Water-level Index (SWI)(dimensionless)"; break;
                case 5: this.ParameterNameAndUnit = "Standardized Snowmelt and Rain Index (SMRI)(dimensionless)"; break;
                case 6: this.ParameterNameAndUnit = "Streamflow Drought Index (SDI)(dimensionless)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 190) { // CCITT IA5 string
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Arbitrary Text String(CCITTIA5)"; break;

                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 191) { // Miscellaneous
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Seconds prior to initial reference time (defined in Section 1)(s)"; break;
                case 1: this.ParameterNameAndUnit = "Geographical Latitude(N)"; break;
                case 2: this.ParameterNameAndUnit = "Geographical Longitude(E)"; break;
                case 3: this.ParameterNameAndUnit = "Days Since Last Observation(d)"; break;
                case 4: this.ParameterNameAndUnit = "Tropical cyclone density track(Numeric)"; break;
                case 5: this.ParameterNameAndUnit = "Hurricane track in spatiotemporal vicinity(boolean)"; break;
                case 6: this.ParameterNameAndUnit = "Tropical storm track in spatiotemporal vicinity(boolean)"; break;
                case 7: this.ParameterNameAndUnit = "Tropical depression track in spatiotemporal vicinity(boolean)"; break;
                case 192: this.ParameterNameAndUnit = "Latitude (-90 to 90)()"; break;
                case 193: this.ParameterNameAndUnit = "East Longitude (0 to 360)()"; break;
                case 194: this.ParameterNameAndUnit = "Seconds prior to initial reference time(s)"; break;
                case 195: this.ParameterNameAndUnit = "Model Layer number (From bottom up)()"; break;
                case 196: this.ParameterNameAndUnit = "Latitude (nearest neighbor) (-90 to 90)()"; break;
                case 197: this.ParameterNameAndUnit = "East Longitude (nearest neighbor) (0 to 360)()"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 192) { // Covariance
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 1: this.ParameterNameAndUnit = "Covariance between zonal and meridional components of the wind. Defined as [uv]-[u][v], where [] indicates the mean over the indicated time span.(m2/s2)"; break;
                case 2: this.ParameterNameAndUnit = "Covariance between zonal component of the wind and temperature. Defined as [uT]-[u][T], where [] indicates the mean over the indicated time span.(K*m/s)"; break;
                case 3: this.ParameterNameAndUnit = "Covariance between meridional component of the wind and temperature. Defined as [vT]-[v][T], where [] indicates the mean over the indicated time span.(K*m/s)"; break;
                case 4: this.ParameterNameAndUnit = "Covariance between temperature and vertical component of the wind. Defined as [wT]-[w][T], where [] indicates the mean over the indicated time span.(K*m/s)"; break;
                case 5: this.ParameterNameAndUnit = "Covariance between zonal and zonal components of the wind. Defined as [uu]-[u][u], where [] indicates the mean over the indicated time span.(m2/s2)"; break;
                case 6: this.ParameterNameAndUnit = "Covariance between meridional and meridional components of the wind. Defined as [vv]-[v][v], where [] indicates the mean over the indicated time span.(m2/s2)"; break;
                case 7: this.ParameterNameAndUnit = "Covariance between specific humidity and zonal components of the wind. Defined as [uq]-[u][q], where [] indicates the mean over the indicated time span.(kg/kg*m/s)"; break;
                case 8: this.ParameterNameAndUnit = "Covariance between specific humidity and meridional components of the wind. Defined as [vq]-[v][q], where [] indicates the mean over the indicated time span.(kg/kg*m/s)"; break;
                case 9: this.ParameterNameAndUnit = "Covariance between temperature and vertical components of the wind. Defined as [T]-[][T], where [] indicates the mean over the indicated time span.(K*Pa/s)"; break;
                case 10: this.ParameterNameAndUnit = "Covariance between specific humidity and vertical components of the wind. Defined as [q]-[][q], where [] indicates the mean over the indicated time span.(kg/kg*Pa/s)"; break;
                case 11: this.ParameterNameAndUnit = "Covariance between surface pressure and surface pressure. Defined as [Psfc]-[Psfc][Psfc], where [] indicates the mean over the indicated time span.(Pa*Pa)"; break;
                case 12: this.ParameterNameAndUnit = "Covariance between specific humidity and specific humidy. Defined as [qq]-[q][q], where [] indicates the mean over the indicated time span.(kg/kg*kg/kg)"; break;
                case 13: this.ParameterNameAndUnit = "Covariance between vertical and vertical components of the wind. Defined as []-[][], where [] indicates the mean over the indicated time span.(Pa2/s2)"; break;
                case 14: this.ParameterNameAndUnit = "Covariance between temperature and temperature. Defined as [TT]-[T][T], where [] indicates the mean over the indicated time span.(K*K)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
          }
          else if (this.DisciplineOfProcessedData == 1) { // Hydrological
            if (this.CategoryOfParametersByProductDiscipline == 0) { // Hydrology Basic
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Flash Flood Guidance (Encoded as an accumulation over a floating subinterval of time between the reference time and valid time)(kg m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Flash Flood Runoff (Encoded as an accumulation over a floating subinterval of time)(kg m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Remotely Sensed Snow Cover(See Table 4.215)"; break;
                case 3: this.ParameterNameAndUnit = "Elevation of Snow Covered Terrain(See Table 4.216)"; break;
                case 4: this.ParameterNameAndUnit = "Snow Water Equivalent Percent of Normal(%)"; break;
                case 5: this.ParameterNameAndUnit = "Baseflow-Groundwater Runoff(kg m-2)"; break;
                case 6: this.ParameterNameAndUnit = "Storm Surface Runoff(kg m-2)"; break;
                case 7: this.ParameterNameAndUnit = "Discharge from Rivers or Streams(m3 s-1)"; break;
                case 8: this.ParameterNameAndUnit = "Group Water Upper Storage(kg m-2)"; break;
                case 9: this.ParameterNameAndUnit = "Group Water Lower Storage(kg m-2)"; break;
                case 10: this.ParameterNameAndUnit = "Side Flow into River Channel(m3 s-1 m-1)"; break;
                case 11: this.ParameterNameAndUnit = "River Storage of Water(m3)"; break;
                case 12: this.ParameterNameAndUnit = "Flood Plain Storage of Water(m3)"; break;
                case 13: this.ParameterNameAndUnit = "Depth of Water on Soil Surface(kg m-2)"; break;
                case 14: this.ParameterNameAndUnit = "Upstream Accumulated Precipitation(kg m-2)"; break;
                case 15: this.ParameterNameAndUnit = "Upstream Accumulated Snow Melt(kg m-2)"; break;
                case 16: this.ParameterNameAndUnit = "Percolation Rate(kg m-2 s-1)"; break;
                case 17: this.ParameterNameAndUnit = "River outflow of water(m3 s-1)"; break;
                case 18: this.ParameterNameAndUnit = "Floodplain outflow of water(m3 s-1)"; break;
                case 19: this.ParameterNameAndUnit = "Floodpath outflow of water(m3 s-1)"; break;
                case 20: this.ParameterNameAndUnit = "Water on surface(kg m-2)"; break;
                case 21: this.ParameterNameAndUnit = "Water Surface Elevation(m)"; break;
                case 22: this.ParameterNameAndUnit = "Groundwater Return Flow Rate(m3 s-1)"; break;
                case 23: this.ParameterNameAndUnit = "River and Floodplain Storage(m3)"; break;
                case 24: this.ParameterNameAndUnit = "Depth Averaged River Velocity(m s-1)"; break;
                case 192: this.ParameterNameAndUnit = "Baseflow-Groundwater Runoff(kg m-2)"; break;
                case 193: this.ParameterNameAndUnit = "Storm Surface Runoff(kg m-2)"; break;
                case 194: this.ParameterNameAndUnit = "Flood Hazard Outlook"; break;
                case 196: this.ParameterNameAndUnit = "Area Hydrologic Discussion"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 1) { // Hydrology Probabilities
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Conditional percent precipitation amount fractile for an overall period (encoded as an accumulation)(kg m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Percent Precipitation in a sub-period of an overall period (encoded as a percent accumulation over the sub-period)(%)"; break;
                case 2: this.ParameterNameAndUnit = "Probability of 0.01 inch of precipitation (POP)(%)"; break;
                case 192: this.ParameterNameAndUnit = "Probability of Freezing Precipitation(%)"; break;
                case 193: this.ParameterNameAndUnit = "Probability of Frozen Precipitation(%)"; break;
                case 194: this.ParameterNameAndUnit = "Probability of precipitation exceeding flash flood guidance values(%)"; break;
                case 195: this.ParameterNameAndUnit = "Probability of Wetting Rain, exceeding in 0.10 in a given time period(%)"; break;
                case 196: this.ParameterNameAndUnit = "Binary Probability of Precipitation Exceeding Average Recurrence Intervals (ARI)(see Code table 4.222)"; break;
                case 197: this.ParameterNameAndUnit = "Binary Probability of Precipitation Exceeding Flash Flood Guidance Values(see Code table 4.222)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 2) { // Inland Water and Sediment Properties
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Water Depth(m)"; break;
                case 1: this.ParameterNameAndUnit = "Water Temperature(K)"; break;
                case 2: this.ParameterNameAndUnit = "Water Fraction(Proportion)"; break;
                case 3: this.ParameterNameAndUnit = "Sediment Thickness(m)"; break;
                case 4: this.ParameterNameAndUnit = "Sediment Temperature(K)"; break;
                case 5: this.ParameterNameAndUnit = "Ice Thickness(m)"; break;
                case 6: this.ParameterNameAndUnit = "Ice Temperature(K)"; break;
                case 7: this.ParameterNameAndUnit = "Ice Cover(Proportion)"; break;
                case 8: this.ParameterNameAndUnit = "Land Cover (0=water, 1=land)(Proportion)"; break;
                case 9: this.ParameterNameAndUnit = "Shape Factor with Respect to Salinity Profile()"; break;
                case 10: this.ParameterNameAndUnit = "Shape Factor with Respect to Temperature Profile in Thermocline()"; break;
                case 11: this.ParameterNameAndUnit = "Attenuation Coefficient of Water with Respect to Solar Attenuation Coefficient of Water with Respect to Solar Radiation(m-1)"; break;
                case 12: this.ParameterNameAndUnit = "Salinity(kg kg-1)"; break;
                case 13: this.ParameterNameAndUnit = "Cross Sectional Area of Flow in Channel(m2)"; break;
                case 14: this.ParameterNameAndUnit = "Snow Temperature(K)"; break;
                case 15: this.ParameterNameAndUnit = "Lake Depth(m)"; break;
                case 16: this.ParameterNameAndUnit = "River Depth(m)"; break;
                case 17: this.ParameterNameAndUnit = "Floodplain Depth(m)"; break;
                case 18: this.ParameterNameAndUnit = "Floodplain Flooded Fraction(Proportion)"; break;
                case 19: this.ParameterNameAndUnit = "Floodplain Flooded Area(m2)"; break;
                case 20: this.ParameterNameAndUnit = "River Fraction(Proportion)"; break;
                case 21: this.ParameterNameAndUnit = "River Area(m2)"; break;
                case 22: this.ParameterNameAndUnit = "Fraction of river coverage plus river related flooding(Proportion)"; break;
                case 23: this.ParameterNameAndUnit = "Area of river coverage plus river related flooding(m2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
          }
          else if (this.DisciplineOfProcessedData == 2) { // Land surface
            if (this.CategoryOfParametersByProductDiscipline == 0) { // Vegetation/Biomass
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Land Cover (0=sea, 1=land)(Proportion)"; break;
                case 1: this.ParameterNameAndUnit = "Surface Roughness(m)"; break;
                case 2: this.ParameterNameAndUnit = "Soil Temperature ***(K)"; break;
                case 3: this.ParameterNameAndUnit = "Soil Moisture Content*(kg m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Vegetation(%)"; break;
                case 5: this.ParameterNameAndUnit = "Water Runoff(kg m-2)"; break;
                case 6: this.ParameterNameAndUnit = "Evapotranspiration(kg-2 s-1)"; break;
                case 7: this.ParameterNameAndUnit = "Model Terrain Height(m)"; break;
                case 8: this.ParameterNameAndUnit = "Land Use(See Table 4.212)"; break;
                case 9: this.ParameterNameAndUnit = "Volumetric Soil Moisture Content**(Proportion)"; break;
                case 10: this.ParameterNameAndUnit = "Ground Heat Flux*(W m-2)"; break;
                case 11: this.ParameterNameAndUnit = "Moisture Availability(%)"; break;
                case 12: this.ParameterNameAndUnit = "Exchange Coefficient(kg m-2 s-1)"; break;
                case 13: this.ParameterNameAndUnit = "Plant Canopy Surface Water(kg m-2)"; break;
                case 14: this.ParameterNameAndUnit = "Blackadar's Mixing Length Scale(m)"; break;
                case 15: this.ParameterNameAndUnit = "Canopy Conductance(m s-1)"; break;
                case 16: this.ParameterNameAndUnit = "Minimal Stomatal Resistance(s m-1)"; break;
                case 17: this.ParameterNameAndUnit = "Wilting Point*(Proportion)"; break;
                case 18: this.ParameterNameAndUnit = "Solar parameter in canopy conductance(Proportion)"; break;
                case 19: this.ParameterNameAndUnit = "Temperature parameter in canopy(Proportion)"; break;
                case 20: this.ParameterNameAndUnit = "Humidity parameter in canopy conductance(Proportion)"; break;
                case 21: this.ParameterNameAndUnit = "Soil moisture parameter in canopy conductance(Proportion)"; break;
                case 22: this.ParameterNameAndUnit = "Soil Moisture ***(kg m-3)"; break;
                case 23: this.ParameterNameAndUnit = "Column-Integrated Soil Water ***(kg m-2)"; break;
                case 24: this.ParameterNameAndUnit = "Heat Flux(W m-2)"; break;
                case 25: this.ParameterNameAndUnit = "Volumetric Soil Moisture(m3 m-3)"; break;
                case 26: this.ParameterNameAndUnit = "Wilting Point(kg m-3)"; break;
                case 27: this.ParameterNameAndUnit = "Volumetric Wilting Point(m3 m-3)"; break;
                case 28: this.ParameterNameAndUnit = "Leaf Area Index(Numeric)"; break;
                case 29: this.ParameterNameAndUnit = "Evergreen Forest(Numeric)"; break;
                case 30: this.ParameterNameAndUnit = "Deciduous Forest(Numeric)"; break;
                case 31: this.ParameterNameAndUnit = "Normalized Differential Vegetation Index (NDVI)(Numeric)"; break;
                case 32: this.ParameterNameAndUnit = "Root Depth of Vegetation(m)"; break;
                case 33: this.ParameterNameAndUnit = "Water Runoff and Drainage(kg m-2)"; break;
                case 34: this.ParameterNameAndUnit = "Surface Water Runoff(kg m-2)"; break;
                case 35: this.ParameterNameAndUnit = "Tile Class(See Table 4.243)"; break;
                case 36: this.ParameterNameAndUnit = "Tile Fraction(Proportion)"; break;
                case 37: this.ParameterNameAndUnit = "Tile Percentage(%)"; break;
                case 38: this.ParameterNameAndUnit = "Soil Volumetric Ice Content (Water Equivalent)(m3 m-3)"; break;
                case 39: this.ParameterNameAndUnit = "Evapotranspiration Rate(kg m-2 s-1)"; break;
                case 40: this.ParameterNameAndUnit = "Potential Evapotranspiration Rate(kg m-2 s-1)"; break;
                case 41: this.ParameterNameAndUnit = "Snow Melt Rate(kg m-2 s-1)"; break;
                case 42: this.ParameterNameAndUnit = "Water Runoff and Drainage Rate(kg m-2 s-1)"; break;
                case 43: this.ParameterNameAndUnit = "Drainage Direction(See Table 4.250)"; break;
                case 44: this.ParameterNameAndUnit = "Upstream Area(m2)"; break;
                case 45: this.ParameterNameAndUnit = "Wetland Cover(Proportion)"; break;
                case 46: this.ParameterNameAndUnit = "Wetland Type(See Table 4.239)"; break;
                case 47: this.ParameterNameAndUnit = "Irrigation Cover(Proportion)"; break;
                case 48: this.ParameterNameAndUnit = "C4 Crop Cover(Proportion)"; break;
                case 49: this.ParameterNameAndUnit = "C4 Grass Cover(Proportion)"; break;
                case 50: this.ParameterNameAndUnit = "Skin Resovoir Content(kg m-2)"; break;
                case 51: this.ParameterNameAndUnit = "Surface Runoff Rate(kg m-2 s-1)"; break;
                case 52: this.ParameterNameAndUnit = "Subsurface Runoff Rate(kg m-2 s-1)"; break;
                case 53: this.ParameterNameAndUnit = "Low-Vegetation Cover(Proportion)"; break;
                case 54: this.ParameterNameAndUnit = "High-Vegetation Cover(Proportion)"; break;
                case 55: this.ParameterNameAndUnit = "Leaf Area Index (Low-Vegetation)(m2 m-2)"; break;
                case 56: this.ParameterNameAndUnit = "Leaf Area Index (High-Vegetation)(m2 m-2)"; break;
                case 57: this.ParameterNameAndUnit = "Type of Low-Vegetation(See Table 4.234)"; break;
                case 58: this.ParameterNameAndUnit = "Type of High-Vegetation(See Table 4.234)"; break;
                case 59: this.ParameterNameAndUnit = "Net Ecosystem Exchange Flux(kg-2 s-1)"; break;
                case 60: this.ParameterNameAndUnit = "Gross Primary Production Flux(kg-2 s-1)"; break;
                case 61: this.ParameterNameAndUnit = "Ecosystem Respiration Flux(kg-2 s-1)"; break;
                case 62: this.ParameterNameAndUnit = "Emissivity(Proportion)"; break;
                case 63: this.ParameterNameAndUnit = "Canopy air temperature(K)"; break;
                case 192: this.ParameterNameAndUnit = "Volumetric Soil Moisture Content(Fraction)"; break;
                case 193: this.ParameterNameAndUnit = "Ground Heat Flux(W m-2)"; break;
                case 194: this.ParameterNameAndUnit = "Moisture Availability(%)"; break;
                case 195: this.ParameterNameAndUnit = "Exchange Coefficient((kg m-3) (m s-1))"; break;
                case 196: this.ParameterNameAndUnit = "Plant Canopy Surface Water(kg m-2)"; break;
                case 197: this.ParameterNameAndUnit = "Blackadars Mixing Length Scale(m)"; break;
                case 198: this.ParameterNameAndUnit = "Vegetation Type(Integer (0-13))"; break;
                case 199: this.ParameterNameAndUnit = "Canopy Conductance(m s-1)"; break;
                case 200: this.ParameterNameAndUnit = "Minimal Stomatal Resistance(s m-1)"; break;
                case 201: this.ParameterNameAndUnit = "Wilting Point(Fraction)"; break;
                case 202: this.ParameterNameAndUnit = "Solar parameter in canopy conductance(Fraction)"; break;
                case 203: this.ParameterNameAndUnit = "Temperature parameter in canopy conductance(Fraction)"; break;
                case 204: this.ParameterNameAndUnit = "Humidity parameter in canopy conductance(Fraction)"; break;
                case 205: this.ParameterNameAndUnit = "Soil moisture parameter in canopy conductance(Fraction)"; break;
                case 206: this.ParameterNameAndUnit = "Rate of water dropping from canopy to ground()"; break;
                case 207: this.ParameterNameAndUnit = "Ice-free water surface(%)"; break;
                case 208: this.ParameterNameAndUnit = "Surface exchange coefficients for T and Q divided by delta z(m s-1)"; break;
                case 209: this.ParameterNameAndUnit = "Surface exchange coefficients for U and V divided by delta z(m s-1)"; break;
                case 210: this.ParameterNameAndUnit = "Vegetation canopy temperature(K)"; break;
                case 211: this.ParameterNameAndUnit = "Surface water storage(Kg m-2)"; break;
                case 212: this.ParameterNameAndUnit = "Liquid soil moisture content (non-frozen)(Kg m-2)"; break;
                case 213: this.ParameterNameAndUnit = "Open water evaporation (standing water)(W m-2)"; break;
                case 214: this.ParameterNameAndUnit = "Groundwater recharge(Kg m-2)"; break;
                case 215: this.ParameterNameAndUnit = "Flood plain recharge(Kg m-2)"; break;
                case 216: this.ParameterNameAndUnit = "Roughness length for heat(m)"; break;
                case 217: this.ParameterNameAndUnit = "Normalized Difference Vegetation Index()"; break;
                case 218: this.ParameterNameAndUnit = "Land-sea coverage (nearest neighbor) [land=1,sea=0]()"; break;
                case 219: this.ParameterNameAndUnit = "Asymptotic mixing length scale(m)"; break;
                case 220: this.ParameterNameAndUnit = "Water vapor added by precip assimilation(Kg m-2)"; break;
                case 221: this.ParameterNameAndUnit = "Water condensate added by precip assimilation(Kg m-2)"; break;
                case 222: this.ParameterNameAndUnit = "Water Vapor Flux Convergance (Vertical Int)(Kg m-2)"; break;
                case 223: this.ParameterNameAndUnit = "Water Condensate Flux Convergance (Vertical Int)(Kg m-2)"; break;
                case 224: this.ParameterNameAndUnit = "Water Vapor Zonal Flux (Vertical Int)(Kg m-2)"; break;
                case 225: this.ParameterNameAndUnit = "Water Vapor Meridional Flux (Vertical Int)(Kg m-2)"; break;
                case 226: this.ParameterNameAndUnit = "Water Condensate Zonal Flux (Vertical Int)(Kg m-2)"; break;
                case 227: this.ParameterNameAndUnit = "Water Condensate Meridional Flux (Vertical Int)(Kg m-2)"; break;
                case 228: this.ParameterNameAndUnit = "Aerodynamic conductance(m s-1)"; break;
                case 229: this.ParameterNameAndUnit = "Canopy water evaporation(W m-2)"; break;
                case 230: this.ParameterNameAndUnit = "Transpiration(W m-2)"; break;
                case 231: this.ParameterNameAndUnit = "Seasonally Minimum Green Vegetation Fraction (over 1-year period)(%)"; break;
                case 232: this.ParameterNameAndUnit = "Seasonally Maximum Green Vegetation Fraction (over 1-year period)(%)"; break;
                case 233: this.ParameterNameAndUnit = "Land Fraction(Fraction)"; break;
                case 234: this.ParameterNameAndUnit = "Lake Fraction(Fraction)"; break;
                case 235: this.ParameterNameAndUnit = "Precipitation Advected Heat Flux(W m-2)"; break;
                case 236: this.ParameterNameAndUnit = "Water Storage in Aquifer(kg m-2)"; break;
                case 237: this.ParameterNameAndUnit = "Evaporation of Intercepted Water(kg m-2)"; break;
                case 238: this.ParameterNameAndUnit = "Plant Transpiration(kg m-2)"; break;
                case 239: this.ParameterNameAndUnit = "Soil Surface Evaporation(kg m-2)"; break;
                case 240: this.ParameterNameAndUnit = "Mixing Length Scale(m)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 1) { // Agricultural/aquacultural special products
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 192: this.ParameterNameAndUnit = "Cold Advisory for Newborn Livestock()"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 3) { // Soil
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Soil Type(See Table 4.213)"; break;
                case 1: this.ParameterNameAndUnit = "Upper Layer Soil Temperature*(K)"; break;
                case 2: this.ParameterNameAndUnit = "Upper Layer Soil Moisture*(kg m-3)"; break;
                case 3: this.ParameterNameAndUnit = "Lower Layer Soil Moisture*(kg m-3)"; break;
                case 4: this.ParameterNameAndUnit = "Bottom Layer Soil Temperature*(K)"; break;
                case 5: this.ParameterNameAndUnit = "Liquid Volumetric Soil Moisture (non-frozen)**(Proportion)"; break;
                case 6: this.ParameterNameAndUnit = "Number of Soil Layers in Root Zone(Numeric)"; break;
                case 7: this.ParameterNameAndUnit = "Transpiration Stress-onset (soil moisture)**(Proportion)"; break;
                case 8: this.ParameterNameAndUnit = "Direct Evaporation Cease (soil moisture)**(Proportion)"; break;
                case 9: this.ParameterNameAndUnit = "Soil Porosity**(Proportion)"; break;
                case 10: this.ParameterNameAndUnit = "Liquid Volumetric Soil Moisture (Non-Frozen)(m3 m-3)"; break;
                case 11: this.ParameterNameAndUnit = "Volumetric Transpiration Stree-Onset(Soil Moisture)(m3 m-3)"; break;
                case 12: this.ParameterNameAndUnit = "Transpiration Stree-Onset(Soil Moisture)(kg m-3)"; break;
                case 13: this.ParameterNameAndUnit = "Volumetric Direct Evaporation Cease(Soil Moisture)(m3 m-3)"; break;
                case 14: this.ParameterNameAndUnit = "Direct Evaporation Cease(Soil Moisture)(kg m-3)"; break;
                case 15: this.ParameterNameAndUnit = "Soil Porosity(m3 m-3)"; break;
                case 16: this.ParameterNameAndUnit = "Volumetric Saturation Of Soil Moisture(m3 m-3)"; break;
                case 17: this.ParameterNameAndUnit = "Saturation Of Soil Moisture(kg m-3)"; break;
                case 18: this.ParameterNameAndUnit = "Soil Temperature(K)"; break;
                case 19: this.ParameterNameAndUnit = "Soil Moisture(kg m-3)"; break;
                case 20: this.ParameterNameAndUnit = "Column-Integrated Soil Moisture(kg m-2)"; break;
                case 21: this.ParameterNameAndUnit = "Soil Ice(kg m-3)"; break;
                case 22: this.ParameterNameAndUnit = "Column-Integrated Soil Ice(kg m-2)"; break;
                case 23: this.ParameterNameAndUnit = "Liquid Water in Snow Pack(kg m-2)"; break;
                case 24: this.ParameterNameAndUnit = "Frost Index(kg day-1)"; break;
                case 25: this.ParameterNameAndUnit = "Snow Depth at Elevation Bands(kg m-2)"; break;
                case 26: this.ParameterNameAndUnit = "Soil Heat Flux(W m-2)"; break;
                case 27: this.ParameterNameAndUnit = "Soil Depth(m)"; break;
                case 28: this.ParameterNameAndUnit = "Snow Temperature(K)"; break;
                case 29: this.ParameterNameAndUnit = "Ice Temperature(K)"; break;
                case 30: this.ParameterNameAndUnit = "Soil Wetness Index(Numeric)"; break;
                case 192: this.ParameterNameAndUnit = "Liquid Volumetric Soil Moisture (non Frozen)(Proportion)"; break;
                case 193: this.ParameterNameAndUnit = "Number of Soil Layers in Root Zone(non-dim)"; break;
                case 194: this.ParameterNameAndUnit = "Surface Slope Type(Index)"; break;
                case 195: this.ParameterNameAndUnit = "Transpiration Stress-onset (soil moisture)(Proportion)"; break;
                case 196: this.ParameterNameAndUnit = "Direct Evaporation Cease (soil moisture)(Proportion)"; break;
                case 197: this.ParameterNameAndUnit = "Soil Porosity(Proportion)"; break;
                case 198: this.ParameterNameAndUnit = "Direct Evaporation from Bare Soil(W m-2)"; break;
                case 199: this.ParameterNameAndUnit = "Land Surface Precipitation Accumulation(kg m-2)"; break;
                case 200: this.ParameterNameAndUnit = "Bare Soil Surface Skin temperature(K)"; break;
                case 201: this.ParameterNameAndUnit = "Average Surface Skin Temperature(K)"; break;
                case 202: this.ParameterNameAndUnit = "Effective Radiative Skin Temperature(K)"; break;
                case 203: this.ParameterNameAndUnit = "Field Capacity(Fraction)"; break;
                case 204: this.ParameterNameAndUnit = "Soil Moisture Availability In The Top Soil Layer(%)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 4) { // Fire Weather
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Fire Outlook(See Table 4.224)"; break;
                case 1: this.ParameterNameAndUnit = "Fire Outlook Due to Dry Thunderstorm(See Table 4.224)"; break;
                case 2: this.ParameterNameAndUnit = "Haines Index(Numeric)"; break;
                case 3: this.ParameterNameAndUnit = "Fire Burned Area(%)"; break;
                case 4: this.ParameterNameAndUnit = "Fosberg Index(Numeric)"; break;
                case 5: this.ParameterNameAndUnit = "Forest Fire Weather Index (as defined by the Canadian Forest Service)(Numeric)"; break;
                case 6: this.ParameterNameAndUnit = "Fine Fuel Moisture Code (as defined by the Canadian Forest Service)(Numeric)"; break;
                case 7: this.ParameterNameAndUnit = "Duff Moisture Code (as defined by the Canadian Forest Service)(Numeric)"; break;
                case 8: this.ParameterNameAndUnit = "Drought Code (as defined by the Canadian Forest Service)(Numeric)"; break;
                case 9: this.ParameterNameAndUnit = "Initial Fire Spread Index (as defined by the Canadian Forest Service)(Numeric)"; break;
                case 10: this.ParameterNameAndUnit = "Fire Buildup Index (as defined by the Canadian Forest Service)(Numeric)"; break;
                case 11: this.ParameterNameAndUnit = "Fire Daily Severity Rating (as defined by the Canadian Forest Service)(Numeric)"; break;
                case 12: this.ParameterNameAndUnit = "Keetch-Byram Drought Index(Numeric)"; break;
                case 13: this.ParameterNameAndUnit = "Drought Factor (as defined by the Australian Forest Service)(Numeric)"; break;
                case 14: this.ParameterNameAndUnit = "Rate of Spread (as defined by the Australian Forest Service)(m s-1)"; break;
                case 15: this.ParameterNameAndUnit = "Fire Danger index (as defined by the Australian Forest Service)(Numeric)"; break;
                case 16: this.ParameterNameAndUnit = "Spread Component (as defined by the US Forest Service National Fire Danger Rating System)(Numeric)"; break;
                case 17: this.ParameterNameAndUnit = "Burning Index (as defined by the US Forest Service National Fire Danger Rating System)(Numeric)"; break;
                case 18: this.ParameterNameAndUnit = "Ignition Component (as defined by the US Forest Service National Fire Danger Rating System)(%)"; break;
                case 19: this.ParameterNameAndUnit = "Energy Release Component (as defined by the US Forest Service National Fire Danger Rating System)(J m-2)"; break;
                case 20: this.ParameterNameAndUnit = "Burning Area(%)"; break;
                case 21: this.ParameterNameAndUnit = "Burnable Area(%)"; break;
                case 22: this.ParameterNameAndUnit = "Unburnable Area(%)"; break;
                case 23: this.ParameterNameAndUnit = "Fuel Load(kg m-2)"; break;
                case 24: this.ParameterNameAndUnit = "Combustion Completeness(%)"; break;
                case 25: this.ParameterNameAndUnit = "Fuel Moisture Content(kg kg-1)"; break;
                case 26: this.ParameterNameAndUnit = "Wildfire Potential (as defined by the US NOAA Global Systems Laboratory)(Numeric)"; break;
                case 27: this.ParameterNameAndUnit = "Live Leaf Fuel Load(kg m-2)"; break;
                case 28: this.ParameterNameAndUnit = "Live Wood Fuel Load(kg m-2)"; break;
                case 29: this.ParameterNameAndUnit = "Dead Leaf Fuel Load(kg m-2)"; break;
                case 30: this.ParameterNameAndUnit = "Dead Wood Fuel Load(kg m-2)"; break;
                case 31: this.ParameterNameAndUnit = "Live Fuel Moisture Content(kg kg-1)"; break;
                case 32: this.ParameterNameAndUnit = "Fine Dead Leaf Moisture Content(kg kg-1)"; break;
                case 33: this.ParameterNameAndUnit = "Dense Dead Leaf Moisture Content(kg kg-1)"; break;
                case 34: this.ParameterNameAndUnit = "Fine Dead Wood Moisture Content(kg kg-1)"; break;
                case 35: this.ParameterNameAndUnit = "Dense Dead Wood Moisture Content(kg kg-1)"; break;
                case 36: this.ParameterNameAndUnit = "Fire Radiative Power(W)"; break;
                case 37: this.ParameterNameAndUnit = "Live Fuel Moisture Content in Low Vegetation(kg kg-1)"; break;
                case 38: this.ParameterNameAndUnit = "Live Fuel Moisture Content in High Vegetation(kg kg-1)"; break;
                case 39: this.ParameterNameAndUnit = "Mean Height of Maximum Injection(m)"; break;
                case 40: this.ParameterNameAndUnit = "Injection Height(m)"; break;
                case 41: this.ParameterNameAndUnit = "Plume Bottom Height(m)"; break;
                case 42: this.ParameterNameAndUnit = "Plume Top Height(m)"; break;
                case 43: this.ParameterNameAndUnit = "Probability of Fire Detection(%)"; break;
                case 44: this.ParameterNameAndUnit = "Probability of Ignition from Lightning(%)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 5) { // Glaciers and Inland Ice
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Glacier Cover(Proportion)"; break;
                case 1: this.ParameterNameAndUnit = "Glacier Temperature(K)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 6) { // Urban Areas
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Urban Cover(Proportion)"; break;
                case 1: this.ParameterNameAndUnit = "Road Cover(Proportion)"; break;
                case 2: this.ParameterNameAndUnit = "Building Cover(Proportion)"; break;
                case 3: this.ParameterNameAndUnit = "Building Height(m)"; break;
                case 4: this.ParameterNameAndUnit = "Vertical-to-Horizontal Area Fraction(m2 m-2)"; break;
                case 5: this.ParameterNameAndUnit = "Standard Deviation of Building Height(m)"; break;
                case 6: this.ParameterNameAndUnit = "Distance Downward from Roof Surface(m)"; break;
                case 7: this.ParameterNameAndUnit = "Distance Inward from Outer Wall Surface(m)"; break;
                case 8: this.ParameterNameAndUnit = "Distance Downward from Road Surface(m)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 7) { // Thermodynamic Properties
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Heat Net Flux(W m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Latent Heat Net Flux(W m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Sensible Heat Net Flux(W m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
          }
          else if (this.DisciplineOfProcessedData == 3) { // Satellite Remote Sensing Products (formerly "Space Products")
            if (this.CategoryOfParametersByProductDiscipline == 0) { // Image format
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Scaled Radiance(Numeric)"; break;
                case 1: this.ParameterNameAndUnit = "Scaled Albedo(Numeric)"; break;
                case 2: this.ParameterNameAndUnit = "Scaled Brightness Temperature(Numeric)"; break;
                case 3: this.ParameterNameAndUnit = "Scaled Precipitable Water(Numeric)"; break;
                case 4: this.ParameterNameAndUnit = "Scaled Lifted Index(Numeric)"; break;
                case 5: this.ParameterNameAndUnit = "Scaled Cloud Top Pressure(Numeric)"; break;
                case 6: this.ParameterNameAndUnit = "Scaled Skin Temperature(Numeric)"; break;
                case 7: this.ParameterNameAndUnit = "Cloud Mask(See Table 4.217)"; break;
                case 8: this.ParameterNameAndUnit = "Pixel scene type(See Table 4.218)"; break;
                case 9: this.ParameterNameAndUnit = "Fire Detection Indicator(See Table 4.223)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 1) { // Quantitative
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Estimated Precipitation(kg m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Instantaneous Rain Rate(kg m-2 s-1)"; break;
                case 2: this.ParameterNameAndUnit = "Cloud Top Height(m)"; break;
                case 3: this.ParameterNameAndUnit = "Cloud Top Height Quality Indicator(Code table 4.219)"; break;
                case 4: this.ParameterNameAndUnit = "Estimated u-Component of Wind(m s-1)"; break;
                case 5: this.ParameterNameAndUnit = "Estimated v-Component of Wind(m s-1)"; break;
                case 6: this.ParameterNameAndUnit = "Number Of Pixels Used(Numeric)"; break;
                case 7: this.ParameterNameAndUnit = "Solar Zenith Angle()"; break;
                case 8: this.ParameterNameAndUnit = "Relative Azimuth Angle()"; break;
                case 9: this.ParameterNameAndUnit = "Reflectance in 0.6 Micron Channel(%)"; break;
                case 10: this.ParameterNameAndUnit = "Reflectance in 0.8 Micron Channel(%)"; break;
                case 11: this.ParameterNameAndUnit = "Reflectance in 1.6 Micron Channel(%)"; break;
                case 12: this.ParameterNameAndUnit = "Reflectance in 3.9 Micron Channel(%)"; break;
                case 13: this.ParameterNameAndUnit = "Atmospheric Divergence(s-1)"; break;
                case 14: this.ParameterNameAndUnit = "Cloudy Brightness Temperature(K)"; break;
                case 15: this.ParameterNameAndUnit = "Clear Sky Brightness Temperature(K)"; break;
                case 16: this.ParameterNameAndUnit = "Cloudy Radiance (with respect to wave number)(W m-1 sr-1)"; break;
                case 17: this.ParameterNameAndUnit = "Clear Sky Radiance (with respect to wave number)(W m-1 sr-1)"; break;
                case 19: this.ParameterNameAndUnit = "Wind Speed(m s-1)"; break;
                case 20: this.ParameterNameAndUnit = "Aerosol Optical Thickness at 0.635 m()"; break;
                case 21: this.ParameterNameAndUnit = "Aerosol Optical Thickness at 0.810 m()"; break;
                case 22: this.ParameterNameAndUnit = "Aerosol Optical Thickness at 1.640 m()"; break;
                case 23: this.ParameterNameAndUnit = "Angstrom Coefficient()"; break;
                case 24: this.ParameterNameAndUnit = "Cosine of the Solar Zenith Angle(Numeric)"; break;
                case 27: this.ParameterNameAndUnit = "Bidirectional Reflecance Factor(Numeric)"; break;
                case 28: this.ParameterNameAndUnit = "Brightness Temperature(K)"; break;
                case 29: this.ParameterNameAndUnit = "Scaled Radiance(Numeric)"; break;
                case 30: this.ParameterNameAndUnit = "Reflectance in 0.4 Micron Channel(%)"; break;
                case 31: this.ParameterNameAndUnit = "Cloudy reflectance(%)"; break;
                case 32: this.ParameterNameAndUnit = "Clear reflectance(%)"; break;
                case 98: this.ParameterNameAndUnit = "Correlation coefficient between MPE rain rates for the co-located IR data and the microwave data rain rates(Numeric)"; break;
                case 99: this.ParameterNameAndUnit = "Standard deviation between MPE rain rates for the co-located IR data and the microwave data rain rates(Numeric)"; break;
                case 192: this.ParameterNameAndUnit = "Scatterometer Estimated U Wind Component(m s-1)"; break;
                case 193: this.ParameterNameAndUnit = "Scatterometer Estimated V Wind Component(m s-1)"; break;
                case 194: this.ParameterNameAndUnit = "Scatterometer Wind Quality()"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 2) { // Cloud Properties
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Clear Sky Probability(%)"; break;
                case 1: this.ParameterNameAndUnit = "Cloud Top Temperature(K)"; break;
                case 2: this.ParameterNameAndUnit = "Cloud Top Pressure(Pa)"; break;
                case 3: this.ParameterNameAndUnit = "Cloud Type(See Table 4.218)"; break;
                case 4: this.ParameterNameAndUnit = "Cloud Phase(See Table 4.218)"; break;
                case 5: this.ParameterNameAndUnit = "Cloud Optical Depth(Numeric)"; break;
                case 6: this.ParameterNameAndUnit = "Cloud Particle Effective Radius(m)"; break;
                case 7: this.ParameterNameAndUnit = "Cloud Liquid Water Path(kg m-2)"; break;
                case 8: this.ParameterNameAndUnit = "Cloud Ice Water Path(kg m-2)"; break;
                case 9: this.ParameterNameAndUnit = "Cloud Albedo(Numeric)"; break;
                case 10: this.ParameterNameAndUnit = "Cloud Emissivity(Numeric)"; break;
                case 11: this.ParameterNameAndUnit = "Effective Absorption Optical Depth Ratio(Numeric)"; break;
                case 30: this.ParameterNameAndUnit = "Measurement cost(Numeric)"; break;
                case 31: this.ParameterNameAndUnit = "Upper layer cloud optical depth(Numeric)"; break;
                case 32: this.ParameterNameAndUnit = "Upper layer cloud top pressure(Pa)"; break;
                case 33: this.ParameterNameAndUnit = "Upper layer cloud effective radius(m)"; break;
                case 34: this.ParameterNameAndUnit = "Error in upper layer cloud optical depth(Numeric)"; break;
                case 35: this.ParameterNameAndUnit = "Error in upper layer cloud top pressure(Pa)"; break;
                case 36: this.ParameterNameAndUnit = "Error in upper layer cloud effective radius(m)"; break;
                case 37: this.ParameterNameAndUnit = "Lower layer cloud optical depth(Numeric)"; break;
                case 38: this.ParameterNameAndUnit = "Lower layer cloud top pressure(Pa)"; break;
                case 39: this.ParameterNameAndUnit = "Error in lower layer cloud optical depth(Numeric)"; break;
                case 40: this.ParameterNameAndUnit = "Error in lower layer cloud top pressure(Pa)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 3) { // Flight Rules Conditions
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Probability of Encountering Marginal Visual Flight Rules Conditions(%)"; break;
                case 1: this.ParameterNameAndUnit = "Probability of Encountering Low Instrument Flight Rules Conditions(%)"; break;
                case 2: this.ParameterNameAndUnit = "Probability of Encountering Instrument Flight Rules Conditions(%)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 4) { // Volcanic Ash
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Volcanic Ash Probability(%)"; break;
                case 1: this.ParameterNameAndUnit = "Volcanic Ash Cloud Top Temperature(K)"; break;
                case 2: this.ParameterNameAndUnit = "Volcanic Ash Cloud Top Pressure(Pa)"; break;
                case 3: this.ParameterNameAndUnit = "Volcanic Ash Cloud Top Height(m)"; break;
                case 4: this.ParameterNameAndUnit = "Volcanic Ash Cloud Emissity(Numeric)"; break;
                case 5: this.ParameterNameAndUnit = "Volcanic Ash Effective Absorption Depth Ratio(Numeric)"; break;
                case 6: this.ParameterNameAndUnit = "Volcanic Ash Cloud Optical Depth(Numeric)"; break;
                case 7: this.ParameterNameAndUnit = "Volcanic Ash Column Density(kg m-2)"; break;
                case 8: this.ParameterNameAndUnit = "Volcanic Ash Particle Effective Radius(m)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 5) { // Sea Surface Temperature
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Interface Sea Surface Temperature(K)"; break;
                case 1: this.ParameterNameAndUnit = "Skin Sea Surface Temperature(K)"; break;
                case 2: this.ParameterNameAndUnit = "Sub-Skin Sea Surface Temperature(K)"; break;
                case 3: this.ParameterNameAndUnit = "Foundation Sea Surface Temperature(K)"; break;
                case 4: this.ParameterNameAndUnit = "Estimated bias between Sea Surface Temperature and Standard(K)"; break;
                case 5: this.ParameterNameAndUnit = "Estimated bias Standard Deviation between Sea Surface Temperature and Standard(K)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 6) { // Solar Radiation
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Global Solar Irradiance(W m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Global Solar Exposure(J m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Direct Solar Irradiance(W m-2)"; break;
                case 3: this.ParameterNameAndUnit = "Direct Solar Exposure(J m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Diffuse Solar Irradiance(W m-2)"; break;
                case 5: this.ParameterNameAndUnit = "Diffuse Solar Exposure(J m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 192) { // Forecast Satellite Imagery
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 12, Channel 2(K)"; break;
                case 1: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 12, Channel 3(K)"; break;
                case 2: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 12, Channel 4(K)"; break;
                case 3: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 12, Channel 6(K)"; break;
                case 4: this.ParameterNameAndUnit = "Simulated Brightness Counts for GOES 12, Channel 3(Byte)"; break;
                case 5: this.ParameterNameAndUnit = "Simulated Brightness Counts for GOES 12, Channel 4(Byte)"; break;
                case 6: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 11, Channel 2(K)"; break;
                case 7: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 11, Channel 3(K)"; break;
                case 8: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 11, Channel 4(K)"; break;
                case 9: this.ParameterNameAndUnit = "Simulated Brightness Temperature for GOES 11, Channel 5(K)"; break;
                case 10: this.ParameterNameAndUnit = "Simulated Brightness Temperature for AMSRE on Aqua, Channel 9(K)"; break;
                case 11: this.ParameterNameAndUnit = "Simulated Brightness Temperature for AMSRE on Aqua, Channel 10(K)"; break;
                case 12: this.ParameterNameAndUnit = "Simulated Brightness Temperature for AMSRE on Aqua, Channel 11(K)"; break;
                case 13: this.ParameterNameAndUnit = "Simulated Brightness Temperature for AMSRE on Aqua, Channel 12(K)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
          }
          else if (this.DisciplineOfProcessedData == 4) { // Space Weather
            if (this.CategoryOfParametersByProductDiscipline == 0) { // Temperature
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Temperature(K)"; break;
                case 1: this.ParameterNameAndUnit = "Electron Temperature(K)"; break;
                case 2: this.ParameterNameAndUnit = "Proton Temperature(K)"; break;
                case 3: this.ParameterNameAndUnit = "Ion Temperature(K)"; break;
                case 4: this.ParameterNameAndUnit = "Parallel Temperature(K)"; break;
                case 5: this.ParameterNameAndUnit = "Perpendicular Temperature(K)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 1) { // Momentum
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Velocity Magnitude (Speed)(m s-1)"; break;
                case 1: this.ParameterNameAndUnit = "1st Vector Component of Velocity (Coordinate system dependent)(m s-1)"; break;
                case 2: this.ParameterNameAndUnit = "2nd Vector Component of Velocity (Coordinate system dependent)(m s-1)"; break;
                case 3: this.ParameterNameAndUnit = "3rd Vector Component of Velocity (Coordinate system dependent)(m s-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 2) { // Charged Particle Mass and Number
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Particle Number Density(m-3)"; break;
                case 1: this.ParameterNameAndUnit = "Electron Density(m-3)"; break;
                case 2: this.ParameterNameAndUnit = "Proton Density(m-3)"; break;
                case 3: this.ParameterNameAndUnit = "Ion Density(m-3)"; break;
                case 4: this.ParameterNameAndUnit = "Vertical Total Electron Content(TECU)"; break;
                case 5: this.ParameterNameAndUnit = "HF Absorption Frequency(Hz)"; break;
                case 6: this.ParameterNameAndUnit = "HF Absorption(dB)"; break;
                case 7: this.ParameterNameAndUnit = "Spread F(m)"; break;
                case 8: this.ParameterNameAndUnit = "h'F(m)"; break;
                case 9: this.ParameterNameAndUnit = "Critical Frequency(Hz)"; break;
                case 10: this.ParameterNameAndUnit = "Maximal Usable Frequency (MUF)(Hz)"; break;
                case 11: this.ParameterNameAndUnit = "Peak Height (hm)(m)"; break;
                case 12: this.ParameterNameAndUnit = "Peak Density(m-3)"; break;
                case 13: this.ParameterNameAndUnit = "Equivalent Slab Thickness (tau)(km)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 3) { // Electric and Magnetic Fields
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Magnetic Field Magnitude(T)"; break;
                case 1: this.ParameterNameAndUnit = "1st Vector Component of Magnetic Field(T)"; break;
                case 2: this.ParameterNameAndUnit = "2nd Vector Component of Magnetic Field(T)"; break;
                case 3: this.ParameterNameAndUnit = "3rd Vector Component of Magnetic Field(T)"; break;
                case 4: this.ParameterNameAndUnit = "Electric Field Magnitude(V m-1)"; break;
                case 5: this.ParameterNameAndUnit = "1st Vector Component of Electric Field(V m-1)"; break;
                case 6: this.ParameterNameAndUnit = "2nd Vector Component of Electric Field(V m-1)"; break;
                case 7: this.ParameterNameAndUnit = "3rd Vector Component of Electric Field(V m-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 4) { // Energetic Particles
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Proton Flux (Differential)((m2 s sr eV)-1)"; break;
                case 1: this.ParameterNameAndUnit = "Proton Flux (Integral)((m2 s sr)-1)"; break;
                case 2: this.ParameterNameAndUnit = "Electron Flux (Differential)((m2 s sr eV)-1)"; break;
                case 3: this.ParameterNameAndUnit = "Electron Flux (Integral)((m2 s sr)-1)"; break;
                case 4: this.ParameterNameAndUnit = "Heavy Ion Flux (Differential)((m2 s sr eV / nuc)-1)"; break;
                case 5: this.ParameterNameAndUnit = "Heavy Ion Flux (iIntegral)((m2 s sr)-1)"; break;
                case 6: this.ParameterNameAndUnit = "Cosmic Ray Neutron Flux(h-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }

            else if (this.CategoryOfParametersByProductDiscipline == 5) { // Waves
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Amplitude(dB)"; break;
                case 1: this.ParameterNameAndUnit = "Phase(rad)"; break;
                case 2: this.ParameterNameAndUnit = "Frequency(Hz)"; break;
                case 3: this.ParameterNameAndUnit = "Wavelength(m)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 6) { // Solar Electromagnetic Emissions
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Integrated Solar Irradiance(W m-2)"; break;
                case 1: this.ParameterNameAndUnit = "Solar X-ray Flux (XRS Long)(W m-2)"; break;
                case 2: this.ParameterNameAndUnit = "Solar X-ray Flux (XRS Short)(W m-2)"; break;
                case 3: this.ParameterNameAndUnit = "Solar EUV Irradiance(W m-2)"; break;
                case 4: this.ParameterNameAndUnit = "Solar Spectral Irradiance(W m-2 nm-1)"; break;
                case 5: this.ParameterNameAndUnit = "F10.7(W m-2 Hz-1)"; break;
                case 6: this.ParameterNameAndUnit = "Solar Radio Emissions(W m-2 Hz-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 7) { // Terrestrial Electromagnetic Emissions
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Limb Intensity(J m-2 s-1)"; break;
                case 1: this.ParameterNameAndUnit = "Disk Intensity(J m-2 s-1)"; break;
                case 2: this.ParameterNameAndUnit = "Disk Intensity Day(J m-2 s-1)"; break;
                case 3: this.ParameterNameAndUnit = "Disk Intensity Night(J m-2 s-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 8) { // Imagery
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "X-Ray Radiance(W sr-1 m-2)"; break;
                case 1: this.ParameterNameAndUnit = "EUV Radiance(W sr-1 m-2)"; break;
                case 2: this.ParameterNameAndUnit = "H-Alpha Radiance(W sr-1 m-2)"; break;
                case 3: this.ParameterNameAndUnit = "White Light Radiance(W sr-1 m-2)"; break;
                case 4: this.ParameterNameAndUnit = "CaII-K Radiance(W sr-1 m-2)"; break;
                case 5: this.ParameterNameAndUnit = "White Light Coronagraph Radiance(W sr-1 m-2)"; break;
                case 6: this.ParameterNameAndUnit = "Heliospheric Radiance(W sr-1 m-2)"; break;
                case 7: this.ParameterNameAndUnit = "Thematic Mask(Numeric)"; break;
                case 8: this.ParameterNameAndUnit = "Solar Induced Chlorophyll Fluorescence(W m-2 sr-1 m-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 9) { // Ion-Neutral Coupling
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Pedersen Conductivity(S m-1)"; break;
                case 1: this.ParameterNameAndUnit = "Hall Conductivity(S m-1)"; break;
                case 2: this.ParameterNameAndUnit = "Parallel Conductivity(S m-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 10) { // Space Weather Indices
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Scintillation Index (sigma phi)(rad)"; break;
                case 1: this.ParameterNameAndUnit = "Scintillation Index S4(Numeric)"; break;
                case 2: this.ParameterNameAndUnit = "Rate of Change of TEC Index (ROTI)(TECU/min)"; break;
                case 3: this.ParameterNameAndUnit = "Disturbance Ionosphere Index Spatial Gradient (DIXSG)(Numeric)"; break;
                case 4: this.ParameterNameAndUnit = "Along Arc TEC Rate (AATR)(TECU/min)"; break;
                case 5: this.ParameterNameAndUnit = "Kp(Numeric)"; break;
                case 6: this.ParameterNameAndUnit = "Equatorial Disturbance Storm Time Index (Dst)(nT)"; break;
                case 7: this.ParameterNameAndUnit = "Auroral Electrojet (AE)(nT)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
          }
          else if (this.DisciplineOfProcessedData == 10) { // Oceanographic
            if (this.CategoryOfParametersByProductDiscipline == 0) { // Waves
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Wave Spectra (1)(-)"; break;
                case 1: this.ParameterNameAndUnit = "Wave Spectra (2)(-)"; break;
                case 2: this.ParameterNameAndUnit = "Wave Spectra (3)(-)"; break;
                case 3: this.ParameterNameAndUnit = "Significant Height of Combined Wind Waves and Swell(m)"; break;
                case 4: this.ParameterNameAndUnit = "Direction of Wind Waves(degree true)"; break;
                case 5: this.ParameterNameAndUnit = "Significant Height of Wind Waves(m)"; break;
                case 6: this.ParameterNameAndUnit = "Mean Period of Wind Waves(s)"; break;
                case 7: this.ParameterNameAndUnit = "Direction of Swell Waves(degree true)"; break;
                case 8: this.ParameterNameAndUnit = "Significant Height of Swell Waves(m)"; break;
                case 9: this.ParameterNameAndUnit = "Mean Period of Swell Waves(s)"; break;
                case 10: this.ParameterNameAndUnit = "Primary Wave Direction(degree true)"; break;
                case 11: this.ParameterNameAndUnit = "Primary Wave Mean Period(s)"; break;
                case 12: this.ParameterNameAndUnit = "Secondary Wave Direction(degree true)"; break;
                case 13: this.ParameterNameAndUnit = "Secondary Wave Mean Period(s)"; break;
                case 14: this.ParameterNameAndUnit = "Direction of Combined Wind Waves and Swell(degree true)"; break;
                case 15: this.ParameterNameAndUnit = "Mean Period of Combined Wind Waves and Swell(s)"; break;
                case 16: this.ParameterNameAndUnit = "Coefficient of Drag With Waves(-)"; break;
                case 17: this.ParameterNameAndUnit = "Friction Velocity(m s-1)"; break;
                case 18: this.ParameterNameAndUnit = "Wave Stress(N m-2)"; break;
                case 19: this.ParameterNameAndUnit = "Normalised Waves Stress(-)"; break;
                case 20: this.ParameterNameAndUnit = "Mean Square Slope of Waves(-)"; break;
                case 21: this.ParameterNameAndUnit = "U-component Surface Stokes Drift(m s-1)"; break;
                case 22: this.ParameterNameAndUnit = "V-component Surface Stokes Drift(m s-1)"; break;
                case 23: this.ParameterNameAndUnit = "Period of Maximum Individual Wave Height(s)"; break;
                case 24: this.ParameterNameAndUnit = "Maximum Individual Wave Height(m)"; break;
                case 25: this.ParameterNameAndUnit = "Inverse Mean Wave Frequency(s)"; break;
                case 26: this.ParameterNameAndUnit = "Inverse Mean Frequency of The Wind Waves(s)"; break;
                case 27: this.ParameterNameAndUnit = "Inverse Mean Frequency of The Total Swell(s)"; break;
                case 28: this.ParameterNameAndUnit = "Mean Zero-Crossing Wave Period(s)"; break;
                case 29: this.ParameterNameAndUnit = "Mean Zero-Crossing Period of The Wind Waves(s)"; break;
                case 30: this.ParameterNameAndUnit = "Mean Zero-Crossing Period of The Total Swell(s)"; break;
                case 31: this.ParameterNameAndUnit = "Wave Directional Width(-)"; break;
                case 32: this.ParameterNameAndUnit = "Directional Width of The Wind Waves(-)"; break;
                case 33: this.ParameterNameAndUnit = "Directional Width of The Total Swell(-)"; break;
                case 34: this.ParameterNameAndUnit = "Peak Wave Period(s)"; break;
                case 35: this.ParameterNameAndUnit = "Peak Period of The Wind Waves(s)"; break;
                case 36: this.ParameterNameAndUnit = "Peak Period of The Total Swell(s)"; break;
                case 37: this.ParameterNameAndUnit = "Altimeter Wave Height(m)"; break;
                case 38: this.ParameterNameAndUnit = "Altimeter Corrected Wave Height(m)"; break;
                case 39: this.ParameterNameAndUnit = "Altimeter Range Relative Correction(-)"; break;
                case 40: this.ParameterNameAndUnit = "10 Metre Neutral Wind Speed Over Waves(m s-1)"; break;
                case 41: this.ParameterNameAndUnit = "10 Metre Wind Direction Over Waves(degree true)"; break;
                case 42: this.ParameterNameAndUnit = "Wave Engery Spectrum(m-2 s rad-1)"; break;
                case 43: this.ParameterNameAndUnit = "Kurtosis of The Sea Surface Elevation Due to Waves(-)"; break;
                case 44: this.ParameterNameAndUnit = "Benjamin-Feir Index(-)"; break;
                case 45: this.ParameterNameAndUnit = "Spectral Peakedness Factor(s-1)"; break;
                case 46: this.ParameterNameAndUnit = "Peak wave direction(°)"; break;
                case 47: this.ParameterNameAndUnit = "Significant wave height of first swell partition(m)"; break;
                case 48: this.ParameterNameAndUnit = "Significant wave height of second swell partition(m)"; break;
                case 49: this.ParameterNameAndUnit = "Significant wave height of third swell partition(m)"; break;
                case 50: this.ParameterNameAndUnit = "Mean wave period of first swell partition(s)"; break;
                case 51: this.ParameterNameAndUnit = "Mean wave period of second swell partition(s)"; break;
                case 52: this.ParameterNameAndUnit = "Mean wave period of third swell partition(s)"; break;
                case 53: this.ParameterNameAndUnit = "Mean wave direction of first swell partition(°)"; break;
                case 54: this.ParameterNameAndUnit = "Mean wave direction of second swell partition(°)"; break;
                case 55: this.ParameterNameAndUnit = "Mean wave direction of third swell partition(°)"; break;
                case 56: this.ParameterNameAndUnit = "Wave directional width of first swell partition(-)"; break;
                case 57: this.ParameterNameAndUnit = "Wave directional width of second swell partition(-)"; break;
                case 58: this.ParameterNameAndUnit = "Wave directional width of third swell partition(-)"; break;
                case 59: this.ParameterNameAndUnit = "Wave frequency width of first swell partition(-)"; break;
                case 60: this.ParameterNameAndUnit = "Wave frequency width of second swell partition(-)"; break;
                case 61: this.ParameterNameAndUnit = "Wave frequency width of third swell partition(-)"; break;
                case 62: this.ParameterNameAndUnit = "Wave frequency width(-)"; break;
                case 63: this.ParameterNameAndUnit = "Frequency width of wind waves(-)"; break;
                case 64: this.ParameterNameAndUnit = "Frequency width of total swell(-)"; break;
                case 65: this.ParameterNameAndUnit = "Peak Wave Period of First Swell Partition(s)"; break;
                case 66: this.ParameterNameAndUnit = "Peak Wave Period of Second Swell Partition(s)"; break;
                case 67: this.ParameterNameAndUnit = "Peak Wave Period of Third Swell Partition(s)"; break;
                case 68: this.ParameterNameAndUnit = "Peak Wave Direction of First Swell Partition(degree true)"; break;
                case 69: this.ParameterNameAndUnit = "Peak Wave Direction of Second Swell Partition(degree true)"; break;
                case 70: this.ParameterNameAndUnit = "Peak Wave Direction of Third Swell Partition(degree true"; break;
                case 71: this.ParameterNameAndUnit = "Peak Direction of Wind Waves(degree true)"; break;
                case 72: this.ParameterNameAndUnit = "Peak Direction of Total Swell(degree true)"; break;
                case 73: this.ParameterNameAndUnit = "Whitecap Fraction(fraction)"; break;
                case 74: this.ParameterNameAndUnit = "Mean Direction of Total Swell(degree)"; break;
                case 75: this.ParameterNameAndUnit = "Mean Direction of Wind Waves(degree)"; break;
                case 76: this.ParameterNameAndUnit = "Charnock(Numeric)"; break;
                case 77: this.ParameterNameAndUnit = "Wave Spectral Skewness(Numeric)"; break;
                case 78: this.ParameterNameAndUnit = "Wave Energy Flux Magnitude(W m-1)"; break;
                case 79: this.ParameterNameAndUnit = "Wave Energy Flux Mean Direction(degree true)"; break;
                case 80: this.ParameterNameAndUnit = "Ratio of Wave Angular and Frequency Width(Numeric)"; break;
                case 81: this.ParameterNameAndUnit = "Free Convective Velocity over the Oceans(m s-1)"; break;
                case 82: this.ParameterNameAndUnit = "Air Density over the Oceans(kg m-3)"; break;
                case 83: this.ParameterNameAndUnit = "Normalized Energy Flux into Waves(Numeric)"; break;
                case 84: this.ParameterNameAndUnit = "Normalized Stress into Ocean(Numeric)"; break;
                case 85: this.ParameterNameAndUnit = "Normalized Energy Flux into Ocean(Numeric)"; break;
                case 86: this.ParameterNameAndUnit = "Surface Elevation Variance due to Waves(m2 s rad-1)"; break;
                case 87: this.ParameterNameAndUnit = "Wave Induced Mean Sea Level Correction(m)"; break;
                case 88: this.ParameterNameAndUnit = "Spectral Width Index(Numeric)"; break;
                case 89: this.ParameterNameAndUnit = "Number of Events in Freak Wave Statistics(Numeric)"; break;
                case 90: this.ParameterNameAndUnit = "U-Component of Surface Momentum Flux into Ocean(N m-2)"; break;
                case 91: this.ParameterNameAndUnit = "U-Component of Surface Momentum Flux into Ocean(N m-2)"; break;
                case 92: this.ParameterNameAndUnit = "Wave Turbulent Energy Flux into Ocean(W m-2)"; break;
                case 93: this.ParameterNameAndUnit = "Envelop maximum individual wave height(m)"; break;
                case 94: this.ParameterNameAndUnit = "Time domain maximum individual crest height(m)"; break;
                case 95: this.ParameterNameAndUnit = "Time domain maximum individual wave height(m)"; break;
                case 96: this.ParameterNameAndUnit = "Space time maximum individual crest height(m)"; break;
                case 97: this.ParameterNameAndUnit = "Space time maximum individual wave height(m)"; break;
                case 98: this.ParameterNameAndUnit = "Goda peakedness factor(Numeric)"; break;
                case 99: this.ParameterNameAndUnit = "Benjamin-Feir Index 2D (BFI2D)(Numeric)"; break;
                case 100: this.ParameterNameAndUnit = "Crest-Trough Correlation(Numeric)"; break;
                case 101: this.ParameterNameAndUnit = "X-Component of the Wave Radiative Stress to Sea Ice(N m-2)"; break;
                case 102: this.ParameterNameAndUnit = "Y-Component of the Wave Radiative Stress to Sea Ice(N m-2)"; break;
                case 103: this.ParameterNameAndUnit = "U-Component of Atmospheric Surface Momentum Flux(N m-2)"; break;
                case 104: this.ParameterNameAndUnit = "V-Component of Atmospheric Surface Momentum Flux(N m-2)"; break;
                case 192: this.ParameterNameAndUnit = "Wave Steepness(proportion)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }

            else if (this.CategoryOfParametersByProductDiscipline == 1) { // Currents
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Current Direction(degree True)"; break;
                case 1: this.ParameterNameAndUnit = "Current Speed(m s-1)"; break;
                case 2: this.ParameterNameAndUnit = "U-Component of Current(m s-1)"; break;
                case 3: this.ParameterNameAndUnit = "V-Component of Current(m s-1)"; break;
                case 4: this.ParameterNameAndUnit = "Rip Current Occurrence Probability(%)"; break;
                case 5: this.ParameterNameAndUnit = "Eastward Current(m s-1)"; break;
                case 6: this.ParameterNameAndUnit = "Northward Current(m s-1)"; break;
                case 192: this.ParameterNameAndUnit = "Ocean Mixed Layer U Velocity(m s-1)"; break;
                case 193: this.ParameterNameAndUnit = "Ocean Mixed Layer V Velocity(m s-1)"; break;
                case 194: this.ParameterNameAndUnit = "Barotropic U velocity(m s-1)"; break;
                case 195: this.ParameterNameAndUnit = "Barotropic V velocity(m s-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }

            else if (this.CategoryOfParametersByProductDiscipline == 2) { // Ice
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Ice Cover(Proportion)"; break;
                case 1: this.ParameterNameAndUnit = "Ice Thickness(m)"; break;
                case 2: this.ParameterNameAndUnit = "Direction of Ice Drift(degree True)"; break;
                case 3: this.ParameterNameAndUnit = "Speed of Ice Drift(m s-1)"; break;
                case 4: this.ParameterNameAndUnit = "U-Component of Ice Drift(m s-1)"; break;
                case 5: this.ParameterNameAndUnit = "V-Component of Ice Drift(m s-1)"; break;
                case 6: this.ParameterNameAndUnit = "Ice Growth Rate(m s-1)"; break;
                case 7: this.ParameterNameAndUnit = "Ice Divergence(s-1)"; break;
                case 8: this.ParameterNameAndUnit = "Ice Temperature(K)"; break;
                case 9: this.ParameterNameAndUnit = "Ice Internal Pressure(Pa m)"; break;
                case 10: this.ParameterNameAndUnit = "Zonal Vector Component of Vertically Integrated Ice Internal Pressure(Pa m)"; break;
                case 11: this.ParameterNameAndUnit = "Meridional Vector Component of Vertically Integrated Ice Internal Pressure(Pa m)"; break;
                case 12: this.ParameterNameAndUnit = "Compressive Ice Strength(N m-1)"; break;
                case 13: this.ParameterNameAndUnit = "Snow Temperature (over sea ice)(K)"; break;
                case 14: this.ParameterNameAndUnit = "Albedo(Numeric)"; break;
                case 15: this.ParameterNameAndUnit = "Sea Ice Volume per Unit Area(m3m-2)"; break;
                case 16: this.ParameterNameAndUnit = "Snow Volume Over Sea Ice per Unit Area(m3m-2)"; break;
                case 17: this.ParameterNameAndUnit = "Sea Ice Heat Content(J m-2)"; break;
                case 18: this.ParameterNameAndUnit = "Snow over Sea Ice Heat Content(J m-2)"; break;
                case 19: this.ParameterNameAndUnit = "Ice Freeboard Thickness(m)"; break;
                case 20: this.ParameterNameAndUnit = "Ice Melt Pond Fraction(fraction)"; break;
                case 21: this.ParameterNameAndUnit = "Ice Melt Pond Depth(m)"; break;
                case 22: this.ParameterNameAndUnit = "Ice Melt Pond Volume per Unit Area(m3m-2)"; break;
                case 23: this.ParameterNameAndUnit = "Sea Ice Fraction Tendency due to Parameterization(s-1)"; break;
                case 24: this.ParameterNameAndUnit = "X-Component of Ice Drift(m s-1)"; break;
                case 25: this.ParameterNameAndUnit = "Y-Component of Ice Drift(m s-1)"; break;
                case 26: this.ParameterNameAndUnit = "Sea Ice Salinity(g kg-1)"; break;
                case 27: this.ParameterNameAndUnit = "Freezing/Melting Potential(W m-2)"; break;
                case 28: this.ParameterNameAndUnit = "Melt Onset Date(Numeric)"; break;
                case 29: this.ParameterNameAndUnit = "Freeze Onset Date(Numeric)"; break;
                case 30: this.ParameterNameAndUnit = "Sea Ice Breakup Memory(Numeric)"; break;
                case 31: this.ParameterNameAndUnit = "Downward Shortwave Radiation Flux(W m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 3) { // Surface Properties
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Water Temperature(K)"; break;
                case 1: this.ParameterNameAndUnit = "Deviation of Sea Level from Mean(m)"; break;
                case 2: this.ParameterNameAndUnit = "Heat Exchange Coefficient()"; break;
                case 3: this.ParameterNameAndUnit = "Practical Salinity(Numeric)"; break;
                case 4: this.ParameterNameAndUnit = "Downward Heat Flux(W m-2)"; break;
                case 5: this.ParameterNameAndUnit = "Eastward Surface Stress(N m-2)"; break;
                case 6: this.ParameterNameAndUnit = "Northward surface stress(N m-2)"; break;
                case 7: this.ParameterNameAndUnit = "X-Component Surface Stress(N m-2)"; break;
                case 8: this.ParameterNameAndUnit = "Y-Component Surface Stress(N m-2)"; break;
                case 9: this.ParameterNameAndUnit = "Thermosteric Change in Sea Surface Height(m)"; break;
                case 10: this.ParameterNameAndUnit = "Halosteric Change in Sea Surface Height(m)"; break;
                case 11: this.ParameterNameAndUnit = "Steric Change in Sea Surface Height(m)"; break;
                case 12: this.ParameterNameAndUnit = "Sea Salt Flux(kg m-2s-1)"; break;
                case 13: this.ParameterNameAndUnit = "Net upward water flux(kg m-2s-1)"; break;
                case 14: this.ParameterNameAndUnit = "Eastward surface water velocity(m s-1)"; break;
                case 15: this.ParameterNameAndUnit = "Northward surface water velocity(m s-1)"; break;
                case 16: this.ParameterNameAndUnit = "x-component of surface water velocity(m s-1)"; break;
                case 17: this.ParameterNameAndUnit = "y-component of surface water velocity(m s-1)"; break;
                case 18: this.ParameterNameAndUnit = "Heat flux correction(W m-2)"; break;
                case 19: this.ParameterNameAndUnit = "Sea surface height tendency due to parameterization(m s-1)"; break;
                case 20: this.ParameterNameAndUnit = "Deviation of sea level from mean with inverse barometer correction(m)"; break;
                case 21: this.ParameterNameAndUnit = "Salinity(kg kg-1)"; break;
                case 22: this.ParameterNameAndUnit = "Downward Shortwave Radiation Flux(W m-2)"; break;
                case 192: this.ParameterNameAndUnit = "Hurricane Storm Surge(m)"; break;
                case 193: this.ParameterNameAndUnit = "Extra Tropical Storm Surge(m)"; break;
                case 194: this.ParameterNameAndUnit = "Ocean Surface Elevation Relative to Geoid(m)"; break;
                case 195: this.ParameterNameAndUnit = "Sea Surface Height Relative to Geoid(m)"; break;
                case 196: this.ParameterNameAndUnit = "Ocean Mixed Layer Potential Density (Reference 2000m)(kg m-3)"; break;
                case 197: this.ParameterNameAndUnit = "Net Air-Ocean Heat Flux(W m-2)"; break;
                case 198: this.ParameterNameAndUnit = "Assimilative Heat Flux(W m-2)"; break;
                case 199: this.ParameterNameAndUnit = "Surface Temperature Trend(degree per day)"; break;
                case 200: this.ParameterNameAndUnit = "Surface Salinity Trend(psu per day)"; break;
                case 201: this.ParameterNameAndUnit = "Kinetic Energy(J kg-1)"; break;
                case 202: this.ParameterNameAndUnit = "Salt Flux(kg m-2s-1)"; break;
                case 203: this.ParameterNameAndUnit = "Heat Exchange Coefficient()"; break;
                case 204: this.ParameterNameAndUnit = "Freezing Spray()"; break;
                case 205: this.ParameterNameAndUnit = "Total Water Level Accounting for Tide, Wind and Waves(m)"; break;
                case 206: this.ParameterNameAndUnit = "Total Water Level Increase due to Waves(m)"; break;
                case 207: this.ParameterNameAndUnit = "Mean Increase in Water Level due to Waves(m)"; break;
                case 208: this.ParameterNameAndUnit = "Time-varying Increase in Water Level due to Waves(m)"; break;
                case 209: this.ParameterNameAndUnit = "Total Water Level Above Dune Toe(m)"; break;
                case 210: this.ParameterNameAndUnit = "Total Water Level Above Dune Crest(m)"; break;
                case 242: this.ParameterNameAndUnit = "20% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 243: this.ParameterNameAndUnit = "30% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 244: this.ParameterNameAndUnit = "40% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 245: this.ParameterNameAndUnit = "50% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 246: this.ParameterNameAndUnit = "60% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 247: this.ParameterNameAndUnit = "70% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 248: this.ParameterNameAndUnit = "80% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 249: this.ParameterNameAndUnit = "90% Tropical Cyclone Storm Surge Exceedance(m)"; break;
                case 250: this.ParameterNameAndUnit = "Extra Tropical Storm Surge Combined Surge and Tide(m)"; break;
                case 251: this.ParameterNameAndUnit = "Tide(m)"; break;
                case 252: this.ParameterNameAndUnit = "Erosion Occurrence Probability(%)"; break;
                case 253: this.ParameterNameAndUnit = "Overwash Occurrence Probability(%)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 4) { // Sub-surface Properties
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Main Thermocline Depth(m)"; break;
                case 1: this.ParameterNameAndUnit = "Main Thermocline Anomaly(m)"; break;
                case 2: this.ParameterNameAndUnit = "Transient Thermocline Depth(m)"; break;
                case 3: this.ParameterNameAndUnit = "Salinity(kg kg-1)"; break;
                case 4: this.ParameterNameAndUnit = "Ocean Vertical Heat Diffusivity(m2 s-1)"; break;
                case 5: this.ParameterNameAndUnit = "Ocean Vertical Salt Diffusivity(m2 s-1)"; break;
                case 6: this.ParameterNameAndUnit = "Ocean Vertical Momentum Diffusivity(m2 s-1)"; break;
                case 7: this.ParameterNameAndUnit = "Bathymetry(m)"; break;
                case 11: this.ParameterNameAndUnit = "Shape Factor With Respect To Salinity Profile()"; break;
                case 12: this.ParameterNameAndUnit = "Shape Factor With Respect To Temperature Profile In Thermocline()"; break;
                case 13: this.ParameterNameAndUnit = "Attenuation Coefficient Of Water With Respect to Solar Radiation(m-1)"; break;
                case 14: this.ParameterNameAndUnit = "Water Depth(m)"; break;
                case 15: this.ParameterNameAndUnit = "Water Temperature(K)"; break;
                case 16: this.ParameterNameAndUnit = "Water Density (rho)(kg m-3)"; break;
                case 17: this.ParameterNameAndUnit = "Water Density Anomaly (sigma)(kg m-3)"; break;
                case 18: this.ParameterNameAndUnit = "Water Potential Temperature (theta)(K)"; break;
                case 19: this.ParameterNameAndUnit = "Water Potential Density (rho theta)(kg m-3)"; break;
                case 20: this.ParameterNameAndUnit = "Water Potential Density Anomaly (sigma theta)(kg m-3)"; break;
                case 21: this.ParameterNameAndUnit = "Practical Salinity(psu (numeric))"; break;
                case 22: this.ParameterNameAndUnit = "Water Column-integrated Heat Content(J m-2)"; break;
                case 23: this.ParameterNameAndUnit = "Eastward Water Velocity(m s-1)"; break;
                case 24: this.ParameterNameAndUnit = "Northward Water Velocity(m s-1)"; break;
                case 25: this.ParameterNameAndUnit = "X-Component Water Velocity(m s-1)"; break;
                case 26: this.ParameterNameAndUnit = "Y-Component Water Velocity(m s-1)"; break;
                case 27: this.ParameterNameAndUnit = "Upward Water Velocity(m s-1)"; break;
                case 28: this.ParameterNameAndUnit = "Vertical Eddy Diffusivity(m2 s-1)"; break;
                case 29: this.ParameterNameAndUnit = "Bottom Pressure Equivalent Height(m)"; break;
                case 30: this.ParameterNameAndUnit = "Fresh Water Flux into Sea Water from Rivers(kg m-2s-1)"; break;
                case 31: this.ParameterNameAndUnit = "Fresh Water Flux Correction(kg m-2s-1)"; break;
                case 32: this.ParameterNameAndUnit = "Virtual Salt Flux into Sea Water(g kg-1 m-2s-1)"; break;
                case 33: this.ParameterNameAndUnit = "Virtual Salt Flux Correction(g kg-1 m-2s-1)"; break;
                case 34: this.ParameterNameAndUnit = "Sea Water Temperature Tendency due to Newtonian Relaxation(K s-1)"; break;
                case 35: this.ParameterNameAndUnit = "Sea Water Salinity Tendency due to Newtonian Relaxation(g kg-1s-1)"; break;
                case 36: this.ParameterNameAndUnit = "Sea Water Temperature Tendency due to Parameterization(K s-1)"; break;
                case 37: this.ParameterNameAndUnit = "Sea Water Salinity Tendency due to Parameterization(g kg-1s-1)"; break;
                case 38: this.ParameterNameAndUnit = "Eastward Sea Water Velocity Tendency Due To Parameterization(m s-2)"; break;
                case 39: this.ParameterNameAndUnit = "Northward Sea Water Velocity Tendency Due To Parameterization(m s-2)"; break;
                case 40: this.ParameterNameAndUnit = "Sea Water Temperature Tendency Due to Direct Bias Correction(K s-1)"; break;
                case 41: this.ParameterNameAndUnit = "Sea Water Salinity Tendency due to Direct Bias Correction(g kg-1s-1)"; break;
                case 42: this.ParameterNameAndUnit = "Sea water meridional volume transport(m3 m-2 s-1)"; break;
                case 43: this.ParameterNameAndUnit = "Sea water zonal volume transport(m3 m-2 s-1)"; break;
                case 44: this.ParameterNameAndUnit = "Sea water column integrated meridional volume transport(m3 m-2 s-1)"; break;
                case 45: this.ParameterNameAndUnit = "Sea water column integrated zonal volume transport(m3 m-2 s-1)"; break;
                case 46: this.ParameterNameAndUnit = "Sea water meridional mass transport(kg m-2 s-1)"; break;
                case 47: this.ParameterNameAndUnit = "Sea water zonal mass transport(kg m-2 s-1)"; break;
                case 48: this.ParameterNameAndUnit = "Sea water column integrated meridional mass transport(kg m-2 s-1)"; break;
                case 49: this.ParameterNameAndUnit = "Sea water column integrated zonal mass transport(kg m-2 s-1)"; break;
                case 50: this.ParameterNameAndUnit = "Sea water column integrated practical salinity(g kg-1 m)"; break;
                case 51: this.ParameterNameAndUnit = "Sea water column integrated salinity(kg kg-1 m)"; break;
                case 52: this.ParameterNameAndUnit = "Mixed Layer Depth(m)"; break;
                case 53: this.ParameterNameAndUnit = "Normal Component of Water Velocity(m s-1)"; break;
                case 54: this.ParameterNameAndUnit = "Tangential Component of Water Velocity(m s-1)"; break;
                case 55: this.ParameterNameAndUnit = "Sea Water Upward Volume Transport(m3 m-2 s-1)"; break;
                case 56: this.ParameterNameAndUnit = "Sea Water Upward Mass Transport(kg m-2 s-1)"; break;
                case 57: this.ParameterNameAndUnit = "Sea Water Age Since Surface Contact(s)"; break;
                case 58: this.ParameterNameAndUnit = "Sea Water Downward Shortwave Radiation Flux(W m-2)"; break;
                case 192: this.ParameterNameAndUnit = "3-D Temperature(c)"; break;
                case 193: this.ParameterNameAndUnit = "3-D Salinity(psu)"; break;
                case 194: this.ParameterNameAndUnit = "Barotropic Kinectic Energy(J kg-1)"; break;
                case 195: this.ParameterNameAndUnit = "Geometric Depth Below Sea Surface(m)"; break;
                case 196: this.ParameterNameAndUnit = "Interface Depths(m)"; break;
                case 197: this.ParameterNameAndUnit = "Ocean Heat Content(J m-2)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
            else if (this.CategoryOfParametersByProductDiscipline == 191) { // Miscellaneous
              switch (this.ParameterNumberByProductDisciplineAndParameterCategory) {
                case 0: this.ParameterNameAndUnit = "Seconds Prior To Initial Reference Time (Defined In Section 1)(s)"; break;
                case 1: this.ParameterNameAndUnit = "Meridional Overturning Stream Function(m3 s-1)"; break;
                case 3:	this.ParameterNameAndUnit = "Days Since Last Observation(d)"; break;
                case 4:	this.ParameterNameAndUnit = "Barotropic Stream Function(m3 s-1)"; break;
                case 255: this.ParameterNameAndUnit = "Missing"; break;
                default : this.ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0); break;
              }
            }
          }
          else {
            ParameterNameAndUnit = nf(this.ParameterNumberByProductDisciplineAndParameterCategory, 0);
          }
          _println(ParameterNameAndUnit);

          float DayPortion = 0;

          _print("Indicator of unit of time range:\t");
          this.IndicatorOfUnitOfTimeRange = SectionNumbers[18];
          switch (this.IndicatorOfUnitOfTimeRange) {
            case 0: _println("Minute"); DayPortion = 1.0f / 60.0f; break;
            case 1: _println("Hour"); DayPortion = 1; break;
            case 2: _println("Day"); DayPortion = 24; break;
            case 3: _println("Month"); DayPortion = 30.5f * 24; break;
            case 4: _println("Year"); DayPortion = 365 * 24; break;
            case 5: _println("Decade (10 years)"); DayPortion = 10 * 365 * 24; break;
            case 6: _println("Normal (30 years)"); DayPortion = 30 * 365 * 24;break;
            case 7: _println("Century (100 years)"); DayPortion = 100 * 365 * 24;break;
            case 10: _println("3 hours"); DayPortion = 3; break;
            case 11: _println("6 hours"); DayPortion = 6; break;
            case 12: _println("12 hours"); DayPortion = 12; break;
            case 13: _println("Second"); DayPortion = 1.0f / 3600.0f; break;
            case 255: _println("Missing"); DayPortion = 0; break;
            default: _println(this.IndicatorOfUnitOfTimeRange); break;
          }

          _print("Forecast time in defined units:\t");
          this.ForecastTimeInDefinedUnits = U_NUMx4(SectionNumbers[19], SectionNumbers[20], SectionNumbers[21], SectionNumbers[22]);

          if (this.ProductDefinitionTemplateNumber == 8) { // Average, accumulation, extreme values or other statistically processed values at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval. (see Template 4.8)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[50], SectionNumbers[51], SectionNumbers[52], SectionNumbers[53]);
          }
          else if (this.ProductDefinitionTemplateNumber == 9) { // Probability forecasts at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval. (see Template 4.9)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[63], SectionNumbers[64], SectionNumbers[65], SectionNumbers[66]);
          }
          else if (this.ProductDefinitionTemplateNumber == 10) { // Percentile forecasts at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval. (see Template 4.10)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[51], SectionNumbers[52], SectionNumbers[53], SectionNumbers[54]);
          }
          else if (this.ProductDefinitionTemplateNumber == 11) { // Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.11)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[53], SectionNumbers[54], SectionNumbers[55], SectionNumbers[56]);
          }
          else if (this.ProductDefinitionTemplateNumber == 12) { // Derived forecasts based on all ensemble members at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.12)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[52], SectionNumbers[53], SectionNumbers[54], SectionNumbers[55]);
          }
          else if (this.ProductDefinitionTemplateNumber == 13) { // Derived forecasts based on a cluster of ensemble members over a rectangular area at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.13)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[84], SectionNumbers[85], SectionNumbers[86], SectionNumbers[87]);
          }
          else if (this.ProductDefinitionTemplateNumber == 14) { // Derived forecasts based on a cluster of ensemble members over a circular area at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval. (see Template 4.14)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[80], SectionNumbers[81], SectionNumbers[82], SectionNumbers[83]);
          }
          else if (this.ProductDefinitionTemplateNumber == 42) { // Average, accumulation, and/or extreme values or other statistically processed values at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval for atmospheric chemical constituents. (see Template 4.42)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[52], SectionNumbers[53], SectionNumbers[54], SectionNumbers[55]);
          }
          else if (this.ProductDefinitionTemplateNumber == 43) { // Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval for atmospheric chemical constituents. (see Template 4.43)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[55], SectionNumbers[56], SectionNumbers[57], SectionNumbers[58]);
          }
          else if (this.ProductDefinitionTemplateNumber == 46) { // Average, accumulation, and/or extreme values or other statistically processed values at a horizontal level or in a horizontal layer in a continuous or non-continuous time interval for aerosol. (see Template 4.46)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[63], SectionNumbers[64], SectionNumbers[65], SectionNumbers[66]);
          }
          else if (this.ProductDefinitionTemplateNumber == 47) { // Individual ensemble forecast, control and perturbed, at a horizontal level or in a horizontal layer, in a continuous or non-continuous time interval for aerosol. (see Template 4.47)
            this.ForecastTimeInDefinedUnits += U_NUMx4(SectionNumbers[66], SectionNumbers[67], SectionNumbers[68], SectionNumbers[69]);
          }
          _println(this.ForecastTimeInDefinedUnits);

          this.ForecastConvertedTime = this.ForecastTimeInDefinedUnits * DayPortion;

          _print("Type of first fixed surface:\t");
          this.TypeOfFirstFixedSurface = SectionNumbers[23];
          switch (this.TypeOfFirstFixedSurface) {
            case 1: _println("Ground or Water Surface"); break;
            case 2: _println("Cloud Base Level"); break;
            case 3: _println("Level of Cloud Tops"); break;
            case 4: _println("Level of 0o C Isotherm"); break;
            case 5: _println("Level of Adiabatic Condensation Lifted from the Surface"); break;
            case 6: _println("Maximum Wind Level"); break;
            case 7: _println("Tropopause"); break;
            case 8: _println("Nominal Top of the Atmosphere"); break;
            case 9: _println("Sea Bottom"); break;
            case 10: _println("Entire Atmosphere"); break;
            case 11: _println("Cumulonimbus Base (CB)"); break;
            case 12: _println("Cumulonimbus Top (CT)"); break;
            case 20: _println("Isothermal Level"); break;
            case 100: _println("Isobaric Surface"); break;
            case 101: _println("Mean Sea Level"); break;
            case 102: _println("Specific Altitude Above Mean Sea Level"); break;
            case 103: _println("Specified Height Level Above Ground"); break;
            case 104: _println("Sigma Level"); break;
            case 105: _println("Hybrid Level"); break;
            case 106: _println("Depth Below Land Surface"); break;
            case 107: _println("Isentropic (theta) Level"); break;
            case 108: _println("Level at Specified Pressure Difference from Ground to Level"); break;
            case 109: _println("Potential Vorticity Surface"); break;
            case 111: _println("Eta Level"); break;
            case 113: _println("Logarithmic Hybrid Level"); break;
            case 114: _println("Snow Level"); break;
            case 117: _println("Mixed Layer Depth"); break;
            case 118: _println("Hybrid Height Level"); break;
            case 119: _println("Hybrid Pressure Level"); break;
            case 150: _println("Generalized Vertical Height Coordinate"); break;
            case 160: _println("Depth Below Sea Level"); break;
            case 161: _println("Depth Below Water Surface"); break;
            case 162: _println("Lake or River Bottom"); break;
            case 163: _println("Bottom Of Sediment Layer"); break;
            case 164: _println("Bottom Of Thermally Active Sediment Layer"); break;
            case 165: _println("Bottom Of Sediment Layer Penetrated By Thermal Wave"); break;
            case 166: _println("Maxing Layer"); break;
            case 200: _println("Entire atmosphere (considered as a single layer)"); break;
            case 201: _println("Entire ocean (considered as a single layer)"); break;
            case 204: _println("Highest tropospheric freezing level"); break;
            case 206: _println("Grid scale cloud bottom level"); break;
            case 207: _println("Grid scale cloud top level"); break;
            case 209: _println("Boundary layer cloud bottom level"); break;
            case 210: _println("Boundary layer cloud top level"); break;
            case 211: _println("Boundary layer cloud layer"); break;
            case 212: _println("Low cloud bottom level"); break;
            case 213: _println("Low cloud top level"); break;
            case 214: _println("Low cloud layer"); break;
            case 215: _println("Cloud ceiling"); break;
            case 220: _println("Planetary Boundary Layer"); break;
            case 221: _println("Layer Between Two Hybrid Levels"); break;
            case 222: _println("Middle cloud bottom level"); break;
            case 223: _println("Middle cloud top level"); break;
            case 224: _println("Middle cloud layer"); break;
            case 232: _println("High cloud bottom level"); break;
            case 233: _println("High cloud top level"); break;
            case 234: _println("High cloud layer"); break;
            case 235: _println("Ocean Isotherm Level (1/10  C)"); break;
            case 236: _println("Layer between two depths below ocean surface"); break;
            case 237: _println("Bottom of Ocean Mixed Layer (m)"); break;
            case 238: _println("Bottom of Ocean Isothermal Layer (m)"); break;
            case 239: _println("Layer Ocean Surface and 26C Ocean Isothermal Level"); break;
            case 240: _println("Ocean Mixed Layer"); break;
            case 241: _println("Ordered Sequence of Data"); break;
            case 242: _println("Convective cloud bottom level"); break;
            case 243: _println("Convective cloud top level"); break;
            case 244: _println("Convective cloud layer"); break;
            case 245: _println("Lowest level of the wet bulb zero"); break;
            case 246: _println("Maximum equivalent potential temperature level"); break;
            case 247: _println("Equilibrium level"); break;
            case 248: _println("Shallow convective cloud bottom level"); break;
            case 249: _println("Shallow convective cloud top level"); break;
            case 251: _println("Deep convective cloud bottom level"); break;
            case 252: _println("Deep convective cloud top level"); break;
            case 253: _println("Lowest bottom level of supercooled liquid water layer"); break;
            case 254: _println("Highest top level of supercooled liquid water layer"); break;
            case 255: _println("Missing"); break;
            default: _println(this.TypeOfFirstFixedSurface); break;
          }

          // Template 4.1 ("Individual ensemble forecast, control and
          // perturbed") appends 3 octets after the common 4.0 fields that
          // end with the second fixed surface's scaled value (file octet
          // 34): Type of ensemble forecast (35), Perturbation number (36),
          // Number of forecasts in the ensemble (37). This is the real
          // per-message ensemble member id - GEPS/REPS use this template.
          //
          // Template 4.11 ("Individual ensemble forecast, control and
          // perturbed ... in a continuous or non-continuous time interval"
          // - used for accumulated fields like APCP) shares this exact
          // leading layout; it only appends time-interval octets after
          // octet 37, so the perturbation number is still at octet 36.
          // Templates 4.41/4.43/4.45/4.47 (the chemical-constituent/aerosol
          // ensemble variants) are deliberately NOT included here: those
          // insert extra "constituent/aerosol type" octets earlier in the
          // template, shifting every later offset, and this decoder doesn't
          // parse those inserted fields - reading a fixed octet 36 for them
          // would silently decode the wrong byte. None of this project's
          // domains (GEPS/REPS/GDPS/RDPS/HRDPS/GFS/HRRR) use those
          // templates today.
          this.PerturbationNumber = -1;
          if (((this.ProductDefinitionTemplateNumber == 1) || (this.ProductDefinitionTemplateNumber == 11)) &&
              (SectionNumbers.length > 36)) {
            this.PerturbationNumber = SectionNumbers[36];
            _print("Perturbation number (ensemble member, from Section 4 Template 4." + this.ProductDefinitionTemplateNumber + "):\t");
            _println(this.PerturbationNumber);
          }
        }

        SectionNumbers = getGrib2Section(5); // Section 5: Data Representation Section

        if (SectionNumbers.length > 1) {
          _print("Number of data points:\t");
          this.NumberOfDataPoints = U_NUMx4(SectionNumbers[6], SectionNumbers[7], SectionNumbers[8], SectionNumbers[9]);
          _println(this.NumberOfDataPoints);

          _print("Data Representation Template Number:\t");
          this.DataRepresentationTemplateNumber = U_NUMx2(SectionNumbers[10], SectionNumbers[11]);
          switch (this.DataRepresentationTemplateNumber) {
            case 0: _println("Grid point data - simple packing"); break;
            case 1: _println("Matrix value - simple packing"); break;
            case 2: _println("Grid point data - complex packing"); break;
            case 3: _println("Grid point data - complex packing and spatial differencing"); break;
            case 4: _println("Grid point data – IEEE floating point data"); break;
            case 40: _println("Grid point data – JPEG 2000 Code Stream Format"); break;
            case 41: _println("Grid point data – Portable Network Graphics (PNG)"); break;
            case 42: _println("Grid point data - CCSDS recommended lossless compression"); break;
            case 50: _println("Spectral data - simple packing"); break;
            case 51: _println("Spherical harmonics data - complex packing"); break;
            case 53: _println("Spectral data for limited area models - complex packing"); break;
            case 61: _println("Grid point data - simple packing with logarithm pre-processing"); break;
            case 200: _println("Run Length Packing With Level Values"); break;
            case 65535: _println("Missing"); break;
            default : _println(this.DataRepresentationTemplateNumber); break;
          }

          _print("Reference value (R):\t");
          this.ReferenceValue = IEEE32(IntToBinary32(U_NUMx4(SectionNumbers[12], SectionNumbers[13], SectionNumbers[14], SectionNumbers[15])));
          _println(this.ReferenceValue);

          _print("Binary Scale Factor (E):\t");
          this.BinaryScaleFactor = S_NUMx2(SectionNumbers[16], SectionNumbers[17]);
          _println(this.BinaryScaleFactor);

          _print("Decimal Scale Factor (D):\t");
          this.DecimalScaleFactor = S_NUMx2(SectionNumbers[18], SectionNumbers[19]);
          _println(this.DecimalScaleFactor);

          _print("Number of bits used for each packed value:\t");
          this.NumberOfBitsUsedForEachPackedValue = SectionNumbers[20];
          _println(this.NumberOfBitsUsedForEachPackedValue);

          _print("Type of original field values:\t");
          this.TypeOfOriginalFieldValues = SectionNumbers[21];
          switch (this.TypeOfOriginalFieldValues) {
            case 0: _println("Floating point"); break;
            case 1: _println("Integer"); break;
            case 255: _println("Missing"); break;
            default: _println(this.TypeOfOriginalFieldValues); break;
          }

          // parameters over 21 used based on packings
          JPEG2000_TypeOfCompression = -1;
          JPEG2000_TargetCompressionRatio = -1;
          CCSDS_CompressionOptionsMask = -1;
          CCSDS_BlockSize = -1;
          CCSDS_ReferenceSampleInterval = -1;
          if (this.DataRepresentationTemplateNumber == 40) { // Grid point data – JPEG 2000 Code Stream Format

            _print("JPEG-2000/Type of Compression:\t");
            JPEG2000_TypeOfCompression = SectionNumbers[22];
            switch (JPEG2000_TypeOfCompression) {
              case 0: _println("Lossless"); break;
              case 1: _println("Lossy"); break;
              case 255: _println("Missing"); break;
              default: _println(JPEG2000_TypeOfCompression); break;
            }

            _print("JPEG-2000/Target compression ratio (M):\t");
            JPEG2000_TargetCompressionRatio = SectionNumbers[23];
            _println(JPEG2000_TargetCompressionRatio);
            //The compression ratio M:1 (e.g. 20:1) specifies that the encoded stream should be less than ((1/M) x depth x number of data points) bits,
            //where depth is specified in octet 20 and number of data points is specified in octets 6-9 of the Data Representation Section.
          }
          else if (this.DataRepresentationTemplateNumber == 42) { // Grid point data - CCSDS recommended lossless compression
            _print("CCSDS compression options mask:\t");
            CCSDS_CompressionOptionsMask = SectionNumbers[22];
            _println(CCSDS_CompressionOptionsMask);

            _print("Block Size:\t");
            CCSDS_BlockSize = SectionNumbers[23];
            _println(CCSDS_BlockSize);

            _print("Reference sample interval:\t");
            CCSDS_ReferenceSampleInterval = U_NUMx2(SectionNumbers[24], SectionNumbers[25]);
            _println(CCSDS_ReferenceSampleInterval);
          }
          else if ((this.DataRepresentationTemplateNumber == 2) || // Grid point data - complex packing
                  (this.DataRepresentationTemplateNumber == 3)) { // Grid point data - complex packing and spatial differencing

            _print("ComplexPacking/Type of Compression:\t");
            ComplexPacking_GroupSplittingMethodUsed = SectionNumbers[22];
            switch (ComplexPacking_GroupSplittingMethodUsed) {
              case 0: _println("Row by row splitting"); break;
              case 1: _println("General group splitting"); break;
              case 255: _println("Missing"); break;
              default: _println(ComplexPacking_GroupSplittingMethodUsed); break;
            }

            _print("ComplexPacking/Missing value management used:\t");
            ComplexPacking_MissingValueManagementUsed = SectionNumbers[23];
            switch (ComplexPacking_MissingValueManagementUsed) {
              case 0: _println("No explicit missing values included within data values"); break;
              case 1: _println("Primary missing values included within data values"); break;
              case 2: _println("Primary and secondary missing values included within data values"); break;
              case 255: _println("Missing"); break;
              default: _println(ComplexPacking_MissingValueManagementUsed); break;
            }

            _print("ComplexPacking/Primary missing value substitute:\t");
            ComplexPacking_PrimaryMissingValueSubstitute = IEEE32(IntToBinary32(U_NUMx4(SectionNumbers[24], SectionNumbers[25], SectionNumbers[26], SectionNumbers[27])));
            _println(ComplexPacking_PrimaryMissingValueSubstitute);

            _print("ComplexPacking/Secondary missing value substitute:\t");
            ComplexPacking_SecondaryMissingValueSubstitute = IEEE32(IntToBinary32(U_NUMx4(SectionNumbers[28], SectionNumbers[29], SectionNumbers[30], SectionNumbers[31])));
            _println(ComplexPacking_SecondaryMissingValueSubstitute);

            _print("ComplexPacking/Number of groups of data values into which field is split:\t");
            ComplexPacking_NumberOfGroupsOfDataValues = U_NUMx4(SectionNumbers[32], SectionNumbers[33], SectionNumbers[34], SectionNumbers[35]);
            _println(ComplexPacking_NumberOfGroupsOfDataValues);

            _print("ComplexPacking/Reference for group widths:\t");
            ComplexPacking_ReferenceForGroupWidths = SectionNumbers[36];
            _println(ComplexPacking_ReferenceForGroupWidths);

            _print("ComplexPacking/Number of bits used for group widths:\t");
            ComplexPacking_NumberOfBitsUsedForGroupWidths = SectionNumbers[37];
            _println(ComplexPacking_NumberOfBitsUsedForGroupWidths);

            _print("ComplexPacking/Reference for group lengths:\t");
            ComplexPacking_ReferenceForGroupLengths = U_NUMx4(SectionNumbers[38], SectionNumbers[39], SectionNumbers[40], SectionNumbers[41]);
            _println(ComplexPacking_ReferenceForGroupLengths);

            _print("ComplexPacking/Length increment for the group lengths:\t");
            ComplexPacking_LengthIncrementForTheGroupLengths = SectionNumbers[42];
            _println(ComplexPacking_LengthIncrementForTheGroupLengths);

            _print("ComplexPacking/True length of last group:\t");
            ComplexPacking_TrueLengthOfLastGroup = U_NUMx4(SectionNumbers[43], SectionNumbers[44], SectionNumbers[45], SectionNumbers[46]);
            _println(ComplexPacking_TrueLengthOfLastGroup);

            _print("ComplexPacking/Number of bits used for the scaled group lengths:\t");
            ComplexPacking_NumberOfBitsUsedForTheScaledGroupLengths = SectionNumbers[47];
            _println(ComplexPacking_NumberOfBitsUsedForTheScaledGroupLengths);

            if (this.DataRepresentationTemplateNumber == 3) { // Grid point data - complex packing and spatial differencing

              _print("ComplexPacking/Order of Spatial Differencing:\t");
              ComplexPacking_OrderOfSpatialDifferencing = SectionNumbers[48];
              _println(ComplexPacking_OrderOfSpatialDifferencing);

              _print("ComplexPacking/Number of octets required in the Data Section to specify the extra descriptors:\t");
              ComplexPacking_NumberOfExtraOctetsRequiredInDataSection = SectionNumbers[49];
              _println(ComplexPacking_NumberOfExtraOctetsRequiredInDataSection);
            }
          }
        }

        //////////////////////////////////////////////////
        if (this.DataAllocated == false) {
          this.DataValues = new float[DATA_numMembers][this.Nx * this.Ny];
          DataTitles = new String[DATA_numMembers];
          DataPerturbationNumbers = new int[DATA_numMembers];
          java.util.Arrays.fill(DataPerturbationNumbers, -1); // 0 is a real (control-member) value, so don't use it as "unset"

          this.DataAllocated = true;
        }
        //////////////////////////////////////////////////

        this.DataPerturbationNumbers[memberID] = this.PerturbationNumber;

        SectionNumbers = getGrib2Section(6); // Section 6: Bit-Map Section

        if (SectionNumbers.length > 1) {
          _print("Bit map indicator:\t");
          Bitmap_Indicator = SectionNumbers[6];
          switch (Bitmap_Indicator) {
            case 0: _println("A bit map applies to this product and is specified in this Section."); break;
            case 254: _println("A bit map defined previously in the same GRIB message applies to this product."); break;
            case 255: _println("A bit map does not apply to this product."); break;
            default : _println("A bit map pre-determined by the originating/generating Centre applies to this product and is not specified in this Section."); break;
          }

          if (Bitmap_Indicator == 0) { // A bit map applies to this product and is specified in this Section.

            this.NullBitmapFlags = new int[(SectionNumbers.length - 7) * 8];

            _println(">>>>> NullBitmapFlags.length", this.NullBitmapFlags.length);

            for (int i = 0; i < SectionNumbers.length - 7; i++) {
              String b = binary(SectionNumbers[7 + i], 8);

              for (int j = 0; j < 8; j++) {
                this.NullBitmapFlags[i * 8 + j] = PApplet.parseInt(b.substring(j, j + 1));
              }
            }
          }
        }

        if (
          (this.DataRepresentationTemplateNumber == 40) || // Grid point data – JPEG 2000 Code Stream Format
          (this.DataRepresentationTemplateNumber == 41) || // Grid point data - Portable Network Graphics (PNG) Format
          (this.DataRepresentationTemplateNumber == 42)    // Grid point data - CCSDS recommended lossless compression
        ) {

          Bitmap_beginPointer = nPointer + 6;

          SectionNumbers = getGrib2Section(7); // Section 7: Data Section

          if (SectionNumbers.length > 100) { // ???????? to handle the case of no bitmap

            Bitmap_endPointer = nPointer;

            int n = Bitmap_beginPointer;

            byte[] imageBytes = new byte[1 + Bitmap_endPointer - Bitmap_beginPointer];
            for (int i = 0; i < imageBytes.length; i++) {
              imageBytes[i] = fileBytes[i + Bitmap_beginPointer];
            }
            this.DataTitles[memberID] = DATA_Filename.replace(".grib2", "");
            if (DATA_numMembers > 1) {
              this.DataTitles[memberID] += nf(memberID, 2);
            }


            if (this.DataRepresentationTemplateNumber == 40) {
              Bitmap_FileName = Jpeg2000Folder + this.DataTitles[memberID] + ".jp2";
            } else if (this.DataRepresentationTemplateNumber == 41) {
              Bitmap_FileName = PngFolder + this.DataTitles[memberID] + ".png";
            } else if (this.DataRepresentationTemplateNumber == 42) {
              Bitmap_FileName = CcsdsFolder + this.DataTitles[memberID] + ".ccsds";
            }

            saveBytes(Bitmap_FileName, imageBytes);
            _println("Bitmap section saved at:", Bitmap_FileName);

            Bitmap_FileLength = 1 + Bitmap_endPointer - Bitmap_beginPointer;
          }
          else {
            this.DataTitles[memberID] = DATA_Filename.replace(".grib2", "");
            if (DATA_numMembers > 1) {
              this.DataTitles[memberID] += nf(memberID, 2);
            }
            Bitmap_FileName = "";
            Bitmap_FileLength = 0;
          }
        }

        else if ((this.DataRepresentationTemplateNumber == 0) || // Grid point data - simple packing

                (this.DataRepresentationTemplateNumber == 2) || // Grid point data - complex packing
                (this.DataRepresentationTemplateNumber == 3)) { // Grid point data - complex packing and spatial differencing

          Bitmap_beginPointer = nPointer + 6;

          //s = getGrib2Section(7); // Section 7: Data Section

          //if (SectionNumbers.length > 1)
          { // ???????? to handle the case of no bitmap

            Bitmap_endPointer = nPointer;

            nPointer = Bitmap_beginPointer;
            int b = 0;

            float[] data = new float[0];

            if (this.DataRepresentationTemplateNumber == 0) { // Grid point data - simple packing

              data = new float[this.NumberOfDataPoints];

              for (int i = 0; i < this.NumberOfDataPoints; i++) {
                int[] m = new int[this.NumberOfBitsUsedForEachPackedValue];
                for (int j = 0; j < m.length; j++) {
                  m[j] = getNthBit(fileBytes[nPointer], b);
                  b += 1;
                  if (b == 8) {
                    b = 0;
                    nPointer += 1;
                  }
                }
                data[i] = U_NUMxI(m);
              }
            }

            if ((this.DataRepresentationTemplateNumber == 2) || // Grid point data - complex packing
                (this.DataRepresentationTemplateNumber == 3)) { // Grid point data - complex packing and spatial differencing

              _println();
              _println("First value(s) of original (undifferenced) scaled data values, followed by the overall minimum of the differences.");

              int FirstValues1 = 0;
              int FirstValues2 = 0;
              int OverallMinimumOfTheDifferences = 0;

              {
                int[] m = new int[8 * ComplexPacking_NumberOfExtraOctetsRequiredInDataSection];
                for (int j = 0; j < m.length; j++) {
                  m[j] = getNthBit(fileBytes[nPointer], b);

                  b += 1;
                  if (b == 8) {
                    b = 0;
                    nPointer += 1;
                  }
                }
                FirstValues1 = S_NUMxI(m);
                _println("FirstValues1 =", FirstValues1);
              }

              if (ComplexPacking_OrderOfSpatialDifferencing == 2) { //second order spatial differencing

                int[] m = new int[8 * ComplexPacking_NumberOfExtraOctetsRequiredInDataSection];
                for (int j = 0; j < m.length; j++) {
                  m[j] = getNthBit(fileBytes[nPointer], b);
                  b += 1;
                  if (b == 8) {
                    b = 0;
                    nPointer += 1;
                  }
                }
                FirstValues2 = S_NUMxI(m);
                _println("FirstValues2 =", FirstValues2);
              }

              {
                int[] m = new int[8 * ComplexPacking_NumberOfExtraOctetsRequiredInDataSection];
                for (int j = 0; j < m.length; j++) {
                  m[j] = getNthBit(fileBytes[nPointer], b);
                  b += 1;
                  if (b == 8) {
                    b = 0;
                    nPointer += 1;
                  }
                }

                OverallMinimumOfTheDifferences = S_NUMxI(m);
                _println("OverallMinimumOfTheDifferences =", OverallMinimumOfTheDifferences);
              }

              // read the group reference values
              int[] group_refs = new int[ComplexPacking_NumberOfGroupsOfDataValues];

              for (int i = 0; i < ComplexPacking_NumberOfGroupsOfDataValues; i++) {
                int[] m = new int[this.NumberOfBitsUsedForEachPackedValue];
                for (int j = 0; j < m.length; j++) {
                  m[j] = getNthBit(fileBytes[nPointer], b);
                  b += 1;
                  if (b == 8) {
                    b = 0;
                    nPointer += 1;
                  }
                }
                group_refs[i] = U_NUMxI(m);
              }
              // _println(group_refs);

              //Bits set to zero shall be appended where necessary to ensure this sequence of numbers ends on an octet boundary.
              if (b != 0) {
                b = 0;
                nPointer += 1;
              }

              // read the group widths
              int[] group_widths = new int[ComplexPacking_NumberOfGroupsOfDataValues];

              for (int i = 0; i < ComplexPacking_NumberOfGroupsOfDataValues; i++) {
                int[] m = new int[ComplexPacking_NumberOfBitsUsedForGroupWidths];
                for (int j = 0; j < m.length; j++) {
                  m[j] = getNthBit(fileBytes[nPointer], b);
                  b += 1;
                  if (b == 8) {
                    b = 0;
                    nPointer += 1;
                  }
                }
                group_widths[i] = U_NUMxI(m);

                group_widths[i] += ComplexPacking_ReferenceForGroupWidths;
              }
              // _println(group_widths);

              //Bits set to zero shall be appended where necessary to ensure this sequence of numbers ends on an octet boundary.
              if (b != 0) {
                b = 0;
                nPointer += 1;
              }

              // read the group lengths
              int[] group_lengths = new int[ComplexPacking_NumberOfGroupsOfDataValues];

              if (ComplexPacking_GroupSplittingMethodUsed == 1) {
                for (int i = 0; i < ComplexPacking_NumberOfGroupsOfDataValues; i++) {
                  int[] m = new int[ComplexPacking_NumberOfBitsUsedForTheScaledGroupLengths];
                  for (int j = 0; j < m.length; j++) {
                    m[j] = getNthBit(fileBytes[nPointer], b);
                    b += 1;
                    if (b == 8) {
                      b = 0;
                      nPointer += 1;
                    }
                  }
                  group_lengths[i] = U_NUMxI(m);

                  group_lengths[i] = group_lengths[i] * ComplexPacking_LengthIncrementForTheGroupLengths + ComplexPacking_ReferenceForGroupLengths;
                }
                group_lengths[ComplexPacking_NumberOfGroupsOfDataValues - 1] = ComplexPacking_TrueLengthOfLastGroup;
              }
              else {
                _println("Error: It does not support this splitting method:", ComplexPacking_GroupSplittingMethodUsed);
              }
              // _println(group_lengths);

              //Bits set to zero shall be appended where necessary to ensure this sequence of numbers ends on an octet boundary.
              if (b != 0) {
                b = 0;
                nPointer += 1;
              }

              // check
              int total = 0;
              for (int i = 0; i < ComplexPacking_NumberOfGroupsOfDataValues; i++) {
                total += group_lengths[i];
              }
              if (total != this.NumberOfDataPoints) {
              //if (total != this.Np) {
                _println("Error: Size mismatch!");
              }

              data = new float[total];

              int count = 0;

              for (int i = 0; i < ComplexPacking_NumberOfGroupsOfDataValues; i++) {
                if (group_widths[i] != 0) {
                  for (int j = 0; j < group_lengths[i]; j++) {
                    int[] m = new int[group_widths[i]];
                    for (int k = 0; k < m.length; k++) {
                      m[k] = getNthBit(fileBytes[nPointer], b);
                      b += 1;
                      if (b == 8) {
                        b = 0;
                        nPointer += 1;
                      }
                    }

                    data[count] = U_NUMxI(m) + group_refs[i];

                    count += 1;
                  }
                }
                else {
                  for (int j = 0; j < group_lengths[i]; j++) {
                    data[count] = group_refs[i];

                    count += 1;
                  }
                }
              }

              // not sure if this algorithm works fine for complex packing WITHOUT spatial differencing ?????
              if (this.DataRepresentationTemplateNumber == 3) { // Grid point data - complex packing and spatial differencing

                // spatial differencing
                if (ComplexPacking_OrderOfSpatialDifferencing == 1) { // case of first order
                  data[0] = FirstValues1;
                  for (int i = 1; i < total; i++) {
                    data[i] += OverallMinimumOfTheDifferences;
                    data[i] = data[i] + data[i - 1];
                  }
                }
                else if (ComplexPacking_OrderOfSpatialDifferencing == 2) { // case of second order
                  data[0] = FirstValues1;
                  data[1] = FirstValues2;
                  for (int i = 2; i < total; i++) {
                    data[i] += OverallMinimumOfTheDifferences;
                    data[i] = data[i] + (2 * data[i - 1]) - data[i - 2];
                  }
                }
              }
            }

            // Mode  0 +x, -y, adjacent x, adjacent rows same dir
            // Mode  64 +x, +y, adjacent x, adjacent rows same dir
            if ((this.ScanningMode == 0) || (this.ScanningMode == 64)) {
              // Mode  128 -x, -y, adjacent x, adjacent rows same dir
              // Mode  192 -x, +y, adjacent x, adjacent rows same dir
              // change -x to +x ie east to west -> west to east
            } else if ((this.ScanningMode == 128) || (this.ScanningMode == 192)) {
              float tmp;
              int mid = (int) this.Nx / 2;
              //System.out.println( "this.Nx =" +this.Nx +" mid ="+ mid );
              for (int index = 0; index < data.length; index += this.Nx) {
                for (int idx = 0; idx < mid; idx++) {
                  tmp = data[index + idx];
                  data[index + idx] = data[index + this.Nx - idx - 1];
                  data[index + this.Nx - idx - 1] = tmp;
                  //System.out.println( "switch " + (index + idx) + " " +
                  //(index + this.Nx -idx -1) );
                }
              }
            }
            else {
              // scanMode == 16, 80, 144, 208 adjacent rows scan opposite dir
              float tmp;
              int mid = (int) this.Nx / 2;
              //System.out.println( "this.Nx =" +this.Nx +" mid ="+ mid );
              for (int index = 0; index < data.length; index += this.Nx) {
                int row = (int) index / this.Nx;
                if (row % 2 == 1) {  // odd numbered row, calculate reverse index
                  for (int idx = 0; idx < mid; idx++) {
                    tmp = data[index + idx];
                    data[index + idx] = data[index + this.Nx - idx - 1];
                    data[index + this.Nx - idx - 1] = tmp;
                    //System.out.println( "switch " + (index + idx) + " " +
                    //(index + this.Nx -idx -1) );
                  }
                }
              }
            }

            //Bits set to zero shall be appended where necessary to ensure this sequence of numbers ends on an octet boundary.
            if (b != 0) {
              b = 0;
              nPointer += 1;
            }

            nPointer -= 1; // <<<<????

            _println("nPointer", nPointer);
            _println("fileBytes.length", fileBytes.length);

            _println("data.length", data.length);
            _println("Nx X Ny", this.Nx, this.Ny, this.Nx * this.Ny);

            float BB = pow(2, this.BinaryScaleFactor);
            float DD = pow(10, this.DecimalScaleFactor);
            float RR = this.ReferenceValue;

            if (Bitmap_Indicator == 0) { // A bit map applies to this product

              int i = -1;
              for (int q = 0; q < this.Nx * this.Ny; q++) {
                if (this.NullBitmapFlags[q] == 0) {
                  this.DataValues[memberID][q] = FLOAT_undefined;
                }
                else {
                  i += 1;

                  this.DataValues[memberID][q] = ((data[i] * BB) + RR) / DD;
                }
              }
            }
            else {
              for (int q = 0; q < this.Nx * this.Ny; q++) {
                int i = q;

                this.DataValues[memberID][q] = ((data[i] * BB) + RR) / DD;
              }
            }

            this.DataTitles[memberID] = DATA_Filename.replace(".grib2", "");
            if (DATA_numMembers > 1) {
              this.DataTitles[memberID] += nf(memberID, 2);
            }
            Bitmap_FileName = Jpeg2000Folder + this.DataTitles[memberID] + ".jp2"; // not a jp2 file!
            Bitmap_FileLength = 1 + Bitmap_endPointer - Bitmap_beginPointer;

          }
          /*
          else {
            this.DataTitles[memberID] = DATA_Filename.replace(".grib2", "");
            if (DATA_numMembers > 1) {
              this.DataTitles[memberID] += nf(memberID, 2);
            }
            Bitmap_FileName = "";
            Bitmap_FileLength = 0;
          }
          */

        }

        SectionNumbers = getGrib2Section(8); // Section 8: 7777


        try {
          if (Bitmap_FileName.equals("")) {
            // No compressed bitmap was ever saved for this message: Section 7
            // came back <= 100 bytes (see the "to handle the case of no
            // bitmap" branch above), which sets Bitmap_FileName = "" instead
            // of a real path. That's a genuinely degenerate/all-missing
            // field (e.g. a near-constant grid that JPEG2000-compresses down
            // to almost nothing), not a download error - but previously
            // nothing guarded against it here, so loadBytes("") returned
            // null and crashed the whole download thread with an uncaught
            // NullPointerException inside Grib2JpegDecoder.decode (confirmed
            // via a crash on HRDPS TCDC_Sfc/PRMSL_MSL at forecast hour 0).
            // Mark the whole grid undefined for this message rather than
            // crashing the batch or silently leaving Java's default 0.0f,
            // which downstream code would otherwise treat as a real reading.
            for (int q = 0; q < this.Nx * this.Ny; q++) {
              this.DataValues[memberID][q] = FLOAT_undefined;
            }
          }
          else if (this.DataRepresentationTemplateNumber == 40) { // Grid point data – JPEG 2000 Code Stream Format

            _println("Openning:", Bitmap_FileName);

            byte[] buf = loadBytes(Bitmap_FileName);

            String[] argv = new String[4];
            argv[0] = "-rate";
            argv[1] = nf(this.NumberOfBitsUsedForEachPackedValue, 0); // number of bits per pixel
            argv[2] = "-verbose";
            argv[3] = "off";

            Grib2JpegDecoder g2j = new Grib2JpegDecoder(argv);

            g2j.decode(buf);

            _println("g2j.data.length", g2j.data.length);
            _println("Nx X Ny", this.Nx, this.Ny, this.Nx * this.Ny);

            float BB = pow(2, this.BinaryScaleFactor);
            float DD = pow(10, this.DecimalScaleFactor);
            float RR = this.ReferenceValue;

            if (Bitmap_Indicator == 0) { // A bit map applies to this product

              int i = -1;
              for (int q = 0; q < this.Nx * this.Ny; q++) {
                if (this.NullBitmapFlags[q] == 0) {
                  this.DataValues[memberID][q] = FLOAT_undefined;
                }
                else {
                  i += 1;

                  this.DataValues[memberID][q] = ((g2j.data[i] * BB) + RR) / DD;
                }
              }
            }
            else {
              for (int q = 0; q < this.Nx * this.Ny; q++) {
                int i = q;

                this.DataValues[memberID][q] = ((g2j.data[i] * BB) + RR) / DD;
              }
            }
          }
          else if (this.DataRepresentationTemplateNumber == 41) { // Grid point data - Portable Network Graphics (PNG) Format
            _println("Openning:", Bitmap_FileName);

            File inputFile = new File(Bitmap_FileName);
            BufferedImage image = ImageIO.read(inputFile);

            byte[] data = ((DataBufferByte) image.getRaster().getDataBuffer()).getData();

            float BB = pow(2, this.BinaryScaleFactor);
            float DD = pow(10, this.DecimalScaleFactor);
            float RR = this.ReferenceValue;

            for (int q = 0; q < this.Nx * this.Ny; q++) {
              int pos = q * 3; // RGB
              int val = ((data[pos + 2] & 0xFF) << 16) | ((data[pos + 1] & 0xFF) << 8) | (data[pos] & 0xFF);
              this.DataValues[memberID][q] = ((val * BB) + RR) / DD;
            }
          } else if (this.DataRepresentationTemplateNumber == 42) { // Grid point data - CCSDS recommended lossless compression
            _println("Openning:", Bitmap_FileName);

            byte[] buf = loadBytes(Bitmap_FileName);

            int nBytes = (this.NumberOfBitsUsedForEachPackedValue + 7) / 8;

            Memory inputMemory = new Memory(Bitmap_FileLength);
            Memory outputMemory = new Memory((long) nBytes * this.Np);

            inputMemory.write(0, buf, 0, buf.length);

            AecStream decoder = AecStream.create(
              this.NumberOfBitsUsedForEachPackedValue,
              CCSDS_BlockSize,
              CCSDS_ReferenceSampleInterval,
              CCSDS_CompressionOptionsMask
            );

            decoder.setInputMemory(inputMemory);
            decoder.setOutputMemory(outputMemory);

            int err = LibAec.aec_buffer_decode(decoder);
            if(err != 0) {
              println("CCSDS decode error:", err);
            }

            byte[] out = new byte[nBytes * this.Np];
            outputMemory.read(0, out, 0, out.length);

            float BB = pow(2, this.BinaryScaleFactor);
            float DD = pow(10, this.DecimalScaleFactor);
            float RR = this.ReferenceValue;

            ByteBuffer data = ByteBuffer.wrap(out);

            if (Bitmap_Indicator == 0) { // A bit map applies to this product
              for (int q = 0; q < this.Nx * this.Ny; q++) {
                if (this.NullBitmapFlags[q] == 0) {
                  this.DataValues[memberID][q] = FLOAT_undefined;
                }
                else {
                  long value =
                    (nBytes == 1) ? Byte.toUnsignedLong(data.get()) :
                    (nBytes == 2) ? Short.toUnsignedLong(data.getShort()) :
                    (nBytes == 4) ? Integer.toUnsignedLong(data.getInt()) :
                    data.getLong();

                  this.DataValues[memberID][q] = (RR + value * BB) / DD;
                }
              }
            }
            else {
              for (int q = 0; q < this.Nx * this.Ny; q++) {
                long value =
                  (nBytes == 1) ? Byte.toUnsignedLong(data.get()) :
                  (nBytes == 2) ? Short.toUnsignedLong(data.getShort()) :
                  (nBytes == 4) ? Integer.toUnsignedLong(data.getInt()) :
                  data.getLong();

                this.DataValues[memberID][q] = (RR + value * BB) / DD;
              }
            }
          }
        }
        catch (IOException e) {
          _println("error:", e);
        }
      }
    }
  }

  String[][] CalendarMONTH = {
      {"January", "janvier"},
      {"February", "février"},
      {"March", "mars"},
      {"April", "avril"},
      {"May", "mai"},
      {"June", "juin"},
      {"July", "juillet"},
      {"August", "août"},
      {"September", "septembre"},
      {"October", "octobre"},
      {"November", "novembre"},
      {"December", "décembre"}
  };

  int CalendarLength[] = {
    31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31
  };

  int Convert2Date (int _MONTH, int _DAY) {
    int k = 0;
    for (int i = 0; i < (_MONTH - 1); i += 1) {
      for (int j = 0; j < CalendarLength[i]; j += 1) {
        k += 1;
        if (k == 365) k = 0;
      }
    }
    k += _DAY - 1;

    k = k % 365;
    return k;
  }

  static int debug = 0;

  static void _print() {
    if (debug > 0) print();
  }

  static void _print(byte what) {
    if (debug > 0) print(what);
  }

  static void _print(boolean what) {
    if (debug > 0) print(what);
  }

  static void _print(int what) {
    if (debug > 0) print(what);
  }

  static void _print(long what) {
    if (debug > 0) print(what);
  }

  static void _print(float what) {
    if (debug > 0) print(what);
  }

  static void _print(double what) {
    if (debug > 0) print(what);
  }

  static void _print(String what) {
    if (debug > 0) print(what);
  }

  static void _print(Object... variables) {
    if (debug > 0) print(variables);
  }


  static void _println() {
    if (debug > 0) println();
  }

  static void _println(byte what) {
    if (debug > 0) println(what);
  }

  static void _println(boolean what) {
    if (debug > 0) println(what);
  }

  static void _println(int what) {
    if (debug > 0) println(what);
  }

  static void _println(long what) {
    if (debug > 0) println(what);
  }

  static void _println(float what) {
    if (debug > 0) println(what);
  }

  static void _println(double what) {
    if (debug > 0) println(what);
  }

  static void _println(String what) {
    if (debug > 0) println(what);
  }

  static void _println(Object... variables) {
    if (debug > 0) println(variables);
  }

  // ============================================================
  // XML point-sample export (grib2_solarchvision/solarchvision_bim
  // multi-model export schema). Wired to auto=XML and the
  // xml-export.yml GitHub Actions job matrix.
  //
  // Root: <grib2_solarchvision name="..." latitude="..." longitude="...">
  //   one file per stationAndNearbyPoints+= location (see exportRunSamplesXML) - the
  //   root's own name/latitude/longitude are that location's.
  //   <head>
  //     <parameter id="discipline|category|paramNumber|surfaceType"
  //                name="..." unit="..."/> (one per distinct
  //                layer/level actually present; id is assumed unique
  //                per parameter - see the seenParamIds check below)
  //     <model id="..." center_id="..." center="..."/> (one per
  //            model_id/domain referenced by a <sample> below -
  //            center_id/center are the GRIB2-decoded originating
  //            centre id/name, see buildModelLegendXML)
  //   </head>
  //   <body>
  //     <sample param="..." forecast_hour="..." valid_time="..."
  //             lon="..." lat="..." dist_km="..." dist_ring="..."
  //             [dist_angle="..."] [snapped="true"]
  //             model_id="..." run_time="..." [member="..."]>value</sample>
  //   </body>
  //
  // snapped only ever appears on a dist_ring="0" sample, and only
  // when the requested station landed within GRID_SNAP_EPSILON_KM of
  // an actual grid vertex - the common case is its absence, meaning
  // that sample's value is the bilinear interpolation of the 4
  // vertices surrounding the request rather than one vertex's raw
  // value. See exportRunSamplesXML.
  //
  // dist_angle is the opposite: present only on dist_ring="1"/"2"
  // samples (never ring0, whose distance is ~0 - no bearing is
  // meaningful there). It's the TRUE compass bearing (0-360,
  // clockwise from north) from the requested station to where that
  // sample's grid vertex actually landed - not whatever bearing a
  // ring2 point may have been originally constructed at, and ring1
  // has no "requested" bearing at all (it's either cardinal
  // grid-neighbors or interpolation corners, see exportRunSamplesXML).
  // Computed purely from lon/lat, so it's correct regardless of the
  // source grid's own projection (lat/lon, polar-stereographic,
  // Lambert, ...). See bearingBetween.
  //
  // windspd/winddir (param category 2, numbers 1/0) are always
  // earth-relative (speed and direction relative to true north) by
  // construction - this decoder rotates grid-relative windU/windV into
  // earth-relative components itself (see windVectorsAreGridRelative,
  // gridRelativeToEarthRelativeWind) before computing windspd/winddir
  // from them, rather than exporting raw grid-relative components for a
  // downstream consumer to rotate - the downstream side has no access to
  // the source grid's own projection metadata needed to do that
  // correctly. The rotation is applied per decoded message based on
  // Section 3's own "resolution and component flags" bit, never assumed
  // from the model/domain name.
  // ============================================================

  float Sample_StationLon = 0;
  float Sample_StationLat = 0;

  String xmlEscape (String s) {
    if (s == null) return "";
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;");
  }

  String formatYYYYMMDDHH (int y, int mo, int d, int h) {
    return nf(y, 4) + nf(mo, 2) + nf(d, 2) + nf(h, 2);
  }

  String runTimeString () {
    return formatYYYYMMDDHH(DATA_ModelYear, DATA_ModelMonth, DATA_ModelDay, DATA_ModelRun);
  }

  int forecastHourForTimeID (int timeID) {
    return DATA_ModelBegin + timeID * DATA_ModelStep;
  }

  String validTimeString (int forecastHour) {
    Calendar cal = Calendar.getInstance(java.util.TimeZone.getTimeZone("UTC"));
    cal.clear();
    cal.set(DATA_ModelYear, DATA_ModelMonth - 1, DATA_ModelDay, DATA_ModelRun, 0, 0);
    cal.add(Calendar.HOUR_OF_DAY, forecastHour);
    return formatYYYYMMDDHH(
      cal.get(Calendar.YEAR),
      cal.get(Calendar.MONTH) + 1,
      cal.get(Calendar.DAY_OF_MONTH),
      cal.get(Calendar.HOUR_OF_DAY)
    );
  }

  // Composite "param" id shared by the header legend entry and every
  // sample that references it.
  String parameterCompositeId (int layerID, int levelID) {
    return allParameterDiscipline[layerID][levelID] + "|" +
           allParameterCategory[layerID][levelID] + "|" +
           allParameterNumber[layerID][levelID] + "|" +
           allParameterSurfaceType[layerID][levelID];
  }

  // Builds one <parameter> legend line. allParameterNamesAndUnits
  // slots follow the existing on-screen "Name(unit)" convention
  // (e.g. "Temperature(C)"); split that back into name/unit here.
  String buildParameterLegendXML (int layerID, int levelID) {
    String nameAndUnit = allParameterNamesAndUnits[layerID][levelID];
    if (nameAndUnit == null) nameAndUnit = "";

    String name = nameAndUnit;
    String unit = "";
    int openParen = nameAndUnit.lastIndexOf('(');
    if ((openParen >= 0) && nameAndUnit.endsWith(")")) {
      name = nameAndUnit.substring(0, openParen);
      unit = nameAndUnit.substring(openParen + 1, nameAndUnit.length() - 1);
    }

    return "    <parameter id=\"" + parameterCompositeId(layerID, levelID) +
           "\" name=\"" + xmlEscape(name) +
           "\" unit=\"" + xmlEscape(unit) + "\"/>";
  }

  // WMO Table C-1's own text for GRIB2 Section 1's originating centre
  // id 54 is just "Montreal (RSMC)" - a city and a role designation,
  // not the organization's name - unlike every other centre id
  // actually used by this export (7, 98), which already read as
  // "Organization Name (ABBREVIATION)". This keeps that one id's
  // legend entry consistent with the rest rather than leaving the
  // table's own gap exposed in the XML export.
  String xmlCentreName (int centreId, String wmoTableName) {
    if (centreId == 54) return "Canadian Meteorological Centre (CMC)";
    return wmoTableName;
  }

  // Builds the one <model> legend line for the domain currently being
  // exported (one call to exportRunSamplesXML always covers exactly
  // one domain). dataCentreID/dataCentre are populated during decode,
  // straight from GRIB2 Section 1's "Identification of originating/
  // generating centre" octet (see GRIB2CLASS.IdentificationOfCentre),
  // not the friendlier CMC/NOAA/ECMWF strings used for the on-screen
  // attribution text elsewhere, which are keyed off each domain's own
  // DOMAIN_PROPERTY02 config label rather than anything decoded from
  // the file itself.
  String buildModelLegendXML () {
    return "    <model id=\"" + xmlEscape(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01]) +
           "\" center_id=\"" + dataCentreID +
           "\" center=\"" + xmlEscape(xmlCentreName(dataCentreID, dataCentre)) + "\"/>";
  }

  // Great-circle destination point: given a start lon/lat, a bearing
  // (degrees clockwise from north) and a distance in km, returns the
  // [lon, lat] reached. Used for ring2's 8 circle points, which are
  // placed at the actual requested km distance - independent of grid
  // spacing or projection, unlike ring1 (grid-index neighbors).
  float[] destinationPoint (float lon1, float lat1, float bearingDeg, float distanceKm) {
    float angularDistanceDeg = (distanceKm / FLOAT_r_Earth_km) * (180.0f / PI);

    float lat2 = asin_ang(
      sin_ang(lat1) * cos_ang(angularDistanceDeg) +
      cos_ang(lat1) * sin_ang(angularDistanceDeg) * cos_ang(bearingDeg)
    );

    float lon2 = lon1 + atan2_ang(
      sin_ang(bearingDeg) * sin_ang(angularDistanceDeg) * cos_ang(lat1),
      cos_ang(angularDistanceDeg) - sin_ang(lat1) * sin_ang(lat2)
    );

    return new float[] { lon2, lat2 };
  }

  // Forward azimuth (compass bearing, 0-360 clockwise from true north)
  // from one lon/lat to another - the geometric inverse of
  // destinationPoint. Used for the XML "dist_angle" attribute: the
  // TRUE bearing from the requested station to where a ring1/ring2
  // sample's grid vertex actually landed (not the bearing it may have
  // been originally constructed at - ring2's vertex is snapped to its
  // nearest grid cell after destinationPoint picks the exact-km point,
  // ring1 has no "requested" bearing at all), consistent with dist_km
  // already reporting the true distance to that same landed vertex.
  // Never computed for ring0 - see buildSampleXML/buildInterpolatedSampleXML.
  float bearingBetween (float lon1, float lat1, float lon2, float lat2) {
    float deltaLon = lon2 - lon1;
    float bearingDeg = atan2_ang(
      sin_ang(deltaLon) * cos_ang(lat2),
      cos_ang(lat1) * sin_ang(lat2) - sin_ang(lat1) * cos_ang(lat2) * cos_ang(deltaLon)
    );
    return (bearingDeg + 360) % 360;
  }

  // Samples one grid point's already-decoded, already-unit-converted
  // value and formats it as one self-contained <sample> element.
  // Returns null if the point falls outside the grid or the value is
  // undefined there (e.g. a bitmap-masked land/sea point), so the
  // caller just skips it. snapped is only ever true for a ring0 point
  // that landed within GRID_SNAP_EPSILON_KM of the requested station -
  // see exportRunSamplesXML.
  // The XML "member" attribute itself is always the file-order loop
  // index (memberID) now, at both call sites below - not this value.
  // Some centers don't reliably encode Section 4 Template 4.1/4.11's own
  // "Perturbation number" octet, a layer whose ensemble template this
  // decoder doesn't parse that octet for (e.g. the chemical-constituent/
  // aerosol templates 4.41/4.43/4.45/4.47 - see the comment above where
  // PerturbationNumber is parsed), and a layer that's derived in
  // post-processing rather than decoded from its own GRIB2 message
  // (e.g. windspd/winddir - see DOWNLOAD_DATA_GRID) never gets this
  // slot populated at all, so it silently reads back as Java's int
  // default of 0 - indistinguishable from a genuinely parsed member
  // 0 - rather than a clear "unset". Loop order is what's actually
  // exported, but this is kept and logged under DEBUG=1 (see
  // GRIB2CLASS.PerturbationNumber / allDataMembers) so a mismatch
  // between the two is still visible when investigating, instead of
  // silently discarding the decoded value.
  int decodedMemberNumber (int timeID, int layerID, int levelID, int memberID) {
    int parsed = allDataMembers[timeID][layerID][levelID][memberID];
    int decoded = (parsed >= 0) ? parsed : memberID;
    if (decoded != memberID) {
      _println("decodedMemberNumber: loop member " + memberID + " vs decoded " + decoded +
        " (timeID=" + timeID + ", layerID=" + layerID + ", levelID=" + levelID + ")");
    }
    return decoded;
  }

  String buildSampleXML (
    int timeID, int layerID, int levelID, int memberID,
    int ix, int iy, int distRing, boolean isEnsemble, boolean snapped
  ) {
    if ((ix < 0) || (ix >= gridNx) || (iy < 0) || (iy >= gridNy)) return null;

    int q = iy * gridNx + ix;
    float value = allDataValues[timeID][layerID][levelID][memberID][q];
    if (is_undefined_FLOAT(value)) return null;

    float[] gridLonLat = getLonLat((float) ix, (float) iy);
    float gridLon = gridLonLat[0];
    float gridLat = gridLonLat[1];

    float distKm = dist_lon_lat(Sample_StationLon, Sample_StationLat, gridLon, gridLat);

    int forecastHour = forecastHourForTimeID(timeID);

    StringBuilder s = new StringBuilder();
    s.append("    <sample");
    s.append(" param=\"").append(parameterCompositeId(layerID, levelID)).append("\"");
    s.append(" forecast_hour=\"").append(forecastHour).append("\"");
    s.append(" valid_time=\"").append(validTimeString(forecastHour)).append("\"");
    s.append(" lon=\"").append(String.format("%.7f", gridLon)).append("\"");
    s.append(" lat=\"").append(String.format("%.7f", gridLat)).append("\"");
    s.append(" dist_km=\"").append(String.format("%.3f", distKm)).append("\"");
    s.append(" dist_ring=\"").append(distRing).append("\"");
    if (distRing > 0) { // ring0's distance is ~0 - no meaningful bearing to report there
      float distAngle = bearingBetween(Sample_StationLon, Sample_StationLat, gridLon, gridLat);
      s.append(" dist_angle=\"").append(String.format("%.1f", distAngle)).append("\"");
    }
    if (snapped) {
      s.append(" snapped=\"true\"");
    }
    // data_center_id moved to the <model> legend line in <head> - see
    // buildModelLegendXML - since it's a function of model_id alone,
    // not of the individual sample; model_id below is still what a
    // consumer looks it up by.
    s.append(" model_id=\"").append(xmlEscape(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01])).append("\"");
    s.append(" run_time=\"").append(runTimeString()).append("\"");
    if (isEnsemble) {
      decodedMemberNumber(timeID, layerID, levelID, memberID); // DEBUG=1 only - see decodedMemberNumber's own comment
      s.append(" member=\"").append(memberID).append("\"");
    }
    s.append(">").append(String.format("%.2f", value)).append("</sample>");

    return s.toString();
  }

  // Bilinearly interpolates the 4 grid vertices surrounding a
  // requested station point and returns one <sample> representing the
  // value AT that exact point (lon/lat on the sample are the
  // requested station's own coordinates, not a grid vertex; dist_km is
  // always 0 by construction). Returns null if any of the 4 corners
  // falls outside the grid or is undefined there - interpolating
  // across a mask boundary (e.g. a land/sea edge) isn't attempted,
  // same policy as a single undefined point elsewhere in this file.
  // Only called when the station did NOT land within
  // GRID_SNAP_EPSILON_KM of a grid vertex - see exportRunSamplesXML.
  String buildInterpolatedSampleXML (
    int timeID, int layerID, int levelID, int memberID,
    int ix0, int iy0, float fracX, float fracY,
    float stationLon, float stationLat, boolean isEnsemble
  ) {
    int ix1 = ix0 + 1;
    int iy1 = iy0 + 1;

    if ((ix0 < 0) || (ix1 >= gridNx) || (iy0 < 0) || (iy1 >= gridNy)) return null;

    float[] values = allDataValues[timeID][layerID][levelID][memberID];
    float v00 = values[iy0 * gridNx + ix0];
    float v10 = values[iy0 * gridNx + ix1];
    float v01 = values[iy1 * gridNx + ix0];
    float v11 = values[iy1 * gridNx + ix1];

    if (is_undefined_FLOAT(v00) || is_undefined_FLOAT(v10) ||
        is_undefined_FLOAT(v01) || is_undefined_FLOAT(v11)) return null;

    float value =
      v00 * (1 - fracX) * (1 - fracY) +
      v10 * fracX       * (1 - fracY) +
      v01 * (1 - fracX) * fracY +
      v11 * fracX       * fracY;

    int forecastHour = forecastHourForTimeID(timeID);

    StringBuilder s = new StringBuilder();
    s.append("    <sample");
    s.append(" param=\"").append(parameterCompositeId(layerID, levelID)).append("\"");
    s.append(" forecast_hour=\"").append(forecastHour).append("\"");
    s.append(" valid_time=\"").append(validTimeString(forecastHour)).append("\"");
    s.append(" lon=\"").append(String.format("%.7f", stationLon)).append("\"");
    s.append(" lat=\"").append(String.format("%.7f", stationLat)).append("\"");
    s.append(" dist_km=\"").append(String.format("%.3f", 0.0)).append("\"");
    s.append(" dist_ring=\"0\"");
    // data_center_id moved to the <model> legend line in <head> - see
    // buildModelLegendXML - since it's a function of model_id alone,
    // not of the individual sample; model_id below is still what a
    // consumer looks it up by.
    s.append(" model_id=\"").append(xmlEscape(DATA_allDomains[Current_domainID][DOMAIN_PROPERTY01])).append("\"");
    s.append(" run_time=\"").append(runTimeString()).append("\"");
    if (isEnsemble) {
      decodedMemberNumber(timeID, layerID, levelID, memberID); // DEBUG=1 only - see decodedMemberNumber's own comment
      s.append(" member=\"").append(memberID).append("\"");
    }
    s.append(">").append(String.format("%.2f", value)).append("</sample>");

    return s.toString();
  }

  // Bearings for ring2's 8 circle points (degrees clockwise from
  // north): N, NE, E, SE, S, SW, W, NW.
  float[] CIRCLE_BEARINGS = { 0, 45, 90, 135, 180, 225, 270, 315 };

  // How close (in real km, not grid-index units) a requested station
  // has to land to an actual grid vertex to use that vertex's raw
  // value directly instead of bilinearly interpolating. Deliberately
  // tiny (1m) and expressed as a physical distance rather than a
  // fraction of a grid cell, so it behaves the same way regardless of
  // a domain's resolution - a fixed index-fraction epsilon would
  // effectively almost always "snap" on a coarse ensemble grid and
  // almost never on a fine one, which isn't what this is for: it's
  // meant to catch a station that's deliberately grid-aligned (e.g. a
  // test coordinate copied from the grid itself), not to change
  // behavior based on which domain happens to be running.
  float GRID_SNAP_EPSILON_KM = 0.001f;

  // Exports one requested station's samples - across every time/layer/
  // level/member currently loaded for this domain/run - into its own
  // self-contained XML file (one file per model-run *per location*;
  // see the AUTO_XML caller, which loops this once per
  // stationAndNearbyPoints+= entry). The station's own name/lat/lon become
  // the XML root's own name="..."/latitude="..."/longitude="..."
  // attributes, so unlike the old shared-file convention, a station's
  // identity no longer has to be inferred from a ring0 sample's own
  // lon/lat.
  //
  // Point count is fixed and small regardless of the requested km:
  // ring0 (1 point) always - either a grid vertex's raw value, if the
  // station landed within GRID_SNAP_EPSILON_KM of one, or the bilinear
  // interpolation of the 4 vertices surrounding it otherwise. ring1
  // (4 points: that vertex's cardinal neighbors in the snapped case,
  // or the same 4 corners ring0 interpolated from otherwise) is added
  // whenever km > 0 OR km == -1 (see stationAndNearbyPoints+= parsing
  // comment for the -1 sentinel). ring2 (8 true-circle points at the
  // requested km) is added only when km > 0 - never for km == -1, and
  // never for an ensemble domain regardless of km, since each point
  // there already costs ~DATA_numMembers samples and stays capped at
  // ring0+ring1 (5 points).
  //
  // The three decisions below are pulled out as their own pure
  // functions (no field reads, same stationKm/isEnsemble inputs
  // exportRunSamplesXML already has in scope) purely so they're unit-
  // testable on their own - see RingSelectionTest - rather than only
  // reachable by exercising the full XML export path. This
  // mirrors solarchvision_bim's own convert_LocalToUTC extraction:
  // same logic, same call site, just pulled out of the method that
  // used to inline it.

  // ring1 is included whenever km > 0 OR km == -1 (the "ring1, never
  // ring2" sentinel) - it only needs the grid's own adjacency, not the
  // requested km itself.
  boolean wantsRing1 (float stationKm) {
    return (stationKm > 0) || (stationKm == -1);
  }

  // ring2 is included only when km > 0 on a non-ensemble domain -
  // never for km == -1, and never for an ensemble domain regardless
  // of km (each ring2 point there already costs ~DATA_numMembers
  // samples, so ensemble domains stay capped at ring0+ring1).
  boolean wantsRing2 (float stationKm, boolean isEnsemble) {
    return (stationKm > 0) && !isEnsemble;
  }

  // Total point count this station will export: ring0 (always 1) plus
  // ring1 (4, if wantsRing1) plus ring2 (8, if wantsRing2) - i.e. 1,
  // 5, or 13, per the comment above. Composed from the same two
  // decisions exportRunSamplesXML itself gates on, so it can't drift
  // out of sync with the real export path.
  int ringPointCount (float stationKm, boolean isEnsemble) {
    int count = 1; // ring0
    if (wantsRing1(stationKm)) count += 4;
    if (wantsRing2(stationKm, isEnsemble)) count += 8;
    return count;
  }

  void exportRunSamplesXML (
    float stationKm, float stationLat, float stationLon, String stationName, String outFile
  ) {
    boolean isEnsemble = (DATA_numMembers > 1);

    java.util.LinkedHashSet<String> legendLines = new java.util.LinkedHashSet<String>();
    java.util.LinkedHashSet<String> modelLines = new java.util.LinkedHashSet<String>();

    // A LinkedHashSet, not a StringBuilder: re-running the exact same
    // domain/day/forecast-hour window twice (e.g. retrying after a
    // crash, or testing) re-reads outFile below and would otherwise
    // re-append every sample line a second time verbatim, doubling the
    // file with no error. Two genuinely different windows (the CI
    // workflow's 6-12 then 15-21 passes) still merge fine, since their
    // lines differ (different forecast_hour/valid_time) and both are
    // kept.
    java.util.LinkedHashSet<String> body = new java.util.LinkedHashSet<String>();

    // The XML schema assumes a "param" id (discipline|category|number|
    // surfaceType) uniquely identifies one parameter within a file -
    // there's no level_value (or similar) field to disambiguate two
    // different levels that happen to share all four of those codes
    // (e.g. two different AGL heights of the same variable both using
    // surfaceType 103). That's never happened with the single
    // "surface" level this export currently ever requests, but if a
    // future levels+= expansion ever did collide like that, it would
    // silently merge two distinct levels under one id with no warning
    // anywhere. This catches that the moment it would occur, in the
    // logs, rather than in someone's downstream parsing of the file.
    java.util.HashMap<String, int[]> seenParamIds = new java.util.HashMap<String, int[]>();

    // If outFile already exists - e.g. an earlier invocation already
    // exported a different forecast-hour window (begin/end) for this
    // same domain/day/location - fold its legend and samples in
    // first, so a second invocation merges into the same file instead
    // of overwriting it. Reading it back through loadStrings (the
    // same API family saveStrings below writes with) keeps path
    // resolution symmetric with the write, rather than asking a
    // separate process to guess where this landed on disk. The root's
    // own name/latitude/longitude aren't read back here - every call
    // against the same outFile is for the same stationName/stationLat/
    // stationLon by construction (the caller builds outFile from
    // stationName), so they're written fresh from this call's own
    // parameters below regardless.
    String[] existingLines = loadStrings(outFile);
    if (existingLines != null) {
      for (String existingLine : existingLines) {
        String existingStripped = existingLine.trim();
        if (existingStripped.startsWith("<parameter")) {
          legendLines.add(existingLine);
        }
        else if (existingStripped.startsWith("<model")) {
          modelLines.add(existingLine);
        }
        else if (existingStripped.startsWith("<sample")) {
          body.add(existingLine);
        }
        // <?xml ...?>, the root open/close tags and <head>/</head>/
        // <body>/</body> are skipped here - they're rewritten fresh,
        // once, below.
      }
    }

    modelLines.add(buildModelLegendXML());

    Sample_StationLon = stationLon;
    Sample_StationLat = stationLat;

    float[] P = getIxIy(stationLon, stationLat);
    float fx = P[0];
    float fy = P[1];

    // Does the requested station land within GRID_SNAP_EPSILON_KM of
    // an actual grid vertex? If so, ring0 is that vertex's raw
    // value (no interpolation) and ring1 is its 4 cardinal
    // neighbors. Otherwise ring0 is the bilinear interpolation of
    // the 4 grid vertices surrounding the request, and ring1 is
    // those same 4 corner vertices as their own raw samples - so a
    // consumer can see exactly what ring0's interpolation was built
    // from either way.
    int nearestIx = PApplet.round(fx);
    int nearestIy = PApplet.round(fy);
    float[] nearestLonLat = getLonLat((float) nearestIx, (float) nearestIy);
    float snapDistKm = dist_lon_lat(stationLon, stationLat, nearestLonLat[0], nearestLonLat[1]);
    boolean stationSnapped = (snapDistKm < GRID_SNAP_EPSILON_KM);

    int cornerIx0 = PApplet.floor(fx);
    int cornerIy0 = PApplet.floor(fy);
    float fracX = fx - cornerIx0;
    float fracY = fy - cornerIy0;

    // ring1 + ring2 grid points only - ring0 isn't a single (ix,iy)
    // lookup in the unsnapped case, so it's built directly in the
    // sample loop below instead of going through this list.
    // Each entry is {ix, iy, ring}.
    java.util.ArrayList<int[]> points = new java.util.ArrayList<int[]>();

    // km == -1 is the "ring1, never ring2" sentinel (see
    // stationAndNearbyPoints+= parsing comment) - ring1 only needs the
    // grid's own adjacency, not the requested km itself, so it's
    // included on the same condition as the km > 0 case. ring2 below
    // stays gated on km > 0 specifically, so -1 never reaches it. See
    // wantsRing1/wantsRing2 just above exportRunSamplesXML.
    boolean wantsRing1 = wantsRing1(stationKm);
    boolean wantsRing2 = wantsRing2(stationKm, isEnsemble);

    if (wantsRing1) {
      if (stationSnapped) {
        points.add(new int[] { nearestIx,     nearestIy + 1, 1 });
        points.add(new int[] { nearestIx + 1, nearestIy,     1 });
        points.add(new int[] { nearestIx,     nearestIy - 1, 1 });
        points.add(new int[] { nearestIx - 1, nearestIy,     1 });
      }
      else {
        points.add(new int[] { cornerIx0,     cornerIy0,     1 });
        points.add(new int[] { cornerIx0 + 1, cornerIy0,     1 });
        points.add(new int[] { cornerIx0,     cornerIy0 + 1, 1 });
        points.add(new int[] { cornerIx0 + 1, cornerIy0 + 1, 1 });
      }
    }

    if (wantsRing2) {
      for (float bearing : CIRCLE_BEARINGS) {
        float[] dest = destinationPoint(stationLon, stationLat, bearing, stationKm);
        float[] Pd = getIxIy(dest[0], dest[1]);
        points.add(new int[] { PApplet.round(Pd[0]), PApplet.round(Pd[1]), 2 });
      }
    }

    for (int layerID = 0; layerID < DATA_numLayers; layerID++) {
      if (!DATA_recLayers[layerID]) continue; // layers+= only - layers:= are input-only (e.g. windU/windV feeding a derived layer) and never reach the XML

      for (int levelID = 0; levelID < DATA_numLevels; levelID++) {
        if (allParameterNamesAndUnits[layerID][levelID] == null) continue; // not loaded this run

        String paramId = parameterCompositeId(layerID, levelID);
        int[] owner = seenParamIds.get(paramId);
        if (owner == null) {
          seenParamIds.put(paramId, new int[] { layerID, levelID });
        }
        else if ((owner[0] != layerID) || (owner[1] != levelID)) {
          println("WARNING: XML export param id " + paramId + " is ambiguous - " +
            "layer/level (" + layerID + "," + levelID + ") and (" + owner[0] + "," +
            owner[1] + ") share the same id with no field to tell their samples " +
            "apart. Add a disambiguating attribute before mixing these levels " +
            "in one export.");
        }

        // Legend line is only added once at least one real sample is
        // found below, not unconditionally up front - added
        // 2026-12-06. allParameterNamesAndUnits[layerID][levelID] is
        // pre-filled with "" for every configured layer/level by
        // setup(), before any fetch ever runs, so it is NEVER null by
        // the time this function runs (the "== null" check just above
        // can't actually trigger) - it says nothing about whether this
        // layer ever produced real data this run. An optional layer
        // ("layers+=?name") that gave up on every forecast hour would
        // otherwise still get a <parameter> legend entry in <head>
        // (blank, or "N/A" from the skip-fill code in
        // DOWNLOAD_DATA_GRID) despite having zero <sample> lines in
        // <body> - this flag defers the legend until we actually know.
        boolean anySampleThisLayerLevel = false;

        for (int timeID = 0; timeID < DATA_numTimes; timeID++) {
          for (int memberID = 0; memberID < DATA_numMembers; memberID++) {
            String ring0Sample = stationSnapped ?
              buildSampleXML(timeID, layerID, levelID, memberID, nearestIx, nearestIy, 0, isEnsemble, true) :
              buildInterpolatedSampleXML(timeID, layerID, levelID, memberID,
                cornerIx0, cornerIy0, fracX, fracY, stationLon, stationLat, isEnsemble);
            if (ring0Sample != null) {
              body.add(ring0Sample);
              anySampleThisLayerLevel = true;
            }

            for (int[] pt : points) {
              String sample = buildSampleXML(timeID, layerID, levelID, memberID, pt[0], pt[1], pt[2], isEnsemble, false);
              if (sample != null) {
                body.add(sample);
                anySampleThisLayerLevel = true;
              }
            }
          }
        }

        if (anySampleThisLayerLevel) {
          legendLines.add(buildParameterLegendXML(layerID, levelID));
        }
      }
    }

    StringBuilder xml = new StringBuilder();
    xml.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
    xml.append("<grib2_solarchvision");
    xml.append(" name=\"").append(xmlEscape(stationName)).append("\"");
    xml.append(" latitude=\"").append(String.format("%.4f", stationLat)).append("\"");
    xml.append(" longitude=\"").append(String.format("%.4f", stationLon)).append("\">\n");
    xml.append("  <head>\n");
    for (String legend : legendLines) {
      xml.append(legend).append("\n");
    }
    // Self-describes dist_angle/dist_ring's own convention, same way
    // <parameter>'s own name/unit self-describes each parameter -
    // written fresh every call rather than folded into the
    // legendLines/modelLines read-back-and-merge above: these are
    // constants, not per-run data, so there's nothing to deduplicate
    // across a re-run of this same outFile.
    xml.append("    <field name=\"dist_angle\" unit=\"degrees\" description=\"N=0 E=90 S=180 W=270, bearing from the requested point to this sample.\"/>\n");
    xml.append("    <field name=\"dist_ring\" description=\"0=nearest/interpolated point, 1=grid-adjacent, 2=circle around center at requested radius.\"/>\n");
    for (String model : modelLines) {
      xml.append(model).append("\n");
    }
    xml.append("  </head>\n");
    xml.append("  <body>\n");
    for (String sample : body) {
      xml.append(sample).append("\n");
    }
    xml.append("  </body>\n");
    xml.append("</grib2_solarchvision>\n");

    saveStrings(outFile, new String[] { xml.toString() });

    println("XML export written to: " + outFile);
  }
}
