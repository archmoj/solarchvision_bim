// STEP 7 (night-sky layers, first of four) - a procedurally-generated
// decorative starfield/Milky-Way-band backdrop for the live WIN3D
// viewport, requested explicitly as the "no assets" option: no
// photographic skybox or real star catalog here (that's what the
// EXPORT.EPHEMERIS.UTC command's own Polaris/Sirius/Vega/Arcturus/
// Betelgeuse/Rigel block already provides, precisely, for anyone who
// needs real positions) - this is purely a cheap visual backdrop to
// make the night sky look populated instead of flat black, with no
// external texture file and no network fetch.
//
// DELIBERATELY SIMPLER THAN Sun3D/Moon3D's OWN MACHINERY, on purpose,
// per this step's own explicit "start simplified" direction:
// - No real astronomy at all. Each of this.starCount points gets a
//   fixed, made-up position (an internal "declination" and an "hour-
//   angle offset", in the exact same internal convention functions.pde's
//   own SunPosition() uses - see positionOf() below) generated ONCE
//   with a fixed random seed (java.util.Random, not Processing's own
//   shared random() - that one's seed can be touched by anything else
//   in the sketch that calls random(), which would make this field
//   silently reshuffle itself depending on unrelated draw order; a
//   private, separately-seeded generator keeps this field stable).
// - No PShape retained-mode cache, unlike Sky3D/Sun3D/Moon3D's own
//   domes/discs: a few hundred immediate-mode WIN3D.graphics.point()
//   calls is already cheap enough per frame that the cache-
//   invalidation bookkeeping those classes carry would be pure
//   overhead here for no measurable benefit.
// - No fitInSkyDome-style radius/distance rescaling either: point()
//   size in WIN3D.graphics (a screen-space stroke weight) doesn't
//   shrink with true perspective distance the way a textured quad's
//   apparent size would, so there's no need for Sun3D/Moon3D's own
//   "exaggerate the true physical radius, then rescale for distance"
//   trick at all - a point just needs a stroke weight once, not a
//   magnification factor.
//
// WHY A SEPARATE FAKE "DECLINATION"/"HOUR-ANGLE OFFSET" PER STAR
// RATHER THAN REAL RA/DEC: these points carry no real-world meaning
// (there's no catalog behind them to precess), so the far lighter-
// weight path is to piggyback directly on this app's own existing
// internal Declination/HourAngle convention (the exact formula
// functions.pde's SunPosition() already uses to turn
// (Latitude, Declination, HourAngle) into a 3D direction) rather than
// building a second, real-sidereal-time system purely for decoration -
// that machinery already exists, verified, in exportEphemerisStars.pde,
// for the one place (the XML export) where real star positions
// actually matter.
//
// WHY IT STILL VISIBLY ROTATES WITH THE SKY: hourAngleOffsetHours[i]
// is a FIXED per-star offset, but positionOf() below adds the live
// SHADE_HOUR_ANGLE (the same clock-driving global Sun3D/Moon3D/Sky3D
// already read every frame) to it before computing the direction - so
// the whole fixed field of points turns together as SHADE_HOUR_ANGLE
// advances, the same rigid night-sky rotation a real sky shows over
// the course of a night, without needing this file to know what time
// or date it actually is in any deeper sense than that one shared
// clock value already gives every other celestial class here.
//
// THE "MILKY WAY" BAND: roughly a third of the stars are deliberately
// NOT placed uniformly at random on the sphere - they're biased to sit
// near one fixed, arbitrary tilted great-circle-like band (bandTilt/
// bandPhase below), each with its own small random scatter off that
// band and a dimmer, denser-looking magnitude range than the general
// scatter - a cheap stand-in for the Milky Way's own band of countless
// faint, individually-unresolved stars, with no attempt at the real
// galactic coordinate system (there is no real galaxy here to align
// it to).
//
// VISIBILITY: hard on/off with Sky3D.sunIsBelowHorizon() - the whole
// field is skipped outright whenever the Sun is up, the same
// simplification already chosen for how this feature's stars/planets
// layers show up, rather than any kind of twilight fade. Each
// individual point is ALSO skipped if its own current altitude would
// put it below the station's own horizon (z <= 0 in the convention
// below) - otherwise, near the horizon, stars from the far side of the
// sky would visibly poke up through the ground plane.
class Starfield3D {

