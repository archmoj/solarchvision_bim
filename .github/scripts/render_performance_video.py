#!/usr/bin/env python3
"""Renders a transcribed real performance (transcribe_performance_audio.
py's own .mid/.musicxml trio, after mscore3 turns the .mid into a
rendered .musicxml/page-images/media.json the same way this repo's own
sonification pipeline already does) into a narrated .mp4: a top banner
showing a scrolling waveform of the REAL recorded audio with a sweeping
green playhead, and a bottom panel showing MuseScore's own rendered
score pages with a red note-cursor and a highlighted system band - the
same dual-panel look as render_sonification_video.py, reused here via
import rather than copy-pasted (see the imports below), but inverted in
two ways that matter:

  - There is no synthetic chart to use as the top banner (there is no
    weather data here at all) - a scrolling waveform of the real audio
    is generated fresh (generate_waveform_banner() below) and used in
    its place, the same "static image + moving green line" mechanic
    render_sonification_video.py's own banner already uses, just with a
    different image.

  - The cursor's own timing can come from either of two sources,
    picked with --real-timing or --midi-timing (exactly one required):

      --real-timing TIMING_JSON  transcribe_performance_audio.py
          already recorded the REAL, un-quantized onset second for
          every note it detected - far more accurate than
          reconstructing time from the quantized, engraved
          approximation, so this is the right choice whenever the
          video's own soundtrack is the REAL recording (AUDIO_WAV
          should then be that real recording's own extracted audio).
          build_segment_times() maps those real onsets onto every
          rendered notehead position (not just the ones that happen to
          start a new attack - see its own docstring for why
          MuseScore's own MIDI import routinely splits one real note
          into several tied noteheads, and how the positions in
          between are handled).

      --midi-timing MIDI_PATH  reuses render_sonification_video.py's
          own tick-based compute_timing_scale()/load_note_onset_ticks()
          machinery instead (see build_segment_times_from_midi()) -
          the right choice whenever the video's own soundtrack is an
          mscore3-RENDERED playback of the transcribed MIDI/MusicXML
          (AUDIO_WAV should then be that rendered WAV, e.g. from
          `mscore3 TRANSCRIBED.musicxml -o audio.wav`), since that
          audio literally plays the QUANTIZED tick positions, not the
          real onsets - using --real-timing against a quantized
          soundtrack would drift the cursor out of sync with what is
          actually heard. THIS IS THE DEFAULT (see below) since the
          usual workflow renders the clean MIDI playback, not the raw
          recording, as the video's soundtrack.

    Both a "real audio" video (--real-timing) and a "clean MIDI
    playback" video (--midi-timing) of the SAME transcription can be
    rendered side by side this way, from the same MUSICXML_PATH/
    PAGE_PNG_GLOB/MEDIA_JSON - only AUDIO_WAV and the timing flag
    change between the two runs. Neither flag is required: with
    neither given, this defaults to --midi-timing, deriving MIDI_PATH
    by swapping MUSICXML_PATH's own extension for .mid (the same
    basename transcribe_performance_audio.py's own .mid/.musicxml pair
    always share) - pass --real-timing explicitly to render the real-
    recording-audio version instead.

Usage:
  render_performance_video.py MEDIA_JSON MUSICXML_PATH PAGE_PNG_GLOB \\
      AUDIO_WAV OUT_MP4 [--real-timing TIMING_JSON | --midi-timing MIDI_PATH]
  (with neither flag, defaults to --midi-timing using MUSICXML_PATH's
  own .mid sibling file)

  MEDIA_JSON     mscore3 --score-media output for the transcribed
                 .musicxml - used here for its sposXML/mposXML cursor-
                 position data only (same role as in
                 render_sonification_video.py).
  MUSICXML_PATH  The transcribed .musicxml (mscore3's own MIDI-import
                 output, converted from transcribe_performance_audio.
                 py's own .mid) - read here to recover each rendered
                 notehead's tie structure and duration (--real-timing)
                 or its tempo/divisions (--midi-timing).
  PAGE_PNG_GLOB  Glob matching the transcribed score's own page images
                 (mscore3 MUSICXML_PATH -o PREFIX.png), same convention
                 as render_sonification_video.py.
  AUDIO_WAV      The audio actually heard in the final video - the real
                 recording's own extracted audio for --real-timing, or
                 mscore3's own rendered playback of MUSICXML_PATH for
                 --midi-timing (see above). Used both to draw the
                 waveform banner and as the final video's own
                 soundtrack - the banner always matches what's heard.
  --real-timing TIMING_JSON   transcribe_performance_audio.py's own
                 output (real per-note onset seconds). Mutually
                 exclusive with --midi-timing.
  --midi-timing MIDI_PATH     transcribe_performance_audio.py's own
                 .mid (quantized tick positions). Mutually exclusive
                 with --real-timing. THIS IS THE DEFAULT: if neither
                 flag is given, this is used, with MIDI_PATH derived
                 from MUSICXML_PATH (same basename, .mid extension).
  OUT_MP4        Where to write the final, audio-muxed video.
"""
import argparse
import base64
import bisect
import glob
import json
import os
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

