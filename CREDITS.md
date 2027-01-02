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

## godot_voxel und seine Bestandteile

Die Voxel-Welt rechnet https://github.com/Zylann/godot_voxel (v1.7, MIT). Darin stecken FastNoise2, FastNoise Lite und meshoptimizer (MIT), LZ4 (BSD 2-Clause)
und SQLite (gemeinfrei). Alle Lizenztexte liegen jeder Fassung des Spiels bei: `assets/lizenzen.txt`,
für das Spiel auf Englisch `assets/texte/lizenzen_en.txt` mit denselben Angaben.

## Wo KI beteiligt war

| Was | KI beteiligt? |
|---|---|
| Programm, Zahlen und Regeln in `data/` | Ja. Geschrieben von einem KI-Programm nach den Vorgaben und Entscheidungen des Besitzers. |
| Alle Texte im Spiel, Anleitung | Ja, ebenso. |
| Blöcke, Gegenstände, Fähigkeiten, Figuren, Gebäude, Rauch, Himmel, Fenster, Programm-Symbol („Eigene Grafiken“) | Ja. Die KI schrieb die Skripte, die jedes Bild und Modell berechnen. Kein Bildgenerator. |
| Grafiken von Kenney | Nein. Umgefärbt und gedreht mit Hilfe der KI. |
| Töne aus Aufnahmen | Nein, soweit die Quellen es sagen. Geschnitten und gemischt mit Hilfe der KI. |
| Selbst berechnete Töne (in `assets/sounds/quellen.txt` als eigene Arbeit genannt) | Ja, auf dieselbe Art wie die Bilder. |
| Musik | Nein, soweit die Quellen es sagen. |
| Schriften | Nein. |

Der Satz dazu für die Verkaufsseite steht in `tools/verkauf/ki_de.txt`, auf Englisch in `ki_en.txt`. Ändert sich hier etwas, dann auch dort.

## Eigene Grafiken

Eigene, mit KI-Hilfe berechnete Arbeit, ohne fremde Bilder und ohne Bildgenerator. Jedes Bild entsteht aus einem Skript in `tools/malen/`:

- `assets/blocks/` und daraus alle Würfel in `assets/items/` (`dirt` bis `glass`, Liste `CUBES`): `bloecke.py` mit `malkasten.py` und `wuerfel.py`.
- Alle übrigen Bilder in `assets/items/`, alle in `assets/abilities/` und `assets/icons/techs/`, dazu `assets/effects/flame.png`: als Körper gerechnet und beleuchtet
  mit `formen.py` und `werkstoffe.py`, die Motive stehen in `rohstoffe.py`, `werkzeug.py`, `ausruestung.py` und `faehigkeiten.py`.
  Genauso die Runensteine in `assets/icons/enchantments/`: `verzauberungen.py`.
- `assets/units/` (Körper, Kleidung, Gesichter und Bilder aller Einheiten und Klassen) und `assets/weapons/` (alle Waffen, Werkzeuge und Geschosse):
  `figuren.py` mit `huellen.py`, Waffen und Werkzeug aus denselben Formen wie ihre Bilder in der Leiste. `assets/units/arms/`: der eigene Arm in der Ich-Sicht, `eigener_arm.py`. `assets/units/nations/`: Fell, Schwingen und Hauben der Gegner-Völker, `voelker.py`. `assets/units/foes/`: ihre Gesichter, `figuren.py --feinde`.
  Fremd ist daran nur das Gerüst mit den Bewegungen, siehe „Blocky Characters“ unten.
- Pflanzen, Steinchen, Busch, Findling, Stumpf und das Laub an den Kronen in `assets/blocks/` (`tall_grass` bis `pebbles`, `bush` bis `snowy_rock`, `*_twigs`, `plants.png`): `pflanzen.py`.
- `assets/sky/`: Wolken und Mond, `himmel.py`. `assets/blocks/torch.glb` und `lantern.glb`: Fackel und Laterne, `fackel.py` und `laterne.py` mit Bauteilen und Bild der Häuser.
- `assets/buildings/`: alle Gebäude, Modelle aus `haeuser.py` mit `zimmerei.py`, ihr gemeinsames Bild aus `hausblatt.py`. `assets/buildings/nations/` und `assets/icons/nations/`: Aufsteckteile und Fahnenzeichen der Gegner-Völker, `voelkerhaeuser.py`. `assets/effects/smoke.png` aus `rauch.py`,
  `cracks.png`, `notch.png` und `crumbs.png` daneben (so bricht ein Block auf) aus `risse.py`, `swing.png` (Bogen an der Klinge) aus `hieb.py`.