  final static String CLASS_STAMP = "starfield3D";

  boolean display = true;

  final int starCount = 450;
  final float bandFraction = 0.35; // fraction of starCount placed near the band, not scattered uniformly
  final long RANDOM_SEED = 20261203L; // fixed - see this file's own header comment on why not Processing's shared random()

  boolean generated = false;
  float[] declinationDeg;      // fixed per star, this app's own internal-SunPosition-style convention (see header comment)
  float[] hourAngleOffsetHours; // fixed per star, added to the live SHADE_HOUR_ANGLE each frame
  float[] pointWeight;          // stroke weight, brighter (lower "magnitude") stars get a bigger dot
  int[] grayLevel;               // 0-255, brighter stars read closer to white

  final float bandTilt = 55.0;  // degrees - arbitrary, just needs to be a real tilt, not aligned with the equator
  final float bandPhase = 37.0; // degrees - arbitrary offset so the band isn't centered at hourAngleOffset = 0

  void ensureGenerated () {
    if (this.generated) return;
    this.generated = true;

    this.declinationDeg = new float[this.starCount];
    this.hourAngleOffsetHours = new float[this.starCount];
    this.pointWeight = new float[this.starCount];
    this.grayLevel = new int[this.starCount];

    java.util.Random rnd = new java.util.Random(this.RANDOM_SEED);
    int bandCount = (int) (this.starCount * this.bandFraction);

    for (int i = 0; i < this.starCount; i++) {
      boolean inBand = i < bandCount;

      float dec;
      float haOffsetHours;
      float magnitude; // lower = brighter, same sense as real astronomical magnitude

      if (inBand) {
        // A point running along the band's own parametrization (hAlong,
        // 0-360 degrees standing in for position along the band), plus
        // a small perpendicular scatter (bandScatterDeg) off the band's
        // own centerline - this is what gives the band some visible
        // thickness instead of being a perfect infinitesimal line.
        float hAlongDeg = rnd.nextFloat() * 360.0;
        float bandScatterDeg = ((rnd.nextFloat() * 2.0) - 1.0) * 8.0; // +/-8 degrees off the centerline
        dec = this.bandTilt * funcs.sin_ang(hAlongDeg + this.bandPhase) + bandScatterDeg;
        haOffsetHours = hAlongDeg / 15.0;
        // Band stars stand in for the Milky Way's own countless faint,
        // individually-unresolved stars - deliberately skewed dimmer
        // than the general scatter below, not brighter.
        magnitude = 3.0 + rnd.nextFloat() * 3.0;
      } else {
        // Uniform-on-sphere via the standard asin(uniform(-1,1))
        // substitution for declination (NOT a uniform declination
        // draw, which would visibly crowd points toward the poles),
        // and a uniform hour-angle-offset for the other coordinate.
        dec = funcs.asin_ang((rnd.nextFloat() * 2.0) - 1.0);
        haOffsetHours = rnd.nextFloat() * 24.0;
        // General scatter: skewed toward faint via a cubed random
        // draw, with a few genuinely bright outliers - real naked-eye
        // skies have far more faint stars than bright ones.
        magnitude = -1.0 + ((float) Math.pow(rnd.nextFloat(), 3.0)) * 7.0;
      }

      this.declinationDeg[i] = dec;
      this.hourAngleOffsetHours[i] = haOffsetHours;

      float clampedMag = constrain(magnitude, -1.0, 6.0);
      this.pointWeight[i] = map(clampedMag, -1.0, 6.0, 4.0, 1.0);
      this.grayLevel[i] = (int) map(clampedMag, -1.0, 6.0, 255, 70);
    }
  }