import cv2
import librosa
import mido
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_sonification_video as rsv  # noqa: E402  (see sys.path.insert above)


PITCH_STEP_SEMITONE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def pitch_element_to_midi(pitch_el):
    """Converts a MusicXML <pitch> element (<step>, optional <alter>,
    <octave>) to its MIDI note number, using the same formula
    transcribe_performance_audio.py's own notes implicitly use (standard
    MIDI/scientific-pitch convention: C4 = MIDI 60)."""
    step = pitch_el.findtext("step")
    octave = int(pitch_el.findtext("octave"))
    alter = int(float(pitch_el.findtext("alter", default="0")))
    return 12 * (octave + 1) + PITCH_STEP_SEMITONE[step] + alter


def extract_segment_ticks(musicxml_path, ticks_per_beat):
    """Walks the transcribed .musicxml's single part as MEASURE CHILDREN
    in document order (not just <note> elements), across every voice,
    honoring <backup>/<forward> - a polyphonic import routinely writes
    voice 1's notes for a measure, then a <backup> that rewinds the
    shared time cursor back to the measure's own start, then voice 2's
    notes for that SAME measure, and so on; ignoring backup/forward
    would silently sum every voice's own duration together instead of
    recognizing they share the same real time.

    Returns (sorted_ticks, tick_candidates):
      sorted_ticks     every distinct tick position (any voice, any
                       staff) in ascending order - the union of every
                       voice's own note-start ticks is exactly the
                       score's own set of rhythmic SEGMENTS, which is
                       what sposXML itself is one entry per (see
                       build_segment_times()'s own docstring for why
                       that is NOT the same as one entry per notehead
                       once more than one voice/staff is involved).
      tick_candidates  {tick: [midi_pitch, ...]} for every note at that
                       tick that is a real attack (has a pitch, is not a
                       tie-continuation or a grace note) - a chord
                       member counts, even though it shares its own
                       onset with another note in the same chord.
    """
    root = ET.parse(musicxml_path).getroot()
    parts = root.findall(".//part")
    if len(parts) != 1:
        print(f"warning: expected exactly 1 part in {musicxml_path}, found {len(parts)} - using the first", file=sys.stderr)

    cum_quarters = 0.0
    divisions = 1.0
    tick_candidates = {}
    all_ticks = set()
    for measure in parts[0].findall("./measure"):
        for child in measure:
            if child.tag == "attributes":
                div_el = child.find("divisions")
                if div_el is not None:
                    try:
                        divisions = float(div_el.text)
                    except (TypeError, ValueError):
                        pass
            elif child.tag == "backup":
                duration_el = child.find("duration")
                if duration_el is not None:
                    cum_quarters -= float(duration_el.text) / divisions
            elif child.tag == "forward":
                duration_el = child.find("duration")
                if duration_el is not None:
                    cum_quarters += float(duration_el.text) / divisions
            elif child.tag == "note":
                note = child
                duration_el = note.find("duration")
                duration_q = (float(duration_el.text) / divisions) if duration_el is not None else 0.0
                is_grace = note.find("grace") is not None
                is_chord = note.find("chord") is not None
                pitch_el = note.find("pitch")
                tie_stop = any(t.get("type") == "stop" for t in note.findall("tie"))
                tick_here = int(round(cum_quarters * ticks_per_beat))
                all_ticks.add(tick_here)
                # A chord member (simultaneous with the previous note,
                # in the SAME voice) is still a real, independent attack
                # - only a tie-continuation or a rest is not.
                if pitch_el is not None and not tie_stop and not is_grace:
                    tick_candidates.setdefault(tick_here, []).append(pitch_element_to_midi(pitch_el))
                if not is_chord:  # a chord note sounds simultaneously with the previous one, consumes no extra time
                    cum_quarters += duration_q

    return sorted(all_ticks), tick_candidates


