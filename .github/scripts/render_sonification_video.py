#!/usr/bin/env python3
"""Renders one sonification mode's .mid/.musicxml/.png trio (render_
sonification_export.py's own output, one mode's worth) into a narrated
.mp4: a top banner showing that mode's own exported header PNG with a
sweeping green playhead, and a bottom panel showing MuseScore's own
rendered score pages with a red note-cursor and a highlighted system
band, muxed with the score's own rendered audio.

A cleaned-up, parametrized rewrite of the uploaded working prototype's
own gen_frames2.py (dual-panel variant - the one actually used for its
shipped sample video, confirmed by matching ffprobe's 1080x1848
resolution against ref_h+score_h for that sample's own files, not the
single-panel gen_frames.py): same per-segment pixel-position math off
MuseScore's own sposXML/mposXML element data, same red-cursor/yellow-
band/green-playhead drawing, same rawvideo-into-ffmpeg pipe - but taking
its inputs as CLI arguments instead of hardcoded constants (MEDIA =
"media.json", reading ref_image.png/video_noaudio2.mp4 from the current
directory), so one invocation covers any city/mode rather than needing
its own copy edited per run, and muxing the rendered audio in itself
rather than leaving that as a separate manual step.

Three fixes over the prototype, all found by actually running this
pipeline end to end against the user's own uploaded sample files (and,
for the last one, by reading this repo's own export source) rather than
assuming the prototype's own numbers still hold elsewhere:

  - Per-segment timing is no longer a single hardcoded or derived
    constant step - it's read from the exported .mid file's own real
    note-onset tick positions (load_note_onset_ticks() below), scaled
    against the actual rendered audio's real duration (ffprobe).

    This matters because exportSonificationMidi.pde and
    exportSonificationMusicXML.pde (src/solarchvision_bim) do NOT agree
    on how an undefined/skipped column (is_defined(normals[STAT_N_Min])
    false - no data that hour/division) is handled: the MIDI's own
    columnIndex increments unconditionally, every column, so a skipped
    column still reserves its own full-measure silent slot in real time
    (sonificationColumnStartTick(), exportSonificationMidi.pde) - but
    the MusicXML's own measureNumber increments ONLY inside the
    is_defined() check, so a skipped column gets no measure at all,
    compacting the score. Spos/mpos (MuseScore's own cursor-position
    export for that same compacted .musicxml) therefore has no gap
    where the MIDI/audio does - any single skipped column anywhere in
    the range permanently shifts every later segment's TRUE real time
    away from what a uniform assumption (one segment every
    audio_duration/n_segments seconds, this script's own first version)
    would compute, and the visual cursor drifts further out of sync
    with the music after each skip. Reading real tick positions straight
    from the .mid avoids this: skipped columns correctly cost real time
    there, so the ratio between any two segments' own ticks still
    matches their real audio spacing even when the compacted score
    cannot show that gap at all. (The prototype's own hardcoded
    STEP = 0.125 was "verified from MIDI" for one specific, apparently
    gap-free mode/file - not a general fix either; a test render of the
    exact same score.musicxml through this same mscore3 CLI produced a
    WAV 2x longer than the prototype's own shipped audio.wav, since
    rendered-audio tempo isn't reliably reproducible across MuseScore
    configs/versions either - scaling real tick positions against this
    run's own real audio.wav duration, as done here, absorbs that too.)

  - Score page images come from mscore3's own direct "-o out.png" page
    export, NOT from media.json's own embedded "pngs" array. Confirmed
    directly (three separate runs, and with/without this feature's own
    <credit-image> header present either way) that mscore3 3.2.3's
    --score-media JSON serializes page index 0's own PNG with a
    corrupted IDAT stream every single time ("libpng error: IDAT:
    invalid code -- missing end-of-block" / Pillow's own "broken data
    stream when reading image file") while every other page's embedded
    PNG, and ALL pages via the ordinary "-o out.png" direct-export path
    (mscore3 SCORE.musicxml -o PAGE_PNG_PREFIX.png, producing
    PAGE_PNG_PREFIX-01.png, -02.png, ... one file per page, zero-
    padded, confirmed reliably decodable every time), come out fine -
    an mscore3 bug specific to --score-media's own page-0 serialization,
    not anything in this feature's own MusicXML output. media.json is
    still used for its sposXML/mposXML cursor-position data (unaffected
    by this bug) - only the page images themselves are sourced
    elsewhere. See this directory's own sonification-exports-and-videos.yml
    step comments for the exact two mscore3 invocations this implies.

Usage:
  render_sonification_video.py MEDIA_JSON MIDI_PATH PAGE_PNG_GLOB REF_IMAGE AUDIO_WAV OUT_MP4

  MEDIA_JSON     mscore3 --score-media output for this mode's own
                 .musicxml (--score-media writes its JSON to stdout, not
                 to any -o file) - used here for its sposXML/mposXML
                 cursor-position data only, not its own "pngs".
  MIDI_PATH      This mode's own exported .mid file (render_
                 sonification_export.py's own output, the sibling of
                 that same .musicxml) - its real note-onset tick
                 positions are what per-segment timing is derived from
                 (see this script's own module docstring for why).
  PAGE_PNG_GLOB  Glob pattern (e.g. "/tmp/pages/score-*.png") matching
                 this mode's own page images, produced separately via
                 mscore3 SCORE.musicxml -o PREFIX.png (see this script's
                 own module docstring for why media.json's own "pngs"
                 aren't used instead). Sorted lexically, which matches
                 mscore3's own zero-padded page numbering.
  REF_IMAGE      This mode's own exported header PNG (the same PNG
                 embedded in the .musicxml's <credit-image>,
                 sonificationHeaderPngFilename()/
                 exportSonificationMusicXML.pde) - the banner image.
  AUDIO_WAV      This mode's own rendered audio (mscore3 SCORE.musicxml
                 -o AUDIO_WAV - see the same workflow comment).
  OUT_MP4        Where to write the final, audio-muxed video. The
                 silent intermediate video this script renders before
                 muxing in the audio is written to a temporary file and
                 deleted afterward - OUT_MP4 is the only file this
                 script leaves behind.
"""
import argparse
import base64
import bisect
import glob
import json
import os
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