- `assets/icons/`: Gebäude, Einheiten und Klassen, mit `aufnahme.py` aus den eigenen Modellen aufgenommen. Spielmodi und Schwierigkeitsgrade (`modes/`, `difficulties/`): `karten.py`, im laufenden Spiel aus eigenen Modellen und Blöcken gestellt und fotografiert.
- `assets/icon/`: Programm-Symbol und Startbild, `symbol.py`, mit Holz, Schnur und Feuerstein aus `werkstoffe.py` und `rohstoffe.py`.
- Titelbild, Schriftzug und alle Bilder für den Laden (liegen nicht im Projekt): `tools/verkauf/titelbild.gd`, `held.py`, `schriftzug.py` und `kapseln.py`, im Spiel aus eigenen Modellen, Häusern und Blöcken gestellt, in Ebenen fotografiert und mit Python zusammengesetzt. Die Buchstaben sind aus der Schrift Grenze (siehe „Schriften“) gehauen.
- Rahmen, Bretterwand, Knöpfe, Felder und Zeichen der Fenster in `assets/ui/`: `oberflaeche.py`, mit Holz, Seil und Tuch aus `hausblatt.py`. Die Platte zum Herstellen mit der Stickerei auf dem Tuch, die Nische der Figur, die Bühne der
  Klassen, die Runenplatte, die Fassung für Runen, das Regal im Lager, der Stein des Kristallschreins, die Tafel und das Brett für die Ziele (`bench`, `bench_small`, `cloth_mark`, `niche`, `stage`, `stage_light`, `rune_slab`,
  `socket`, `rack`, `shrine_slab`, `goal_card`, `shelf`): `werkbank.py`. Feuer und Kranz über der Hand der Klassen (`stage_fireball`, `stage_healing_ring`): `faehigkeiten.py`. Die Zeichen auf der Runenplatte sind frei erfunden.

## Schriften (SIL Open Font License 1.1)

In `assets/fonts/`, unverändert aus den Paketen `@fontsource/grenze` und `@fontsource/signika` 5.3.1. Lizenztext mit beiden Urheberzeilen: `assets/fonts/OFL.txt`, für den Spieler in
`assets/lizenzen.txt`. Schriften mit dieser Lizenz dürfen in einem verkauften Spiel stecken, nur nicht einzeln verkauft werden.

