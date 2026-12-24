#!/usr/bin/env python3
"""Transcribes a real recorded performance (any video or audio file
ffmpeg can decode) into a quantized, POLYPHONIC .mid file, for the
"process a recording I played" feature - the inverse of this repo's own
data-sonification pipeline (render_sonification_export.py turns weather
data into a melody; this turns a real recorded melody - chords included
- into notation).

Pitch/onset detection uses ByteDance's high-resolution piano
transcription model (github.com/bytedance/piano_transcription, MIT,
free and open source - installed as the piano_transcription_inference
PyPI package) rather than Spotify's basic-pitch, which this script used
until this backend swap, or librosa's pyin, which an even earlier
version used.

This is the SECOND backend swap, not the first: pyin estimates one
dominant pitch per analysis window, so it collapses a real chord into
whichever single pitch happens to dominate it - confirmed directly
against the first uploaded sample, where simultaneous-note sweeping
showed up to 9 genuinely simultaneous notes at once, which a single-f0
tracker cannot represent at all. basic-pitch fixed that (independent,
freely-overlapping note events - the natural representation for a
chord), but had its own real, measured ceiling: confirmed directly by
round-tripping this repo's own climate-sonification ground-truth
exports back through the full pipeline and comparing against their own
known source, basic-pitch (even after this module's own onset-grid and
minimum_note_length fixes, both documented further down) recalled only
87.5% of Chord3-mode's 3-note-chord ground truth (62.4% exact-pitch
among matched) and 78.5% of Overlaid-mode's two-overlapping-voices
ground truth (74.0% exact-pitch among matched), against a near-perfect
99.7%/98.4% on monophonic Absolute-mode material in the same run - a
general-purpose model's own raw polyphonic-detection ceiling on
genuinely stacked/overlapping material, not a flaw in this module's own
quantization logic (which was independently verified correct via the
same ground truth - see estimate_onset_grid()'s own docstring).
ByteDance's model is piano-specialized (trained and benchmarked
specifically on the MAESTRO piano dataset) and, run through the exact
same downstream pipeline against the same three ground-truth fixtures,
recovered 99.8%/98.6%/98.7% recall and 99.8%/99.1%/95.3% exact-pitch-
among-matched on Absolute/Chord3/Overlaid respectively - closing almost
all of that gap, especially on the stacked/overlapping material that
was basic-pitch's specific weak point. There is no fallback to
basic-pitch left in this module; it was a strictly worse backend on
every fixture tested.

This model's pretrained checkpoint (~165MB, hosted on Zenodo by the
paper's own authors: https://zenodo.org/records/4034264) predates
PyTorch's current torch.load() default of weights_only=True (new as of
PyTorch 2.6) - it isn't in the newer "zipfile" checkpoint format that
default can safely unpickle, so loading it with today's PyTorch
defaults raises an UnpicklingError. transcribe_notes() below works
around this by patching torch.load to default to weights_only=False for
the duration of the model-loading call only - safe here because this is
the paper authors' own official, published research checkpoint, not
arbitrary/untrusted input. piano_transcription_inference downloads and
caches this checkpoint itself (to ~/piano_transcription_inference_data/)
the first time PianoTranscription() is constructed, so the very first
run of this script pays a one-time download on top of the model-load
cost; every run after that is local. Inference runs on CPU by default
(no GPU required) at roughly 0.5-0.6x real-time - confirmed directly:
~42-44s to transcribe each of the three ~75s ground-truth fixtures used
above.

Pipeline, in order:

  1. ffmpeg extracts a mono WAV from INPUT (any container - this repo's
     first sample was a .mp4 video with no usable visual content, just
     this embedded audio track) at SAMPLE_RATE (16000 Hz, this model's
     own expected input rate).
  2. transcribe_notes() runs the actual transcription (piano_
     transcription_inference's PianoTranscription.transcribe(),
     re-reading its own written MIDI output with pretty_midi): every
     detected note comes back as (onset_sec, end_sec, midi_pitch,
     velocity) - MANY of these
     can legitimately overlap in time (a real chord), unlike this
     script's own first, monophonic version. velocity (0-127, rescaled
     to 0-1) stands in for this module's own "confidence" field, used
     only by suppress_harmonic_overtones()'s own relative stronger/
     weaker comparison - see MIN_NOTE_CONFIDENCE's own removal note
     below for why no absolute floor is applied on it.
  3. estimate_onset_grid() looks at those same detected notes' own
     onsets and works out the quantization grid's own step size directly
     from them (see its own docstring for why this REPLACED an earlier
     version that instead ran librosa.beat.beat_track on the raw audio
     waveform - confirmed directly to badly misjudge non-percussive,
     mechanically regular material, which corrupted quantization badly
     enough to turn what was then basic-pitch's own 93-96%-accurate raw
     detections into as little as 19% correct).
  4. Each note's raw [start, end) span is quantized independently:
     start time snapped to the nearest multiple of step 3's own grid
     size, duration rounded to the nearest same-grid multiple (minimum
     one grid step) - turning raw, human-timed audio into notation a
     score can actually engrave legibly, the same role
     sonificationColumnStartTick() plays for the synthetic weather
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
     onset second (step 2's own raw start_sec, not the quantized tick)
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

SAMPLE_RATE = 16000  # ByteDance piano_transcription_inference's own expected input rate
TICKS_PER_BEAT = 480

# NOTE ON QUANTIZATION GRID SIZE: this used to be a fixed constant here
# (QUANTIZE_DIVISION, "N steps per beat" at a separately librosa-
# estimated tempo) - removed entirely, not just retuned, after it was
# confirmed to be the root cause of a real correctness bug: a bad tempo
# estimate (librosa.beat.beat_track, built for human-tapping-tempo in
# percussive music, badly misjudges a mechanically regular, non-
# percussive source - confirmed directly: 95.7 BPM guessed against an
# exact, known 60 BPM on this repo's own climate-sonification export)
# produced a quantization grid several times coarser than the music's
# own real note spacing, silently smearing distinct notes onto the same
# tick even though the backend's own raw detection (basic-pitch at the
# time this was found/fixed) was 93-96% accurate before that
# quantization step corrupted it. See
# estimate_onset_grid()'s own docstring for the replacement: the grid
# size is now estimated directly from the actual detected note onsets,
# with no separate "tempo" detour at all. NOTATED_STEPS_PER_BEAT below
# (used only for the written tempo label/how fine noteheads look, not
# for correctness) is this file's only remaining fixed constant in this
# area.

MIDI_VELOCITY = 80

# MIN_NOTE_CONFIDENCE (an absolute floor on basic-pitch's own per-note
# "amplitude" confidence, below which a detected note was dropped before
# quantization) existed because basic-pitch's own confidence was a
# smooth, unimodal distribution with no natural gap to threshold on,
# used as a gentle backstop for its weakest tail - suppress_harmonic_
# overtones() below targeted the much larger, more specific source of
# clutter directly. Removed (not just retuned) with the switch to
# ByteDance's model: its raw over-detection rate against ground truth is
# already low (24/600, 15/231, 94/1246 extra notes on the Absolute/
# Chord3/Overlaid fixtures respectively - 4-8%, not basic-pitch's much
# larger excess) and its velocity-derived confidence proxy (see
# transcribe_notes()) shows the same kind of smooth, ungappy spread
# basic-pitch's confidence had (median 85-90, no separate low-confidence
# cluster) - so an absolute floor here would risk dropping genuinely
# quiet real notes without reliably catching noise, for no measured
# benefit (confirmed by the recall/exact-pitch numbers already matching
# or beating basic-pitch's own on every fixture with no floor applied at
# all). suppress_harmonic_overtones()'s own RELATIVE confidence
# comparison (is this note a much weaker simultaneous overtone of a
# stronger one) is unaffected and still runs on the velocity proxy.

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

    This exists because a transcription model run on a real acoustic
    recording (as opposed to a clean synthesized/MIDI-rendered one)
    measurably picks up a note's own natural overtones as separate note
    events: checked directly on the first real sample (back when this
    module used basic-pitch as its backend), 61% of its own 772 raw
    detections were an overlapping, weaker note sitting at one of these
    harmonic-series intervals above some other, stronger note -
    consistent with overtone bleed, not a performance that's genuinely
    two-thirds harmony. Left unfiltered, this is what made an early
    rendered score look implausibly dense and cluttered rather than
    reflecting what was actually played. Left in place after the switch
    to ByteDance's model as a harmless no-op guard: on all three
    ground-truth fixtures it now finds nothing to suppress (that
    backend's own raw output doesn't exhibit this overtone-bleed
    pattern), but a real acoustic recording could still show it, so this
    stays rather than being removed on the strength of the synthetic
    fixtures alone."""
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


