// STEP 7 (night-sky layers), second sub-layer after Starfield3D's own
// "3 no assets option": simplified live markers for the five
// classical naked-eye planets (Mercury, Venus, Mars, Jupiter, Saturn)
// in the WIN3D viewport.
//
// NOT A SECOND IMPLEMENTATION OF PLANETARY MOTION: this reuses the
// exact Keplerian-elements pipeline already built, verified, and
// shipped for EXPORT.EPHEMERIS.UTC (exportEphemerisPlanets.pde) -
// ephemerisUtc<Planet>Elements()/ephemerisUtcPlanetPosition() - just
// called once a frame with the viewport's own current simulated
// date/time instead of an explicit export date range. Uranus/Neptune
// are deliberately left out here even though that file's own pipeline
// covers them too - naked-eye visibility is this layer's own stated
// scope ("simplified planets"), and neither is a practical naked-eye
// object (that file's own header comment says as much).
//
// LOCAL-CLOCK -> UTC CONVERSION: exportEphemerisPlanets.pde's own
// functions are deliberately UTC-native (see exportEphemerisUtc.pde's
// own header comment on why - the International Date Line problem,
// among others, for an arbitrary explicit lat/lon). The live
// viewport's own clock (SHADE_HOUR_ANGLE, shadeViewport3D.pde) is the
// station's LOCAL civil clock hour instead, the same convention
// SunPosition()/MoonPosition() already use for every other live
// Sun3D/Moon3D/Starfield3D render. Converting with
// utcHour = SHADE_HOUR_ANGLE - STATION.getLongitude()/15.0 (the same
// relationship that other file's comment documents, just inverted)
// treats civil clock hour as local mean solar time - approximate, but
// the same looseness this app's own live Sun/Moon rendering already
// accepts, and well within this layer's own "simplified" scope.
//
// ALTITUDE/AZIMUTH -> RENDER-SPACE DIRECTION: ephemerisUtcPlanetPosition's
// own altitude/azimuth are real-astronomical-convention values,
// checked by hand (exportEphemerisPlanets.pde's own header comment)
// against this app's own Sun azimuth/altitude at local solar noon -
// i.e. the same (tA, tB) pair sun3D.pde's own computeFrame() derives
// from SunPosition()'s raw output (tA = asin(SunR[3]),
// tB = atan2(SunR[2], SunR[1])). Reusing that exact tA/tB -> Fx/Fy/Fz
// formula with altitude/azimuth standing in for tA/tB converts a
// planet's position into the same render-space direction
// Sun3D/Moon3D/Starfield3D all already use - and, per starfield3D.pde's
// own hard-won fix for this exact mistake, a planet marker is PLACED
// at the negation of that (Px/Py/Pz = -Fx/-Fy/-Fz, i.e. the raw,
// non-negated spherical coordinates - see that file's own comment on
// why +Fx*r silently places things at the sky's antipode instead).
//
// RENDERING: same billboard-quad-at-a-small-r-under-a-temporarily-
// tightened-projection technique as starfield3D.pde, for the exact
// same two reasons documented there (Tropo3D's own cloud dome
// overpainting anything drawn too early, and this app's own enormous
// default zFar leaving no usable depth precision for a small
// immediate-mode primitive way out at Sky3D.radius) - not repeated at
// length here; see that file's own draw() comment for the full story.
class Planets3D {

  final static String CLASS_STAMP = "planets3D";

  boolean display = true;

  // name, color, and a simplified fixed apparent size per planet -
  // real apparent magnitude varies with distance/phase, which this
  // "simplified" layer deliberately skips (unlike Starfield3D's own
  // synthetic-but-varied star magnitudes, every planet here is simply
  // "a bit bigger than a bright star", distinguished from the
  // starfield mainly by color and by visibly moving night to night
  // rather than by a precise brightness).
  final String[]  names      = { "Mercury", "Venus",     "Mars",      "Jupiter",   "Saturn" };
  final int[][]   colorsRGB  = { {168,162,158}, {235,225,180}, {226,123,88}, {223,207,178}, {206,184,120} };
  final float[]   sizeWeight = { 1.6, 2.4,        2.0,         2.2,         1.9 };