import cv2
import mido
import numpy as np

FPS = 30
TARGET_W = 1080
RED = (0, 0, 230)
YELLOW = (0, 230, 255)
GREEN = (0, 200, 0)

# The title bar's own height (pixels, at TARGET_W=1080), font, and
# colors - a plain white strip between the header banner and the score
# pages, carrying extract_movement_title()'s own short caption. The
# title line itself only ever appears when a title was actually found;
# a video built from an older export with no title metadata at all just
# skips that line, not the whole bar - see CREDIT_TEXT below, which
# always appears regardless.
TITLE_BAR_H = 56
TITLE_FONT = cv2.FONT_HERSHEY_SIMPLEX
TITLE_FONT_SCALE = 0.9
TITLE_FONT_THICKNESS = 2
TITLE_TEXT_COLOR = (40, 40, 40)
TITLE_BG_COLOR = (255, 255, 255)

# A small, fixed, always-shown thank-you line, in the same bar as the
# title but its own smaller/muted style - MuseScore and FFmpeg play no
# part in producing the exported .musicxml/.mid (solarchvision_bim
# writes those directly - see exportSonificationMusicXML.pde's own
# comment on why no acknowledgement of either belongs in that file),
# but this rendered video itself is built on both throughout: MuseScore
# renders the score pages, cursor-position data, and audio this script
# reads, and FFmpeg does the compositing/encoding right here - so the
# credit belongs on the one output that actually depends on them.
# Unlike TITLE_TEXT (extract_movement_title()'s own per-export result),
# this is a constant, never None - the bar always carries this line,
# whether or not a title was also found.
CREDIT_TEXT = "With thanks to the MuseScore and FFmpeg projects"
CREDIT_FONT_SCALE = 0.45
CREDIT_FONT_THICKNESS = 1
CREDIT_TEXT_COLOR = (130, 130, 130)
CREDIT_LINE_H = 26

# Scaled pixel x (at TARGET_W=1080, with no right margin applied - see
# REF_IMG_RIGHT_MARGIN_FRACTION below, which scales this down along with
# everything else in the banner) where the piano-roll's own plot data
# begins, past its piano-key/axis labels - a fixed property of how
# plotMusicSheet() (viewport2D.pde) lays out every mode's own header PNG
# capture, not something that varies by mode, city, or forecast data, so
# it stays a constant here exactly as it was in the prototype this
# script is based on (gen_frames2.py's own identical comment).
PLOT_START_X = 152.887

# The exported header PNG (ref_image) used to be stretched edge to edge
# across the full TARGET_W, so the chart's own rightmost column - the
# most recent day - landed flush against the frame's own right edge,
# with zero margin. Reported directly against a real posted video: on
# Instagram's own Reels player that rightmost column ends up under the
# platform's own right-edge UI chrome (its like/comment/share icon
# column), effectively cropping it from view even though the pixels are
# still in the file. Scaling the banner down to this fraction of
# TARGET_W and left-aligning it (composite_header_banner() below) frees
# a plain, title-bar-colored margin down the right side wide enough to
# clear that overlay, while leaving every pixel of the chart itself
# intact and simply smaller, not actually cropped. The score panel below
# it is untouched - it isn't a left-to-right timeline the way the banner
# is, so it was never the one losing its own "most recent" edge to the
# same overlay. Adjust this if a differently-shaped overlay (a different
# client, a different Instagram layout) needs a wider or narrower
# margin.
REF_IMG_RIGHT_MARGIN_FRACTION = 0.05

# detect_staff_rows() below: a pixel row counts as (part of) a staff
# line only if it has a SINGLE CONTIGUOUS run of pixels darker than
# this threshold (0-255, composite-on-white grayscale) at least this
# fraction of the staff's own near-full-width span long - tuned to
# catch an engraved staff line's own one unbroken stroke running the
# whole system while rejecting a note head, stem, beam, or ledger line.
# A row's TOTAL dark-pixel fraction (this module's first version, which
# this replaced) cannot tell those apart: this sonification's own
# melody repeats a similar shape over and over, so a ledger line for
# one recurring extreme note lands at the same height, measure after
# measure, across a whole system - each instance only a notehead's own
# width (confirmed directly, ~3% of the staff's span), but enough of
# them at once sum to the same >50%-of-the-row darkness a real line
# has, with no single run anywhere near that long. Requiring one
# continuous run, not a sum of scattered short ones, tells them apart.
STAFF_LINE_DARK_THRESHOLD = 140
STAFF_LINE_ROW_RUN_FRACTION = 0.6

# How far past the real, pixel-detected top/bottom staff line the
# highlighted band extends, as a fraction of the detected 5-line
# staff's own height - applied equally above and below so the band is
# centered on the staff rather than (as mpos's own per-measure bounding-
# box y previously left it, see band_for()'s own comment) biased toward
# one side of it.
STAFF_BAND_PAD_FRACTION = 0.6


def load_media_json(path):
    """mscore3's own --score-media JSON can embed raw control characters
    inside its base64 payload strings (confirmed directly against a real
    export - Python's default strict JSON parser rejects it with
    "Invalid control character"), so this always parses with strict=
    False rather than assuming a plain json.load() will work."""
    with open(path, "r", encoding="utf-8") as f:
        return json.loads(f.read(), strict=False)


