// EXPORT.EPHEMERIS.UTC - exports a time series of computed Sun/Moon
// apparent positions to an XML "ephemeris" (see this feature's own
// design-discussion session for why that root name, not "sunmoon" or
// "solar system": a table of a celestial object's computed position
// over time is exactly what the term already means, for any body -
// Sun, Moon, a future planet or star alike - so it never needs
// renaming as more bodies are added; each new body is just one more
// "<xxx_estimate>" sibling inside <sample>, same shape sun_estimate/
// moon_estimate already use). The command/filename/function names
// were originally SUNMOON/sunmoon, renamed to EPHEMERIS/ephemeris once
// planets were accepted onto this feature's own roadmap - matching the
// root tag's own future-proofing logic, rather than letting the
// command name describe only today's Sun+Moon scope while planets
// were already being actively planned.
//
// STEP 2 OF THAT SAME ROADMAP (added after the rename): one <day>
// block per calendar day, alongside the existing per-sample <sample>
// blocks, carrying civil/nautical/astronomical dawn and dusk plus
// sunrise/sunset - all UTC date+time strings, independent of
// stepMinutes, since these are once-a-day events rather than samples.
// See ephemerisUtcAltitudeHourAngleRaw/ephemerisUtcFormatEventFromOrigin
// below for the formula (a direct generalization of functions.pde's
// own Sunrise()/Sunset(), to an arbitrary target altitude) and its
// known limitations.
//
// STEP 3: each <day> block also carries darkness_hours/moonlit_hours/
// moonless_hours - the astronomical-night length (dusk_astronomical to
// the FOLLOWING day's dawn_astronomical) split into the hours the Moon
// is above the horizon during that night versus genuinely moonless.
// This is the concrete "how much of tonight will actually be dark"
// answer the twilight fields alone don't give - the whole point of
// this roadmap being to surface environmental factors (here, ambient
// night light from the Moon) that design/planning tends to leave out.
// See ephemerisUtcMoonlitHours below for the numeric (not closed-form)
// integration this needed and why.
//
// STEP 4: solar glare-period flagging. Each <sample>'s sun_estimate
// now also carries a "low_angle_glare" boolean (true when the Sun is
// above the horizon but below GLARE_ALTITUDE_THRESHOLD_DEG - up, but
// low enough to be a plausible glare source through any west- or
// east-facing surface, regardless of which way a given building
// actually faces, since this export has no building-orientation input
// to narrow it further; azimuth is already in the same sample for a
// consumer who wants to cross-check against a specific window). Each
// <day> block also gets the morning/evening low-sun windows this flag
// traces out (glare_morning_start/end, glare_evening_start/end) and
// their combined glare_hours, using the SAME closed-form altitude
// formula civil/nautical/astronomical twilight already use (just with
// a positive target altitude instead of a negative one) - see the
// STEP-4-FIX note on ephemerisUtcAltitudeHourAngleRaw below for a real
// bug this generalization step turned up in that formula, found and
// fixed before this feature was built on top of it.
//
// STEP 5: all eight planets (Mercury through Neptune - Uranus/Neptune
// added right after this step first shipped with just the five
// naked-eye ones, on explicit request), one <xxx_estimate> sibling per
// body per <sample>, via a genuinely different (not reused/
// duplicated) calculation - see exportEphemerisPlanets.pde's own
// header comment for why a planet needs real orbital mechanics
// (Keplerian elements + Kepler's equation + heliocentric-to-geocentric
// correction + sidereal time) rather than the Sun/Moon's simpler
// declination+hour-angle model, and for how that file's own final
// altitude/azimuth step was checked against this export's own already-
// verified Sun azimuth before being trusted.
//
// STEP 6: Polaris (one star, the pole star, per this roadmap step's
// own explicit scope choice - offered as one of three options, with
// "Polaris alone" the one picked). One more <xxx_estimate> sibling
// ("<polaris_estimate>") per <sample>, with right_ascension/
// declination/altitude/azimuth (no distance_au - not applicable to a
// star at this export's precision). See exportEphemerisStars.pde's
// own header comment for why a star needs genuinely different
// handling from a planet (no orbital elements or Kepler's equation at
// all - just a catalog position) yet is not simply "free": Polaris
// sits unusually close to the celestial pole, which makes the
// standard linearized precession-rate shortcut numerically unsound
// there, so that file applies the full rotation-based precession
// instead, verified numerically against Polaris's own independently-
// documented declination at two different real epochs before being
// trusted here.
//
// Extended right after this step first shipped, on explicit request,
// with five more bright naked-eye stars - Sirius, Vega, Arcturus,
// Betelgeuse, Rigel - one more <xxx_estimate> sibling each, same shape,
// via the same exportEphemerisStars.pde pipeline (now generalized to
// take any star's own catalog position, with Polaris's own call site
// kept as a thin wrapper around it) - see that file's own header
// comment for why these five specifically.
//
// DELIBERATELY UTC-NATIVE, UNLIKE EVERY OTHER DATE/TIME SITE IN THIS
// APP: SHADE_HOUR_ANGLE (shadeViewport3D.pde) - the HourAngleOrigin
// every *other* SunPosition()/MoonPosition() call site in this app
// ultimately feeds - is the station's own LOCAL civil clock hour, not
// UTC (confirmed empirically this session against Heavens-Above: the
// Moon-position calibration fix only matched real-world Alt/Az using
// local, not UTC, hour). That's the right convention for this app's
// own simulated "what does the sky look like right now, here" use, but
// it ties the result to this app's own simulated civil-timezone
// state, and makes "which calendar day" ambiguous for an explicit
// lat/lon far from the station (the International Date Line problem).
// This command sidesteps both: HourAngleOrigin here is always
// `UTC_hour + longitude/15` - exact local mean solar time computed
// directly from the exact longitude involved (station's own or an
// explicit override alike), with no civil/political timezone anywhere
// in the computation. startDate/endDate are UTC calendar dates for the
// same reason - there is exactly one unambiguous "which day" everywhere
// on Earth at a given UTC instant, which is the whole point.
//
// EpochDay (Moon's own input, MoonPosition() in functions.pde) IS kept
// continuously fractional here (epochDay + minuteOfDay/1440.0, inside
// the per-sample loop below) - unlike every existing call site
// (SHADE_EPOCH_DAY, a long, floored to a whole UTC day, with all
// intraday motion left to HourAngleOrigin alone). That floored
// approach was tried first and is a fine approximation for the live
// 3D viewport's own ~once-a-frame refresh cadence, but this session's
// own EXPORT.EPHEMERIS.UTC verification against real-world lunar-phase
// timestamps found it alone accounted for about 5.5 degrees of a ~9
// degree real-world phase/illumination gap - nearly half a day of
// unaccounted phase motion from discarding a sample's own time-of-day
// before computing phaseAngle/declinationDateAngle. MoonPosition()'s
// EpochDay parameter is already a float, so feeding it a continuous
// value needed no change to that function at all - only to how this
// file's own samples call it. Deliberately NOT changed at either of
// the other, live-viewport call sites (shadeViewport3D.pde/
// moon3D.pde) - this fix is scoped to this export alone.
//
// declination/hour_angle/phase_angle/illuminated_fraction are not
// returned by SunPosition()/MoonPosition() (both return only the final
// unit-vector, {0,x,y,z} - see their own header comments), so the small
// formulas that derive them are duplicated here rather than changing
// either function's signature/return shape, which ~20 other call sites
// across sun3D.pde/moon3D.pde/shadeViewport3D.pde already depend on
// unchanged. Each duplicated line is the exact formula from the
// function it mirrors - functions.pde's own SunPosition()/MoonPosition()
// - so the two can never drift apart silently; a future change to
// either belongs in both places.

