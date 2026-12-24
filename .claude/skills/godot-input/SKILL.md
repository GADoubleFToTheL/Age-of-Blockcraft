---
name: godot-input
description: "Eingaben in Godot (Maus, Tastatur, Gamepad), Input-Actions in project.godot, Tasten umbelegen und speichern, verlorene oder doppelte Tastendrücke, Tippfehler in Eingabe-Namen finden. Nicht für Touch, nicht für Menü-Fokus und Fenster (godot-ui)."
---

# godot-input — actions, not devices

Gameplay reads actions; keyboard, mouse, a gamepad and a scripted driver all fill the same ones.

## So gilt das bei uns
- Jede Eingabe ist eine Input-Action in `project.godot`, nie eine feste Taste im Code. PC mit Maus und Tastatur, kein Touch.
- `GODOT_BIN=/opt/godot/godot` für den Selbsttest. Eigene Tests kommen als gdUnit4-Reihe nach `tests/` (`tools/test.sh`), fertig ist etwas erst mit `tools/pruefen.sh`.
- `resources/input_reader.gd` ist ein Muster, kein Auftrag, unsere Figur umzubauen.
- **Lücken in `resources/rebind_store.gd`, vor dem Übernehmen schließen:**
  - Strg, Umschalt und Alt werden nicht mitgespeichert: `to_dict()` merkt sich nur die Taste, aus Strg+K wird K.
  - Kein Schutz für Menü- und Abbrechen-Taste: `capturable()` nimmt auch Esc an.
  - `save_bindings()` schreibt direkt in die Datei, ohne Zwischendatei. Ein Absturz dabei hinterlässt eine kaputte Datei.
  - Bei uns liegen Tasten absichtlich doppelt, je nachdem ob Figur, Karte oder Inventar offen ist (z. B. E: `interact` und `map_rotate_right`, linke Maustaste: `mine`, `map_select`, `inventory_select`). `rebind()` hält das für einen Konflikt und tauscht. Nur innerhalb derselben Gruppe vergleichen.

## Situation → where to read

| Situation | Read |
|---|---|
| "The jump is missed sometimes", "it jumps twice", "it only fails at high frame rates" | *Missed or doubled jumps* below |
| Adding actions: `project.godot` text, `InputMap` at runtime, `ui_*`, deadzones, several pads | `reference/actions.md` |
| A struct the motor reads; a jump buffer; scripted input for an AI or a test | *One reader* below, `resources/input_reader.gd` |
| Mouse look and mouse aim | `reference/actions.md` → "Mouse" |
| "Press a key to rebind", conflicts, saving to `user://`, reset to defaults | `reference/rebinding.md`, `resources/rebind_store.gd` |
| A typo in an action name; an action nothing can press | `scripts/input_check.py` |

## Missed or doubled jumps

What the engine does with injected events, at `--fixed-fps` 30, 60 and 120 against the default
60 physics ticks:

- `Input.is_action_just_pressed` read in `_physics_process` is true in **exactly one tick per
  press**: not twice when a frame holds two ticks, not lost when a frame holds none. Read in
  `_process` it is true in exactly one frame.
- A tap pressed and released before the next event flush still reports `just_pressed` (and
  `just_released`) once, while `Input.is_action_pressed` is never true for it.
- `Input.parse_input_event` is buffered: the action changes at the next frame's flush.
  `Input.action_press` changes it at once and calls no `_input`.
- A key repeat arrives as an echo: the action stays pressed and `just_pressed` does not fire
  again; `InputEvent.is_action_pressed` ignores echoes unless `allow_echo` is true.

So a missed or doubled jump is the game's code. Six presses (four taps, one tap shorter than a
frame, one long hold) give these jump counts per pattern:

| How the jump is read | 30 fps | 60 fps | 120 fps |
|---|---|---|---|
| `is_action_just_pressed` polled in `_physics_process` | 6 | 6 | 6 |
| `input_reader.gd`: `consume_jump()` in `_physics_process` | 6 | 6 | 6 |
| `_process` sets `want = is_action_just_pressed(...)`, the tick jumps on `want` | **12** | 6 | **4** |
| the same, the tick clears `want` after jumping | 6 | 6 | **4** |
| `_unhandled_input` jumps on the event **and** the tick polls | **12** | **12** | **12** |
| `is_action_pressed` and on the floor | the short tap: **0**; the hold: jumps again on every landing |

The causes, in the order to suspect them:

