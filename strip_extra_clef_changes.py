#!/usr/bin/env python3
"""Strips mscore3's own mid-piece clef-change insertions from a
MusicXML file it already produced, leaving each staff's clef fixed at
whatever it opened with.

Why this exists: mscore3's MIDI import automatically switches a
staff's clef mid-score to minimize ledger lines whenever that staff's
own pitch content swings into the other clef's usual range - on a
two-hand piano transcription with hand-splitting that isn't a perfect
oracle (see transcribe_performance_audio.py's own separate_hands()
docstring), the right-hand staff occasionally gets a few low notes,
and mscore3 responds by flipping that whole staff to bass clef and
back, repeatedly, for the rest of the piece. Confirmed directly on the
real recording: 71 such mid-piece <clef number="2"> switches, all on
the right-hand staff, none on the left.

As with the note-duration floor in transcribe_performance_audio.py,
there's no mscore3 flag for this in headless "-o" convert mode (no
style setting or MIDI-import option controls automatic clef
switching), so this is enforced as a direct, surgical MusicXML edit
instead: keep the single opening <attributes> block (divisions, key,
time, staves, both clefs) exactly as mscore3 wrote it, and remove every
LATER <attributes> block whose only content is one mid-piece
<clef number="N"> change. A note that then sits far from its staff's
fixed clef is shown with ledger lines instead of a clef switch - a
normal, unsurprising notation choice, unlike a staff's clef flipping
underneath a reader mid-passage.

Usage: strip_extra_clef_changes.py in.musicxml out.musicxml
"""
import re
import sys


def strip_extra_clef_changes(musicxml_text):
    """Returns (cleaned_text, num_removed). Keeps the very first
    <attributes>...</attributes> block in the document untouched (the
    score's opening declaration - divisions/key/time/staves/clefs all
    together), and removes every later <attributes> block that
    contains nothing but a single <clef number="N"> element."""
    attr_block_re = re.compile(r"<attributes>.*?</attributes>\s*", re.S)
    clef_only_re = re.compile(
        r'^<attributes>\s*<clef number="\d+">\s*<sign>[A-Z]</sign>\s*<line>\d</line>\s*</clef>\s*</attributes>\s*$',
        re.S,
    )

    matches = list(attr_block_re.finditer(musicxml_text))
    removed = 0
    out = []
    last_end = 0
    for i, m in enumerate(matches):
        out.append(musicxml_text[last_end:m.start()])
        block = m.group(0)
        if i > 0 and clef_only_re.match(block.strip()):
            removed += 1
            # drop the block entirely (including its own trailing
            # whitespace/newline, already captured by the block regex)
        else:
            out.append(block)
        last_end = m.end()
    out.append(musicxml_text[last_end:])
    return "".join(out), removed


def main():
    if len(sys.argv) != 3:
        print("usage: strip_extra_clef_changes.py in.musicxml out.musicxml", file=sys.stderr)
        sys.exit(1)
    in_path, out_path = sys.argv[1], sys.argv[2]
    with open(in_path, "r", encoding="utf-8") as f:
        text = f.read()
    cleaned, removed = strip_extra_clef_changes(text)
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(cleaned)
    print(f"removed {removed} mid-piece clef change(s) -> wrote {out_path}", flush=True)


if __name__ == "__main__":
    main()
