# Bauauftrag 7.2 bis 7.4: Zufallswelt, vier Landschaften, Seen, Baublöcke

Für Bauer (**B**) und Grafiker (**G**). Skizze: `entwurf_7_welt_skizze.jpg`. Funktionsnamen aus `p72` (54abb9a, mit Nacht und Fackel).
**G kann sofort anfangen**, die Bilderliste am Ende steht für sich. **B** braucht vorher 4.2 (`lights.gd`) in `main`.
„Gemessen“ heißt: Prototyp in Godot oder dieselbe Welt in Python. Was nie gezeichnet wurde, heißt **Annahme**, mit Prüfweg.

**Fertige Teile** in `tools/bau/welt/` (nur Vorlage, das Spiel lädt nichts davon):
| Datei | Wird |
|---|---|
| `probe/scripts/land_generator.gd` | `scripts/world/land_generator.gd`. Läuft und ist gemessen, Änderungen in Schritt A |
| `neu/land_neu.json` | Eintrag `"land"` in `data/world.json`. Passt erst nach den Änderungen aus A, der Prototyp liest noch `probe/data/land.json` |
| `neu/blocks_neu.json`, `items_neu.json`, `recipes_neu.json` | fertige Einträge für `data/`, gegen die Daten von `p72` geprüft |
| `probe/walk_probe.gd` | Vorlage für Wegprüfung und Test: `_solid`, `_walk`, `_site` |
| `karten.py` mit `land3.py`, `land2.py`, `rauschen.py` | Landkarten ohne Godot, dieselbe Welt: `python3 karten.py 1 2 3` speichert `welt_1.png` … |

## Ziel
Jedes neue Spiel beginnt in einer anderen schönen Gegend. Der Spieler steht auf seiner Wiese, sieht am Horizont Tannen, Sand oder Schnee und will wissen, was dahinter kommt (Neugier). Später baut er ein Haus, das er herzeigt (Stolz).

## Heute (nachgesehen)
- Immer dieselbe Welt: feste Zahlen im `WorldGenerator`, der Gegner wohnt immer 160 Blöcke östlich. Ein Boden, eine Baumform, kein Wasser. Setzen lassen sich Erde, Stein, Stamm, Lehm und die Fackel.
- Jede Höhe wird für jeden Abschnitt neu gerechnet.
- Im Nullpunkt sind alle Rauschwerte 0. Dort ist in **jeder** Welt Wiese auf Höhe 3, nie See oder Berg. Der Startplatz der Figur bleibt, wo er ist.

## So sieht es aus
| Landschaft | Boden | Bäume | Dazwischen | Form |
|---|---|---|---|---|
| **Wiese** (am Start) | Gras | runder Laubbaum, jeder vierte eine schlanke Pappel | hohes Gras, Beete mit Mohn, Glockenblumen, Margeriten | sanfte Hügel, ± 10 |
| **Nadelwald** | Nadelstreu mit Moos | Tannen, dicht | Farn, Pilze, Steinchen | kräftige Hügel, ± 18 |
| **Sandland** | Sand | einzelne breite Schirmbäume | dürres Gras, Steinchen | flache Dünen, ± 8 |
| **Schnee** | verschneiter Fels ab Höhe 20, darunter ein Band aus nacktem Fels | verschneite Tannen, nie über Höhe 33 | Steinchen | Berge bis Höhe 40 |
| **Seen**, überall | Sand oder Erde | | Schilf auf dem Sandufer | 1 Block tief, hüfthoch |

**Übergänge:** Die Höhen gehen weich ineinander über. Der Boden wechselt an einer ausgefransten Linie, die ein feines Rauschen um bis zu vier Blöcke verschiebt. Zwischen Wald und Sand liegt immer Wiese, zwischen Wald und Schnee immer Fels.

**Was der Spieler liest**
| Wo | Text |
|---|---|
| Neues Spiel, Seite mit den Modi, Feld unter der Überschrift | „Zahl der Welt“, im leeren Feld grau „Zufall“, darunter klein „Gleiche Zahl, gleiche Welt. Leer lassen: eine neue.“ |
| Menü (Esc), unter „Version …“ | „Welt 483921“, nur in neuen Welten |
| Abbauen, wo das Wasser keinen Halt fände | „Hier würde Wasser einbrechen.“ mit Ton `denied` |
| Haus im Wasser oder direkt daneben | „Im Wasser kann man nicht bauen.“ |
| Fackel oder Laterne ins Wasser | „Im Wasser geht das Licht aus.“ |
| Fackel oder Laterne ohne Boden | „Laterne braucht festen Boden unter sich“ (Name aus den Daten) |

## Zahlen (gemessen, 20 Zahlen)
| Was | Heute | Neue Welt |
|---|---|---|
| Rechenzeit je Säule von 16 × 16, alle 16 Lagen | 16,3 ms | **6,8 ms** (42 %), mit Bäumen und Pflanzen weiter klar unter heute |
| Fläche, je 1200 × 1200 | Gras 100 % | Wiese 22–36, Nadelwald 22–33, Sand 19–26, Schnee 8–15, Fels 4–6, Wasser 4–6 % |
| Vom Start bis zu | | Wald 14–50, Sand 20–58, Fels 28–80, Schnee 53–100, See 50–130 Blöcke |
| Fußweg des Gegners | 153 Schritte | 123–197 (100 Zahlen), 2-mal durch Wasser. 97-mal ist schon die erste Richtung frei, 3-mal die zweite |
| Bauplatz ± 12, Höhenunterschied | 12 | 2–16, nie nass, nie steil |
| Bäume, Stammblöcke im Umkreis 48 | 66 und 63, 327 und 310 | im Mittel 61 (45–72) und 317, bei Dichte 0,54 |
| Erz im Umkreis 24, schlechtester von 40 Plätzen | Zinn 160, Kristall 170, alles andere über 280 | Zinn 131, Kristall 169, Lehm 192, alles andere über 270 |
| Dreiecke je 128 × 128 Blöcke | 82 000–86 000 | Boden 64 000–75 000, Wasser 900–5 100, Pflanzen 33 000–49 000 |
| Bilder im Stapel | 67, 47 MB | 149, 104 MB, Laden rund 0,4 s länger (3 %, gerechnet) |

Gleiche Zahl, drei Programmläufe: gleiche Prüfsumme. Über die erlaubten 10 % könnten nur die Pflanzen kommen: eigener Schritt mit Messung.

## Der Weg
**Fairness wird gebaut, nicht gesucht.** Rund um beide Dorfplätze gibt es im Umkreis 24 keine Berge und Seen, bis 96 laufen sie langsam ein. Im Umkreis 50 stehen gleich viele Bäume, egal in welcher Landschaft. Darum wird **keine Zahl verworfen**: Wer „7“ eintippt, bekommt Welt 7. Gesucht wird nur die Richtung des Gegners: 16 Richtungen im Abstand 160, die erste kommt aus der Zahl. Ist der Fußweg nicht frei, geht es fünf Sechzehntel weiter (unter 0,07 s je Welt). Findet ein Soldat später doch keinen Weg, gräbt er sich durch wie heute.