# How many quantization grid steps make up one notated quarter-note
# beat, for ENGRAVING/display purposes only (the written tempo-BPM
# label and how fine the noteheads look) - no longer used to derive the
# grid itself (see estimate_onset_grid()'s own docstring for why that
# used to be backwards and is the whole reason this existed). 4 = the
# grid is notated as sixteenth notes.
NOTATED_STEPS_PER_BEAT = 4

# A note-onset-grid candidate is accepted if its mean absolute residual
# (real seconds, not normalized by the candidate's own size) is below
# this budget - representing the backend's own intrinsic onset-timing
# jitter, confirmed directly (see estimate_onset_grid()'s own docstring)
# to sit around 10-20ms on clean synthetic material; comfortably above
# that but still tight enough to reject a grid several times too coarse
# for the data (which gives residuals an order of magnitude larger,
# confirmed directly too).
GRID_RESIDUAL_BUDGET_SEC = 0.02

# How much finer than the bare theoretical minimum (see the long comment
# inside estimate_onset_grid() about why a candidate's precision
# requirement is independent of the candidate's own size) the candidate
# search resolution is made, so a real recording's ordinary per-note
# jitter doesn't eat the whole safety margin. MAX_GRID_CANDIDATES bounds
# the worst case (very long recordings) so this stays a sub-second call;
# MIN_GRID_CANDIDATES keeps short/sparse recordings from degrading below
# this module's original, already-validated search density.
GRID_SEARCH_SAFETY_FACTOR = 3.0
MIN_GRID_CANDIDATES = 600
MAX_GRID_CANDIDATES = 60000
# Caps the size of the (candidates x events) residual matrix computed at
# once, so a long/dense recording can't blow up memory - processed in
# chunks instead (see the loop below).
MAX_RESIDUAL_MATRIX_ELEMENTS = 20_000_000


