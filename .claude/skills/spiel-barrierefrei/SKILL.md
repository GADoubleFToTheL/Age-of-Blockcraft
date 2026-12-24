---
name: spiel-barrierefrei
description: Menüs, Anzeigen und Einstellungen, die jeder bedienen und lesen kann. Beim Bauen oder Prüfen von Fenstern, Schriftgrößen, Kontrast, Farben, Tastatur-Bedienung, Untertiteln, Blitzen, Kamerawackeln und Grafik-Optionen. Nicht für Übersetzung (godot-uebersetzen) und nicht für den Zeichenstil.
---

# Accessible menus and UI (WCAG 2.2, read for games)

## So gilt das bei uns

- PC mit Maus und Tastatur. Ein Gamepad kann später dazukommen: Eingaben immer über Input-Actions, nie direkt auf Tasten prüfen.
- Oberfläche entsteht in `scripts/ui/*.gd`. Vorgaben für Einstellungen stehen in `data/settings.json`; was der Spieler verstellt, speichert schon `scripts/world/sounds.gd` in einer `ConfigFile`: dort anschließen, keinen zweiten Speicherweg bauen.
- Das ist eine Prüfliste, kein Bauauftrag: Gebaut wird, was im Fahrplan steht oder der Besitzer verlangt. Der Rest kommt dort unter „Ideen“. Offenes selbst entscheiden und unter „Entscheidungen“ festhalten.
- Bilder: `RES=1920x1080 tools/schauen.sh <name> <treiber.gd>` (`GODOT_PATH=/opt/godot/godot`), Bedienung mit `tools/schau/helfer.gd` (`_act`, `_key`, `_click`). Tests in `tests/`, vor „fertig“ `tools/pruefen.sh`.

| Lage | Datei |
|---|---|
| Fenster bei anderer Auflösung, Text abgeschnitten, Verankern | [layout.md](layout.md) |
| Lange Texte, Ton-Hinweise als Text, Farben im Spiel, Kamerabewegung, Hilfen | [in-game.md](in-game.md) |
| Vorlesen der Welt für Blinde (nur wenn verlangt) | [narration.md](narration.md) |
| alles andere | weiter unten |

These are the level A and AA rules of W3C's WCAG 2.2 for Godot UI, plus the AAA ones that cost little, tightened where
Microsoft's Xbox Accessibility Guidelines (XAG) are stricter, plus what the Game Accessibility Guidelines add. Cite the
criterion number when you report a problem.

## Keyboard and gamepad (2.1.1, 2.1.2, 2.4.3, 2.4.7, 3.2.1)

- Every menu works with a keyboard alone, through Godot's focus and the `ui_*` actions.
- For a later gamepad: **Godot 4.7's default `ui_accept` and `ui_cancel` have no gamepad button**: a pad can move focus but not press or go
  back. Add Joypad Button 0 (A) to `ui_accept` and Button 1 (B) to `ui_cancel` in Project Settings > Input Map, or at
  start-up:

  ```gdscript
  var press := InputEventJoypadButton.new()
  press.button_index = JOY_BUTTON_A
  InputMap.action_add_event("ui_accept", press)  # the same with JOY_BUTTON_B and "ui_cancel"
  ```