**Verworfen**
- *Zahlen würfeln, bis eine passt:* Eingetippte Zahlen gingen dann nicht, und das Laden dauerte verschieden lang.
- *`VoxelGeneratorGraph` oder Rauschen als Bild:* Bäume, Erze, Karte und Wegsuche brauchten jede Höhe ein zweites Mal in GDScript, und das ist schon schnell genug.
- *`VoxelBlockyModelFluid`:* gleich viele Dreiecke, Höhe fest 0,94, die Fließformen braucht niemand.
- *Wasser als eine große Fläche:* schnitte durch Stollen und Häuser, Dämme gingen nicht.
- *Eigener Stamm je Baumart:* Fällen, Sammeln und Nachwachsen hängen am Block `log`. Laub und Krone reichen dem Auge.

## Schritt A – Die Welt aus einer Zahl (B)
**Sieht man:** noch nichts, das Spiel startet und spielt wie bisher.

1. **`world_generator.gd` (Fassung 1)** rechnet Block für Block weiter wie heute. Dazu kommen nur Auskünfte: `highest = 24`, `lowest = -24`, `middle = 0` (Höhe des Karten-Auges), `water = -1000000` (kein Wasser), `crown_of(tree)` = `crown_offsets(tree["height"])`. `tree_in_cell` gibt zusätzlich `"leaves": "leaves"`, `"reach": 2` und `"top": height` zurück (oberste Kronen-Zelle über dem Fuß).
2. **`land_generator.gd`** aus dem Prototyp, `highest = 44`, `lowest = -8`, `middle = 16`. Ändern:
   - `noise_calls` weg. Statt `_clay` das geerbte `_clay_noise` mit `seed_of("clay")`.
   - `NEAR_TREES` kommt aus `"village_trees"` (0,565), der Uferblock aus `"shore"`. `"trunk"` je Art entfällt, der Stamm ist immer 4 bis 6 hoch wie heute: gleich viel Holz je Baum.
   - `tree_in_cell` gibt wie Fassung 1 `"leaves"`, `"reach"` (größter Radius) und `"top"` (oberste Kronen-Zelle) dazu.
   - `DEEPEST_ORE` aus den Daten: das größte aus `max_depth` der Erze und `FLINT_DEPTH`, plus größte `"depth"`, plus 1.
   - `"plants"` und `"shore_plants"` mit `.get(…, {})` lesen, sie kommen erst in Schritt C.
   - **Fehler im Prototyp:** Die Krone des Schirmbaums (Radius 3) kann einen Block aus ihrem 8 × 8-Feld ragen und wird an der Abschnittsgrenze gekappt. Darum nach der Wahl der Art `x = clampi(x, cell_x * 8 + reach, cell_x * 8 + 7 - reach)`, `z` ebenso, und Höhe, Boden und Wasser erst dort nachsehen.
   - Wer `sites` setzt, leert `_parts`: Die Höhen am Dorf hängen davon ab.
3. **Eigener Zufall je Bereich:** `hash("%d %s" % [zahl, bereich]) & 0x7fffffff` mit `hills`, `climate`, `mountains`, `lakes`, `edge`, `clay`, `flint`, `trees`, `plants`, `enemy`, je Erz seine Blocknummer als Text. Ein neues Erz verschiebt so keinen Hügel.
4. **Gegner:** `find_enemy(distance: float) -> float` gibt die Richtung in Grad. Für n = 0 bis 15: 22,5 · ((`seed_of("enemy")` + 5n) % 16), `sites` = Start (0, 0) und `AiVillage.start_cell(…)`, dann `_walk` vom Gegner bis (6, 0), höchstens 90 Teilstücke von `Pathfinder.find_path`. Der erste freie Weg gilt, sonst n = 0. Auch in der friedlichen Welt rechnen: gleiche Zahl, gleiche Welt in jedem Modus.
5. **`game_session.gd`:** `static var world_seed: int = 0`. 0 = Welt von früher: So ändert sich nichts für Tests, die `world.tscn` allein öffnen (wer sie im Test setzt, setzt sie zurück). Das Menü setzt die Zahl erst in B.
6. **`world.gd`, `_ready`** (`ai_config` dafür vor dem Generator laden):
```gdscript
var record: Dictionary = header.get("world", {})  # {} = Welt von früher
if saved.is_empty() and GameSession.world_seed > 0:
	record = {"version": 2, "seed": GameSession.world_seed, "distance": ai_config["distance"], "land": GameData.load_game(GameData.WORLD_PATH)["land"]}
var generator: WorldGenerator = WorldGenerator.new() if record.is_empty() else LandGenerator.new()
```
   Danach Nummern und Erze wie heute, für neue Welten `configure(record["land"], record["seed"], Nummern)`, `record["enemy"]` ausrechnen, falls es fehlt, und `enemy` und `distance` nach `ai_config["direction_degrees"]` und `["distance"]` schreiben. Die Bühne aus 5.1 behält Fassung 1.
7. **Spielstand:** `_write_save` legt `record` als `header["world"]` ab, bei alten Welten nicht. `"land"` ist eine **Kopie** (3 KB), damit spätere Änderungen an `world.json` keine bestehende Welt verschieben. `SaveGame.TYPES` bekommt `"world": TYPE_DICTIONARY`, `problem()` lehnt eine `"version"` über 2 mit „Stammt aus einer neueren Spielversion“ ab. `SaveGame.VERSION` bleibt 1.

**So entsteht die Welt** (`_make`, alle Werte in `"land"`)
- Aus der Wärme (`climate`, Berge kühlen sie) werden drei Anteile: kalt, mild, warm, zusammen immer 1. Grundhöhe und Hügel mischen sich nach diesen Anteilen, darum gibt es keine Kanten. Darauf kommen die Berge, über Höhe 26 laufen sie weich gegen 44.
- Wo keine Berge sind, zieht das See-Rauschen den Boden nach −8. Alles unter −5 wird Grund auf −6 mit genau einem Block Wasser auf −5, das Ufer bis −4 meist Sand.
- Boden: über 15 Fels, über 20 Schnee (± 3 durch das feine Rauschen), sonst der größte Anteil.
- Berge und Seen werden mal „frei“ genommen: 0 bis 24 Blöcke um jedes Dorf, weich bis 1 bei 96.

**Fertig, wenn:** `test_land.gd` 1, 3, 4, 5 (unten) grün · alle alten Tests grün · Laden dauert nicht länger als vorher.