def build_segment_times(musicxml_path, timing_json_path, n_spos):
    """Returns a list of n_spos real second values, one per sposXML
    element - which, confirmed directly against a real polyphonic
    sample, is NOT one per rendered notehead/rest once more than one
    voice or staff is involved. sposXML entries are one per musical
    SEGMENT: a single rhythmic time-slice across EVERY voice and staff
    of the part at once (confirmed by its own "sy" (y-extent) spanning
    a whole grand staff's height, not one staff's - and by the element
    count, 838, falling well short of the part's own 1321 raw <note>
    elements for the same sample, since several voices' own
    simultaneous notes/rests collapse into one shared segment). This
    function's own first version assumed one sposXML element per <note>
    - true only by coincidence for a single-voice, single-staff score,
    where every segment happens to hold exactly one note.

    Built in two passes:

      1. Walk the MusicXML as MEASURE CHILDREN in document order (not
         just <note> elements) across every voice, honoring <backup>/
         <forward> (a polyphonic import routinely writes voice 1's
         notes for a measure, then a <backup> that rewinds the shared
         time cursor back to the measure's own start, then voice 2's
         notes for that SAME measure - ignoring backup/forward would
         silently sum every voice's own duration together instead of
         recognizing they share the same real time). Every note (any
         voice, any staff) is grouped by its own rounded tick position -
         the union of every voice's own note-start ticks is exactly the
         score's own set of segment positions.

      2. For each distinct tick (in ascending order, one per segment),
         if ANY note sounding there is a real attack (has a pitch, is
         not a tie-continuation - a chord member counts, even though it
         shares its onset with another note) whose (tick, MIDI pitch)
         exactly matches an entry in TIMING_JSON, that real onset second
         anchors this segment (a chord's several members at the same
         tick only ever anchor to the same real time anyway, since
         transcribe_performance_audio.py's own quantize_notes() groups
         them into one block-chord event up front). A segment with no
         such match (every note there is a tie-continuation, every note
         there is a rest, or - defensively - an unexpected import drift)
         falls back to linear interpolation between the two anchored
         segments bracketing it, proportional to tick distance (not
         cumulative note duration, this function's own first version's
         approach - no longer needed now that interpolation works
         between whole segments rather than within one tied note's own
         span).
    """
    with open(timing_json_path, "r", encoding="utf-8") as f:
        timing = json.load(f)
    ticks_per_beat = timing["ticks_per_beat"]
    onset_lookup = {(n["start_tick"], n["midi_note"]): n["onset_sec"] for n in timing["notes"]}

    sorted_ticks, tick_candidates = extract_segment_ticks(musicxml_path, ticks_per_beat)

    anchor_times = {}  # index into sorted_ticks -> real onset second
    unmatched_ticks = 0
    for idx, tick in enumerate(sorted_ticks):
        matches = [onset_lookup[(tick, p)] for p in tick_candidates.get(tick, []) if (tick, p) in onset_lookup]
        if matches:
            anchor_times[idx] = sum(matches) / len(matches)
        elif tick in tick_candidates:
            unmatched_ticks += 1
    if unmatched_ticks:
        print(f"warning: {unmatched_ticks} segment(s) in {musicxml_path} had a real attack with no exact (tick, pitch) match in {timing_json_path} - those fall back to interpolated timing", file=sys.stderr)
    if not anchor_times:
        print(f"error: no segment in {musicxml_path} matched any real onset in {timing_json_path} - timing would be entirely interpolated/wrong", file=sys.stderr)
        sys.exit(1)

    seg_times = [0.0] * len(sorted_ticks)
    sorted_anchor_idxs = sorted(anchor_times.keys())
    for k, idx in enumerate(sorted_anchor_idxs):
        seg_times[idx] = anchor_times[idx]
        next_idx = sorted_anchor_idxs[k + 1] if k + 1 < len(sorted_anchor_idxs) else len(sorted_ticks)
        next_time = anchor_times[sorted_anchor_idxs[k + 1]] if k + 1 < len(sorted_anchor_idxs) else anchor_times[idx]
        tick_span = sorted_ticks[next_idx - 1] - sorted_ticks[idx] if next_idx > idx else 0
        for j in range(idx + 1, next_idx):
            frac = (sorted_ticks[j] - sorted_ticks[idx]) / tick_span if tick_span > 0 else 0.0
            seg_times[j] = anchor_times[idx] + frac * (next_time - anchor_times[idx])

    # Any leading segments before the very first anchored one (an
    # opening rest the transcriber correctly didn't invent an onset
    # for) get that first anchor's own time - they occupy real time
    # before the performance's first detected note, but there is no
    # earlier real onset to interpolate from.
    if sorted_anchor_idxs:
        first_time = anchor_times[sorted_anchor_idxs[0]]
        for j in range(0, sorted_anchor_idxs[0]):
            seg_times[j] = first_time

    if len(seg_times) != n_spos:
        print(f"warning: {len(seg_times)} segments parsed from {musicxml_path} but {n_spos} sposXML elements - padding/truncating to match, timing may be approximate near the end", file=sys.stderr)
        if len(seg_times) < n_spos:
            seg_times += [seg_times[-1] if seg_times else 0.0] * (n_spos - len(seg_times))
        else:
            seg_times = seg_times[:n_spos]
    return seg_times