def parse_svg_page_size(svg_xml_str):
    """The declared pixel width/height of mscore3's own --score-media
    SVG for one page (the <svg width="...px" height="...px" ...> tag) -
    the coordinate space sposXML/mposXML's own x/y/sx/sy values (after
    dividing by 10, see to_px() below) are actually expressed in, which
    is NOT the same coordinate space as that same page's "-o out.png"
    pixel dimensions (confirmed directly: a real page export here came
    back as 2976.38x4209.45 SVG units vs 2480x3508 PNG pixels for the
    very same page - a ~1.2x ratio, i.e. mscore3 rendering the SVG at a
    different internal DPI, 360, than the PNG export's own default,
    300). Scaling spos/mpos positions against the PNG's own pixel
    dimensions instead of this SVG-declared size - this script's own
    first version did, inherited from the uploaded prototype's
    gen_frames2.py, and never caught because its one sample file never
    exercised the mismatch visibly - inflates every y position by that
    same ~1.2x: harmless by itself (a uniform rescale), but band_for()
    below sizes a system's own highlighted band from the gap between
    that system's y and the NEXT system's y, so the same 1.2x inflation
    makes every band taller than the real on-page gap between systems -
    just enough, confirmed against a real sparser export (fewer,
    wider-spaced systems after Sonification Hour Interval dropped the
    measure count - viewport2D.pde), to visibly overrun into the next
    system's own staff rather than stopping at this one's."""
    m = re.search(r'<svg[^>]*\bwidth="([\d.]+)px"[^>]*\bheight="([\d.]+)px"', svg_xml_str)
    if not m:
        return None
    return float(m.group(1)), float(m.group(2))


def parse_elements(xml_str):
    root = ET.fromstring(xml_str)
    els = []
    for el in root.find("elements"):
        els.append({
            "id": int(el.get("id")),
            "x": float(el.get("x")),
            "y": float(el.get("y")),
            "sx": float(el.get("sx")),
            "sy": float(el.get("sy")),
            "page": int(el.get("page")),
        })
    els.sort(key=lambda e: e["id"])
    return els


def extract_movement_title(musicxml_path):
    """The exported score's own short, plain-language caption - "<city>
    <layer> Forecasts/Observations <date>" or "<city> <layer> Climate
    Patterns" (sonificationTitle(), exportSonificationMidi.pde) - read
    back out of the .musicxml's own
    identification/miscellaneous/miscellaneous-field[@name=
    "solarchvision-video-title"] element (sonificationMusicXMLIdentification(),
    exportSonificationMusicXML.pde), or None if that field is missing or
    empty (an older export made before this feature existed, or a plain
    score some other tool produced). The caption lives there rather
    than in <movement-title> - this feature's own first attempt -
    because MuseScore renders <movement-title> as a large page heading
    of its own, a visible duplicate of the caption this function feeds
    into the video's own title bar; <miscellaneous-field> carries the
    exact same text with no page rendering at all. A pre-dated export
    that still only has the old <movement-title> element is still read
    (falling back to it) rather than silently losing its caption. The
    DOCTYPE's external DTD reference (score-partwise's own standard
    preamble) is never fetched over the network here - ET.fromstring()
    parses the raw text without resolving it, same as every other XML
    parse in this module already does for sposXML/mposXML."""
    try:
        with open(musicxml_path, "r", encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return None
    try:
        root = ET.fromstring(text)
    except ET.ParseError:
        return None
    el = root.find(".//miscellaneous-field[@name='solarchvision-video-title']")
    if el is None or not el.text:
        el = root.find("movement-title")
    if el is None or not el.text:
        return None
    title = el.text.strip()
    return title if title else None


def compute_timing_scale(musicxml_path, onset_ticks):
    """The real seconds-per-MIDI-tick ratio, derived directly and
    deterministically from the .musicxml's own written note durations
    and tempo - never from the rendered audio. This matters because
    the rendered .wav comes from mscore3 playing the .musicxml, not
    the .mid: the two deliberately carry the exact same pitch sequence
    at very different paces (exportSonificationMusicXML.pde's own
    comment on this - the .mid's own fast ~32nd-note-equivalent pacing
    is tuned around its own SONIFICATION_TEMPO_BPM=60 tempo meta event,
    purely for anyone who opens the .mid directly; the .musicxml's own
    much slower, legible eighth/quarter/whole-note pacing carries NO
    tempo marking of its own at all, so mscore3 falls back to its own
    documented default of quarter=120 when rendering it). A prior
    version of this function tried to recover the ratio by calibrating
    against where the rendered audio goes silent - fragile, and
    systematically wrong by one note's own natural decay/reverb tail,
    since a soundfont piano doesn't stop sounding the instant its
    note's own written duration elapses: that dragged every onset's
    computed time later than it really is, worst at the very end (the
    user's own reported "last line on silence", still present after an
    earlier attempt at this same fix - see this module's own git log).
    Reading the .musicxml's own <divisions>/tempo/first-note-<duration>
    instead sidesteps the whole decay question: every step within one
    mode's own export shares one uniform written duration
    (exportSonificationMusicXML.pde never mixes note values within a
    single mode's score), so the first note found is representative of
    every one of them, and multiplying that by the real inter-onset
    MIDI tick gap (the median, not the mean, so the rare larger gap
    left by a skipped column doesn't skew it) gives an exact
    seconds-per-tick ratio with no audio analysis at all.

    Returns None - letting the caller fall back to a less precise
    method - if the file can't be parsed, or no divisions/note-duration
    pair or usable tick gap is found."""
    try:
        with open(musicxml_path, "r", encoding="utf-8") as f:
            root = ET.fromstring(f.read())
    except (OSError, ET.ParseError):
        return None

    tempo_bpm = 120.0
    for sound in root.iter("sound"):
        t = sound.get("tempo")
        if t:
            try:
                tempo_bpm = float(t)
            except ValueError:
                pass
            break

    divisions = None
    note_duration = None
    for el in root.iter():
        if el.tag == "divisions" and divisions is None:
            try:
                divisions = float(el.text)
            except (TypeError, ValueError):
                divisions = None
        elif el.tag == "note" and note_duration is None:
            dur_el = el.find("duration")
            if dur_el is not None and dur_el.text:
                try:
                    note_duration = float(dur_el.text)
                except ValueError:
                    note_duration = None
        if divisions and note_duration:
            break

    if not divisions or not note_duration:
        return None

    real_seconds_per_step = note_duration * (60.0 / tempo_bpm) / divisions

    diffs = sorted(b - a for a, b in zip(onset_ticks, onset_ticks[1:]) if b > a)
    if not diffs:
        return None
    midi_ticks_per_step = diffs[len(diffs) // 2]
    if midi_ticks_per_step <= 0:
        return None

    return real_seconds_per_step / midi_ticks_per_step


def load_note_onset_ticks(midi_path):
    """Every unique note-on tick in the given Standard MIDI File, sorted
    ascending. Overlaid/Overlapped modes write 2 simultaneous notes per
    step sharing the exact same onTick (sonificationVoicesPerStep(),
    exportSonificationMidi.pde's own comment on that loop), so this
    dedupes by tick rather than counting every note-on message - one
    entry per real musical step/column, matching parse_elements()'s own
    one-entry-per-note sposXML in both count and chronological order
    (this .mid and the sibling .musicxml both walk the exact same
    for (day){for(hour){if is_defined(...)}} loop, skipping exactly the
    same undefined columns in the same order - see this module's own
    docstring for why their own TIMING still disagrees even though
    their EVENT ORDER doesn't)."""
    mid = mido.MidiFile(midi_path)
    abs_tick = 0
    ticks = set()
    for msg in mid.tracks[0]:
        abs_tick += msg.time
        if msg.type == "note_on" and msg.velocity > 0:
            ticks.add(abs_tick)
    return sorted(ticks)


def ffprobe_duration_seconds(path):
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "default=noprint_wrappers=1:nokey=1", path],
        capture_output=True, text=True, check=True,
    ).stdout.strip()
    return float(out)