  // Direction cosines for star i at the current moment, in exactly the
  // sign/axis convention functions.pde's own SunPosition() uses (see
  // this file's own header comment) - {0, x, y, z}, matching that
  // function's own return shape so sun3D.pde's own Fx=-x/Fy=-y/Fz=-z
  // repackaging (computeFrame(), confirmed algebraically against
  // SunPosition()'s own formula: Fx/Fy/Fz are exactly the negated x/y/z
  // here, once altitude/azimuth's own asin/atan2 round-trip is
  // expanded back out - no need to repeat that round-trip here).
  float[] positionOf (int i, float stationLat) {
    float declination = this.declinationDeg[i];
    float hourAngle = this.hourAngleOffsetHours[i] + SHADE_HOUR_ANGLE;

    float cosDeclination = funcs.cos_ang(declination);
    float a = funcs.sin_ang(declination);
    float hourAngle15 = 15.0 * hourAngle;
    float b = cosDeclination * -funcs.cos_ang(hourAngle15);
    float x = cosDeclination * funcs.sin_ang(hourAngle15);
    float y = -(a * funcs.cos_ang(stationLat) + b * funcs.sin_ang(stationLat));
    float z = -a * funcs.sin_ang(stationLat) + b * funcs.cos_ang(stationLat);

    return new float[]{0, x, y, z};
  }