1. **Two readers.** An `_input` or `_unhandled_input` handler and a poll both act on one press.
   One place reads the jump.
2. **A flag written every frame and read every tick.** Below the tick rate the next frame's two
   ticks both see it (doubled); above it a frame with no tick overwrites it with false before the
   tick comes (missed). Read in the tick, or latch it (`want = want or ...`) and clear it in the tick.
3. **Held instead of pressed.** `is_action_pressed` misses the short tap and re-jumps while held.
4. **The press came a few ticks before landing.** `just_pressed and is_on_floor()` drops it; a
   buffer (0.12 s in the reader) keeps it until the body lands.
5. **Something else writes `velocity` after the jump** in the same tick: a second writer.

## One reader

`resources/input_reader.gd` is a `Node` under the player. It samples the InputMap in
`_physics_process` at `process_physics_priority = -100`, so it runs before the motor in the same
tick, and exposes `move` (`Input.get_vector`, length ≤ 1), `jump_held`, `look` (captured mouse
motion this tick, radians) and `last_device`. The motor calls `consume_jump()` once per tick.

```gdscript
const InputReader = preload("res://input/input_reader.gd")
@onready var input: InputReader = $InputReader

func _physics_process(delta: float) -> void:
	if is_on_floor() and input.consume_jump():
		velocity.y = jump_velocity
	velocity.x = input.move.x * run_speed
	move_and_slide()
```

A test or an AI sets `from_device = false` and calls `drive(move, jump_down)` each tick before
the motor; a rising edge of `jump_down` buffers a press exactly as a device does.

The reader checks its five action names in `_ready` and fails loudly (`ERROR:`) if one is
missing, instead of reading nothing for the rest of the run.

## Actions in short

- Name actions after intent (`jump`, `dash`, `move_left`), never after a key. Built-in `ui_*`
  actions exist in every project and drive Control focus; give gameplay its own.
- Define them in `project.godot` (`[input]`, one `Object(InputEvent...)` per event) or at
  runtime with `InputMap.add_action` and `InputMap.action_add_event`. A
  `ProjectSettings.set_setting("input/...")` alone does **not** register an action;
  `InputMap.load_from_project_settings` does, and it drops every action added at runtime.
- Bind keys by `InputEventKey.physical_keycode`: the key's place on a US QWERTY board, which
  keeps WASD where the fingers are on other layouts. Show its label with
  `DisplayServer.keyboard_get_label_from_physical`.
- A pad event with `device` -1 matches every pad; one with 0 matches only pad 0, which is how a
  second local player gets their own actions. Stick strength is rescaled past the deadzone:
  with 0.2, a stick at 0.3 reads 0.125 (`Input.get_action_raw_strength` still says 0.3).

The `project.godot` text, per-player actions, deadzones and mouse aim: `reference/actions.md`.

## Check it headless

```bash
python3 scripts/input_check.py /home/user/Age-of-Blockcraft            # FAIL per undefined name, exit 2
python3 scripts/input_check.py /home/user/Age-of-Blockcraft --strict   # actions with no event fail too
```

It reads `project.godot`, `InputMap.add_action` calls and every literal action name in `.gd`,
`.tscn` and `.tres` files (`Input`, `InputMap` and `InputEvent` calls, `get_axis`,
`get_vector`, `action = "..."` in scenes, `var action_* = &"..."` defaults) and
fails on a name no InputMap defines, with the nearest real name. The engine only reports a bad
name when the line runs (`ERROR: The InputMap action "jmup" doesn't exist.`), so a typo in a rare
branch survives every load check. Names built at runtime are counted as dynamic and not checked.

`input_check.py --selftest` runs the lint on fixtures, then this skill's resources in a temp
project headless: the timing table above, the buffer, `drive()`, mouse look, pad devices,
deadzones, echoes and a rebinding saved in one process and loaded in the next.

## Discipline

- **Gameplay never calls `Input` directly.** It reads the reader, so a device
  and a script are interchangeable and the motor is testable.
- **Sample in the tick that consumes.** Anything a physics motor uses is read in
  `_physics_process`; anything visual (camera look, UI) may read per frame.
- **Buffer presses, not holds.** A press lives for a fixed time and is used once; a hold is read
  fresh every tick.
- **One owner per action.** If a menu and the player both answer to `jump`, pausing must stop the
  player reading it.
- **Every change ends with `tools/pruefen.sh`** — and with `input_check.py` when an action name moved.
