#!/usr/bin/env python3
"""Transcribes a real recorded performance (any video or audio file
ffmpeg can decode) into a quantized, POLYPHONIC .mid file, for the
"process a recording I played" feature - the inverse of this repo's own
data-sonification pipeline (render_sonification_export.py turns weather
data into a melody; this turns a real recorded melody - chords included
- into notation).

Pitch/onset detection uses Spotify's basic-pitch (github.com/spotify/
basic-pitch, Apache-2.0, free and open source) rather than librosa's
pyin, which this script's own first version used: pyin estimates one
dominant pitch per analysis window, so it collapses a real chord into
whichever single pitch happens to dominate it - confirmed directly
against the first uploaded sample, where simultaneous-note sweeping
(bisect.bisect_right(seg_times, ...) in render_performance_video.py,
counting overlapping [start,end) spans in basic-pitch's own output)
showed up to 9 genuinely simultaneous notes at once, which a single-f0
tracker cannot represent at all. basic-pitch instead returns a list of
independent note events (start, end, pitch, confidence), each of which
may freely overlap another - the natural representation for a chord.

basic-pitch's own PyPI metadata pins a hard `tensorflow<2.15.1` runtime
dependency on this platform (Linux, Python>=3.11) - but basic-pitch's
own inference.py only ever imports TensorFlow inside a try/except,
falling back to ONNX Runtime (another of its own bundled model formats,
already including the trained weights file in its own wheel) when
TensorFlow isn't importable. Confirmed directly: `pip install --no-deps
basic-pitch` plus `onnxruntime` (skipping the broken-on-this-platform
tensorflow pin entirely, which has no prebuilt wheel compatible with
Python 3.13 in the <2.15.1 range basic-pitch demands) loads and predicts
correctly via its own ONNX backend, with no loss of accuracy - the same
trained model, just a different runtime reading the same weights.

Pipeline, in order:

  1. ffmpeg extracts a mono WAV from INPUT (any container - this repo's
     first sample was a .mp4 video with no usable visual content, just
     this embedded audio track) at basic-pitch's own expected 22050 Hz.
  2. librosa.beat.beat_track estimates a single global tempo (BPM) -
     used only to pick the quantization grid's own step size (see
     QUANTIZE_DIVISION below), independent of basic-pitch's own pitch
     detection.
  3. basic_pitch.inference.predict() runs the actual transcription:
     every detected note comes back as (start_sec, end_sec, midi_pitch,
     confidence, pitch_bend_frames) - MANY of these can legitimately
     overlap in time (a real chord), unlike this script's own first,
     monophonic version.
  4. Each note's raw [start, end) span is quantized independently:
     start time snapped to the nearest QUANTIZE_DIVISION-of-a-beat grid
     line (at step 2's own tempo), duration rounded to the nearest same-
     grid multiple (minimum one grid step) - turning raw, human-timed
     audio into notation a score can actually engrave legibly, the same
     role sonificationColumnStartTick() plays for the synthetic weather
     case. Overlap-clipping (a note's own duration shortened so it never
     runs into the next one) is applied ONLY within the same pitch - two
     different pitches overlapping is a real chord and is left alone;
     only a rearticulated repeat of the SAME pitch needs its earlier
     instance shortened.
  5. A single-track, genuinely polyphonic MIDI file (mido) is written
     from the quantized notes - multiple simultaneous note_on messages
     at the same tick, one per chord pitch, is ordinary MIDI and needs
     no special handling to write (see write_midi()'s own docstring).
  6. OUT_TIMING_JSON records each written note's REAL, un-quantized
     onset second (step 3's own raw start_sec, not the quantized tick)
     together with its own quantized (start_tick, midi_note) - the pair
     render_performance_video.py uses to match a rendered notehead back
     to its real timing even inside a chord (see that script's own
     build_segment_times() docstring for why a flat onset-order queue,
     this script's own first version's approach, isn't enough once
     several notes can share one onset).

Usage:
  transcribe_performance_audio.py INPUT OUT_MIDI OUT_TIMING_JSON
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
import warnings

import librosa
import mido
import numpy as np

SAMPLE_RATE = 22050
TICKS_PER_BEAT = 480

# Quantization grid: 1 = quarter-note grid, 2 = eighth-note grid,
# 4 = sixteenth-note grid (quarter-note / this many). Coarsened from 4
# (sixteenth) to 2 (eighth) after feedback that the sixteenth grid,
# combined with this recording's own hand-alternating, pedal-tone-heavy
# texture (see suppress_harmonic_overtones()'s and quantize_notes()'s
# own docstrings - confirmed directly: mostly one note at a time, not
# real chords, with a recurring pedal/anchor tone and wide register
# jumps between notes), produced a score with no readable musical
# "form" - lots of small, busy note values with no clear shape. An
# eighth-note grid snaps nearby onsets together more aggressively and
# rounds durations to simpler, rounder values, which reads as plainer
# phrasing even though it doesn't change which notes were detected or
# separate them by register/hand - see this repo's own delivery notes
# for the register-split and single-melody-line alternatives that were
# considered and set aside in favor of this simpler fix.
QUANTIZE_DIVISION = 2

MIDI_VELOCITY = 80

# basic-pitch's own per-note confidence (its own "amplitude" field,
# roughly the average activation of its own posteriorgram over the
# note's own span) below which a detected note is dropped before
# quantization - not an error, just noise suppression. Raised from this
# script's own first-cut value (0.35) after measuring the actual
# confidence spread on a real piano sample: it's a smooth, unimodal
# distribution with no natural gap to threshold on (median ~0.46, max
# only ~0.77 - even the "good" detections aren't highly confident), so
# this alone was never going to cleanly separate real notes from noise;
# suppress_harmonic_overtones() below targets the much larger, more
# specific source of clutter directly. This threshold is just a gentle
# backstop for the weakest tail left after that.
MIN_NOTE_CONFIDENCE = 0.45

# Intervals (in semitones) a note can sit above another note and still
# plausibly BE that note's own harmonic overtone rather than an
# independent pitch - the acoustic overtone series above a fundamental
# f: 2f (+12, octave), 3f (+19, octave+fifth), 4f (+24, two octaves),
# 5f (+28, two octaves + major third), 6f (+31, two octaves + fifth). A
# bare fifth or third (+7, +4, with no octave) is deliberately left out
# - those are extremely common as genuinely PLAYED intervals on a piano
# (a fifth or third struck as its own two-note interval), so including
# them would risk suppressing real music, not just noise; the octave-
# anchored intervals above are a much more specific harmonic-series
# signature.
HARMONIC_OVERTONE_INTERVALS = {12, 19, 24, 28, 31}

# How much weaker (as a fraction of the lower note's own confidence) an
# upper note at a harmonic interval must be before it's treated as that
# note's own overtone rather than a real, independently struck note.
# Deliberately NOT "any weaker at all": on piano, playing two notes an
# octave apart together (a very common voicing - bass octaves,
# octave-doubled melody lines) is completely ordinary, and both notes
# of a genuinely played octave are typically struck with comparable
# force and so land at comparable confidence; it's specifically a
# LARGE, lopsided confidence gap - the overtone is a faint shadow of
# the real note, not a second note of its own - that marks it as bleed
# rather than an intentional doubling.
HARMONIC_OVERTONE_CONFIDENCE_RATIO = 0.6

# How close (seconds) a candidate overtone's own onset must land to the
# fundamental's own onset to be suppressed. A genuine overtone rings out
# starting at the exact same instant the fundamental is struck (it's
# the same physical string); a real second note that merely happens to
# land at a harmonic-series interval from an earlier note, but attacks
# noticeably later, is almost certainly its own deliberate attack, not
# decay noise, and is left alone.
HARMONIC_OVERTONE_ONSET_TOLERANCE_SEC = 0.06


def suppress_harmonic_overtones(notes):
    """Drops notes that look like a harmonic overtone of another,
    stronger, simultaneous note rather than an independently played
    pitch - see HARMONIC_OVERTONE_INTERVALS/_CONFIDENCE_RATIO/
    _ONSET_TOLERANCE_SEC above for exactly what qualifies.

    This exists because basic-pitch's own model, run on a real acoustic
    recording (as opposed to a clean synthesized/MIDI-rendered one),
    measurably picks up a note's own natural overtones as separate note
    events: checked directly on the first real sample, 61% of its own
    772 raw detections were an overlapping, weaker note sitting at one
    of these harmonic-series intervals above some other, stronger note
    - consistent with overtone bleed, not a performance that's
    genuinely two-thirds harmony. Left unfiltered, this is what made an
    early rendered score look implausibly dense and cluttered rather
    than reflecting what was actually played."""
    notes = sorted(notes, key=lambda n: n["onset_sec"])
    dropped = set()
    for i, a in enumerate(notes):
        if i in dropped:
            continue
        for j in range(i + 1, len(notes)):
            b = notes[j]
            if b["onset_sec"] > a["onset_sec"] + HARMONIC_OVERTONE_ONSET_TOLERANCE_SEC:
                break  # notes are onset-sorted - nothing further out can still be within tolerance
            if j in dropped:
                continue
            if abs(b["onset_sec"] - a["onset_sec"]) > HARMONIC_OVERTONE_ONSET_TOLERANCE_SEC:
                continue
            interval = b["midi_note"] - a["midi_note"]
            if interval < 0:
                lower, upper, lower_idx, upper_idx = b, a, j, i
                interval = -interval
            else:
                lower, upper, lower_idx, upper_idx = a, b, i, j
            if interval not in HARMONIC_OVERTONE_INTERVALS:
                continue
            if upper["confidence"] < lower["confidence"] * HARMONIC_OVERTONE_CONFIDENCE_RATIO:
                dropped.add(upper_idx)
                if upper_idx == i:
                    break  # a itself was just dropped - nothing left to compare it against
    return [n for i, n in enumerate(notes) if i not in dropped]


def extract_wav(input_path, out_wav):
    cmd = [
        "ffmpeg", "-y", "-i", input_path, "-vn",
        "-ac", "1", "-ar", str(SAMPLE_RATE), "-acodec", "pcm_s16le",
        out_wav,
    ]
    subprocess.run(cmd, check=True, capture_output=True)


def estimate_tempo(y, sr):
    tempo, _ = librosa.beat.beat_track(y=y, sr=sr)
    tempo = float(np.asarray(tempo).reshape(-1)[0])
    if not np.isfinite(tempo) or tempo <= 0:
        tempo = 120.0
    return tempo


def transcribe_notes(wav_path):
    """Returns a list of dicts, one per basic-pitch note event that
    survives MIN_NOTE_CONFIDENCE, each with onset_sec/end_sec (real,
    un-quantized), midi_note (int), and confidence (float) - NOT
    necessarily in onset order, and NOT necessarily non-overlapping
    (several can share or straddle the same time span - a real chord).

    Imported lazily, inside this function rather than at module level,
    so --help and argument-parsing errors don't pay basic-pitch's own
    (multi-second) model-loading cost, and so this module's own other
    functions (used directly by a test, say) don't require basic-pitch
    to be importable at all.
    """
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        from basic_pitch.inference import predict

        print("running basic-pitch (first call loads the model, can take a few seconds)...", flush=True)
        _, _, note_events = predict(wav_path)

    notes = []
    for start_sec, end_sec, midi_note, confidence, _pitch_bend in note_events:
        if float(confidence) < MIN_NOTE_CONFIDENCE:
            continue
        notes.append({
            "onset_sec": float(start_sec), "end_sec": float(end_sec),
            "midi_note": int(midi_note), "confidence": float(confidence),
        })
    notes.sort(key=lambda n: n["onset_sec"])
    return notes


def quantize_notes(notes, tempo_bpm):
    """Snaps each note's start to the nearest QUANTIZE_DIVISION-of-a-
    beat grid line at tempo_bpm, then groups every note landing on the
    same grid line into one BLOCK CHORD EVENT sharing one duration.
    Returns a list of dicts with tick-space start/duration (start_tick,
    duration_ticks) alongside the original onset_sec/midi_note.

    This block-chord simplification (first tried without it - see this
    function's own git history/the surrounding delivery notes) matters
    for a very concrete, confirmed-by-testing reason: mscore3's own MIDI
    import does NOT render arbitrary overlapping notes as stacked
    noteheads in one voice - it only does that for notes sharing BOTH
    the same start AND the same duration. Any two notes that merely
    OVERLAP (one starts partway through another's own sustain, which is
    exactly what basic-pitch's own independently-estimated per-note
    end times produce) get split across SEPARATE VOICES/STAVES instead
    (confirmed directly: the first real polyphonic sample, quantized
    with each note keeping its own independently-estimated duration,
    came back from mscore3 as a wild 8 voices across 2 staves, most of
    it rest-padding - unreadable, and not what "a few chords in a
    score" means to anyone). Forcing every simultaneous cluster to share
    one duration (this cluster's own longest member's duration, clipped
    so it never runs into the NEXT cluster) guarantees mscore3 never has
    a reason to split voices: at every instant there is either silence
    or exactly one chord, the textbook single-voice case."""
    beat_sec = 60.0 / tempo_bpm
    grid_sec = beat_sec / QUANTIZE_DIVISION
    grid_ticks = TICKS_PER_BEAT / QUANTIZE_DIVISION

    by_tick = {}
    for note in notes:
        start_grid = round(note["onset_sec"] / grid_sec)
        end_grid = round(note["end_sec"] / grid_sec)
        if end_grid <= start_grid:
            end_grid = start_grid + 1
        start_tick = int(round(start_grid * grid_ticks))
        duration_ticks = int(round((end_grid - start_grid) * grid_ticks))
        bucket = by_tick.setdefault(start_tick, {})
        # Two raw detections of the SAME pitch landing on the same grid
        # line (a near-duplicate detection, not a real rearticulation)
        # are deduplicated, keeping whichever had higher confidence,
        # rather than writing two identical simultaneous note_ons for
        # one pitch.
        existing = bucket.get(note["midi_note"])
        if existing is None or note["confidence"] > existing["confidence"]:
            bucket[note["midi_note"]] = {
                "onset_sec": note["onset_sec"], "midi_note": note["midi_note"],
                "duration_ticks": duration_ticks, "confidence": note["confidence"],
            }

    sorted_ticks = sorted(by_tick.keys())
    quantized = []
    for i, tick in enumerate(sorted_ticks):
        members = list(by_tick[tick].values())
        next_tick = sorted_ticks[i + 1] if i + 1 < len(sorted_ticks) else None
        shared_duration = max(m["duration_ticks"] for m in members)
        if next_tick is not None:
            shared_duration = min(shared_duration, next_tick - tick)
        shared_duration = max(shared_duration, int(round(grid_ticks)))  # never below one grid step
        for m in members:
            quantized.append({
                "onset_sec": m["onset_sec"], "midi_note": m["midi_note"],
                "start_tick": tick, "duration_ticks": shared_duration,
                "confidence": m["confidence"],
            })

    quantized.sort(key=lambda n: (n["start_tick"], n["midi_note"]))
    return quantized


# --- Hand/voice separation (added after feedback that a single-staff
# score, however simplified rhythmically, still reads as "no form"
# because mscore3's own MIDI import voice-splitting is based purely on
# LOCAL temporal overlap, not on which hand actually played a note - on
# a texture where the performer's two hands each jump by a full octave
# internally (confirmed directly from the user's own description of the
# first uploaded recording: left hand alternates two notes an octave
# apart, right hand alternates two notes an octave apart, e.g. Bb2/Bb4/
# Bb3/Bb5 repeating with the right hand's own upper note stepping down
# each cycle), mscore3's overlap-based splitter has no way to tell "a
# big leap because the SAME hand jumped an octave" from "a big leap
# because the OTHER hand just played" - both look identical from local
# timing alone, and empirically it picks essentially at random,
# producing the clef hopping a single-staff render showed. Pitch alone
# is genuinely ambiguous here too (confirmed directly: in this
# recording the left hand's own internal octave (46->58) and the gap
# between hands (58->70) are exactly the same size, 12 semitones), so
# neither "same voice = small time gap" nor "same voice = small pitch
# gap" works as a GLOBAL rule. What does work, confirmed directly
# against the real recording (see this function's own module-level
# delivery notes/test output): tracking a single ROLLING register
# boundary between the two hands, re-estimated from a wide local window
# of nearby notes (wide enough, +/-30 notes here, to still contain both
# hands' own notes even though each hand's own notes are sparse - a
# narrower +/-10 window flickered between the within-hand octave gap
# and the between-hands gap, since both are the same size locally) and
# smoothed heavily over time (so one ambiguous window doesn't yank the
# boundary - this is what makes the earlier single-staff version's
# per-note instability go away). This still isn't a perfect oracle (a
# boundary note sitting exactly on the gap can go either way), but it
# is stable, which is what "form" actually needed.
HAND_SPLIT_WINDOW = 30
HAND_SPLIT_MIN_GAP_SEMITONES = 5
HAND_SPLIT_SMOOTHING = 0.05


def separate_hands(quantized_notes):
    """Splits quantize_notes()'s own output into two lists (left_hand,
    right_hand) by a smoothed, locally-re-estimated register boundary -
    see this module's own delivery notes above for why a fixed global
    threshold or a per-note nearest-pitch/nearest-time rule both fail on
    a texture where each hand spans a full octave on its own. Returns
    (left_hand_notes, right_hand_notes), each a list of the same dicts
    quantize_notes() produced (unmodified, just partitioned)."""
    flat = sorted(quantized_notes, key=lambda n: (n["start_tick"], n["midi_note"]))
    if not flat:
        return [], []

    # Seed the rolling boundary from the OPENING of the recording alone
    # (its own median pitch) rather than a hardcoded value - keeps this
    # general-purpose across recordings in different registers/keys,
    # confirmed to give the identical split on the real sample as a
    # hand-picked seed did.
    seed_window = flat[:min(60, len(flat))]
    seed_pitches = sorted(n["midi_note"] for n in seed_window)
    boundary = seed_pitches[len(seed_pitches) // 2]

    left_hand, right_hand = [], []
    for i, note in enumerate(flat):
        lo = max(0, i - HAND_SPLIT_WINDOW)
        hi = min(len(flat), i + HAND_SPLIT_WINDOW + 1)
        window_pitches = sorted(set(n["midi_note"] for n in flat[lo:hi]))
        candidates = [
            (a + b) / 2
            for a, b in zip(window_pitches, window_pitches[1:])
            if b - a >= HAND_SPLIT_MIN_GAP_SEMITONES
        ]
        if candidates:
            # Prefer whichever candidate gap is closest to the CURRENT
            # boundary (continuity) rather than always the single
            # biggest gap - on this texture the within-hand octave gap
            # and the between-hands gap are often the same size, so
            # "biggest gap" alone would flip-flop between them; biasing
            # toward continuity keeps the boundary parked on whichever
            # gap it started on.
            nearest = min(candidates, key=lambda c: abs(c - boundary))
            boundary += HAND_SPLIT_SMOOTHING * (nearest - boundary)
        (left_hand if note["midi_note"] < boundary else right_hand).append(note)

    return left_hand, right_hand


def write_midi(notes, tempo_bpm, out_path, second_track_notes=None):
    """Writes a MIDI file with one track (if second_track_notes is
    None) or two tracks (one per hand, from separate_hands() above).
    Within a single track, MIDI itself has no notion of "voices", only
    a stream of note_on/note_off events in time order, so a chord is
    just several note_on messages at the same tick followed (whenever
    each pitch's own duration ends) by their note_off messages. Two
    tracks matters for engraving, not for MIDI semantics as such:
    confirmed directly that mscore3's own MIDI import merges two tracks
    of the same recording into ONE piano part with two STABLE staves
    (one per track) rather than re-splitting voices by its own overlap
    heuristic within a track - which is the whole point, see
    separate_hands()'s own docstring for why that heuristic was
    unreliable on this texture."""
    mid = mido.MidiFile(ticks_per_beat=TICKS_PER_BEAT)

    def build_track(track_notes, with_tempo):
        track = mido.MidiTrack()
        mid.tracks.append(track)
        if with_tempo:
            track.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(tempo_bpm), time=0))
        events = []
        for note in track_notes:
            on_tick = note["start_tick"]
            off_tick = note["start_tick"] + note["duration_ticks"]
            events.append((on_tick, 1, mido.Message("note_on", note=note["midi_note"], velocity=MIDI_VELOCITY, time=0)))
            events.append((off_tick, 0, mido.Message("note_off", note=note["midi_note"], velocity=0, time=0)))
        # note_off (sort key 0) before note_on (sort key 1) at the same
        # tick - lets a same-pitch rearticulation's off/on pair land
        # back to back without momentarily overlapping itself.
        events.sort(key=lambda e: (e[0], e[1]))
        prev_tick = 0
        for tick, _, msg in events:
            msg.time = tick - prev_tick
            track.append(msg)
            prev_tick = tick

    build_track(notes, with_tempo=True)
    if second_track_notes is not None:
        build_track(second_track_notes, with_tempo=False)

    mid.save(out_path)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("input_path")
    parser.add_argument("out_midi")
    parser.add_argument("out_timing_json")
    args = parser.parse_args()

    fd, wav_path = tempfile.mkstemp(suffix=".wav", prefix="transcribe_")
    os.close(fd)
    try:
        print(f"extracting audio from {args.input_path}...", flush=True)
        extract_wav(args.input_path, wav_path)

        y, sr = librosa.load(wav_path, sr=SAMPLE_RATE, mono=True)
        duration = len(y) / sr
        tempo = estimate_tempo(y, sr)
        print(f"{duration:.1f}s loaded, tempo~={tempo:.1f} BPM, transcribing...", flush=True)

        raw_notes = transcribe_notes(wav_path)
        if not raw_notes:
            print("error: no notes detected above the confidence threshold", file=sys.stderr)
            sys.exit(1)
        notes = suppress_harmonic_overtones(raw_notes)
        print(f"detected {len(raw_notes)} raw notes (confidence >= {MIN_NOTE_CONFIDENCE}), suppressed {len(raw_notes) - len(notes)} as likely harmonic overtones -> {len(notes)} notes", flush=True)
        if not notes:
            print("error: every detected note was suppressed as a harmonic overtone - nothing left to transcribe", file=sys.stderr)
            sys.exit(1)

        # Polyphony depth: the most notes sounding at any single instant
        # (a sweep-line over every [onset_sec, end_sec) span) - printed
        # so it's obvious at a glance whether this recording is actually
        # polyphonic (>1) or the richer model just found a cleaner
        # monophonic transcription than the old pyin-based approach did.
        sweep = sorted([(n["onset_sec"], 1) for n in notes] + [(n["end_sec"], -1) for n in notes])
        depth = max_depth = 0
        for _, delta in sweep:
            depth += delta
            max_depth = max(max_depth, depth)

        print(f"pitch range {min(n['midi_note'] for n in notes)}-{max(n['midi_note'] for n in notes)} (MIDI numbers), up to {max_depth} simultaneous after overtone suppression", flush=True)

        quantized = quantize_notes(notes, tempo)
        print(f"quantized to {len(quantized)} notes on a 1/{QUANTIZE_DIVISION}-beat grid at {tempo:.1f} BPM ({len(notes) - len(quantized)} dropped as zero-length after same-pitch overlap clipping)", flush=True)

        left_hand, right_hand = separate_hands(quantized)
        print(f"split into 2 hands/staves: {len(left_hand)} left-hand notes, {len(right_hand)} right-hand notes", flush=True)

        write_midi(left_hand, tempo, args.out_midi, second_track_notes=right_hand)
        print(f"wrote {args.out_midi}", flush=True)

        timing = {
            "tempo_bpm": tempo,
            "ticks_per_beat": TICKS_PER_BEAT,
            "source_duration_sec": duration,
            "notes": [{"onset_sec": n["onset_sec"], "start_tick": n["start_tick"], "midi_note": n["midi_note"]} for n in quantized],
        }
        with open(args.out_timing_json, "w", encoding="utf-8") as f:
            json.dump(timing, f, indent=2)
        print(f"wrote {args.out_timing_json}", flush=True)
    finally:
        os.remove(wav_path)


if __name__ == "__main__":
    main()
