---
name: game-sfx
description: Geräusche als WAV/OGG aus Rezepten berechnen (Synthesizer in Python) oder aus CC0-Aufnahmen schneiden, messen, als Aufnahme-Bild ansehen und nachbessern. Für neue oder schlechte Töne wie Treffer, Klick, Schritt, Explosion, Zauber, Wind, Feuer. Nicht für Musik, Mischung und Busse (game-audio).
---

# Game SFX

You cannot hear. This skill replaces hearing with proven recipes, a synth that makes the classic mistakes impossible (clicks, aliasing, DC, clipping, silent tails), a way to cut real recordings, and a doctor that measures the result and draws a spectrogram you can look at.

## So gilt das bei uns

- **Ablauf ohne Rückfragen:** Fehlt eine Angabe (Stil, Material, Lautheit), selbst entscheiden und in `tools/klang/SOUND_STYLE.md` unter „Decisions“ festhalten. Rollen und Bericht: `.claude/agents/tonmeister.md`.
- **Ehrlich melden:** „gemessen, nicht angehört“. Nie „klingt gut“. Feuer, Wind, Regen und Wasser aus dem Synthesizer hat auch der Autor nur gemessen, nie für gut gehört.
- **Hörseite:** je Etappe eine Seite mit `review.py`, zusammen unter zwei Minuten: die wichtigsten und am stärksten geänderten Töne. Nicht auf die Antwort warten. Kommt sie, geht sie vor.
- **Aufnahmen** nur aus `tools/vorrat/` (CC0) oder `assets/sounds/`, nichts aus dem Netz. Herkunft jeder neuen Datei in `assets/sounds/quellen.txt` (ein Test prüft das).
- **Ordner:** Arbeitsdateien unter `tools/klang/` (`tools/` hat eine `.gdignore`, Godot liest dort nichts ein). `tools/klang/preview/`, `sources/` und `review/` nicht mit einchecken, die Patches schon.
- **Ins Spiel:** fertige Datei als OGG nach `assets/sounds/`, Eintrag in `data/sounds.json` (`files`, `volume`, `pitch`, `range`, `gap`). Varianten gehören in die Liste `files`, keine `.tres` (Schalter `--godot` nicht benutzen). Die Lautstärke im Spiel stellt `volume`.
- Stil des Spiels: siehe `GAME_DESIGN.md`. Die Rezepte mit `retro`, `8bit`, `cartoon` sind Baukästen, nicht unser Stil.

| Lage | Datei lesen |
|---|---|
| Patch schreiben oder ändern, Feld nachschlagen, Verwandte per `--mutate` | [references/patch-format.md](references/patch-format.md) |
| Holz, Metall, Glas anschlagen; Wind, Feuer, Regen, Wasser; Schritte aus Aufnahmen schneiden | [references/material.md](references/material.md) |
| Welcher Aufbau für welchen Ton, Stil-Tabelle, Startwerte | [references/rezepte.md](references/rezepte.md) |
| Meldungen des Doctors verstehen, einem Beispielton nahekommen | [references/messen-und-nachbauen.md](references/messen-und-nachbauen.md) |
| Stilbogen anlegen (einmal) | [templates/SOUND_STYLE.md](templates/SOUND_STYLE.md) |
| Fertige Patches zum Kopieren | `recipes/*.json` |

## Scripts

Python 3, standard library only; `ffmpeg` for OGG. Paths from the project root: `.claude/skills/game-sfx/scripts/`.

| Script | Job |
|---|---|
| `scripts/sfx.py` | Render JSON patches (one, or a whole folder with globs): synth layers, sample layers, or both |
| `scripts/doctor.py` | Check any sound file (level, true peak, pitch direction, hits, loop seam, set loudness) and draw a spectrogram |
| `scripts/slice.py` | Cut clean single hits out of a recording |
| `scripts/preview.py` | Lay sounds out as the game plays them (walk, sequence), optionally old vs new |
| `scripts/review.py` | One self-contained HTML page to listen to and judge every sound (Keep/Redo, score, notes, Copy results), every round side by side |
| `scripts/match.py` | Match an example sound: `analyze` writes a draft patch, `fit` tunes candidate patches toward it |

## Before the first sound

Read `tools/klang/SOUND_STYLE.md`. If it does not exist, build it once from the template and keep it short:

1. **Identity.** `GAME_DESIGN.md`, screenshots, world materials (wood, stone, metal, dirt, water, cloth, magic), the key and tempo of `assets/music/`.
2. **Existing sounds.** `doctor.py "assets/sounds/*.ogg" --png-dir tools/klang/preview`. Keep what works; it shows what the project already sounds like.
3. **Missing sounds.** Compare the names in `data/sounds.json` and the calls `Sounds.at(` and `Sounds.ui(` with the gameplay events. Rank what is missing by how often the player triggers it.

```
tools/klang/SOUND_STYLE.md        sound bible: style, palette, materials, loudness, decisions
tools/klang/patches/<name>.json   one patch per sound (the editable source)
assets/sounds/<name>.ogg          what the game loads
```

## Workflow

