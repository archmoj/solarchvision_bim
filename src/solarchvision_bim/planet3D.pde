// STEP 8 (night-sky layers): sphere-based live markers for the five
// classical naked-eye planets (Mercury, Venus, Mars, Jupiter, Saturn).
//
// WHY A REAL SPHERE MESH, DRAWN UNDER THE VIEWPORT'S REAL PROJECTION
// (not a billboard quad under some temporarily tightened projection,
// swapped back right after): a billboard quad drawn under one
// projection matrix and a real sphere (Moon3D's own disc) drawn under
// a DIFFERENT one are not meaningfully depth-comparable via the shared
// Z-buffer - their raw NDC depth values come from two different
// mappings. Proven by hand with an earlier, since-removed decorative
// starfield layer that used exactly that billboard-quad/tightened-
// projection trick: forcing one of its stars onto the Moon's own exact
// direction, enlarged and recolored for visibility, rendered ON TOP of
// the Moon's disc despite nominally being placed farther away. A flat
// quad has no real depth variation across its own four corners to
// begin with, so under a saturated depth mapping it either all clips
// at once or none of it does - no graceful degradation. A genuine
// sphere mesh (built
// the way Moon3D's own buildSubFace loop already does) has real depth
// variation across its own surface and survives exactly the way
// Moon3D's disc already does, so THIS class copies and adapts Moon3D's
// own structure instead of Java-inheriting from it (Moon3D's
// MOON_RADIUS/EARTH_MOON_DISTANCE/CLASS_STAMP are `final static`, and
// computeFrame()/buildSubFace() hardcode Moon-specific calls with no
// override hook - true per-planet polymorphism would need Moon3D
// itself refactored first) and draws under the viewport's one real
// projection the whole time, never swapping it - the same thing that
// makes Moon3D/Sun3D already correctly depth-comparable with each
// other.
//
// SIMPLIFIED relative to Moon3D: no sky-color texture-tint baking
// (brightenTexture/mixWithSkyColor/ensureTextureBrightened and
// friends) - that whole subsystem exists because the Moon's own low-
// albedo texture needs daytime-sky-scattering context to read as the
// pale body the naked eye actually sees; these five are tiny, mostly a
// night-sky layer (see draw()'s own night-only gate below).
// displayTexture defaults on - real texture images now
// ship for all five (input/images/planets/, wired up in
// updateFolders.pde: Mercury/Mars/Jupiter/Saturn each their own real
// photo, Venus its atmosphere map rather than its radar-mapped surface
// one, since the atmosphere is the only one actually visible at
// optical wavelengths) - but with no sky-color baking on top of them,
// unlike Moon3D's own texture. No eclipse-specific
// useSkyColorForNightSide either - these five never pass in front of
// the Sun at this app's own scale, unlike the real Moon.
//
// REAL-POSITION FALLBACK (fitInSkyDome=false): same trick Moon3D/Sun3D
// already use when NOT fitting into the dome - place the body at its
// own true distance/size in real meters rather than Sky3D.radius's own
// world-building scale. Moon3D/Sun3D hardcode one constant distance
// each; a planet's distance changes night to night, so this class
// instead converts ephemerisUtcPlanetPosition's own live distanceAu
// (already computed every frame anyway, to know where to put the
// marker) into meters via ASTRONOMICAL_UNIT_METERS, and the matching
// planet's own true physical radius (also in meters, below). Either
// way the fitInSkyDome rescale (r *= Sky3D.radius/d; d = Sky3D.radius)
// preserves the real r/d ratio exactly, so apparent angular size is
// identical whether this is on or off - only the absolute world-space
// distance differs.
//
// PHASE SHADING: reuses Moon3D's own terminator/shadow technique
// (DARK_SIDE_AMBIENT/TERMINATOR_SOFTNESS, a Sun-facing grid basis so
// the terminator follows an actual mesh edge rather than slicing
// diagonally across a face), but NOT Moon3D's own Sun direction - see
// exportEphemerisPlanets.pde's own header comment on
// ephemerisUtcPlanetPosition's [8]/[9]/[10] for why a planet needs the
// Sun's direction AS SEEN FROM THE PLANET ITSELF, not the station's
// local sky position of the Sun (correct for the Moon only because
// Earth-Moon distance is negligible next to Earth-Sun distance - not
// true of a planet's own distance from the Sun next to its distance
// from Earth).
class Planet3D {