**Gebaut. Anders als oben, und was B wissen muss:**
- `configure(record, library)` statt drei Werten, nach `use_blocks`: `record` ist gleich der Eintrag `"world"` des Spielstands, `"enemy"` schreibt es selbst hinein. Nummern gibt `number_of(name, library)`, die Fassung steht in `SaveGame.WORLD_VERSION`.
- `find_enemy` prüft nicht nur den Weg, sondern auch den Platz (`_is_home_good`: trocken, genug Lehm). Sonst stünde der Gegner bei 10 von 300 Zahlen im See oder käme nie zur Schmelze. Der rote Punkt in `karten.py` ist nur die erste Richtung.
- `"land"` steht schon in `data/world.json`, ohne Pflanzen. **Bis die acht Blöcke `sand`, `forest_floor`, `snow`, `water`, `needles`, `snowy_needles`, `dry_leaves`, `light_leaves` in genau dieser Reihenfolge am Ende von `blocks.json` stehen, hat jede Welt mit Zahl Löcher.** Danach dieselben Namen aus `COMING` in `tests/test_land.gd` streichen und Test 2 ergänzen.
- `GameSession.world_seed` gilt, bis es jemand ändert: `main_menu._start` setzt es bei jedem neuen Spiel. Die Zahl eines Stands: `SaveGame.read_header(platz).get("world", {}).get("seed", 0)`, 0 = Welt von früher.
- `get_height` ist im See der Grund (−6), das Wasser steht auf `generator.water` (−5). Fragen dazu: `is_wet(x, z)`, `land_at(x, z)`.
- `tree_in_cell` gibt jedes Mal ein neues Dictionary, denn `Villager` schreibt `"distance"` hinein. Die Listen aus `crown_of` teilen sich alle Bäume, also nur lesen.
- Noch mit den Festwerten von früher rechnen `forest.gd` (Zeilen 66, 100, 115, 141, 143), `block_library.gd` (`tree_image`), `sky_map.gd` (38) und `map_view.gd` (227, 229, 286). `villager.gd` (728) nimmt `DIRT_DEPTH` = 3 als Deckschicht: Das stimmt, solange keine Landschaft eine größere `"depth"` hat.

## Schritt B – Vier Landschaften und Seen (G Teil 1, dann B)
**Sieht man:** Jedes neue Spiel ist eine andere Gegend, alte Stände sehen aus wie immer.

**Daten:** Blöcke `sand` bis `light_leaves`, Gegenstand `sand`, `"land"` ohne die Pflanzen. `units.json`: `wood` bekommt die vier neuen Laubarten, `stone` bekommt `sand`, `forest_floor`, `snow`.

**`block_library.gd`, `blocks.gdshader`:** `variants` und `plants` auf 256. `transparency_index` fest: 0 fester Block, 1 Laub, 2 Wasser, 3 Glas, 4 Pflanzen. So bleibt gezeichnet, was hinter Durchsichtigem liegt. Ein Block mit `"material"` bekommt einen eigenen Shader, sein Bild kommt nicht in den Stapel. Wasser: `VoxelBlockyModelCube` mit `height` 0,85, `collision_mask` 0, `set_mesh_collision_enabled(0, false)`. Gezeichnet werden so nur Deckflächen (gemessen).

**Wasser-Shader** `assets/blocks/water.gdshader`, **Annahme, nie gezeichnet**. Ausgangspunkt: `.claude/skills/godot-shader/vorlagen/water/water.gdshader` (Tiefe hinter dem Wasser mit `view_depth`), ohne Wellenberge und Brechung, denn die Fläche hat nur vier Ecken je Block.
- Zwei Lagen `water.png` wandern gegeneinander (`place.xz * 0.11 + TIME * vec2(0.012, 0.007)`, `place.zx * 0.17 - TIME * vec2(0.006, 0.014)`). Rot und Grün kippen die Normale um höchstens 0,16.
- `w` = Weg des Blicks durchs Wasser. Deckung `1 − exp(−0,35 · w)`, Farbe von `#73b8ad` (flach) nach `#1a4d61` (tief). Blau ist das Lichtnetz auf dem Grund, Alpha der Schaum, wo `w` unter 0,35 liegt.
- Himmel im Wasser: `0,02 + 0,98 · (1 − Blick · Normale)^5` mal Himmelsfarbe, als `EMISSION`. Dafür zwei neue globale Farben in `project.godot`, `sky_top` und `sky_horizon`, die `Daylight._apply` neben `cave_light` setzt. Nur so wird es abends golden und nachts dunkelblau, denn die Spiegelung der Engine ist aus.
- `ROUGHNESS` 0,08 für den Sonnenglanz. Himmel, Lichtnetz und `AO` mal `skylight(place)`, Farbe durch `by_night`.

**Wasser im Spiel.** Alles hängt an zwei Fragen in `world_access.gd`: `is_water(cell)` und
```gdscript
## Welche Zellen laufen voll, wenn dieser Block verschwindet? [] = keine, null = das Wasser fände keinen Halt. SIDES: die vier Nachbarn auf gleicher Höhe
func flood_of(cell: Vector3i) -> Variant:
	if cell.y == generator.water - 1 and is_water(cell + Vector3i.UP):
		return null
	if cell.y != generator.water or not SIDES.any(func(side: Vector3i) -> bool: return is_water(cell + side)):
		return []
	var cells: Array[Vector3i] = [cell]
	var i: int = 0
	while i < cells.size():
		if cells.size() > 64 or not is_solid(cells[i] + Vector3i.DOWN):
			return null
		for side: Vector3i in SIDES:
			if not cells.has(cells[i] + side) and block_at(cells[i] + side).is_empty():
				cells.append(cells[i] + side)
		i += 1
	return cells
```
`remove` fragt vorher und füllt danach diese Zellen mit Wasser (Ton `splash`), bei `null` nichts: Das prüfen die Aufrufer.
| Was | Was geschieht | Wo |
|---|---|---|
| Hineingehen | Figur und alle Leute waten, Tempo × 0,7. Die Schritte der Figur platschen | `player.gd` `_physics_process`, `_step_sound`; `villager.gd`, beide Stellen mit `"unit_speed"` |
| Graben am Ufer | Das Wasser läuft nach, so verlängert man einen See | `remove` |
| Graben unter dem See oder an seinem Rand über einem Schacht | Block bleibt, Text wie oben | `block_interaction.gd` `_mine_step`, `harvest_problem` |
| Krater | Am Ufer läuft er voll, unter Wasser bleibt der Grund heil | `explosion.gd`: nur Zellen ohne Wasser und mit `flood_of(cell) != null` |
| Sammler | graben nie, wo Wasser käme (`flood_of(cell) != []`), Treppen nehmen eine andere Richtung | `_deposit_blocked`, `_start_quarry`; `_mine_locked` gibt ein Ziel mit `null` auf wie einen gesperrten Block |
| Notfall-Graben | bleibt erlaubt, sonst wäre man hinter einem See sicher. Das Wasser bleibt darüber stehen | nichts zu tun |
| Block hineinsetzen | geht: Damm, Weg, Brücke. Nimmt man ihn weg, kommt das Wasser zurück | nichts zu tun |
| Haus | geht nicht, auch nicht einen Block daneben, für beide Völker | `build_mode.gd` `site_problem` |
| Fackel | geht nicht | `_place_selected` |

**`is_torch` muss ab jetzt auf `"model"` prüfen.** Heute reicht `"solid": false`, dann gälten Wasser und Gras als Fackel.

**Bäume:** `forest.gd` nimmt `tree["leaves"]`, `["reach"]`, `["top"]` und `generator.crown_of(tree)` statt `"leaves"`, `LEAF_RADIUS`, `height` und `crown_offsets`. `BlockLibrary.tree_image`: blau `base.y + top + 1`, alpha `reach + 0.6`. Im Karten-Teil von `blocks.gdshader` ersetzt dieser Wert die 2,6 und, minus 0,1, die 2,5. Am Holzfällen ändert sich nichts.

