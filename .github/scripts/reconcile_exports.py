#!/usr/bin/env python3
"""Reconcile export-domains' actual output against the known matrix
(.github/scripts/xml_export_matrix.json), used by xml-export.yml's
collect-all-models job.

Same idea as src/solarchvision_bim/shadeViewport3D.pde's own pass-1 ->
listSuspectPixels() -> single-pass repair sequence (see that file's own
comments around its "suspect pixel" repair loop), applied to a CI matrix
instead of a frame buffer: a bulk parallel pass (156 export-domains jobs)
occasionally leaves isolated holes (one job timing out after both of its
own retries), a detection step finds exactly which ones without being
fooled by a domain going fully dark, and a cheap, narrowly-scoped repair
pass re-does only the flagged work rather than the whole matrix - folded
back into the same output before anything downstream reads it, the same
way the shading repair loop writes straight back into shadeBuffer before
pass 2 reads it.

Deliberately reconciles against the *matrix* file, not purely against
patterns already present in the merged sample data: inferring "what
should be there" from surviving samples alone has two real blind spots
a CI job doesn't get the luxury of ignoring the way a pixel buffer can -
a domain that failed *completely* (zero surviving chunks to infer a gap
from) and a gap sitting at the very start or end of a domain's own range
(no bracketing data on one side to notice the hole against). The matrix
file is already a complete, authoritative list of what should exist, so
reconciling against it catches every failure shape, not just the common
middle-of-the-range one - a global domain-wide failure is the one case
this most needs to catch, since it's also the case repair should *not*
attempt to fix (see REPAIR_SKIP_THRESHOLD below).

This step always runs, success or not - it's this pipeline's own
standing QA report, not just a repair trigger (see xml-export.yml's own
comment on why). A clean day gets a quick "149/149 present" entry in
that day's job summary; a day with gaps gets the per-domain breakdown
and, if any gaps are being retried, a record of exactly which ones.

Usage: reconcile_exports.py <path to xml_export_matrix.json> <all-xml dir>
"""

import glob
import json
import os
import sys

# Per-domain, not global (see this file's own module docstring and
# xml-export.yml's own comment on why per-domain is the right unit): if
# a domain has lost most of its own chunks, that's much more likely to
# mean its source is briefly unavailable than that 75% of 149 unrelated
# jobs across seven different domains all had a bad timeout at once - and
# retrying into a genuine source outage just burns CI minutes timing out
# again. Below this per-domain threshold, a gap is treated as the
# ordinary flaky case this whole mechanism exists to patch.
REPAIR_SKIP_THRESHOLD = 0.75

# Backstop across every domain combined, independent of the per-domain
# threshold above: several domains each sitting just under 75% missing
# could otherwise queue a long tail of retries in one run. Caps the
# total repair attempts this job will make in one run; anything beyond
# this count stays missing this time and gets another chance tomorrow.
REPAIR_TOTAL_CAP = 20


def artifact_dir(all_xml_dir, entry):
    name = "%s-xml-output-%d-%d-bim" % (entry["domain"], entry["begin"], entry["end"])
    return os.path.join(all_xml_dir, name)


def main(argv):
    if len(argv) != 3:
        sys.stderr.write("usage: reconcile_exports.py MATRIX.json ALL_XML_DIR\n")
        return 2

    matrix_path, all_xml_dir = argv[1], argv[2]
    os.makedirs(all_xml_dir, exist_ok=True)

    with open(matrix_path, "r", encoding="utf-8") as f:
        matrix = json.load(f)["range"]

    by_domain = {}
    for entry in matrix:
        by_domain.setdefault(entry["domain"], []).append(entry)

    missing = []
    present_count = 0
    for entry in matrix:
        d = artifact_dir(all_xml_dir, entry)
        if os.path.isdir(d) and glob.glob(os.path.join(d, "*.xml")):
            present_count += 1
        else:
            missing.append(entry)

    lines = []
    lines.append("## Export matrix QA (export-domains vs. the known matrix)")
    lines.append("")
    lines.append("| Domain | Expected | Present | Missing | Missing % | Action |")
    lines.append("|---|---|---|---|---|---|")

    repair_candidates = []
    for domain in sorted(by_domain):
        entries = by_domain[domain]
        expected = len(entries)
        domain_missing = [e for e in missing if e["domain"] == domain]
        n_missing = len(domain_missing)
        pct = (100.0 * n_missing / expected) if expected else 0.0

        if n_missing == 0:
            action = "none needed"
        elif (n_missing / expected) >= REPAIR_SKIP_THRESHOLD:
            action = "skipped - likely unavailable at source, not retried"
        else:
            action = "queued for repair"
            repair_candidates.extend(domain_missing)

        lines.append(
            "| %s | %d | %d | %d | %.1f%% | %s |"
            % (domain, expected, expected - n_missing, n_missing, pct, action)
        )

    total_expected = len(matrix)
    total_missing = len(missing)
    total_pct = (100.0 * total_missing / total_expected) if total_expected else 0.0
    lines.append("")
    lines.append(
        "**Total: %d/%d present (%d missing, %.1f%%).**"
        % (present_count, total_expected, total_missing, total_pct)
    )

    capped = len(repair_candidates) > REPAIR_TOTAL_CAP
    if capped:
        repair_candidates = repair_candidates[:REPAIR_TOTAL_CAP]

    if repair_candidates:
        lines.append("")
        lines.append(
            "Repair candidates this run (%d%s):"
            % (len(repair_candidates), ", capped - see job log for the rest" if capped else "")
        )
        for e in repair_candidates:
            lines.append(
                "- `%s` hours %d-%d (step %d)" % (e["domain"], e["begin"], e["end"], e["step"])
            )
    elif total_missing:
        lines.append("")
        lines.append("No gaps queued for repair this run (all above the skip threshold, or the cap).")

    summary_md = "\n".join(lines) + "\n"
    print(summary_md)

    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as f:
            f.write(summary_md)

    with open(os.path.join(all_xml_dir, "_repair_candidates.json"), "w", encoding="utf-8") as f:
        json.dump(repair_candidates, f)

    output_path = os.environ.get("GITHUB_OUTPUT")
    if output_path:
        with open(output_path, "a", encoding="utf-8") as f:
            f.write("needs_repair=%s\n" % ("true" if repair_candidates else "false"))
            # Wrapped as {"range": [...]} rather than a bare array - the
            # exact same shape xml_export_matrix.json itself uses - so
            # xml-export.yml's own repair-domains job can hand this
            # straight to its strategy.matrix via fromJson() and reuse
            # matrix.range.domain/begin/end/step unchanged from export-
            # domains' own steps, with zero reshaping in between.
            f.write("repair_candidates=%s\n" % json.dumps({"range": repair_candidates}, separators=(",", ":")))

    # Deliberately always exits 0: this step is QA plus planning, never
    # the failure gate. The merge step downstream is the sole hard-fail
    # condition (zero files to merge at all, even after any repair) -
    # see xml-export.yml's own comment on why that's the only case that
    # should fail the workflow.
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
