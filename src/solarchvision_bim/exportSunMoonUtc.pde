// EXPORT.SUNMOON.UTC - exports a time series of computed Sun/Moon
// apparent positions to an XML "ephemeris" file (root name chosen to
// cover any celestial body, not just Sun/Moon, without needing a rename
// later - each new body would just be one more "<xxx_estimate>" sibling
// inside <sample>, same shape sun_estimate/moon_estimate already use).
//
// DELIBERATELY UTC-NATIVE, UNLIKE EVERY OTHER DATE/TIME SITE IN THIS
// APP: SHADE_HOUR_ANGLE (shadeViewport3D.pde) - the HourAngleOrigin
// every *other* SunPosition()/MoonPosition() call site in this app
// ultimately feeds - is the station's own LOCAL civil clock hour, not
// UTC (confirmed empirically against Heavens-Above: the Moon-position
// calibration fix only matched real-world Alt/Az using local, not UTC,
// hour). That's the right convention for this app's own simulated "what
// does the sky look like right now, here" use, but it ties the result
// to this app's own simulated civil-timezone state, and makes "which
// calendar day" ambiguous for an explicit lat/lon far from the station
// (the International Date Line problem). This command sidesteps both:
// HourAngleOrigin here is always `UTC_hour + longitude/15` - exact local
// mean solar time computed directly from the exact longitude involved
// (station's own or an explicit override alike), with no civil/
// political timezone anywhere in the computation. startDate/endDate are
// UTC calendar dates for the same reason - there is exactly one
// unambiguous "which day" everywhere on Earth at a given UTC instant,
// which is the whole point.
//
// EpochDay (Moon's own input, MoonPosition() in functions.pde) IS kept
// continuously fractional here (epochDay + minuteOfDay/1440.0, inside
// the per-sample loop below) - unlike every existing call site
// (SHADE_EPOCH_DAY, a long, floored to a whole UTC day, with all
// intraday motion left to HourAngleOrigin alone). That floored approach
// is a fine approximation for the live 3D viewport's own ~once-a-frame
// refresh cadence, but for this export, verification against real-world
// lunar-phase timestamps found it alone accounted for about 5.5 degrees
// of a ~9 degree real-world phase/illumination gap - nearly half a day
// of unaccounted phase motion from discarding a sample's own time-of-day
// before computing phaseAngle/declinationDateAngle. MoonPosition()'s
// EpochDay parameter is already a float, so feeding it a continuous
// value needed no change to that function at all - only to how this
// file's own samples call it. Deliberately NOT changed at either of the
// other, live-viewport call sites (shadeViewport3D.pde/moon3D.pde) -
// this fix is scoped to this export alone.
//
// declination/hour_angle/phase_angle/illuminated_fraction are not
// returned by SunPosition()/MoonPosition() (both return only the final
// unit-vector, {0,x,y,z} - see their own header comments), so the small
// formulas that derive them are duplicated here rather than changing
// either function's signature/return shape, which ~20 other call sites
// across sun3D.pde/moon3D.pde/shadeViewport3D.pde already depend on
// unchanged. Each duplicated line is the exact formula from the function
// it mirrors - functions.pde's own SunPosition()/MoonPosition() - so the
// two can never drift apart silently; a future change to either belongs
// in both places.

// Same stepMinutes validation as exportEphemerisUtc.pde's own
// ephemerisUtcStepMinutesIsValid() - see its comment for why.
boolean sunMoonUtcStepMinutesIsValid (int stepMinutes) {
  if (stepMinutes <= 0 || stepMinutes > 1440) return false;
  if (stepMinutes <= 60) return (60 % stepMinutes) == 0;
  return (stepMinutes % 60) == 0;
}

// Same "yyyy-MM-dd" UTC date parse as exportEphemerisUtc.pde's own
// ephemerisUtcParseDate() - see its comment for why it's kept separate
// from scheduleParseCalendarExceptionDateArg.
int[] sunMoonUtcParseDate (String raw) {
  if (raw == null || raw.trim().length() < 10) return null;
  try {
    int year = Integer.parseInt(raw.substring(0, 4));
    int month = Integer.parseInt(raw.substring(5, 7));
    int day = Integer.parseInt(raw.substring(8, 10));
    return new int[]{year, month, day};
  }
  catch (Exception e) {
    return null;
  }
}