**Karte und Himmel:** `sky_map.setup` und `map_view.gd` nehmen `generator.lowest` und `highest` statt `HEIGHT_AMPLITUDE`. Das Karten-Auge sitzt in neuen Welten auf y = 16 und sieht −16 bis 47: `generator.middle` geht in `_is_held` (Abschnitte + `middle / 16`), `_beyond_eye`, `is_visible_around` und `_show_ground`. `EYE_SECTIONS` bleibt 2.

**Menü:** `main_menu._show_modes` bekommt das Feld (`LineEdit`, Name `WorldNumber`, nur Ziffern, höchstens 6), `_start` setzt `GameSession.world_seed` auf die Zahl, bei leer oder 0 auf `randi_range(1, 999999)`. `pause_menu.gd` zeigt „Welt …“. Ist 5.1 schon da, kommt das Feld auf dessen Seite mit den Modi. `tools/schau/helfer.gd` füllt das Feld aus der Umgebung `ZAHL` (Vorgabe 1), `benchmark.gd` nimmt immer Welt 1: Bilder und Messungen bleiben vergleichbar.

**Töne** aus dem CC0-Vorrat (`tools/klang/mischen.py`, Eintrag in `quellen.txt`): `hit_`, `break_`, `place_`, `step_sand` aus `G SandL/SandR` 1–3 · `step_snow` dieselben mit `speed` 0,85 und `lp` 4000, die übrigen `_snow` sind die Dateien von Stein · `step_water` aus `B footstep_wet_01–03` · `splash` aus `A splash_01–02`. Lautheit wie heute (Schritte rund −20).

**Nach den ersten Bildern mit gemalten Blöcken entschieden** (`land_generator.gd`, `_make`; Werte in `data/world.json` unter `"land"`):
- *Steiler Berg:* Von der Seite sah man fast nur Erde, wie ein umgepflügter Acker. Jetzt liegt dort nackter Fels, wo der Hang im Mittel mehr als `"steep"` = 0,6 Blöcke je Block steigt, aber nur am Berg. Hügel, Dünen und die Dorfplätze bleiben, wie sie waren. Der Fels hat keinen Lehm und wenige Tannen. Zurück: `"steep"` auf 99.
- *Sandstufen am See:* Sie sahen mit dem gemalten Sand gut aus, nur zu gleichmäßig. Jetzt schiebt das feine Rauschen jede Stufe um bis zu einen halben Block, auf der Ebene und an den Dörfern gar nicht. Stufen, über die niemand kommt (zwei Blöcke hoch), werden kaum mehr: ohne Fels und Schnee 0,13 statt 0,12 % (Welt 1), 0,42 statt 0,41 % (2), 0,14 statt 0,11 % (3). Zurück: `"slopes"` auf 0.
- *Pfützen:* Unter sechs Säulen sah man fast nur den Schaum am Rand. Sie werden jetzt Ufersand. Zurück: `"smallest"` auf 0.
- *See in der Karte:* Durch den einen Block Tiefe schien der Grund so stark durch, dass der See aussah wie nasser Boden. Von oben und ab rund zehn Blöcken Abstand zählt die Tiefe jetzt fünffach, und der Himmel spiegelt sich dort etwas mehr. Aus Augenhöhe am Ufer ist alles wie vorher. Zurück: die 4,0 bei `above` in `water.gdshader` auf 0.
- `karten.py` und `land_neu.json` kennen davon nichts. Wer in Schritt C die Pflanzen einträgt, ergänzt also nur `"plants"` und `"shore_plants"` und ersetzt nicht den ganzen Eintrag.

**Fertig, wenn:** Bilder von Wiese, Wald, Sand, Schnee und einem Ufer (Mittag, Abend, Nacht) · in Ich-Sicht und Karte sieht man den Grund unter dem Wasser · `test_water.gd` grün · ein Angriff durch einen See kommt an (Bild) · dieselbe Zahl zweimal eingetippt zeigt dieselbe Welt.

**Gebaut. Anders als oben, und was C und D wissen müssen:**
- Was ein Block anders macht, steht bei ihm in `blocks.json`: `"material"` = eigener Shader und Bild gleichen Namens in `assets/blocks/`, man sieht hindurch · `"height"` = niedriger als ein Block, als Netz gezeichnet (als Würfel fehlte dem Wasser unter jeder Brücke die Oberfläche) · `"speed"` = so viel vom Tempo bleibt, wer darin watet. Wie durchsichtig etwas ist, steht in `BlockLibrary.CLEAR` (Wasser 2). D trägt dort `"glass": 3` ein, C gibt seinen Netzen selbst die 4.
- `is_torch` heißt „hat ein `"model"`“. Für die Laterne in D stimmt das, für die Pflanzen in C nicht, denn sie haben ein `"mesh"`.
- Läuft Wasser nach, spült es jeden nicht festen Block weg (`flood_of`), auch Pflanzen. Damm, Krater und Bauplatz fragen dieselbe Funktion.
- `COMING` in `tests/test_land.gd` nennt nur noch die Pflanzen. Trägt C sie in `"land"` ein, ändert sich die Prüfsumme von Welt 1 (`FIRST_WORLD`), obwohl die Rechnung dieselbe ist: erst ohne die Pflanzen vergleichen, dann neu festschreiben. `OLD_WORLD` bleibt immer.
- Neue Bilder in `tests/test_block_pictures.gd` eintragen: `CALM`, was über viele Blöcke läuft, `UNDER`, was unten an einen anderen Block stößt.
- Der Bilderstapel trägt 256 Fassungen. Belegt sind 110, mit den Baublöcken 149. Grafikspeicher aller Bilder gemessen: 109 MB vor B, 142 MB jetzt, mit den Baublöcken gerechnet rund 27 MB mehr.
- Gemessen ist B schon (Ende von `tools/messen/messwerte.txt`): Ein Bild kostet im Schnitt so viel wie in der alten Welt, im Nadelwald 10 % mehr. Dort ist für die
  Pflanzen in C also am wenigsten Luft.
- `tools/schauen.sh <name> tools/schau/land.gd` fotografiert nur das Gelände, ohne Partie: `ORTE`, `ZEITEN`, `ZAHL`. Für Bilder von Pflanzen reicht das, geladen ist ein Ort nach rund zehn Sekunden, ein zweiter nach dreißig.

