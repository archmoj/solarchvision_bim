// EXPORT.EPHEMERIS.UTC: adds bright naked-eye stars (Polaris, Sirius,
// Vega, Arcturus, Betelgeuse, Rigel) as "<xxx_estimate>" siblings
// inside <sample>, same shape as the Sun/Moon/planets.
//
// WHY A STAR NEEDS ITS OWN FILE, NOT JUST ANOTHER CALL INTO
// exportEphemerisPlanets.pde's PIPELINE: a star has no orbital elements
// and needs no Kepler's-equation/heliocentric-to-geocentric step at all
// - for this export's purposes (an Earth-bound observer) it is a fixed
// point on the celestial sphere, so its catalog right ascension/
// declination simply IS its position, up to one complication:
// PRECESSION. The catalog position below is given at epoch J2000.0
// (2000 Jan 1, 12:00 TT), and Earth's own slow 26,000-year axial wobble
// continuously shifts every star's apparent RA/Dec away from its
// catalog value as the years pass. This export is UTC-native and
// typically used for 2026/2027-era dates - about 27 years past J2000 -
// so this is not a negligible correction to skip.
//
// POLARIS IS A DELIBERATELY HARDER CASE THAN "A STAR," NOT AN EASIER
// ONE: being within about 0.7 degrees of the celestial pole makes its
// right ascension change UNUSUALLY FAST with precession. That rules out
// the standard LINEARIZED precession-rate shortcut (RA' = RA + (m +
// n*sin(RA)*tan(Dec))*t) some simpler star-position code uses: that
// formula's own tan(Dec) term blows up as Dec approaches 90 degrees,
// making it numerically unsound this close to the pole. This file
// instead applies the full, general three-angle ROTATION-MATRIX
// precession (Meeus's "Astronomical Algorithms", chapter 21), which has
// no such near-pole singularity - it rotates the star's actual J2000
// position vector by the real accumulated precession angles, rather
// than extrapolating a local rate that misbehaves near the pole.
//
// The three precession angles below (zeta, z, theta, each a cubic
// polynomial in T = Julian centuries since J2000.0 TDB, in arcseconds)
// are the IAU 1976/Lieske values.
double POLARIS_RA_J2000_DEG = (2.0 + 31.0 / 60.0 + 49.09 / 3600.0) * 15.0;
double POLARIS_DEC_J2000_DEG = 89.0 + 15.0 / 60.0 + 50.8 / 3600.0;

double SIRIUS_RA_J2000_DEG = (6.0 + 45.0 / 60.0 + 8.917 / 3600.0) * 15.0;
double SIRIUS_DEC_J2000_DEG = -(16.0 + 42.0 / 60.0 + 58.02 / 3600.0);

double VEGA_RA_J2000_DEG = (18.0 + 36.0 / 60.0 + 56.33635 / 3600.0) * 15.0;
double VEGA_DEC_J2000_DEG = 38.0 + 47.0 / 60.0 + 1.2802 / 3600.0;

double ARCTURUS_RA_J2000_DEG = (14.0 + 15.0 / 60.0 + 39.7 / 3600.0) * 15.0;
double ARCTURUS_DEC_J2000_DEG = 19.0 + 10.0 / 60.0 + 56.0 / 3600.0;

double BETELGEUSE_RA_J2000_DEG = (5.0 + 55.0 / 60.0 + 10.3053 / 3600.0) * 15.0;
double BETELGEUSE_DEC_J2000_DEG = 7.0 + 24.0 / 60.0 + 25.426 / 3600.0;

double RIGEL_RA_J2000_DEG = (5.0 + 14.0 / 60.0 + 32.27210 / 3600.0) * 15.0;
double RIGEL_DEC_J2000_DEG = -(8.0 + 12.0 / 60.0 + 5.8981 / 3600.0);

