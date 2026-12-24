// MusicXML export for the "music from weather" sonification -
// sonification.pde has the underlying pitch math and design rationale;
// exportSonificationMidi.pde writes the same pitch data as a Standard
// MIDI File for playback; this file writes it again as a MusicXML
// score for real engraved sheet music in notation software (MuseScore,
// Finale, Dorico, etc.) - both built from the exact same
// sonificationGatherNormals()/sonificationColumnPitches() calls, so
// they're always two renderings of the same music, never two
// independently-computed ones. Unlike the MIDI file (one quarter note
// per column, 8 steps subdivided down to 32nd notes - fine for
// playback, but a whole year of that would print as an unreadable
// continuous run), one column here is one full 4/4 measure, so the
// notation stays legible regardless of how much the MIDI file's own
// tempo/pacing compresses it: the two files represent the same note
// sequence at two different notated speeds, not two different pieces
// of music. Every export stays in plain C major with no key signature
// and no per-export key detection (sonification.pde's own
// sonificationPitchSpelling()/SONIFICATION_STEP_LETTERS comment
// explains why) - every black key always spells as a flat.

// Duration (in the given divisions-per-quarter-note unit, MusicXML's
// own <divisions> element) each column's own note(s) get in the
// exported score - an eighth note (divisions/2) for every step of
// Absolute/Normalized/Overlaid's own 8-step melody (8 eighths fill a
// 4/4 measure exactly), a quarter note (divisions) for every step of
// Overlapped's own 4-step sweep (4 quarters fill the same 4/4 measure,
// one per beat), or one whole note (divisions*4) for a chord-like mode's
// (Chord/Chord3/Chord5 - sonificationModeIsChordLike(), sonification.pde)
// single simultaneous event, since a chord-like column has no steps of
// its own to spread across the column's own measure (sonification.pde's
// own header comment on each) - one column is one full 4/4 measure every
// mode either way. Pure - takes divisions as a parameter rather than
// reading a global, the same "unit-testable without building the real
// thing" split exportSonificationMidi.pde's own
// sonificationMelodyStepTicks() uses.
int sonificationMusicXMLNoteDuration (int mode, int divisions) {
  if (sonificationModeIsChordLike(mode)) return divisions * 4;
  if (mode == SONIFICATION_MODE_OVERLAPPED) return divisions;
  return divisions / 2;
}

// The MusicXML <type> matching sonificationMusicXMLNoteDuration()'s own
// duration - kept as its own function (rather than derived from the
// duration number) since MusicXML spells duration as a note-type name,
// not a number, and only these three values are ever produced here.
String sonificationMusicXMLNoteType (int mode) {
  if (sonificationModeIsChordLike(mode)) return "whole";
  if (mode == SONIFICATION_MODE_OVERLAPPED) return "quarter";
  return "eighth";
}

// One <note> element - pitch (sonificationPitchSpelling()/
// SONIFICATION_STEP_LETTERS, sonification.pde), duration/type (above),
// voice (1 or 2 - only Overlaid/Overlapped ever use 2, one independent
// melodic line per voice, matching how the piano-roll already draws
// those two modes as two separate lines rather than as block chords),
// and isChordNote
// (Chord mode's own 2nd/3rd simultaneous notes - MusicXML's own
// <chord/> marker means "starts at the same instant as the previous
// note", so only the chord's first note actually advances the
// measure's own time cursor). Pure string-building - no file I/O -
// same unit-testable split this feature's other export-shaping
// functions already use.
String sonificationMusicXMLNoteElement (int midiPitch, int duration, String type, int voice, boolean isChordNote) {
  int[] spelling = sonificationPitchSpelling(midiPitch);
  String step = SONIFICATION_STEP_LETTERS[spelling[0]];
  int alter = spelling[1];
  int octave = spelling[2];

  StringBuilder xml = new StringBuilder();
  xml.append("      <note>\n");
  if (isChordNote) xml.append("        <chord/>\n");
  xml.append("        <pitch>\n");
  xml.append("          <step>" + step + "</step>\n");
  if (alter != 0) xml.append("          <alter>" + alter + "</alter>\n");
  xml.append("          <octave>" + octave + "</octave>\n");
  xml.append("        </pitch>\n");
  xml.append("        <duration>" + duration + "</duration>\n");
  xml.append("        <voice>" + voice + "</voice>\n");
  xml.append("        <type>" + type + "</type>\n");
  xml.append("      </note>\n");
  return xml.toString();
}