## Schritt C – Pflanzen (G Teil 2, dann B)
Direkt nach B, denn Welten aus B bleiben ohne Pflanzen (ihre Daten liegen im Stand).
**Sieht man:** Wiesen mit Gras und Blumenbeeten, Farn und Pilze unter Tannen, Schilf am Ufer. Alles wiegt sich im Wind.
- **Daten:** Blöcke `tall_grass` bis `pebbles`, bewusst **ohne** `"plant"` (sonst hieße es „Nicht auf Bäumen bauen“). `"plants"` und `"shore_plants"` nach `world.json`.
- **`block_library.gd`:** `"mesh"` = `VoxelBlockyModelMesh` mit dem Netz aus der `.glb`, `culls_neighbors = false`, `collision_mask = THIN_LAYER`, Zielkasten 0,2 bis 0,8 und so hoch wie das Netz, `set_mesh_collision_enabled(0, false)`, ein gemeinsames Material.
- **`assets/blocks/plants.gdshader`** (`cull_disabled`, `world_vertex_coords`), **Annahme, nie gezeichnet:** Zelle = `floor(VERTEX + vec3(0, 0.02, 0))`, darin um die Mitte gedreht mit einem Zufall aus der Zelle, Wind mit y², zwischen 48 und 60 Blöcken auf null geschrumpft, in `IN_SHADOW_PASS` und in der Karte (`set_map_view`) ganz weg. Normale immer nach oben, `AO = skylight(place)`, Farbe durch `by_night`.
- **`world_access.gd`:** `is_flora(cell)` = Block mit `"mesh"`. `remove` nimmt die Pflanze auf dem Block mit.
- **`block_interaction.gd`:** Ein Block, auf eine Pflanze gesetzt, ersetzt sie (Zelle = `hit.position`). `pointed_thing`: Ist das Ziel eine Pflanze, noch einmal ohne dünne Ebene zielen, sonst deckt Gras den Gegner.
- **`forest.gd`:** Eine Pflanze hält keinen Baum auf.

**Fertig, wenn:** Bild der Wiese in Augenhöhe, Bild von Farn und Schilf · ein Haus auf der Blumenwiese: keine Pflanze ragt durch den Boden · ein Gegner hinter hohem Gras lässt sich treffen (Test) · Messung unten bestanden.

**Gebaut. Anders als oben:**
- Der Shader gibt die Pflanzen als durchsichtig aus (`ALPHA = 1.0`). So entfallen Schatten- und Tiefenlauf von selbst, `IN_SHADOW_PASS` braucht es nicht. Als normale Netze
  kosteten sie am dichtesten Farn 14 % mehr Rechenzeit je Bild, so 3 bis 7 % (Ende von `tools/messen/messwerte.txt`). Dichte und Sichtweite blieben deshalb wie geplant.
- Pflanzen tragen `transparency_index` 4: Der Boden darunter bleibt gezeichnet. Der Zielkasten einer Pflanze ist so hoch wie ihr Netz.
- `tests/saves/welt_ohne_pflanzen.sav` ist ein Stand aus Schritt B, `welt_mit_pflanzen.sav` einer aus C, beide aus Welt 7.

## Schritt D – Baublöcke (G Teil 3 und 4, dann B)
**Sieht man:** zehn neue Blöcke, Fenster, durch die man sieht, und Laternen, die das Haus abends warm machen.
- Jeder Baublock gibt sich selbst zurück, mit jedem Werkzeug: Umbauen kostet nichts.
- **Glas:** `"material": "glass"`, `assets/blocks/glass.gdshader`: `glass.png` mit Alpha, `AO = skylight(place)`, `render_priority` 1 (nach dem Wasser). Durchsichtiges wirft keinen Schatten, ein Fenster lässt also Sonne herein (**Annahme**, prüfen im Zimmer bei Mittag).
- **Laterne:** derselbe Weg wie die Fackel (`lights.gd`), nur Daten. Sie leuchtet einen Block weiter als die Fackel und kostet rund 1,4-mal so viel (gerechnet): 28 im Blick wie 40 Fackeln.
- Der Satz „Eine Fackel braucht festen Boden unter sich“ nimmt den Namen aus den Daten.
- `fire` heißt neu: „Du kannst Fackeln, Laternen, Ziegel und Glas herstellen. Voraussetzung für die Bronzezeit.“
- `tall_grass`, `dry_grass`, `fern` und `reeds` geben ab jetzt 1 `straw`.
- **Töne:** `hit_`, `break_`, `place_glass` aus `A glass_01–05` und `B glass_01–06`, `step_glass` sind die Schritte auf Stein.

**Fertig, wenn:** ein kleines Haus aus mindestens sechs Sorten mit Fenster und Laterne (Skizze), Bild bei Tag und Nacht, von außen und innen · jedes Rezept lässt sich im Inventar herstellen (Test) · jeder neue Block hat Bild, Ton und Splitterfarbe.

**Gebaut. Anders als oben:**
- **Rezepte:** Die Baublöcke stehen als eigene Gruppe „Bauen“ am Ende der Liste. Die Laterne steht oben neben der Fackel, liegt als `I /GT` (`I/G/T` passt nicht ins
  2 × 2 des Inventars) und braucht wie die Fackel `fire`.
- **`fire`** behält seinen Satz: Was neu geht, schreibt das Forschungsfenster selbst aus den Rezepten.
- **Glas** hat `render_priority` 0 und das Wasser −1 statt 1 und 0: Mit 1 läge es über dem Rauch davor. Risse zeigt es beim Abbauen keine, ihr Shader braucht die Tiefe,
  die Durchsichtiges nicht hat; Splitter und Ton gibt es. `shadows_disabled` ist weg, sonst leuchten die Rahmen abends auch im Zimmer. Liegt es im gewachsenen Boden, ist darunter Tag (`SkyMap._look`). In der Hand sieht man sein Bild.
- **Laterne** leuchtet mit 1,7 statt 2,4: Heller Putz direkt daneben war sonst nachts ein gelber Fleck ohne Zeichnung. Ab vier Blöcken ist sie trotzdem heller als die Fackel.
- **Fackel und Laterne:** Zielkasten und Griff kommen aus dem Modell statt aus festen Zahlen (`BlockLibrary._mesh_of`, `HeldItem.MODEL_OUT`).

## Schritt E – Messen und die vier Bilder (B)
Siehe „Messen“.
**Gemessen am 25.12.2026** (alle Zahlen am Ende von `tools/messen/messwerte.txt`): Der Gegner lebt in Welt 1 selbst im Sand, in Welt 10 auch, in Welt 14 im Nadelwald. Im fertigen Stand liegt alles höchstens 15 % neben Welt 1 (Zeitalter 3: -9 % im Sand, +11 % im Wald, Holz 0 und -14 %, Angriffe höchstens ein Mann weniger), `"village_trees"` bleibt deshalb 0,565. Zeitalter 3 streut aber von selbst zwischen 21 und 29 Minuten, auch in derselben Welt: Er wartet auf Zinn, Bäume ändern daran nichts. Wer das angleichen will, dreht am Zinn (`"tin_ore"` in `data/blocks.json`, gilt aber auch für den Spieler) oder schenkt ihm welches (`help_per_minute` in `data/ai.json`).

## Daten
Alle Einträge liegen fertig in `neu/`. **Blöcke** genau in dieser Reihenfolge **hinter `torch`**, je Schritt nur die, deren Bilder schon da sind:
Sand, Waldboden, Verschneiter Fels, Wasser · Nadeln, Verschneite Nadeln, Laub, Laub · Hohes Gras, Mohn, Glockenblume, Margerite, Farn, Pilze, Dürres Gras, Schilf, Steinchen · Bretter, Ziegel, Bruchstein, Fachwerk, Lehmputz, Strohdach, Holzschindeln, Pflaster, Glas, Laterne.
**Abbauen** (Härte): Schaufel für Sand 0,5 und Waldboden 0,6 (gibt Erde) · Spitzhacke ab Stufe 1 für Verschneiten Fels 2,0 (gibt Stein) · Nadeln und Laub wie `leaves` · Pflanzen 0,05, geben bis D nichts · Axt für Bretter 1,2, Fachwerk 1,5, Schindeln 1,0, Strohdach 0,4 · Spitzhacke für Ziegel, Bruchstein, Pflaster 2,0 und Lehmputz 0,8 · Glas 0,3 und Laterne 0,1 mit allem · Wasser gar nicht.
`planks` gibt es als Gegenstand schon und bekommt nur `"places_block": "planks"`.