// Precesses a J2000.0 equatorial position (ra0Deg, dec0Deg) to the
// equinox of date, given d = days since 2000 Jan 0.0 UT (the same
// day-number convention ephemerisUtcPlanetsDayNumber establishes in
// exportEphemerisPlanets.pde, reused here rather than introducing a
// second, parallel "days since J2000" definition that could silently
// drift from that one). Returns {raOfDateDeg, decOfDateDeg}.
double[] ephemerisUtcPrecessJ2000ToDate (double ra0Deg, double dec0Deg, double d) {
  double T = d / 36525.0; // Julian centuries since J2000.0

  double zetaDeg  = (2306.2181 * T + 0.30188 * T * T + 0.017998 * T * T * T) / 3600.0;
  double zDeg      = (2306.2181 * T + 1.09468 * T * T + 0.018203 * T * T * T) / 3600.0;
  double thetaDeg = (2004.3109 * T - 0.42665 * T * T - 0.041833 * T * T * T) / 3600.0;

  double ra0 = Math.toRadians(ra0Deg);
  double dec0 = Math.toRadians(dec0Deg);
  double zeta = Math.toRadians(zetaDeg);
  double theta = Math.toRadians(thetaDeg);

  double A = Math.cos(dec0) * Math.sin(ra0 + zeta);
  double B = Math.cos(theta) * Math.cos(dec0) * Math.cos(ra0 + zeta) - Math.sin(theta) * Math.sin(dec0);
  double C = Math.sin(theta) * Math.cos(dec0) * Math.cos(ra0 + zeta) + Math.cos(theta) * Math.sin(dec0);

  double raOfDate = Math.toDegrees(Math.atan2(A, B)) + zDeg;
  raOfDate = ((raOfDate % 360.0) + 360.0) % 360.0;
  double decOfDate = Math.toDegrees(Math.asin(C));

  return new double[]{raOfDate, decOfDate};
}

// Full pipeline for ANY one star at one instant: precess its own J2000
// catalog position to the date, then feed it through the same sidereal-
// time/hour-angle/altitude-azimuth steps ephemerisUtcPlanetPosition
// (exportEphemerisPlanets.pde) already uses (Greenwich Sidereal Time
// from the Sun's own mean longitude, real astronomical Hour Angle, then
// SunPosition()'s own x/y/z axis convention re-expressed in RA/Dec/
// HourAngle terms). Returns {right_ascension, declination, altitude,
// azimuth} in degrees - no distance_au field, unlike the planets: a
// star's distance isn't something this low-precision model computes or
// that this export's altitude/azimuth pipeline needs.
float[] ephemerisUtcStarPosition (double ra0Deg, double dec0Deg, double d, float latF, float lonF, double utcHourFraction) {
  double[] dateCoords = ephemerisUtcPrecessJ2000ToDate(ra0Deg, dec0Deg, d);
  double rightAscension = dateCoords[0];
  double declination = dateCoords[1];

  double[] sunElements = ephemerisUtcSunElements(d);
  double meanLongitudeSun = sunElements[5] + sunElements[2];
  double gmst0 = meanLongitudeSun + 180.0;
  double gmst = gmst0 + utcHourFraction * 15.0;
  double lst = gmst + lonF;

  double hourAngleReal = lst - rightAscension;
  hourAngleReal = ((hourAngleReal + 180.0) % 360.0 + 360.0) % 360.0 - 180.0;

  double x = -Math.cos(Math.toRadians(declination)) * Math.sin(Math.toRadians(hourAngleReal));
  double y = Math.sin(Math.toRadians(declination)) * Math.cos(Math.toRadians(latF)) - Math.cos(Math.toRadians(declination)) * Math.cos(Math.toRadians(hourAngleReal)) * Math.sin(Math.toRadians(latF));
  double zCoord = Math.sin(Math.toRadians(declination)) * Math.sin(Math.toRadians(latF)) + Math.cos(Math.toRadians(declination)) * Math.cos(Math.toRadians(latF)) * Math.cos(Math.toRadians(hourAngleReal));

  float altitude = 90 - funcs.acos_ang((float) zCoord);
  float azimuth = 180 - funcs.atan2_ang((float) x, (float) y);

  return new float[]{(float) rightAscension, (float) declination, altitude, azimuth};
}

// Polaris's own existing call site (exportEphemerisUtc.pde) is kept
// unchanged - this is now a one-line wrapper around the generalized
// function above rather than its own separate pipeline.
float[] ephemerisUtcPolarisPosition (double d, float latF, float lonF, double utcHourFraction) {
  return ephemerisUtcStarPosition(POLARIS_RA_J2000_DEG, POLARIS_DEC_J2000_DEG, d, latF, lonF, utcHourFraction);
}
