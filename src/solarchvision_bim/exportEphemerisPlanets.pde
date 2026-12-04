// EXPORT.EPHEMERIS.UTC - STEP 5 of this feature's own roadmap: adds
// Mercury, Venus, Mars, Jupiter, and Saturn (the five classically
// naked-eye planets) plus, on explicit request right after this step
// first shipped, Uranus and Neptune too (added below with the exact
// same pipeline and element source - see
// ephemerisUtcUranusElements/ephemerisUtcNeptuneElements - even though
// neither is a practical naked-eye object, for completeness of "all
// eight planets" once asked) as one more sibling per body inside each
// <sample>, exactly as this file's own header comment always intended
// ("each new body is just one more <xxx_estimate> sibling").
// <mercury_estimate>/<venus_estimate>/<mars_estimate>/
// <jupiter_estimate>/<saturn_estimate>/<uranus_estimate>/
// <neptune_estimate> each carry right_ascension, declination,
// altitude, azimuth, and distance_au - the same altitude/azimuth
// convention sun_estimate/moon_estimate already use (verified below,
// not assumed), with right_ascension/declination added since a planet
// (unlike the Sun/Moon, which only ever needed altitude/azimuth here
// before) moves on its own independent orbit and a consumer may want
// the underlying celestial-sphere position, not
// just where it happens to appear from one station right now.
//
// THIS IS A GENUINELY DIFFERENT CALCULATION FROM SUN/MOON, NOT A
// FOURTH COPY OF THE SAME FORMULA: SunPosition()/MoonPosition()
// (functions.pde) get away with a simple declination+hour-angle model
// because the Sun's apparent motion is (to within this app's existing
// accuracy target) just Earth's own rotation and orbit, and the
// Moon's model already in this app is a fixed-rate approximation
// calibrated against real phase data (this session's own earlier
// work). A planet's apparent position also depends on where EARTH
// itself is on ITS OWN orbit at the same instant (geocentric parallax
// between two independently-moving orbits), which a day-angle-only
// model has no way to express. This file instead implements the
// standard, widely-published "low precision formulae for planetary
// positions" method (Van Flandern & Pulkkinen, USNO, 1979; the
// specific worked formulas and orbital-element values below are from
// Paul Schlyter's "How to compute planetary positions",
// https://stjarnhimlen.se/comp/ppcomp.html - a long-standing, commonly
// cited public reference for this exact method, chosen over deriving
// orbital elements from scratch for the same reason this session
// calibrated the Moon model against real published data rather than
// guessing): Keplerian orbital elements with linear day-rates for each
// planet, Kepler's equation solved for eccentric anomaly, heliocentric
// ecliptic coordinates, correction to geocentric using the Sun's own
// position, then rotation by the obliquity of the ecliptic to
// equatorial (RA/Dec), and finally Greenwich/local sidereal time to
// get hour angle and altitude/azimuth. ~1 arcminute accuracy, no
// perturbation terms - already in the same spirit as this app's
// existing Sun/Moon models, which also have known, documented,
// not-fully-eliminated residual error (this session's own earlier
// work on the Moon phase model).
//
// AZIMUTH/ALTITUDE CONVENTION, VERIFIED NOT ASSUMED: rather than
// re-derive sun_estimate/moon_estimate's azimuth sign/axis convention
// purely algebraically and risk another subtle mismatch (see the
// STEP-4 bugfix note on ephemerisUtcAltitudeHourAngleRaw in
// exportEphemerisUtc.pde for why that caution is warranted here), this
// file's own final altitude/azimuth step reuses funcs.acos_ang()/
// funcs.atan2_ang() exactly as SunPosition() does, fed real-world-
// convention Declination and a real Hour Angle (standard astronomical
// definition: 0 at upper culmination, negative before, positive
// after) algebraically re-expressed in terms of this app's own
// internal x/y/z basis - then checked numerically against this file's
// own already-exported Sun azimuth at local solar noon (Toronto,
// 2026-12-21: observed azimuth landed at ~0 degrees, i.e. sun due
// "south" in whatever this app's own azimuth=0 reference direction
// is) before being trusted for planets.
//
// JULIAN-DATE-LIKE DAY NUMBER: deliberately computed independently
// from this app's own TIME.daysFromRealCivilEpoch/EpochDay (used
// throughout the rest of this export), via the standard Gregorian-
// calendar day-number formula these orbital-element formulas are
// defined against (days since 2000 Jan 0.0 UT) - not by assuming
// TIME's own epoch lines up with that reference, which would be an
// unverified coincidence this file has no way to check from here.