**Rezepte**, im Inventar, keine Werkbank, `/` trennt die Zeilen. Regel: so viele Blöcke, wie Rohstoffe hineingehen. Schön bauen kostet nie mehr als grob bauen.
**Mit Feuer:** Ziegel `CC/CC` (Lehm) → 4 · Glas `SS/SS` (Sand) → 4 · Glas `FF` (Feuerstein) → 2, für alte Welten ohne Sand. **Ohne Forschung:** Bruchstein `SS/SC` (Stein, Lehm) → 4 · Fachwerk `PC/CP` (Bretter, Lehm) → 4 · Lehmputz `C/D` (Lehm, Erde) → 2 · Strohdach `SS/SS` (Stroh) → 4 · Schindeln `PP/PP` (Bretter) → 4 · Pflaster `SS` (Stein) → 2 · Laterne `I/G/T` (Eisen, Glas, Fackel) → 2

**Werte in `"land"`:** Krone = Lagen aus [Höhe über dem obersten Stammblock, Radius, so viel fehlt an den Ecken]. Pflanzen = [Anteil der 8 × 8-Beete, Chance je Säule darin]. `"trees"` = Anteil der 8 × 8-Felder mit Baum.

## Wer wann baut
- **G** ab sofort, stört niemanden (`tools/malen/`, `assets/blocks/`, `assets/items/`).
- **A** jederzeit nach 4.2. Berührt `world.gd` und `world_generator.gd`, die auch 5.1 anfasst.
- **B** nach 4.5 (`villager`, `explosion`, `block_interaction`) und nicht gleichzeitig mit 4.7 (`player`), 5.1 (Menü) und 7.1. In `villager.gd` sind es fünf kleine Stellen, auf 7.1 warten muss B nicht.
- **D** braucht nur 4.2 und die Bilder, geht also notfalls vor B (dann stehen seine Blöcke zuerst, ohne `straw`, Glas aus Feuerstein).

## Tests
`tests/test_land.gd` (neu; in A fehlen die neuen Blöcke noch, der Test gibt ihnen Nummern ab 100):
1. **Alte Welt unverändert:** Prüfsumme über 160 × 112 × 160 Blöcke um den Start. B rechnet sie **vor** dem ersten Umbau mit dem heutigen Generator aus und schreibt sie fest hinein.
2. Ab B: Welt 1 ergibt eine feste Prüfsumme (gilt so über Programmläufe hinweg), Welt 2 eine andere. C trägt sie ein letztes Mal neu ein.
3. Zahlen 1 bis 20, beide Dörfer: mindestens 40 Bäume im Umkreis 48, keine nasse Säule im Umkreis 24, Höhenunterschied ± 12 höchstens 16, Weg frei, jedes Erz im Umkreis 24 mindestens 25-mal (nur jede zweite Säule in x und z zählen, spart Zeit).
4. 1200 × 1200 im Schritt 8, Zahlen 1 bis 5: keine Bodenart über 60 %, jede der vier Landschaften über 5 %, Wasser 2 bis 10 %, mindestens vier Baumarten.
5. Jede Krone bleibt in ihrem 8 × 8-Feld (2000 Bäume). Die Säule (0, 0) trägt nie einen Stamm.
6. Ab B: Speichern und Laden ergibt dieselbe Prüfsumme, ohne `"world"` kommt Fassung 1, mit `"version": 3` die Meldung.

`tests/test_water.gd` (neu): `flood_of` in allen Fällen, Krater am Ufer, Damm setzen und nehmen, Haus und Fackel im Wasser abgelehnt, Tempo.
Nach C kommt ein frischer Stand aus Welt 7 nach `tests/saves/` und muss für immer laden.
Anpassen: `test_world` (Grenze 128, Namensliste, nicht mehr alles Würfel), `test_forest` und `test_map_view` (Krone aus dem Generator), `test_sky_map` (Ersatz-Generator), `test_block_pictures`, `test_data`, `test_villager`, `test_sounds` (Listen, Anzahl), `test_torch`.

## Messen (Schritt E)
| Was | Womit | Erwartet | Wenn nicht |
|---|---|---|---|
| Laden | Start bis spielbar, dreimal abwechselnd vorher und nachher | gleich, höchstens + 10 % | neue Bilder von 6 auf 4 Fassungen |
| Bilder je Sekunde | `tools/messen/tempo.gd` und Leistungs-Probe beim Besitzer, vor und nach C | höchstens 10 % schlechter | zuerst `tall_grass` von 0,10 auf 0,06, dann Sicht der Pflanzen von 60 auf 40 Blöcke |
| Gegner | `tools/messen/dorf.gd`, `ZAHL` 1 bis 4, Normal, Mittel, 45 min | Zeitalter 2 und 3 bei 15,0 und 22,4 min, Holz 1742 bis Minute 30 und 2757 bis 45, Angriffe 20:4 24:6 29:8 34:10 39:12 44:14, je ± 15 % | nur `"village_trees"`, in Schritten von 0,03. Mehr Holz als heute: kleiner |

Die Dichte 0,565 ist aus der Messung mit 0,54 gerechnet (rund 64 Bäume, 318 Stammblöcke), Test 3 bestätigt sie.
**Vier Bilder in Welt 1** (x, z, Blick: 0° = Osten, 90° = Süden; ohne Bäume gesucht, also ein paar Schritte rücken): Wiese mit See (−144, −160) 120° · Nadelwald mit See (−64, 80) 240° · Sandland mit See (192, −144) 330° · Schnee (−16, 112) 60°. Wer das Spiel nicht kennt, ordnet die vier Namen den Bildern zu.

## Ränder
- **Alte Spielstände:** dieselbe Welt Block für Block. Alle Baublöcke gehen, nur das Strohdach nicht (kein Gras, kein Stroh).
- **Friedliche Welt, Modi, Grade:** gleiches Gelände, am Platz des Gegners bleibt eine Lichtung.
- **Gegner-Volk:** gleicher Platz, gleiche Bäume, gleiche Regeln im Wasser. Dörfer bauen bis 32 Blöcke weit, Seen beginnen erst ab 50.
- **Karte, „Höhe“ über 60:** Nichts Gewachsenes liegt über y 47. Türme darüber sieht man wie heute dort, wo Figur oder Dorf das Gelände laden.
- **Dunst, Sichtweite, Ladebild:** unverändert.
- **Klippen:** höchste Kante 5 Blöcke, 99 % des Bodens sind eben oder eine Stufe. Die Wegsuche geht um den Rest herum.
- **Pause:** Wellen und Gras bewegen sich weiter wie die Fackel.

## Bewusst nicht
Fließendes Wasser, Schwimmen, Eimer, Plätschern am Ufer · Tür, Treppe, halbe Stufen, hängende Laternen (später) · Büsche, Findlinge · Häuser im Stil der Landschaft · Tiere, Wetter, Weltkarte.

