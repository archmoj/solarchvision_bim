# Command line

The command line is a text console you can use instead of (or alongside)
the mouse: type a command and press `Enter` to run it.

Use `TAB` to show or hide the command line, or click inside/outside the
command line area (the dark region at the bottom).

Commands are **not** case-sensitive - `SETLAT 45.5`, `setlat 45.5` and
`SetLat 45.5` all do the same thing. A few commands contain a `.` or a
`/` as part of their name (e.g. `SAVE.AS`, `SHADE.WIRE`) - that's a
literal part of the name, not punctuation to skip.

A few commands have both a dotted, single-token spelling (`SAVE.AS`,
`IMPORT.OBJ`, ...) and their own on-screen menu caption with spaces in
it (`Save As`, `Import OBJ`, ...) - typing either form with a path now
reaches the same path-taking behavior; see this doc's own note under
"Core commands" for the one remaining case where the caption
deliberately stays bare/dialog-only instead (`Attempt Revise Schedule
From Candidate`).

Previously, typing a spaced caption followed by a path did **not**
reliably work - `Save As <path>` was misread as the single-word `Save`
command with `<path>`'s first word ("As") as the filename, and every
`Import X <path>` caption either failed with "Unrecognized command!" or
silently opened that format's file dialog instead, discarding the typed
path. Both are now fixed - every caption form behaves the same as its
dotted counterpart, path included.

You can also run a whole file of commands, one per line, with
`RUN.SCRIPT <file>`; a few example scripts are included in this folder
(`primitives.svs`, ...). For proper
syntax highlighting of these `.svs` files in VS Code, see
[`tools/vscode-svs-language`](../tools/vscode-svs-language).