def detect_trailing_silence_start(audio_path, duration):
    """The real second into audio_path where it goes silent and stays
    silent through the end of the file (ffmpeg's own silencedetect
    filter) - or None if no such trailing silence was found, or if the
    one found doesn't actually reach the end of the file (a legitimate
    musical rest somewhere in the middle, never trusted as "the end").

    mscore3's own rendered WAV can carry a release/decay tail after the
    very last note's own onset - confirmed directly against a real
    render here, about 1.3s of near-silence after the last audible
    note. The caller's own tick-to-seconds scale (main(), below) is
    calibrated by matching the exported .mid's own LAST onset tick to a
    real second in this audio; matching it to the raw file duration
    (this tail included) stretches that scale by the tail's own share
    of the whole piece, and - since the stretch is proportional, not a
    one-off offset - every onset drifts a little later than it really
    is, worst by the end: the user's own reported "shows last line on
    silence" (the video, now running proportionally behind, is still
    sweeping toward where the final notes are drawn well after the real
    audio has already gone quiet). Anchoring the scale to this
    function's own result instead - the moment real content actually
    stops - removes that drift at its source."""
    try:
        out = subprocess.run(
            ["ffmpeg", "-i", audio_path, "-af", "silencedetect=noise=-50dB:d=0.3",
             "-f", "null", "-"],
            capture_output=True, text=True,
        ).stderr
    except OSError:
        return None
    starts = [float(m) for m in re.findall(r"silence_start:\s*([\d.]+)", out)]
    if not starts:
        return None
    last_start = starts[-1]
    if duration - last_start > 5.0:
        return None
    return last_start


def composite_on_white(img):
    if img.shape[2] == 4:
        bgr = img[:, :, :3].astype(np.float32)
        alpha = (img[:, :, 3:4].astype(np.float32)) / 255.0
        white = np.full_like(bgr, 255.0)
        img = (bgr * alpha + white * (1.0 - alpha)).astype(np.uint8)
    return img


def longest_dark_run_per_row(bool_rows):
    """bool_rows: a 2D boolean array (rows x cols), already thresholded
    to "darker than STAFF_LINE_DARK_THRESHOLD". Returns a 1D array, one
    entry per row, of that row's own LONGEST single contiguous run of
    True values - not its total count, which is what detect_staff_rows()
    below needs to tell a real staff line (one unbroken stroke spanning
    almost the whole row) apart from a row that merely happens to have
    a lot of total dark pixels scattered across many short, separate
    spans (several ledger lines, for a recurring extreme note, lined up
    at the same height across a whole system - see detect_staff_rows()'s
    own docstring)."""
    rows, cols = bool_rows.shape
    padded = np.zeros((rows, cols + 2), dtype=np.int8)
    padded[:, 1:-1] = bool_rows
    diff = np.diff(padded, axis=1)
    out = np.zeros(rows, dtype=np.int32)
    for r in range(rows):
        starts = np.nonzero(diff[r] == 1)[0]
        ends = np.nonzero(diff[r] == -1)[0]
        if starts.size:
            out[r] = (ends - starts).max()
    return out


