# Fremder Code und Lizenzen

## Zylann/voxelgame (MIT)
https://github.com/Zylann/voxelgame – Teile davon wurden angepasst übernommen:
- `scripts/world/world_generator.gd` – Gelände aus Höhen-Rauschen (Idee und Spalten-Füllung)
- `scripts/player/player.gd` – Mausblick (Drehen/Neigen mit Begrenzung)
- `scripts/player/block_interaction.gd` – Zielstrahl, Abbauen/Platzieren, Drahtwürfel-Markierung

Grafiken, Texturen und Modelle aus voxelgame werden **nicht** verwendet.

```
Voxel Game
------------

Copyright (c) 2016-2019 Marc Gilleron

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

```

## Eigene Grafiken

- `assets/blocks/` und daraus die Würfel `dirt`, `stone`, `wood` und `clay` in `assets/items/`: eigene, mit KI-Hilfe berechnete Arbeit.
  Gemalt von `tools/malen/bloecke.py` und `tools/malen/malkasten.py`, ohne fremde Bilder und ohne Bildgenerator.

## Grafiken von Kenney (CC0)

Alle übrigen Grafiken stammen von Kenney (www.kenney.nl), Lizenz **Creative Commons Zero (CC0)** –
frei verwendbar, auch verändert, Namensnennung freiwillig.
Geladen von Kenneys eigenen Einträgen auf https://opengameart.org/users/kenney.