  // Per-instance, NOT static like Moon3D's own CLASS_STAMP - five
  // instances of this one class share the Planet3D.class file, but
  // each needs its own distinct XML tag (set via the constructor) or
  // all five would collide trying to read/write the same child element.
  final String CLASS_STAMP;

  final String name;
  final int planetIndex; // 0=Mercury, 1=Venus, 2=Mars, 3=Jupiter, 4=Saturn - selects which ephemerisUtc<Planet>Elements()/longitude-correction this instance uses.
  final float trueRadius; // real physical radius, meters - used directly (celestialMagnification aside) in the fitInSkyDome=false real-position fallback, and as the basis for the fitInSkyDome=true rescale either way.
  final int colorR, colorG, colorB; // flat per-planet color - shown whenever displayTexture is off (its own default - see this file's own header comment).

  // Ring system - only Saturn passes nonzero radii into the
  // constructor (see globalVariables.pde); every other instance has
  // hasRing false and these at 0. Real physical radii, meters: the
  // visible main ring system runs roughly from the C ring's own inner
  // edge (~74,658 km) out to the A ring's own outer edge (~136,775
  // km).
  final boolean hasRing;
  final float ringInnerRadius;
  final float ringOuterRadius;

  final static float ASTRONOMICAL_UNIT_METERS = 149597870700.0;

  // All five of these bodies' own TRUE angular size (even after the
  // same celestialMagnification Sun3D/Moon3D also scale by) renders as
  // sub-pixel at this app's own normal viewport scale - confirmed by
  // hand: Jupiter's own real r/d ratio comes out roughly 1/47th the
  // Moon's, nowhere near enough to survive rasterization at any
  // practical celestialMagnification setting a user would also want
  // for the Moon/Sun. A flat, constant boost on top of
  // celestialMagnification (same value for all five, not a per-planet
  // tuned table) keeps them reasonably visible while still leaving the
  // REAL relative size differences between planets, and the real
  // r/d-preserving fitInSkyDome math, otherwise untouched.
  final static float VISIBILITY_BOOST = 16.0;

  // Same two constants Moon3D uses for its own phase shading, same
  // values - a generic "how the lit/dark boundary looks," not anything
  // Moon-specific (see this file's own header comment on what IS
  // Moon-specific and left out).
  final static float DARK_SIDE_AMBIENT = 0.12; // faint floor for the unlit side - not true black, even though in practice the night-only draw() gate below means Sky3D.skyIsBlack() is usually also true whenever this is reached, which already forces the floor to 0 (see buildSubFace's own comment) - kept anyway, same as Moon3D, so this still degrades correctly if that gate is ever relaxed.
  final static float TERMINATOR_SOFTNESS = 0.15; // half-width, in dot-product units, of the lit/dark transition band - avoids a visibly faceted terminator at this sphere's own tessellation.

  float lat_step = 10; // in degrees
  float lon_step = 10; // in degrees

  boolean displaySurface = true;
  boolean displayTexture = true; // real texture images now ship for all five (input/images/planets/, wired up in updateFolders.pde) - the tidal-locking texture lock in computeFrame()/buildSubFace() and the Map/Filename/load_images() plumbing this class kept around for exactly this are now actually in use.
  boolean displayShadow = true; // real planetary phases - the one Moon3D technique this class exists specifically to reuse (see this file's own header comment); off shows the planet fully lit.
  boolean displayNightSide = true; // off hides faces in total darkness outright instead of just dimming them to DARK_SIDE_AMBIENT - same meaning as Moon3D's own flag.
  boolean illuminateDaySide = true; // same square-root lit-side boost Moon3D applies, for the same reason: flatter/brighter across the lit disk than plain Lambertian shading, not just a sharp peak at the sub-solar point.

  boolean fitInSkyDome = true;

  boolean displayRing = true; // only meaningful when hasRing - no effect on the other four instances

  String Filename; // unused until displayTexture is turned on and this is set (see this file's own header comment)
  PImage Map;

  String RingFilename; // only set (updateFolders.pde) and used when hasRing is true
  PImage RingMap;

  void load_images () {
    if (this.Filename != null) this.Map = loadImage(this.Filename);
    if (this.hasRing && this.RingFilename != null) this.RingMap = loadImage(this.RingFilename);
  }

  class FaceVertex {
    float x, y, z;
    float u, v;
    float brightness; // 0..1 - see DARK_SIDE_AMBIENT/TERMINATOR_SOFTNESS
    float facing; // dot(this point's own outward normal, frame.F) - >0 faces the station, <=0 faces away; used by shouldDrawSubFace()'s one-sided culling.
  }