- When a screen opens, `grab_focus()` on the likely choice. Focus moves in visual order; set `focus_neighbor_*` where a
  container guesses wrong. Grids do not loop. A linear menu loops from last to first only with a cue on the wrap, a
  sound unlike the step sound; without one a player who cannot see never knows they are back at the top,
  so stop at the ends instead (Godot's own navigation does). Offer the setting (XAG 112). A short click on every focus
  move lets the steps be counted.
- The same items in the same order every time: nothing that appears only sometimes (an event mode)
  shifts what follows and breaks the count of presses a blind player memorised. An unavailable item stays, disabled.
- A dialog takes focus on its first control and keeps it inside until closed; every submenu has a constant way back.
- Every popup and sub-menu closes on `ui_cancel` and gives focus back to the control that opened it.
- The theme's `focus` stylebox is never empty: at least a 2 px outline at 1080p, 3:1 against the unfocused look.
- `ScrollContainer.follow_focus = true`, so the focused item is never scrolled out of view or left under a popup (2.4.11).
- Moving focus only moves focus: it never applies a setting or opens a screen.

## Seeing it (1.4.1, 1.4.3, 1.4.4, 1.4.5, 1.4.11, 2.5.8)

- Text size at launch, as body height (ascender to descender): at least 18 px at 1080p on PC
  (XAG 101). A sans-serif option, and a plain alternative to stylised fonts.
- Contrast: text 4.5:1, including disabled text at 3:1; only large text (36 px at 1080p, XAG 102) may drop to 3:1; focus rings, slider tracks, checkboxes, bars and HUD
  icons 3:1 against what is next to them. Measure after post-processing, over the worst point of a moving backdrop.
  `Color.get_luminance()` alone is wrong for this; WCAG's formula is:

  ```gdscript
  static func contrast(a: Color, b: Color) -> float:
  	var la: float = a.srgb_to_linear().get_luminance()
  	var lb: float = b.srgb_to_linear().get_luminance()
  	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
  ```
- Never colour alone: selected, locked, disabled, error, rarity and team states also get an icon, shape, pattern or word.
  An icon means one thing across the game. Boxes keep one shape language.
- Colours that mean something (friendly, enemy, danger, faction A) are defined once, in the theme or one static class, and
  scenes and code use the names; then a colour that fails a test is fixed everywhere at once.
- Two things that must never be confused are blue and orange: they stay apart for protanopes, deuteranopes and tritanopes.
  Red and green of similar brightness collapse into one olive for the first two.
- Key markers (team, squad, enemy, loot, path) get a player-chosen colour in the settings, a `ColorPickerButton` or a row of
  swatches. Recolour the markers and the UI rather than offer a filter over the whole screen: a filter changes the world the
  player sees and still does not guarantee the markers differ. The options sit on an Accessibility page.
- Clickable controls at least 24 x 24 px at 1080p (`custom_minimum_size`).
- Text is `Label`s with a font, never painted into textures (logos aside): it scales, translates and can be read aloud.
- A UI scale setting up to 200% (`get_window().content_scale_factor`, or theme font sizes) with nothing clipped and lists
  scrolling one way only. Take screenshots at 200% and at the smallest resolution (section below).

## Every resolution and aspect ratio

Layout bugs (blank labels, overflowing text, a game area stuck in a corner) are invisible to unit tests and headless
runs: look at real frames, at the target resolution and at least one other aspect ratio, after every UI change.

Set a stretch mode first (`canvas_items` with `expand` for UI anchored to edges): without one, a larger window shows the game in the top-left corner.
Anchoring and text over a 3D backdrop: [layout.md](layout.md).

## Screen readers (1.1.1, 1.3.1, 2.5.3, 4.1.2, 4.1.3)

Godot 4.7 talks to screen readers through AccessKit; its own controls report their kind and value.

- Use real controls (`Button`, `CheckBox`, `HSlider`, `OptionButton`, `TabContainer`), not ones drawn by hand.
- Icon-only and custom controls get `accessibility_name` (containing any visible text) and a `tooltip_text`.
- A slider is tied to its label: `accessibility_labeled_by_nodes`.
- Toasts ("Saved") set `accessibility_live = AccessibilityServer.LIVE_POLITE`,
  errors `LIVE_ASSERTIVE`, so they are read without taking focus.
- Leave `accessibility/general/accessibility_support` on Auto. Disabled turns screen readers off for everyone.

## Time, motion and sound (1.4.2, 2.2.1, 2.2.2, 2.3.1, 2.3.3)

- Menus never time out. Auto-advancing dialogue and timed prompts can be turned off or slowed ten times.
- At most three flashes a second over about 20% of the screen, with a lower limit for saturated red (XAG 118): menu transitions, hit flashes, lightning (2.3.1, a seizure risk). Check it
  against the hit rate, not one hit: a flash per hit at five hits a second fails.
- A reduce-motion setting turns off button bounce, screen shake, parallax and camera sway; head bob and sway also get a
  0 to 100% slider. Default it to on when
  `DisplayServer.accessibility_should_reduce_animation() == 1`, and a high-contrast theme when
  `DisplayServer.accessibility_should_increase_contrast() == 1`. They return 1, 0, or -1 when the system does not say (the
  first is only implemented on Windows and macOS), so the settings must exist either way.
- Separate volume and mute for each bus (ours: Effects, Music), apart from the master, and a mono option (XAG 105).
- Subtitles for all voiced dialogue, the opening cinematic included, on at first start or offered before the first line
  (1.2.2, XAG 104). Size: design to 46 px at 1080p, never under 28 px, and offer a size setting.
- Subtitle layout: bottom centre, in one place, inside a 5% safe margin; at most two lines of 38 characters (BBC; XAG 104
  allows 40), broken where the sense breaks; one sentence per subtitle; on screen long enough for 180 words a minute.
  Several at once: a new one enters at the bottom and pushes the oldest off the top, never a fixed row per speaker.
- The speaker's name in text, even when colour tells speakers apart. Every sound the player must react to (hazards and
  ordinary enemies too, not only bosses) as captions in brackets, short subject and verb ("[door slams]"), with an arrow
  for off-screen speakers and sounds. A story line outranks a combat bark and is never pushed off by one.