// Same filename-scoping reasoning as exportEphemerisUtc.pde's own
// ephemerisUtcFilename() - see its comment for why ProjectName is left
// out and lat/lon only appears when isOverride is true.
String sunMoonUtcFilename (String startDate, String endDate, boolean isOverride, double latitude, double longitude) {
  String dateTag = startDate.equals(endDate) ? startDate : (startDate + "_" + endDate);
  String suffix = "";
  if (isOverride) {
    String latTag = nf(abs((float) latitude), 0, 4) + (latitude < 0 ? "S" : "N");
    String lonTag = nf(abs((float) longitude), 0, 4) + (longitude < 0 ? "W" : "E");
    suffix = "_" + latTag + "_" + lonTag;
  }
  return Folder_Export3D + "/sunmoon_" + dateTag + suffix + ".xml";
}

// The real exporter - every argument already validated by its two
// callers below (the bare menu default, and __EXPORT_SUNMOON_UTC__'s
// own parsed/checked arguments). Written as child ELEMENTS
// (p6xmlAddChildText/p6xmlAddChildFloat, exportP6xml.pde), not this
// app's own internal attribute convention (XML_setFloat/XML_setLatLon,
// xmlHelpers.pde) - same reasoning exportP6xml.pde's own header comment
// already gives for P6XML's shape: a file meant to be read (here, by
// whatever consumes NAEFS-style ephemeris XML) needs real elements, not
// this app's own compact attribute-on-one-element save format.
void exportSunMoonUtcCore (int startYear, int startMonth, int startDay, int endYear, int endMonth, int endDay, int stepMinutes, double latitude, double longitude, boolean isOverride, String startDateStr, String endDateStr) {
  isFileOperationInProgress = true;

  long startEpochDay = TIME.daysFromRealCivilEpoch(startYear, startMonth, startDay);
  long endEpochDay = TIME.daysFromRealCivilEpoch(endYear, endMonth, endDay);

  XML root = parseXML("<?xml version='1.0' encoding='UTF-8'?>" + char(13) + "<empty>" + char(13) + "</empty>");
  root.setName("ephemeris");

  p6xmlAddChildText(root, "latitude", String.format(java.util.Locale.US, "%.7f", latitude));
  p6xmlAddChildText(root, "longitude", String.format(java.util.Locale.US, "%.7f", longitude));

  float latF = (float) latitude;
  float lonF = (float) longitude;
  int samplesWritten = 0;

  for (long epochDay = startEpochDay; epochDay <= endEpochDay; epochDay++) {

    TIME.RealDate ymd = TIME.realDateFromEpochDay(epochDay);
    float dateAngle = TIME.dateAngleFromRealDate(ymd.year, ymd.month, ymd.day);

    for (int minuteOfDay = 0; minuteOfDay < 1440; minuteOfDay += stepMinutes) {
      int hh = minuteOfDay / 60;
      int mm = minuteOfDay % 60;
      float utcHourFrac = hh + mm / 60.0;
      float hourAngleOrigin = utcHourFrac + lonF / 15.0;

      // Continuous fractional EpochDay for this exact sample instant -
      // same reasoning as exportEphemerisUtc.pde's own equivalent line,
      // see its comment for why.
      float fractionalEpochDay = epochDay + minuteOfDay / 1440.0;

      // Moon's own phase/declination cycles, now keyed off this exact
      // sample instant rather than once per day.
      float moonPhaseAngle = (((360.0 * (fractionalEpochDay - REFERENCE_NEW_MOON_EPOCH_DAY) / SYNODIC_MONTH_DAYS) % 360.0) + 360.0) % 360.0;
      float moonDeclinationDateAngle = (360.0 * fractionalEpochDay / 27.3) % 360.0;
      // Sign-flipped from the formula it mirrors (functions.pde's own
      // MoonPosition()/SunPosition(), same structure for both bodies) -
      // verified numerically (DateAngle=90, this app's own Jun-solstice
      // alignment) that "23.45 * sin_ang(X - 180)" alone gives -23.45 in
      // June and +23.45 in December, backwards from real-world signed
      // declination (+N of the celestial equator in June, -S in
      // December). Harmless there: Declination is a private intermediate
      // feeding straight into that function's own x/y/z unit-vector
      // formula, which stays self-consistent regardless of which sign
      // convention its own internal variable happens to use. It matters
      // here, the first place either body's own "declination" is ever
      // written out under that exact name for an external reader to take
      // at face value.
      float moonDeclination = -23.45 * funcs.sin_ang(moonDeclinationDateAngle - 180.0);
      float illuminatedFraction = (1.0 - funcs.cos_ang(moonPhaseAngle)) / 2.0;

      // Sun - same mirroring as exportEphemerisUtc.pde's own equivalent
      // block, see its comment for why.
      float sunHourAngle = funcs.correctHourAngle(dateAngle, hourAngleOrigin);
      // Sign-flipped from SunPosition()'s own internal formula - see
      // moonDeclination above for the full reasoning; identical fix,
      // same underlying "23.45 * sin_ang(X - 180)" shape.
      float sunDeclination = -23.45 * funcs.sin_ang(dateAngle - 180.0);
      float[] sunR = funcs.SunPosition(latF, dateAngle, hourAngleOrigin);
      float sunAltitude = 90 - funcs.acos_ang(sunR[3]);
      float sunAzimuth = 180 - funcs.atan2_ang(sunR[1], sunR[2]);

      // Moon - same mirroring as exportEphemerisUtc.pde's own equivalent
      // block, see its comment for why.
      float moonHourAngle = hourAngleOrigin - (moonPhaseAngle / 360.0) * 24.0;
      float[] moonR = funcs.MoonPosition(latF, fractionalEpochDay, hourAngleOrigin);
      float moonAltitude = 90 - funcs.acos_ang(moonR[3]);
      float moonAzimuth = 180 - funcs.atan2_ang(moonR[1], moonR[2]);

      XML sample = root.addChild("sample");
      p6xmlAddChildText(sample, "utc_hour", nf(ymd.year, 4) + nf(ymd.month, 2) + nf(ymd.day, 2) + nf(hh, 2));
      p6xmlAddChildText(sample, "utc_minute", nf(mm, 2));

      XML sunEl = sample.addChild("sun_estimate");
      p6xmlAddChildFloat(sunEl, "declination", sunDeclination);
      p6xmlAddChildFloat(sunEl, "hour_angle", sunHourAngle);
      p6xmlAddChildFloat(sunEl, "altitude", sunAltitude);
      p6xmlAddChildFloat(sunEl, "azimuth", sunAzimuth);

      XML moonEl = sample.addChild("moon_estimate");
      p6xmlAddChildFloat(moonEl, "declination", moonDeclination);
      p6xmlAddChildFloat(moonEl, "hour_angle", moonHourAngle);
      p6xmlAddChildFloat(moonEl, "altitude", moonAltitude);
      p6xmlAddChildFloat(moonEl, "azimuth", moonAzimuth);
      p6xmlAddChildFloat(moonEl, "phase_angle", moonPhaseAngle);
      p6xmlAddChildFloat(moonEl, "illuminated_fraction", illuminatedFraction);

      samplesWritten++;
    }
  }

  String filename = sunMoonUtcFilename(startDateStr, endDateStr, isOverride, latitude, longitude);
  saveXML(root, filename);

  println(
    "\nFile created:" + filename
    + "\nSamples exported: " + samplesWritten
  );

  isFileOperationInProgress = false;
}

// Bare menu default ("Export 3D > SUNMOON" in actions.pde, and
// EXPORT.SUNMOON.UTC typed with no arguments at all): today's UTC
// calendar date only, hourly, at the station's own position - the same
// "daily, hourly, station" default regardless of whether a climate file
// is currently loaded, since Climate (STATION's own
// climateTypicalYearDownload, station.pde/downloadClimateArchive.pde) is
// an entirely separate subsystem with no date range of its own and no
// coupling anywhere else in this app to any other command's defaults -
// Sun/Moon geometry depends only on the calendar date and the station's
// lat/lon, never on whether a climate file happens to be loaded.
void exportSunMoonUtc () {
  java.time.LocalDate todayUTC = java.time.LocalDate.now(java.time.ZoneOffset.UTC);
  int y = todayUTC.getYear();
  int m = todayUTC.getMonthValue();
  int d = todayUTC.getDayOfMonth();
  String todayStr = nf(y, 4) + "-" + nf(m, 2) + "-" + nf(d, 2);
  exportSunMoonUtcCore(y, m, d, y, m, d, 60, STATION.getLatitude(), STATION.getLongitude(), false, todayStr, todayStr);
}
