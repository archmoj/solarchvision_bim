#!/usr/bin/env python3
"""Tests for transcribe_performance_audio.py - added after two real,
confirmed correctness bugs, both found the same way: by feeding this
repo's own climate-sonification export (which is generated FROM a
score rather than performed, so every "correct" note/time is known
exactly, unlike a real performance) back through the transcription
pipeline and comparing the result against its own known source. A third,
non-bug finding (the backend swap below) was found the identical way.

  1. estimate_tempo() ran librosa's own beat-tracker on the raw audio
     waveform, misjudged a mechanically regular 60 BPM source as 95.7
     BPM, which fed directly into quantize_notes()'s own grid size and
     corrupted even the backend's own (basic-pitch, at the time) near-
     perfect raw detections - 93-96% correct before quantization - down
     to as little as 19% correct after. Fixed by estimate_onset_grid(),
     which derives the grid directly from the detected notes' own
     onsets instead.

  2. estimate_onset_grid() itself, once introduced, still missed the
     true grid outright (not just imprecisely - by a wrong multiple
     entirely, e.g. ~90ms instead of a true 1.0s) on two of this
     repo's other sonification export modes (Chord3's 3-note chords,
     Overlaid's two overlapping voices), because its first version's
     600-candidate search wasn't dense enough to land inside the true
     grid's own correctness window - confirmed directly to be
     extremely narrow (microseconds to low milliseconds wide) for a
     long recording or a sparse (large-step) grid, since a wrong
     candidate's drift compounds over the whole recording regardless of
     the candidate's own size (see that function's own docstring for
     the full argument). Fixed by making the candidate search density
     adaptive to the recording's own duration instead of fixed, with a
     chunked/vectorized residual computation to keep it fast.

Both of the numbered bugs were invisible on a real piano recording,
which has no ground truth to check against - these tests exist so the
next change to this area has something to fail against instead of
relying on eyeballing a rendered score again.

A later, non-bug finding used this exact same ground-truth harness:
after fixing both bugs above, this repo's then-backend (basic-pitch)
still had a real, measured ceiling on genuinely stacked/overlapping
material - 87.5% recall / 62.4% exact-pitch-among-matched on the
Chord3 fixture and 78.5% / 74.0% on the Overlaid fixture, against a
near-perfect 99.7% / 98.4% on the monophonic Absolute fixture, even
after also tuning basic-pitch's own onset_threshold/frame_threshold/
minimum_note_length parameters (a multi-round search, documented in
this repo's own delivery history, that improved Absolute/Overlaid
recall somewhat but never closed the Chord3/Overlaid gap and at one
point nearly introduced a SECOND half-grid regression, caught only by
running the full pipeline - including the exact-grid-value check below
- rather than trusting isolated raw-detection stats). This is this
module's SECOND backend swap (pyin -> basic-pitch -> ByteDance's
piano-specialized transcription model, see transcribe_performance_
audio.py's own top-level docstring for the full comparison numbers):
run through this identical harness, it recovered 99.8% / 98.6% / 98.7%
recall and 100.0% / 99.5% / 99.4% exact-pitch-among-matched on
Absolute/Chord3/Overlaid respectively (see "A fourth finding" below for
why the exact-pitch numbers here are higher than earlier versions of
this docstring reported), closing almost all of the gap that was
basic-pitch's own raw polyphonic-detection ceiling. Three more
fixtures were added only after the backend swap, so basic-pitch was
never run against any of them and there's no prior-backend number for
them in this docstring:

  - Chord5 (same 72-onset/1.0s-grid shape as Chord3 but 5-note chords
    instead of 3 - 360 true notes, the densest simultaneous polyphony
    of any bundled fixture): 98.3% recall / 99.2% exact-pitch-among-
    matched (see "A fourth finding" below for why this is higher than
    an earlier version of this docstring reported).
  - Overlapped (like Overlaid - 2 simultaneous voices per onset - but
    swept across a shorter 4-step shape at an exactly 0.25s grid,
    double Overlaid's 0.125s - 288 onsets, 576 true notes): 98.6%
    recall / 99.1% exact-pitch-among-matched.
  - Normalized (timing-identical to Absolute - 576 notes, all distinct
    onsets, the same 0.125s grid - but spreading pitches across 5 fixed
    octave lanes instead of Absolute's single shared scale, see
    sonification.pde's own comment for the exact distinction): 99.8%
    recall / 100.0% exact-pitch-among-matched, with a notably higher
    raw over-detection rate (674 raw notes against 576 true, ~17%,
    versus Absolute's ~4%) that costs no matches either way.
  - Chord (TIMING-identical to Chord3 - same 72 onsets, 1.0s grid,
    216 true notes, same 3-note block chords - but using Normalized's
    per-lane octave pitch mapping instead of Chord3's shared-scale one,
    the same Chord/Chord3 distinction sonification.pde documents):
    98.6% recall (essentially matching Chord3's 98.6%, as expected
    since recall tracks onset detection, not pitch mapping) and,
    properly matched (see "A fourth finding" below), 100.0%
    exact-pitch-among-matched - matching Chord3, as it turns out.

A fourth finding, this time about the TEST HARNESS rather than the
model: an initial version of this file's matcher paired each detected
note to the nearest-onset unused truth note ONLY, with ties (multiple
truth notes at the same onset - every chord fixture, every 2-voice
overlap fixture) broken by list order rather than by pitch. On Chord
mode this manufactured an apparent 83.1% exact-pitch ceiling, reported
in an earlier version of this docstring as "the per-lane octave mapping
appears measurably harder for this model to transcribe exactly" - that
conclusion was wrong. Direct inspection of the raw matched/unmatched
pairs showed the model's actual output for the flagged chords was the
fully correct triad plus one unrelated spurious note; the matcher was
simply assigning the correct higher notes to the wrong truth entries
whenever two or three truth notes shared an onset, while the one truly
spurious note slipped through unpenalized. The same bug depressed
Overlaid and Overlapped's numbers too (both 2-voice-per-onset
fixtures), and was confirmed to swing wildly run-to-run on those two
specifically (42-56% in some runs, mid-90s in others) purely as an
artifact of which order same-onset notes happened to come back in -
itself a sign the old numbers weren't measuring anything real. Fixed by
matching same-pitch pairs first (an exact pitch+timing coincidence
within tolerance is virtually never a wrong pairing) and falling back
to nearest-onset-only for whatever's left. Re-measured with the fix,
every fixture lands at 99-100% exact-pitch-among-matched; there is no
real per-mode pitch-mapping weakness in ByteDance's model on any of
this repo's 7 sonification export modes. Floors below reflect the
corrected measurements.

The seven round-trip tests below (one per fixture, including the
newly-bundled Overlaid/Chord5/Overlapped/Normalized/Chord fixtures that
weren't committed as tests under basic-pitch, since Overlaid's result
wasn't worth locking in at that accuracy and the other three didn't
exist as bundled fixtures yet) have their floors set accordingly, with
headroom.

Two tiers, deliberately kept in one file rather than split by speed,
since this repo has no existing pytest/unittest convention to fit
either style into (see the other plain, assert-based scripts in this
same directory and in scripts/ at the repo root) - this follows that
same plain style rather than introducing a new test framework
dependency for one file:

  - FAST, pure-Python unit tests (no audio, no ML model, no mscore3) for
    estimate_onset_grid() and quantize_notes() against small, synthetic,
    hand-built note lists - always run, in well under a second total.

  - SEVEN SLOWER integration tests, one per bundled ground-truth MIDI
    fixture (testdata/climate_sonification_{ground_truth,chord3_ground_
    truth,overlaid_ground_truth,chord5_ground_truth,
    overlapped_ground_truth,normalized_ground_truth,chord_ground_truth}
    .mid - trimmed from this repo's own sonification-export pipeline's
    Absolute/Chord3/Overlaid/Chord5/Overlapped/Normalized/Chord modes
    respectively - all 7 of this repo's own sonification export modes
    are now covered - chosen because each has an exactly known grid and
    - unlike a real performance - no timing or pitch ambiguity at all:
    every "correct" answer is exactly known), each rendered to audio via
    mscore3 and run through this script's own real transcribe_notes()
    (ByteDance's model) -> suppress_harmonic_overtones() ->
    estimate_onset_grid() -> quantize_notes() chain, then checked
    against the known original. Skipped (not failed) if mscore3 or the
    transcription model aren't available in this environment, since
    CI/dev machines that only touch the quantization logic itself
    shouldn't need either installed just to run the fast tests above.

Usage:
  python3 -I test_transcribe_performance_audio.py [--skip-integration]

Exits 0 if every test (that ran) passed, 1 otherwise. --skip-integration
runs only the fast unit tests (useful for a quick check while iterating
on quantize_notes()/estimate_onset_grid() themselves, without paying the
transcription model's own load/first-run-download cost).
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import transcribe_performance_audio as tpa

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
GROUND_TRUTH_MIDI = os.path.join(THIS_DIR, "testdata", "climate_sonification_ground_truth.mid")
CHORD3_GROUND_TRUTH_MIDI = os.path.join(THIS_DIR, "testdata", "climate_sonification_chord3_ground_truth.mid")
CHORD5_GROUND_TRUTH_MIDI = os.path.join(THIS_DIR, "testdata", "climate_sonification_chord5_ground_truth.mid")
OVERLAID_GROUND_TRUTH_MIDI = os.path.join(THIS_DIR, "testdata", "climate_sonification_overlaid_ground_truth.mid")
OVERLAPPED_GROUND_TRUTH_MIDI = os.path.join(THIS_DIR, "testdata", "climate_sonification_overlapped_ground_truth.mid")
NORMALIZED_GROUND_TRUTH_MIDI = os.path.join(THIS_DIR, "testdata", "climate_sonification_normalized_ground_truth.mid")
CHORD_GROUND_TRUTH_MIDI = os.path.join(THIS_DIR, "testdata", "climate_sonification_chord_ground_truth.mid")

FAILURES = []


def check(label, condition, detail=""):
    status = "ok" if condition else "FAIL"
    print(f"  [{status}] {label}" + (f" - {detail}" if detail and not condition else ""))
    if not condition:
        FAILURES.append(label)


# --- Fast unit tests ---------------------------------------------------

def test_estimate_onset_grid_recovers_regular_grid():
    print("estimate_onset_grid: regular, noise-free onsets")
    # 200 onsets exactly 0.125s apart (the climate-sonification bug's
    # own real grid size) - the simplest possible case.
    onsets = [i * 0.125 for i in range(200)]
    grid = tpa.estimate_onset_grid(onsets)
    check("recovers 0.125s within 1%", abs(grid - 0.125) < 0.00125, f"got {grid:.5f}")


def test_estimate_onset_grid_tolerates_jitter():
    print("estimate_onset_grid: regular onsets with realistic detector jitter")
    import random
    random.seed(0)
    # +/-15ms jitter - roughly basic-pitch's own observed onset-timing
    # noise on clean material (confirmed directly: ~10-20ms residual at
    # the correct grid on the bundled ground-truth fixture).
    onsets = [i * 0.125 + random.uniform(-0.015, 0.015) for i in range(200)]
    grid = tpa.estimate_onset_grid(onsets)
    check("still recovers ~0.125s despite jitter", abs(grid - 0.125) < 0.01, f"got {grid:.5f}")


def test_estimate_onset_grid_does_not_pick_a_coarser_multiple():
    print("estimate_onset_grid: must not land on 2x/3x the real grid (the original bug's own failure mode)")
    onsets = [i * 0.125 for i in range(200)]
    grid = tpa.estimate_onset_grid(onsets)
    check("not ~0.25s (2x too coarse)", abs(grid - 0.25) > 0.02, f"got {grid:.5f}")
    check("not ~0.375s (3x too coarse)", abs(grid - 0.375) > 0.02, f"got {grid:.5f}")


def test_estimate_onset_grid_prefers_coarsest_acceptable_candidate():
    print("estimate_onset_grid: must not land on 1/2 or 1/3 of the real grid either (Occam's-razor check)")
    onsets = [i * 0.125 for i in range(200)]
    grid = tpa.estimate_onset_grid(onsets)
    check("not ~0.0625s (1/2 too fine)", abs(grid - 0.0625) > 0.01, f"got {grid:.5f}")
    check("not ~0.0417s (1/3 too fine)", abs(grid - 0.0417) > 0.01, f"got {grid:.5f}")


def test_estimate_onset_grid_finds_sparse_long_grid():
    print("estimate_onset_grid: sparse, long-duration grid (this is the Chord3-mode regression case)")
    # 72 events exactly 1.0s apart, spanning 71s - this is literally the
    # shape of the Chord3-mode bug: a real grid few enough cycles, and
    # wide enough a step, that the first (fixed 600-candidate) version
    # of this search never landed anywhere near it, returning ~90ms
    # instead of the true 1.0s.
    onsets = [float(i) for i in range(72)]
    grid = tpa.estimate_onset_grid(onsets)
    check("recovers 1.0s within 1%", abs(grid - 1.0) < 0.01, f"got {grid:.5f}")


def test_estimate_onset_grid_not_fooled_by_chord_onset_jitter():
    print("estimate_onset_grid: simultaneous chord notes detected with staggered onsets")
    # Each "chord" is 3 notes nominally struck together, but basic-pitch
    # doesn't report identical onset times for them in practice - on
    # this repo's own real Chord3-mode export it staggered them by a
    # consistent ~12ms. Those within-chord stragglers must not get
    # mistaken for the real (much longer) between-chord grid.
    import random
    random.seed(1)
    onsets = []
    for i in range(60):
        base = i * 1.0
        onsets.append(base)
        onsets.append(base + random.uniform(0.008, 0.016))
        onsets.append(base + random.uniform(0.008, 0.016))
    grid = tpa.estimate_onset_grid(onsets)
    check("recovers 1.0s, not a within-chord jitter interval", abs(grid - 1.0) < 0.01, f"got {grid:.5f}")


def test_estimate_onset_grid_handles_real_piano_density():
    print("estimate_onset_grid: sparser, real-recording-like spacing (~172 BPM eighth notes)")
    onsets = [i * 0.1744 for i in range(100)]
    grid = tpa.estimate_onset_grid(onsets)
    check("recovers ~0.1744s within 5%", abs(grid - 0.1744) < 0.1744 * 0.05, f"got {grid:.5f}")


def test_estimate_onset_grid_degenerate_inputs():
    print("estimate_onset_grid: degenerate inputs don't crash")
    check("empty list returns a positive fallback", tpa.estimate_onset_grid([]) > 0)
    check("single onset returns a positive fallback", tpa.estimate_onset_grid([1.23]) > 0)
    check("all-identical onsets returns a positive fallback", tpa.estimate_onset_grid([1.0, 1.0, 1.0]) > 0)


def _note(onset_sec, end_sec, midi_note, confidence=0.9):
    return {"onset_sec": onset_sec, "end_sec": end_sec, "midi_note": midi_note, "confidence": confidence}


def test_quantize_notes_snaps_to_grid():
    print("quantize_notes: snaps onsets to the given grid")
    grid_sec = 0.125
    notes = [_note(0.0, 0.1, 60), _note(0.124, 0.22, 62), _note(0.251, 0.37, 64)]
    quantized = tpa.quantize_notes(notes, grid_sec)
    ticks = sorted(n["start_tick"] for n in quantized)
    grid_ticks = tpa.TICKS_PER_BEAT / tpa.NOTATED_STEPS_PER_BEAT
    expected = [0, round(grid_ticks), round(2 * grid_ticks)]
    check("3 distinct quantized start ticks", len(ticks) == 3, f"got {ticks}")
    check("ticks land on successive grid steps", ticks == expected, f"got {ticks}, expected {expected}")


def test_quantize_notes_groups_simultaneous_notes_into_one_chord_event():
    print("quantize_notes: same-tick notes share one duration (mscore3 single-voice chord requirement)")
    grid_sec = 0.125
    # Two notes landing on the same grid line with DIFFERENT raw
    # durations - must come back sharing one duration (see
    # quantize_notes()'s own docstring for why: mscore3 only draws a
    # clean chord when start AND duration both match).
    notes = [_note(0.0, 0.1, 60), _note(0.01, 0.3, 64)]
    quantized = tpa.quantize_notes(notes, grid_sec)
    same_tick = [n for n in quantized if n["start_tick"] == 0]
    check("both notes land on tick 0", len(same_tick) == 2, f"got {len(quantized)} notes at tick 0")
    durations = {n["duration_ticks"] for n in same_tick}
    check("both share exactly one duration", len(durations) == 1, f"got durations {durations}")


def test_quantize_notes_dedupes_same_pitch_same_tick():
    print("quantize_notes: two detections of the same pitch at the same tick keep only the higher-confidence one")
    grid_sec = 0.125
    notes = [_note(0.0, 0.1, 60, confidence=0.5), _note(0.005, 0.12, 60, confidence=0.9)]
    quantized = tpa.quantize_notes(notes, grid_sec)
    check("exactly one note written", len(quantized) == 1, f"got {len(quantized)}")
    if quantized:
        check("kept the higher-confidence detection", quantized[0]["confidence"] == 0.9)


def run_fast_tests():
    print("=== fast unit tests ===")
    test_estimate_onset_grid_recovers_regular_grid()
    test_estimate_onset_grid_tolerates_jitter()
    test_estimate_onset_grid_does_not_pick_a_coarser_multiple()
    test_estimate_onset_grid_prefers_coarsest_acceptable_candidate()
    test_estimate_onset_grid_finds_sparse_long_grid()
    test_estimate_onset_grid_not_fooled_by_chord_onset_jitter()
    test_estimate_onset_grid_handles_real_piano_density()
    test_estimate_onset_grid_degenerate_inputs()
    test_quantize_notes_snaps_to_grid()
    test_quantize_notes_groups_simultaneous_notes_into_one_chord_event()
    test_quantize_notes_dedupes_same_pitch_same_tick()


# --- Slower integration test --------------------------------------------

def _tool_available(name):
    return shutil.which(name) is not None


def _run_mscore3(args):
    # mscore3 needs a display even for headless file conversion; this
    # sandbox (and, per the repo's other scripts, CI) has no real one,
    # so every other invocation of mscore3 in this repo goes through
    # xvfb-run with LIBGL_ALWAYS_SOFTWARE=1 - do the same here rather
    # than assuming a display is present.
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    if _tool_available("xvfb-run"):
        cmd = ["xvfb-run", "--auto-servernum", "mscore3"] + args
    else:
        cmd = ["mscore3"] + args
    subprocess.run(cmd, check=True, capture_output=True, env=env)


def _transcription_model_available():
    try:
        import torch  # noqa: F401
        import pretty_midi  # noqa: F401
        import piano_transcription_inference  # noqa: F401
        return True
    except Exception:
        return False


def _load_midi_notes_seconds(path):
    import mido
    mid = mido.MidiFile(path)
    tpb = mid.ticks_per_beat
    tempo = 500000
    raw = []
    for track in mid.tracks:
        t = 0
        for msg in track:
            t += msg.time
            if msg.type == "set_tempo":
                tempo = msg.tempo
            if msg.type == "note_on" and msg.velocity > 0:
                raw.append((t, msg.note))
    sec_per_tick = tempo / 1_000_000 / tpb
    return sorted((t * sec_per_tick, p) for t, p in raw)


def _round_trip_ground_truth(label, ground_truth_midi, true_grid_sec, recall_floor, exact_pitch_floor):
    """Shared body for the round-trip integration tests: renders a bundled
    ground-truth MIDI to audio via mscore3, runs it through the real
    transcribe_notes() -> suppress_harmonic_overtones() ->
    estimate_onset_grid() -> quantize_notes() chain, and checks the
    result against the known original. Skips (doesn't fail) if mscore3
    or the transcription model (torch/pretty_midi/
    piano_transcription_inference) aren't available."""
    print(f"=== integration test: round-trip {label} through the real pipeline ===")
    if not os.path.exists(ground_truth_midi):
        print(f"  SKIPPED - fixture not found: {ground_truth_midi}")
        return
    if not _tool_available("mscore3"):
        print("  SKIPPED - mscore3 not available (needed to render the ground-truth MIDI to audio)")
        return
    if not _transcription_model_available():
        print("  SKIPPED - transcription model not importable (torch/pretty_midi/piano_transcription_inference)")
        return

    tmp_dir = tempfile.mkdtemp(prefix="transcribe_test_")
    try:
        audio_wav = os.path.join(tmp_dir, "ground_truth.wav")
        _run_mscore3([ground_truth_midi, "-o", audio_wav])

        raw_notes = tpa.transcribe_notes(audio_wav)
        notes = tpa.suppress_harmonic_overtones(raw_notes)
        grid_sec = tpa.estimate_onset_grid([n["onset_sec"] for n in notes])
        print(f"  estimated grid: {grid_sec*1000:.1f}ms/step (true grid is {true_grid_sec*1000:.1f}ms/step)")
        # A wide-ish tolerance (not a tiny fraction of a percent): what
        # matters here is landing on the TRUE grid rather than a wrong
        # exact multiple/fraction of it - the failure mode a handful of
        # a backend's own spurious extra detections can trigger on
        # sparse material (confirmed directly under the previous
        # basic-pitch backend: a few extra detections flipped Chord3's
        # estimate to exactly half the true grid at low enough
        # minimum_note_length values). estimate_onset_grid() itself is
        # backend-agnostic, so this guard is kept regardless of which
        # model is driving transcribe_notes().
        check(f"grid within 5% of the known true {true_grid_sec*1000:.1f}ms grid",
              abs(grid_sec - true_grid_sec) < true_grid_sec * 0.05, f"got {grid_sec:.5f}")

        quantized = tpa.quantize_notes(notes, grid_sec)
        out_midi = os.path.join(tmp_dir, "transcribed.mid")
        tpa.write_midi(quantized, 60.0 / (grid_sec * tpa.NOTATED_STEPS_PER_BEAT), out_midi)

        truth = _load_midi_notes_seconds(ground_truth_midi)
        got = _load_midi_notes_seconds(out_midi)

        TOL = 0.05
        truth_used = [False] * len(truth)
        got_used = [False] * len(got)

        # Two passes, deliberately in this order. When several true notes
        # share (near enough) the same onset - every chord fixture, every
        # 2-voice overlap fixture - matching by onset-proximity ALONE (as
        # this used to do) breaks ties by list order, not by pitch. That
        # let a genuinely correct detection get cross-assigned to the
        # wrong simultaneous note purely by accident of ordering, while an
        # actual spurious extra detection slipped through unpenalized -
        # confirmed directly on Chord mode: the model's raw output for one
        # onset was the fully correct triad PLUS one spurious note, but
        # onset-only matching paired the correct top and middle notes to
        # the wrong truth entries and let the spurious note through
        # unpenalized, manufacturing an apparent ~83% exact-pitch ceiling
        # that wasn't real (see this module's own docstring). Pass 1
        # matches same-pitch pairs first, since an exact pitch+timing
        # coincidence within TOL is virtually never a wrong pairing; pass
        # 2 falls back to nearest-onset-only (the old behavior) for
        # whatever's left, which is still the right way to catch a
        # genuinely wrong detection.
        for gi, (gt, gp) in enumerate(got):
            best = None
            for ti, (tt, tp) in enumerate(truth):
                if truth_used[ti] or tp != gp:
                    continue
                if abs(tt - gt) <= TOL and (best is None or abs(tt - gt) < abs(truth[best][0] - gt)):
                    best = ti
            if best is not None:
                truth_used[best] = True
                got_used[gi] = True
        exact = sum(truth_used)

        for gi, (gt, gp) in enumerate(got):
            if got_used[gi]:
                continue
            best = None
            for ti, (tt, tp) in enumerate(truth):
                if truth_used[ti]:
                    continue
                if abs(tt - gt) <= TOL and (best is None or abs(tt - gt) < abs(truth[best][0] - gt)):
                    best = ti
            if best is not None:
                truth_used[best] = True
                got_used[gi] = True

        recall = sum(truth_used) / len(truth)
        precision_among_matched = exact / max(1, sum(truth_used))
        print(f"  recall={recall*100:.1f}% exact-pitch-among-matched={precision_among_matched*100:.1f}% "
              f"(n_truth={len(truth)}, n_got={len(got)})")
        check(f"recall >= {recall_floor*100:.0f}%", recall >= recall_floor, f"got {recall*100:.1f}%")
        check(f"exact-pitch-among-matched >= {exact_pitch_floor*100:.0f}%",
              precision_among_matched >= exact_pitch_floor, f"got {precision_among_matched*100:.1f}%")
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


def test_round_trip_against_absolute_ground_truth():
    # Thresholds set below what was actually measured with the ByteDance
    # backend (~99.8% recall, 100.0% exact pitch - see this module's own
    # docstring), to leave headroom for model/version drift while still
    # catching a regression anywhere near the original tempo-bug's
    # ~19%, or a reversion to basic-pitch's own ~99.7%/98.4% (which
    # would still pass here, since Absolute-mode was never basic-pitch's
    # weak point - see the other two fixtures below for floors that
    # specifically catch that).
    _round_trip_ground_truth("the bundled Absolute-mode ground-truth MIDI", GROUND_TRUTH_MIDI,
                              true_grid_sec=0.125, recall_floor=0.95, exact_pitch_floor=0.97)


def test_round_trip_against_chord3_ground_truth():
    # Thresholds set below what was actually measured with the ByteDance
    # backend (~98.6% recall, ~99.5% exact pitch) but well ABOVE
    # basic-pitch's own best achieved here (~87.5%/~62.4%, even after
    # its own minimum_note_length/onset_threshold/frame_threshold
    # tuning) - specifically so a reversion to that backend fails this
    # test, not just a silent accuracy regression. The grid check is
    # still the other important part of this particular test: this
    # fixture is what caught the half-grid regression under basic-pitch
    # tuning (see the module docstring for the full history).
    _round_trip_ground_truth("the bundled Chord3-mode ground-truth MIDI", CHORD3_GROUND_TRUTH_MIDI,
                              true_grid_sec=1.0, recall_floor=0.93, exact_pitch_floor=0.95)


def test_round_trip_against_overlaid_ground_truth():
    # Newly bundled alongside the ByteDance backend swap: Overlaid mode
    # (two overlapping voices) was basic-pitch's OTHER weak fixture
    # (~78.5% recall / ~74.0% exact pitch there) and wasn't worth
    # locking in as a committed regression test at that accuracy level.
    # ByteDance measured ~98.7% recall / ~99.4% exact pitch here (once
    # correctly matched - see "A fourth finding" in the module
    # docstring: this fixture's 2-voice-per-onset structure is exactly
    # what exposed the old matcher's tie-breaking bug, and its exact-
    # pitch number is unrecognizable from what an earlier version of
    # this file reported); thresholds below leave headroom while still
    # failing well above basic-pitch's own ceiling on this fixture.
    _round_trip_ground_truth("the bundled Overlaid-mode ground-truth MIDI", OVERLAID_GROUND_TRUTH_MIDI,
                              true_grid_sec=0.125, recall_floor=0.93, exact_pitch_floor=0.95)


def test_round_trip_against_chord5_ground_truth():
    # Same shape as Chord3 (72 onsets, exactly 1.0s apart) but 5-note
    # chords instead of 3 (360 true notes) - denser simultaneous
    # polyphony than any other bundled fixture, so this is the sternest
    # test of ByteDance's own raw polyphonic ceiling. Never run through
    # basic-pitch (this fixture was generated and bundled only after the
    # ByteDance swap, so there's no prior-backend number to beat here,
    # unlike the other three fixtures) - measured directly at 98.3%
    # recall / 99.2% exact-pitch-among-matched (correctly matched - see
    # "A fourth finding" in the module docstring); thresholds below
    # leave headroom.
    _round_trip_ground_truth("the bundled Chord5-mode ground-truth MIDI", CHORD5_GROUND_TRUTH_MIDI,
                              true_grid_sec=1.0, recall_floor=0.95, exact_pitch_floor=0.95)


def test_round_trip_against_overlapped_ground_truth():
    # Overlapped mode: like Overlaid (2 simultaneous voices per step -
    # see sonification.pde's own comment for the exact distinction
    # between the two modes), but swept across a shorter 4-step shape
    # notated as quarter notes rather than Overlaid's 8-step eighth-note
    # sweep - 288 onset events, each sounding 2 voices (576 true notes),
    # at an exactly 0.25s grid (double Overlaid's 0.125s). A different
    # grid size with the same 2-voice-per-onset structure as Overlaid is
    # a meaningfully different stress case for estimate_onset_grid(), not
    # a duplicate of that fixture. Like Chord5, this fixture was bundled
    # only after the ByteDance backend swap, so there's no basic-pitch
    # number to compare against here - measured directly at 98.6% recall
    # / 99.1% exact-pitch-among-matched; thresholds below leave headroom.
    _round_trip_ground_truth("the bundled Overlapped-mode ground-truth MIDI", OVERLAPPED_GROUND_TRUTH_MIDI,
                              true_grid_sec=0.25, recall_floor=0.95, exact_pitch_floor=0.95)


def test_round_trip_against_normalized_ground_truth():
    # Normalized mode: timing-identical to Absolute (576 notes, all
    # distinct onsets, the same 0.125s grid - see sonification.pde's own
    # comment: Normalized is "the same single-voice melody shape as
    # Absolute", just mapping each of the 5 reference stats to its own
    # fixed octave lane instead of one shared scale) - so this is not a
    # new TIMING stress case, but it does spread pitches across a much
    # wider register than Absolute's single lane, which is worth having
    # its own bundled fixture for. Measured directly at 99.8% recall /
    # 100.0% exact-pitch-among-matched, essentially matching Absolute -
    # though with a notably higher raw over-detection rate (674 raw
    # notes against 576 true, ~17%, versus Absolute's ~4%), consistent
    # with more octave-spread content giving the model more opportunities
    # to pick up a genuine extra detection without it costing a match
    # (every true note still finds its correct match either way).
    # Thresholds below leave headroom.
    _round_trip_ground_truth("the bundled Normalized-mode ground-truth MIDI", NORMALIZED_GROUND_TRUTH_MIDI,
                              true_grid_sec=0.125, recall_floor=0.95, exact_pitch_floor=0.95)


def test_round_trip_against_chord_ground_truth():
    # Chord mode: TIMING-identical to Chord3 (same 72 onsets, exactly
    # 1.0s apart, 216 true notes, 3-note block chords - see
    # sonification.pde's own comment: Chord and Chord3 are "the only
    # difference... is which pitch-mapping option places them") - Chord
    # uses Option A's per-lane octave placement (same mapping Normalized
    # uses), Chord3 uses Option B's shared scale (same mapping Absolute
    # uses). Measured directly at 98.6% recall - matching Chord3's 98.6%
    # almost exactly, as expected since recall tracks onset/timing
    # detection, not pitch mapping - and, once correctly matched, 100.0%
    # exact-pitch-among-matched, matching Chord3's own number too. An
    # earlier version of this test reported only 83.1% here and flagged
    # it as a real per-lane-mapping weakness; that was wrong, and the
    # fault was in this file's matcher, not the model - see "A fourth
    # finding" in the module docstring for the full diagnosis (this was
    # in fact the fixture that exposed the bug: its 3-note same-onset
    # chords made the old matcher's onset-only tie-breaking misattribute
    # correctly-detected notes to the wrong chord member). Floor below
    # reflects the corrected measurement, with headroom, and is still far
    # above basic-pitch's own historical chord ceiling (62.4% on Chord3).
    _round_trip_ground_truth("the bundled Chord-mode ground-truth MIDI", CHORD_GROUND_TRUTH_MIDI,
                              true_grid_sec=1.0, recall_floor=0.93, exact_pitch_floor=0.95)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--skip-integration", action="store_true", help="run only the fast unit tests")
    args = parser.parse_args()

    run_fast_tests()
    if not args.skip_integration:
        test_round_trip_against_absolute_ground_truth()
        test_round_trip_against_chord3_ground_truth()
        test_round_trip_against_overlaid_ground_truth()
        test_round_trip_against_chord5_ground_truth()
        test_round_trip_against_overlapped_ground_truth()
        test_round_trip_against_normalized_ground_truth()
        test_round_trip_against_chord_ground_truth()

    print()
    if FAILURES:
        print(f"{len(FAILURES)} check(s) FAILED:")
        for f in FAILURES:
            print(f"  - {f}")
        sys.exit(1)
    print("all checks passed")


if __name__ == "__main__":
    main()