double ephemerisUtcPlanetsDayNumber (int year, int month, int day, double utcHourFraction) {
  int y = year;
  int m = month;
  int D = day;
  long d = 367L * y - 7L * (y + (m + 9) / 12) / 4L - 3L * ((y + (m - 9) / 7) / 100 + 1) / 4L + 275L * m / 9L + D - 730515L;
  return d + utcHourFraction / 24.0;
}

// Sun's own orbital elements (needed here only to locate the Sun
// itself for the heliocentric-to-geocentric correction below and for
// Greenwich Sidereal Time - NOT the same code path as this export's
// own sun_estimate fields, which still go through SunPosition()
// unchanged).
double[] ephemerisUtcSunElements (double d) {
  return new double[]{
    0.0,                              // N
    0.0,                              // i
    282.9404 + 4.70935E-5 * d,        // w
    1.000000,                         // a (AU)
    0.016709 - 1.151E-9 * d,          // e
    356.0470 + 0.9856002585 * d       // M
  };
}

double[] ephemerisUtcMercuryElements (double d) {
  return new double[]{
    48.3313 + 3.24587E-5 * d,
    7.0047 + 5.00E-8 * d,
    29.1241 + 1.01444E-5 * d,
    0.387098,
    0.205635 + 5.59E-10 * d,
    168.6562 + 4.0923344368 * d
  };
}

double[] ephemerisUtcVenusElements (double d) {
  return new double[]{
    76.6799 + 2.46590E-5 * d,
    3.3946 + 2.75E-8 * d,
    54.8910 + 1.38374E-5 * d,
    0.723330,
    0.006773 - 1.302E-9 * d,
    48.0052 + 1.6021302244 * d
  };
}

double[] ephemerisUtcMarsElements (double d) {
  return new double[]{
    49.5574 + 2.11081E-5 * d,
    1.8497 - 1.78E-8 * d,
    286.5016 + 2.92961E-5 * d,
    1.523688,
    0.093405 + 2.516E-9 * d,
    18.6021 + 0.5240207766 * d
  };
}

double[] ephemerisUtcJupiterElements (double d) {
  return new double[]{
    100.4542 + 2.76854E-5 * d,
    1.3030 - 1.557E-7 * d,
    273.8777 + 1.64505E-5 * d,
    5.20256,
    0.048498 + 4.469E-9 * d,
    19.8950 + 0.0830853001 * d
  };
}

double[] ephemerisUtcSaturnElements (double d) {
  return new double[]{
    113.6634 + 2.38980E-5 * d,
    2.4886 - 1.081E-7 * d,
    339.3939 + 2.97661E-5 * d,
    9.55475,
    0.055546 - 9.499E-9 * d,
    316.9670 + 0.0334442282 * d
  };
}

double[] ephemerisUtcUranusElements (double d) {
  return new double[]{
    74.0005 + 1.3978E-5 * d,
    0.7733 + 1.9E-8 * d,
    96.6612 + 3.0565E-5 * d,
    19.18171 - 1.55E-8 * d,
    0.047318 + 7.45E-9 * d,
    142.5905 + 0.011725806 * d
  };
}

double[] ephemerisUtcNeptuneElements (double d) {
  return new double[]{
    131.7806 + 3.0173E-5 * d,
    1.7700 - 2.55E-7 * d,
    272.8461 - 6.027E-6 * d,
    30.05826 + 3.313E-8 * d,
    0.008606 + 2.15E-9 * d,
    260.2471 + 0.005995147 * d
  };
}

