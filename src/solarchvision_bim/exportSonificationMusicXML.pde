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
// one per beat), or one whole note (divisions*4) for Chord's single
// simultaneous event, since a Chord column has no steps of its own to
// spread across the column's own measure (sonification.pde's own
// header comment) - one column is one full 4/4 measure every mode
// either way. Pure - takes divisions as a parameter rather than reading
// a global, the same "unit-testable without building the real thing"
// split exportSonificationMidi.pde's own sonificationMelodyStepTicks()
// uses.
int sonificationMusicXMLNoteDuration (int mode, int divisions) {
  if (mode == SONIFICATION_MODE_CHORD) return divisions * 4;
  if (mode == SONIFICATION_MODE_OVERLAPPED) return divisions;
  return divisions / 2;
}

// The MusicXML <type> matching sonificationMusicXMLNoteDuration()'s own
// duration - kept as its own function (rather than derived from the
// duration number) since MusicXML spells duration as a note-type name,
// not a number, and only these three values are ever produced here.
String sonificationMusicXMLNoteType (int mode) {
  if (mode == SONIFICATION_MODE_CHORD) return "whole";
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

// One column's own <measure> - Chord mode writes its laneOrder.length
// (3) pitches as one simultaneous whole-note chord, first note plain
// then the rest marked <chord/>; every other mode writes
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

  if (mode == SONIFICATION_MODE_CHORD) {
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
// _CHORD/_OVERLAID/_OVERLAPPED - a plain parameter, independent of Layout 9's own
// STUDY.sonificationMode visualization toggle (viewport2D.pde), since
// "Export Sonification > Well-Tempered Variations" (actions.pde) calls
// this once per mode in the same run that also calls
// exportSonificationMidi() once per mode.
void exportSonificationMusicXML (int mode) {
  isFileOperationInProgress = true;

  LAYER currentLayer = allLayers[currentLayerId];
  float[] layerRange = sonificationLayerRange(currentLayer.verticalUnitScale, currentLayer.verticalUnitOffset, currentLayer.verticalNegativePadding);
  float layerRangeLow = layerRange[0];
  float layerRangeHigh = layerRange[1];

  int divisions = 2; // duration units per quarter note - just enough resolution for an eighth note (divisions/2=1) and a whole note (divisions*4=8), the only two durations this export ever writes

  StringBuilder measures = new StringBuilder();
  int measureNumber = 0;

  for (int j = STUDY.startDay; j < STUDY.endDay; j++) {
    for (int i = 0; i < 24; i++) {
      float[] normals = sonificationGatherNormals(i, j, currentLayerId);

      if (is_defined(normals[STAT_N_Min])) {
        int[] pitches = sonificationColumnPitches(normals, mode, layerRangeLow, layerRangeHigh);
        measureNumber += 1;
        measures.append(sonificationMusicXMLMeasure(measureNumber, pitches, mode, divisions, measureNumber == 1));
      }
    }
  }

  if (measureNumber == 0) {
    measures.append(sonificationMusicXMLMeasure(1, new int[0], mode, divisions, true));
  }

  String xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
    + "<!DOCTYPE score-partwise PUBLIC \"-//Recordare//DTD MusicXML 3.1 Partwise//EN\" \"http://www.musicxml.org/dtds/partwise.dtd\">\n"
    + "<score-partwise version=\"3.1\">\n"
    + "  <part-list>\n"
    + "    <score-part id=\"P1\">\n"
    + "      <part-name>Sonification</part-name>\n"
    + "    </score-part>\n"
    + "  </part-list>\n"
    + "  <part id=\"P1\">\n"
    + measures.toString()
    + "  </part>\n"
    + "</score-partwise>\n";

  // Same filename convention as exportSonificationMidi.pde's own
  // midiFilename (its own "_from<stamp>" tag included), just .musicxml
  // instead of .mid - see that file's own comment for why every one of
  // these tags is in there.
  String firstDayStamp = sonificationFirstDayStamp(STUDY.startDay * STUDY.dayIncrement + 286 + TIME.beginDay, currentDataSource, TIME.year);
  String musicXMLFilename = Folder_Export + "/" + ProjectName + "_" + databaseString[currentDataSource] + "_" + STATION.getCity() + "_" + CurrentLayer_descriptions[Language_EN] + "_sonification_" + sonificationModeName(mode)
    + "_from_" + firstDayStamp + "_days" + STUDY.startDay + "-" + STUDY.endDay + "_step" + nf(STUDY.dayIncrement, 0, 1) + "_merged" + STUDY.daysMergedCount + ".musicxml";

  PrintWriter musicXMLOutput = createWriter(musicXMLFilename);
  musicXMLOutput.print(xml);
  musicXMLOutput.flush();
  musicXMLOutput.close();

  // Same "\nFile created:<path>" wording every other export*.pde file
  // in this app already prints right after its own successful write.
  println("\nFile created:" + musicXMLFilename);

  isFileOperationInProgress = false;
}
