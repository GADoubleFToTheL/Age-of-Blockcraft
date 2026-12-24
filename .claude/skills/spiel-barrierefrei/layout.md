# Resolution, layout and readability

Layout bugs (blank labels, overflowing text, unreadable icons, a game area stuck in a corner) are invisible to unit tests and
to headless runs. Look at real frames.

## See it

`RES=1920x1080 tools/schauen.sh <name> <treiber.gd>` plays the game by a script and takes pictures; `RES=1280x720` and a
wider ratio such as `RES=2560x1080` for the others. Open every picture and check every screen, at the target resolution and
at least one other aspect ratio, after every UI change. Keep the earlier pictures and compare.

## Project settings

Stretch mode `canvas_items` with aspect `expand`, for UI anchored to edges: wider screens show more, no letterboxing. Without
a stretch mode, a larger window shows a UI built with fixed positions in the top-left corner. Our `project.godot` sets none today.

## Rules

- Anchor every control to an edge or the centre; never place absolute positions on the root
  (`set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)`).
- 3D camera: keep the vertical field of view (`keep_aspect = Camera3D.KEEP_HEIGHT`) so the play area always fills
  the height and wider screens show more scenery.
- Shrink-to-fit and autowrap fight each other: a wrapped label keeps its nominal size and skips shrinking.
- Readability over a busy 3D backdrop: dim it, or put text on an opaque panel. Semi-transparent panels let titles behind
  them show through.
- Text and icons need contrast that survives a post-process grade (posterize, tint, vignette); check in a
  picture of the running game.
- What matters most is drawn biggest, not equal to everything else (Zach Gage's three reads, GDC).
  Menus not needed during play slide away and come back on a key (Really Bad Chess). A colour change that teaches a rule
  animates across the pieces rather than popping in, or players take it for decoration (TypeShift).

## Test what you can

Behaviour (a button opens the right screen, a label shows the score) belongs in a test in `tests/`;
appearance belongs in a picture.