def estimate_onset_grid(onset_times_sec):
    """Replaces this script's own first version's estimate_tempo(y, sr)
    (librosa.beat.beat_track on the raw audio waveform) with an
    estimator that works directly off the backend's OWN detected note
    onsets instead (basic-pitch at the time this was found/fixed; this
    module has since switched to ByteDance's piano-specialized model,
    but this function is backend-agnostic - it only ever looks at a
    plain list of onset seconds) - confirmed directly to be necessary,
    not just a style preference: beat_track is built to find a human-
    tapping-along tempo in real, percussively-accented music, and on a
    non-percussive, mechanically regular source (this repo's own
    climate-sonification export, played back as a clean MIDI rendering)
    it mis-estimated 95.7 BPM against a real, exact 60 BPM - not a small
    error, almost a 3:2 ratio off. Because quantize_notes()'s own grid
    size used to be DERIVED from that tempo (grid =
    60/(tempo*QUANTIZE_DIVISION)) rather than estimated on its own
    merits, a bad tempo guess directly became a bad, too-coarse
    quantization grid - confirmed directly to corrupt even basic-pitch's
    own near-perfect raw detections (93-96% correct within 30-80ms
    before quantization) down to as low as 19% exact matches after,
    because distinct, closely-spaced real notes (0.125s apart in that
    sample - 8 notes per beat) were landing on the same or an adjacent
    tick of a grid sized for a beat nearly 60% too fast.

    This function instead treats the grid itself as the thing to find
    directly from the note data, with no "tempo" detour: it searches a
    dense, log-spaced set of candidate grid step sizes (from ~30ms up to
    a bit past the shorter onset-to-onset gaps actually observed) and,
    for each, snaps every onset to the nearest multiple of that step
    (from a fixed anchor at t=0 - a single global anchor, not a running
    sum, specifically to AVOID compounding rounding error note-by-note
    over a long piece; confirmed directly that a running/local-
    accumulation version compounds a single bad rounding into a
    permanent drift, while anchoring every note independently against
    the same fixed origin does not), and measures the mean ABSOLUTE
    residual (real seconds, not divided by the candidate's own size -
    confirmed directly that a normalized/relative residual is a broken
    metric here, since it trivially favors arbitrarily fine candidates:
    residual shrinks roughly in step with the candidate itself even when
    the candidate is a meaningless sub-fraction of the real grid, so
    dividing by it erases the very signal being measured). Among every
    candidate whose mean absolute residual is within
    GRID_RESIDUAL_BUDGET_SEC, it returns the LARGEST (coarsest) one
    (Occam's razor - an exact integer fraction of the true grid, like
    1/2 or 1/3 of it, ALSO fits the data acceptably well by construction,
    so the search would otherwise drift to an arbitrarily fine, overly-
    fussy grid for no benefit; a true multiple of the real grid, like 2x
    or 3x it, fails outright, since half the real notes would then sit
    squarely between grid lines - confirmed directly on the climate-
    sonification sample: candidates within 0.5% of the true 0.125s grid
    stood out with a residual 2-3x lower than their immediate neighbors,
    and the chosen candidate landed within 0.05% of the true value).

    Falls back to the single best (lowest-residual) candidate if none
    meet the budget (e.g. too few/too irregular onsets to pin down a
    grid confidently), and to a fixed, musically unremarkable default
    (0.25s - a 120 BPM quarter note) if there's not even enough data for
    that (fewer than 2 distinct onsets).

    Candidate search resolution matters more than it looks. Because
    every onset is snapped against a SINGLE fixed global anchor (see
    above), a candidate that's off from the true grid by a tiny relative
    fraction eps accumulates absolute drift of roughly
    (onset_span_sec * eps) by the far end of the recording - note this
    is independent of the candidate's own size, since
    (span/candidate_size) cycles each contributing candidate_size*eps of
    drift multiply back out to span*eps regardless of candidate_size.
    So the true grid's "good enough to pass budget" zone can be
    EXTREMELY narrow in relative terms for a long recording or a sparse
    (large-step) grid, even though it's easily satisfied at the exact
    right value - confirmed directly on this repo's own chord3/overlaid
    sonification exports (72 and 576 true events over ~71-75s): the
    naive, direct-from-the-first-version 600-candidate log-spaced sweep
    completely missed the true grid (1.0s and 0.125s respectively),
    landing on an unrelated ~90ms/~83ms instead, purely because no
    candidate in that sweep happened to fall inside the true grid's own
    narrow basin (measured directly to be on the order of a few hundred
    MICROseconds wide there) - while a sufficiently dense, targeted
    sweep recovers both almost exactly (0.01-0.04% error). The number of
    candidates needed to reliably land inside that basin scales with
    recording duration (not grid size), so it's computed per-call from
    the actual onset span rather than hard-coded; GRID_SEARCH_SAFETY_FACTOR
    gives that some headroom beyond the bare theoretical minimum, since
    real recordings also carry their own per-note timing jitter on top.
    This is exactly as validated on the monophonic climate-sonification
    sample and the real piano recording in this module's original
    version - this is a resolution fix, not a behavior change, and both
    of those continue to land within 0.02-0.05% of their previously-
    confirmed values."""
    events = []
    for t in sorted(onset_times_sec):
        # Collapse near-simultaneous onsets (a chord) into one event
        # time - they constrain the SAME grid line, not two data points
        # 10ms apart.
        if not events or t - events[-1] > 0.01:
            events.append(t)
    if len(events) < 2:
        return 0.25

    events = np.asarray(events, dtype=float)
    rel = events - events[0]
    span_sec = max(float(rel[-1]), 1.0)

    iois = np.diff(events)
    iois = iois[iois > 0.02]
    shortest_typical_ioi = np.percentile(iois, 10) if len(iois) else 0.25

    low, high = 0.03, max(shortest_typical_ioi * 2.2, 0.08)
    needed_relative_step = GRID_RESIDUAL_BUDGET_SEC / (span_sec * GRID_SEARCH_SAFETY_FACTOR)
    n_candidates = int(np.ceil(np.log(high / low) / np.log(1 + needed_relative_step)))
    n_candidates = int(np.clip(n_candidates, MIN_GRID_CANDIDATES, MAX_GRID_CANDIDATES))
    candidates = np.geomspace(low, high, n_candidates)

    # Vectorized, chunked residual computation: candidates x events can
    # be a large matrix for a long/dense recording, so it's computed in
    # bounded-size batches rather than all at once.
    chunk = max(1, MAX_RESIDUAL_MATRIX_ELEMENTS // max(len(rel), 1))
    residuals = np.empty(len(candidates), dtype=float)
    for start in range(0, len(candidates), chunk):
        block = candidates[start:start + chunk]
        snapped = np.round(rel[None, :] / block[:, None]) * block[:, None]
        residuals[start:start + chunk] = np.mean(np.abs(rel[None, :] - snapped), axis=1)

    within_budget = candidates[residuals < GRID_RESIDUAL_BUDGET_SEC]
    if len(within_budget):
        return float(within_budget.max())
    return float(candidates[np.argmin(residuals)])


# basic-pitch's own minimum_note_length parameter (and the MIN_NOTE_
# LENGTH_MS=90.0 constant this module used to tune it to, after a long,
# carefully-bisected investigation into a half-grid regression it could
# trigger on sparse material - see this module's git history for the
# full writeup if that's ever needed again) no longer applies: ByteDance's
# model exposes no equivalent parameter, and doesn't need one - its own
# raw recall against ground truth (99.8%/98.6%/98.7% on Absolute/Chord3/
# Overlaid) already exceeds basic-pitch's best achieved AFTER that
# tuning (99.7%/87.5%/78.5%) with no retuning at all.


def transcribe_notes(wav_path):
    """Returns a list of dicts, one per detected note, each with
    onset_sec/end_sec (real, un-quantized), midi_note (int), and
    confidence (float, 0-1 - see below) - NOT necessarily in onset
    order, and NOT necessarily non-overlapping (several can share or
    straddle the same time span - a real chord).

    Runs ByteDance's high-resolution piano transcription model
    (piano_transcription_inference, see this module's own top-level
    docstring for why this backend and not basic-pitch or pyin).
    Imported lazily, inside this function rather than at module level,
    so --help and argument-parsing errors don't pay this model's own
    (multi-second, plus a possible first-run checkpoint download)
    loading cost, and so this module's own other functions (used
    directly by a test, say) don't require it to be importable at all.

    The model itself has no notion of a per-note "confidence" the way
    basic-pitch did - it returns a committed note list, not a
    posteriorgram with per-note amplitudes. Each note's own MIDI
    velocity (0-127, from the model's own velocity-regression head) is
    rescaled to 0-1 and used as a stand-in confidence, for
    suppress_harmonic_overtones()'s own RELATIVE stronger/weaker
    comparison only - see MIN_NOTE_CONFIDENCE's own removal note above
    for why no absolute floor is applied on it here.
    """
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        import torch

        # See this module's own top-level docstring: this checkpoint
        # predates PyTorch's current weights_only=True torch.load()
        # default, and is a trusted, official research release, so
        # patching the default back to False here (for the duration of
        # this function only - not a global, permanent change) is safe.
        _orig_torch_load = torch.load

        def _patched_torch_load(*args, **kwargs):
            kwargs.setdefault("weights_only", False)
            return _orig_torch_load(*args, **kwargs)

        torch.load = _patched_torch_load
        try:
            import pretty_midi
            from piano_transcription_inference import PianoTranscription, sample_rate as model_sample_rate

            print("loading ByteDance piano-transcription model (first run also downloads its ~165MB checkpoint)...", flush=True)
            transcriptor = PianoTranscription(device="cpu")

            audio, _ = librosa.load(wav_path, sr=model_sample_rate, mono=True)

            fd, raw_midi_path = tempfile.mkstemp(suffix=".mid", prefix="bytedance_raw_")
            os.close(fd)
            try:
                print("running ByteDance transcription...", flush=True)
                transcriptor.transcribe(audio, raw_midi_path)
                pm = pretty_midi.PrettyMIDI(raw_midi_path)
                notes = []
                for instrument in pm.instruments:
                    for note in instrument.notes:
                        notes.append({
                            "onset_sec": float(note.start), "end_sec": float(note.end),
                            "midi_note": int(note.pitch), "confidence": float(note.velocity) / 127.0,
                        })
            finally:
                os.remove(raw_midi_path)
        finally:
            torch.load = _orig_torch_load

    notes.sort(key=lambda n: n["onset_sec"])
    return notes


def quantize_notes(notes, grid_sec):
    """Snaps each note's start to the nearest multiple of grid_sec (as
    estimated directly from the notes' own onsets by
    estimate_onset_grid() - see its own docstring for why this no
    longer goes through a separately-estimated "tempo" at all), then
    groups every note landing on the same grid line into one BLOCK CHORD
    EVENT sharing one duration. Returns a list of dicts with tick-space
    start/duration (start_tick, duration_ticks) alongside the original
    onset_sec/midi_note.

    This block-chord simplification (first tried without it - see this
    function's own git history/the surrounding delivery notes) matters
    for a very concrete, confirmed-by-testing reason: mscore3's own MIDI
    import does NOT render arbitrary overlapping notes as stacked
    noteheads in one voice - it only does that for notes sharing BOTH
    the same start AND the same duration. Any two notes that merely
    OVERLAP (one starts partway through another's own sustain, which is
    exactly what any transcription backend's own independently-estimated
    per-note end times produce) get split across SEPARATE VOICES/STAVES
    instead
    (confirmed directly: the first real polyphonic sample, quantized
    with each note keeping its own independently-estimated duration,
    came back from mscore3 as a wild 8 voices across 2 staves, most of
    it rest-padding - unreadable, and not what "a few chords in a
    score" means to anyone). Forcing every simultaneous cluster to share
    one duration (this cluster's own longest member's duration, clipped
    so it never runs into the NEXT cluster) guarantees mscore3 never has
    a reason to split voices: at every instant there is either silence
    or exactly one chord, the textbook single-voice case."""
    grid_ticks = TICKS_PER_BEAT / NOTATED_STEPS_PER_BEAT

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


# The user's own requirement, raised in two steps: first that the
# engraved score should never show a note finer than an eighth (no
# 16th, 32nd or 64th - quantize_notes() above already floors every note
# to ITS OWN finest grid step, a 16th, since grid_ticks = TICKS_PER_BEAT
# / NOTATED_STEPS_PER_BEAT = 480/4, which is exactly why 16ths got
# through untouched even with that floor in place), then - once that
# was confirmed working - that eighth notes should go too, leaving
# quarter-note-or-longer as the floor. Trying to control either of
# these through mscore3 itself (its -M/--midi-operations file, and the
# io/midi/shortestNote QSettings key found in the binary) was tested
# directly and confirmed to do nothing in headless "-o" convert mode -
# traced with strace to show it never even opens a preferences file in
# that mode - so this has to be enforced on OUR side of the MIDI we
# hand mscore3, not mscore3's.
# This second pass re-quantizes quantize_notes()'s own output onto a
# grid as wide as one full beat/a quarter note (not the quarter-beat/
# 16th grid quantize_notes() itself used), so no onset or duration
# boundary - start or end - can land anywhere finer than this floor.
# That's deliberately wider than just flooring each note's own
# DURATION: a note whose START already sits off the chosen grid can
# still force mscore3 to engrave a tied eighth/16th fragment at the
# surrounding beat boundary even once its duration alone is at or above
# the floor - re-snapping START positions too, onto the same coarser
# grid, is what actually rules that out. This is a real tradeoff, not a
# free cleanup: on the real recording used to pick the default,
# flooring to a quarter note stretches roughly 15% of the notes (the
# ones genuinely eighth-note length), losing that finer rhythm rather
# than just mopping up stray artifacts (an eighth-note floor only
# affected ~2% of notes there). Quarter is still the default - most
# performances transcribe cleaner read that way - but --min-note-
# duration eighth is available for a recording with real, intended
# eighth-note rhythm worth keeping. Either way this is a blanket floor
# rather than a more selective same-pitch-only merge.
NOTATED_DURATION_TICKS_BY_NAME = {
    "quarter": int(TICKS_PER_BEAT),
    "eighth": int(TICKS_PER_BEAT) // 2,
}
MIN_NOTATED_DURATION_TICKS = NOTATED_DURATION_TICKS_BY_NAME["quarter"]


def enforce_minimum_notated_duration(quantized_notes, min_ticks=MIN_NOTATED_DURATION_TICKS):
    """Re-quantizes quantize_notes()'s own output onto a grid `min_ticks`
    wide (see this constant's own comment above for why quarter-note
    width specifically). Re-runs the exact same per-tick clustering
    quantize_notes() itself uses (same-pitch dedup by confidence, shared
    duration clipped to the next cluster, floored to one grid step) on
    quantize_notes()'s own output, just keyed to this wider grid instead
    of its original one."""
    by_tick = {}
    for note in quantized_notes:
        tick = int(round(note["start_tick"] / min_ticks)) * min_ticks
        bucket = by_tick.setdefault(tick, {})
        existing = bucket.get(note["midi_note"])
        if existing is None or note["confidence"] > existing["confidence"]:
            bucket[note["midi_note"]] = note

    sorted_ticks = sorted(by_tick.keys())
    result = []
    for i, tick in enumerate(sorted_ticks):
        members = list(by_tick[tick].values())
        next_tick = sorted_ticks[i + 1] if i + 1 < len(sorted_ticks) else None
        shared_duration = max(m["duration_ticks"] for m in members)
        # Round to the nearest multiple of min_ticks too, not just floor
        # the minimum - a duration that's already above min_ticks but
        # NOT itself a clean multiple of it (e.g. 360 ticks: one and a
        # half eighths, inherited from quantize_notes()'s own 16th-note
        # grid) still needs a 16th somewhere to notate - a dotted eighth
        # tied to a 16th, say. Rounding closes that gap.
        shared_duration = int(round(shared_duration / min_ticks)) * min_ticks
        shared_duration = max(shared_duration, min_ticks)  # never below one (coarser) grid step
        if next_tick is not None:
            shared_duration = min(shared_duration, next_tick - tick)
        for m in members:
            result.append({
                "onset_sec": m["onset_sec"], "midi_note": m["midi_note"],
                "start_tick": tick, "duration_ticks": shared_duration,
                "confidence": m["confidence"],
            })

    result.sort(key=lambda n: (n["start_tick"], n["midi_note"]))
    return result


# --- Optional chord-simplification pass (user-requested: a bass/chord
# voicing that doubles the root at the octave, or adds a bare 5th above
# it, reads as clutter in the engraved score for a recording where only
# the ROOT of each chord is wanted, not every doubling the performer's
# hand happened to also strike). This is deliberately a flat, global
# rule applied to the WHOLE simultaneous stack across both hands at
# once - run BEFORE separate_hands() below, while every note sharing one
# start_tick is still one combined cluster - rather than re-run
# independently per hand after the split. The root is the single
# lowest-sounding note in that cluster, wherever it falls (left hand or
# right), and any other note anywhere above it that is a 5th or octave
# away (checked mod 12, so a 12th or two octaves up counts too) gets
# dropped, regardless of what else is in the chord (a full triad loses
# its 5th and keeps its 3rd, for instance). This is a real, audible
# simplification - it removes notes the performer actually played, not
# an artifact cleanup - so it is opt-in via --drop-fifths-octaves rather
# than the default.
def drop_fifths_and_octaves(quantized_notes):
    """For every simultaneous cluster (notes sharing one start_tick
    across BOTH hands), keeps the lowest note (the root) unconditionally,
    and drops every other note in that cluster whose distance from the
    root, reduced mod 12, is 0 (an octave, at any register) or 7 (a
    fifth, at any register). Notes that are neither are kept untouched."""
    by_tick = {}
    for note in quantized_notes:
        by_tick.setdefault(note["start_tick"], []).append(note)

    result = []
    for members in by_tick.values():
        root = min(m["midi_note"] for m in members)
        for m in members:
            if m["midi_note"] == root:
                result.append(m)
                continue
            interval = (m["midi_note"] - root) % 12
            if interval in (0, 7):
                continue  # drop: octave or fifth above the root
            result.append(m)

    result.sort(key=lambda n: (n["start_tick"], n["midi_note"]))
    return result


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
    parser.add_argument(
        "--min-note-duration", choices=sorted(NOTATED_DURATION_TICKS_BY_NAME), default="quarter",
        help="Shortest note duration the output notation is allowed to use (default: quarter). "
             "Everything shorter is merged/rounded up onto this grid - see "
             "NOTATED_DURATION_TICKS_BY_NAME's own comment above for the tradeoff.",
    )
    parser.add_argument(
        "--drop-fifths-octaves", action="store_true",
        help="Simplify every simultaneous chord (across both hands) to its root: drop any "
             "other note in the stack that is a 5th or octave, at any register, above the "
             "lowest-sounding note at that instant. Off by default - see "
             "drop_fifths_and_octaves()'s own comment above for why this is opt-in.",
    )
    args = parser.parse_args()
    min_notated_duration_ticks = NOTATED_DURATION_TICKS_BY_NAME[args.min_note_duration]

    fd, wav_path = tempfile.mkstemp(suffix=".wav", prefix="transcribe_")
    os.close(fd)
    try:
        print(f"extracting audio from {args.input_path}...", flush=True)
        extract_wav(args.input_path, wav_path)

        y, sr = librosa.load(wav_path, sr=SAMPLE_RATE, mono=True)
        duration = len(y) / sr
        print(f"{duration:.1f}s loaded, transcribing...", flush=True)

        raw_notes = transcribe_notes(wav_path)
        if not raw_notes:
            print("error: no notes detected in this recording", file=sys.stderr)
            sys.exit(1)
        notes = suppress_harmonic_overtones(raw_notes)
        print(f"detected {len(raw_notes)} raw notes, suppressed {len(raw_notes) - len(notes)} as likely harmonic overtones -> {len(notes)} notes", flush=True)
        if not notes:
            print("error: every detected note was suppressed as a harmonic overtone - nothing left to transcribe", file=sys.stderr)
            sys.exit(1)

        # Grid estimated from these SAME detected notes' own onsets (see
        # estimate_onset_grid()'s own docstring) - not from the raw
        # audio waveform, and not until after overtone suppression so a
        # dropped spurious note doesn't skew it. tempo_bpm here is a
        # DISPLAY/engraving label derived from the grid (see
        # NOTATED_STEPS_PER_BEAT), not an independent estimate feeding
        # back into the grid - the bug this replaced had that backwards.
        grid_sec = estimate_onset_grid([n["onset_sec"] for n in notes])
        tempo_bpm = 60.0 / (grid_sec * NOTATED_STEPS_PER_BEAT)
        print(f"estimated onset grid: {grid_sec*1000:.1f}ms/step ({tempo_bpm:.1f} BPM at {NOTATED_STEPS_PER_BEAT} steps/beat)", flush=True)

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

        quantized = quantize_notes(notes, grid_sec)
        print(f"quantized to {len(quantized)} notes ({len(notes) - len(quantized)} dropped as zero-length after same-pitch overlap clipping)", flush=True)

        before_min_duration = len(quantized)
        quantized = enforce_minimum_notated_duration(quantized, min_ticks=min_notated_duration_ticks)
        finer_note_names = {"quarter": "16th/32nd/64th/eighth", "eighth": "16th/32nd/64th"}[args.min_note_duration]
        print(f"merged onto a {args.min_note_duration}-note-or-coarser grid: {before_min_duration} -> {len(quantized)} notes (no {finer_note_names} will be notated)", flush=True)

        if args.drop_fifths_octaves:
            before_simplify = len(quantized)
            quantized = drop_fifths_and_octaves(quantized)
            print(f"dropped 5ths/octaves above each chord's root: {before_simplify} -> {len(quantized)} notes", flush=True)

        left_hand, right_hand = separate_hands(quantized)
        print(f"split into 2 hands/staves: {len(left_hand)} left-hand notes, {len(right_hand)} right-hand notes", flush=True)

        # write_midi()'s first positional argument becomes MIDI track 0,
        # and mscore3's own MIDI import places track 0 on staff 1 - the
        # TOP staff of the piano grand staff it builds. Standard piano
        # notation puts the treble (right-hand) staff on top and the
        # bass (left-hand) staff below it, so right_hand goes first here
        # - passing left_hand first (as an earlier version of this
        # function did) put the bass clef on top and the treble clef on
        # the bottom, the two staves in the wrong order, on every single
        # delivery until this was caught.
        write_midi(right_hand, tempo_bpm, args.out_midi, second_track_notes=left_hand)
        print(f"wrote {args.out_midi}", flush=True)

        timing = {
            "tempo_bpm": tempo_bpm,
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