// Copies lastSavedStudyPNG (saveImage.pde - the path "Save PNG Time
// Graph" most recently actually wrote, set by viewport2D.pde's own
// endFrame() hook) into Folder_Export under this mode's own
// sonificationExportFilenameStem() (exportSonificationMidi.pde), so the
// screenshot ends up sitting right next to that mode's own .mid/
// .musicxml under an obviously-matching name, rather than staying
// under "Save PNG Time Graph"'s own generic, counter-based name buried
// in Folder_Export/screenshots/<RunStamp>/. The original screenshot is
// left in place, not moved or renamed - "Save PNG Time Graph" is a
// general, pre-existing feature with its own established naming and
// organization, and this is a copy for this export's own purposes
// only. Returns the copy's own bare filename (no directory) - every
// one of a mode's three files (.mid/.musicxml/.png) lands in this same
// Folder_Export, so a bare name is everything a <credit-image
// source="..."> (sonificationMusicXMLCreditImage() below) needs to
// resolve it - or null if lastSavedStudyPNG is itself null (no
// screenshot has actually been saved yet this session - a caller
// building a header without first running the capture sequence, or a
// capture that silently failed) or the copy itself fails for any
// reason, so a missing or failed screenshot degrades this export to a
// plain, headerless score rather than aborting it outright.
String sonificationHeaderPngFilename (int mode, int melodyShape) {
  if (lastSavedStudyPNG == null) return null;

  String destinationPath = sonificationExportFilenameStem(mode, melodyShape) + ".png";
  try {
    java.nio.file.Files.copy(
      java.nio.file.Paths.get(lastSavedStudyPNG),
      java.nio.file.Paths.get(destinationPath),
      java.nio.file.StandardCopyOption.REPLACE_EXISTING
    );
  } catch (java.io.IOException e) {
    return null;
  }

  return new File(destinationPath).getName();
}

// Old, single-argument signature kept as a plain delegate to the
// 2-argument version above with melodyShape fixed at SONIFICATION_
// MELODY_SHAPE_MIRROR - any existing caller/test built against the
// original signature keeps compiling and keeps resolving exactly the
// same filename it always did, unchanged by this option's addition.
String sonificationHeaderPngFilename (int mode) {
  return sonificationHeaderPngFilename(mode, SONIFICATION_MELODY_SHAPE_MIRROR);
}

// Escapes the 3 characters MusicXML's own element text content can't
// carry literally (&, <, > - unlike an attribute value, a quote needs
// no escaping here) - sonificationTitle()'s own city/layer-name text is
// always plain ASCII in practice, but this is cheap insurance against a
// station name that isn't (an ampersand in a city name, say) producing
// an invalid document instead of a merely odd-looking title.
String sonificationXMLEscapeText (String text) {
  return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
}