- `assets/items/` – aus „Voxel Pack“ (https://opengameart.org/content/voxel-pack), außer den vier Würfeln oben; `ingot_iron.png` ist der gelbe Klumpen in Grau umgefärbt. `planks.png` ist die Holz-Kachel desselben Pakets, `stick.png` ist selbst gezeichnet,
  ebenso `leather_pouch.png`, `backpack.png`, `bronze_armor.png`, `iron_armor.png` und `mana.png`.
- `assets/ui/` – aus „UI Pack - Adventure“ (https://opengameart.org/content/ui-pack-adventure), unverändert.
  `theme.tres` (gemeinsames Aussehen der Fenster) ist eigene Arbeit auf Basis dieser Bilder.
- `assets/abilities/` – Bilder der Fähigkeiten: Formen aus dem „Particle Pack“ (https://opengameart.org/content/particle-pack-80-sprites),
  Werkzeug und Pfeile (`work_rush`, `all_hands`, `arrow_fan`, `arrow_rain`) aus dem „Voxel Pack“; alle in weiße Formen umgewandelt.
- `assets/units/` – aus „Blocky Characters“ 2.0 (https://opengameart.org/content/blocky-characters), unverändert.
  Nur `leader.glb` (Anführer des Gegners) hat dazu eine selbst gebaute Krone.
- `assets/weapons/` – aus „Blaster Kit“ 2.1 (https://opengameart.org/content/blaster-kit). Die Farben (`colormap.png`)
  wurden von Kunststoff-Bunt auf Stahl und Holz geändert. Die Bilder `pistol`, `machine_gun`, `rocket_launcher`, `bullets`,
  `rocket` und `gunpowder` in `assets/items/` sind die umgefärbten Vorschaubilder; `sulfur.png` ist die umgefärbte Kohle aus dem „Voxel Pack“.
  `pickaxe`, `axe` und `shovel` sind aus dem „Survival Kit“ (https://opengameart.org/content/survival-kit), `sword` aus
  „Mini Characters“ (https://opengameart.org/content/mini-characters): gedreht, vergrößert, das Schwert schmaler, Stiel und Kopf getrennt gefärbt.
  `bow` und `arrow` sind ebenfalls aus „Mini Characters“: gedreht, vergrößert, mit zwei festen Farben für Holz und Metall.
  `spear` ist eigene Arbeit.
- `assets/effects/` – Mündungsfeuer aus dem „Particle Pack“ (https://opengameart.org/content/particle-pack-80-sprites), verkleinert.
- `assets/buildings/survival/` – aus „Survival Kit“ (https://opengameart.org/content/survival-kit), unverändert.
- `assets/buildings/castle/` – aus „Castle Kit“ (https://opengameart.org/content/castle-kit), unverändert.
- `assets/buildings/town/` – aus „Fantasy Town Kit“ 2.0 (https://opengameart.org/content/fantasy-town-kit), unverändert.
  Die Gebäude des Spiels sind aus diesen Teilen zusammengesetzt (siehe `"model"` in `data/buildings.json`).

## Töne und Musik (CC0)

Alles Lizenz **Creative Commons Zero (CC0)** – frei verwendbar, auch verändert, Namensnennung freiwillig.
Die Töne in `assets/sounds/` wurden geschnitten, teils gemischt (z. B. Explosion aus Kanone und Donner) und auf gleiche Lautstärke gebracht.
Welche Datei aus welcher Aufnahme entstand, steht einzeln in `assets/sounds/quellen.txt`.

- Schüsse: „The Free Firearm Sound Library“ (https://opengameart.org/content/the-free-firearm-sound-library)
- Schläge, Würfe, Steine, Holz, Metall, Explosionen: rubberduck – „100 CC0 SFX“ (https://opengameart.org/content/100-cc0-sfx),
  „100 CC0 SFX #2“ (https://opengameart.org/content/100-cc0-sfx-2), „25 CC0 bang / firework SFX“
  (https://opengameart.org/content/25-cc0-bang-firework-sfx), „80 CC0 RPG SFX“ (https://opengameart.org/content/80-cc0-rpg-sfx);
  daraus auch das Feuer der Fähigkeiten (`fire_1`, `fire_2`, `fire_big`, `fire_hit`)
- Alarmglocke vor Angriffen (`raid`), Trommel des Anführers (`leader_back`), Stufenaufstieg und übrige Fähigkeiten (`level_up`, `heal`, `great_heal`, `blessing`, `frost`,
  `horn`, `work_call`, `work_horn`, `whoosh`, `whirl`): eigene Arbeit, aus Sinustönen und Rauschen berechnet, keine fremden Aufnahmen
- Schritte auf Holz, Axt, Klinge, Blöcke setzen (`place_…`), Knöpfe: Kenney – „50 RPG sound effects“ (https://opengameart.org/content/50-rpg-sound-effects),
  „Interface Sounds“ (https://opengameart.org/content/interface-sounds)
- Schritte auf Erde und Stein: Fantozzi, aufbereitet von qubodup
  (https://opengameart.org/content/fantozzis-footsteps-grasssand-stone)
- Musik in `assets/music/`: RandomMind – „Medieval: Exploration“, „Medieval: Harvest Season“, „Medieval: The Old Tower Inn“;
  Sieg und Niederlage aus „Medieval: Rejoicing“ und „Medieval: Defeat Theme“
  (https://opengameart.org/content/medieval-exploration, …/medieval-harvest-season, …/medieval-the-old-tower-inn,
  …/medieval-rejoicing, …/medieval-defeat-theme)

## gdUnit4 (Test-Werkzeug)

Quelle: https://github.com/godot-gdunit-labs/gdUnit4, Version v6.2.3, Lizenz: MIT.
Liegt unverändert in `addons/gdUnit4/` (ohne Beispiele, eigene Tests und C#-Teile); der volle Lizenztext steht in `addons/gdUnit4/LICENSE`.
Wird nur für die Selbsttests in `tests/` gebraucht, nicht im Spiel selbst.

```
MIT License

Copyright (c) 2023-2026 Mike Schulze
```

## Skills für den Bau-Agenten (nicht im Spiel enthalten)

In `.claude/skills/` liegen 15 frei lizenzierte Anleitungen aus GitHub, gekürzt und an dieses Projekt angepasst. In jedem Ordner stehen Lizenz (`LICENSE`),
genaue Quelle mit Fassung und alle Änderungen (`HERKUNFT.md`). Wird daraus Code ins Spiel übernommen, kommt er zusätzlich oben in diese Datei.

- MIT: HKUDS/Game-Anything (`spielgrafik`), scenario-labs/skills (`godot-effekte`), EL4CTEO/godot-skills (`godot-core`),
  tipoLi5890/game-studio (`godot-input`, `godot-ui`, `godot-verify`, `godot-profiling`), GhazaGG/Game-Sound-Effect-for-Claude (`game-sfx`),
  cjdum/claude-gamedev-skills (`game-audio`), filnik/game-design (`spielbalance`), manalens/game-marketing-skills (`steam-verkaufsseite`)
- Apache-2.0: nick-vas/hyperdot (`godot-licht`, `godot-shader`, `spiel-barrierefrei`, `godot-uebersetzen`)
