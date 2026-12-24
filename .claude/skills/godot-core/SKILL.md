---
name: godot-core
description: "Godot-4.7-Befehle und Klassen (auch Voxel*) genau nachschlagen statt raten, veraltete Godot-3-Namen erkennen, Neues von 4.5 bis 4.7, Kommandozeile, Projekt und Szenen als Text überblicken. Vor GDScript mit unsicheren Namen. Nicht für Prüfläufe (godot-verify), Tempo oder Oberfläche."
---

# Godot Core (4.7.2)

## So gilt das bei uns
- Engine: `GODOT_PATH=/opt/godot/godot` (4.7.2 mit eingebautem Voxel Tools 1.7). Ohne die Variable finden die Skripte sie nicht.
- `scripts/api_lookup.py` fragt genau diese Engine (`--dump-extension-api-with-docs`), auch die `Voxel*`-Klassen. Nichts wird aus dem Netz geladen. Folge: Bei Projekt-Einstellungen und `@export…` kommen Name, Typ und Vorgabe, aber keine Beschreibung.
- Szenen ändern wir als Text, danach laden und prüfen. Spielinhalte stehen als JSON in `data/`, nicht als `.tres`.
- Maßgeblich für „fertig“ ist `tools/pruefen.sh`, einzelne Testreihen laufen mit `tools/test.sh`, Bilder macht `tools/schauen.sh` (die Agenten sehen sie selbst an).
- `--check-only` meldet bei Skripten, die einen Autoload nennen, falsche Fehler.

| Lage | Datei lesen |
|---|---|
| Code aus dem Gedächtnis schreiben, alte Namen | [references/godot3-traps.md](references/godot3-traps.md) |
| Könnte etwas neu sein (4.5 bis 4.7) oder erst in 4.8 dazugekommen sein | [references/whats-new.md](references/whats-new.md) |
| Schalter von Godot auf der Kommandozeile | [references/cli.md](references/cli.md) |

Script paths below are relative to this skill's folder. The scripts print one compact JSON object. Run them; you don't need to read them.

## Non-negotiables
1. **Never guess an API.** Your training data mixes Godot 3 and several 4.x versions. Check names, signatures and defaults before you use them:
   `python3 scripts/api_lookup.py Class.member`, or `Class` / `--search word` / `@export_range` / `ProjectSettings.physics/3d/physics_engine`.
   It reads the engine you have installed, so the answer is always correct for that version.
2. Read [references/godot3-traps.md](references/godot3-traps.md) before writing code from memory. Read [references/whats-new.md](references/whats-new.md) whenever a feature might be new.

## Tools
| Need | Command |
|---|---|
| A class, with inherited chain and member names | `python3 scripts/api_lookup.py VoxelTerrain` |
| One member: signature, default, description | `python3 scripts/api_lookup.py Node3D.look_at [--full]` |
| Find a name | `python3 scripts/api_lookup.py --search await [--limit N]` |
| Refresh the cached index after an engine change | `python3 scripts/api_lookup.py --rebuild` |
| Project summary: renderer, physics, autoloads, input map | `python3 scripts/project_inspect.py [DIR]` |
| Scene tree of a `.tscn` without opening Godot | `python3 scripts/project_inspect.py --scene res://x.tscn [--props]` |
| One project setting / list files | `python3 scripts/project_inspect.py --setting display/window/stretch/mode`, `--files --ext gd,tscn` |

The index is cached in `~/.cache/godot-agent-skills` (`GODOT_SKILLS_CACHE` moves it), outside the project. The `cs` fields in the output are C# names: ignore them.

## Files
- The `.godot/` folder is a cache. Never edit or commit it. Commit `*.uid` files (4.4+), because they keep references stable when files are renamed.
- Refer to resources by `uid://` or `res://` paths. Never use OS paths inside a project.

## Project facts to check first
Run `project_inspect.py` and respect what it finds:
- the renderer (ours: `forward_plus`), which decides what you may use
- the engine version the project was last saved with (`config/features`): defaults differ between versions, so a project made in 4.5 keeps its old ones
- the 3D physics engine (new 4.6+ projects use Jolt)
- the stretch mode (new 4.7+ projects use `canvas_items` + `expand`)
- existing autoloads, input actions and folder layout, which you reuse instead of duplicating