## Was schiefgehen kann
1. **Wasser und Pflanzen hat noch niemand gezeichnet.** In B zuerst den Wasser-Shader an einem Ufer ansehen, Tag und Nacht. Ausweg: feste Farbe #46849e mit Alpha 0,75 und nur den Wellen aus `water.png`.
2. **Pflanzen kosten Bilder je Sekunde** (bis zu zwei Drittel mehr Dreiecke am Boden).
3. **Fassung 1 ändert sich aus Versehen.** Darum die Prüfsumme zuerst.
4. **Der Gegner wird in Wald oder Sand schneller oder langsamer.** Das zeigt erst `dorf.gd`.

## Entschieden
- Seen, Berge und Bäume werden am Dorf geformt, keine Zahl wird verworfen (zurück: Ring 24–96 im Generator, `"village_trees"`).
- Die Zahl steht im Menü und lässt sich eintippen (zurück: Feld weglassen).
- Die Landschafts-Daten liegen als Kopie im Stand (zurück: nur die Zahl speichern, dann verschiebt jede Änderung alte Welten).
- Der Gegner bleibt 160 Blöcke weg, nur die Richtung wechselt (zurück: `direction_degrees`).
- Wasser ist 1 Block tief und läuft beim Graben nach (zurück: `flood_of` gibt immer `[]`).
- Pflanzen sind Blöcke: So verschwinden sie beim Bauen und stehen im Spielstand (zurück: `"plants"` leeren).
- Verschneiter Fels gibt Stein, damit auch oben genug davon da ist (zurück: `drop`).
- Baublöcke brauchen keine Forschung, nur Gebranntes braucht Feuer (zurück: `requires_tech`).

## Für „Ideen“
1. Rohstoffe je Landschaft: im Gebirge mehr Eisen, im Sand mehr Kupfer. Dann lohnt sich das Wandern (zu 7.9).
2. Geräusche je Landschaft: Grillen im Sandland, Wind auf den Höhen, Frösche am See.

## Für `TECHNIK.md`
> **Welt:** Neue Spiele baut `LandGenerator` (Fassung 2) aus einer Zahl und `"land"` in `data/world.json`, Stände ohne `"world"` in den Kopfdaten `WorldGenerator` (Fassung 1, nie ändern). Jeder Bereich hat eigenen Zufall (`seed_of`). Neue Werte in `"land"` gelten nur für neue Spiele, eine neue Rechnung braucht Fassung 3.
> **Wasser** liegt immer auf y −5, einen Block tief. Ob ein Block weg darf, sagt `WorldAccess.flood_of`. **Durchsichtiges:** `transparency_index` 1 Laub, 2 Wasser, 3 Glas, 4 Pflanzen.
> **Landkarten ohne Spiel:** `python3 tools/bau/welt/karten.py 1 2 3`.

## Bilderliste für G

Stil wie `tools/malen/STIL.md`. Alles neu gemalt. **Keine Form, die man aus Minecraft kennt:** kein Gras aus zwei gekreuzten Bildern, kein Kaktus aus Würfeln, keine Punkt-Pixel, keine Fliegenpilz-Riesen, kein Glas mit weißem Eckwinkel.
Alle Block-Bilder in `tools/malen/bloecke.py` (neue Einträge in `BLOCKS`), abgelegt als `assets/blocks/<name>.png`, 256 breit, Fassungen untereinander, dazu `<name>_n.png`. Die Grenze von 128 Fassungen hebt B vorher auf 256 an.
Reihenfolge wie unten, jeder Teil lässt sich allein abgeben. **Neu seit dem Zwischenstand** sind nur `snowy_needles_top`, der Kreis bei den Pflanzen und die 28 Dreiecke für Gras.
**Laub je Baumart** (Formen: Skizze unten rechts, der Stamm bleibt `log`): Laubbaum `leaves` (gibt es) · Pappel `light_leaves` · Tanne `needles` · verschneite Tanne `snowy_needles` · Schirmbaum `dry_leaves`.

### 1. Landschaft (7.3)
| Datei | Fassungen | Was zu sehen ist | Farbe, Kontrast | Worauf achten |
|---|---|---|---|---|
| `sand` | 6, Doppelblatt | lange weiche Windwellen, leicht schräg, drei bis vier je Block, Kamm links oben warm und hell; in einer Fassung ein flacher Kiesel | `#dcc58f`, 0,02 | heller und gelber als Lehm (`#d6ae81`), keine Risse. Gleiche gerade Linien wirken wie Bretter |
| `forest_floor_top` | 6 | Boden im Nadelwald: Nadelstreu in kleinen Bündeln, dazwischen flache runde Moospolster | Streu `#6b5a3c`, Moos `#5c7440`, im Mittel um `#64683d`, 0,03 | dunkler und brauner als Wiese (`#67a145`), aber noch grünlich, ruhig |
| `forest_floor_side` | 4 | wie `grass_side`: oben hängt ein Saum aus runden Moospolstern mit ein paar Nadelbüscheln, darunter Erde | wie oben, Erde aus `dirt_sheets()` | Saum rund statt spitz, sonst sieht er aus wie Gras. Unten muss `dirt` nahtlos anschließen |
| `snow_top` | 4 | weiche Schneedecke mit zwei, drei flachen Mulden | `#dfe8ee`, 0,015 | Schatten bläulich (`#c3d3e2`), hellste Stelle höchstens `#eef3f6`, sonst brennt sie in der Sonne aus. Kein Glitzer, keine Körnung |
| `snow_side` | 4 | oben ein dicker runder Schneewulst mit zwei bis drei verschieden langen Zungen, darunter Fels | Schnee wie oben, Fels aus `stone_sheets()` | Wulst höchstens das obere Drittel, darunter ein weicher blauer Schatten. Unten muss `stone` nahtlos anschließen |
| `needles` | 6 | Nadelzweige in drei Lagen, die Büschel hängen fächerförmig nach unten | `#2f6550`, 0,15 | kühler und dunkler als Laub, Spitzen blaugrün heller. Keine einzelnen Striche, sondern Büschel mit klarem Umriss |
| `snowy_needles` | 4 | Seite eines verschneiten Zweigs: obere Hälfte Schneekissen, unten schauen die Nadelspitzen heraus | Schnee und Nadeln wie oben | unten nimmt B `needles`. Grenze wellig, je Fassung anders |
| `snowy_needles_top` | 2 | dieselbe Malerei wie `snow_top` | wie `snow_top` | eigene Datei, weil die Karte Bäume ausblenden kann, den Boden nie |
| `dry_leaves` | 4 | Laub des Schirmbaums: kleine runde ledrige Blätter, dicht, ein paar Dornen | `#7f8a45`, 0,12 | graues Oliv, nicht Gelb |
| `light_leaves` | 4 | Laub der Pappel: herzförmige Blätter, lockerer als `leaves` | `#5f9440`, 0,12 | heller und gelber als `leaves` (`#316f2f`), dunkler als die Wiese darunter |
| `water` (eine Datei, keine `_n`) | 1, **512 × 512**, RGBA, nahtlos in alle Richtungen | Rot und Grün: Neigung sanfter runder Wellen (Mitte 0,5). Blau: helles Netz aus dünnen geschwungenen Lichtlinien auf Schwarz. Alpha: weiche Flecken für den Uferschaum | keine Farben, die gibt der Shader | sechs bis acht große Maschen je Bildbreite, Linien ungleich dick. Darf nicht als Kachel auffallen: zweimal nebeneinander ansehen |