- A solid box behind subtitles with adjustable opacity (an outline or shadow alone breaks up over busy scenes), a sans
  serif in sentence case, a live preview at the real size in the settings, and presets once the options are many.

## Predictable and forgiving (2.5.2, 3.2.2, 3.2.3, 3.3.1, 3.3.4)

- Buttons act on release: keep `action_mode` at Button Release (the default), so sliding off cancels a press.
- Confirm and Back are the same buttons, in the same place, on every screen; the button-hint bar never moves.
- Changing a setting stays in the menu; a new display mode asks to keep or revert.
- Deleting or overwriting a save, and quitting unsaved ask first, with focus on the safe choice, and never by
  holding a button (XAG 115).
- Errors (a name that is too long, a key already bound) are said in text next to the field, with the fix if known.
- Each screen shows its title; nested menus show where you are ("Settings: Controls").
- Drag-and-drop also works by select, then place (2.5.7).

## Settings every game has (Game Accessibility Guidelines)

- Every setting survives a restart (`ConfigFile` under `user://`); the subtitle choice comes before the first sound.
- A game-speed setting (`Engine.time_scale`), a display mode that includes Windowed, and a field of view slider. Debug switches such as invincibility and slow motion stay in, as assist options.
- Continue or Play has focus on the title screen; the pause menu has a controls page built from the input map, so it
  follows remapping; an accessibility page explains each option.
- Buttons never move while they can be clicked; warnings and short prompts sit near the centre or the action; instructions
  pair text with an input glyph or icon.
- Many options need presets by need (vision, hearing, motion, motor), each changing several settings in one choice:
  God of War Ragnarok's 65 to 70 options overwhelmed players without them. Offer the presets, with language, subtitles and
  text size, on a first-launch screen that asks first: skip, or a guided setup.
- Mark every setting that differs from its default, whether the player or a preset changed it, with colour and a symbol
  (Ragnarok used blue text; colour alone fails 1.4.1). Setting it back to the default clears the mark; offer a reset
  per setting and for all.
- A setting playtesters cannot find goes in every category they look in (Ragnarok lists auto pickup under gameplay and
  accessibility): one setting with one value shown on both pages, never two copies that drift apart.
- Text size belongs on that first screen: nearly 60% of Ragnarok's players moved it to large, one step above the default.
  Design at the default size, then check the largest for clipping and scrolling ([layout.md](layout.md)).
- Cognitive load (panel, GDC 2024): content warnings name each topic ("serious topics" lets nobody decide), come just
  before the scene with a way to pause or hide it, and are listed on the store page too (the Dead Space remake). A phobia
  option is a graded slider (Grounded's spiders, down to a blob), since the trigger differs per person. Control prompts
  can stay on screen; saving works at any moment, so a hard part is never replayed.
- Save only the values that differ from their defaults, so a default improved in a patch reaches players who never touched
  it.

## Narrating the world (blind and low-vision players)

Screen readers read controls, not the world: describe objects, places and tutorials through `DisplayServer.tts_speak`,
on demand only (one assist action speaks what is focused and stops it), state then name then a short description, with
music and effects ducked while it speaks and a positional cue at the object. Turn on `audio/general/text_to_speech`.
Read [narration.md](narration.md) before building it.
A turn-based or story game can aim to be playable with the screen off, a goal you can test: every state change has a
sound or a spoken cue.

## In play

Long text (5 to 15 words a line, reveal speed), which sounds to caption, subtitle channels, rarity and colour fixes, a
high-contrast layer, world-space HUD, debug switches as assists and self-narrated menus: [in-game.md](in-game.md).

## Prove it

- Drive each menu with `ui_down`, `ui_accept` and `ui_cancel` only (`_act` in `tools/schau/helfer.gd`), without `_click`, and
  check which control has focus with `get_viewport().gui_get_focus_owner()`.
- Pictures at 1920x1080, 1280x720 and one wider ratio, and at 200% UI scale if there is a scale setting.
- Two states told apart by colour need a second cue; check the picture in grey (`Image.convert(Image.FORMAT_L8)`) as a quick
  test.