def detect_staff_rows(gray_page_fullres, fullres_scale, y_lo, y_hi, anchor=None):
    """The real on-page top/bottom row of the 5-line staff somewhere in
    [y_lo, y_hi) - coordinates in the already-resized-to-score_h page
    space the rest of this module works in - or None if no row in that
    window looks like a staff line.

    Runs on gray_page_fullres, the page's own ORIGINAL, un-resized
    raster (fullres_scale = gray_page_fullres's own height / score_h,
    so the caller's y_lo/y_hi convert into it and the result converts
    back), not on the already-shrunk-to-score_h image the rest of this
    module draws on - confirmed directly against a real render that
    resizing a 2480x3508 page down to TARGET_W's own ~1080px-wide space
    can split a single hairline staff-line stroke across two output
    rows (ordinary antialiasing from the downscale), diluting both below
    any reasonable darkness cutoff - 2 of this render's own real 5
    lines were invisible to this test at the resized resolution and
    present, sharp and fully continuous, at the source resolution.

    A staff line is one continuous stroke running almost the entire
    width of the system - unlike a note head, stem, beam, or ledger
    line, each of which only darkens a narrow x-range - so a qualifying
    row here is one whose LONGEST SINGLE CONTIGUOUS run of pixels
    darker than STAFF_LINE_DARK_THRESHOLD (over the staff's own
    near-full-width central span, to stay clear of a left-margin
    instrument-name label) reaches at least STAFF_LINE_ROW_RUN_FRACTION
    of that span - the "longest run" requirement (not a plain total-
    darkness fraction, this function's first version) is what rejects a
    row of several short, separate ledger-line segments that happen to
    sum past the same fraction without any one of them being remotely
    staff-line length.

    Callers are expected to pass a window already narrowed to one
    system (band_for() uses the midpoint to each neighboring system),
    but that midpoint only safely separates two systems when there is
    genuine blank space between them - confirmed on a real piece where
    one system's own bass staff happened to straddle that midpoint
    almost exactly, so a couple of its own staff lines fell just past
    the boundary, into its downstairs neighbor's own window: that
    neighbor's "topmost qualifying row" was then a few real lines of
    the system ABOVE it, not its own staff, stretching its returned
    band upward by nearly a whole system. anchor (optional, same
    y_lo/y_hi space) is this window's own system's real anchor point -
    close to that system's own true top - so qualifying rows are first
    split into clusters (gaps materially wider than the spacing within
    one 5-line staff), and only clusters that start at or after
    anchor (less a small tolerance, for a staff's own lines starting
    just a touch above its anchor, same as this piece's own first
    system) are kept; a cluster entirely above that - another system's
    own staff bleeding in from across the boundary - is dropped. With
    anchor omitted, the old behavior (topmost/bottommost qualifying row
    anywhere in the window) is unchanged."""
    h_full = gray_page_fullres.shape[0]
    y_lo_full = max(0, int(round(y_lo * fullres_scale)))
    y_hi_full = min(h_full, int(round(y_hi * fullres_scale)))
    if y_hi_full <= y_lo_full:
        return None
    w = gray_page_fullres.shape[1]
    x0, x1 = int(w * 0.12), int(w * 0.88)
    strip = gray_page_fullres[y_lo_full:y_hi_full, x0:x1] < STAFF_LINE_DARK_THRESHOLD
    if strip.size == 0:
        return None
    run_frac = longest_dark_run_per_row(strip) / float(x1 - x0)
    rows = np.nonzero(run_frac > STAFF_LINE_ROW_RUN_FRACTION)[0]
    if rows.size == 0:
        return None
    if anchor is None:
        top_full = y_lo_full + int(rows[0])
        bot_full = y_lo_full + int(rows[-1])
        return top_full / fullres_scale, bot_full / fullres_scale

    # Split into clusters wherever consecutive qualifying rows jump by
    # more than a staff's own internal line spacing - comfortably wider
    # than the gap between one staff's own 5 lines, comfortably
    # narrower than the gap between two different staves (let alone two
    # different systems), on any reasonably-engraved page.
    window_full = y_hi_full - y_lo_full
    cluster_gap = max(6, int(window_full * 0.04))
    clusters = []
    cluster_start = rows[0]
    prev_row = rows[0]
    for r in rows[1:]:
        if r - prev_row > cluster_gap:
            clusters.append((cluster_start, prev_row))
            cluster_start = r
        prev_row = r
    clusters.append((cluster_start, prev_row))

    anchor_full = anchor * fullres_scale
    tolerance_full = max(6.0, window_full * 0.1)
    kept = [c for c in clusters if (y_lo_full + c[0]) >= anchor_full - tolerance_full]
    if not kept:
        kept = clusters
    top_full = y_lo_full + kept[0][0]
    bot_full = y_lo_full + kept[-1][1]
    return top_full / fullres_scale, bot_full / fullres_scale


# How far a note's own stem, ledger line, or dynamic marking is allowed
# to sit from the last bit of real content before growth gives up on
# that direction - in full-resolution pixels, same space detect_staff_
# rows() works in. Needs to bridge ordinary whitespace inside a system
# (the gap between a staff line and a stem tip a third-space above it,
# say) without reaching all the way into a neighboring system.
CONTENT_GROW_GAP_MIN_PX = 10
CONTENT_GROW_GAP_FRACTION = 0.03

# A row counts as "has real content" at this many dark pixels or more
# (same darkness cutoff as detect_staff_rows(), STAFF_LINE_DARK_
# THRESHOLD) - a couple of stray antialiased pixels from a neighboring
# row's curve shouldn't count, but a note head, stem, or ledger line
# always clears this easily.
CONTENT_ROW_MIN_DARK_PIXELS = 3