// One <identification> block carrying two unrelated things that happen
// to share this one element: a plain, fixed composer credit (visible -
// MuseScore renders <creator type="composer"> in its own default
// composer-credit position, top-right of page 1, no custom <credit>
// positioning needed) and sonificationTitle()'s own short, plain-
// language caption (exportSonificationMidi.pde), tucked into
// <miscellaneous> instead of a <movement-title>. <movement-title> was
// this feature's own first attempt at carrying that caption, but
// MuseScore renders it too - as a large, centered page heading, right
// on top of render_sonification_video.py's own identically-worded
// caption bar below the header PNG, a visible duplicate the composer
// credit here replaces. <miscellaneous-field> carries arbitrary named
// text with no rendering of its own at all (MusicXML has no other
// element built to hold data meant for a reader of the file rather
// than a page of the score), so moving the caption there drops the
// on-page duplicate without dropping the caption itself -
// render_sonification_video.py's own extract_movement_title() reads it
// back out of here now, by that same field name, for the title bar it
// draws into the rendered video. No <rights>/acknowledgement element
// of any kind belongs here - this .musicxml is purely solarchvision_bim's
// own output, written straight from this project's own data with no
// MuseScore or FFmpeg involvement at any point in producing it (both
// only come into play later, downstream, when the video-rendering
// workflow plays this file back and encodes the result - see
// ACKNOWLEDGEMENTS.md and render_sonification_video.py's own credit
// line for where that belongs instead). MusicXML's own element order
// (score-partwise's own work?/movement-number?/movement-title?/
// identification?/defaults?/credit*/part-list/part*) puts this ahead
// of every <credit>, including sonificationMusicXMLCreditImage()'s
// own header-image one below; <creator> must come before
// <miscellaneous> within <identification> itself (identification's
// own child order). Always returns the composer credit; the caption's
// own <miscellaneous-field> is left out entirely for a null/empty
// title, the same "degrade gracefully" fallback
// sonificationMusicXMLCreditImage() below already uses for a missing
// header image.
String sonificationMusicXMLIdentification (String title) {
  String xml = "  <identification>\n"
    + "    <creator type=\"composer\">Mojtaba Samimi (solarchvision)</creator>\n";
  if (title != null && !title.isEmpty()) {
    xml += "    <miscellaneous>\n"
      + "      <miscellaneous-field name=\"solarchvision-video-title\">" + sonificationXMLEscapeText(title) + "</miscellaneous-field>\n"
      + "    </miscellaneous>\n";
  }
  xml += "  </identification>\n";
  return xml;
}

// One <credit> block placing headerImageFilename (a bare filename -
// sonificationHeaderPngFilename() below's own return value - resolved
// relative to the .musicxml file sitting right next to it in
// Folder_Export, so a bare name is all a notation program needs) atop
// the score's first page, as a plain external reference rather than
// embedded bytes - MusicXML has no element for embedding an image's
// own data inline, only <credit-image>'s "source" attribute, which
// points at a sibling file (this format's own header-image comment,
// above, explains why). default-x/default-y/width are a plain,
// workable default (top-left of the page, wide enough to read, in
// tenths of a staff space - MusicXML's own page-layout unit) for a
// title-page graphic above the first system; not tied to the image's
// own real pixel dimensions, since MusicXML doesn't carry those and a
// notation program scales to fit regardless. Returns "" (nothing
// spliced into the document) for a null/empty headerImageFilename, so
// a caller with no header image gets the exact same plain score this
// export always wrote before this parameter existed.
String sonificationMusicXMLCreditImage (String headerImageFilename) {
  if (headerImageFilename == null || headerImageFilename.isEmpty()) return "";
  return "  <credit page=\"1\">\n"
    + "    <credit-image source=\"" + headerImageFilename + "\" default-x=\"20\" default-y=\"1650\" valign=\"top\" halign=\"left\" width=\"700\"/>\n"
    + "  </credit>\n";
}