  // Found by hand, before settling on the billboard-quad approach
  // below: a plain WIN3D.graphics.point() call, even with a large
  // strokeWeight, rendered fine at a small radius (confirming point()
  // itself works here) but shrank to nothing by the time it reached
  // Sky3D's own ~50000-unit radius - P3D's screen-space stroke-width
  // emulation for point() evidently does NOT stay distance-invariant
  // out at that range in this renderer, for reasons not worth chasing
  // further given this layer's own "simplified" scope. A tiny
  // billboard quad sidesteps that entirely, reusing exactly the
  // "exaggerate the true size, then let it scale with distance" trick
  // Sun3D/Moon3D's own celestialMagnification already relies on - here
  // the quad's own world-space half-size is built directly
  // proportional to r, so its ANGULAR size (what the eye actually
  // judges) stays constant regardless of r, the same reasoning as
  // fitInSkyDome's own r *= Sky3D.radius/d rescale on those two classes.
  //
  // CALL-ORDER NOTE (the first of two, separate bugs found while
  // getting this to actually show up on screen): this must be called
  // from viewport3D.pde's own drawSceneContents() AFTER Tropo3D.draw() -
  // Tropo3D's own cloud dome sits between Sky3D's dome and the rest of
  // the scene and paints over the whole visible sky, so a star drawn
  // any earlier (right after Sky3D.draw(), the first place that seems
  // to make sense) gets silently painted over before the frame ends,
  // with no error and no hint anything was ever drawn - found by
  // bisecting drawSceneContents()'s own call order, not by anything
  // visible in this file.
  //
  // WHY A TEMPORARY, TIGHTER perspective() CALL JUST FOR THIS DRAW
  // (the second bug, found after the call-order fix above still left
  // every star invisible): this app's own 3D viewport sets an
  // intentionally enormous zFar (cameraDistance * 2e9 -
  // viewport3D.pde's own cameraClipFar), presumably as a generic
  // safety margin, not sized to this scene. Checked by hand with
  // WIN3D.graphics.screenZ() on a handful of stars: at that zFar, the
  // standard perspective depth mapping is already saturated to within
  // float32 rounding noise of its own maximum (screenZ printed
  // anywhere from about 0.9996 to just over 1.0, for r values 20x
  // apart - r itself barely moves the number once you're this deep
  // into the saturated tail) - so a star whose true depth rounds to
  // even a hair over that ceiling is clipped outright, with no
  // visible error, with roughly which stars survive effectively down
  // to rounding noise rather than true depth order. Sky3D's own dome
  // doesn't show this (it's a single large connected mesh - a GPU
  // clips a shape like that at the boundary instead of discarding the
  // whole thing the way it does for a tiny quad that's entirely past
  // the ceiling), but a small per-star billboard quad has no such
  // safety net. Rather than live with that, this draws the whole
  // field under its own temporary, much tighter zFar - plenty for
  // this decorative field's own r (nowhere near Sky3D.radius; see r's
  // own comment below) - then restores the viewport's real projection
  // immediately after, before anything else in drawSceneContents()
  // gets a turn.
  void draw () {
    if (!this.display) return;
    if (!Sky3D.sunIsBelowHorizon()) return;

    this.ensureGenerated();

    float stationLat = ((float) STATION.getLatitude());
    // The exact same "1.01 * Sky3D.radius" scale viewport3D.pde
    // already calls Sun3D's own drawPattern()/drawPath()/drawGrid()
    // with for the sun-path overlay - real units (same convention
    // cameraIsOutsideAtmosphere()'s own comment documents for
    // Sky3D.radius itself) converted to this render's own world units
    // via WIN3D.scale, exactly like drawGridSegment() does for that
    // same sun-path overlay. The old fixed 2000 (unrelated to the
    // sky's own configured size) didn't scale correctly to a project
    // with a resized Sky3D.radius - this does.
    //
    // Deliberately farther out than both Sun3D's own disc (fitInSkyDome
    // places it at exactly 1.0 * Sky3D.radius) and Moon3D's own disc
    // (fitInSkyDome backs it in further still, to 0.975 * Sky3D.radius,
    // "to avoid collision with the sun geometry" - that file's own
    // comment) - 1.01, matching the sun-path overlay's own margin past
    // the sun disc for the same reason, puts the whole starfield
    // behind both bodies, so the Moon (drawn earlier in
    // drawSceneContents(), at its own closer distance) occludes stars
    // behind it instead of them bleeding through. Checked against
    // Sky3D.minSurfaceRadius() (this dome's own worst-case, closest-
    // to-camera point - see that method's own comment) across every
    // tessellation level 0-4: 1.01 * radius stays safely inside even
    // the coarsest case (tessellation 0's own worst dip only reaches
    // down to about 1.054 * radius), so no separate per-tessellation
    // inset is needed here the way it would be at a much larger scale.
    float r = 1.01 * Sky3D.radius * WIN3D.scale;

    float aspect = 1.0 / WIN3D.view_R;
    // NOT WIN3D.cameraDistance * WIN3D.cameraClipNear (0.5, a building-
    // scale value) any more now that r itself is near Sky3D.radius's
    // own much larger scale: tried that first, with tightZFar = r*5,
    // and got the exact same symptom as this file's own original
    // depth-precision bug - screenZ() sat right at 1.0 (0.999994 to
    // 1.000006, some over the clip ceiling) for every star, nowhere
    // near the far plane in world terms. The standard perspective
    // depth mapping's precision is governed by zFar/zNear's own ratio,
    // not by how close a given point sits to zFar - with zNear pinned
    // at a tiny building-scale 0.5 and zFar forced out past r (now in
    // the hundreds of thousands), that ratio exploded back into the
    // same saturated regime the original bug came from, just reached a
    // different way. Scaling zNear with r instead - nowhere near
    // building-scale geometry is ever drawn under this temporary
    // projection, so there's no real near-field precision to protect
    // here - keeps zFar/zNear at the same healthy ~5000:1 ratio
    // regardless of r's own absolute scale.
    float tightZNear = r / 1000.0;
    float tightZFar = r * 5;
    float realZNear = WIN3D.cameraDistance * WIN3D.cameraClipNear; // the viewport's own real near plane - NOT tightZNear, which now scales with r instead (see tightZNear's own comment)
    float realZFar = WIN3D.cameraDistance * WIN3D.cameraClipFar;

    WIN3D.graphics.perspective(WIN3D.cameraFieldOfView, aspect, tightZNear, tightZFar);

    WIN3D.graphics.pushMatrix();
    WIN3D.graphics.noStroke();

    for (int i = 0; i < this.starCount; i++) {
      float[] dirR = this.positionOf(i, stationLat);
      float z_altitudeSine = dirR[3];
      if (z_altitudeSine <= 0) continue; // below this station's own horizon right now

      // Fx/Fy/Fz is the "toward the station" direction (see sun3D.pde's
      // own computeFrame(): Fx=-x, Fy=-y, Fz=-z exactly, confirmed by
      // algebra against SunPosition's own tA/tB round-trip) - this is
      // the right vector for the billboard's own facing/right/up basis
      // below, but NOT for where to place the star itself: sun3D.pde's
      // own draw() places its disc at -d*frame.F, with this exact
      // comment on why - "F is defined as the direction FROM the
      // sphere TOWARD the station, so the sphere's own center,
      // relative to the station, sits at -F". Using +Fx*r here (this
      // file's own first attempt) silently placed every star at the
      // ANTIPODE of its real sky position - still a valid point on the
      // sphere, still passing this same z_altitudeSine>0 check (the
      // check only reads dirR, never Fx/Fy/Fz), so nothing crashed or
      // looked obviously wrong, but a whole frame of "above-horizon"
      // stars ended up systematically on the far side of the sky from
      // where they belonged - confirmed by hand: a brute-force scan of
      // the entire declination/hour-angle grid, not just this file's
      // own random 450, found zero combinations landing above the
      // horizon line on screen with the old +Fx*r placement, and
      // plenty with -dirR*r (below). Px/Py/Pz (dirR's own raw x/y/z,
      // i.e. exactly -Fx/-Fy/-Fz) is the correct placement vector.
      float Px = dirR[1];
      float Py = dirR[2];
      float Pz = dirR[3];
      float Fx = -Px;
      float Fy = -Py;
      float Fz = -Pz;

      // Any vector not parallel to the direction works as a seed for
      // the right/up cross-products below; switching the seed when
      // the direction is too close to the usual (0,0,1) seed avoids
      // the degenerate near-zero-length cross product that would
      // otherwise happen for a star near that particular direction.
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

      float halfSize = this.pointWeight[i] * 0.0012 * r; // tuned by hand against a rendered screenshot - see this file's own delivery notes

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

      WIN3D.graphics.fill(this.grayLevel[i]);
      WIN3D.graphics.beginShape(QUADS);
      // -Y, not plain Y, on every vertex here - the same convention
      // every other celestial-sphere vertex write in this app already
      // follows (sky3D.pde's dome, sun3D.pde's disc, moon3D.pde's
      // disc, and the sun-path grid/line segments all negate their own
      // second coordinate at exactly this final hand-off to
      // WIN3D.graphics, never upstream in their own direction-vector
      // math). This file's own Fx/Fy/Fz/Px/Py/Pz math upstream is
      // unchanged and still correct on its own terms - missing this
      // last negation was a real bug, not a cosmetic one: without it,
      // every star here rendered as a mirror image of where it should
      // be, reflected across the X-Z plane (found by comparing against
      // AllPlanets3D's own placement next to the sun-path diagram, whose
      // very recognizable shape made a left/right mirror visible in a
      // way a scattered, symmetric-looking starfield alone never would).
      WIN3D.graphics.vertex(ax, -ay, az);
      WIN3D.graphics.vertex(bx, -by, bz);
      WIN3D.graphics.vertex(ex, -ey, ez);
      WIN3D.graphics.vertex(dx, -dy, dz);
      WIN3D.graphics.endShape();
    }

    WIN3D.graphics.popMatrix();

    // Restore the viewport's own real projection (same parameters
    // put_3DViewport() itself uses) before returning - everything
    // drawn after this in drawSceneContents() still needs the
    // viewport's real, enormous zFar, not this layer's own tighter one.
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
