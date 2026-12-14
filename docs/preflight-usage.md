# Using `Preflight` (use cases, not mechanics)

`src/solarchvision_bim/preflight.pde`'s own header comment documents
what `Preflight <command...>` does and how (the allowlist, the
snapshot/restore mechanics, the JSON schema). This doc is the other
half: when reaching for it actually pays off, with two real examples
from the investigation that produced it — fixing the quarter-pane
building shot in `command/test/schedule_calendar_strip_viewport2d.svs`
(and its two `_climate_*` siblings). Both are `.svs` script lines, run
exactly like any other engine command, just prefixed with `Preflight`.

## 1. Diagnosing a camera move that looks plausible but isn't

That script's last step before its final screenshot used to be a flat
`+MoveTowardsSelection -1.5`, justified by a comment claiming it moved
the camera "most of the way towards whatever was last selected." That
comment was wrong — an intervening `Select Model1Ds nothing` had
already cleared the entire selection (`Select3D.deselectAll()`, not
just the `Model1Ds` category), so the move was actually heading toward
the world origin by accident.

Confirming this without Preflight would mean re-rendering the full
shot at several values and eyeballing whether the building looked
closer or farther — slow, and easy to misread, since two renders that
both "look roughly okay" can still both be wrong for different
reasons. With Preflight, the same selection and the same command can
be probed directly, repeatedly, in one script run, reading exact
numbers instead of comparing screenshots:

```
Select Faces All
Preflight +MoveTowardsSelection -1.5
Preflight +MoveTowardsSelection -2.0
Preflight +MoveTowardsSelection -2.5
Preflight +MoveTowardsSelection -3.0
```

Each line prints one JSON report (header, one line per selected
vertex, summary). Reading the `after.imageY` values for one vertex
across the four calls:

```
-1.5 -> imageY  16.78
-2.0 -> imageY  14.83
-2.5 -> imageY  13.51
-3.0 -> imageY  12.57
```

Image coordinates were *shrinking* as the dolly-in amount grew —
exactly backwards from what "moving towards the selection" should do,
and the kind of pattern that's obvious in a column of numbers but easy
to miss across four separately-rendered screenshots. That's what
confirmed the pivot was wrong before any code was touched.

## 2. Validating a camera move before spending a render on it

Once the real fix needed a different projection (`Perspective`
instead of `Orthographic` — see the comment above
`Perspective`/`Hide Sun Grid`/`Hide Sun Path` in the same script for
why), the obvious tool — `Zoom to Fit Selection` — turned out to
blow up on this building's shape: its closed-form solve tries to
satisfy every selected corner's screen bounds in one camera move, and
on a shape whose nearest corner sits at a steep off-axis angle to the
eye, that solve diverges into a degenerate shot (confirmed by actually
rendering it first — Preflight doesn't replace that check, it only
prevents re-discovering the same failure by trial and error afterward).

The replacement — `Select Groups All` + `Look at Selection` (a plain
rotate-to-pivot, no per-corner fit) + a single `+MoveTowardsSelection`
dolly — needed a hand-picked distance. Before committing to any one
value, every candidate was swept with Preflight, keeping the real
camera untouched between tries:

```
Select Groups All
Look at Selection
Preflight +MoveTowardsSelection -1.7
Preflight +MoveTowardsSelection -1.75
Preflight +MoveTowardsSelection -1.8
Preflight +MoveTowardsSelection -1.85
Preflight +MoveTowardsSelection -1.9
Select Model1Ds nothing
```

For each, the summary line's `inBoundsAfter` count (every selected
vertex still on-screen) and the extreme `after.imageY` value (how much
of the pane's half-height it used) made it possible to pick the
*closest* value that still kept the whole building in frame — `-1.75`,
landing at roughly the same 10% margin this codebase's own
`FIT_SELECTION_MARGIN` (`viewport3D.pde`) already uses elsewhere —
without a single real render in the loop. Only after settling on that
number did the actual (non-`Preflight`-prefixed) command go into the
script, followed by a real render to confirm the visual result.

## The pattern

Preflight answers "where would this camera command put these
vertices," cheaply and repeatably, for commands already known to be
pure camera moves (see the allowlist). It's for the part of a camera
problem that's actually about numbers — is this pivot right, is this
move monotonic, does this value clip anything — not for the part
that's about how the shot looks (shading, overlays, composition). Both
examples above still ended in a real render before the fix was
considered done; Preflight only cut down how many of those renders
were needed to get there.
