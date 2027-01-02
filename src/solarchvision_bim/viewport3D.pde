class WIN3D {

  final static String CLASS_STAMP = "viewport3D";

  // scales
  float scale;
  // (top-left) corner
  int cX = pixel_W;
  int cY = pixel_A + pixel_B + 0;
  // width and height
  int dX = pixel_W;
  int dY = pixel_H;
  float view_R = float(dY) / float(dX);

  float positionX = 0;
  float positionY = 5;
  float positionZ = 55;
  float positionStep = 1.0; // step

  float rotationX = 90;
  float rotationY = 0;
  float rotationZ = -45.0;
  float rotationStep = 5.0; // step

  float zoom = 90.0; //60.0; // / (pixel_H / 300.0);

  int projectionTypeIndex = 1; // 0: Ortho 1: Perspective

  boolean update = true;
  boolean include = true;

  // Set by reviseOverlayOnly() (below) instead of revise() when the only
  // thing that actually needs to change on screen is the 2D overlay
  // (Overlay3D.draw()) - the live RectSelect marquee, mouseDragged.pde's
  // own handleWin3DDrag() comment on why it requests a redraw every
  // dragged frame, is the first caller. draw()'s own check on this flag
  // skips the expensive renderFrame() loop (a full re-render of the
  // entire scene - sky, sun, terrain, every face/polyline/solid in the
  // model) entirely for that frame, since none of that changed - only
  // this.graphics still needs re-blitting to the screen (cheap: a plain
  // image copy, not a re-render) so the previous frame's overlay gets
  // painted over before the new one is drawn on top, the same way a real
  // render's own image() call already does today. Without this, every
  // single dragged frame of a RectSelect drag forced a full scene
  // re-render just to move a 2D rectangle a few pixels - harmless on a
  // small model, but a real framerate cost on a large one, at mouse-move
  // frequency.
  boolean overlayOnlyUpdate = false;

  boolean fullPeriod_IMG = false;
  boolean record_JPG = false;
  boolean record_PNG = false;
  boolean record_TIFF = false;
  boolean record_BMP = false;
  boolean record_AUTO = false;

  float ImageScale = 1.0;

  float cameraX;
  float cameraY;
  float cameraZ;
  float cameraFieldOfView;
  float cameraDistance;

  float cameraClipNear = 0.01;
  float cameraClipFar = 2000000000.0;

  float referenceScale = 100; // it improves displaying the shaded scene!

  int currentCameraIndex = 0; // 0 = Free Viewport | etc.= Saved Viewport

  int shadingMode = SHADE.Surface_Materials; //Shade_Surface_White; // <<<<<

  int impactTypeIndex = Impact_ACTIVE;

  PGraphics graphics;

  // Rotates (x, y, z) by angleDeg around the X axis (x is unchanged).
  float[] rotateAroundX (float x, float y, float z, float angleDeg) {
    float ny = y * funcs.cos_ang(angleDeg) - z * funcs.sin_ang(angleDeg);
    float nz = y * funcs.sin_ang(angleDeg) + z * funcs.cos_ang(angleDeg);
    return new float[] { x, ny, nz };
  }

  // Rotates (x, y, z) by angleDeg around the Z axis (z is unchanged).
  float[] rotateAroundZ (float x, float y, float z, float angleDeg) {
    float nx = x * funcs.cos_ang(angleDeg) - y * funcs.sin_ang(angleDeg);
    float ny = x * funcs.sin_ang(angleDeg) + y * funcs.cos_ang(angleDeg);
    return new float[] { nx, ny, z };
  }

  float[] cameraPositionScaled () {
    return new float[] { this.cameraX / overallScale, this.cameraY / overallScale, this.cameraZ / overallScale };
  }

  float[] imageCenterRayScaled () {
    float[] ray_end = this.calculate_Click3D(0, 0);
    return new float[] { ray_end[0] / overallScale, ray_end[1] / overallScale, ray_end[2] / overallScale };
  }

  void put_3DViewport () {
    if (this.projectionTypeIndex == 1) {
      float aspect = 1.0 / this.view_R;
      float zFar = this.cameraDistance * this.cameraClipFar;
      float zNear = this.cameraDistance * this.cameraClipNear;

      this.graphics.perspective(this.cameraFieldOfView, aspect, zNear, zFar);
    } else {
      float ZOOM = this.Orthographic_ZOOM();
      this.graphics.ortho(ZOOM * this.dX * -1, ZOOM * this.dX * 1, ZOOM * this.dY * -1, ZOOM * this.dY * 1, 0.00001, 100000);
    }

    this.graphics.translate(0.5 * this.dX, 0.5 * this.dY, 0); // << IMPORTANT!
    this.graphics.translate(this.positionX * this.scale, this.positionY * this.scale, this.positionZ * this.scale);

    this.graphics.rotateX(this.rotationX * PI / 180);
    this.graphics.rotateZ(this.rotationZ * PI / 180);
  }

  float Orthographic_ZOOM () {
    float ZOOM = 0.5 * this.zoom * PI / 180;
    ZOOM *= pow(pow(this.positionX, 2) + pow(this.positionY, 2) + pow(this.positionZ, 2), 0.5);
    ZOOM /= this.referenceScale;
    return ZOOM;
  }

  void draw () {
    if (!this.update) return;

    // Whatever renders below would just be painted over by
    // drawViewport3DLayers.pde's white clearing rect this same frame - skip
    // it, and consume this.update as if a normal draw had happened.
    // WIN3D.showSolarImpactOverride is a one-shot flag draw_WIN3D_layers.
    // pde consumes within this same call, so deferring to "the next
    // frame" (by leaving this.update true) doesn't work: that next frame
    // would find the override already gone, the camera still mismatched,
    // and go ahead with a real render - painting over the overlay the
    // very frame after it appeared. Consuming this.update here instead
    // just leaves this frame's stamped overlay+white rect sitting on
    // screen untouched - the same persistence WIN3D's own rendering
    // already relies on - until an actual revise() (a real camera move, a
    // model edit, or another cycling request) asks for a redraw again.
    if (allSolarImpacts.win3DOverlay_needsClearRect()) {
      this.updated();
      return;
    }

    if (Select3D.update_BoundingBox) {
      Select3D.calculate_BoundingBox();
    }

    beginImageScale();

    // overlayOnlyUpdate's own comment (its declaration, above) covers
    // what this skips and why. Also requires ImageScale == 1 (i.e. not
    // a high-res JPG/PNG/TIFF/BMP export or full-period recording in
    // progress - beginImageScale() just above is what would have raised
    // it) and !fullPeriod_IMG: those all need a real render regardless
    // of how they got requested, so this never short-circuits one of
    // them even if something also happened to call reviseOverlayOnly()
    // in the same frame.
    boolean skipRealRender = this.overlayOnlyUpdate && this.ImageScale == 1 && !this.fullPeriod_IMG;
    this.overlayOnlyUpdate = false;

    if (skipRealRender) {
      // this.graphics already holds the last real render - nothing
      // about the scene or camera changed this frame, only the 2D
      // overlay on top of it did, so there is nothing new to draw into
      // it. The image() call just below still runs exactly as it does
      // on a real render, to paint over the previous frame's overlay
      // before Overlay3D.draw() (endImageScale(), below) draws the new
      // one on top of it.
    } else {
      int firstDay = impactDisplayDay;
      int lastDay = impactDisplayDay;
      if (this.fullPeriod_IMG) {
        this.fullPeriod_IMG = false;
        firstDay = 0;
        lastDay = STUDY.endDay;
      }

      int keep_impactDisplayDay = impactDisplayDay;
      for (impactDisplayDay = lastDay; impactDisplayDay >= firstDay; impactDisplayDay--) {
        renderFrame();
      }
      impactDisplayDay = keep_impactDisplayDay;
    }

    imageMode(CORNER);
    image(this.graphics, this.cX, this.cY, this.dX / this.ImageScale, this.dY / this.ImageScale);

    if (this.record_JPG || !this.record_AUTO) this.record_JPG = false;
    if (this.record_PNG || !this.record_AUTO) this.record_PNG = false;
    if (this.record_TIFF || !this.record_AUTO) this.record_TIFF = false;
    if (this.record_BMP || !this.record_AUTO) this.record_BMP = false;

    endImageScale();
  }

  void beginImageScale () {
    if (this.record_JPG || this.record_PNG || this.record_TIFF || this.record_BMP) this.ImageScale = 1; //2; //3;
    else this.ImageScale = 1;

    this.dX *= this.ImageScale;
    this.dY *= this.ImageScale;

    if (this.ImageScale != 1) {
      println("IMG:high-res");
      this.graphics = createGraphics(this.dX, this.dY, P3D);
    }
  }

  void endImageScale () {
    this.dX /= this.ImageScale;
    this.dY /= this.ImageScale;

    if (this.ImageScale != 1) {
      this.graphics = createGraphics(this.dX, this.dY, P3D);
      this.updated();
    } else {
      this.updated();
      Overlay3D.draw();
    }
  }

  void renderFrame () {
    this.graphics.beginDraw();

    this.scale = this.dY / this.referenceScale; // fits field of view to window's height

    this.graphics.background(233);
    this.graphics.fill(127);
    this.graphics.strokeWeight(0);

    this.graphics.pushMatrix();
    this.graphics.hint(ENABLE_DEPTH_TEST);

    this.record_last3DViewport();
    this.transform_3DViewport();
    this.put_3DViewport();

    drawSceneContents();

    this.graphics.hint(DISABLE_DEPTH_TEST);

    if (!(this.record_JPG || this.record_PNG || this.record_TIFF || this.record_BMP || this.record_AUTO)) {
      this.draw_referencePivot();
    }

    this.graphics.popMatrix();

    this.graphics.endDraw();

    // NOTE: the palette is not part of this.graphics (see drawPalette()'s
    // own comment), so a recorded/saved frame here does not include it -
    // it's only composited onto the main canvas afterward, by
    // drawViewport3DLayers.pde, which saveRecordedFrame() below doesn't
    // capture.
    if (this.record_JPG || this.record_PNG || this.record_TIFF || this.record_BMP || this.record_AUTO) {
      saveRecordedFrame();
    }
  }

  void drawSceneContents () {
    Sky3D.draw(TypeWindow.WIN3D);
    Sun3D.drawPattern(TypeWindow.WIN3D, 0, 0, 0, 1.01 * Sky3D.radius);
    Sun3D.drawPath(TypeWindow.WIN3D, 0, 0, 0, 1.01 * Sky3D.radius);
    Sun3D.drawGrid(TypeWindow.WIN3D, 0, 0, 0, 1.01 * Sky3D.radius, 0, 360);
    Sun3D.draw();
    Moon3D.draw();
    Earth3D.draw(TypeWindow.WIN3D);
    Terrain.draw(TypeWindow.WIN3D);
    Tropo3D.draw(TypeWindow.WIN3D);
    AllPlanets3D.draw();
    allFaces.draw(TypeWindow.WIN3D);
    allPolylines.draw(TypeWindow.WIN3D);
    allPoints.draw();
    allModel1Ds.draw(TypeWindow.WIN3D);
    allWindRoses.draw();
    allSections.draw(TypeWindow.WIN3D);
    allCameras.draw();
    allSolids.draw();
    allSolidImpacts.draw_lines();
    allSolidImpacts.draw_points();
    allModel2Ds.draw(TypeWindow.WIN3D);
    allWindFlows.draw(TypeWindow.WIN3D);
  }

  void saveRecordedFrame () {
    String myFile = MAKE_Filename(createStamp(1, CLASS_STAMP));

    if (this.impactTypeIndex == Impact_ACTIVE) myFile += "_RAD";
    if (this.impactTypeIndex == Impact_PASSIVE) myFile += "_EFF";
    myFile += "_" + importedObjectName;
    myFile += this.record_PNG ? ".png" : this.record_TIFF ? ".tif" : this.record_BMP ? ".bmp" : ".jpg";

    this.graphics.save(myFile);
    println("File created:" + myFile);
  }

  void draw_referencePivot () {
    this.graphics.strokeWeight(3);
    this.graphics.stroke(127, 0, 255, 127);
    this.graphics.fill(127, 0, 255, 127);

    float[] P = Select3D.getPivot();
    float x = P[0];
    float y = P[1];
    float z = P[2];

    this.graphics.pushMatrix();
    this.graphics.translate(x * this.scale, -y * this.scale, z * this.scale);
    //this.graphics.sphere(1); // <<<<<< size
    this.graphics.popMatrix();

    this.graphics.strokeWeight(0);
  }

  // --- palette overlay -----------------------------------------------------------------
  // Drawn as a flat 2D HUD straight onto the main canvas - not into
  // this.graphics, the 3D viewport's own PGraphics buffer: it's
  // conceptually just a HUD, so tying its size to the 3D projection would
  // buy nothing. drawPalette() is called directly from
  // drawViewport3DLayers.pde, after both WIN3D's own render and the
  // solar-impact overlay, so it always ends up on top of both - including
  // on frames where WIN3D.draw() itself was skipped entirely (see
  // win3DOverlay_needsClearRect()'s own comment), which is exactly when the
  // active/passive palette still needs to show over the impact overlay.

  boolean isSolarPaletteMode () {
    return (this.shadingMode == SHADE.Global_Solar) ||
           (this.shadingMode == SHADE.Vertex_Solar) ||
           (allSolarImpacts.displayImage && (allSections.SolarImpact.length > 0)) ||
           this.solarImpactOverlayShown;
  }

  float[] choosePaletteParams () {
    int type = 0;
    int direction = 1;
    float multiplier = 1;
    boolean draw_pal = false;

    if (isSolarPaletteMode()) {
      if (this.impactTypeIndex == Impact_ACTIVE) {
        type = allFaces.activeColorScaleIndex;
        direction = allFaces.activeColorScaleDirection;
        multiplier = allFaces.activeColorScaleFactor;
      }
      if (this.impactTypeIndex == Impact_PASSIVE) {
        type = allFaces.passiveColorScaleIndex;
        direction = allFaces.passiveColorScaleDirection;
        multiplier = allFaces.passiveColorScaleFactor;
      }
      multiplier = STUDY.paletteColorScaleMultiplier(multiplier);
      draw_pal = true;
    }

    if (this.shadingMode == SHADE.Vertex_Elevation) {
      type = Terrain.colorScaleIndex;
      direction = Terrain.colorScaleDirection;
      multiplier = Terrain.colorScaleFactor;
      draw_pal = true;
    }

    if (this.shadingMode == SHADE.Face_Area) {
      type = allFaces.areaColorScaleIndex;
      direction = allFaces.areaColorScaleDirection;
      multiplier = allFaces.areaColorScaleFactor;
      draw_pal = true;
    }

    if ((this.shadingMode == SHADE.Face_PhaseRatio) || (this.shadingMode == SHADE.Face_PhaseRatioOverlay)) {
      type = allFaces.phaseRatioColorScaleIndex;
      direction = allFaces.phaseRatioColorScaleDirection;
      multiplier = allFaces.phaseRatioColorScaleFactor;
      draw_pal = true;
    }

    if (this.shadingMode == SHADE.Vertex_Solid) {
      type = allSolids.colorScaleIndex;
      direction = allSolids.colorScaleDirection;
      multiplier = allSolids.colorScaleFactor;
      draw_pal = true;
    }

    return new float[] { type, direction, multiplier, draw_pal ? 1 : 0 };
  }

  void drawPalette () {
    float[] palette = choosePaletteParams();
    int PAL_type = int(palette[0]);
    int PAL_direction = int(palette[1]);
    float PAL_multiplier = palette[2];
    if (palette[3] != 1) return;

    // Centered horizontally in the viewport, a fixed margin up from its
    // bottom edge. pal_length scales with the viewport's own width so it
    // doesn't overflow a narrow WIN3D area; swatchHeight/bottomMargin/
    // txtSize are plain screen pixels, since there's no camera projection
    // involved anymore to scale them against.
    float pal_length = 0.4 * this.dX;
    float swatchHeight = 20;
    float bottomMargin = 40;
    float pal_ox = this.cX + 0.5 * this.dX - 0.5 * pal_length;
    float pal_oy = this.cY + this.dY - bottomMargin - swatchHeight;
    float txtSize = 0.6 * swatchHeight;
    float y = pal_oy + 0.5 * swatchHeight - 0.1 * txtSize;

    for (int q = 0; q < 11; q++) {
      drawPaletteSegment(q, PAL_type, PAL_direction, PAL_multiplier, pal_length, pal_ox, pal_oy, swatchHeight, y, txtSize);
    }

    drawPaletteCaption(pal_length, pal_ox, pal_oy, y, txtSize);
  }

  void drawPaletteSegment (int q, int PAL_type, int PAL_direction, float PAL_multiplier, float pal_length, float pal_ox, float pal_oy, float swatchHeight, float y, float txtSize) {
    float x1 = pal_ox + q * (pal_length / 11.0);
    float x2 = x1 + (pal_length / 11.0);
    float x = 0.5 * (x1 + x2);

    float _u = 0.2 * q - 0.5;
    if (isSolarPaletteMode()) {
      if (this.impactTypeIndex == Impact_ACTIVE) _u = 0.1 * q;
      if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.2 * q - 0.5;
    }
    // Same 0-based "_u = 0.1*q" shape as Impact_ACTIVE above (not the
    // generic -0.5..1.5 default), matching vertexU_Vertex_Area()'s own
    // direct, non-negative-sandwiched mapping (shade.pde) - see that
    // function's own comment for why. Face_PhaseRatio gets the same
    // treatment, for the same reason: vertexU_Vertex_PhaseRatio's own "_u
    // = multiplier * phaseRatio" is direct too (phaseRatio is clamped to
    // [0, 1] on write, never negative), so it should span the palette's
    // native 0..1 range the same 0-based way, not the generic -0.5..1.5
    // default meant for signed data.
    if (this.shadingMode == SHADE.Face_Area) _u = 0.1 * q;
    if ((this.shadingMode == SHADE.Face_PhaseRatio) || (this.shadingMode == SHADE.Face_PhaseRatioOverlay)) _u = 0.1 * q;
    _u = applyPalDirection(_u, PAL_direction);

    float[] COL = PAINT.getColorStyle(PAL_type, _u);

    stroke(COL[1], COL[2], COL[3], COL[0]);
    fill(COL[1], COL[2], COL[3], COL[0]);
    strokeWeight(0);

    rect(x1, pal_oy, pal_length / 11.0, swatchHeight);

    if (COL[1] + COL[2] + COL[3] > 1.75 * 255) {
      stroke(127);
      fill(127);
      strokeWeight(0);
    } else {
      stroke(255);
      fill(255);
      strokeWeight(2);
    }

    textSize(txtSize);
    textAlign(CENTER, CENTER);

    if (isSolarPaletteMode()) {
      if (this.impactTypeIndex == Impact_ACTIVE) text(nf((funcs.roundTo(0.5 * q / PAL_multiplier, 0.1)), 1, 1), x, y);
      if (this.impactTypeIndex == Impact_PASSIVE) text(nf(funcs.roundTo(2.0 * (q - 5) / PAL_multiplier, 0.1), 1, 1), x, y);
    }

    if (this.shadingMode == SHADE.Vertex_Elevation) {
      text(nf(int(funcs.roundTo(0.4 * (q - 5) / PAL_multiplier, 1)), 1), x, y);
    }

    if (this.shadingMode == SHADE.Vertex_Solid) {
      text(nf(int(funcs.roundTo(0.4 * (q - 5) / PAL_multiplier, 1)), 1), x, y);
    }

    if (this.shadingMode == SHADE.Face_Area) {
      // Inverts this swatch's own "_u = 0.1*q" against vertexU_Vertex_
      // Area's direct "_u = 0.5*multiplier*area" (shade.pde), so the
      // legend's own numbers agree with what's actually rendered - same
      // inversion trick as Face_PhaseRatio below, just a different slope.
      // Starts at 0 (q=0 -> area 0), not negative, same as Impact_ACTIVE's
      // own legend above - area is never negative, so there's nothing
      // meaningful below it.
      text(nf(funcs.roundTo(0.2 * q / PAL_multiplier, 0.01), 1, 2), x, y);
    }

    if ((this.shadingMode == SHADE.Face_PhaseRatio) || (this.shadingMode == SHADE.Face_PhaseRatioOverlay)) {
      // Inverts this swatch's own "_u = 0.1*q" against vertexU_Vertex_
      // PhaseRatio's direct "_u = multiplier * phaseRatio" (shade.pde,
      // no 0.5-centered sandwich - phaseRatio is clamped to [0, 1], never
      // negative), so the legend's own numbers agree with what's
      // actually rendered. *100 here (and the caption's own " %" suffix
      // below) turns the underlying [0, 1] ratio into an actual
      // percentage, rather than printing e.g. "0.75" next to a "%" sign
      // as if it meant 0.75%. Starts at 0% (q=0), ends at 100% (q=10),
      // not -50%..150% - same reasoning as Face_Area's own legend above.
      // Face_PhaseRatioOverlay shares this exact legend too - same
      // underlying phaseRatio value and color scale, just painted onto
      // the original, un-shrunk polygon instead (shade.pde's own
      // SHADE.Face_PhaseRatioOverlay comment).
      text(nf(funcs.roundTo(10.0 * q / PAL_multiplier, 0.1), 1, 1), x, y);
    }
  }

  void drawPaletteCaption (float pal_length, float pal_ox, float pal_oy, float y, float txtSize) {
    noStroke();
    fill(127);

    String txt = "";
    textAlign(LEFT, CENTER);

    // Solar-impact-specific (kW/m2 or %kW C/m2, plus the active/passive
    // model + date-range caption below) - gated on isSolarPaletteMode(),
    // the same predicate drawPaletteSegment() above already uses to tell
    // solar-impact palette content apart from every other shading mode's
    // own numbers, including Face_Area/Face_PhaseRatio (an area and a
    // [0, 1] ratio, neither of them a solar-impact unit).
    if (isSolarPaletteMode()) {
      if (this.impactTypeIndex == Impact_ACTIVE) text(" kW/m²", pal_ox + pal_length, y);
      if (this.impactTypeIndex == Impact_PASSIVE) text(" %kW°C/m²", pal_ox + pal_length, y);

      txt += "SOLARCHVISION ";
      if (this.impactTypeIndex == Impact_ACTIVE) txt += "active model ";
      if (this.impactTypeIndex == Impact_PASSIVE) txt += "passive model ";

      if (impactDisplayDay != 0) {
        txt += TIME.getDayText((impactDisplayDay - 1) * STUDY.dayIncrement + 286 + TIME.beginDay);
      } else {
        txt += TIME.getDayText(STUDY.startDay * STUDY.dayIncrement + 286 + TIME.beginDay) + " - ";
        txt += TIME.getDayText((STUDY.endDay - 1) * STUDY.dayIncrement + 286 + TIME.beginDay);
      }
    }

    // Non-solar modes with their own plain real-world unit - just the
    // suffix next to the swatch row, no SOLARCHVISION/date caption below
    // (that part, above, is solar-impact-specific). Vertex_Solid has no
    // entry here: vertexU_Vertex_Solid() colors by allSolidImpacts' own
    // composite metaball-style potential (every solid's distance, raised
    // to its own per-axis exponents, combined via Power and an Nth
    // root - see SolidImpacts.calculate_Impact_atXYZ_simple()), which is
    // neither a real-world length, a [0, 1] ratio nor a percentage, so no
    // unit is claimed for it.
    if (this.shadingMode == SHADE.Vertex_Elevation) text(" m", pal_ox + pal_length, y);
    if (this.shadingMode == SHADE.Face_Area) text(" m²", pal_ox + pal_length, y);
    if ((this.shadingMode == SHADE.Face_PhaseRatio) || (this.shadingMode == SHADE.Face_PhaseRatioOverlay)) text(" %", pal_ox + pal_length, y);

    textAlign(CENTER, CENTER);
    text(txt, pal_ox + 0.5 * pal_length, pal_oy - txtSize);
  }

  // --- Continuous key-hold navigation ---------------------------------
  // Processing 4's P2D/P3D (JOGL/NEWT) windowing surface, unlike v2, does
  // not forward the OS's key-repeat events while a key is held down: a
  // held key only ever produces a single keyPressed(). To get the old
  // "keep navigating until key up" behavior back, we instead track which
  // navigation key is currently held and re-run its action from draw(),
  // via processHeldKey(), for as long as it stays held, rather than
  // relying on repeat events that Processing no longer sends.
  // Delay-then-repeat, like an OS key-repeat setting, at frameRate(24):
  // ~0.25s before the first repeat, then one step every frame (~24/s).
  static final int NAV_KEY_INITIAL_DELAY_FRAMES = 6;
  static final int NAV_KEY_REPEAT_FRAMES = 1;
  boolean navKeyHeld = false;
  boolean navKeyRepeatable = false;
  boolean navKeyCoded = false;
  char navKeyChar = 0;
  int navKeyCode = 0;
  boolean navKeyShift = false;
  boolean navKeyCtrl = false;
  boolean navKeyAlt = false;
  int navKeyFrameCounter = 0;
  boolean navKeyRepeating = false;

  void keyPressed (KeyEvent e) {
    if (!this.include) return;

    boolean altDown = e.isAltDown();
    if (altDown && !(
      (key == CODED) && (
        (keyCode == UP) ||
        (keyCode == LEFT) ||
        (keyCode == DOWN) ||
        (keyCode == RIGHT)
      )
    )) return;

    boolean ctrlDown = e.isControlDown();
    if (ctrlDown && !(
      (key == ',') || (key == '.'))
    ) return;

    this.navKeyAlt = altDown;
    this.navKeyCtrl = ctrlDown;
    this.navKeyCoded = (key == CODED);
    this.navKeyChar = key;
    this.navKeyCode = keyCode;
    this.navKeyShift = e.isShiftDown();

    // Arrow keys / Shift+arrows / Alt+arrows (camera, selection, or
    // day-cycle shading nudges) always repeat while held - this.
    // navKeyCoded alone covers all three, since altDown here can only
    // ever be true alongside a coded arrow key in the first place (the
    // early-return guard above already discards every other Alt+key
    // combination before this point, so there's no "Alt+some-other-
    // coded-key" case this could be accidentally over-including).
    // Among the plain command keys, only the incremental ones repeat -
    // see isRepeatableCommandKey()'s own full list and per-group
    // comments (view rotate/pan/zoom, day-cycle shading preview via
    // Space/Backspace, Impact Day/Troposphere Time stepping via
    // d/D/t/T, ...) - this also covers Ctrl+,/Ctrl+., since ',' and '.'
    // are already repeatable below regardless of Ctrl. Everything else
    // (camera cycling, shading toggle, Delete, rebuild-trigger, snap-to-
    // look, Shift+Tab) is a discrete/one-shot/destructive action and
    // must stay single-press only, regardless of how long the key is
    // held.
    this.navKeyRepeatable = this.navKeyCoded || isRepeatableCommandKey(this.navKeyChar);

    // Deliberately NOT reduceShadingQualityForNavHold() here - see that
    // method's own comment on why it waits for processHeldKey() to
    // actually confirm a hold instead.
    this.navKeyHeld = true;
    this.navKeyFrameCounter = 0;
    this.navKeyRepeating = false;

    this.dispatchNavKey();
  }

  // A repeatable key held down re-fires its action (dispatchNavKey(), via
  // processHeldKey()) every frame once the hold is confirmed - and, while
  // the sticky shaded-viewport overlay is on, each of those re-fires is
  // itself a view_changed() call that flags a full ShadeViewport()
  // re-bake (WIN3D.shadingNeedsRebuild - see its own comment). Dropping
  // shadingQuality keeps that per-frame re-bake cheap enough to actually
  // track continuous navigation instead of stalling it one full-
  // resolution bake behind every frame - keyReleased() restores the real
  // value (and triggers one final full-quality re-bake) the moment the
  // key comes back up.
  //
  // Called from processHeldKey() - once navKeyRepeating first flips true,
  // i.e. once the hold has actually crossed NAV_KEY_INITIAL_DELAY_FRAMES
  // and is confirmed as a genuine hold - rather than from keyPressed()
  // itself. A single tap-and-release (shorter than that delay) never
  // reaches this at all: dispatchNavKey() from keyPressed() alone already
  // produces exactly one ShadeViewport() re-bake, at full quality, with
  // nothing here to later "restore" on release and re-bake a second time
  // for no visual benefit - the earlier keyPressed()-driven version of
  // this reduced quality (and so forced that pointless second full-
  // quality bake on release) for every tap, not just real holds.
  //
  // Pulled out into its own no-argument method - rather than inlined
  // where it's called - purely so the actual quality math stays directly
  // unit-testable against navKeyRepeatable alone, without also needing a
  // real KeyEvent (this test suite deliberately never constructs one, see
  // solarchvision_bimTest.java's own comment) or a full processHeldKey()
  // frame-counter sequence - the same reasoning shadeViewport3D.pde's own
  // dismissShading() was split out for.
  void reduceShadingQualityForNavHold () {
    // Not repeatable (a discrete/one-shot key - camera cycling, shading
    // toggle, etc.) - never re-fires from processHeldKey() regardless of
    // how long it's held, so there's no per-frame re-bake cost to guard
    // against here. Already reduced (shadingQualityBeforeNavHold is its
    // "not currently reduced" -1 sentinel otherwise) - processHeldKey()
    // calls this every repeat frame, not just the first, so this guard
    // also just makes every call after the first a no-op.
    if (!this.navKeyRepeatable || this.shadingQualityBeforeNavHold >= 0) return;

    this.shadingQualityBeforeNavHold = this.shadingQuality;
    this.shadingQuality *= NAV_HOLD_SHADING_QUALITY_FACTOR;
  }

  boolean isRepeatableCommandKey (char cmdKey) {
    switch (cmdKey) {
      case ',':
      case '.':
      case '0':
      case '4':
      case '6':
      case '8':
      case '2':
      case '1':
      case '3':
      case '7':
      case '9':
      case '*':
      case '/':
      case '+':
      case '-':
      // Day-cycle shading step/preview (handleCommandKey()'s own ' '/
      // BACKSPACE cases - "Shade Next/Previous Hour" then "Shade
      // Viewport") - same incremental-nudge shape as the rotate/pan/zoom
      // keys just above, so it gets the same repeat-while-held treatment.
      case ' ':
      case BACKSPACE:
      // Impact day / Troposphere time stepping (handleCommandKey()'s own
      // 'd'/'D'/'t'/'T' cases - "Next/Previous Impact Day",
      // "Advance/Rewind Troposphere Time") - the same incremental-nudge
      // shape as everything else in this list.
      case 'd':
      case 'D':
      case 't':
      case 'T':
        return true;
      default:
        return false;
    }
  }

  // Called once per frame from the sketch's draw(); re-fires the held
  // key's action for as long as it remains held and is repeatable.
  void processHeldKey () {
    if (this.include && this.navKeyHeld && this.navKeyRepeatable) {
      this.navKeyFrameCounter++;
      int threshold = this.navKeyRepeating ? NAV_KEY_REPEAT_FRAMES : NAV_KEY_INITIAL_DELAY_FRAMES;
      if (this.navKeyFrameCounter >= threshold) {
        this.navKeyFrameCounter = 0;
        this.navKeyRepeating = true;
        // Only reached once the hold has actually crossed the initial
        // delay - i.e. once this is confirmed as a real hold, not a
        // single tap-and-release - so reduceShadingQualityForNavHold()'s
        // own comment on why it belongs here, not in keyPressed(), holds.
        this.reduceShadingQualityForNavHold();
        this.dispatchNavKey();
      }
    }
  }

  // Uses the global keyReleased() (no KeyEvent overload needed, matching
  // the sketch's existing keyReleased() convention) so it can be called
  // unconditionally without worrying about which handler owns the event.
  void keyReleased () {
    if (!this.navKeyHeld) return;

    boolean releasedCoded = (key == CODED);
    if (releasedCoded != this.navKeyCoded) return;

    boolean isTrackedKey = releasedCoded ? (keyCode == this.navKeyCode) : (key == this.navKeyChar);
    if (!isTrackedKey) return;

    this.navKeyHeld = false;

    if (this.shadingQualityBeforeNavHold >= 0) {
      this.shadingQuality = this.shadingQualityBeforeNavHold;
      this.shadingQualityBeforeNavHold = -1;

      // One final re-bake at full quality right away, rather than
      // leaving whatever coarse hold-quality bake was last on screen
      // sitting there until some unrelated later camera/model change
      // happens to trigger a refresh - "key up brings shading quality
      // back" should follow all the way through to what's actually
      // shown, not just the stored setting. Harmless (a plain redraw,
      // the overlay draw branch is skipped entirely) when shading isn't
      // currently on.
      view_changed();
    }
  }

  void dispatchNavKey () {
    if (this.navKeyCoded) {
      if (this.navKeyAlt) {
        handleAltArrowKeys(this.navKeyCode);
      } else if (this.navKeyShift) {
        handleShiftedArrowKeys(this.navKeyCode);
      } else {
        handleArrowKeys(this.navKeyCode);
      }
    } else if (this.navKeyCtrl) {
      handleCtrlCommandKey(this.navKeyChar);
    } else {
      handleCommandKey(this.navKeyChar, this.navKeyShift);
    }
  }

  void handleCtrlCommandKey (char cmdKey) {
    switch (cmdKey) {
      case ',':
        callAction("Nudge Closer to Selection");
        break;

      case '.':
        callAction("Nudge Away from Selection");
        break;
    }
  }

  void handleAltArrowKeys (int keyCode) {
    // RIGHT/UP and LEFT/DOWN are swapped from what their directions would
    // suggest (RIGHT -> day, not hour; UP -> hour, not day) - a
    // deliberate choice, not an oversight, so don't "fix" this back to
    // RIGHT/LEFT=hour, UP/DOWN=day without checking first.
    switch (keyCode) {
      case RIGHT:
        runScriptLine("Shade Next Day");
        this.revise();
        break;

      case LEFT:
        runScriptLine("Shade Previous Day");
        this.revise();
        break;

      case UP:
        runScriptLine("Shade Next Hour");
        this.revise();
        break;

      case DOWN:
        runScriptLine("Shade Previous Hour");
        this.revise();
        break;
    }
  }

  void handleShiftedArrowKeys (int keyCode) {
    switch (keyCode) {
      case UP:
        callAction("Increase Tool Parameter");
        break;
      case DOWN:
        callAction("Decrease Tool Parameter");
        break;
    }
  }

  void handleArrowKeys (int keyCode) {
    switch (keyCode) {
      case DOWN:
        callAction("Orbit Down Around Selection");
        break;
      case LEFT:
        callAction("Orbit Left Around Selection");
        break;
      case RIGHT:
        callAction("Orbit Right Around Selection");
        break;
      case UP:
        callAction("Orbit Up Around Selection");
        break;
    }
  }

  void handleCommandKey (char cmdKey, boolean shiftDown) {
    switch (cmdKey) {

      case 'a':
      case 'A':
        callAction("Toggle Impact Type");
        UI_caseBar.revise();
        break;

      case DELETE:
        callAction("Delete Selection");
        break;

      // '0' has always been an exact duplicate of ',' (see "Zoom In"'s
      // own comment in actions.pde) - both just run it. These two keys'
      // own physical effect is unchanged from before "Zoom In"/
      // "Zoom Out" swapped names (actions.pde) - ',' and '0' still run
      // the exact same body as always, just correctly named now.
      case ',':
      case '0':
        callAction("Zoom In");
        break;

      case '.':
        callAction("Zoom Out");
        break;

      case '5':
        // "Look at Selection" also switches to the CameraDistance tool
        // (see UI_setTo_View_LookAtSelection) - reused as-is rather than
        // as a stripped-down duplicate, on the view that "the same thing"
        // means the existing, richer action, not a new minimal one built
        // to avoid its side effect. No separate reviseViews() after: that
        // action already calls
        // UI_rollout.revise() and view_changed() (= WIN3D.revise())
        // itself, which together are exactly what reviseViews() does.
        runScriptLines(new String[]{"Look at Selection"});
        break;

      case '4':
        callAction("Turn View Left");
        break;
      case '6':
        callAction("Turn View Right");
        break;
      case '8':
        callAction("Turn View Up");
        break;
      case '2':
        callAction("Turn View Down");
        break;

      case '1':
        callAction("Pan Left");
        break;
      case '3':
        callAction("Pan Right");
        break;
      case '7':
        callAction("Pan Forward");
        break;
      case '9':
        callAction("Pan Backward");
        break;

      case '*':
        callAction("Dolly Away From Selection");
        break;
      case '/':
        callAction("Dolly Toward Selection");
        break;

      case '+':
        callAction("Narrow Field of View");
        break;
      case '-':
        callAction("Widen Field of View");
        break;

      case 'c':
        callAction("Next Camera");
        break;

      case 'C':
        callAction("Previous Camera");
        break;

      // Same action Alt+Right/Left themselves call (handleAltArrowKeys()
      // above) - not "Advance/Rewind Troposphere Time" (still callable by
      // name from the command line, actions.pde, but now just a thin
      // delegate to these same two) - so 't'/'T' step the hour exactly
      // the way Alt+Right/Left already do, not through an extra layer of
      // indirection.
      case 't':
        callAction("Shade Next Hour");
        break;
      case 'T':
        callAction("Shade Previous Hour");
        break;

      case 'd':
        callAction("Next Impact Day");
        UI_caseBar.revise();
        break;
      case 'D':
        callAction("Previous Impact Day");
        UI_caseBar.revise();
        break;

      case ENTER:
        callAction("Recalculate Solar Impact");
        break;

      case ' ':
        this.revise();
        runScriptLines(new String[]{"Shade Next Hour", "=", "Shade Viewport"});
        break;

      case BACKSPACE:
        this.revise();
        runScriptLines(new String[]{"Shade Previous Hour", "=", "Shade Viewport"});
        break;
    }
  }

  void look_3DViewport_towards_Direction (float Image_X, float Image_Y) {
    this.lookXY_3DViewport_towards_Direction(Image_X, Image_Y);
    this.lookZ_3DViewport_towards_Direction(Image_X, Image_Y);
  }

  void rotateZTowards (float xB, float yB) {
    float[] O = cameraPositionScaled();
    float[] A = imageCenterRayScaled();
    this.rotationZ += funcs.atan2_ang((yB - O[1]), (xB - O[0])) - funcs.atan2_ang((A[1] - O[1]), (A[0] - O[0]));
    this.reverseTransform_3DViewport();
  }

  void rotateXTowards (float xB, float yB, float zB) {
    float[] O = cameraPositionScaled();
    float[] A = imageCenterRayScaled();
    this.rotationX += funcs.atan2_ang((zB - O[2]), pow(pow(yB - O[1], 2) + pow(xB - O[0], 2), 0.5))
                      - funcs.atan2_ang((A[2] - O[2]), pow(pow(A[1] - O[1], 2) + pow(A[0] - O[0], 2), 0.5));
    this.reverseTransform_3DViewport();
  }

  void lookXY_3DViewport_towards_Direction (float Image_X, float Image_Y) {
    float[] P = this.calculate_Click3D(Image_X, Image_Y);
    rotateZTowards(P[0] / overallScale, P[1] / overallScale);
  }

  void lookZ_3DViewport_towards_Direction (float Image_X, float Image_Y) {
    float[] P = this.calculate_Click3D(Image_X, Image_Y);
    rotateXTowards(P[0] / overallScale, P[1] / overallScale, P[2] / overallScale);
  }

  // Key 5 / "Look at Selection". With nothing selected, Select3D.getPivot()
  // (its own comment, select3D.pde) resolves to world origin rather than
  // erroring or no-op'ing - a deliberate, useful fallback: it gives this
  // command (and the three siblings below it that share the same pivot
  // source) a sensible, repeatable target - the origin - any time there's
  // no selection to look at/orbit/dolly towards, instead of doing nothing
  // or acting on a stale pivot left over from a previous selection.
  void look_3DViewport_towards_Selection () {
    this.lookXY_3DViewport_towards_Selection();
    this.lookZ_3DViewport_towards_Selection();
  }

  void lookXY_3DViewport_towards_Selection () {
    float[] P = Select3D.getPivot();
    rotateZTowards(P[0], P[1]);
  }

  void lookZ_3DViewport_towards_Selection () {
    float[] P = Select3D.getPivot();
    rotateXTowards(P[0], P[1], P[2]);
  }

  // Scene Explorer's own row-target-direct counterpart to
  // look_3DViewport_towards_Selection() above, for the same reason
  // isolateTargets() (modify3D.pde) exists: Select3D.getPivot() reads
  // whatever Select3D.calculate_BoundingBox() last computed for
  // currentObjectCategory ALONE, but a Scene Explorer row's own target
  // list can span more than one category at once (a Group header,
  // say). Rather than re-deriving calculate_BoundingBox()'s own
  // per-category position math a second time (a camera's corner, a
  // section's world-space center, a solid's raw position, vertex
  // positions for Face/Polyline/Model1D/Model2D - each its own small
  // bit of real geometry, already correct and already tested), this
  // calls calculate_BoundingBox() once PER CATEGORY PRESENT in
  // targets, with currentObjectCategory and that one category's own
  // Select3D selection array temporarily pointed at just that
  // category's own ids from targets, and merges every resulting
  // corner into one combined min/max box - reusing the exact same
  // math instead of a second, independent copy of it.
  // currentObjectCategory and every one of Select3D's own per-category
  // selection arrays are snapshotted first and restored right after
  // the loop, so this never leaves any lasting trace of its own
  // temporary category-switching, even though the real click handler
  // (uiRollout.pde) also calls selectSceneExplorerTargets() around the
  // same click, which would overwrite them back to the row's own
  // intended selection anyway.
  //
  // Deliberately uses the merged box's own geometric center as the
  // look-at point, rather than routing through Select3D.getPivot()
  // (which would also apply pivotAlignmentX/Y/Z - a user preference for
  // which corner of a SINGLE selection's bounding box the modify-gizmo
  // pivots around, not something "look at this named set of entities"
  // has any business reading) - mutating Select3D.BoundingBox itself to
  // reuse getPivot() would also risk a visible one-frame flicker of the
  // modify-gizmo overlay (which reads it every draw), which computing
  // the center independently here avoids entirely.
  void look_3DViewport_towards_Targets (ArrayList<ExtraParamsSelectionTarget> targets) {

    HashMap<String, IntList> byCategory = new HashMap<String, IntList>();
    for (ExtraParamsSelectionTarget t : targets) {
      if (!byCategory.containsKey(t.category)) byCategory.put(t.category, new IntList());
      byCategory.get(t.category).append(t.index);
    }

    if (byCategory.size() == 0) return;

    int savedCategory = currentObjectCategory;
    int[] savedFaceSelection = Select3D.faceSelection;
    int[] savedPolylineSelection = Select3D.polylineSelection;
    int[] savedModel1DSelection = Select3D.model1DSelection;
    int[] savedModel2DSelection = Select3D.model2DSelection;
    int[] savedSolidSelection = Select3D.solidSelection;
    int[] savedCameraSelection = Select3D.cameraSelection;
    int[] savedSectionSelection = Select3D.sectionSelection;

    float minX = FLOAT_undefined, minY = FLOAT_undefined, minZ = FLOAT_undefined;
    float maxX = -FLOAT_undefined, maxY = -FLOAT_undefined, maxZ = -FLOAT_undefined;

    for (String category : byCategory.keySet()) {

      currentObjectCategory = extraParamsObjectTypeForCategory(category);
      setExtraParamsSelectionArrayFor(category, byCategory.get(category).array());

      Select3D.calculate_BoundingBox();

      // BoundingBox[0] is the min corner, [2] the max corner (the same
      // ratio-0/ratio-1 rows calculate_BoundingBox() itself fills in -
      // see its own tail, select3D.pde).
      float x0 = Select3D.BoundingBox[0][0], y0 = Select3D.BoundingBox[0][1], z0 = Select3D.BoundingBox[0][2];
      float x2 = Select3D.BoundingBox[2][0], y2 = Select3D.BoundingBox[2][1], z2 = Select3D.BoundingBox[2][2];

      if (minX > x0) minX = x0;
      if (minY > y0) minY = y0;
      if (minZ > z0) minZ = z0;
      if (maxX < x2) maxX = x2;
      if (maxY < y2) maxY = y2;
      if (maxZ < z2) maxZ = z2;
    }

    currentObjectCategory = savedCategory;
    Select3D.faceSelection = savedFaceSelection;
    Select3D.polylineSelection = savedPolylineSelection;
    Select3D.model1DSelection = savedModel1DSelection;
    Select3D.model2DSelection = savedModel2DSelection;
    Select3D.solidSelection = savedSolidSelection;
    Select3D.cameraSelection = savedCameraSelection;
    Select3D.sectionSelection = savedSectionSelection;

    if (!is_defined(minX) || !is_defined(minY) || !is_defined(minZ) ||
        !is_defined(-maxX) || !is_defined(-maxY) || !is_defined(-maxZ)) return;

    float pivotX = 0.5 * (minX + maxX);
    float pivotY = 0.5 * (minY + maxY);
    float pivotZ = 0.5 * (minZ + maxZ);

    rotateZTowards(pivotX, pivotY);
    rotateXTowards(pivotX, pivotY, pivotZ);
  }

  void moveCameraTowards (float xO, float yO, float zO, float t) {
    float[] A = cameraPositionScaled();

    float dx = A[0] - xO;
    float dy = A[1] - yO;
    float dz = A[2] - zO;

    this.cameraX = (xO + t * dx) * overallScale;
    this.cameraY = (yO + t * dy) * overallScale;
    this.cameraZ = (zO + t * dz) * overallScale;

    this.reverseTransform_3DViewport();
    //this.positionStep *= t; // just to adjust panning better
  }

  void move_3DViewport_towards_Mouse (float t) {
    float Image_X = mouseX - (this.cX + 0.5 * this.dX);
    float Image_Y = mouseY - (this.cY + 0.5 * this.dY);
    float[] ray_end = this.calculate_Click3D(Image_X, Image_Y);
    moveCameraTowards(ray_end[0] / overallScale, ray_end[1] / overallScale, ray_end[2] / overallScale, t);
  }

  // Dolly Away/Toward Selection ('*'/'/') and the mouse-wheel dolly. See
  // look_3DViewport_towards_Selection() above for why an empty selection
  // resolving to world origin here is intentional, not a bug.
  void move_3DViewport_towards_Selection (float t) {
    float[] P = Select3D.getPivot();
    moveCameraTowards(P[0], P[1], P[2], t);
  }

  // Orbit Up/Down Around Selection (arrow keys), the mouse-drag/wheel
  // orbit, and - reused purely as an implementation shortcut to reach an
  // absolute rotationX, not because it cares about any selection -
  // UI_setTo_View_3DViewPoint()'s own Top/Front/Back/Right/Bottom/Left/
  // S.W./S.E./N.E./N.W./3D-Viewpoint presets (uiSetTo.pde). See
  // look_3DViewport_towards_Selection() above for why an empty selection
  // resolving to world origin here is intentional, not a bug - that
  // holds for the orbit commands; for the view-preset callers it simply
  // means the preset pivots around the origin instead of whatever was
  // last selected, which is a reasonable default for them too.
  void rotateZ_3DViewport_around_Selection (float t) {
    this.rotationX += t;

    float[] A = cameraPositionScaled();
    float[] P = Select3D.getPivot();

    float xB = A[0] - P[0];
    float yB = A[1] - P[1];
    float zB = A[2] - P[2];

    // rotate into the yz plane, rotate there by t, then rotate back
    float xC = xB * funcs.cos_ang(-this.rotationZ) - yB * funcs.sin_ang(-this.rotationZ);
    float yC = xB * funcs.sin_ang(-this.rotationZ) + yB * funcs.cos_ang(-this.rotationZ);
    float zC = zB;

    float xD = xC;
    float yD = yC * funcs.cos_ang(t) - zC * funcs.sin_ang(t);
    float zD = yC * funcs.sin_ang(t) + zC * funcs.cos_ang(t);

    float xE = xD * funcs.cos_ang(this.rotationZ) - yD * funcs.sin_ang(this.rotationZ);
    float yE = xD * funcs.sin_ang(this.rotationZ) + yD * funcs.cos_ang(this.rotationZ);
    float zE = zD;

    this.cameraX = (xE + P[0]) * overallScale;
    this.cameraY = (yE + P[1]) * overallScale;
    this.cameraZ = (zE + P[2]) * overallScale;

    this.reverseTransform_3DViewport();
  }

  // Orbit Left/Right Around Selection and the Z half of the same
  // Top/Front/Back/.../3D-Viewpoint preset family - see
  // rotateZ_3DViewport_around_Selection() just above for both the
  // empty-selection-resolves-to-origin rationale and the view-preset
  // reuse note; both apply here identically.
  void rotateXY_3DViewport_around_Selection (float t) {
    this.rotationZ += t;

    float[] A = cameraPositionScaled();
    float[] P = Select3D.getPivot();

    float dx = A[0] - P[0];
    float dy = A[1] - P[1];

    float xB = P[0] + dx * funcs.cos_ang(t) - dy * funcs.sin_ang(t);
    float yB = P[1] + dx * funcs.sin_ang(t) + dy * funcs.cos_ang(t);
    float zB = A[2];

    this.cameraX = xB * overallScale;
    this.cameraY = yB * overallScale;
    this.cameraZ = zB * overallScale;

    this.reverseTransform_3DViewport();
  }

  void rotateXY_3DViewport_around_LandIntersection (float t) {
    float Image_X = X_click1 - (this.cX + 0.5 * this.dX);
    float Image_Y = Y_click1 - (this.cY + 0.5 * this.dY);

    ClickRay ray = computeClickRay(Image_X, Image_Y);
    float[] ray_start = ray.start;
    float[] ray_direction = ray.direction;

    float[] RxP = Terrain.intersect(ray_start, ray_direction);
    if (RxP[0] < 0) return;

    float xO = RxP[1] / overallScale;
    float yO = RxP[2] / overallScale;

    float xA = ray_start[0];
    float yA = ray_start[1];
    float zA = ray_start[2];

    float dx = xA - xO;
    float dy = yA - yO;

    this.rotationZ += t;

    float xB = xO + dx * funcs.cos_ang(t) - dy * funcs.sin_ang(t);
    float yB = yO + dx * funcs.sin_ang(t) + dy * funcs.cos_ang(t);
    float zB = zA;

    this.cameraX = xB * overallScale;
    this.cameraY = yB * overallScale;
    this.cameraZ = zB * overallScale;

    this.reverseTransform_3DViewport();
  }


  void reverseTransform_3DViewport () { // computes positionX/Y/Z from the current camera point
    float[] r1 = rotateAroundZ(this.cameraX, this.cameraY, this.cameraZ, -this.rotationZ);
    float[] CAM1 = rotateAroundX(r1[0], r1[1], r1[2], -this.rotationX);

    this.cameraFieldOfView = this.zoom * PI / 180;
    this.cameraDistance = (0.5 * this.referenceScale) / tan(0.5 * this.cameraFieldOfView);
    float scaleFactor = tan(0.5 * this.cameraFieldOfView) / tan(0.5 * PI / 3.0);
    float CAM2_z = this.cameraDistance * scaleFactor; // CAM2_x, CAM2_y are 0 before scaling

    this.positionX = 0 - CAM1[0];
    this.positionY = -(0 - CAM1[1]);
    this.positionZ = CAM2_z - CAM1[2];
  }

  void record_last3DViewport () {
    allCameras.set_posX(this.currentCameraIndex, this.positionX);
    allCameras.set_posY(this.currentCameraIndex, this.positionY);
    allCameras.set_posZ(this.currentCameraIndex, this.positionZ);
    allCameras.set_posT(this.currentCameraIndex, this.positionStep);
    allCameras.set_rotX(this.currentCameraIndex, this.rotationX);
    allCameras.set_rotY(this.currentCameraIndex, this.rotationY);
    allCameras.set_rotZ(this.currentCameraIndex, this.rotationZ);
    allCameras.set_rotT(this.currentCameraIndex, this.rotationStep);
    allCameras.set_zoom(this.currentCameraIndex, this.zoom);
    allCameras.set_type(this.currentCameraIndex, this.projectionTypeIndex);
  }

  void apply_currentCameraIndex () {
    this.positionX = allCameras.get_posX(this.currentCameraIndex);
    this.positionY = allCameras.get_posY(this.currentCameraIndex);
    this.positionZ = allCameras.get_posZ(this.currentCameraIndex);
    this.positionStep = allCameras.get_posT(this.currentCameraIndex);
    this.rotationX = allCameras.get_rotX(this.currentCameraIndex);
    this.rotationY = allCameras.get_rotY(this.currentCameraIndex);
    this.rotationZ = allCameras.get_rotZ(this.currentCameraIndex);
    this.rotationStep = allCameras.get_rotT(this.currentCameraIndex);
    this.zoom       = allCameras.get_zoom(this.currentCameraIndex);
    this.projectionTypeIndex   = allCameras.get_type(this.currentCameraIndex);
  }

  void transform_3DViewport () {
    this.cameraFieldOfView = this.zoom * PI / 180;
    this.cameraDistance = (0.5 * this.referenceScale) / tan(0.5 * this.cameraFieldOfView);

    float scaleFactor = tan(0.5 * this.cameraFieldOfView) / tan(0.5 * PI / 3.0);
    this.cameraX = 0;
    this.cameraY = 0;
    this.cameraZ = this.cameraDistance * scaleFactor;

    this.cameraX -= this.positionX;
    this.cameraY += this.positionY;
    this.cameraZ -= this.positionZ;

    float[] r1 = rotateAroundX(this.cameraX, this.cameraY, this.cameraZ, this.rotationX);
    float[] r2 = rotateAroundZ(r1[0], r1[1], r1[2], this.rotationZ);

    this.cameraX = r2[0];
    this.cameraY = r2[1];
    this.cameraZ = r2[2];
  }

  float[] calculate_Click3D (float Image_X, float Image_Y) {
    float PNT_x, PNT_y, PNT_z;

    if (this.projectionTypeIndex == 1) {
      PNT_z = 0.5 / tan(0.5 * PI / 3.0); // for perspective: any value the plane we need the results on!
      PNT_x = PNT_z * Image_X / ((0.5 * this.scale / tan(0.5 * this.cameraFieldOfView)) * this.referenceScale);
      PNT_y = PNT_z * -Image_Y / ((0.5 * this.scale / tan(0.5 * this.cameraFieldOfView)) * this.referenceScale);
    } else {
      float ZOOM = this.Orthographic_ZOOM();
      PNT_z = (0.5 * this.referenceScale) / tan(0.5 * PI / 3.0); // for orthographic: should be this.
      PNT_x = ZOOM * Image_X / (0.5 * this.scale);
      PNT_y = ZOOM * -Image_Y / (0.5 * this.scale);
    }

    float[] r1 = rotateAroundX(PNT_x, PNT_y, PNT_z, -this.rotationX);
    float[] r2 = rotateAroundZ(r1[0], r1[1], r1[2], this.rotationZ);

    PNT_x = r2[0] + this.cameraX;
    PNT_y = r2[1] + this.cameraY;
    PNT_z = r2[2] - this.cameraZ;

    return new float[] { PNT_x, PNT_y, -PNT_z };
  }

  // Transforms an object-space point into camera space (translated,
  // rotated, but not yet projected). Exposed separately from
  // calculate_Perspective_Internally so callers can interpolate two
  // camera-space points against the near plane (z == 0) before
  // projecting - e.g. when a line segment has one end in front of the
  // camera and one end behind it.
  float[] calculate_CameraSpace_Internally (float x, float y, float z) {
    x -= this.cameraX;
    y -= this.cameraY;
    z -= this.cameraZ;

    float[] r1 = rotateAroundZ(x, y, -z, -this.rotationZ);
    float[] r2 = rotateAroundX(r1[0], r1[1], r1[2], this.rotationX);

    return new float[] { r2[0], r2[1], r2[2] };
  }

  // Projects an already camera-space point (see
  // calculate_CameraSpace_Internally) to image space. Returns undefined
  // Image_X/Image_Y and a negative Image_Z whenever z <= 0, i.e. the
  // point is behind (or exactly at) the camera plane.
  float[] calculate_Perspective_fromCameraSpace (float x, float y, float z) {
    float Image_X = FLOAT_undefined;
    float Image_Y = FLOAT_undefined;
    float Image_Z = -FLOAT_undefined; // negative so that it's automatically illuminated by draw()

    if (z > 0) {
      if (this.projectionTypeIndex == 1) {
        Image_X = (x / z) * (0.5 * this.scale / tan(0.5 * this.cameraFieldOfView)) * this.referenceScale;
        Image_Y = -(y / z) * (0.5 * this.scale / tan(0.5 * this.cameraFieldOfView)) * this.referenceScale;
        Image_Z = z;
      } else {
        float ZOOM = this.Orthographic_ZOOM();
        Image_X = (x / ZOOM) * (0.5 * this.scale);
        Image_Y = -(y / ZOOM) * (0.5 * this.scale);
        Image_Z = z;
      }
    }

    return new float[] { Image_X, Image_Y, Image_Z };
  }

  float[] calculate_Perspective_Internally (float x, float y, float z) {
    float[] cam = calculate_CameraSpace_Internally(x, y, z);
    return calculate_Perspective_fromCameraSpace(cam[0], cam[1], cam[2]);
  }


  // ---- "Dolly to Fit Selection" / "Zoom to Fit Selection" ----
  //
  // Both frame Select3D's current selection snugly in the viewport, each
  // spending a different lever to do it - matching the split this engine
  // already has between Dolly Away/Toward Selection (moves the eye) and
  // Narrow/Widen Field of View (changes the lens), just solved exactly
  // instead of stepped: "Dolly to Fit Selection" moves the eye along the
  // line to Select3D.getPivot() (same primitive as the Dolly pair,
  // moveCameraTowards()) and leaves zoom/cameraFieldOfView untouched;
  // "Zoom to Fit Selection" leaves the eye in place and changes zoom/
  // cameraFieldOfView instead (see cameraFieldOfView's own two-writer
  // note below - this command is the third, on purpose). Both call
  // look_3DViewport_towards_Selection() themselves first (same primitive
  // "Look at Selection"/key 5 drives) to aim at that same pivot before
  // fitting around it, so the fit itself is correct by construction
  // regardless of whatever rotationX/rotationZ the camera already had.
  //
  // Both do nothing at all when nothing is selected. This is NOT the
  // same decision as getPivot()'s own documented origin fallback (left
  // as-is for Look at Selection/Orbit/Dolly, which only ever need A
  // POINT - see select3D.pde): a fit needs a real, non-zero EXTENT to
  // solve for, and an empty selection's own bounding box has none, so
  // Select3D.hasSelection() is checked first, as a hard mathematical
  // precondition rather than a style preference.

  float FIT_SELECTION_MARGIN = 1.1; // shrink the target by 10% so the fit leaves a visible margin, not an exact edge-to-edge crop

  // Every selected vertex's real world-space position, not just the 8
  // corners of its bounding box (still computed here via
  // calculate_BoundingBox(), since getPivot() right after this call in
  // both callers below still needs it current): for anything with a
  // curved or non-rectangular footprint (a round mound, say) none of
  // those 8 corners is an actual point on the selected geometry, and
  // fitting against them can demand a far more extreme camera move than
  // the real geometry ever needed (see get_SelectedWorldVertices()'s own
  // header comment, select3D.pde, for the full reasoning). Every caller
  // below already just iterates whatever this returns without caring how
  // many points
  // there are, so swapping what feeds them this way needed no other
  // change at any call site.
  float[][] fitSelection_WorldPoints () {
    Select3D.calculate_BoundingBox();
    return Select3D.get_SelectedWorldVertices();
  }

  // Tightens [range[0],range[1]] with the linear inequality "a - s*b <= 0"
  // (every constraint below is first put into exactly this form): b>0
  // means the inequality fails for s too small, so it raises the lower
  // bound; b<0 means it fails for s too large, so it lowers the upper
  // bound; b==0 leaves the range alone either way (one single corner's
  // degenerate, always-true or vanishingly-rare always-false case isn't
  // worth failing the whole fit over). A plain numeric classification,
  // not a hand-derived sign table, so it stays correct regardless of
  // which physical direction a given corner's constraint turns out to
  // need.
  float[] fitSelection_TightenRange (float[] range, float a, float b) {
    if (b > 0) range[0] = max(range[0], a / b);
    else if (b < 0) range[1] = min(range[1], a / b);
    return range;
  }

  void dollyToFitSelection () {
    if (!Select3D.hasSelection()) return;
    this.look_3DViewport_towards_Selection(); // aim at the same pivot the fit below solves around - see this function's own header comment
    float[][] corners = fitSelection_WorldPoints();
    float[] pivot = Select3D.getPivot();

    if (this.projectionTypeIndex == 1) { // perspective: move the eye toward/away from pivot, FOV untouched

      // cameraFieldOfView is otherwise only refreshed from zoom inside
      // reverseTransform_3DViewport() (plus XML load); explicitly refresh
      // it here too so this solve is correct even if no other camera
      // command has run yet this session.
      this.cameraFieldOfView = this.zoom * PI / 180;

      float K = (0.5 * this.scale / tan(0.5 * this.cameraFieldOfView)) * this.referenceScale;
      float Lx = (0.5 * this.dX / K) / FIT_SELECTION_MARGIN;
      float Ly = (0.5 * this.dY / K) / FIT_SELECTION_MARGIN;

      float[] Cp = calculate_CameraSpace_Internally(pivot[0], pivot[1], pivot[2]);
      float[] range = { -1e9, 1e9 };
      boolean anyInFront = false;

      for (int i = 0; i < corners.length; i++) {
        float[] Cc = calculate_CameraSpace_Internally(corners[i][0], corners[i][1], corners[i][2]);
        if (Cc[2] > 0) anyInFront = true;

        // Along the dolly line, C_new(s) = C_old(corner) - s*C_old(pivot)
        // for any point - because moving the eye a fraction s of the way
        // from its current position to pivot rotates/translates every
        // world point by exactly that same subtraction in camera space
        // (the eye's own motion is -s*(oldEye-pivot), which is what
        // calculate_CameraSpace_Internally would itself subtract for any
        // point if the eye, not the point, had moved). s=0 is "no
        // change" (matches moveCameraTowards's own t=1-s convention);
        // s>0 moves toward pivot (dolly in), s<0 moves away (dolly out).
        //
        // Screen bound |axis(s)| <= L*z(s), split into its two linear
        // one-sided forms and rearranged into fitSelection_TightenRange's
        // "a - s*b <= 0" shape:
        //   axis(s) - L*z(s) <= 0  =>  a=Cc[axis]-L*Cc[2],  b=Cp[axis]-L*Cp[2]
        //  -axis(s) - L*z(s) <= 0  =>  a=-Cc[axis]-L*Cc[2], b=-(Cp[axis]+L*Cp[2])
        range = fitSelection_TightenRange(range, Cc[0] - Lx * Cc[2], Cp[0] - Lx * Cp[2]);
        range = fitSelection_TightenRange(range, -Cc[0] - Lx * Cc[2], -(Cp[0] + Lx * Cp[2]));
        range = fitSelection_TightenRange(range, Cc[1] - Ly * Cc[2], Cp[1] - Ly * Cp[2]);
        range = fitSelection_TightenRange(range, -Cc[1] - Ly * Cc[2], -(Cp[1] + Ly * Cp[2]));

        // Stay in front of the eye: z(s) >= epsilon, i.e. -z(s)+epsilon <= 0
        // => a = -Cc[2]+epsilon, b = -Cp[2]
        range = fitSelection_TightenRange(range, -Cc[2] + 0.001, -Cp[2]);
      }

      if (!anyInFront || range[0] > range[1] || range[1] >= 1e9 || range[1] <= -1e9) return; // degenerate - leave the camera untouched rather than guess

      float s = range[1]; // the tightest "don't overflow / stay in front" upper bound - the exact snug fit, whichever direction that turns out to be
      float t = 1 - s;
      moveCameraTowards(pivot[0], pivot[1], pivot[2], t);

    } else { // ortho: resize positionX/Y/Z's own magnitude, zoom field untouched - see this function's own header comment on why ortho's "dolly" works differently from perspective's

      float zoomRequired = fitSelection_RequiredOrthoZoom(corners);
      if (zoomRequired <= 0) return;

      float currentMag = sqrt(this.positionX*this.positionX + this.positionY*this.positionY + this.positionZ*this.positionZ);
      if (currentMag <= 0.00001) return; // no direction to scale along - leave untouched rather than guess one

      float requiredMag = zoomRequired * this.referenceScale / (0.5 * this.zoom * PI / 180);
      float ratio = requiredMag / currentMag;
      // Direct positionX/Y/Z mutation, cameraX/Y/Z left as-is: the same
      // established pattern __$PANVIEWY__ already uses (extraCommands.pde)
      // for a one-axis version of this same kind of move - it leaves
      // cameraX/Y/Z stale until the next look/orbit/dolly command
      // resyncs them via reverseTransform_3DViewport(), same as that
      // existing command already does.
      this.positionX *= ratio;
      this.positionY *= ratio;
      this.positionZ *= ratio;
      view_changed();
    }
  }

  void zoomToFitSelection () {
    if (!Select3D.hasSelection()) return;
    this.look_3DViewport_towards_Selection(); // aim at the same pivot the fit below solves around - see dollyToFitSelection()'s own header comment
    float[][] corners = fitSelection_WorldPoints();

    if (this.projectionTypeIndex == 1) { // perspective: eye fixed, solve the FOV that makes the tightest corner touch the margin

      float minK = Float.POSITIVE_INFINITY;
      boolean anyInFront = false;
      for (int i = 0; i < corners.length; i++) {
        float[] Cc = calculate_CameraSpace_Internally(corners[i][0], corners[i][1], corners[i][2]);
        if (Cc[2] <= 0) continue; // behind the eye - no FOV fits it; skip rather than let it dominate the solve
        anyInFront = true;
        if (abs(Cc[0]) > 0.00001) minK = min(minK, (0.5 * this.dX * Cc[2]) / abs(Cc[0]));
        if (abs(Cc[1]) > 0.00001) minK = min(minK, (0.5 * this.dY * Cc[2]) / abs(Cc[1]));
      }
      if (!anyInFront || minK == Float.POSITIVE_INFINITY) return;

      float K = minK / FIT_SELECTION_MARGIN;
      float tanHalfFov = (0.5 * this.scale * this.referenceScale) / K;
      float fov = 2 * atan(tanHalfFov);
      fov = constrain(fov, radians(1), radians(170)); // keep the result a usable camera, not a degenerate point/fisheye

      this.zoom = fov * 180 / PI;
      this.cameraFieldOfView = fov; // explicit - see this field's own two-writer note; this third writer must set it directly too, not rely on a reverseTransform that this command never calls
      view_changed();

    } else { // ortho: eye fixed, solve the zoom field directly

      float zoomRequired = fitSelection_RequiredOrthoZoom(corners);
      if (zoomRequired <= 0) return;
      float mag = sqrt(this.positionX*this.positionX + this.positionY*this.positionY + this.positionZ*this.positionZ);
      if (mag <= 0.00001) return;
      this.zoom = zoomRequired * this.referenceScale / (0.5 * PI / 180 * mag);
      view_changed();
    }
  }

  // Shared by both ortho branches above: the ZOOM (Orthographic_ZOOM()'s
  // own value, not the WIN3D.zoom field) that makes every corner just
  // touch the margin-shrunk viewport bounds, using the CURRENT eye and
  // rotation only - ortho's apparent size depends purely on this ZOOM
  // value (no depth divide at all, see calculate_Perspective_fromCameraSpace's
  // own ortho branch), so unlike the perspective dolly solve above this
  // needs no eye-motion term at all.
  float fitSelection_RequiredOrthoZoom (float[][] corners) {
    float needed = 0;
    for (int i = 0; i < corners.length; i++) {
      float[] Cc = calculate_CameraSpace_Internally(corners[i][0], corners[i][1], corners[i][2]);
      needed = max(needed, abs(Cc[0]) * this.scale / this.dX);
      needed = max(needed, abs(Cc[1]) * this.scale / this.dY);
    }
    if (needed <= 0) return 0; // zero-extent selection (or exactly centered on the view axis on both axes) - nothing sane to solve for
    return needed * FIT_SELECTION_MARGIN;
  }


  // Keyboard-nudge equivalent of react.pde's applyRotValue/applyScaleValue/
  // applyPosValue - same reasoning applies to the first three blocks below:
  // Rotate3D/Scale3D/Move3D.selection() already wrap their own
  // beginScene3DChange()/endScene3DChange() pair internally (see those files'
  // own comments), so no separate call here - doing so would double-record
  // one nudge as two undo steps. Edit3D.selection() below is different:
  // edit3D.pde never calls beginScene3DChange()/endScene3DChange() itself, so
  // this is the only place that edit gets recorded - standard begin/end
  // pairing, not removal.
  void incrementParameter (int direction) {
    float[] P = Select3D.getPivot();
    float x0 = P[0];
    float y0 = P[1];
    float z0 = P[2];

    if (User3D.currentTool == UITASK.Rotate) {
      float r = 5.0 * direction;
      int the_Vector = Select3D.rotationVectorIndex;
      Rotate3D.selection(x0, y0, z0, r, the_Vector);
    }

    if (User3D.currentTool == UITASK.Scale) {
      float s = pow(2.0, 0.25);
      if (direction < 0) s = 1.0 / s;

      float sx = s, sy = s, sz = s;
      int the_Vector = Select3D.scaleVectorIndex;
      if (the_Vector == 0) { sy = 1; sz = 1; }
      if (the_Vector == 1) { sz = 1; sx = 1; }
      if (the_Vector == 2) { sx = 1; sy = 1; }

      Scale3D.selection(x0, y0, z0, sx, sy, sz);
    }

    if (User3D.currentTool == UITASK.Move) {
      float d = 0.5 * direction;
      float dx = d, dy = d, dz = d;

      int the_Vector = Select3D.positionVectorIndex;
      if (the_Vector == 0) { dy = 0; dz = 0; }
      if (the_Vector == 1) { dz = 0; dx = 0; }
      if (the_Vector == 2) { dx = 0; dy = 0; }

      Move3D.selection(dx, dy, dz);
    }

    // Skew/Twist/Bend have no vector index of their own (unlike Move/
    // Scale/Rotate above) - forward (direction +1) commits the Deform
    // panel's own 3 currently-set modifier fields as-is, exactly like
    // the "Skew/Twist/Bend Selected Vertices" menu actions do; backward
    // (direction -1) commits the same fields negated (and, for Twist
    // only, in reversed application order - see twistedPoint()'s own
    // comment in modify3D.pde for why that part matters).
    if (User3D.currentTool == UITASK.Skew) {
      Modify3D.skewVertices_Selection(direction);
    }

    if (User3D.currentTool == UITASK.Twist) {
      Modify3D.twistVertices_Selection(direction);
    }

    if (User3D.currentTool == UITASK.Bend) {
      Modify3D.bendVertices_Selection(direction);
    }

    if (User3D.toolParameterModifier == 0) {
      if (User3D.currentTool >= UITASK.Seed_Material) {
        int p = direction;
        beginScene3DChange();
        Edit3D.selection(p);
        endScene3DChange();
      }
    }
  }


  public void to_XML (XML xml) {
    XML parent = xml.addChild(this.CLASS_STAMP);

    XML_setFloat(parent, "cameraX", this.cameraX);
    XML_setFloat(parent, "cameraY", this.cameraY);
    XML_setFloat(parent, "cameraZ", this.cameraZ);
    XML_setFloat(parent, "cameraFieldOfView", this.cameraFieldOfView);
    XML_setFloat(parent, "cameraDistance", this.cameraDistance);
    XML_setFloat(parent, "cameraClipNear", this.cameraClipNear);
    XML_setFloat(parent, "cameraClipFar", this.cameraClipFar);
    XML_setInt(parent, "currentCameraIndex", this.currentCameraIndex);

    XML_setFloat(parent, "referenceScale", this.referenceScale);
    XML_setFloat(parent, "positionX", this.positionX);
    XML_setFloat(parent, "positionY", this.positionY);
    XML_setFloat(parent, "positionZ", this.positionZ);
    XML_setFloat(parent, "positionStep", this.positionStep);
    XML_setFloat(parent, "rotationX", this.rotationX);
    XML_setFloat(parent, "rotationY", this.rotationY);
    XML_setFloat(parent, "rotationZ", this.rotationZ);
    XML_setFloat(parent, "rotationStep", this.rotationStep);
    XML_setFloat(parent, "zoom", this.zoom);
    XML_setInt(parent, "projectionTypeIndex", this.projectionTypeIndex);
    XML_setInt(parent, "shadingMode", this.shadingMode);

    XML_setInt(parent, "impactTypeIndex", this.impactTypeIndex);
  }

  public void from_XML (XML xml) {
    XML parent = xml.getChild(this.CLASS_STAMP);

    this.cameraX = XML_getFloat(parent, "cameraX");
    this.cameraY = XML_getFloat(parent, "cameraY");
    this.cameraZ = XML_getFloat(parent, "cameraZ");
    this.cameraFieldOfView = XML_getFloat(parent, "cameraFieldOfView");
    this.cameraDistance = XML_getFloat(parent, "cameraDistance");
    this.cameraClipNear = XML_getFloat(parent, "cameraClipNear");
    this.cameraClipFar = XML_getFloat(parent, "cameraClipFar");
    this.currentCameraIndex = XML_getInt(parent, "currentCameraIndex");

    this.referenceScale = XML_getFloat(parent, "referenceScale");
    this.positionX = XML_getFloat(parent, "positionX");
    this.positionY = XML_getFloat(parent, "positionY");
    this.positionZ = XML_getFloat(parent, "positionZ");
    this.positionStep = XML_getFloat(parent, "positionStep");
    this.rotationX = XML_getFloat(parent, "rotationX");
    this.rotationY = XML_getFloat(parent, "rotationY");
    this.rotationZ = XML_getFloat(parent, "rotationZ");
    this.rotationStep = XML_getFloat(parent, "rotationStep");

    this.zoom = XML_getFloat(parent, "zoom");
    this.projectionTypeIndex = XML_getInt(parent, "projectionTypeIndex");
    this.shadingMode = XML_getInt(parent, "shadingMode");

    this.impactTypeIndex = XML_getInt(parent, "impactTypeIndex");
  }

  void revise () {
    this.update = true;
    // A real change always wins over a pending "just repaint the
    // overlay" request, even if that request hasn't been consumed by
    // draw() yet - overlayOnlyUpdate's own comment above covers why
    // skipping the real render would be wrong once something that
    // actually needs one has also been asked for this frame.
    this.overlayOnlyUpdate = false;
  }
  // overlayOnlyUpdate's own comment (above) covers what this is for.
  // Never downgrades an already-pending real revise() into an
  // overlay-only one - only upgrades a plain "nothing changed yet" state
  // into "overlay changed, scene didn't".
  void reviseOverlayOnly () {
    if (!this.update) {
      this.overlayOnlyUpdate = true;
    }
    this.update = true;
  }
  void updated () {
    this.update = false;
  }

  float shadingQuality = 0.75f;

  // Factor shadingQuality is temporarily scaled by for as long as a
  // repeatable nav key (keyPressed()/keyReleased() below) stays held -
  // see shadingQualityBeforeNavHold's own comment for why.
  static final float NAV_HOLD_SHADING_QUALITY_FACTOR = 0.3f;

  // The real shadingQuality, saved by keyPressed() the moment a
  // repeatable nav key starts being held and restored by keyReleased()
  // when it's let go. -1 ("not currently reduced") rather than a
  // separate boolean, since shadingQuality is itself always a valid
  // positive value and can never legitimately be negative.
  float shadingQualityBeforeNavHold = -1;

  // Sticky, not one-shot: set true by ShadeViewport() once it's finished
  // baking Shade_RGBA, and left true - drawViewport3DLayers.pde redraws that
  // same image over the viewport every single frame, including through a
  // camera drag, for as long as this stays true - until dismissShading()
  // (shadeViewport3D.pde, called from the main Esc cascade in
  // solarchvision_bim.pde) explicitly turns it back off.
  boolean showShading = false;

  // Set by view_changed() (global_functions.pde - endScene3DChange() always
  // funnels into it too, so a model edit sets this the same way a camera
  // move does) whenever showShading is already true, meaning the Shade_
  // RGBA this overlay is still showing was baked from a camera/model
  // state that's now stale. drawViewport3DLayers.pde checks this once per
  // frame and, when set, re-runs ShadeViewport() right there before
  // drawing - which both refreshes Shade_RGBA and clears this flag again
  // (see its own comment) - so the sticky overlay tracks the live camera/
  // model instead of staying frozen at whatever it looked like when Esc
  // will eventually dismiss it.
  boolean shadingNeedsRebuild = false;

  // Set unconditionally by ShadeViewport() itself (the one place every
  // trigger - the sticky auto-rebuild above, the "Shade Viewport" action,
  // Space/Backspace, the SHADE.VIEWPORT command, ... - all eventually
  // call through) whenever it finishes a bake, so drawViewport3DLayers.pde
  // knows to actually paint the fresh Shade_RGBA at least once - distinct
  // from shadingNeedsRebuild (which only fires from the auto-rebuild
  // path, via view_changed()): a bake triggered directly, outside that
  // path, would otherwise leave both shadingNeedsRebuild and
  // WIN3D.update false on the very next frame, and draw_WIN3D_layers.
  // pde's own "skip a stale frame" check (its own comment) would then
  // never paint the new image at all. Consumed (cleared) by draw_WIN3D_
  // layers.pde right after it actually paints.
  boolean shadingNeedsRepaint = false;

  // One-shot: set by the day-navigation/impact-type-toggle actions
  // (D/d/Shift+Tab) to show the solar-impact overlay this one time even
  // if allSolarImpacts.win3DOverlay_cameraMatches() is false - draw_WIN3D_
  // layers.pde consumes it (resets it to false) the next time it checks,
  // regardless of whether it ends up actually showing anything.
  boolean showSolarImpactOverride = false;

  // Set each frame by drawViewport3DLayers.pde to record whether it actually
  // drew the WIN3D solar-impact overlay that frame (the one-shot override
  // above has usually already been consumed to false by the time anything
  // else would want to ask, so this is the only reliable way to know) -
  // see isSolarPaletteMode()'s own comment on why it reads this.
  boolean solarImpactOverlayShown = false;
}
