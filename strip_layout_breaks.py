#!/usr/bin/env python3
"""Strips every <print> element (forced system/page breaks, plus the
per-system margin/distance geometry mscore3 bundles into each one) from
a MusicXML file mscore3 already produced, so a LATER mscore3 render of
that same file lays out its own systems and pages fresh, rather than
re-using break points mscore3 itself chose during the FIRST render.

Why this exists: mscore3's MIDI import bakes a <print new-system="yes">
or <print new-page="yes"> into the MusicXML at every line/page break IT
decided on, each carrying that system's own margin/distance values -
all computed once, from whatever page geometry mscore3 assumed during
that first conversion. Re-rendering the SAME MusicXML a second time
(this repo's own pipeline always does, once to get mscore3's own
--score-media/page-image/audio exports) does not recompute those breaks
even though it recomputes everything else about the layout - it just
honors them literally. Confirmed directly on a real transcription: one
system (an unusually tall, wide-pitch-range passage) was immediately
followed by a baked-in <print new-page="yes">, so that WHOLE page ended
up holding just that one system with most of the page left blank, while
neighboring pages each held five or six systems - not a rendering bug,
exactly the breaks the file asked for, just breaks that no longer make
sense once mscore3 is laying the rest of the page out fresh. Page-level
defaults (page-height/page-width/margins) live in the document's own
<defaults><page-layout> block, not in any <print> element, so removing
every <print> does not lose those - mscore3 auto-paginates the result
using its own normal system/page-fill logic, the same as it would for
an ordinary human-engraved score with no explicit breaks at all.

Usage: strip_layout_breaks.py in.musicxml out.musicxml
"""
import re
import sys


def strip_layout_breaks(musicxml_text):
    """Returns (cleaned_text, num_removed). Removes every <print ...>
    element, whether self-closing (<print .../>) or wrapping child
    layout elements (<print ...>...</print>), leaving the rest of each
    measure untouched."""
    print_re = re.compile(r"<print(?:\s[^>]*)?/>\s*|<print(?:\s[^>]*)?>.*?</print>\s*", re.S)
    cleaned, removed = print_re.subn("", musicxml_text)
    return cleaned, removed


def main():
    if len(sys.argv) != 3:
        print("usage: strip_layout_breaks.py in.musicxml out.musicxml", file=sys.stderr)
        sys.exit(1)
    in_path, out_path = sys.argv[1], sys.argv[2]
    with open(in_path, "r", encoding="utf-8") as f:
        text = f.read()
    cleaned, removed = strip_layout_breaks(text)
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(cleaned)
    print(f"removed {removed} forced system/page break(s) -> wrote {out_path}", flush=True)


if __name__ == "__main__":
    main()