// One column's own <measure> - a chord-like mode (Chord/Chord3/Chord5 -
// sonificationModeIsChordLike(), sonification.pde) writes its own
// laneOrder.length pitches (3 for Chord/Chord3, 5 for Chord5) as one
// simultaneous whole-note chord, first note plain then the rest marked
// <chord/>; every other mode writes
// sonificationVoicesPerStep(mode) independent voices (eighth notes for
// Absolute/Normalized/Overlaid's own 8-step sweep, quarter notes for
// Overlapped's own 4-step sweep), each one sonificationColumnPitches()'s
// own per-voice slice of that mode's own sweep, with a <backup>
// resetting the measure's own time cursor back to its start between
// voice 1 and voice 2 (Overlaid/Overlapped only - every other mode has
// just the one voice, so no backup is ever written for them).
// includeAttributes is true only for the score's
// very first measure - MusicXML's own <attributes> (divisions/key/
// time/clef) persist across measures until next changed, and this
// export never changes them, so writing them once keeps the file
// smaller without changing what any reader sees. Pure - takes already-
// computed pitches/mode/measureNumber, no reading of live STUDY/LAYER
// state itself, same split sonification.pde's own functions already
// use.
String sonificationMusicXMLMeasure (int measureNumber, int[] pitches, int mode, int divisions, boolean includeAttributes) {
  int voicesPerStep = sonificationVoicesPerStep(mode);
  int stepCount = pitches.length / voicesPerStep;
  int duration = sonificationMusicXMLNoteDuration(mode, divisions);
  String type = sonificationMusicXMLNoteType(mode);

  StringBuilder xml = new StringBuilder();
  xml.append("    <measure number=\"" + measureNumber + "\">\n");

  if (includeAttributes) {
    xml.append("      <attributes>\n");
    xml.append("        <divisions>" + divisions + "</divisions>\n");
    xml.append("        <key><fifths>0</fifths></key>\n");
    xml.append("        <time><beats>4</beats><beat-type>4</beat-type></time>\n");
    xml.append("        <clef><sign>G</sign><line>2</line></clef>\n");
    xml.append("      </attributes>\n");
  }

  if (sonificationModeIsChordLike(mode)) {
    for (int lane = 0; lane < stepCount; lane++) {
      xml.append(sonificationMusicXMLNoteElement(pitches[lane], duration, type, 1, lane > 0));
    }
  } else {
    for (int voice = 0; voice < voicesPerStep; voice++) {
      if (voice > 0) {
        xml.append("      <backup>\n        <duration>" + (duration * stepCount) + "</duration>\n      </backup>\n");
      }
      for (int step = 0; step < stepCount; step++) {
        int pitch = pitches[step * voicesPerStep + voice];
        xml.append(sonificationMusicXMLNoteElement(pitch, duration, type, voice + 1, false));
      }
    }
  }

  xml.append("    </measure>\n");
  return xml.toString();
}

// Single-mode convenience overload - no header image, for any caller
// that just wants one plain .musicxml file in one format (the exact
// promise actions.pde's own comment on the combined export action
// makes about exportSonificationMidi(int)/exportSonificationMusicXML(int)
// staying usable on their own).
void exportSonificationMusicXML (int mode) {
  exportSonificationMusicXML(mode, SONIFICATION_MELODY_SHAPE_MIRROR, null);
}

// 2-argument overload kept for any caller that wants a header image but
// doesn't care about melody shape - delegates to the 3-argument version
// below with melodyShape fixed at SONIFICATION_MELODY_SHAPE_MIRROR, same
// delegation this file's/exportSonificationMidi.pde's every other
// melodyShape-added overload above already uses.
void exportSonificationMusicXML (int mode, String headerImageFilename) {
  exportSonificationMusicXML(mode, SONIFICATION_MELODY_SHAPE_MIRROR, headerImageFilename);
}