// Below what altitude a risen Sun counts as "low-angle glare" for
// this export's own flagging (STEP 4). 20 degrees is a commonly cited
// rule-of-thumb threshold for problematic low-sun glare in building/
// driving contexts - picked as a reasonable, documented default, not
// derived from any one standard; change this single constant to
// retune it; nothing else in this file depends on its exact value.
final float GLARE_ALTITUDE_THRESHOLD_DEG = 20.0;

// Validates a candidate stepMinutes: must divide 60 evenly (a whole
// number of samples per hour - 1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30,
// 60) or be a whole multiple of 60 (one sample every N hours, up to
// once a day at 1440) - no fractional-minute steps, since a sample's
// own utc_minute field is an integer.
boolean ephemerisUtcStepMinutesIsValid (int stepMinutes) {
  if (stepMinutes <= 0 || stepMinutes > 1440) return false;
  if (stepMinutes <= 60) return (60 % stepMinutes) == 0;
  return (stepMinutes % 60) == 0;
}

// Parses a "yyyy-MM-dd" UTC calendar date into {year, month, day}, or
// null if malformed - the same thin substring-based parse as
// scheduleParseCalendarExceptionDateArg (scheduleMenuActions.pde),
// kept separate since that one returns a single epoch-day int and this
// needs the (year, month, day) triple itself, for TIME.dateAngleFromRealDate.
int[] ephemerisUtcParseDate (String raw) {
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

// Folder_Export3D is already project-and-run-scoped by its own path
// (Folder_Project + "/export/3D/" + RunStamp, updateFolders.pde), so -
// unlike EXPORT.P6XML's own <ProjectName>_schedule.xml, whose filename
// has nothing else varying - ProjectName would be pure redundant
// repetition here and is deliberately left out. lat/lon only appears
// in the filename when isOverride is true (an explicit lat/lon was
// given), so looping this command once per site in a .svs script still
// produces one distinctly-named file per site; the station-default
// case needs no such suffix since there is only ever one station.
String ephemerisUtcFilename (String startDate, String endDate, boolean isOverride, double latitude, double longitude) {
  String dateTag = startDate.equals(endDate) ? startDate : (startDate + "_" + endDate);
  String suffix = "";
  if (isOverride) {
    String latTag = nf(abs((float) latitude), 0, 4) + (latitude < 0 ? "S" : "N");
    String lonTag = nf(abs((float) longitude), 0, 4) + (longitude < 0 ? "W" : "E");
    suffix = "_" + latTag + "_" + lonTag;
  }
  return Folder_Export3D + "/ephemeris_" + dateTag + suffix + ".xml";
}

// Generalizes functions.pde's own sunriseHourAngle_Raw(Latitude,
// DateAngle) - which is hardcoded to altitude 0 (true horizon) - to an
// arbitrary target altitude, for the civil/nautical/astronomical
// twilight boundaries sunriseHourAngle_Raw itself has no way to
// express, and (added for glare flagging below) arbitrary positive
// altitudes too.
//
// BUG FOUND AND FIXED while deriving this same formula a second time
// for glare flagging: the version first shipped with the twilight
// feature computed "raw" as plain acos_ang(q)/15, with
// q = sin(altitudeDeg) - sin(Latitude)*sin(Declination) over
// cos(Latitude)*cos(Declination) - which only happens to be correct
// at altitudeDeg=0 (where it reduces, sign and all, to
// sunriseHourAngle_Raw's own formula - the "confirmed algebraically"
// check this comment used to cite). For any OTHER altitude it has both
// a sign error on the sin(Latitude)*sin(Declination) cross term AND is
// missing a "12 minus" wrapper that sunriseHourAngle_Raw's own 0-degree
// case gets for free from a coincidental acos(-x) = 180-acos(x)
// identity, two separate mistakes that cancel out only when
// altitudeDeg=0. The practical symptom: dawn_civil/dawn_nautical/
// dawn_astronomical came out LATER than sunrise instead of earlier
// (verified numerically for Toronto, 2026-12-21: the old formula put
// dawn_astronomical at 15:22 UTC, nearly 2.5 hours AFTER sunrise at
// 12:53 UTC, which is physically impossible - astronomical dawn must
// precede sunrise). The corrected formula below puts it at 11:04 UTC
// (6:04am local), matching real-world published values for that
// date/latitude; sunrise/sunset themselves were never affected, since
// they go through Sunrise()/Sunset() directly, not this function -
// only the three twilight thresholds (and now the glare threshold)
// were wrong. Because darkness_hours/moonlit_hours/moonless_hours
// (below) are built from this same function's dusk_astronomical/
// dawn_astronomical outputs, this single fix also corrects those -
// no other code changes needed there, since the "evening crossing is
// the mirror of the morning crossing around solar noon" relationship
// those use ("24.0 - raw - eot") is a real symmetry of the underlying
// physics (constant declination across one day, same approximation
// Sunrise()/Sunset() already make) and holds at any altitude, not just
// zero - it was only the morning raw value itself that was wrong.
//
// Corrected derivation: this app's own SunPosition()/MoonPosition()
// internally use a Declination variable with the opposite sign from
// real-world convention (the same sign flip this session's own
// per-sample sun_estimate/moon_estimate declination fields already
// correct for with a separate negation - see this file's header
// comment). Working through SunPosition()'s own x/y/z formula
// algebraically (not just pattern-matching sunriseHourAngle_Raw) shows
// its "HourAngle" parameter is literally the local mean solar CLOCK
// HOUR (noon = 12, midnight = 0/24) once EquationOfTime is folded in -
// exactly the same quantity Sunrise()/Sunset() already return as "raw"
// - and that the correct general altitude-crossing formula, in terms
// of this file's own internal (sign-flipped) Declination, is
// raw = 12 - acos(q)/15 with
// q = [sin(altitudeDeg) + sin(Latitude)*sin(Declination)] /
//     [cos(Latitude)*cos(Declination)]
// (note the PLUS on the cross term, and the "12 minus" wrapper - both
// missing from the original). At altitudeDeg=0 this reduces exactly to
// sunriseHourAngle_Raw's own raw (verified both algebraically and
// numerically), so Sunrise()/Sunset() still don't need to call this at
// all; they're kept as direct calls to the unchanged original
// function.
//
// Edge cases, re-derived for the corrected formula (not copied from
// the old one, whose q had the opposite sign): q > 1 means this
// altitude is unreachable from below anywhere in the day (the day's
// own maximum, at solar noon, never reaches it) - returning 12.0
// collapses both the "dawn" and (via the 24-raw mirror) "dusk" derived
// from it onto solar noon, i.e. a zero-width "above this altitude"
// window, correctly representing "never reaches it, even briefly, at
// noon" for a target altitude that's out of reach. q < -1 means the
// sun never drops below this altitude at all (even at its lowest,
// local midnight) - returning 0.0 spans the derived dawn/dusk across
// the full 0..24 range, correctly representing "above this altitude
// all day and all night." Same known simplification as
// sunriseHourAngle_Raw/Sunrise()/Sunset() at extreme latitudes (a
// polar-day-like and a polar-night-like case for THIS altitude
// threshold aren't told apart any further downstream) - not fixed
// here, for the same reason as before: fixing it would mean touching
// those existing, unrelated functions.
float ephemerisUtcAltitudeHourAngleRaw (float Latitude, float DateAngle, float altitudeDeg) {
  float declination = 23.5 * funcs.sin_ang(DateAngle - 180.0);
  float numerator = funcs.sin_ang(altitudeDeg) + funcs.sin_ang(Latitude) * funcs.sin_ang(declination);
  float denominator = funcs.cos_ang(Latitude) * funcs.cos_ang(declination);
  float q = numerator / denominator;
  if (q > 1.0) return 12.0;
  if (q < -1.0) return 0.0;
  return 12.0 - funcs.acos_ang(q) / 15.0;
}

// Converts a "HourAngleOrigin"-space value (the same space
// Sunrise()/Sunset()/ephemerisUtcAltitudeHourAngleRaw's derived rise/
// set origins live in - local mean solar time, pre longitude-shift)
// into this command's own UTC calendar date+time, by inverting this
// file's own "hourAngleOrigin = UTC_hour + longitude/15" convention:
// UTC_hour = originValue - longitude/15. A dawn/dusk near UTC midnight
// at an extreme longitude can land on the previous or next UTC
// calendar day (the same International-Date-Line-adjacent case this
// command's own header comment already calls out for samples), so this
// re-derives the event's own calendar date from dayOffset rather than
// assuming it always falls on the same UTC day as the <day> block's
// own "date" field.
// Split out of what was originally the whole of
// ephemerisUtcFormatEventFromOrigin, so the plain fractional-epoch-day
// NUMBER (needed by the moonlit/darkness-hours integration below,
// which has to do arithmetic on event instants, not just print them)
// and its formatting into a UTC calendar string are two separate
// steps rather than one function that only ever produced text.
double ephemerisUtcEventFractionalEpochDay (float originValue, long baseEpochDay, float lonF) {
  float utcDecimalHour = originValue - lonF / 15.0;
  return baseEpochDay + utcDecimalHour / 24.0;
}

String ephemerisUtcFormatFractionalEpochDay (double fractionalEpochDay) {
  long eventEpochDay = (long) Math.floor(fractionalEpochDay);
  double hourDecimal = (fractionalEpochDay - eventEpochDay) * 24.0;
  int hh = (int) hourDecimal;
  int mm = (int) Math.round((hourDecimal - hh) * 60.0);
  if (mm == 60) {
    mm = 0;
    hh++;
  }
  if (hh == 24) {
    hh = 0;
    eventEpochDay++;
  }
  TIME.RealDate eventYmd = TIME.realDateFromEpochDay(eventEpochDay);
  return nf(eventYmd.year, 4) + "-" + nf(eventYmd.month, 2) + "-" + nf(eventYmd.day, 2)
    + "T" + nf(hh, 2) + ":" + nf(mm, 2);
}

// Converts a "HourAngleOrigin"-space value (the same space
// Sunrise()/Sunset()/ephemerisUtcAltitudeHourAngleRaw's derived rise/
// set origins live in - local mean solar time, pre longitude-shift)
// into this command's own UTC calendar date+time, by inverting this
// file's own "hourAngleOrigin = UTC_hour + longitude/15" convention:
// UTC_hour = originValue - longitude/15. A dawn/dusk near UTC midnight
// at an extreme longitude can land on the previous or next UTC
// calendar day (the same International-Date-Line-adjacent case this
// command's own header comment already calls out for samples), so this
// re-derives the event's own calendar date from dayOffset rather than
// assuming it always falls on the same UTC day as the <day> block's
// own "date" field.
String ephemerisUtcFormatEventFromOrigin (float originValue, long baseEpochDay, float lonF) {
  return ephemerisUtcFormatFractionalEpochDay(ephemerisUtcEventFractionalEpochDay(originValue, baseEpochDay, lonF));
}

// Moon altitude (degrees) at an arbitrary UTC instant, expressed as a
// continuous fractional EpochDay exactly like this file's own per-
// sample loop below - the fractional part of fractionalEpochDay is
// the UTC hour-of-day that hourAngleOrigin needs; MoonPosition() takes
// fractionalEpochDay itself directly, same as every sample already
// does. Factored out so the moonlit-hours integration below (which
// needs many altitude evaluations across a night, at a finer step than
// any stepMinutes a caller might have asked for) and the per-sample
// loop share one formula that can never drift apart.
float ephemerisUtcMoonAltitudeAt (float latF, float lonF, double fractionalEpochDay) {
  double hourOfDay = (fractionalEpochDay - Math.floor(fractionalEpochDay)) * 24.0;
  float hourAngleOrigin = (float) hourOfDay + lonF / 15.0;
  float[] moonR = funcs.MoonPosition(latF, (float) fractionalEpochDay, hourAngleOrigin);
  return 90 - funcs.acos_ang(moonR[3]);
}

// Hours the Moon spends above the horizon within [startFractionalEpochDay,
// endFractionalEpochDay) - meant to be called with astronomical dusk and
// the following astronomical dawn, to get "moonlit hours of this
// night" for the darkness/moonlight summary below. Numeric, not
// closed-form, unlike the dawn/dusk formulas above: the Moon's hour
// angle depends on its own phase (which itself drifts continuously),
// so unlike the Sun's "treat declination as constant for the whole
// day, solve one cosine" approach, there is no comparably simple
// closed form here. A fixed 5-minute internal sampling step (finer
// than any stepMinutes a caller might request, since accuracy of this
// summary shouldn't depend on the sample grid the caller happens to
// want) with linear interpolation at altitude=0 crossings keeps this
// simple and directly checkable against the per-sample moon_estimate
// altitudes already in the file, at the cost of being an approximation
// rather than an exact moonrise/moonset solve.
double ephemerisUtcMoonlitHours (float latF, float lonF, double startFractionalEpochDay, double endFractionalEpochDay) {
  double stepFrac = (1.0 / 12.0) / 24.0; // 5 minutes, in fractional days
  double t = startFractionalEpochDay;
  float prevAlt = ephemerisUtcMoonAltitudeAt(latF, lonF, t);
  double moonlitFractionalDays = 0.0;

  while (t < endFractionalEpochDay) {
    double tNext = Math.min(t + stepFrac, endFractionalEpochDay);
    float nextAlt = ephemerisUtcMoonAltitudeAt(latF, lonF, tNext);
    double dt = tNext - t;

    if (prevAlt >= 0 && nextAlt >= 0) {
      moonlitFractionalDays += dt;
    } else if (prevAlt < 0 && nextAlt < 0) {
      // fully below the horizon for this sub-interval - nothing to add
    } else {
      // Sign change within this sub-interval - linearly interpolate
      // the altitude=0 crossing point and count only the above-horizon
      // portion of dt.
      double crossFrac = (0.0 - prevAlt) / (nextAlt - prevAlt);
      moonlitFractionalDays += (prevAlt >= 0) ? (crossFrac * dt) : ((1.0 - crossFrac) * dt);
    }

    t = tNext;
    prevAlt = nextAlt;
  }

  return moonlitFractionalDays * 24.0;
}

// The real exporter - every argument already validated by its two
// callers below (the bare menu default, and __EXPORT_EPHEMERIS_UTC__'s
// own parsed/checked arguments). Written as child ELEMENTS
// (p6xmlAddChildText/p6xmlAddChildFloat, exportP6xml.pde), not this
// app's own internal attribute convention (XML_setFloat/XML_setLatLon,
// xmlHelpers.pde) - same reasoning exportP6xml.pde's own header
// comment already gives for P6XML's shape: a file meant to be read
// (here, by whatever consumes NAEFS-style ephemeris XML) needs real
// elements, not this app's own compact attribute-on-one-element save
// format.
void exportEphemerisUtcCore (int startYear, int startMonth, int startDay, int endYear, int endMonth, int endDay, int stepMinutes, double latitude, double longitude, boolean isOverride, String startDateStr, String endDateStr) {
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

    // One <day> block per calendar day in the range - independent of
    // stepMinutes, since dawn/dusk/sunrise/sunset are once-a-day
    // events, not samples. Civil/nautical/astronomical dawn and dusk
    // (sun altitude -6/-12/-18 degrees) use
    // ephemerisUtcAltitudeHourAngleRaw above; sunrise/sunset (altitude
    // 0) reuse functions.pde's own Sunrise()/Sunset() directly rather
    // than duplicating them, since those two are already exactly this
    // formula's altitude=0 case.
    XML dayEl = root.addChild("day");
    p6xmlAddChildText(dayEl, "date", nf(ymd.year, 4) + "-" + nf(ymd.month, 2) + "-" + nf(ymd.day, 2));

    float astroRaw = ephemerisUtcAltitudeHourAngleRaw(latF, dateAngle, -18.0);
    float nauticalRaw = ephemerisUtcAltitudeHourAngleRaw(latF, dateAngle, -12.0);
    float civilRaw = ephemerisUtcAltitudeHourAngleRaw(latF, dateAngle, -6.0);
    float eot = funcs.EquationOfTime(dateAngle);

    p6xmlAddChildText(dayEl, "dawn_astronomical", ephemerisUtcFormatEventFromOrigin(astroRaw - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "dawn_nautical", ephemerisUtcFormatEventFromOrigin(nauticalRaw - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "dawn_civil", ephemerisUtcFormatEventFromOrigin(civilRaw - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "sunrise", ephemerisUtcFormatEventFromOrigin(funcs.Sunrise(latF, dateAngle), epochDay, lonF));
    p6xmlAddChildText(dayEl, "sunset", ephemerisUtcFormatEventFromOrigin(funcs.Sunset(latF, dateAngle), epochDay, lonF));
    p6xmlAddChildText(dayEl, "dusk_civil", ephemerisUtcFormatEventFromOrigin(24.0 - civilRaw - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "dusk_nautical", ephemerisUtcFormatEventFromOrigin(24.0 - nauticalRaw - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "dusk_astronomical", ephemerisUtcFormatEventFromOrigin(24.0 - astroRaw - eot, epochDay, lonF));

    // Darkness/moonlight-hours summary for the NIGHT starting at this
    // day's own astronomical dusk and ending at the FOLLOWING calendar
    // day's astronomical dawn - deliberately computed even when that
    // following day falls outside [startDate, endDate] (the last day
    // of a requested range still gets a real answer for its own
    // night, not a truncated one just because the caller's range
    // happened to end there). "Darkness" here means astronomical
    // night (Sun below -18 degrees) throughout, same threshold as
    // dawn_astronomical/dusk_astronomical above, not merely "after
    // sunset" - true darkness is the thing this summary exists to
    // flag, per this feature's own environmental-awareness goal.
    TIME.RealDate nextYmd = TIME.realDateFromEpochDay(epochDay + 1);
    float nextDateAngle = TIME.dateAngleFromRealDate(nextYmd.year, nextYmd.month, nextYmd.day);
    float nextAstroRaw = ephemerisUtcAltitudeHourAngleRaw(latF, nextDateAngle, -18.0);
    float nextEot = funcs.EquationOfTime(nextDateAngle);

    double nightStart = ephemerisUtcEventFractionalEpochDay(24.0 - astroRaw - eot, epochDay, lonF);
    double nightEnd = ephemerisUtcEventFractionalEpochDay(nextAstroRaw - nextEot, epochDay + 1, lonF);

    // Clamped at 0 for the perpetual-twilight edge case (high-latitude
    // summer, sun never quite reaching -18 degrees on either the
    // "dusk" or "dawn" side) - the raw nightEnd-nightStart difference
    // there is a tiny equation-of-time artifact, not a real negative
    // night length, and reporting it as a small negative number would
    // be misleading rather than merely imprecise.
    double darknessHours = Math.max(0.0, (nightEnd - nightStart) * 24.0);
    double moonlitHours = (darknessHours > 0) ? ephemerisUtcMoonlitHours(latF, lonF, nightStart, nightEnd) : 0.0;
    double moonlessHours = darknessHours - moonlitHours;

    p6xmlAddChildFloat(dayEl, "darkness_hours", (float) darknessHours);
    p6xmlAddChildFloat(dayEl, "moonlit_hours", (float) moonlitHours);
    p6xmlAddChildFloat(dayEl, "moonless_hours", (float) moonlessHours);

    // Low-sun glare windows - same closed-form shape as the twilight
    // fields above, just at a positive target altitude
    // (GLARE_ALTITUDE_THRESHOLD_DEG) instead of a negative one: the
    // morning window runs from sunrise until the Sun first climbs
    // above that altitude, the evening window (the 24-raw mirror of
    // the morning one, same symmetry dusk_*/dawn_* already rely on)
    // from when it drops back below until sunset. sunriseRaw0 is
    // ephemerisUtcAltitudeHourAngleRaw at altitude 0 - deliberately
    // NOT funcs.Sunrise()/Sunset() here (unlike the twilight block
    // above), because glare_hours below needs the plain RAW values
    // (eot cancels in the subtraction) rather than the eot-corrected
    // origin values ephemerisUtcFormatEventFromOrigin expects for the
    // printed start/end times - both are derived from the same two
    // raw numbers, just combined differently.
    float sunriseRaw0 = ephemerisUtcAltitudeHourAngleRaw(latF, dateAngle, 0.0);
    float glareRaw = ephemerisUtcAltitudeHourAngleRaw(latF, dateAngle, GLARE_ALTITUDE_THRESHOLD_DEG);

    p6xmlAddChildText(dayEl, "glare_morning_start", ephemerisUtcFormatEventFromOrigin(sunriseRaw0 - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "glare_morning_end", ephemerisUtcFormatEventFromOrigin(glareRaw - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "glare_evening_start", ephemerisUtcFormatEventFromOrigin(24.0 - glareRaw - eot, epochDay, lonF));
    p6xmlAddChildText(dayEl, "glare_evening_end", ephemerisUtcFormatEventFromOrigin(24.0 - sunriseRaw0 - eot, epochDay, lonF));

    // Combined width of both windows. glareRaw >= sunriseRaw0 always
    // (reaching a higher altitude can never take less time from
    // sunrise than reaching the horizon does), so this is never
    // negative by construction - the Math.max is only a float-
    // precision safety net, not a sign of a real edge case like
    // darkness_hours' own clamp above.
    double glareHours = Math.max(0.0, 2.0 * (glareRaw - sunriseRaw0));
    p6xmlAddChildFloat(dayEl, "glare_hours", (float) glareHours);

    for (int minuteOfDay = 0; minuteOfDay < 1440; minuteOfDay += stepMinutes) {
      int hh = minuteOfDay / 60;
      int mm = minuteOfDay % 60;
      float utcHourFrac = hh + mm / 60.0;
      float hourAngleOrigin = utcHourFrac + lonF / 15.0;

      // The continuous fractional EpochDay for this exact sample
      // instant, not the floored whole day. MoonPosition()'s own
      // EpochDay parameter is already a float - it only ever LOOKS
      // like a whole-day quantity because every other call site (the
      // live 3D viewport, shadeViewport3D.pde/moon3D.pde's
      // SHADE_EPOCH_DAY) passes a floored whole day and leaves all
      // intraday motion to HourAngleOrigin alone, which is a fine
      // approximation at that call site's own ~once-a-frame refresh
      // cadence. It is NOT fine here: this session's own
      // EXPORT.EPHEMERIS.UTC verification against real-world lunar-
      // phase timestamps found that flooring to midnight UTC alone
      // accounted for about 5.5 degrees of a ~9 degree real-world
      // phase/illumination gap (at a sample roughly 11 hours into the
      // day) - nearly half a day of unaccounted phase motion, simply
      // from discarding the sample's own time-of-day before computing
      // phaseAngle/declinationDateAngle below. Deliberately NOT
      // changed at either of those other, live-viewport call sites -
      // this fix is scoped to this export alone.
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
      // formula, which stays self-consistent (and already verified
      // correct - this session's own Moon-position calibration fix
      // against Heavens-Above) regardless of which sign convention its
      // own internal variable happens to use. It matters here, the first
      // place either body's own "declination" is ever written out under
      // that exact name for an external reader to take at face value.
      float moonDeclination = -23.45 * funcs.sin_ang(moonDeclinationDateAngle - 180.0);
      float illuminatedFraction = (1.0 - funcs.cos_ang(moonPhaseAngle)) / 2.0;

      // Sun - funcs.SunPosition()'s own formula, mirrored here only for
      // the declination/hour_angle fields it doesn't itself return.
      // (Unaffected by the fractional-EpochDay fix above - the Sun's
      // own declination/hour_angle already use the exact sample
      // instant via dateAngle/hourAngleOrigin, never a floored day.)
      float sunHourAngle = funcs.correctHourAngle(dateAngle, hourAngleOrigin);
      // Sign-flipped from SunPosition()'s own internal formula - see
      // moonDeclination above for the full reasoning; identical fix,
      // same underlying "23.45 * sin_ang(X - 180)" shape.
      float sunDeclination = -23.45 * funcs.sin_ang(dateAngle - 180.0);
      float[] sunR = funcs.SunPosition(latF, dateAngle, hourAngleOrigin);
      float sunAltitude = 90 - funcs.acos_ang(sunR[3]);
      float sunAzimuth = 180 - funcs.atan2_ang(sunR[1], sunR[2]);

      // Moon - same mirroring, for the fields funcs.MoonPosition()
      // doesn't itself return. moonHourAngle uses exactly the formula
      // MoonPosition() itself uses internally for its own HourAngle,
      // fed the same fractionalEpochDay-derived moonPhaseAngle, so the
      // two can never drift apart.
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
      // Per-sample low-sun-glare flag (STEP 4) - true only while the
      // Sun is actually up (altitude > 0) and still below
      // GLARE_ALTITUDE_THRESHOLD_DEG; this is the same morning/evening
      // window the <day> block's own glare_* fields trace out in
      // closed form, just evaluated sample-by-sample for a consumer
      // that wants the flag at whatever stepMinutes resolution it
      // already asked for.
      p6xmlAddChildText(sunEl, "low_angle_glare", (sunAltitude > 0 && sunAltitude < GLARE_ALTITUDE_THRESHOLD_DEG) ? "true" : "false");

      XML moonEl = sample.addChild("moon_estimate");
      p6xmlAddChildFloat(moonEl, "declination", moonDeclination);
      p6xmlAddChildFloat(moonEl, "hour_angle", moonHourAngle);
      p6xmlAddChildFloat(moonEl, "altitude", moonAltitude);
      p6xmlAddChildFloat(moonEl, "azimuth", moonAzimuth);
      p6xmlAddChildFloat(moonEl, "phase_angle", moonPhaseAngle);
      p6xmlAddChildFloat(moonEl, "illuminated_fraction", illuminatedFraction);

      // Planets (STEP 5) - see exportEphemerisPlanets.pde for the full
      // Keplerian-elements pipeline this calls into; one more
      // "<xxx_estimate>" sibling per body, same shape idea as sun/moon
      // above but with right_ascension/declination added (see that
      // file's own header comment for why). planetsD is this exact
      // sample instant's own day-number (independent of this file's
      // fractionalEpochDay - see exportEphemerisPlanets.pde), computed
      // once per sample and reused for all five bodies.
      double planetsD = ephemerisUtcPlanetsDayNumber(ymd.year, ymd.month, ymd.day, utcHourFrac);

      float[] mercuryR = ephemerisUtcPlanetPosition(ephemerisUtcMercuryElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
      XML mercuryEl = sample.addChild("mercury_estimate");
      p6xmlAddChildFloat(mercuryEl, "right_ascension", mercuryR[0]);
      p6xmlAddChildFloat(mercuryEl, "declination", mercuryR[1]);
      p6xmlAddChildFloat(mercuryEl, "altitude", mercuryR[2]);
      p6xmlAddChildFloat(mercuryEl, "azimuth", mercuryR[3]);
      p6xmlAddChildFloat(mercuryEl, "distance_au", mercuryR[4]);

      float[] venusR = ephemerisUtcPlanetPosition(ephemerisUtcVenusElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
      XML venusEl = sample.addChild("venus_estimate");
      p6xmlAddChildFloat(venusEl, "right_ascension", venusR[0]);
      p6xmlAddChildFloat(venusEl, "declination", venusR[1]);
      p6xmlAddChildFloat(venusEl, "altitude", venusR[2]);
      p6xmlAddChildFloat(venusEl, "azimuth", venusR[3]);
      p6xmlAddChildFloat(venusEl, "distance_au", venusR[4]);

      float[] marsR = ephemerisUtcPlanetPosition(ephemerisUtcMarsElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
      XML marsEl = sample.addChild("mars_estimate");
      p6xmlAddChildFloat(marsEl, "right_ascension", marsR[0]);
      p6xmlAddChildFloat(marsEl, "declination", marsR[1]);
      p6xmlAddChildFloat(marsEl, "altitude", marsR[2]);
      p6xmlAddChildFloat(marsEl, "azimuth", marsR[3]);
      p6xmlAddChildFloat(marsEl, "distance_au", marsR[4]);

      float[] jupiterR = ephemerisUtcPlanetPosition(ephemerisUtcJupiterElements(planetsD), planetsD, latF, lonF, utcHourFrac, ephemerisUtcJupiterLongitudeCorrection(planetsD));
      XML jupiterEl = sample.addChild("jupiter_estimate");
      p6xmlAddChildFloat(jupiterEl, "right_ascension", jupiterR[0]);
      p6xmlAddChildFloat(jupiterEl, "declination", jupiterR[1]);
      p6xmlAddChildFloat(jupiterEl, "altitude", jupiterR[2]);
      p6xmlAddChildFloat(jupiterEl, "azimuth", jupiterR[3]);
      p6xmlAddChildFloat(jupiterEl, "distance_au", jupiterR[4]);

      float[] saturnR = ephemerisUtcPlanetPosition(ephemerisUtcSaturnElements(planetsD), planetsD, latF, lonF, utcHourFrac, ephemerisUtcSaturnLongitudeCorrection(planetsD));
      XML saturnEl = sample.addChild("saturn_estimate");
      p6xmlAddChildFloat(saturnEl, "right_ascension", saturnR[0]);
      p6xmlAddChildFloat(saturnEl, "declination", saturnR[1]);
      p6xmlAddChildFloat(saturnEl, "altitude", saturnR[2]);
      p6xmlAddChildFloat(saturnEl, "azimuth", saturnR[3]);
      p6xmlAddChildFloat(saturnEl, "distance_au", saturnR[4]);

      // Added on explicit request right after Step 5 first shipped
      // with only the five naked-eye planets - same pipeline, same
      // element source, no different treatment.
      float[] uranusR = ephemerisUtcPlanetPosition(ephemerisUtcUranusElements(planetsD), planetsD, latF, lonF, utcHourFrac, ephemerisUtcUranusLongitudeCorrection(planetsD));
      XML uranusEl = sample.addChild("uranus_estimate");
      p6xmlAddChildFloat(uranusEl, "right_ascension", uranusR[0]);
      p6xmlAddChildFloat(uranusEl, "declination", uranusR[1]);
      p6xmlAddChildFloat(uranusEl, "altitude", uranusR[2]);
      p6xmlAddChildFloat(uranusEl, "azimuth", uranusR[3]);
      p6xmlAddChildFloat(uranusEl, "distance_au", uranusR[4]);

      float[] neptuneR = ephemerisUtcPlanetPosition(ephemerisUtcNeptuneElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
      XML neptuneEl = sample.addChild("neptune_estimate");
      p6xmlAddChildFloat(neptuneEl, "right_ascension", neptuneR[0]);
      p6xmlAddChildFloat(neptuneEl, "declination", neptuneR[1]);
      p6xmlAddChildFloat(neptuneEl, "altitude", neptuneR[2]);
      p6xmlAddChildFloat(neptuneEl, "azimuth", neptuneR[3]);
      p6xmlAddChildFloat(neptuneEl, "distance_au", neptuneR[4]);

      // Polaris (STEP 6) - see exportEphemerisStars.pde for the
      // precession + sidereal-time pipeline a fixed star needs (no
      // orbital elements/Kepler's equation, unlike the planets above -
      // just a J2000 catalog position precessed to the date). Reuses
      // the same planetsD this sample already computed for the
      // planets above, since it is the same "days since 2000 Jan 0.0
      // UT" quantity exportEphemerisStars.pde's own precession step
      // needs. No distance_au field - see that file's own header
      // comment for why.
      float[] polarisR = ephemerisUtcPolarisPosition(planetsD, latF, lonF, utcHourFrac);
      XML polarisEl = sample.addChild("polaris_estimate");
      p6xmlAddChildFloat(polarisEl, "right_ascension", polarisR[0]);
      p6xmlAddChildFloat(polarisEl, "declination", polarisR[1]);
      p6xmlAddChildFloat(polarisEl, "altitude", polarisR[2]);
      p6xmlAddChildFloat(polarisEl, "azimuth", polarisR[3]);

      // Five more bright stars, added right after Polaris first
      // shipped (see exportEphemerisStars.pde's own header comment for
      // why these five) - same generalized ephemerisUtcStarPosition
      // pipeline Polaris's own wrapper now calls into, just with each
      // star's own J2000 catalog position.
      float[] siriusR = ephemerisUtcStarPosition(SIRIUS_RA_J2000_DEG, SIRIUS_DEC_J2000_DEG, planetsD, latF, lonF, utcHourFrac);
      XML siriusEl = sample.addChild("sirius_estimate");
      p6xmlAddChildFloat(siriusEl, "right_ascension", siriusR[0]);
      p6xmlAddChildFloat(siriusEl, "declination", siriusR[1]);
      p6xmlAddChildFloat(siriusEl, "altitude", siriusR[2]);
      p6xmlAddChildFloat(siriusEl, "azimuth", siriusR[3]);

      float[] vegaR = ephemerisUtcStarPosition(VEGA_RA_J2000_DEG, VEGA_DEC_J2000_DEG, planetsD, latF, lonF, utcHourFrac);
      XML vegaEl = sample.addChild("vega_estimate");
      p6xmlAddChildFloat(vegaEl, "right_ascension", vegaR[0]);
      p6xmlAddChildFloat(vegaEl, "declination", vegaR[1]);
      p6xmlAddChildFloat(vegaEl, "altitude", vegaR[2]);
      p6xmlAddChildFloat(vegaEl, "azimuth", vegaR[3]);

      float[] arcturusR = ephemerisUtcStarPosition(ARCTURUS_RA_J2000_DEG, ARCTURUS_DEC_J2000_DEG, planetsD, latF, lonF, utcHourFrac);
      XML arcturusEl = sample.addChild("arcturus_estimate");
      p6xmlAddChildFloat(arcturusEl, "right_ascension", arcturusR[0]);
      p6xmlAddChildFloat(arcturusEl, "declination", arcturusR[1]);
      p6xmlAddChildFloat(arcturusEl, "altitude", arcturusR[2]);
      p6xmlAddChildFloat(arcturusEl, "azimuth", arcturusR[3]);

      float[] betelgeuseR = ephemerisUtcStarPosition(BETELGEUSE_RA_J2000_DEG, BETELGEUSE_DEC_J2000_DEG, planetsD, latF, lonF, utcHourFrac);
      XML betelgeuseEl = sample.addChild("betelgeuse_estimate");
      p6xmlAddChildFloat(betelgeuseEl, "right_ascension", betelgeuseR[0]);
      p6xmlAddChildFloat(betelgeuseEl, "declination", betelgeuseR[1]);
      p6xmlAddChildFloat(betelgeuseEl, "altitude", betelgeuseR[2]);
      p6xmlAddChildFloat(betelgeuseEl, "azimuth", betelgeuseR[3]);

      float[] rigelR = ephemerisUtcStarPosition(RIGEL_RA_J2000_DEG, RIGEL_DEC_J2000_DEG, planetsD, latF, lonF, utcHourFrac);
      XML rigelEl = sample.addChild("rigel_estimate");
      p6xmlAddChildFloat(rigelEl, "right_ascension", rigelR[0]);
      p6xmlAddChildFloat(rigelEl, "declination", rigelR[1]);
      p6xmlAddChildFloat(rigelEl, "altitude", rigelR[2]);
      p6xmlAddChildFloat(rigelEl, "azimuth", rigelR[3]);

      samplesWritten++;
    }
  }

  String filename = ephemerisUtcFilename(startDateStr, endDateStr, isOverride, latitude, longitude);
  saveXML(root, filename);

  println(
    "\nFile created:" + filename
    + "\nSamples exported: " + samplesWritten
  );

  isFileOperationInProgress = false;
}

// Bare menu default ("Export 3D > EPHEMERIS" in actions.pde, and
// EXPORT.EPHEMERIS.UTC typed with no arguments at all): today's UTC
// calendar date only, hourly, at the station's own position - the same
// "daily, hourly, station" default regardless of whether a climate
// file is currently loaded, since Climate (STATION's own
// climateTypicalYearDownload, station.pde/downloadClimateArchive.pde)
// is an entirely separate subsystem with no date range of its own and
// no coupling anywhere else in this app to any other command's
// defaults - Sun/Moon geometry depends only on the calendar date and
// the station's lat/lon, never on whether a climate file happens to be
// loaded.
void exportEphemerisUtc () {
  java.time.LocalDate todayUTC = java.time.LocalDate.now(java.time.ZoneOffset.UTC);
  int y = todayUTC.getYear();
  int m = todayUTC.getMonthValue();
  int d = todayUTC.getDayOfMonth();
  String todayStr = nf(y, 4) + "-" + nf(m, 2) + "-" + nf(d, 2);
  exportEphemerisUtcCore(y, m, d, y, m, d, 60, STATION.getLatitude(), STATION.getLongitude(), false, todayStr, todayStr);
}