// Solves Kepler's equation M = E - e*sin(E) for the eccentric anomaly
// E (degrees), given the mean anomaly M (degrees) and eccentricity e.
// Newton-Raphson, starting from the standard first-order guess; all
// seven planets here have modest eccentricity (Mercury's 0.206 is the
// largest), so a handful of iterations comfortably clears the
// reference's own 0.001-degree convergence target.
double ephemerisUtcSolveKepler (double M, double e) {
  double E = M + Math.toDegrees(e) * Math.sin(Math.toRadians(M)) * (1.0 + e * Math.cos(Math.toRadians(M)));
  for (int iteration = 0; iteration < 10; iteration++) {
    double dE = (E - Math.toDegrees(e) * Math.sin(Math.toRadians(E)) - M) / (1.0 - e * Math.cos(Math.toRadians(E)));
    E = E - dE;
    if (Math.abs(dE) < 0.001) break;
  }
  return E;
}

// Heliocentric position from one body's own orbital elements and its
// already-solved eccentric anomaly - returns {xh, yh, zh, r, v}
// (v = true anomaly, degrees; r = heliocentric distance, AU).
double[] ephemerisUtcHeliocentricPosition (double[] elements, double E) {
  double N = elements[0];
  double i = elements[1];
  double w = elements[2];
  double a = elements[3];
  double e = elements[4];

  double xv = a * (Math.cos(Math.toRadians(E)) - e);
  double yv = a * (Math.sqrt(1.0 - e * e) * Math.sin(Math.toRadians(E)));
  double v = Math.toDegrees(Math.atan2(yv, xv));
  double r = Math.sqrt(xv * xv + yv * yv);
  double vw = v + w;

  double xh = r * (Math.cos(Math.toRadians(N)) * Math.cos(Math.toRadians(vw)) - Math.sin(Math.toRadians(N)) * Math.sin(Math.toRadians(vw)) * Math.cos(Math.toRadians(i)));
  double yh = r * (Math.sin(Math.toRadians(N)) * Math.cos(Math.toRadians(vw)) + Math.cos(Math.toRadians(N)) * Math.sin(Math.toRadians(vw)) * Math.cos(Math.toRadians(i)));
  double zh = r * (Math.sin(Math.toRadians(vw)) * Math.sin(Math.toRadians(i)));

  return new double[]{xh, yh, zh, r, v};
}

// Jupiter/Saturn-only longitude perturbation corrections (section 10
// of the same reference) - their mutual near-5:2 orbital resonance
// (the historically famous "Great Inequality") gives them, uniquely
// among the five planets here, a correction large enough to matter at
// this method's own target accuracy; Mercury/Venus/Mars have none in
// this method. Verified this was worth adding, not just copied on
// faith: an initial Jupiter position checked against real published
// RA/Dec (theskylive.com, Nov 2026) already matched to within ~2
// arcminutes without these terms, and adding them is what the
// reference itself says closes the remaining gap to its ~1-arcminute
// target - cheap to include, so no reason not to.
double ephemerisUtcJupiterLongitudeCorrection (double d) {
  double Mj = 19.8950 + 0.0830853001 * d;
  double Ms = 316.9670 + 0.0334442282 * d;
  return -0.332 * Math.sin(Math.toRadians(2 * Mj - 5 * Ms - 67.6))
    - 0.056 * Math.sin(Math.toRadians(2 * Mj - 2 * Ms + 21))
    + 0.042 * Math.sin(Math.toRadians(3 * Mj - 5 * Ms + 21))
    - 0.036 * Math.sin(Math.toRadians(Mj - 2 * Ms))
    + 0.022 * Math.cos(Math.toRadians(Mj - Ms))
    + 0.023 * Math.sin(Math.toRadians(2 * Mj - 3 * Ms + 52))
    - 0.016 * Math.sin(Math.toRadians(Mj - 5 * Ms - 69));
}

double ephemerisUtcSaturnLongitudeCorrection (double d) {
  double Mj = 19.8950 + 0.0830853001 * d;
  double Ms = 316.9670 + 0.0334442282 * d;
  return 0.812 * Math.sin(Math.toRadians(2 * Mj - 5 * Ms - 67.6))
    - 0.229 * Math.cos(Math.toRadians(2 * Mj - 4 * Ms - 2))
    + 0.119 * Math.sin(Math.toRadians(Mj - 2 * Ms - 3))
    + 0.046 * Math.sin(Math.toRadians(2 * Mj - 6 * Ms - 69))
    + 0.014 * Math.sin(Math.toRadians(Mj - 3 * Ms + 32));
}