A line starting with `=` (a bare `=======` divider, as `test/views.svs`
uses between viewports, or an `=Section Name` marker - the text after
the `=` doesn't matter) splits a script into sections, each of which
runs on its own rendered frame rather than all at once. This matters
whenever a section changes something - the camera, the shading mode,
`+MapZoom`, ... - that a following `REC.PNG` in the *same* script needs
to actually be visible on screen before it's captured: without a
divider between them, only the last such section would ever get
rendered and saved, since switching views and taking a screenshot are
each cheap state changes, but only one frame's worth of actual
rendering happens between one command and the next. Works in a script
loaded at startup, from `RUN.SCRIPT` typed on the live command line, and
when pasting a multi-line script directly into the command line.

The reference itself is split across a few files, so each one stays a
readable size - the full index below lists every subsection across all
four, with each one's own line count, so you can see how big a topic
is before opening it:

1. **[Core commands](docs/core-commands.md)** - file operations, object
   creation, selection, editing, camera and viewport control. Most take
   their arguments as `key=value` pairs on the same line. `=` and `:`
   are fully interchangeable as the key/value separator, for every one
   of these commands with no exceptions: the script-line tokenizer
   normalizes every `=` to `:` before any command ever sees its
   arguments (`tokenizeScriptLine` in `runScriptDispatch.pde`), so
   `Box m=11 dx=8` and `Box m:11 dx:8` parse identically. There is no
   per-command convention to remember here - write whichever one you
   find more readable (this repo's own `command/test/*.svs` files use
   both, sometimes in the same script).
2. **[Spinner and toggle value commands](docs/spinner-and-toggle-commands.md)** -
   one command per numeric or on/off control in the user interface (dates,
   camera settings, palettes, latitude/longitude, and 245 more). Each
   takes a single value: `command_name value`.
3. **[Other menu commands](docs/other-menu-commands.md)** - these
   correspond to menu items and toolbar buttons rather than numeric
   values: type the name shown (spaces are fine) and press `Enter`;
   none of them take an argument.
4. **[Schedule](docs/schedule.md)** - the `Schedule` top-menu tab's own
   WBS/Activity/Link commands. Split out into its own file since it's
   by far the largest single topic here (800+ lines) - conceptually
   still one of the "Other menu commands" above, just too big to leave
   folded into that file.

<!-- toc -->
- [Core commands](docs/core-commands.md) - 1236 lines
  - [File and session](docs/core-commands.md#file-and-session) - 489 lines
  - [Location](docs/core-commands.md#location) - 32 lines
  - [Selection and editing](docs/core-commands.md#selection-and-editing) - 161 lines
  - [Extra Params](docs/core-commands.md#extra-params) - 45 lines
  - [Object creation](docs/core-commands.md#object-creation) - 285 lines
  - [Mesh creation](docs/core-commands.md#mesh-creation) - 16 lines
  - [Polyline, Arc and Spline creation](docs/core-commands.md#polyline-arc-and-spline-creation) - 68 lines
  - [Section creation](docs/core-commands.md#section-creation) - 36 lines
  - [Hover creation](docs/core-commands.md#hover-creation) - 27 lines
  - [Viewports](docs/core-commands.md#viewports) - 9 lines
  - [Camera control](docs/core-commands.md#camera-control) - 16 lines
  - [Views](docs/core-commands.md#views) - 7 lines
  - [Shading and rendering](docs/core-commands.md#shading-and-rendering) - 26 lines
  - [Undo and redo](docs/core-commands.md#undo-and-redo) - 17 lines
- [Spinner and toggle value commands](docs/spinner-and-toggle-commands.md) - 421 lines
  - [Date](docs/spinner-and-toggle-commands.md#date) - 10 lines
  - [Analysis window](docs/spinner-and-toggle-commands.md#analysis-window) - 10 lines
  - [Sampling and forecast sources](docs/spinner-and-toggle-commands.md#sampling-and-forecast-sources) - 17 lines
  - [Location](docs/spinner-and-toggle-commands.md#location) - 7 lines
  - [Weather-station display](docs/spinner-and-toggle-commands.md#weather-station-display) - 15 lines
  - [Camera](docs/spinner-and-toggle-commands.md#camera) - 8 lines
  - [Selection tools (3D-select)](docs/spinner-and-toggle-commands.md#selection-tools-3d-select) - 34 lines
  - [New-object defaults (3D-create)](docs/spinner-and-toggle-commands.md#new-object-defaults-3d-create) - 70 lines
  - [Modify tools (3D-modify)](docs/spinner-and-toggle-commands.md#modify-tools-3d-modify) - 30 lines
  - [Export defaults (3D-export)](docs/spinner-and-toggle-commands.md#export-defaults-3d-export) - 13 lines
  - [Land](docs/spinner-and-toggle-commands.md#land) - 23 lines
  - [Sky, sun, moon and atmosphere](docs/spinner-and-toggle-commands.md#sky-sun-moon-and-atmosphere) - 30 lines
  - [Shading colour palettes](docs/spinner-and-toggle-commands.md#shading-colour-palettes) - 41 lines
  - [Solid and solar impact analysis](docs/spinner-and-toggle-commands.md#solid-and-solar-impact-analysis) - 40 lines
  - [Wind roses and wind flow](docs/spinner-and-toggle-commands.md#wind-roses-and-wind-flow) - 10 lines
  - [Other Display toggles](docs/spinner-and-toggle-commands.md#other-display--toggles) - 13 lines
  - [Miscellaneous](docs/spinner-and-toggle-commands.md#miscellaneous) - 12 lines
  - [Developer/debug](docs/spinner-and-toggle-commands.md#developerdebug) - 9 lines
- [Other menu commands](docs/other-menu-commands.md) - 780 lines
  - [Open a menu-bar tab](docs/other-menu-commands.md#open-a-menu-bar-tab) - 16 lines
  - [Keyboard map](docs/other-menu-commands.md#keyboard-map) - 12 lines
  - [Switch to a click-to-create tool](docs/other-menu-commands.md#switch-to-a-click-to-create-tool) - 34 lines
  - [Object-property tools (Pick / Change / Assign)](docs/other-menu-commands.md#object-property-tools-pick--change--assign) - 18 lines
  - [Reassign (typed-value property edits)](docs/other-menu-commands.md#reassign-typed-value-property-edits) - 23 lines
  - [Selection](docs/other-menu-commands.md#selection) - 16 lines
  - [Groups](docs/other-menu-commands.md#groups) - 17 lines
  - [Deleting](docs/other-menu-commands.md#deleting) - 8 lines
  - [%](docs/other-menu-commands.md#%25) - 89 lines
  - [Show, hide and show/hide](docs/other-menu-commands.md#show-hide-and-showhide) - 29 lines
  - [Camera and view navigation](docs/other-menu-commands.md#camera-and-view-navigation) - 49 lines
  - [Drag-based view navigation](docs/other-menu-commands.md#drag-based-view-navigation) - 29 lines
  - [Map navigation](docs/other-menu-commands.md#map-navigation) - 4 lines
  - [Move / rotate / scale by axis](docs/other-menu-commands.md#move--rotate--scale-by-axis) - 22 lines
  - [Mouse-wheel commands](docs/other-menu-commands.md#mouse-wheel-commands) - 55 lines
  - [Screenshots and recording](docs/other-menu-commands.md#screenshots-and-recording) - 16 lines
  - [Weather and climate data](docs/other-menu-commands.md#weather-and-climate-data) - 62 lines
  - [Input and post-processed data layers](docs/other-menu-commands.md#input-and-post-processed-data-layers) - 13 lines
  - [Impact analysis](docs/other-menu-commands.md#impact-analysis) - 18 lines
  - [Analysis graph navigation](docs/other-menu-commands.md#analysis-graph-navigation) - 71 lines
  - [Default 3D-model scene presets](docs/other-menu-commands.md#default-3d-model-scene-presets) - 35 lines
  - [Shading](docs/other-menu-commands.md#shading) - 19 lines
  - [Geometry editing](docs/other-menu-commands.md#geometry-editing) - 97 lines
  - [Cloning and placement](docs/other-menu-commands.md#cloning-and-placement) - 8 lines
  - [Reference box and pivot](docs/other-menu-commands.md#reference-box-and-pivot) - 10 lines
  - [About](docs/other-menu-commands.md#about) - 4 lines
- [Schedule](docs/schedule.md) - 709 lines
<!-- tocstop -->