def build_segment_times_from_midi(musicxml_path, midi_path, audio_wav, n_segments):
    """Returns n_segments real second values, one per sposXML element,
    for the --midi-timing case (AUDIO_WAV is mscore3's own rendered
    playback of MUSICXML_PATH, which was itself mscore3's own MIDI
    import of MIDI_PATH).

    This function's own first version reused render_sonification_video.
    py's compute_timing_scale()/load_note_onset_ticks() - machinery
    built for a DIFFERENT problem that doesn't apply here: the
    sonification pipeline's own .mid and .musicxml deliberately carry
    two DIFFERENT tempos (see compute_timing_scale()'s own docstring),
    so it has to reverse-engineer the real scale from the exported
    score's own written note duration. transcribe_performance_audio.py
    does no such thing - its own .mid and the .musicxml mscore3 imports
    from it share the exact same tempo (mscore3's MIDI import preserves
    the tempo meta-message straight into the exported score's own
    <sound tempo="...">), so the real seconds-per-tick ratio is just
    60/(tempo_bpm * ticks_per_beat), read directly off MIDI_PATH's own
    tempo meta-message - no heuristic, no silence-detection, no
    median-tick-gap estimate needed (confirmed directly: the previous,
    reused-machinery version mismatched badly on a real polyphonic
    sample - 502 unique note-onset ticks in the .mid vs 838 segments in
    the score, since several simultaneous voices/rests contribute extra
    segments with no note_on of their own at all - and silently fell
    back to uniform spacing for the whole piece).

    extract_segment_ticks() (shared with build_segment_times() above)
    gives the exact same tick positions this transcription's own
    .musicxml would be matched against in the real-timing case - here,
    scaled directly rather than anchored to real per-note onsets, since
    the quantized tick grid IS the ground truth for what MIDI_PATH's own
    rendered audio actually plays."""
    mid = mido.MidiFile(midi_path)
    ticks_per_beat = mid.ticks_per_beat
    tempo_bpm = 120.0
    for msg in mid.tracks[0]:
        if msg.type == "set_tempo":
            tempo_bpm = mido.tempo2bpm(msg.tempo)
            break

    sorted_ticks, _ = extract_segment_ticks(musicxml_path, ticks_per_beat)
    if not sorted_ticks:
        print(f"error: no segments found in {musicxml_path}", file=sys.stderr)
        sys.exit(1)
    if len(sorted_ticks) != n_segments:
        print(f"warning: {len(sorted_ticks)} segments parsed from {musicxml_path} but {n_segments} sposXML elements - padding/truncating to match", file=sys.stderr)
        if len(sorted_ticks) < n_segments:
            sorted_ticks = sorted_ticks + [sorted_ticks[-1]] * (n_segments - len(sorted_ticks))
        else:
            sorted_ticks = sorted_ticks[:n_segments]

    scale = 60.0 / (tempo_bpm * ticks_per_beat)
    seg_times = [tick * scale for tick in sorted_ticks]
    print(f"segments={n_segments} tempo={tempo_bpm:.1f} BPM ticks_per_beat={ticks_per_beat} scale={scale:.6f}s/tick -> last segment at {seg_times[-1]:.3f}s", flush=True)
    return seg_times


