// EXPORT.EPHEMERIS.UTC - STEP 6 of this feature's own roadmap: adds
// Polaris (alpha Ursae Minoris, the pole star) as one more
// "<xxx_estimate>" sibling inside <sample>, same shape idea as the
// Sun/Moon/planets before it. Scope deliberately kept to just this one
// star, per this feature's own roadmap discussion (offered as one of
// three options - Polaris alone / the 20 brightest stars / a short
// curated list - and Polaris alone is what was asked for).
//
// WHY A STAR NEEDS ITS OWN FILE, NOT JUST ANOTHER CALL INTO
// exportEphemerisPlanets.pde's PIPELINE: a star has no orbital
// elements and needs no Kepler's-equation/heliocentric-to-geocentric
// step at all - for this export's purposes (an Earth-bound observer,
// not a space mission) it is a fixed point on the celestial sphere,
// so its catalog right ascension/declination simply IS its position,
// up to one real complication: PRECESSION. The catalog position below
// is given at epoch J2000.0 (2000 Jan 1, 12:00 TT), and Earth's own
// slow 26,000-year axial wobble continuously shifts every star's
// apparent RA/Dec away from its catalog value as the years pass. This
// export is UTC-native and typically used for 2026/2027-era dates -
// about 27 years past J2000 - so this is not a negligible correction
// to skip, the way it might be for a same-year catalog lookup.
//
// POLARIS IS A DELIBERATELY HARDER CASE THAN "A STAR," NOT AN EASIER
// ONE: being within about 0.7 degrees of the celestial pole makes its
// right ascension change UNUSUALLY FAST with precession (confirmed via
// web search against Wikipedia's own "Polaris"/"Pole Star" articles:
// its right ascension is noted there as changing rapidly for exactly
// this reason, and its declination is independently documented at two
// different epochs - about 89.26 degrees N at J2000.0, versus about
// 89.35 degrees N by 2022 - a real, non-trivial drift over just 22
// years). That also rules out the standard LINEARIZED precession-rate
// shortcut (RA' = RA + (m + n*sin(RA)*tan(Dec))*t) some simpler
// star-position code uses: that formula's own tan(Dec) term blows up
// as Dec approaches 90 degrees, making it numerically unsound this
// close to the pole. This file instead applies the full, general
// three-angle ROTATION-MATRIX precession (equivalent to a matrix
// multiply, expressed below as Meeus's "Astronomical Algorithms"
// closed-form RA/Dec update, chapter 21), which has no such
// near-pole singularity - it rotates the star's actual J2000 position
// vector by the real accumulated precession angles, rather than
// extrapolating a local rate that happens to misbehave near the pole.
//
// PRECESSION FORMULA SOURCE AND VERIFICATION (same practice this
// session already used for the planets' own orbital elements and
// perturbation terms - verify a public reference numerically before
// trusting it, rather than relying on memory for angle coefficients):
// the three IAU 1976/Lieske precession angles (zeta, z, theta, each a
// cubic polynomial in T = Julian centuries since J2000.0 TDB, in
// arcseconds) were cross-checked against two independent sources
// found via web search (an arXiv paper on spacecraft time-delay
// interferometry, and a Debian-packaged astronomy library's own
// "ka=2306.2181/kb=2004.3109" precession-matrix constants) and found
// to agree exactly. Applying them to Polaris's own J2000.0 catalog
// position (right ascension 02h 31m 49.09s, declination
// +89 15' 50.8" - the Wikipedia-corroborated figure found via web
// search) and evaluating at T=0 (year 2000) and T=0.22 (year 2022)
// reproduces BOTH independently-documented declination values almost
// exactly (89.2641 and 89.3561 degrees respectively, against the
// 89.26/89.35-degree figures Wikipedia gives) - a real before/after
// numerical check against external data, not just an algebraic
// sanity check, the same verification bar this session held the
// planets' own perturbation terms to.
double POLARIS_RA_J2000_DEG = (2.0 + 31.0 / 60.0 + 49.09 / 3600.0) * 15.0;
double POLARIS_DEC_J2000_DEG = 89.0 + 15.0 / 60.0 + 50.8 / 3600.0;

// Precesses a J2000.0 equatorial position (ra0Deg, dec0Deg) to the
// equinox of date, given d = days since 2000 Jan 0.0 UT (the exact
// same day-number convention ephemerisUtcPlanetsDayNumber already
// establishes in exportEphemerisPlanets.pde, reused here rather than
// introducing a second, parallel "days since J2000" definition that
// could silently drift from that one). Returns {raOfDateDeg,
// decOfDateDeg}. See this file's own header comment above for the
// formula's source and the numerical verification against Polaris's
// own independently-documented J2000/2022 declination values.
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

// Full pipeline for Polaris at one instant: precess its J2000 catalog
// position to the date, then feed it through exactly the same
// sidereal-time/hour-angle/altitude-azimuth steps
// ephemerisUtcPlanetPosition (exportEphemerisPlanets.pde) already uses
// and this export already trusts - deliberately NOT re-deriving or
// re-verifying that part again, since it is the same already-checked
// formula (Greenwich Sidereal Time from the Sun's own mean longitude,
// real astronomical Hour Angle, then SunPosition()'s own x/y/z axis
// convention re-expressed in real RA/Dec/HourAngle terms). Returns
// {right_ascension, declination, altitude, azimuth} in degrees - no
// distance_au field, unlike the planets: a star's distance is not
// something this low-precision model computes or that this export's
// altitude/azimuth pipeline needs, so it is simply omitted rather than
// filled with a placeholder.
float[] ephemerisUtcPolarisPosition (double d, float latF, float lonF, double utcHourFraction) {
  double[] dateCoords = ephemerisUtcPrecessJ2000ToDate(POLARIS_RA_J2000_DEG, POLARIS_DEC_J2000_DEG, d);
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