### 2. Pflanzen und Steinchen (7.3): neun kleine Modelle
Ein Skript `tools/malen/pflanzen.py` baut `assets/blocks/<name>.glb` und das eine gemeinsame Bild `assets/blocks/plants.png` (512 × 512, ohne `_n`).
**Maße:** Die Zelle ist 1 × 1 × 1, Ursprung in der Ecke, Boden bei y = 0. Alles bleibt in einem Kreis mit Radius 0,44 um die Mitte (0,5 | 0,5) und unter 0,95 (y): Der Shader dreht jede Pflanze zufällig um die Mitte und lässt sie im Wind schwanken.
**Bau:** ein Netz, ein Material, **höchstens 40 Dreiecke** (`reeds` 60, `tall_grass` und `dry_grass` 28, sie machen fast alle Pflanzen aus). Halme sind gebogene Dreiecke, die von der Mitte nach außen fallen. Beide Seiten zeigt der Shader. Farben nur aus `plants.png` (Eckfarben verschluckt das Gelände), Felder darin mit 12 Bildpunkten Rand.
| Name | Inhalt | Farben (Fuß bis Spitze) |
|---|---|---|
| `tall_grass` | sieben Halme, 0,35 bis 0,65 hoch | `#4f8a3a` bis `#a3cb62` |
| `flower_red` | drei Mohnblüten auf dünnen Stielen, vier runde Blätter, dunkle Mitte, zwei Halme | `#d2472f`, Mitte `#3a2a2c`, Stiel `#5b8a3e` |
| `flower_blue` | vier Glockenblumen, hängend | `#5a74cf`, innen `#93a6ea` |
| `flower_white` | drei Margeriten, schräg nach oben | `#efe9da`, Mitte `#e0b03c` |
| `fern` | fünf Farnwedel im Kreis, nach außen gebogen, 0,5 hoch | `#3c7447` bis `#7fae5c` |
| `mushrooms` | drei Steinpilze, 0,12 bis 0,3 hoch, der größte leicht schief | Hut `#96603a`, Stiel `#e2d2b0` |
| `dry_grass` | neun dünne Halme, struppig, 0,3 bis 0,6 | `#b08e4a` bis `#e6d08a` |
| `reeds` | sechs Schilfhalme bis 0,95, zwei mit braunem Kolben | `#6d8a45` bis `#b7bd74`, Kolben `#7a4f30` |
| `pebbles` | drei bis vier flache runde Steine, 0,05 bis 0,16 hoch | `#9a948d`, Schattenseite `#77757a` |

### 3. Baublöcke (7.4)
| Datei | Fassungen | Was zu sehen ist | Farbe, Kontrast | Worauf achten |
|---|---|---|---|---|
| `planks` | 4 | drei ungleich breite Bretter waagerecht, kräftige Fugen, je Brett ein, zwei Maserlinien, in einer Fassung ein Astloch, Holznägel | `#a67c52`, 0,10 | wie `items/planks`. Nicht vier gleiche Reihen mit versetzten Stößen |
| `bricks` | 4 | fünf Reihen handgeschlagener Ziegel, ungleich lang, helle Mörtelfugen, ein, zwei dunkler gebrannte | `#94483a`, Fuge `#c9b499`, 0,10 | Reihen laufen an den Rändern in den Nachbarn weiter |
| `rubble` | 6, Doppelblatt | Bruchsteinmauer: runde und kantige Feldsteine verschiedener Größe, satt in hellem Mörtel | Steine `#8f8a80` bis `#a69c8c`, Mörtel `#c4b8a2`, 0,10 | muss neben `stone` sofort als **gemauert** zu erkennen sein: Mörtel heller als die Steine, warm |
| `half_timber` | 4 | Fachwerk: Rahmen aus dunklen Balken (je Kante 0,12 breit) um hellen Lehmputz, dazu eine Strebe: gerade Fassungen von links unten nach rechts oben, ungerade umgekehrt | Balken `#6e4a32`, Putz wie `plaster` | Gerade und ungerade wechseln sich ab wie ein Schachbrett: So ergeben die Streben über die Wand große V. Oben und unten nimmt B `planks` |
| `plaster` | 4 | Lehmputz, gekalkt: mit der Kelle gezogene weiche Flächen, einzelne Strohhalme, ein Haarriss | `#dccba8`, 0,02 | ruhigste Wand von allen, heller als Sand und Lehm |
| `thatch` und `thatch_top` | je 4 | Seite: dicke Strohbündel, die senkrecht herunterhängen, unten fransig. Oben: dieselben Bündel liegend, mit zwei Haselruten quer | `#b58d45`, 0,12, Farben wie die Hütte in `haeuser.py` | Die Fransen dürfen nicht enden wie ein Grasrand: Der Block darunter ist auch Stroh |
| `shingles` | 4 | vier Reihen Holzschindeln, unten rund abgenutzt, ungleich breit | `#7d5138`, 0,12, wie die Dächer in `haeuser.py` | klar dunkler als `planks` |
| `cobbles` | 4 | Pflaster von oben: rundliche Kopfsteine im Bogen verlegt, dunkle Fugen mit Sand | `#a09a90`, Fuge `#6f675d`, 0,08 | heller und kleinteiliger als `stone`, dunkle Fugen (bei `rubble` sind sie hell) |
| `glass` (keine `_n`) | 1, **RGBA** | Fenster aus vier Rautenscheiben in Blei, rundum ein schmaler Holzrahmen (0,06) | Blei `#4a4c52`, Holz `#7d5138`, Scheibe `#cfe6e4` mit Alpha 0,22, zwei schräge helle Streifen mit Alpha 0,45 | Rahmen und Blei Alpha 1 |
`lantern`: kein Bild, sondern ein Modell wie die Fackel: `assets/blocks/lantern.glb`, höchstens 300 Dreiecke, steht auf dem Boden der Zelle, 0,42 breit, 0,72 hoch: Eisenfuß, vier Eisenstreben, spitzes Blechdach mit Ring, vier Scheiben, innen eine Kerze.
Scheiben und Kerze als eigenes Material `glow` (`#ffd08a`, leuchtend), alles andere gebacken. Muster für Bau und Bild: `tools/malen/fackel.py`.

### 4. Gegenstände (`assets/items/`, 256 × 256, durchsichtig)
Würfel über `CUBES` in `bloecke.py`: `sand`, `bricks`, `rubble`, `half_timber`, `plaster`, `thatch`, `shingles`, `cobbles`, `glass`. Eigene Motive nach `STIL_BILDER.md`: `straw` (Bündel aus Halmen, in der Mitte mit einem Halm gebunden, `#d9bb6a`) und `lantern` (das Modell oben, leuchtend).
`planks` gibt es schon. Jeder Würfel muss in 24 Bildpunkten vom Nachbarn zu unterscheiden sein; schwierige Paare: `sand` und `clay`, `rubble` und `cobbles`, `shingles` und `planks`.