1. **Classify** the sound (table in references/rezepte.md), take the style from `SOUND_STYLE.md`, then **choose synth or samples** (below).
2. **Start from a recipe** in `recipes/`. Copy it to `tools/klang/patches/<name>.json` and edit it. `sfx.py` rejects unknown keys, so a typo fails loudly.
3. **Render with a picture:** `python3 .claude/skills/game-sfx/scripts/sfx.py tools/klang/patches/<name>.json -o tools/klang/preview --png`. A whole pack: quote the glob, `"tools/klang/patches/**/*.json"`, optionally `--only coin,jump`; it exits 1 if anything FAILs or a patch does not load.
4. **Read the doctor report and open the PNG.** Fix every FAIL and WARN. Check that numbers and picture match the intent: the `pitch` line moves the right way, `hits` is the number of events you meant, the attack is short for impacts, the tail dies out.
5. **Iterate** 1-3 times, changing one thing at a time.
6. **Variants** for anything heard often: `--variants 4` writes `name_01..04.wav` with the pitch and gain spread from `vary`. Then `doctor.py "tools/klang/preview/name_*.wav" --set` flags any variant more than 1.5 dB off the others, which players hear as one step being louder.
7. **Deliver:** render again with `--ogg` (writes WAV and OGG), copy only the OGG to `assets/sounds/`, add it to `data/sounds.json` and `assets/sounds/quellen.txt` (own work: "eigene Arbeit (berechnet)"). OGG has no loop points: set the loop flag on import.
8. **Measure in the game,** not only the file (range and mix change everything), then `tools/pruefen.sh`.
9. **Listening page once per stage:**
   ```
   python3 .claude/skills/game-sfx/scripts/review.py "tools/klang/preview/*.wav" --patches "tools/klang/patches/**/*.json" --title "Töne Etappe N" --snapshot tools/klang/review
   ```
   It writes `tools/klang/review/review.html`: one file with the audio inside, no network. If the owner sends back the text from "Copy results", save it as a file and run `review.py --record tools/klang/review vN <file>`; lowest scores first, Keep means don't touch, ★ Best is the timbre to borrow. For the next round, `"changes": {"<name>": "<one line>"}` under the next `vN` in `rounds.json` shows what changed.

**Changing a sound later:** open its patch, translate the words with the table below, change only what the words point at, render to the **same file name**, add one line to Decisions in `SOUND_STYLE.md`.

### Words → parameters

From the author's listening rounds. Use it when the owner comments on a sound:

| Owner says | What worked |
|---|---|
| shrill / piercing / too high | Lower 2-4 semitones or an octave, -2 to -3 LUFS, low-pass 6-8 kHz |
| thin / not thick enough | Add a triangle an octave below at -5 to -8 dB; don't change the melody itself |
| fake / out of tune | FM ratio 2 with a low index (0.8-1.5) instead of ratio 3 or 1.4; keep every note in the scale (`key`) |
| "not high enough" after lowering it | Restore the original notes, keep the new softer timbre |
| "ends up" when it should fall | No chord change; one falling melodic line plus an octave |
| a low note is "only for harmony" | That layer -10 to -15 dB; the high melody stays the lead |
| weak | A driven sub layer or a longer body |
| cheap / generic | Another layer or partials, a small room, pitch that moves |
| too long | Shorter release, less reverb |
| "like X but more Y" / ★ Best on X | Start from X's patch (its waves, FM, partials, room) and change only Y |

**Rejected by ear** in earlier projects. Treat these as defaults from experience, not rules: the owner's ear overrides them.
- FM bells at ratio 3 or 1.4 high up (heard as fake and out of tune).
- Glints from random frequencies: use notes in the scale.
- A single note at G6 or above at -21 LUFS or louder.
- Error sounds built from a chord change: use one falling line.
- Fixing "thin" by lowering the melody: it is heard as "not high enough". Add a layer below instead.

## Synth or samples: choose before designing

**The synth cannot fake real physical foley.** Hooves, footsteps on real surfaces, cloth, water, creatures and voices all come out sounding like toys. Choose the engine by what the sound must be:

| Use the **synth** (`sfx.py`) | Use **samples** (`tools/vorrat/` + `slice.py`) |
|---|---|
| UI, menus, stingers, jingles | Footsteps, hooves, impacts on real materials |
| Retro, chiptune and cartoon styles | Grounded or realistic styles |
| Magic, sci-fi, abstract feedback | Water, cloth, wood, foliage, weather, animals |

You can also go **hybrid**: a `"wave": "sample"` layer inside a synth patch plays a WAV. It can be pitched, filtered, enveloped and stacked with synth layers or other samples.

**Weather and water beds are the middle case**: rain, wind, a campfire or a stream heard as a steady loop under the game can come from the synth's texture layers (measured only, nobody has approved them by ear). See [references/material.md](references/material.md).

## Rules that make SFX sound good

- **Layer it.** One oscillator sounds like a test tone. Build **transient** (0-30 ms, noise or click, high-passed above 1-2 kHz) + **body** (30-200 ms, tonal, 100-1000 Hz) + **tail** (filtered noise or a decaying tone) + an optional **sweetener** (sparkle, debris). Give each layer its own frequency lane.
- **Pitch should move.** Down for hits, lasers, hurt and death. Up for jumps, power-ups and confirms. Steps for coins and jingles. Static pitch only for UI ticks.
- **Short.** UI 15-80 ms. Pickups 150-400 ms. Impacts 100-300 ms. Only explosions, magic and jingles go past 0.5 s.
- **No mud.** High-pass UI and pickups at 150-300 Hz. Keep the sub (40-80 Hz) for impacts and explosions only.
- **Tame the top.** Low-pass bright square/saw/noise layers at 8-12 kHz. Too much 2-5 kHz energy is fatiguing when heard 500 times.
- **Loudness ladder** (`master.lufs`): hero impacts and explosions -12 to -14, pickups and jumps -16, footsteps and loops -18 to -20, UI -20 to -24. Peak is never above -1.
