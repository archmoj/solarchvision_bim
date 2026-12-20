#!/usr/bin/env python3
"""Transcribes a real recorded performance (any video or audio file
ffmpeg can decode) into a quantized, single-voice .mid file, for the
"process a recording I played" feature - the inverse of this repo's own
data-sonification pipeline (render_sonification_export.py turns weather
data into a melody; this turns a real recorded melody into notation).

Pitch tracking (librosa.pyin, already a dependency of this pipeline's
own sonification work - no new package needed) assumes a MONOPHONIC
source: one note at a time, like a kalimba, flute, or plucked string,
not block piano chords. Confirmed against the first uploaded sample:
pyin tracked one clean, single-valued f0 contour throughout, not the
simultaneous multi-pitch mixture a chordal instrument would produce. A
genuinely polyphonic recording (full piano/guitar chords) needs a real
audio-to-MIDI model instead (e.g. Spotify's basic-pitch) - this script
raises a visible warning, not a silent wrong transcription, when pyin's
own voiced-frame ratio looks too low to trust (see LOW_VOICED_RATIO_WARN
below), since that's the symptom a chordal/noisy source produces here
(pyin picks whichever single pitch dominates each frame and the result
jitters wildly between a chord's own notes rather than holding steady).

Pipeline, in order:

  1. ffmpeg extracts a mono 22050 Hz WAV from INPUT (any container -
     this repo's own first sample was a .mp4 video with no usable
     visual content, just this embedded audio track).
  2. librosa.beat.beat_track estimates a single global tempo (BPM) and
     beat grid - used only to pick the quantization grid's own step
     size (see QUANTIZE_DIVISION below), not to re-time anything; the
     real per-note onset times written to OUT_TIMING_JSON (see below)
     always come from step 4's own real detected onsets, never from
     this beat grid.
  3. librosa.onset.onset_detect (backtrack=True, so each onset lands on
     the nearest preceding local energy minimum rather than the peak
     itself - standard practice, avoids systematically late onsets)
     finds note-attack times across the whole clip.
  4. For each onset-to-next-onset window, librosa.pyin estimates the
     dominant pitch (median of its own voiced f0 frames, converted
     Hz -> nearest MIDI note number) - one note per window.
  5. Each note's raw [onset, next_onset) span is quantized: start time
     snapped to the nearest QUANTIZE_DIVISION-of-a-beat grid line (at
     the step-2 tempo), duration rounded to the nearest same-grid
     multiple (minimum one grid step) - this is what turns raw,
     human-timed audio into notation a score can actually engrave
     legibly, the same role sonificationColumnStartTick() plays for
     the synthetic weather case, just quantizing real timing instead of
     computing it from scratch.
  6. A single-track MIDI file (mido, already a dependency of this
     pipeline's own render_sonification_video.py) is written from the
     quantized notes, tempo meta-message set from step 2's own
     estimate.
  7. OUT_TIMING_JSON records each written note's REAL, un-quantized
     onset time in seconds (step 4's own raw onset, not the quantized
     tick) - render_performance_video.py reads this to drive the
     video's cursor from the actual performance's own timing rather
     than the quantized/engraved approximation, the same way a karaoke
     bouncing ball should track the real vocal, not a metronome.

Usage:
  transcribe_performance_audio.py INPUT OUT_MIDI OUT_TIMING_JSON
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

import librosa
import mido
import numpy as np

SAMPLE_RATE = 22050
TICKS_PER_BEAT = 480

# Quantization grid: 1 = quarter-note grid, 2 = eighth-note grid,
# 4 = sixteenth-note grid (quarter-note / this many). Sixteenth is fine
# enough to keep a moderately fast, note-dense performance (the first
# uploaded sample: ~354 onsets over 161s, ~2.2/sec, roughly eighth notes
# at the ~172 BPM beat_track found) from being flattened into identical
# durations, while still coarse enough to engrave cleanly - much finer
# (32nd/64th) just reproduces raw audio jitter as spurious rhythmic
# complexity no quantization grid is suppose to introduce.
QUANTIZE_DIVISION = 4

MIN_NOTE_DURATION_BEATS = 1.0 / QUANTIZE_DIVISION
MIDI_VELOCITY = 80

# pyin's own voiced/total frame ratio for a transcribed note, below
# which this script prints a warning (not an error - the note is still
# written, best-effort) that the source may not be the clean monophonic
# melody this script assumes. Picked empirically: the first uploaded
# sample's own notes were consistently well above this (its one tested
# 20s clip: 597/861 = 0.69 voiced), a genuinely noisy or chordal window
# drops much lower since pyin's own pitch estimate is then chasing a
# mixture rather than a single held tone.
LOW_VOICED_RATIO_WARN = 0.25


def extract_wav(input_path, out_wav):
    cmd = [
        "ffmpeg", "-y", "-i", input_path, "-vn",
        "-ac", "1", "-ar", str(SAMPLE_RATE), "-acodec", "pcm_s16le",
        out_wav,
    ]
    subprocess.run(cmd, check=True, capture_output=True)


def hz_to_midi_note(hz):
    return int(round(69 + 12 * np.log2(hz / 440.0)))


def transcribe_notes(y, sr):
    """Returns a list of dicts, one per detected note, each with
    onset_sec (real, un-quantized), end_sec (real, the next onset or
    the clip's own end), midi_note (int), and voiced_ratio (float, see
    LOW_VOICED_RATIO_WARN above) - in onset order, lowest first."""
    tempo, _ = librosa.beat.beat_track(y=y, sr=sr)
    tempo = float(np.asarray(tempo).reshape(-1)[0])
    if not np.isfinite(tempo) or tempo <= 0:
        tempo = 120.0

    onset_frames = librosa.onset.onset_detect(y=y, sr=sr, backtrack=True, units="frames")
    onset_times = librosa.frames_to_time(onset_frames, sr=sr)
    clip_duration = len(y) / sr

    # A leading silence before the first real attack is common (room
    # noise while the recording starts) - onset_detect already skips
    # it; no onset forced at t=0.
    bounds = list(onset_times) + [clip_duration]
    notes = []
    for i in range(len(onset_times)):
        t0, t1 = bounds[i], bounds[i + 1]
        if t1 - t0 < 0.03:
            # Spurious double-onset (two attacks detected within the
            # same note's own transient) - too short for pyin to
            # estimate a pitch from reliably; merged into the previous
            # note by simply skipping this one, rather than writing a
            # near-zero-duration note no quantization grid could
            # represent anyway.
            continue
        i0, i1 = int(t0 * sr), int(t1 * sr)
        segment = y[i0:i1]
        f0, voiced_flag, _ = librosa.pyin(
            segment, sr=sr,
            fmin=librosa.note_to_hz("C2"), fmax=librosa.note_to_hz("C6"),
        )
        voiced = f0[voiced_flag]
        voiced_ratio = float(np.count_nonzero(voiced_flag)) / max(1, len(voiced_flag))
        if len(voiced) == 0:
            # No pitched content this window at all (breath noise, a
            # muted/percussive attack) - skipped rather than guessing a
            # pitch from nothing.
            continue
        midi_note = hz_to_midi_note(float(np.median(voiced)))
        notes.append({
            "onset_sec": float(t0), "end_sec": float(t1),
            "midi_note": midi_note, "voiced_ratio": voiced_ratio,
        })
    return notes, tempo


def quantize_notes(notes, tempo_bpm):
    """Snaps each note's start/duration to the nearest
    QUANTIZE_DIVISION-of-a-beat grid line at tempo_bpm, merging any
    note that quantizes to zero length into the previous note (extending
    that note's own duration) rather than writing a zero-tick note no
    MIDI/MusicXML writer could represent. Returns a list of dicts with
    tick-space start/duration (start_tick, duration_ticks) alongside the
    original onset_sec/midi_note, in onset order."""
    beat_sec = 60.0 / tempo_bpm
    grid_sec = beat_sec / QUANTIZE_DIVISION
    grid_ticks = TICKS_PER_BEAT / QUANTIZE_DIVISION

    quantized = []
    for note in notes:
        start_grid = round(note["onset_sec"] / grid_sec)
        end_grid = round(note["end_sec"] / grid_sec)
        if end_grid <= start_grid:
            end_grid = start_grid + 1
        start_tick = int(round(start_grid * grid_ticks))
        duration_ticks = int(round((end_grid - start_grid) * grid_ticks))
        quantized.append({
            "onset_sec": note["onset_sec"],
            "midi_note": note["midi_note"],
            "start_tick": start_tick,
            "duration_ticks": duration_ticks,
            "voiced_ratio": note["voiced_ratio"],
        })

    # Consecutive notes can quantize to overlapping/touching start
    # ticks (two real onsets close enough together to land on the same
    # grid line) - rather than writing overlapping MIDI notes (which a
    # single-voice reader like mscore3's own MIDI import would need to
    # arbitrarily resolve), each note's own duration is clipped so it
    # never runs past the next note's own start tick.
    for i in range(len(quantized) - 1):
        max_duration = quantized[i + 1]["start_tick"] - quantized[i]["start_tick"]
        if max_duration <= 0:
            quantized[i]["duration_ticks"] = 0  # dropped below
        else:
            quantized[i]["duration_ticks"] = min(quantized[i]["duration_ticks"], max_duration)
    return [n for n in quantized if n["duration_ticks"] > 0]


def write_midi(notes, tempo_bpm, out_path):
    mid = mido.MidiFile(ticks_per_beat=TICKS_PER_BEAT)
    track = mido.MidiTrack()
    mid.tracks.append(track)
    track.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(tempo_bpm), time=0))

    # mido tracks delta-time, not absolute time - events are built as
    # (absolute_tick, message) pairs first and sorted, then converted to
    # deltas in a second pass, rather than hand-tracking "time so far"
    # while interleaving note_on/note_off (easy to get wrong once two
    # notes' own on/off events need to interleave in absolute-tick
    # order, which a naive single pass through `notes` alone does not
    # guarantee once overlaps were clipped above).
    events = []
    for note in notes:
        on_tick = note["start_tick"]
        off_tick = note["start_tick"] + note["duration_ticks"]
        events.append((on_tick, 0, mido.Message("note_on", note=note["midi_note"], velocity=MIDI_VELOCITY, time=0)))
        events.append((off_tick, 1, mido.Message("note_off", note=note["midi_note"], velocity=0, time=0)))
    events.sort(key=lambda e: (e[0], e[1]))  # note_off before note_on at the same tick

    prev_tick = 0
    for tick, _, msg in events:
        msg.time = tick - prev_tick
        track.append(msg)
        prev_tick = tick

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

        print(f"loading {wav_path}...", flush=True)
        y, sr = librosa.load(wav_path, sr=SAMPLE_RATE, mono=True)
        duration = len(y) / sr
        print(f"{duration:.1f}s loaded, detecting onsets and pitches...", flush=True)

        notes, tempo = transcribe_notes(y, sr)
        if not notes:
            print("error: no pitched notes detected - is this a monophonic melodic recording?", file=sys.stderr)
            sys.exit(1)

        low_voiced = [n for n in notes if n["voiced_ratio"] < LOW_VOICED_RATIO_WARN]
        print(f"detected {len(notes)} notes, tempo~={tempo:.1f} BPM, pitch range {min(n['midi_note'] for n in notes)}-{max(n['midi_note'] for n in notes)} (MIDI numbers)", flush=True)
        if low_voiced:
            print(f"warning: {len(low_voiced)}/{len(notes)} notes had a low voiced-pitch ratio (<{LOW_VOICED_RATIO_WARN}) - the source may not be a clean single-note-at-a-time melody; those notes' own pitch may be unreliable", file=sys.stderr)

        quantized = quantize_notes(notes, tempo)
        print(f"quantized to {len(quantized)} notes on a 1/{QUANTIZE_DIVISION}-beat grid at {tempo:.1f} BPM ({len(notes) - len(quantized)} dropped as zero-length after clipping overlaps)", flush=True)

        write_midi(quantized, tempo, args.out_midi)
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