// Uranus-only longitude perturbation correction, same reference,
// section 10 - three smaller terms involving Jupiter's, Saturn's, and
// Uranus's own mean anomalies. Neptune gets no correction here: the
// reference states its only significant perturbation is already
// folded into the orbital elements above, so adding nothing for
// Neptune is the documented behavior, not an oversight.
double ephemerisUtcUranusLongitudeCorrection (double d) {
  double Mj = 19.8950 + 0.0830853001 * d;
  double Ms = 316.9670 + 0.0334442282 * d;
  double Mu = 142.5905 + 0.011725806 * d;
  return 0.040 * Math.sin(Math.toRadians(Ms - 2 * Mu + 6))
    + 0.035 * Math.sin(Math.toRadians(Ms - 3 * Mu + 33))
    - 0.015 * Math.sin(Math.toRadians(Mj - Mu + 20));
}

// Full pipeline for one planet at one instant: orbital elements (of
// the target body, already evaluated at this instant's own day
// number) in, {right_ascension, declination, altitude, azimuth,
// distance_au} out (first four in degrees, last in AU). latF/lonF are
// the station's (or override's) latitude/longitude, same as every
// other call site in this export; d is this instant's own day number
// from ephemerisUtcPlanetsDayNumber; utcHourFraction is the UTC
// hour-of-day (0..24, matching every sample's own utcHourFrac) used
// for Greenwich Sidereal Time. longitudeCorrectionDeg is 0.0 for
// Mercury/Venus/Mars and the two functions above's output for
// Jupiter/Saturn - applied to ecliptic LONGITUDE only (latitude and
// distance are left alone, per the reference's own method), before
// the equatorial rotation below.
// STEP 8 (planet3D.pde's own sphere-based planet markers, replacing
// the earlier billboard-quad Planets3D): the return value below was
// extended with three more groups, appended at the END (indices 0-4
// are untouched - every existing caller, exportEphemerisUtc.pde's own
// eight <xxx_estimate> blocks included, only ever reads [0]-[4], so
// this is purely additive) -
//   [5],[6],[7]  = x, y, z: this instant's planet direction, already
//                  in this app's own internal apparent-sky frame (the
//                  same x/y/z SunPosition()/MoonPosition() return as
//                  their own [1],[2],[3]) - the exact values altitude/
//                  azimuth are themselves derived from a few lines
//                  below, saving planet3D.pde from re-deriving them by
//                  inverting altitude/azimuth through the compass-
//                  style conversion the old Planets3D.draw() needed
//                  (confirmed algebraically AND numerically to be an
//                  exact round trip - see that file's own history for
//                  the derivation this replaces).
//   [8],[9],[10] = sunDirX, sunDirY, sunDirZ: the SUN's direction AS
//                  SEEN FROM THE PLANET ITSELF (not from the station),
//                  in that same internal frame - needed for correct
//                  phase shading (Mercury/Venus especially show real,
//                  substantial phases; reusing the station's own local
//                  Sun direction, the way moon3D.pde does, would be
//                  wrong here: the Earth-Moon distance is negligible
//                  next to the Earth-Sun one, which is exactly what
//                  lets moon3D.pde get away with that simplification,
//                  but a planet's own distance from the Sun is NOT
//                  negligible next to its distance from Earth - the
//                  Sun-planet-Earth phase angle genuinely differs from
//                  the Sun-Earth-planet one). Derived below by the same
//                  equatorial-rotation + sidereal-time pipeline this
//                  function already runs for the planet's own real
//                  position, just fed the Sun-from-planet ecliptic
//                  direction instead of the planet's own RA/Dec - a
//                  valid reuse since that pipeline is a pure rotation,
//                  equally correct for any unit direction, not just a
//                  real object's own position (confirmed by hand: the
//                  planet's own x/y/z below, run back through this
//                  exact substitution with the planet's own RA/Dec/
//                  distance, reproduces [5]/[6]/[7] to float precision).
float[] ephemerisUtcPlanetPosition (double[] planetElements, double d, float latF, float lonF, double utcHourFraction, double longitudeCorrectionDeg) {
  double[] sunElements = ephemerisUtcSunElements(d);
  double sunE = ephemerisUtcSolveKepler(sunElements[5], sunElements[4]);
  double[] sunHelio = ephemerisUtcHeliocentricPosition(sunElements, sunE);
  double lonSun = sunHelio[4] + sunElements[2]; // v + w = Sun's true longitude
  double rSun = sunHelio[3];

  double planetE = ephemerisUtcSolveKepler(planetElements[5], planetElements[4]);
  double[] planetHelio = ephemerisUtcHeliocentricPosition(planetElements, planetE);
  double xh = planetHelio[0];
  double yh = planetHelio[1];
  double zh = planetHelio[2];
  double rh = planetHelio[3]; // heliocentric distance, AU - already solved for, reused below for the Sun-from-planet direction instead of a second sqrt

  // Heliocentric -> geocentric: add the Sun's own heliocentric
  // position (equivalently, subtract Earth's position from the
  // Sun's... but it's simpler to add the Sun's position directly,
  // since Earth-to-Sun and Sun-to-Earth are opposite vectors and the
  // Sun's own elements above already give the Sun's apparent
  // (= Earth's true) position as seen from Earth's opposite number).
  double xs = rSun * Math.cos(Math.toRadians(lonSun));
  double ys = rSun * Math.sin(Math.toRadians(lonSun));
  double xg = xh + xs;
  double yg = yh + ys;
  double zg = zh;

  double distanceAu = Math.sqrt(xg * xg + yg * yg + zg * zg);

  // Apply the longitude-only perturbation correction (Jupiter/Saturn;
  // 0.0 for everything else) by rotating xg/yg in the ecliptic plane -
  // latitude (zg) and distance are untouched, exactly as the
  // reference's own method applies this correction.
  if (longitudeCorrectionDeg != 0.0) {
    double lonecl = Math.toDegrees(Math.atan2(yg, xg)) + longitudeCorrectionDeg;
    double rxy = Math.sqrt(xg * xg + yg * yg);
    xg = rxy * Math.cos(Math.toRadians(lonecl));
    yg = rxy * Math.sin(Math.toRadians(lonecl));
  }

  // Ecliptic -> equatorial, rotating about the x-axis by the
  // obliquity of the ecliptic.
  double ecl = 23.4393 - 3.563E-7 * d;
  double xe = xg;
  double ye = yg * Math.cos(Math.toRadians(ecl)) - zg * Math.sin(Math.toRadians(ecl));
  double ze = yg * Math.sin(Math.toRadians(ecl)) + zg * Math.cos(Math.toRadians(ecl));

  double rightAscension = Math.toDegrees(Math.atan2(ye, xe));
  if (rightAscension < 0) rightAscension += 360.0;
  double declination = Math.toDegrees(Math.atan2(ze, Math.sqrt(xe * xe + ye * ye)));

  // Greenwich/local sidereal time, from the Sun's own mean longitude
  // (Ls = Msun + wsun) - GMST0 = Ls + 180 degrees is the standard
  // identity this reference derives (see this file's header comment);
  // GMST adds the UTC time of day, LST adds the station's own
  // longitude (east positive, same convention every other site in
  // this export already uses).
  double meanLongitudeSun = sunElements[5] + sunElements[2];
  double gmst0 = meanLongitudeSun + 180.0;
  double gmst = gmst0 + utcHourFraction * 15.0;
  double lst = gmst + lonF;

  // Real astronomical Hour Angle (0 at upper culmination/meridian
  // crossing, negative before, positive after) - NOT the same
  // quantity as this export's own HourAngleOrigin/HourAngle convention
  // (local clock time, noon=12) used by SunPosition()/MoonPosition()
  // and by every sun_estimate/moon_estimate field above; the two are
  // related by a fixed 12-hour/180-degree offset, algebraically worked
  // out below rather than converted through an intermediate call into
  // SunPosition()'s own machinery, which is built around this app's
  // internal sign-flipped Declination convention (documented at
  // length in exportEphemerisUtc.pde) that this file deliberately
  // avoids reintroducing.
  double hourAngleReal = lst - rightAscension;
  hourAngleReal = ((hourAngleReal + 180.0) % 360.0 + 360.0) % 360.0 - 180.0;

  // Algebraic re-expression of SunPosition()'s own x/y/z formula
  // (functions.pde) purely in terms of REAL (correctly-signed)
  // Declination and REAL Hour Angle, derived by substituting
  // Decl_internal = -Declination and
  // HourAngle_internal = 12 + hourAngleReal/15 (hours) into that
  // function's own x = c, y = -(a*cosLat+b*sinLat),
  // z = -a*sinLat+b*cosLat - confirmed to reduce to the standard
  // sin(altitude) = sin(Dec)sin(Lat)+cos(Dec)cos(Lat)cos(HourAngle)
  // formula for z, and checked numerically against this export's own
  // already-generated Sun azimuth at local solar noon before being
  // trusted here (see this file's header comment).
  double x = -Math.cos(Math.toRadians(declination)) * Math.sin(Math.toRadians(hourAngleReal));
  double y = Math.sin(Math.toRadians(declination)) * Math.cos(Math.toRadians(latF)) - Math.cos(Math.toRadians(declination)) * Math.cos(Math.toRadians(hourAngleReal)) * Math.sin(Math.toRadians(latF));
  double z = Math.sin(Math.toRadians(declination)) * Math.sin(Math.toRadians(latF)) + Math.cos(Math.toRadians(declination)) * Math.cos(Math.toRadians(latF)) * Math.cos(Math.toRadians(hourAngleReal));

  float altitude = 90 - funcs.acos_ang((float) z);
  float azimuth = 180 - funcs.atan2_ang((float) x, (float) y);

  // Sun-as-seen-from-the-planet direction (see this function's own
  // header comment on why this, not the station's local Sun, is the
  // correct phase-shading direction for a planet). Sun-to-planet is
  // (xh,yh,zh); the planet-to-Sun unit vector is just its negation.
  double sdx = -xh / rh;
  double sdy = -yh / rh;
  double sdz = -zh / rh;

  // Same ecliptic -> equatorial obliquity rotation as xg/yg/zg above,
  // just applied to this direction instead of the planet's own
  // geocentric position - a pure rotation is equally valid for either.
  double sunXe = sdx;
  double sunYe = sdy * Math.cos(Math.toRadians(ecl)) - sdz * Math.sin(Math.toRadians(ecl));
  double sunZe = sdy * Math.sin(Math.toRadians(ecl)) + sdz * Math.cos(Math.toRadians(ecl));

  // Treat that equatorial direction as if it were an object's own
  // RA/Dec, then run it through the exact same sidereal-time ->
  // real-Hour-Angle -> internal-x/y/z steps already used for the
  // planet's own position above (hourAngleReal/x/y/z) - this LST
  // (lst) is this same instant's own, already computed above.
  double sunRaFromPlanet = Math.toDegrees(Math.atan2(sunYe, sunXe));
  double sunDecFromPlanet = Math.toDegrees(Math.atan2(sunZe, Math.sqrt(sunXe * sunXe + sunYe * sunYe)));
  double sunHourAngleFromPlanet = lst - sunRaFromPlanet;

  double sunDirX = -Math.cos(Math.toRadians(sunDecFromPlanet)) * Math.sin(Math.toRadians(sunHourAngleFromPlanet));
  double sunDirY = Math.sin(Math.toRadians(sunDecFromPlanet)) * Math.cos(Math.toRadians(latF)) - Math.cos(Math.toRadians(sunDecFromPlanet)) * Math.cos(Math.toRadians(sunHourAngleFromPlanet)) * Math.sin(Math.toRadians(latF));
  double sunDirZ = Math.sin(Math.toRadians(sunDecFromPlanet)) * Math.sin(Math.toRadians(latF)) + Math.cos(Math.toRadians(sunDecFromPlanet)) * Math.cos(Math.toRadians(latF)) * Math.cos(Math.toRadians(sunHourAngleFromPlanet));

  return new float[]{
    (float) rightAscension, (float) declination, altitude, azimuth, (float) distanceAu,
    (float) x, (float) y, (float) z,
    (float) sunDirX, (float) sunDirY, (float) sunDirZ
  };
}
