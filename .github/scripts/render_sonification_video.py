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
    elsewhere. See this directory's own naefs-sonification-video.yml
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

# Scaled pixel x (at TARGET_W=1080) where the piano-roll's own plot data
# begins, past its piano-key/axis labels - a fixed property of how
# plotMusicSheet() (viewport2D.pde) lays out every mode's own header PNG
# capture, not something that varies by mode, city, or forecast data, so
# it stays a constant here exactly as it was in the prototype this
# script is based on (gen_frames2.py's own identical comment).
PLOT_START_X = 152.887

# detect_staff_rows() below: a pixel row counts as part of a staff line
# only if at least this fraction of it, across the staff's own
# near-full-width span, is darker than this threshold (0-255,
# composite-on-white grayscale) - tuned to catch an engraved staff
# line's own thin, continuous, near-full-width stroke while rejecting a
# note head, stem, beam, or ledger line, all of which only darken a
# narrow x-range rather than spanning the system.
STAFF_LINE_DARK_THRESHOLD = 140
STAFF_LINE_ROW_DARK_FRACTION = 0.5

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


def composite_on_white(img):
    if img.shape[2] == 4:
        bgr = img[:, :, :3].astype(np.float32)
        alpha = (img[:, :, 3:4].astype(np.float32)) / 255.0
        white = np.full_like(bgr, 255.0)
        img = (bgr * alpha + white * (1.0 - alpha)).astype(np.uint8)
    return img


def detect_staff_rows(gray_page, y_lo, y_hi):
    """The real on-page top/bottom row of the 5-line staff somewhere in
    [y_lo, y_hi) of gray_page (one already-resized-to-score_h page,
    grayscale, white background) - or None if no row in that window
    looks like a staff line.

    mpos's own per-measure "y" (band_for() below) is a bounding-box
    corner, not the staff's own true vertical extent - it does not say
    where the 5 lines actually start or end on the page, only roughly
    where this measure's slot begins. Centering a band on the real
    lines, with equal padding above and below, means finding those
    lines directly: a staff line is a thin stroke that stays dark
    across nearly the whole width of the system, unlike a note head,
    stem, beam, or ledger line, each of which only darkens a narrow
    x-range - so a qualifying row here is one where at least
    STAFF_LINE_ROW_DARK_FRACTION of its pixels (over the staff's own
    near-full-width central span, to stay clear of a left-margin
    instrument-name label) are darker than STAFF_LINE_DARK_THRESHOLD.
    The topmost and bottommost such rows anywhere in the window are the
    staff's own real top and bottom - callers are expected to pass a
    window already narrowed to one system (band_for() uses the midpoint
    to each neighboring system), so there is nothing else in it for this
    to mistake for a staff line."""
    y_lo = max(0, int(round(y_lo)))
    y_hi = min(gray_page.shape[0], int(round(y_hi)))
    if y_hi <= y_lo:
        return None
    w = gray_page.shape[1]
    x0, x1 = int(w * 0.12), int(w * 0.88)
    strip = gray_page[y_lo:y_hi, x0:x1]
    if strip.size == 0:
        return None
    dark_frac = (strip < STAFF_LINE_DARK_THRESHOLD).mean(axis=1)
    rows = np.nonzero(dark_frac > STAFF_LINE_ROW_DARK_FRACTION)[0]
    if rows.size == 0:
        return None
    return y_lo + int(rows[0]), y_lo + int(rows[-1])


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("media_json")
    parser.add_argument("midi_path")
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
    if len(onset_ticks) == n_segments and onset_ticks[-1] > 0:
        scale = audio_duration / onset_ticks[-1]
        seg_times = [tick * scale for tick in onset_ticks]
        print(f"segments={n_segments} audio_duration={audio_duration:.3f}s -> timed from {args.midi_path}'s own {n_segments} note onsets", flush=True)
    else:
        print(f"warning: {args.midi_path} has {len(onset_ticks)} unique note-onset tick(s), expected {n_segments} to match {args.media_json}'s own sposXML - falling back to uniform spacing (timing may drift if any column was skipped)", file=sys.stderr)
        step = audio_duration / n_segments
        seg_times = [i * step for i in range(n_segments)]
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
    pages_gray = []
    for path in page_paths:
        img_raw = cv2.imread(path, cv2.IMREAD_UNCHANGED)
        if img_raw is None:
            print(f"error: could not decode {path}", file=sys.stderr)
            sys.exit(1)
        img = composite_on_white(img_raw)
        img_small = cv2.resize(img, (TARGET_W, score_h), interpolation=cv2.INTER_AREA)
        pages_scaled.append(img_small)
        pages_gray.append(cv2.cvtColor(img_small, cv2.COLOR_BGR2GRAY))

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
        # symmetrically around exactly what it finds.
        ys = page_system_ys[page]
        idx = min(range(len(ys)), key=lambda i: abs(ys[i] - y_raw))
        y_anchor_px = (ys[idx] / 10.0) * sy_scale
        y_next_px = (ys[idx + 1] / 10.0) * sy_scale if idx + 1 < len(ys) else score_h
        y_prev_px = (ys[idx - 1] / 10.0) * sy_scale if idx > 0 else 0.0

        search_lo = (y_prev_px + y_anchor_px) / 2.0
        search_hi = (y_anchor_px + y_next_px) / 2.0 if idx + 1 < len(ys) else score_h

        detected = detect_staff_rows(pages_gray[page], search_lo, search_hi)
        if detected is not None:
            staff_top_px, staff_bot_px = detected
            pad = max(1.0, (staff_bot_px - staff_top_px) * STAFF_BAND_PAD_FRACTION)
            return max(0, staff_top_px - pad), min(score_h, staff_bot_px + pad)

        # Fallback for a window where nothing looked like a staff line
        # (a faint/compressed render below detect_staff_rows()'s own
        # threshold, say) - same symmetric-padding intent as the
        # detected case above, just against the slot's own anchors
        # rather than the real lines, since there is nothing more
        # precise to center on here.
        margin = (y_next_px - y_anchor_px) * 0.15
        return max(0, y_anchor_px + margin), min(score_h, y_next_px - margin)

    seg_px = [to_px(e) for e in spos]
    seg_page = [e["page"] for e in spos]
    seg_band = [band_for(e["page"], e["y"]) for e in spos]

    ref_img_raw = composite_on_white(cv2.imread(args.ref_image, cv2.IMREAD_UNCHANGED))
    ref_h0, ref_w0 = ref_img_raw.shape[:2]
    ref_h = int(round(TARGET_W * ref_h0 / ref_w0))
    if ref_h % 2 == 1:
        ref_h += 1
    ref_img = cv2.resize(ref_img_raw, (TARGET_W, ref_h), interpolation=cv2.INTER_AREA)

    total_h = ref_h + score_h
    print(f"reference banner {TARGET_W}x{ref_h}, total frame {TARGET_W}x{total_h}", flush=True)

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
        gx = int(round(PLOT_START_X + (TARGET_W - 1 - PLOT_START_X) * (min(t, duration) / duration)))
        gx = max(0, min(gx, TARGET_W - 1))
        cv2.line(top, (gx, 0), (gx, ref_h), GREEN, 3, cv2.LINE_AA)
        frame[0:ref_h, :, :] = top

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
        frame[ref_h:ref_h + score_h, :, :] = bottom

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