def grow_band_to_content(gray_page_fullres, fullres_scale, y_lo, y_hi, top, bot):
    """Extends a detected staff's own (top, bot) - from detect_staff_
    rows() above, the staff LINES only - outward to cover whatever real
    content (note heads, stems, ledger lines, dynamics) actually extends
    past them, up to the same [y_lo, y_hi) window detect_staff_rows()
    was given (so this can never reach into a neighboring system).

    Replaces an earlier fixed-fraction pad (band = detected +/- 0.6x the
    detected staff's own height, clamped to the window): that fraction
    was tuned against ordinary, tightly-packed pages where the window
    itself was narrow enough to clamp the pad back down most of the
    time, masking how large 0.6x actually is. Once band_for()'s own
    window for a page's first/last system stopped defaulting to the raw
    page edge (a separate fix), that system's window became wide enough
    to NOT clamp the pad, and the unclamped 0.6x padding - most of a
    second staff's height, found on a real page the fraction was never
    checked against directly - showed up as a visibly empty gap between
    the highlighted band and the actual staff. Growing to the real
    content instead has no such blind spot: it only extends as far as
    there is something there to include, on every system alike, whether
    its window happens to be wide or narrow.
    """
    h_full = gray_page_fullres.shape[0]
    y_lo_full = max(0, int(round(y_lo * fullres_scale)))
    y_hi_full = min(h_full, int(round(y_hi * fullres_scale)))
    top_full = max(y_lo_full, min(y_hi_full - 1, int(round(top * fullres_scale))))
    bot_full = max(y_lo_full, min(y_hi_full - 1, int(round(bot * fullres_scale))))

    w = gray_page_fullres.shape[1]
    x0, x1 = int(w * 0.12), int(w * 0.88)
    strip = gray_page_fullres[:, x0:x1] < STAFF_LINE_DARK_THRESHOLD
    has_content = strip.sum(axis=1) > CONTENT_ROW_MIN_DARK_PIXELS

    window_full = y_hi_full - y_lo_full
    max_gap = max(CONTENT_GROW_GAP_MIN_PX, int(window_full * CONTENT_GROW_GAP_FRACTION))

    grown_top, gap, y = top_full, 0, top_full
    while y > y_lo_full:
        y -= 1
        if has_content[y]:
            grown_top, gap = y, 0
        else:
            gap += 1
            if gap > max_gap:
                break

    grown_bot, gap, y = bot_full, 0, bot_full
    while y < y_hi_full - 1:
        y += 1
        if has_content[y]:
            grown_bot, gap = y, 0
        else:
            gap += 1
            if gap > max_gap:
                break

    return grown_top / fullres_scale, grown_bot / fullres_scale


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("media_json")
    parser.add_argument("midi_path")
    parser.add_argument("musicxml_path")
    parser.add_argument("page_png_glob")
    parser.add_argument("ref_image")
    parser.add_argument("audio_wav")
    parser.add_argument("out_mp4")
    args = parser.parse_args()

    print(f"loading {args.media_json}...", flush=True)
    d = load_media_json(args.media_json)

    spos_xml = base64.b64decode(d["sposXML"]).decode("utf-8")
    mpos_xml = base64.b64decode(d["mposXML"]).decode("utf-8")
    spos = parse_elements(spos_xml)
    mpos = parse_elements(mpos_xml)

    n_segments = len(spos)
    if n_segments < 2:
        print(f"error: only {n_segments} segment(s) in {args.media_json} - nothing to animate", file=sys.stderr)
        sys.exit(1)

    audio_duration = ffprobe_duration_seconds(args.audio_wav)

    # Real per-segment times, from the .mid's own tick positions - see
    # this module's own docstring for why a single uniform step (this
    # script's own first version) drifts out of sync whenever the
    # export skipped any undefined column. Falls back to the old
    # uniform spacing only if the .mid's own onset count doesn't match
    # sposXML's own segment count - shouldn't happen (same source loop,
    # same skip set, for either file), but this is cheap insurance
    # against animating from a mismatched/stale pair of files instead of
    # crashing outright.
    onset_ticks = load_note_onset_ticks(args.midi_path)

    # The real second where the rendered audio's own content ends - used
    # below only to log how much natural decay/reverb tail follows the
    # last timed onset (and as a last-resort anchor if the exact method
    # fails), never to calibrate the scale itself anymore - see
    # compute_timing_scale()'s own docstring for why that drifted.
    content_end = detect_trailing_silence_start(args.audio_wav, audio_duration)

    scale = None
    if len(onset_ticks) == n_segments and onset_ticks[-1] > 0:
        scale = compute_timing_scale(args.musicxml_path, onset_ticks)

    if scale is not None:
        seg_times = [tick * scale for tick in onset_ticks]
        if content_end is not None:
            tail = f", {content_end - seg_times[-1]:.3f}s of natural decay/reverb tail follows it"
        else:
            tail = ""
        print(f"segments={n_segments} audio_duration={audio_duration:.3f}s scale={scale:.6f}s/tick (from {args.musicxml_path}'s own tempo/note-duration) -> last onset at {seg_times[-1]:.3f}s{tail}", flush=True)
    elif len(onset_ticks) == n_segments and onset_ticks[-1] > 0:
        anchor_duration = content_end if content_end is not None else audio_duration
        scale = anchor_duration / onset_ticks[-1]
        seg_times = [tick * scale for tick in onset_ticks]
        print(f"segments={n_segments} audio_duration={audio_duration:.3f}s ({args.musicxml_path}'s own tempo/divisions/duration unavailable - falling back to a silence-anchored scale, anchor={anchor_duration:.3f}s) -> timed from {args.midi_path}'s own {n_segments} note onsets", flush=True)
    else:
        print(f"warning: {args.midi_path} has {len(onset_ticks)} unique note-onset tick(s), expected {n_segments} to match {args.media_json}'s own sposXML - falling back to uniform spacing (timing may drift if any column was skipped)", file=sys.stderr)
        anchor_duration = content_end if content_end is not None else audio_duration
        step = anchor_duration / n_segments
        seg_times = [i * step for i in range(n_segments)]

    # The video's own total length still spans the FULL audio file, tail
    # included, so the audio is never truncated - only the onset-to-
    # second scale above stops short of it, at the real last onset. Once
    # t passes the last segment's own time, the frame loop below clamps
    # frac to 1.0 rather than extrapolating the cursor past the final
    # notehead: the cursor simply holds there for whatever of the tail
    # (that note's own natural decay/reverb) remains, which is exactly
    # what a decaying final note visually should look like, not an
    # overshoot.
    duration = audio_duration

    page_paths = sorted(glob.glob(args.page_png_glob))
    if not page_paths:
        print(f"error: no page images matched {args.page_png_glob!r}", file=sys.stderr)
        sys.exit(1)
    n_pages = len(page_paths)
    print(f"decoding {n_pages} pages from {args.page_png_glob}...", flush=True)

    # The displayed panel's own size (and the aspect ratio used to
    # derive it) comes from the first page image's own real pixel
    # dimensions - page images are sourced from the direct "-o out.png"
    # export rather than media.json's own (page-0-corrupted) "pngs"
    # array, see this module's own docstring - but spos/mpos's own x/y
    # positions must NOT be scaled against these same PNG pixel
    # dimensions (this script's own first version did, inherited from
    # the uploaded prototype): see parse_svg_page_size()'s own docstring
    # for why that silently inflates every position by a wrong, fixed
    # ratio. They're scaled against the SVG's own declared page size
    # instead (same media.json, "svgs" - read only for this text header,
    # never for the page raster the rest of this module's docstring
    # already explains why to avoid).
    first_page_raw = cv2.imread(page_paths[0], cv2.IMREAD_UNCHANGED)
    if first_page_raw is None:
        print(f"error: could not decode {page_paths[0]}", file=sys.stderr)
        sys.exit(1)
    svg_h0, svg_w0 = first_page_raw.shape[:2]

    score_h = int(round(TARGET_W * svg_h0 / svg_w0))
    if score_h % 2 == 1:
        score_h += 1
    print(f"page size: {svg_w0}x{svg_h0} -> score panel {TARGET_W}x{score_h}", flush=True)

    svg_page_w, svg_page_h = parse_svg_page_size(base64.b64decode(d["svgs"][0]).decode("utf-8", errors="replace"))
    print(f"svg page size (spos/mpos coordinate space): {svg_page_w}x{svg_page_h}", flush=True)

    sx_scale = TARGET_W / svg_page_w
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
        img = composite_on_white(img_raw)
        img_small = cv2.resize(img, (TARGET_W, score_h), interpolation=cv2.INTER_AREA)
        pages_scaled.append(img_small)
        # Kept at full source resolution, not resized like pages_scaled
        # above - detect_staff_rows()'s own docstring explains why
        # staff-line detection needs this instead of the shrunk image.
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
        # mpos's own y is one measure's bounding-box corner, not the
        # staff's own true top/bottom - it only pins down roughly where
        # this system's own slot starts, not where the 5 lines actually
        # sit inside it (a measure's bbox commonly reaches a bit above
        # and/or below the staff itself, for stems, dynamics, or just
        # engraving padding). y_anchor/next_anchor below delimit that
        # slot; detect_staff_rows() then finds the real lines inside the
        # middle portion of it (the midpoints to each neighboring
        # system, not the raw anchors themselves, so a slot that starts
        # or ends with extra padding never lets detection bleed into a
        # neighboring system's own staff), and the band is built
        # symmetrically around exactly what it finds. Cached per system
        # (idx), not per note - every note in a system gets the exact
        # same band, and re-running the full-resolution scan for each of
        # a system's own several notes individually would be wasted
        # work.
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

        detected = detect_staff_rows(pages_gray_fullres[page], fullres_scale[page], search_lo, search_hi, anchor=y_anchor_px)
        if detected is not None:
            staff_top_px, staff_bot_px = detected
            # Grown outward to the real content past the staff lines
            # themselves (note heads, stems, ledger lines, dynamics),
            # clamped to this same search_lo/search_hi window so it can
            # never reach into a neighboring system - see
            # grow_band_to_content()'s own docstring for why this
            # replaced a fixed-fraction pad here.
            band = grow_band_to_content(pages_gray_fullres[page], fullres_scale[page], search_lo, search_hi, staff_top_px, staff_bot_px)
        else:
            # Fallback for a window where nothing looked like a staff
            # line (a faint/compressed render below detect_staff_rows()'s
            # own threshold, say) - same symmetric-padding intent as the
            # detected case above, just against the slot's own anchors
            # rather than the real lines, since there is nothing more
            # precise to center on here.
            margin = (y_next_px - y_anchor_px) * 0.15
            band = max(0, y_anchor_px + margin), min(score_h, y_next_px - margin)

        band_cache[cache_key] = band
        return band

    seg_px = [to_px(e) for e in spos]
    seg_page = [e["page"] for e in spos]
    seg_band = [band_for(e["page"], e["y"]) for e in spos]

    ref_img_raw = composite_on_white(cv2.imread(args.ref_image, cv2.IMREAD_UNCHANGED))
    ref_h0, ref_w0 = ref_img_raw.shape[:2]
    # The banner is scaled to ref_w (narrower than TARGET_W - see
    # REF_IMG_RIGHT_MARGIN_FRACTION's own comment above) and left-aligned
    # in a full-TARGET_W canvas, rather than stretched edge to edge the
    # way it used to be - this is what actually "moves the png image to
    # the left", freeing a plain margin down the right side instead of
    # letting the chart's own most recent day sit flush against the
    # frame's edge. PLOT_START_X and the cursor's own right-hand travel
    # limit are scaled down by the same ref_w/TARGET_W factor just below
    # (gx's own comment), since they're pixel positions within this same
    # now-narrower banner, not within the full frame.
    ref_w = int(round(TARGET_W * (1.0 - REF_IMG_RIGHT_MARGIN_FRACTION)))
    ref_h = int(round(ref_w * ref_h0 / ref_w0))
    if ref_h % 2 == 1:
        ref_h += 1
    ref_img_small = cv2.resize(ref_img_raw, (ref_w, ref_h), interpolation=cv2.INTER_AREA)
    ref_img = np.full((ref_h, TARGET_W, 3), TITLE_BG_COLOR, dtype=np.uint8)
    ref_img[:, :ref_w, :] = ref_img_small
    plot_start_x = PLOT_START_X * ref_w / TARGET_W

    # Built once, not per-frame (it never changes across the whole
    # video) - a plain white strip carrying the score's own title (if
    # extract_movement_title() found one - that part of the bar is
    # skipped otherwise, not replaced with a blank line) and, always,
    # CREDIT_TEXT's own smaller, muted acknowledgement line underneath
    # it (or alone, in a slimmer bar, when there's no title to go above
    # it) - the bar itself is never skipped, since the credit isn't
    # per-export data the way the title is.
    title_text = extract_movement_title(args.musicxml_path)
    title_bar_h = (TITLE_BAR_H if title_text else 0) + CREDIT_LINE_H
    title_bar = np.full((title_bar_h, TARGET_W, 3), TITLE_BG_COLOR, dtype=np.uint8)
    if title_text:
        print(f"title: {title_text!r}", flush=True)
        (text_w, text_h), _ = cv2.getTextSize(title_text, TITLE_FONT, TITLE_FONT_SCALE, TITLE_FONT_THICKNESS)
        text_x = max(0, (TARGET_W - text_w) // 2)
        text_y = (TITLE_BAR_H + text_h) // 2
        cv2.putText(title_bar, title_text, (text_x, text_y), TITLE_FONT, TITLE_FONT_SCALE, TITLE_TEXT_COLOR, TITLE_FONT_THICKNESS, cv2.LINE_AA)
    else:
        print("title: none found in musicxml, no title line", flush=True)
    (credit_w, credit_h), _ = cv2.getTextSize(CREDIT_TEXT, TITLE_FONT, CREDIT_FONT_SCALE, CREDIT_FONT_THICKNESS)
    credit_x = max(0, (TARGET_W - credit_w) // 2)
    credit_y = (TITLE_BAR_H if title_text else 0) + (CREDIT_LINE_H + credit_h) // 2
    cv2.putText(title_bar, CREDIT_TEXT, (credit_x, credit_y), TITLE_FONT, CREDIT_FONT_SCALE, CREDIT_TEXT_COLOR, CREDIT_FONT_THICKNESS, cv2.LINE_AA)
    score_y0 = ref_h + title_bar_h

    total_h = ref_h + title_bar_h + score_h
    print(f"reference banner {TARGET_W}x{ref_h}, title bar {title_bar_h}px, total frame {TARGET_W}x{total_h}", flush=True)

    n_frames = int(np.ceil(duration * FPS))
    print(f"rendering {n_frames} frames...", flush=True)

    silent_fd, silent_mp4 = tempfile.mkstemp(suffix=".mp4", prefix="sonification_silent_")
    os.close(silent_fd)
    ffmpeg_encode_cmd = [
        "ffmpeg", "-y", "-f", "rawvideo", "-vcodec", "rawvideo",
        "-s", f"{TARGET_W}x{total_h}", "-pix_fmt", "bgr24", "-r", str(FPS),
        "-i", "-", "-an", "-vcodec", "libx264", "-pix_fmt", "yuv420p",
        "-preset", "veryfast", "-crf", "20", silent_mp4,
    ]
    proc = subprocess.Popen(ffmpeg_encode_cmd, stdin=subprocess.PIPE)

    for f in range(n_frames):
        t = f / FPS
        # bisect, not floor division by a uniform step - seg_times isn't
        # evenly spaced whenever the export skipped a column (see this
        # module's own docstring).
        idx = bisect.bisect_right(seg_times, t) - 1
        idx = max(0, min(idx, n_segments - 2))
        seg_start, seg_end = seg_times[idx], seg_times[idx + 1]
        frac = (t - seg_start) / (seg_end - seg_start) if seg_end > seg_start else 0.0
        # t can run past seg_times[-1] now that it's anchored to the
        # real content end rather than the raw (possibly longer, tail-
        # included) file duration - see main()'s own comment on
        # anchor_duration/duration above. Without this clamp, frac keeps
        # growing past 1.0 for the remainder of the clip and the cursor
        # extrapolates straight past the final notehead instead of
        # holding there.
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

        frame = np.empty((total_h, TARGET_W, 3), dtype=np.uint8)

        top = ref_img.copy()
        # Travels from plot_start_x to the banner's own right edge
        # (ref_w - 1), not TARGET_W - 1 - past ref_w is this banner's own
        # blank right margin (REF_IMG_RIGHT_MARGIN_FRACTION), which has
        # no chart data for the playhead to point at.
        gx = int(round(plot_start_x + (ref_w - 1 - plot_start_x) * (min(t, duration) / duration)))
        gx = max(0, min(gx, ref_w - 1))
        cv2.line(top, (gx, 0), (gx, ref_h), GREEN, 3, cv2.LINE_AA)
        frame[0:ref_h, :, :] = top

        # Always drawn now - title_bar always has at least CREDIT_TEXT's
        # own line on it, title_bar_h>0 unconditionally.
        frame[ref_h:score_y0, :, :] = title_bar

        bottom = pages_scaled[cur_page].copy()
        y0, y1 = int(band[0]), int(band[1])
        y0 = max(0, min(y0, score_h - 1))
        y1 = max(y0 + 1, min(y1, score_h))
        overlay = bottom.copy()
        cv2.rectangle(overlay, (0, y0), (TARGET_W, y1), YELLOW, -1)
        cv2.addWeighted(overlay, 0.18, bottom, 0.82, 0, bottom)
        cxi = int(round(cx))
        cxi = max(0, min(cxi, TARGET_W - 1))
        cv2.line(bottom, (cxi, y0), (cxi, y1), RED, 3, cv2.LINE_AA)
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
        # Mux with the real rendered audio. -shortest is a safety margin
        # only - seg_times above was scaled against this exact audio's
        # own duration, so video and audio should already match to
        # within a frame, but this guards against ffmpeg's own
        # container-level rounding ever producing a trailing silent/
        # frozen tail either direction.
        mux_cmd = [
            "ffmpeg", "-y",
            "-i", silent_mp4,
            "-i", args.audio_wav,
            "-c:v", "copy", "-c:a", "aac", "-shortest",
            args.out_mp4,
        ]
        subprocess.run(mux_cmd, check=True)
    finally:
        # A temp file (this module's own docstring on OUT_MP4), never
        # left behind next to the real output for an artifact-upload
        # glob to pick up by accident.
        os.remove(silent_mp4)
    print(f"done {args.out_mp4}", flush=True)


if __name__ == "__main__":
    main()