- **Grenze** ExtraBold (Überschriften): Copyright 2019, The Grenze Project Authors (https://github.com/Omnibus-Type/Grenze).
- **Signika** 500 und 600 (Lesetext): Copyright 2018 The Signika Project Authors (https://github.com/googlefonts/Signika).

## Grafiken von Kenney (CC0)

Alle übrigen Grafiken stammen von Kenney (www.kenney.nl), Lizenz **Creative Commons Zero (CC0)** –
frei verwendbar, auch verändert, Namensnennung freiwillig.
Geladen von Kenneys eigenen Einträgen auf https://opengameart.org/users/kenney.

- `assets/units/` – Gerüst und Bewegungen aus „Blocky Characters“ 2.0 (https://opengameart.org/content/blocky-characters), unverändert.
  Körper und Bilder sind eigene Arbeit, siehe oben.
- `assets/effects/flash_*.png` – Mündungsfeuer aus dem „Particle Pack“ (https://opengameart.org/content/particle-pack-80-sprites), verkleinert.

## Töne und Musik (CC0)

Alles Lizenz **Creative Commons Zero (CC0)** – frei verwendbar, auch verändert, Namensnennung freiwillig.
Die Töne in `assets/sounds/` wurden geschnitten, teils gemischt (z. B. Explosion aus Kanone und Donner) und auf gleiche Lautstärke gebracht.
Welche Datei aus welcher Aufnahme entstand, steht einzeln in `assets/sounds/quellen.txt`.

- Schüsse: „The Free Firearm Sound Library“ (https://opengameart.org/content/the-free-firearm-sound-library)
- Schläge, Würfe, Armbrust, Kanone, Tor, Kiste, Münzen, Steine, Holz, Glas, Metall, Explosionen, Waten und Platschen im See: rubberduck – „100 CC0 SFX“ (https://opengameart.org/content/100-cc0-sfx),
  „100 CC0 SFX #2“ (https://opengameart.org/content/100-cc0-sfx-2), „25 CC0 bang / firework SFX“
  (https://opengameart.org/content/25-cc0-bang-firework-sfx), „80 CC0 RPG SFX“ (https://opengameart.org/content/80-cc0-rpg-sfx);
  daraus auch das Feuer der Fähigkeiten (`fire_1`, `fire_2`, `fire_big`, `fire_hit`)
- Alarmglocke vor Angriffen (`raid`), Trommel des Anführers (`leader_back`), Stufenaufstieg und übrige Fähigkeiten (`level_up`, `heal`, `great_heal`, `blessing`, `frost`,
  `horn`, `work_call`, `work_horn`, `whoosh`, `whirl`), Hornstoß des Portals (`portal_start`): eigene Arbeit, aus Sinustönen und Rauschen berechnet, keine fremden Aufnahmen
- Stimmen von Figur und Einheiten (Schmerz und Tod): HaelDB – „Male Grunts and Yells“
  (https://opengameart.org/content/male-gruntyelling-sounds, wahlweise OGA-BY 3.0 oder CC0, hier unter CC0 genutzt), tiefer gemacht
- Schritte auf Holz, Axt, Klinge, Blöcke setzen (`place_…`), Knöpfe, Fenster, Karte, Rüstung, Sachen nehmen und ablegen, Säcke am Markt: Kenney – „50 RPG sound effects“ (https://opengameart.org/content/50-rpg-sound-effects),
  „Interface Sounds“ (https://opengameart.org/content/interface-sounds)
- Vogelstimmen (`outside`): aus „Birds and Wind Ambient“ von Spring, Vögel von isaiah658, syncopika und pauliuw
  (https://opengameart.org/content/birds-and-wind-ambient-birds-wind-and-synth)
- Wind, Grillen, Höhle und Feuer in den Schleifen der Umgebung (`outside`, `night`, `underground`, `village`) und das Summen des Portals (`portal_hum`): eigene Arbeit, berechnet
- Schritte auf Erde, Stein, Sand und Schnee, Graben im Sand: Fantozzi, aufbereitet von qubodup
  (https://opengameart.org/content/fantozzis-footsteps-grasssand-stone)

Musik in `assets/music/`, alles CC0, nur im Ganzen leiser oder lauter gestellt (`data/settings.json`), zwei Stücke sind gekürzt:

| Stück | Urheber | Seite: opengameart.org/content/… |
|---|---|---|
| Medieval: Exploration (`exploration`) | RandomMind | medieval-exploration |
| Medieval: Harvest Season (`harvest_season`) | RandomMind | medieval-harvest-season |
| Medieval: The Old Tower Inn (`old_tower_inn`) | RandomMind | medieval-the-old-tower-inn |
| Medieval: King's Feast (`kings_feast`) | RandomMind | medieval-kings-feast |
| Medieval: Market Day (`market_day`) | RandomMind | medieval-market-day |
| Medieval: Minstrel Dance (`minstrel_dance`) | RandomMind | medieval-minstrel-dance |
| Medieval: The Bard's Tale (`bards_tale`) | RandomMind | medieval-the-bards-tale |
| Fantasy: Lament for a Warrior's Soul (`lament`) | RandomMind | fantasy-lament-for-a-warriors-soul |
| GrassLands Theme (`grasslands`) | DST | grasslands-theme |
| Town Theme RPG (`town_theme`) | cynicmusic | town-theme-rpg |
| The Field Of Dreams (`field_of_dreams`) | pauliuw | the-field-of-dreams |
| Kampf: Medieval: Battle (`battle`) | RandomMind | medieval-battle |
| Kampf: Battle Theme A (`battle_theme`) | cynicmusic | battle-theme-a |
| Kampf: The Final Battle (`final_battle`, ab 0:48) | skrjablin (in der Datei: Lars Johan Martin Nilsson) | the-final-battle |
| Sieg: aus Medieval: Rejoicing (`won`) | RandomMind | medieval-rejoicing |
| Niederlage: aus Medieval: Defeat Theme (`lost`) | RandomMind | medieval-defeat-theme |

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