  Planet3D (String classStamp, String name, int planetIndex, float trueRadius, int colorR, int colorG, int colorB, float ringInnerRadius, float ringOuterRadius) {
    this.CLASS_STAMP = classStamp;
    this.name = name;
    this.planetIndex = planetIndex;
    this.trueRadius = trueRadius;
    this.colorR = colorR;
    this.colorG = colorG;
    this.colorB = colorB;
    this.hasRing = (ringOuterRadius > ringInnerRadius) && (ringInnerRadius > 0);
    this.ringInnerRadius = ringInnerRadius;
    this.ringOuterRadius = ringOuterRadius;
  }

  // This instant's own {right_ascension, declination, altitude,
  // azimuth, distance_au, x, y, z, sunDirX, sunDirY, sunDirZ} - a
  // per-body dispatch into the EXPORT.EPHEMERIS.UTC pipeline
  // (exportEphemerisPlanets.pde; see that file's own header comment on
  // ephemerisUtcPlanetPosition for what the trailing elements are).
  float[] computeEphemeris (double planetsD, float latF, float lonF, double utcHourFrac) {
    if (this.planetIndex == 0) return ephemerisUtcPlanetPosition(ephemerisUtcMercuryElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
    if (this.planetIndex == 1) return ephemerisUtcPlanetPosition(ephemerisUtcVenusElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
    if (this.planetIndex == 2) return ephemerisUtcPlanetPosition(ephemerisUtcMarsElements(planetsD), planetsD, latF, lonF, utcHourFrac, 0.0);
    if (this.planetIndex == 3) return ephemerisUtcPlanetPosition(ephemerisUtcJupiterElements(planetsD), planetsD, latF, lonF, utcHourFrac, ephemerisUtcJupiterLongitudeCorrection(planetsD));
    return ephemerisUtcPlanetPosition(ephemerisUtcSaturnElements(planetsD), planetsD, latF, lonF, utcHourFrac, ephemerisUtcSaturnLongitudeCorrection(planetsD));
  }

  // Same (right, up) construction as moon3D.pde's own buildRightUp() -
  // copied, not shared, per this file's own header comment on why
  // (copy, don't inherit). Used only when displayTexture is on.
  float[] buildRightUp (float forwardX, float forwardY, float forwardZ, float stationLat) {
    float poleX = 0;
    float poleY = funcs.cos_ang(stationLat);
    float poleZ = funcs.sin_ang(stationLat);

    float rightX = poleY * forwardZ - poleZ * forwardY;
    float rightY = poleZ * forwardX - poleX * forwardZ;
    float rightZ = poleX * forwardY - poleY * forwardX;
    float rightLen = sqrt(rightX * rightX + rightY * rightY + rightZ * rightZ);
    if (rightLen < 0.0001) {
      rightX = 1;
      rightY = 0;
      rightZ = 0;
      rightLen = 1;
    }
    rightX /= rightLen;
    rightY /= rightLen;
    rightZ /= rightLen;

    float upX = forwardY * rightZ - forwardZ * rightY;
    float upY = forwardZ * rightX - forwardX * rightZ;
    float upZ = forwardX * rightY - forwardY * rightX;

    return new float[]{rightX, rightY, rightZ, upX, upY, upZ};
  }

  class SkyFrame {
    // distanceAu: this instant's own real Earth-planet distance, AU -
    // stashed here (rather than recomputed) since computeFrame() is
    // the one place that already calls computeEphemeris() each frame;
    // build_win3DCache()'s own r/d math (below) reads it back out.
    float distanceAu;

    // F: direction from the sphere toward the station - same meaning
    // as moon3D.pde's own Fx/Fy/Fz, built here from computeEphemeris()'s
    // own [5]/[6]/[7] (already in this app's internal apparent-sky
    // frame - see exportEphemerisPlanets.pde's own header comment) via
    // Fx = -xSunR etc, the same direction-into-F negation sun3D.pde's
    // own computeFrame() uses.
    float Fx, Fy, Fz;

    // Rup/Rright: only meaningful (and only computed) when
    // displayTexture is on.
    float Rupx, Rupy, Rupz;
    float Rrightx, Rrighty, Rrightz;

    // S: the Sun's direction AS SEEN FROM THIS PLANET, in this same
    // frame - computeEphemeris()'s own [8]/[9]/[10] (see
    // exportEphemerisPlanets.pde's own header comment on why this,
    // not the station's local Sun direction, is correct here). Only
    // computed when displayShadow is on.
    float Sx, Sy, Sz;

    // (Gright, Gup, S): the shading grid's own basis, same idea as
    // moon3D.pde's own Gright/Gup - keeps the terminator following an
    // actual mesh edge instead of cutting diagonally across a face.
    float Grightx, Grighty, Grightz;
    float Gupx, Gupy, Gupz;
  }

  SkyFrame computeFrame () {
    SkyFrame f = new SkyFrame();

    float stationLat = ((float) STATION.getLatitude());
    float stationLon = ((float) STATION.getLongitude());

    // LOCAL-CLOCK -> UTC CONVERSION: exportEphemerisPlanets.pde's own
    // functions are UTC-native, the live viewport's own clock
    // (SHADE_HOUR_ANGLE) is the station's local civil clock hour, so
    // this converts from one to the other.
    //
    // WHICH CALENDAR DATE: TIME.year/month/day is only the anchor date
    // the "Day N"/impact-day system measures from - the actual
    // currently-selected calendar day is impactDisplayDay steps away
    // from that anchor (STUDY.dayIncrement per step), exactly what
    // sync_SHADE_DATE_ANGLE() already resolves for Sun3D/Moon3D via
    // SHADE_DATE_ANGLE/SHADE_EPOCH_DAY. Using raw TIME.year/month/day
    // here instead used to leave Planet3D frozen on the anchor date
    // whenever impactDisplayDay != its baseline (e.g. after pressing
    // 'd'/'D', which only updates impactDisplayDay and calls
    // sync_SHADE_DATE_ANGLE() - it never touches TIME.year/month/day
    // itself) - stepping hours ('t'/'T') from there then advanced the
    // WRONG day's planets, which could easily look like a planet
    // stepping backward relative to where Sun/Moon (correctly on the
    // new day) put the horizon. impactDayToRealDate() is the same
    // real-date resolution sync_SHADE_DATE_ANGLE() itself uses, so this
    // keeps Planet3D on the exact date the rest of the sky is showing.
    TIME.RealDate planetsRealDate = impactDayToRealDate(impactDisplayDay);
    double utcHourFrac = ((double) SHADE_HOUR_ANGLE) - (stationLon / 15.0);
    double planetsD = ephemerisUtcPlanetsDayNumber(planetsRealDate.year, planetsRealDate.month, planetsRealDate.day, utcHourFrac);

    float[] R = this.computeEphemeris(planetsD, stationLat, stationLon, utcHourFrac);
    f.distanceAu = R[4];

    float Px = R[5];
    float Py = R[6];
    float Pz = R[7];
    f.Fx = -Px;
    f.Fy = -Py;
    f.Fz = -Pz;

    if (this.displayShadow) {
      f.Sx = R[8];
      f.Sy = R[9];
      f.Sz = R[10];

      float[] gridRightUp = buildRightUp(f.Sx, f.Sy, f.Sz, stationLat);
      f.Grightx = gridRightUp[0];
      f.Grighty = gridRightUp[1];
      f.Grightz = gridRightUp[2];
      f.Gupx = gridRightUp[3];
      f.Gupy = gridRightUp[4];
      f.Gupz = gridRightUp[5];
    }

    // Also doubles as the ring plane's own basis when hasRing &&
    // displayRing - the ring sits in the plane whose normal is Rup,
    // spanned by Rright and the third vector buildRingVertex() derives
    // from it (see that method).
    if (this.displayTexture || (this.hasRing && this.displayRing)) {
      float[] textureRightUp = buildRightUp(f.Fx, f.Fy, f.Fz, stationLat);
      f.Rrightx = textureRightUp[0];
      f.Rrighty = textureRightUp[1];
      f.Rrightz = textureRightUp[2];
      f.Rupx = textureRightUp[3];
      f.Rupy = textureRightUp[4];
      f.Rupz = textureRightUp[5];
    }

    return f;
  }

  // --- WIN3D retained-mode cache --------------------------------------------
  // Same shape as moon3D.pde's own cache - draw() is WIN3D-only
  // already, so a straight build-once-and-replay.
  PShape win3DCache = null;
  PShape win3DCache_ring = null; // only ever non-null when hasRing is true
  float win3DCache_stationLat = Float.NaN;
  int win3DCache_SHADE_DATE_ANGLE = Integer.MIN_VALUE;
  int win3DCache_SHADE_HOUR_ANGLE = Integer.MIN_VALUE;
  long win3DCache_SHADE_EPOCH_DAY = Long.MIN_VALUE;
  boolean win3DCache_displayTexture = true;
  boolean win3DCache_displayShadow = true;
  boolean win3DCache_displayNightSide = true;
  boolean win3DCache_illuminateDaySide = true;
  boolean win3DCache_fitInSkyDome = true;
  boolean win3DCache_displayRing = true;
  float win3DCache_celestialMagnification = Float.NaN;
  float win3DCache_skyRadius = Float.NaN;
  boolean win3DCache_skyIsBlack = false;

  boolean win3DCache_isValid () {
    return this.win3DCache != null &&
      this.win3DCache_stationLat                == ((float) STATION.getLatitude()) &&
      this.win3DCache_SHADE_DATE_ANGLE           == SHADE_DATE_ANGLE &&
      this.win3DCache_SHADE_HOUR_ANGLE           == SHADE_HOUR_ANGLE &&
      this.win3DCache_SHADE_EPOCH_DAY            == SHADE_EPOCH_DAY &&
      this.win3DCache_displayTexture             == this.displayTexture &&
      this.win3DCache_displayShadow              == this.displayShadow &&
      this.win3DCache_displayNightSide           == this.displayNightSide &&
      this.win3DCache_illuminateDaySide          == this.illuminateDaySide &&
      this.win3DCache_fitInSkyDome               == this.fitInSkyDome &&
      this.win3DCache_displayRing                == this.displayRing &&
      this.win3DCache_celestialMagnification     == celestialMagnification &&
      this.win3DCache_skyRadius                  == Sky3D.radius &&
      this.win3DCache_skyIsBlack                 == Sky3D.skyIsBlack();
  }

  void win3DCache_recordState () {
    this.win3DCache_stationLat                = ((float) STATION.getLatitude());
    this.win3DCache_SHADE_DATE_ANGLE           = SHADE_DATE_ANGLE;
    this.win3DCache_SHADE_HOUR_ANGLE           = SHADE_HOUR_ANGLE;
    this.win3DCache_SHADE_EPOCH_DAY            = SHADE_EPOCH_DAY;
    this.win3DCache_displayTexture             = this.displayTexture;
    this.win3DCache_displayShadow              = this.displayShadow;
    this.win3DCache_displayNightSide           = this.displayNightSide;
    this.win3DCache_illuminateDaySide          = this.illuminateDaySide;
    this.win3DCache_fitInSkyDome               = this.fitInSkyDome;
    this.win3DCache_displayRing                = this.displayRing;
    this.win3DCache_celestialMagnification     = celestialMagnification;
    this.win3DCache_skyRadius                  = Sky3D.radius;
    this.win3DCache_skyIsBlack                 = Sky3D.skyIsBlack();
  }

  PShape build_win3DCache () {
    if ((this.displayTexture && this.Map == null) || (this.hasRing && this.displayRing && this.RingMap == null)) this.load_images();

    PShape shape = createShape();
    shape.beginShape(QUADS);
    shape.noStroke();
    if (this.displayTexture && this.Map != null) {
      shape.texture(this.Map);
    }

    float ScaleX  = 1;
    float ScaleY  = 1;
    float CEN_lon = 0;
    float CEN_lat = 0;

    SkyFrame frame = computeFrame();

    float r = this.trueRadius * celestialMagnification * VISIBILITY_BOOST;
    float d = frame.distanceAu * ASTRONOMICAL_UNIT_METERS;

    if (this.fitInSkyDome) {
      // fit the planet inside the sky sphere - bring it closer and
      // resize it, same trick moon3D.pde uses (preserves the real r/d
      // ratio, i.e. true apparent angular size, exactly).
      r *= Sky3D.radius / d;
      d = Sky3D.radius;

      // Placed FARTHER than both the Sun's disc (Sky3D.radius * 1.0)
      // and the Moon's own disc (Sky3D.radius * 0.975) - matches the
      // "1.01 * Sky3D.radius" scale already used elsewhere for the
      // sun-path overlay, specifically so the Moon - drawn earlier in
      // drawSceneContents() - correctly occludes a planet passing
      // behind it.
      d *= 1.01;
      r *= 1.01;
    }

    for (float Alpha = 90; Alpha > -90; Alpha -= this.lat_step) {
      if (this.displayShadow && !this.displayNightSide && rowIsEntirelyDark(Alpha)) continue;

      for (float Beta = 180; Beta > -180; Beta -= this.lon_step) {
        FaceVertex[] subFace = buildSubFace(Alpha, Beta, r, d, CEN_lon, CEN_lat, ScaleX, ScaleY, frame);
        if (shouldDrawSubFace(subFace)) {
          cacheWriteFaceWIN3D(shape, subFace);
        }
      }
    }

    shape.endShape();

    this.win3DCache_ring = (this.hasRing && this.displayRing) ? build_win3DCache_ring(frame, r, d) : null;

    return shape;
  }

  // A flat, two-sided annulus - the ring system is thin enough at this
  // app's own scale that no real thickness or tilt-dependent shading
  // is worth modeling. Lies in the plane whose normal is Rup (the same
  // "pole" direction already built for the globe's own texture grid in
  // computeFrame() - reused here rather than derived separately, so
  // the ring and the globe's own equator line up), spanned by Rright
  // and a third vector perpendicular to both. No facing/one-sided
  // culling like shouldDrawSubFace() applies to the globe - visible
  // from above and below, same as the real rings are. Textured with
  // RingMap (radial strip image: U runs 0 at the inner edge to 1 at
  // the outer edge, V is irrelevant - see that texture's own header
  // comment in updateFolders.pde), left fully lit (tint 255) since the
  // alpha channel alone already carries the rings' own banded
  // appearance and gaps; no Sun-relative shading, unlike the globe.
  PShape build_win3DCache_ring (SkyFrame frame, float globeR, float d) {
    PShape shape = createShape();
    shape.beginShape(QUADS);
    shape.noStroke();
    shape.tint(255);
    if (this.RingMap != null) shape.texture(this.RingMap);

    // Same visual scale the globe itself just got rescaled to
    // (celestialMagnification * VISIBILITY_BOOST, and the
    // fitInSkyDome rescale if that's on) - ringInnerRadius/
    // ringOuterRadius are real meters, exactly like trueRadius.
    float scale = globeR / this.trueRadius;
    float innerR = this.ringInnerRadius * scale;
    float outerR = this.ringOuterRadius * scale;

    float exX = frame.Rrightx, exY = frame.Rrighty, exZ = frame.Rrightz;
    float eyX = frame.Rupy * exZ - frame.Rupz * exY;
    float eyY = frame.Rupz * exX - frame.Rupx * exZ;
    float eyZ = frame.Rupx * exY - frame.Rupy * exX;

    float ringStep = 10; // degrees per angular segment
    for (float theta = 0; theta < 360; theta += ringStep) {
      ringVertex(shape, innerR, theta,            exX, exY, exZ, eyX, eyY, eyZ, d, frame, 0.0);
      ringVertex(shape, outerR, theta,            exX, exY, exZ, eyX, eyY, eyZ, d, frame, 1.0);
      ringVertex(shape, outerR, theta + ringStep, exX, exY, exZ, eyX, eyY, eyZ, d, frame, 1.0);
      ringVertex(shape, innerR, theta + ringStep, exX, exY, exZ, eyX, eyY, eyZ, d, frame, 0.0);
    }

    shape.endShape();
    return shape;
  }

  void ringVertex (PShape shape, float radius, float theta,
                    float exX, float exY, float exZ, float eyX, float eyY, float eyZ,
                    float d, SkyFrame frame, float u) {
    float cx = radius * funcs.cos_ang(theta);
    float cy = radius * funcs.sin_ang(theta);

    float x = cx * exX + cy * eyX - d * frame.Fx;
    float y = cx * exY + cy * eyY - d * frame.Fy;
    float z = cx * exZ + cy * eyZ - d * frame.Fz;

    shape.vertex(
      x * overallScale * WIN3D.scale,
      -y * overallScale * WIN3D.scale,
      z * overallScale * WIN3D.scale,
      u * (this.RingMap != null ? this.RingMap.width : 1),
      0.5 * (this.RingMap != null ? this.RingMap.height : 1)
    );
  }

  void cacheWriteFaceWIN3D (PShape shape, FaceVertex[] subFace) {
    boolean textured = this.displayTexture && this.Map != null;

    for (int s = 0; s < subFace.length; s++) {
      int gray = round(255 * subFace[s].brightness);

      if (textured) {
        // White tint scaled by brightness - lets the texture's own
        // colors show through, dimmed on the unlit side, same role
        // Moon3D's own tint() plays, just without any sky-color mix.
        shape.tint(gray, gray, gray);
      } else {
        shape.fill(
          round(this.colorR * subFace[s].brightness),
          round(this.colorG * subFace[s].brightness),
          round(this.colorB * subFace[s].brightness)
        );
      }

      shape.vertex(
        subFace[s].x * overallScale * WIN3D.scale,
        -subFace[s].y * overallScale * WIN3D.scale,
        subFace[s].z * overallScale * WIN3D.scale,
        subFace[s].u * (this.Map != null ? this.Map.width : 1),
        subFace[s].v * (this.Map != null ? this.Map.height : 1)
      );
    }
  }

  void draw () {
    if (!this.displaySurface) return;
    if (!Sky3D.sunIsBelowHorizon()) return; // planets are only a night-sky layer here.

    if (!this.win3DCache_isValid()) {
      this.win3DCache = this.build_win3DCache(); // also rebuilds win3DCache_ring, when hasRing
      this.win3DCache_recordState();
    }

    WIN3D.graphics.shape(this.win3DCache);
    if (this.win3DCache_ring != null) WIN3D.graphics.shape(this.win3DCache_ring);

    WIN3D.graphics.noTint();
    WIN3D.graphics.fill(255);
  }

  // Same per-row dark-sky skip moon3D.pde uses - see that file's own
  // comment for the full derivation (a point's sunDot reduces to
  // exactly sin(Alpha) for this grid, independent of Beta, since the
  // grid basis is built from S).
  boolean rowIsEntirelyDark (float Alpha) {
    float topLitAmount = constrain((funcs.sin_ang(Alpha) + TERMINATOR_SOFTNESS) / (2 * TERMINATOR_SOFTNESS), 0, 1);
    return topLitAmount <= 0.001;
  }

  // One-sided rendering - never the far hemisphere, same as moon3D.pde.
  boolean shouldDrawSubFace (FaceVertex[] subFace) {
    float avgFacing = 0;
    for (int s = 0; s < subFace.length; s++) {
      avgFacing += subFace[s].facing;
    }
    avgFacing /= subFace.length;

    return avgFacing > 0;
  }

  FaceVertex[] buildSubFace (float Alpha, float Beta,
                                      float r, float d, float CEN_lon, float CEN_lat, float ScaleX, float ScaleY, SkyFrame frame) {
    FaceVertex[] subFace = new FaceVertex[4];

    for (int s = 0; s < 4; s++) {
      FaceVertex vtx = new FaceVertex();

      float a = Alpha;
      float b = Beta;
      if (s == 2 || s == 3) a -= this.lat_step;
      if (s == 1 || s == 2) b -= this.lon_step;

      float ux2, uy2, uz2;

      if (this.displayShadow) {
        // Grid built directly in the Sun-facing (Gright, Gup, S) basis
        // - same construction as moon3D.pde's own, just S here is the
        // Sun-as-seen-from-THIS-PLANET direction, not the station's
        // local one (see this file's own header comment).
        float gx = funcs.cos_ang(b - 90) * funcs.cos_ang(a);
        float gy = funcs.sin_ang(b - 90) * funcs.cos_ang(a);
        float gz = funcs.sin_ang(a);
        ux2 = gx * frame.Grightx + gy * frame.Gupx + gz * frame.Sx;
        uy2 = gx * frame.Grighty + gy * frame.Gupy + gz * frame.Sy;
        uz2 = gx * frame.Grightz + gy * frame.Gupz + gz * frame.Sz;
      } else {
        // No Sun-relative terminator to align a grid with when phase
        // shading itself is off - plain body-frame grid, tilted by
        // station latitude alone, same fallback moon3D.pde uses.
        float stationLat = ((float) STATION.getLatitude());
        float ta = 90 - stationLat;
        float tb = 0;

        float x0 = funcs.cos_ang(b - 90) * funcs.cos_ang(a);
        float y0 = funcs.sin_ang(b - 90) * funcs.cos_ang(a);
        float z0 = funcs.sin_ang(a);

        float x1 = x0 * funcs.cos_ang(tb) - y0 * funcs.sin_ang(tb);
        float y1 = x0 * funcs.sin_ang(tb) + y0 * funcs.cos_ang(tb);
        float z1 = z0;

        ux2 = x1;
        uy2 = z1 * funcs.sin_ang(ta) + y1 * funcs.cos_ang(ta);
        uz2 = z1 * funcs.cos_ang(ta) - y1 * funcs.sin_ang(ta);
      }

      float compForward = ux2 * frame.Fx + uy2 * frame.Fy + uz2 * frame.Fz;
      vtx.facing = compForward;

      if (this.displayTexture) {
        float compUp = ux2 * frame.Rupx + uy2 * frame.Rupy + uz2 * frame.Rupz;
        float compRight = ux2 * frame.Rrightx + uy2 * frame.Rrighty + uz2 * frame.Rrightz;

        float lat = funcs.asin_ang(constrain(compUp, -1, 1)) - CEN_lat;
        float lon = Earth3D.unwrapLon(funcs.atan2_ang(-compForward, compRight) + 90 - CEN_lon, 0);
        vtx.u = (lon / ScaleX / 360.0 + 0.5);
        vtx.v = (-lat / ScaleY / 180.0 + 0.5);
      }

      if (this.displayShadow) {
        float sunDot = ux2 * frame.Sx + uy2 * frame.Sy + uz2 * frame.Sz;
        float litAmount = constrain((sunDot + TERMINATOR_SOFTNESS) / (2 * TERMINATOR_SOFTNESS), 0, 1);

        if (this.illuminateDaySide) {
          litAmount = sqrt(litAmount);
        }

        float ambient = Sky3D.skyIsBlack() ? 0 : DARK_SIDE_AMBIENT;
        vtx.brightness = ambient + (1 - ambient) * litAmount;
      } else {
        vtx.brightness = 1;
      }

      vtx.x = r * ux2 - d * frame.Fx;
      vtx.y = r * uy2 - d * frame.Fy;
      vtx.z = r * uz2 - d * frame.Fz;

      subFace[s] = vtx;
    }

    return subFace;
  }

  public void to_XML (XML xml) {
    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setBoolean(parent, "displaySurface", this.displaySurface);
    XML_setBoolean(parent, "displayTexture", this.displayTexture);
    XML_setBoolean(parent, "displayShadow", this.displayShadow);
    XML_setBoolean(parent, "fitInSkyDome", this.fitInSkyDome);
    XML_setBoolean(parent, "displayRing", this.displayRing); // unused when hasRing is false, saved anyway for a uniform per-instance element
  }

  public void from_XML (XML xml) {
    XML child = xml.getChild(this.CLASS_STAMP);
    this.displaySurface = XML_getBoolean(child, "displaySurface");
    this.displayTexture = XML_getBoolean(child, "displayTexture");
    this.displayShadow = XML_getBoolean(child, "displayShadow");
    this.fitInSkyDome = XML_getBoolean(child, "fitInSkyDome");
    this.displayRing = XML_getBoolean(child, "displayRing");
  }
}

// Thin manager over the five Planet3D globals: one shared "Display"
// toggle for all five planets at once (per request: five separate
// Planet3D bodies, but still just the one spinner), plus persisting
// each planet's own per-instance settings
// (fitInSkyDome/displayTexture/displayShadow) as children of the same
// XML element.
class AllPlanets3D {

  final static String CLASS_STAMP = "allPlanets3D";

  boolean display = true;

  // Passed in through the constructor (see globalVariables.pde's own
  // "new AllPlanets3D(new Planet3D[]{...})" call) rather than assigned
  // as a separate statement in setup() - a test or any other code path
  // that builds a solarchvision_bim() without ever calling setup()
  // (several in test/ do exactly this) would otherwise find this null
  // and NPE the moment draw()/to_XML()/from_XML() touched it. The
  // constructor runs at field-initializer time, right where this
  // object itself is constructed, so there's no window where it's
  // missing. Safe regardless of declaration order across tabs, since
  // the five Planet3D globals it's built from are declared earlier in
  // the very same file (globalVariables.pde), and instance field
  // initializers within one file run top-to-bottom.
  final Planet3D[] all;

  AllPlanets3D (Planet3D[] all) {
    this.all = all;
  }

  void draw () {
    if (!this.display) return;
    for (int i = 0; i < this.all.length; i++) {
      this.all[i].draw();
    }
  }

  public void to_XML (XML xml) {
    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setBoolean(parent, "display", this.display);
    for (int i = 0; i < this.all.length; i++) {
      this.all[i].to_XML(parent);
    }
  }

  public void from_XML (XML xml) {
    XML parent = xml.getChild(this.CLASS_STAMP);
    this.display = XML_getBoolean(parent, "display");
    for (int i = 0; i < this.all.length; i++) {
      this.all[i].from_XML(parent);
    }
  }
}