  // Checked by hand against a rendered screenshot, same as
  // starfield3D.pde's own pointWeight->halfSize scaling - these five
  // planets are meant to read as a bit larger/steadier than the
  // brightest stars, not as disc-shaded spheres (Sun3D/Moon3D already
  // own that level of detail for the two bodies that actually need it).
  //
  // Folds in the SAME global celestialMagnification knob Sun3D/Moon3D
  // already scale their own own exaggerated radius by (SUN_RADIUS *
  // celestialMagnification, MOON_RADIUS * celestialMagnification) -
  // one shared "make the sky's own bodies bigger/smaller" control
  // rather than a second, disconnected one just for these five. Tuned
  // by hand (the 0.0016 above) against celestialMagnification's own
  // default value of 16.0, so this is divided down by that same 16.0
  // up front (0.0016 / 16.0 = 0.0001) - halfSize below then multiplies
  // the live celestialMagnification back in, landing on the exact
  // same tuned-by-hand size at that default, and scaling proportionally
  // (literally celestialMagnification-times larger/smaller) away from it.
  final float SIZE_SCALE = 0.0001;

  float[] computeAltAz (int index, double planetsD, float latF, float lonF, double utcHourFrac) {
    if (index == 0) return ephemerisUtcPlanetPosition(ephemerisUtcMercuryElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
    if (index == 1) return ephemerisUtcPlanetPosition(ephemerisUtcVenusElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
    if (index == 2) return ephemerisUtcPlanetPosition(ephemerisUtcMarsElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
    if (index == 3) return ephemerisUtcPlanetPosition(ephemerisUtcJupiterElements(planetsD), planetsD, latF, lonF, utcHourFrac, ephemerisUtcJupiterLongitudeCorrection(planetsD));
    return ephemerisUtcPlanetPosition(ephemerisUtcSaturnElements(planetsD), planetsD, latF, lonF, utcHourFrac, ephemerisUtcSaturnLongitudeCorrection(planetsD));
  }

  void draw () {
    if (!this.display) return;
    if (!Sky3D.sunIsBelowHorizon()) return; // planets, like Starfield3D's own stars, are only a night-sky layer

    float latF = ((float) STATION.getLatitude());
    float lonF = ((float) STATION.getLongitude());
    double utcHourFrac = ((double) SHADE_HOUR_ANGLE) - (lonF / 15.0);
    double planetsD = ephemerisUtcPlanetsDayNumber(TIME.year, TIME.month, TIME.day, utcHourFrac);

    // Scaled to this project's own actual Sky3D.radius, same convention
    // as starfield3D.pde's own r (see that file's own comment for the
    // full story - real units converted to this render's own world
    // units via WIN3D.scale, matching Sun3D's own drawPattern()/
    // drawPath()/drawGrid() sun-path overlay). Scaled off
    // Sky3D.minSurfaceRadius() (the dome's own worst-case, closest-to-
    // camera point, once its flat-faceted mesh is accounted for - see
    // that method's own comment), not plain Sky3D.radius, so these
    // markers can never poke through the dome's own mesh at any
    // tessellation level. 0.96, very slightly closer than the
    // starfield's own 0.97, so these five "wandering" bodies read as
    // sitting just in front of the fixed-star backdrop, the same
    // ordering the real sky shows.
    float r = 0.96 * Sky3D.minSurfaceRadius() * WIN3D.scale;
    float aspect = 1.0 / WIN3D.view_R;
    // zNear scaled with r, not the viewport's own tiny building-scale
    // near plane - see starfield3D.pde's own tightZNear comment for
    // the full story (reusing the viewport's real near here, while
    // zFar is forced out to r's now much larger scale, blows up the
    // zFar/zNear ratio back into the same depth-precision-saturated
    // regime this whole temporary-projection trick exists to avoid).
    float tightZNear = r / 1000.0;
    float tightZFar = r * 5;
    float realZNear = WIN3D.cameraDistance * WIN3D.cameraClipNear;
    float realZFar = WIN3D.cameraDistance * WIN3D.cameraClipFar;
    WIN3D.graphics.perspective(WIN3D.cameraFieldOfView, aspect, tightZNear, tightZFar);

    WIN3D.graphics.pushMatrix();
    WIN3D.graphics.noStroke();

    for (int p = 0; p < this.names.length; p++) {
      float[] altAzR = this.computeAltAz(p, planetsD, latF, lonF, utcHourFrac);
      float altitude = altAzR[2];
      float azimuth = altAzR[3];
      if (altitude <= 0) continue; // below this station's own horizon right now

      // NOT a plain tA=altitude/tB=azimuth substitution into
      // computeFrame()'s own Fx=-cos(tB)cos(tA) formula - checked by
      // hand (a standalone numeric script, substituting matching
      // declination/hour-angle values through both this file's own
      // chain and exportEphemerisPlanets.pde's own final altitude/
      // azimuth step) that this field's own "azimuth" is NOT tB: it's
      // built as 180 - atan2(x_local, y_local), a DIFFERENT (compass-
      // style, argument-order-swapped) convention from computeFrame's
      // own tB = atan2(SunR[2], SunR[1]) = atan2(y, x) - the two only
      // coincide at azimuth=0 (which is all exportEphemerisPlanets.pde's
      // own header comment actually checked), not generally. Algebra
      // on that same substitution (x_local/y_local/z_local there are
      // exactly SunPosition()'s own raw x/y/z - confirmed the same
      // way) gives the right relation instead:
      // x_SunR = cos(altitude)*sin(azimuth),
      // y_SunR = -cos(altitude)*cos(azimuth), z_SunR = sin(altitude) -
      // verified numerically (not just algebraically) against
      // SunPosition()'s own raw output before trusting it here.
      float cosAlt = funcs.cos_ang(altitude);
      float xSunR = cosAlt * funcs.sin_ang(azimuth);
      float ySunR = -cosAlt * funcs.cos_ang(azimuth);
      float zSunR = funcs.sin_ang(altitude);

      float Fx = -xSunR;
      float Fy = -ySunR;
      float Fz = -zSunR;

      float Px = xSunR;
      float Py = ySunR;
      float Pz = zSunR;

      float seedX = 0, seedY = 0, seedZ = 1;
      if (abs(Fz) > 0.9) {
        seedX = 1; seedY = 0; seedZ = 0;
      }

      float rightX = Fy * seedZ - Fz * seedY;
      float rightY = Fz * seedX - Fx * seedZ;
      float rightZ = Fx * seedY - Fy * seedX;
      float rightLen = sqrt(rightX * rightX + rightY * rightY + rightZ * rightZ);
      rightX /= rightLen; rightY /= rightLen; rightZ /= rightLen;

      float upX = rightY * Fz - rightZ * Fy;
      float upY = rightZ * Fx - rightX * Fz;
      float upZ = rightX * Fy - rightY * Fx;

      float halfSize = this.sizeWeight[p] * this.SIZE_SCALE * celestialMagnification * r;

      float cx = Px * r, cy = Py * r, cz = Pz * r;
      float ax = cx - rightX * halfSize - upX * halfSize;
      float ay = cy - rightY * halfSize - upY * halfSize;
      float az = cz - rightZ * halfSize - upZ * halfSize;
      float bx = cx + rightX * halfSize - upX * halfSize;
      float by = cy + rightY * halfSize - upY * halfSize;
      float bz = cz + rightZ * halfSize - upZ * halfSize;
      float ex = cx + rightX * halfSize + upX * halfSize;
      float ey = cy + rightY * halfSize + upY * halfSize;
      float ez = cz + rightZ * halfSize + upZ * halfSize;
      float dx = cx - rightX * halfSize + upX * halfSize;
      float dy = cy - rightY * halfSize + upY * halfSize;
      float dz = cz - rightZ * halfSize + upZ * halfSize;

      WIN3D.graphics.fill(this.colorsRGB[p][0], this.colorsRGB[p][1], this.colorsRGB[p][2]);
      WIN3D.graphics.beginShape(QUADS);
      // -Y, not plain Y - see starfield3D.pde's own comment at its
      // matching vertex() calls for the full story: every other
      // celestial-sphere vertex write in this app (Sky3D's dome,
      // Sun3D's/Moon3D's own discs, the sun-path grid) negates its own
      // second coordinate at exactly this final hand-off, and this
      // file's billboard quads were missing that same negation - a
      // real mirror-across-the-X-Z-plane bug, not a cosmetic one,
      // caught by comparing these markers against the sun-path
      // diagram's own very recognizable shape.
      WIN3D.graphics.vertex(ax, -ay, az);
      WIN3D.graphics.vertex(bx, -by, bz);
      WIN3D.graphics.vertex(ex, -ey, ez);
      WIN3D.graphics.vertex(dx, -dy, dz);
      WIN3D.graphics.endShape();
    }

    WIN3D.graphics.popMatrix();

    WIN3D.graphics.perspective(WIN3D.cameraFieldOfView, aspect, realZNear, realZFar);
  }

  public void to_XML (XML xml) {
    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setBoolean(parent, "display", this.display);
  }

  public void from_XML (XML xml) {
    XML parent = xml.getChild(this.CLASS_STAMP);
    this.display = XML_getBoolean(parent, "display");
  }
}