// Writes one MusicXML score (score-partwise, the same part-per-
// instrument document shape every notation program reads) to
// Folder_Export, named exactly like exportSonificationMidi()'s own
// file but with a .musicxml extension instead of .mid - same folder,
// same databaseString[currentDataSource]/STATION.getCity()/layer/mode/
// STUDY-range tag, for the exact same "two distinct exports shouldn't
// silently overwrite each other" reasoning that file's own comment
// already explains. Columns with no defined data that hour/division
// are skipped entirely, same as the MIDI export - if STUDY's current
// range has no defined columns at all, writes a single attributes-only
// empty measure instead of zero measures, so the file stays a valid
// score-partwise document (a <part> with no <measure> at all isn't)
// rather than silently producing nothing. mode selects one of
// sonification.pde's own SONIFICATION_MODE_ABSOLUTE/_NORMALIZED/
// _OVERLAID/_OVERLAPPED/_CHORD/_CHORD3/_CHORD5 - a plain parameter,
// independent of Layout 9's own
// STUDY.sonificationMode visualization toggle (viewport2D.pde), since
// "Export Sonification > Well-Tempered Variations" (actions.pde) calls
// this once per mode in the same run that also calls
// exportSonificationMidi() once per mode. headerImageFilename (a bare
// filename, expected to already sit in this same Folder_Export - see
// sonificationHeaderPngFilename() below) is spliced in as a <credit-
// image> on the score's first page (sonificationMusicXMLCreditImage()
// above) when given, or left out entirely (plain score, this export's
// original behavior) when null/empty.
void exportSonificationMusicXML (int mode, int melodyShape, String headerImageFilename) {
  isFileOperationInProgress = true;

  LAYER currentLayer = allLayers[currentLayerId];
  float[] layerRange = sonificationLayerRange(currentLayer.verticalUnitScale, currentLayer.verticalUnitOffset, currentLayer.verticalNegativePadding);
  float layerRangeLow = layerRange[0];
  float layerRangeHigh = layerRange[1];

  int divisions = 2; // duration units per quarter note - just enough resolution for an eighth note (divisions/2=1) and a whole note (divisions*4=8), the only two durations this export ever writes

  StringBuilder measures = new StringBuilder();
  int measureNumber = 0;

  for (int j = STUDY.startDay; j < STUDY.endDay; j++) {
    for (int i = 0; i < 24; i += STUDY.sonificationHourInterval) {
      float[] normals = sonificationGatherNormals(i, j, currentLayerId);

      if (is_defined(normals[STAT_N_Min])) {
        int[] pitches = sonificationColumnPitches(normals, mode, melodyShape, layerRangeLow, layerRangeHigh);
        measureNumber += 1;
        measures.append(sonificationMusicXMLMeasure(measureNumber, pitches, mode, divisions, measureNumber == 1));
      }
    }
  }

  if (measureNumber == 0) {
    measures.append(sonificationMusicXMLMeasure(1, new int[0], mode, divisions, true));
  }

  // identification (composer credit + the caption's own invisible
  // metadata field) comes before credit, which comes before part-list -
  // score-partwise's own element order (work?/movement-number?/
  // movement-title?/identification?/defaults?/credit*/part-list/part*)
  // puts both ahead of the part list, not inside or after it.
  String xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
    + "<!DOCTYPE score-partwise PUBLIC \"-//Recordare//DTD MusicXML 3.1 Partwise//EN\" \"http://www.musicxml.org/dtds/partwise.dtd\">\n"
    + "<score-partwise version=\"3.1\">\n"
    + sonificationMusicXMLIdentification(sonificationTitle(currentDataSource, TIME.year))
    + sonificationMusicXMLCreditImage(headerImageFilename)
    + "  <part-list>\n"
    + "    <score-part id=\"P1\">\n"
    + "      <part-name>Sonification</part-name>\n"
    + "    </score-part>\n"
    + "  </part-list>\n"
    + "  <part id=\"P1\">\n"
    + measures.toString()
    + "  </part>\n"
    + "</score-partwise>\n";

  // Same filename stem as exportSonificationMidi.pde's own midiFilename
  // (its own "_from<stamp>" tag included, and the same stem
  // sonificationHeaderPngFilename() below reuses for headerImageFilename
  // itself) - sonificationExportFilenameStem() (exportSonificationMidi.pde),
  // just .musicxml instead of .mid.
  String musicXMLFilename = sonificationExportFilenameStem(mode, melodyShape) + ".musicxml";

  PrintWriter musicXMLOutput = createWriter(musicXMLFilename);
  musicXMLOutput.print(xml);
  musicXMLOutput.flush();
  musicXMLOutput.close();

  // Same "\nFile created:<path>" wording every other export*.pde file
  // in this app already prints right after its own successful write.
  println("\nFile created:" + musicXMLFilename);

  isFileOperationInProgress = false;
}