def generate_waveform_banner(audio_wav, out_png, width, height):
    """A plain, classic waveform thumbnail (per-pixel-column min/max
    envelope of the real recorded audio, centered, muted blue on white)
    - replaces the weather-chart image render_sonification_video.py's
    own banner shows, since there is no chart data for a real
    performance. Drawn once to a PNG and handed to the same "static
    image + moving green playhead line" compositing path
    render_sonification_video.py already uses for its own banner, so no
    change was needed there - only what image goes in."""
    y, sr = librosa.load(audio_wav, sr=None, mono=True)
    n_samples = len(y)
    img = np.full((height, width, 3), rsv.TITLE_BG_COLOR, dtype=np.uint8)
    mid_y = height // 2
    cv2.line(img, (0, mid_y), (width - 1, mid_y), (210, 210, 210), 1, cv2.LINE_AA)

    samples_per_col = max(1, n_samples // width)
    amp_scale = (height * 0.45)
    for x in range(width):
        i0 = x * samples_per_col
        i1 = min(n_samples, i0 + samples_per_col)
        if i0 >= i1:
            continue
        chunk = y[i0:i1]
        lo, hi = float(chunk.min()), float(chunk.max())
        y0 = int(round(mid_y - hi * amp_scale))
        y1 = int(round(mid_y - lo * amp_scale))
        y0 = max(0, min(height - 1, y0))
        y1 = max(0, min(height - 1, y1))
        cv2.line(img, (x, y0), (x, y1), (150, 90, 20), 1, cv2.LINE_AA)  # muted steel-blue (BGR)

    cv2.imwrite(out_png, img)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("media_json")
    parser.add_argument("musicxml_path")
    parser.add_argument("page_png_glob")
    parser.add_argument("audio_wav")
    parser.add_argument("out_mp4")
    timing_group = parser.add_mutually_exclusive_group(required=False)
    timing_group.add_argument("--real-timing", metavar="TIMING_JSON", help="transcribe_performance_audio.py's real per-note onset seconds - use when audio_wav is the real recording")
    timing_group.add_argument("--midi-timing", metavar="MIDI_PATH", help="transcribe_performance_audio.py's .mid - use when audio_wav is an mscore3-rendered playback of musicxml_path. DEFAULT if neither flag is given (MIDI_PATH is then derived from musicxml_path)")
    args = parser.parse_args()

    if not args.real_timing and not args.midi_timing:
        # Default to MIDI timing, the usual workflow (clean MIDI
        # playback as the soundtrack) - derive the sibling .mid path
        # from musicxml_path rather than requiring it spelled out every
        # time, since transcribe_performance_audio.py always writes
        # both under the same basename.
        derived_midi_path = os.path.splitext(args.musicxml_path)[0] + ".mid"
        if not os.path.exists(derived_midi_path):
            print(
                f"error: no --real-timing/--midi-timing given and the derived default "
                f"{derived_midi_path} doesn't exist - pass --midi-timing MIDI_PATH "
                f"(or --real-timing TIMING_JSON) explicitly", file=sys.stderr,
            )
            sys.exit(1)
        print(f"no timing flag given - defaulting to --midi-timing {derived_midi_path}", flush=True)
        args.midi_timing = derived_midi_path

    print(f"loading {args.media_json}...", flush=True)
    d = rsv.load_media_json(args.media_json)
    spos_xml = base64.b64decode(d["sposXML"]).decode("utf-8")
    mpos_xml = base64.b64decode(d["mposXML"]).decode("utf-8")
    spos = rsv.parse_elements(spos_xml)
    mpos = rsv.parse_elements(mpos_xml)

    n_segments = len(spos)
    if n_segments < 2:
        print(f"error: only {n_segments} segment(s) in {args.media_json} - nothing to animate", file=sys.stderr)
        sys.exit(1)

    if args.real_timing:
        seg_times = build_segment_times(args.musicxml_path, args.real_timing, n_segments)
    else:
        seg_times = build_segment_times_from_midi(args.musicxml_path, args.midi_timing, args.audio_wav, n_segments)
    duration = rsv.ffprobe_duration_seconds(args.audio_wav)
    print(f"segments={n_segments} last cue at {seg_times[-1]:.3f}s, audio duration {duration:.3f}s", flush=True)

    page_paths = sorted(glob.glob(args.page_png_glob))
    if not page_paths:
        print(f"error: no page images matched {args.page_png_glob!r}", file=sys.stderr)
        sys.exit(1)
    n_pages = len(page_paths)
    print(f"decoding {n_pages} pages from {args.page_png_glob}...", flush=True)

    first_page_raw = cv2.imread(page_paths[0], cv2.IMREAD_UNCHANGED)
    if first_page_raw is None:
        print(f"error: could not decode {page_paths[0]}", file=sys.stderr)
        sys.exit(1)
    svg_h0, svg_w0 = first_page_raw.shape[:2]
    score_h = int(round(rsv.TARGET_W * svg_h0 / svg_w0))
    if score_h % 2 == 1:
        score_h += 1
    print(f"page size: {svg_w0}x{svg_h0} -> score panel {rsv.TARGET_W}x{score_h}", flush=True)

    svg_page_w, svg_page_h = rsv.parse_svg_page_size(base64.b64decode(d["svgs"][0]).decode("utf-8", errors="replace"))
    sx_scale = rsv.TARGET_W / svg_page_w
    sy_scale = score_h / svg_page_h

    def to_px(e):
        return (e["x"] / 10.0) * sx_scale, (e["y"] / 10.0) * sy_scale

    pages_scaled = []
    pages_gray_fullres = []
    for path in page_paths:
        img_raw = cv2.imread(path, cv2.IMREAD_UNCHANGED)
        if img_raw is None:
            print(f"error: could not decode {path}", file=sys.stderr)
            sys.exit(1)
        img = rsv.composite_on_white(img_raw)
        img_small = cv2.resize(img, (rsv.TARGET_W, score_h), interpolation=cv2.INTER_AREA)
        pages_scaled.append(img_small)
        pages_gray_fullres.append(cv2.cvtColor(img, cv2.COLOR_BGR2GRAY))

    systems = []
    seen = {}
    for e in mpos:
        key = (e["page"], round(e["y"]))
        if key not in seen:
            seen[key] = len(systems)
            systems.append({"page": e["page"], "y": e["y"]})

    page_system_ys = {}
    for s in systems:
        page_system_ys.setdefault(s["page"], []).append(s["y"])
    for p in page_system_ys:
        page_system_ys[p].sort()

    fullres_scale = [gray.shape[0] / score_h for gray in pages_gray_fullres]
    band_cache = {}

    def band_for(page, y_raw):
        ys = page_system_ys[page]
        idx = min(range(len(ys)), key=lambda i: abs(ys[i] - y_raw))
        cache_key = (page, idx)
        if cache_key in band_cache:
            return band_cache[cache_key]

        y_anchor_px = (ys[idx] / 10.0) * sy_scale
        y_next_px = (ys[idx + 1] / 10.0) * sy_scale if idx + 1 < len(ys) else None
        y_prev_px = (ys[idx - 1] / 10.0) * sy_scale if idx > 0 else None

        # A system at the top or bottom of a page has no neighbor on
        # THIS page to bound its search window against (systems are
        # tracked per-page here) - naively defaulting that missing bound
        # to the page edge (0 or score_h) pulls in the page's own blank
        # top/bottom margin, which is typically much bigger than the gap
        # between two ordinary systems. That margin then became part of
        # the rendered band itself whenever the padded detected staff
        # was wide enough to reach the clamp (the usual case, since the
        # pad is 0.6x the staff height): confirmed on a real page where
        # the first system of the page got a search window starting at
        # half the distance back to the page's own top edge, and the
        # resulting band stretched up through all of that empty margin
        # instead of stopping near the staff. Mirror the gap to the
        # system's one known neighbor (same page) as a stand-in for the
        # unknown cross-page neighbor instead - gaps between consecutive
        # systems on one page are consistently close to one another.
        if y_next_px is None and y_prev_px is None:
            y_next_px = score_h
            y_prev_px = 0.0
        elif y_next_px is None:
            y_next_px = y_anchor_px + (y_anchor_px - y_prev_px)
        elif y_prev_px is None:
            y_prev_px = y_anchor_px - (y_next_px - y_anchor_px)

        search_lo = (y_prev_px + y_anchor_px) / 2.0
        search_hi = (y_anchor_px + y_next_px) / 2.0

        detected = rsv.detect_staff_rows(pages_gray_fullres[page], fullres_scale[page], search_lo, search_hi, anchor=y_anchor_px)
        if detected is not None:
            staff_top_px, staff_bot_px = detected
            pad = max(1.0, (staff_bot_px - staff_top_px) * rsv.STAFF_BAND_PAD_FRACTION)
            # Clamped to the same search_lo/search_hi window already used
            # to bound the staff-row search above (the midpoints to this
            # system's own neighbors) - on a page with systems packed
            # closely together, an unclamped pad (0.6x the detected two-
            # staff height) can be more than half the gap to the next
            # system, so the un-clamped band bled past that midpoint and
            # into the neighboring system(s) entirely: confirmed on a real
            # page where the resulting band (444px-989px) both started
            # before the previous system's own anchor (462px) and ended
            # after the next system's own anchor (974px), spanning what
            # rendered as 3 systems tall instead of 1.
            band = max(search_lo, staff_top_px - pad), min(search_hi, staff_bot_px + pad)
        else:
            margin = (y_next_px - y_anchor_px) * 0.15
            band = max(0, y_anchor_px + margin), min(score_h, y_next_px - margin)

        band_cache[cache_key] = band
        return band

    seg_px = [to_px(e) for e in spos]
    seg_page = [e["page"] for e in spos]
    seg_band = [band_for(e["page"], e["y"]) for e in spos]

    # Waveform banner, generated fresh from the real audio rather than
    # read from a file - see generate_waveform_banner()'s own docstring.
    ref_w = int(round(rsv.TARGET_W * (1.0 - rsv.REF_IMG_RIGHT_MARGIN_FRACTION)))
    ref_h = int(round(ref_w * 0.20))
    if ref_h % 2 == 1:
        ref_h += 1
    waveform_fd, waveform_png = tempfile.mkstemp(suffix=".png", prefix="performance_waveform_")
    os.close(waveform_fd)
    print(f"generating waveform banner {ref_w}x{ref_h} from {args.audio_wav}...", flush=True)
    generate_waveform_banner(args.audio_wav, waveform_png, ref_w, ref_h)
    ref_img_small = cv2.imread(waveform_png, cv2.IMREAD_COLOR)
    os.remove(waveform_png)
    ref_img = np.full((ref_h, rsv.TARGET_W, 3), rsv.TITLE_BG_COLOR, dtype=np.uint8)
    ref_img[:, :ref_w, :] = ref_img_small
    # No piano-key axis to protect on the left - the waveform starts
    # flush at the banner's own left edge, unlike
    # render_sonification_video.py's own PLOT_START_X.
    plot_start_x = 0.0

    title_text = rsv.extract_movement_title(args.musicxml_path)
    title_bar_h = (rsv.TITLE_BAR_H if title_text else 0) + rsv.CREDIT_LINE_H
    title_bar = np.full((title_bar_h, rsv.TARGET_W, 3), rsv.TITLE_BG_COLOR, dtype=np.uint8)
    if title_text:
        print(f"title: {title_text!r}", flush=True)
        (text_w, text_h), _ = cv2.getTextSize(title_text, rsv.TITLE_FONT, rsv.TITLE_FONT_SCALE, rsv.TITLE_FONT_THICKNESS)
        text_x = max(0, (rsv.TARGET_W - text_w) // 2)
        text_y = (rsv.TITLE_BAR_H + text_h) // 2
        cv2.putText(title_bar, title_text, (text_x, text_y), rsv.TITLE_FONT, rsv.TITLE_FONT_SCALE, rsv.TITLE_TEXT_COLOR, rsv.TITLE_FONT_THICKNESS, cv2.LINE_AA)
    else:
        print("title: none found in musicxml, no title line", flush=True)
    (credit_w, credit_h), _ = cv2.getTextSize(rsv.CREDIT_TEXT, rsv.TITLE_FONT, rsv.CREDIT_FONT_SCALE, rsv.CREDIT_FONT_THICKNESS)
    credit_x = max(0, (rsv.TARGET_W - credit_w) // 2)
    credit_y = (rsv.TITLE_BAR_H if title_text else 0) + (rsv.CREDIT_LINE_H + credit_h) // 2
    cv2.putText(title_bar, rsv.CREDIT_TEXT, (credit_x, credit_y), rsv.TITLE_FONT, rsv.CREDIT_FONT_SCALE, rsv.CREDIT_TEXT_COLOR, rsv.CREDIT_FONT_THICKNESS, cv2.LINE_AA)
    score_y0 = ref_h + title_bar_h

    total_h = ref_h + title_bar_h + score_h
    print(f"waveform banner {rsv.TARGET_W}x{ref_h}, title bar {title_bar_h}px, total frame {rsv.TARGET_W}x{total_h}", flush=True)

    n_frames = int(np.ceil(duration * rsv.FPS))
    print(f"rendering {n_frames} frames...", flush=True)

    silent_fd, silent_mp4 = tempfile.mkstemp(suffix=".mp4", prefix="performance_silent_")
    os.close(silent_fd)
    ffmpeg_encode_cmd = [
        "ffmpeg", "-y", "-f", "rawvideo", "-vcodec", "rawvideo",
        "-s", f"{rsv.TARGET_W}x{total_h}", "-pix_fmt", "bgr24", "-r", str(rsv.FPS),
        "-i", "-", "-an", "-vcodec", "libx264", "-pix_fmt", "yuv420p",
        "-preset", "veryfast", "-crf", "20", silent_mp4,
    ]
    proc = subprocess.Popen(ffmpeg_encode_cmd, stdin=subprocess.PIPE)

    for f in range(n_frames):
        t = f / rsv.FPS
        idx = bisect.bisect_right(seg_times, t) - 1
        idx = max(0, min(idx, n_segments - 2))
        seg_start, seg_end = seg_times[idx], seg_times[idx + 1]
        frac = (t - seg_start) / (seg_end - seg_start) if seg_end > seg_start else 0.0
        frac = max(0.0, min(1.0, frac))
        a_page, b_page = seg_page[idx], seg_page[idx + 1]
        ax, ay = seg_px[idx]
        bx, by = seg_px[idx + 1]
        same_row = (a_page == b_page) and (abs(ay - by) < 10)
        if same_row:
            cx = ax + (bx - ax) * frac
            cur_page = a_page
            band = seg_band[idx]
        else:
            cx = bx
            cur_page = b_page
            band = seg_band[idx + 1]

        frame = np.empty((total_h, rsv.TARGET_W, 3), dtype=np.uint8)

        top = ref_img.copy()
        gx = int(round(plot_start_x + (ref_w - 1 - plot_start_x) * (min(t, duration) / duration)))
        gx = max(0, min(gx, ref_w - 1))
        cv2.line(top, (gx, 0), (gx, ref_h), rsv.GREEN, 3, cv2.LINE_AA)
        frame[0:ref_h, :, :] = top

        frame[ref_h:score_y0, :, :] = title_bar

        bottom = pages_scaled[cur_page].copy()
        y0, y1 = int(band[0]), int(band[1])
        y0 = max(0, min(y0, score_h - 1))
        y1 = max(y0 + 1, min(y1, score_h))
        overlay = bottom.copy()
        cv2.rectangle(overlay, (0, y0), (rsv.TARGET_W, y1), rsv.YELLOW, -1)
        cv2.addWeighted(overlay, 0.18, bottom, 0.82, 0, bottom)
        cxi = int(round(cx))
        cxi = max(0, min(cxi, rsv.TARGET_W - 1))
        cv2.line(bottom, (cxi, y0), (cxi, y1), rsv.RED, 3, cv2.LINE_AA)
        frame[score_y0:score_y0 + score_h, :, :] = bottom

        proc.stdin.write(frame.tobytes())
        if f % 900 == 0:
            print(f"frame {f}/{n_frames} t={t:.1f}s page={cur_page}", flush=True)

    proc.stdin.close()
    proc.wait()
    if proc.returncode != 0:
        os.remove(silent_mp4)
        print(f"error: ffmpeg frame encode exited {proc.returncode}", file=sys.stderr)
        sys.exit(1)
    print(f"wrote silent video {silent_mp4}", flush=True)

    try:
        mux_cmd = [
            "ffmpeg", "-y",
            "-i", silent_mp4,
            "-i", args.audio_wav,
            "-c:v", "copy", "-c:a", "aac", "-shortest",
            args.out_mp4,
        ]
        subprocess.run(mux_cmd, check=True)
    finally:
        os.remove(silent_mp4)
    print(f"done {args.out_mp4}", flush=True)


if __name__ == "__main__":
    main()
