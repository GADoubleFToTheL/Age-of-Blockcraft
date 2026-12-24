# Bauauftrag 4.1 und 4.2: Licht, Himmel, dunkle Stollen, echte Nacht

Für Bauer (**B**) und Grafiker (**G**). Grundlage: der zusammengeführte Stand `p70` (ba378a4) mit Block-Feinrunde, durchsichtigen Bäumen in der Karte, neuen Häusern, Figuren und Einstellungen.
4.1 = Schritte **A1, A2, A3**. 4.2 = Schritte **B, C, D, E**. Nach jedem Schritt startet das Spiel und sieht fertig aus.
G kann sofort anfangen, in dieser Reihenfolge: Wolken (A2), Mond (B), vier Laternen (C), Fackel (D).
Alle Zahlen sind gerechnet, es gab keinen Spiel-Lauf. „Annahme“ heißt: im Spiel messen, der Messweg steht dabei. So soll es wirken (gerechnet, kein Spielbild): `/tmp/claude-0/s/404036693778/scratchpad/bau/entwuerfe/entwurf_4_tafel.png`

## Ziel
Der Tag bekommt Gesichter: frischer Morgen, klarer Mittag, glühender Abend, blaue Nacht mit warmen Lichtern im Dorf. Unter der Erde ist es dunkel, und ein Licht ist dort etwas wert.
Der Spieler soll staunen, stolz auf sein leuchtendes Dorf sein und sich nachts etwas vorsehen. Er soll nie denken: „Ich sehe nichts.“

## So läuft ein Tag ab (15 Minuten, in allen Modi und Stufen gleich)
| Minute | Was man sieht | Was man liest |
|---|---|---|
| 0:00 | Neues Spiel und alte Spielstände beginnen hier: tiefe Sonne im Osten, lange Schatten, heller Dunst | nichts |
| 1:30 bis 8:42 | Heller Tag, die Sonne wandert über Süden, weiße Wolken ziehen langsam | nichts |
| 10:03 | Abend: goldene Sonne im Westen, lila Himmel, glühende Wolken | nichts |
| 10:15 | Laternen und Feuer in beiden Dörfern gehen an, die Figur trägt warmes Licht | Hinweis (unten), 6 Sekunden, einmal je Spielstart und nur, solange noch keine Fackel steht |
| 10:57 | Sonne weg, erste Sterne. Freie Leute holen Holz nur noch nahe am Lager | nichts |
| 11:42 bis 13:57 | Nacht: blau, Mondschatten, Sterne, warme Lichter | nichts |
| 14:28 bis 15:00 | Frühlicht, die Sonne geht wieder auf, die Lichter gehen aus | nichts |

Die erste Nacht liegt vor dem ersten Angriff (Schwer 15, Mittel 20, Leicht 30 Minuten): Man lernt sie in Ruhe kennen.

**Alle neuen Texte im Wortlaut**
- Hinweis mit Forschung „Feuer“: „Es wird dunkel. Fackeln (Holz über Stock) machen Licht. Freie Leute bleiben nachts nahe am Lager.“
- Hinweis ohne sie: „Es wird dunkel. Fackeln brauchen die Forschung „Feuer“. Freie Leute bleiben nachts nahe am Lager.“
- Beim Setzen: „Eine Fackel braucht festen Boden unter sich“ · Gegenstand und Block: „Fackel“
- Forschung „Feuer“, neue Beschreibung: „Du kannst Fackeln herstellen. Voraussetzung für die Bronzezeit.“
- Einstellungen, Seite „Allgemein“, rechte Spalte unter „Musik“: Überschrift „Nacht“, Zeile „Helligkeit“, Zusatz „auch unter der Erde“, Regler 70 % bis 200 %

**Töne:** nur vorhandene. Fackel setzen `place_wood`, wegnehmen oder umfallen `break_wood`. Grillen, Feuer und Höhle gehören zu 6.2.

## Die Zahlen: `data/daylight.json` (neu, `DAYLIGHT_PATH` in `game_data.gd`)
```json
{
	"day_seconds": 900, "moon": [150, 45], "night_grey": 0.55, "map_night": 1.35, "cave_light": 0.055, "cloud_speed": 0.002,
	"figure_light": {"color": "#ffd194", "energy": 1.9, "range": 13.0},
	"times": [
		{"name": "Morgen", "at": 0.0, "sun": [101, 20], "light": "#ffdcae", "energy": 1.5, "ambient": "#d0d6e6", "ambient_energy": 0.52,
			"sky": "#6f9fcc", "horizon": "#f5e3c0", "cloud": "#fff6e4", "cloud_shade": "#b4b5c8", "night": 0.0}
	]
}
```
`at` = Anteil des Tages. `sun`, `moon` = [Richtung, Höhe] in Grad: 0 = Norden (−z), 90 = Osten (+x), 180 = Süden. `horizon` ist zugleich der Dunst. Die weiteren Zeilen:

| name | at | sun | light, energy | ambient, ambient_energy | sky | horizon | cloud | cloud_shade | night |
|---|---|---|---|---|---|---|---|---|---|
| Vormittag | 0.10 | 118, 32 | #ffe8c8 1.10 | #d2d8e2 0.48 | #3d79be | #c6dbe8 | #ffffff | #a9bccd | 0 |
| Mittag | 0.35 | 180, 58 | #fff4e2 1.00 | #d6dce6 0.46 | #2f6db9 | #bad6ea | #ffffff | #a3b8cb | 0 |
| Nachmittag | 0.58 | 238, 33 | #ffe4bc 1.10 | #d8d6dc 0.48 | #3a72b6 | #d2dcda | #fff6e6 | #aab4c4 | 0 |
| Abend | 0.67 | 254, 22 | #ffbb78 1.70 | #cfb8c4 0.46 | #4a5f9f | #ef9f72 | #ffc68e | #8f7391 | 0 |
| Dämmerung | 0.73 | 269, −2 | #ff9a56 0 | #a3a0c8 0.60 | #2f3f72 | #b98591 | #c9959c | #57557e | 0.5 |
| Nacht (erst ab B) | 0.78 | 275, −12 | #b8caff 0.50 | #7484b8 0.31 | #101a3a | #2a3b64 | #42527e | #1f2c50 | 1 |
| Nachtende (erst ab B) | 0.93 | 88, −14 | alles Übrige wie „Nacht“ | | | | | | 1 |
| Frühlicht | 0.965 | 91, −4 | #ffc48c 0 | #a6a4c6 0.60 | #44608f | #dcb8a2 | #dcb3a8 | #6c698c | 0.5 |

Zwischen zwei Zeilen wird jeder Wert gleichmäßig überblendet, nach der letzten folgt die erste. In 4.1 fehlen die Nacht-Zeilen, dann bleibt es dazwischen hell dämmrig.
**Soll-Werte** (Bildwert 0 bis 255, ebenes Gras in der Sonne / im Schatten, ± 12): Morgen 126/89, Vormittag 133/87, Mittag 153/87, Nachmittag 132/86, Abend 113/72, Dämmerung 71, Nacht 80/40. Stein tief im Stollen 33 (heute 82).

## A1 – Neutrales Licht (klein, sofort sichtbar)
**Sieht man:** Stein im Schatten ist grau statt hellblau. Kanten sind in Sonne und Lampenlicht klar.
**Bauen (B):**
- `scenes/world.tscn`: Umgebungslicht als feste Farbe (`ambient_light_source = 2`, `ambient_light_sky_contribution = 0`, Werte der Zeile „Mittag“), `reflected_light_source = 1` (der Himmel spiegelt sich nicht), Himmel `radiance_size` 32 und `process_mode` „Incremental“, Sonne `#fff4e2`. Keine Tonwertkurve.
- `project.godot`: `rendering/anti_aliasing/quality/use_debanding=true`, sonst bekommen Abend- und Nachthimmel Farbstreifen.
- `assets/blocks/blocks.gdshader`: **Die festen Seitenhelligkeiten wandern von `ALBEDO` nach `AO`. Entschieden: ja**, wie der Grafiker rät. Die Zeile `ALBEDO *= …` und ihr „shortcut“ entfallen. Die weichen Schatten in den Ecken gibt es schon (`COLOR`), sie bleiben in `ALBEDO`:
```glsl
	// Jede Seite hat ihre feste Helligkeit, aber nur im Umgebungslicht: Sonne und Lampen zeichnen ihre Kanten selbst
	AO = abs(side.x) > 0.5 ? 0.74 : abs(side.z) > 0.5 ? 0.90 : 1.0;
```

**So prüft B das:** die Probe des Grafikers wiederholen (`/tmp/claude-0/s/404036693778/scratchpad/bau/p40_arbeit/feinrunde.gd`, gleiche Blicke, gleicher Messweg, eigene Lampe der Probe).
1. Höhle mit Lampe: Wand gegen Boden wieder mindestens 1,30 (war 1,34, in der Farbe 1,10). 2. Morgensonne: Laubkante mindestens 1,50 (war 1,56, in der Farbe 1,35).
3. Im Schatten ist Ost/West 9 ± 2 % dunkler als Nord/Süd, Nord/Süd 5 ± 2 % dunkler als oben (Bildwerte). 4. Mittagsbild draußen im Mittel höchstens 3 % anders. Verglichen wird immer nur diese eine Zeile, alles andere gleich.
Fällt Nummer 3 durch, wirkt `AO` nicht: zuerst `AO_LIGHT_AFFECT` und SSAO ansehen, sonst die Zeile zurück nach `ALBEDO`.
**Fertig, wenn:** Stein im Schatten hat höchstens 1,30-mal so viel Blau wie Rot (heute 1,81, gerechnet 1,0; Mittel über 40×40 Bildpunkte), und alle vier Prüfungen stimmen.

## A2 – Uhr, wandernde Sonne, Himmel mit Wolken
**Sieht man:** den Tagesablauf von oben, noch ohne dunkle Nacht. Der Dunst hat immer die Farbe des Horizonts, der Rand der Welt bleibt unsichtbar.
**Bauen (B):** `scripts/world/daylight.gd` (neu, Knoten `Daylight`, angelegt in `world.gd._ready` nach `_apply_options`)
- `time` läuft von 0 bis 1 (`fposmod(time + delta / day_seconds, 1.0)` in `_process`). Das Esc-Menü hält die Uhr an, die Karte nicht.
- `static func at(times: Array, time: float) -> Dictionary`: die überblendete Zeile. `hold(time)`: Uhr stellen und anhalten (Bilder, Messungen, Tests).
- **Ein** `DirectionalLight3D` (`Sun`) für beide: Unter `night` 0,5 steht es in der Sonne, sonst im Mond. An beiden Wechseln ist die Stärke 0, man sieht keinen Sprung. Stärke mal `smoothstep(0°, 4°, Höhe)`; bei 0 unsichtbar schalten, das spart die Schatten.
- Richtung nur in Schritten von 0,1° (alle 0,4 s), sonst flimmern die Schattenkanten.
- `ambient_light_*` und `fog_light_color` gehen jedes Bild in `_environment` und, wenn die aktive Kamera eine eigene Umgebung hat (Karte, `own_haze`), auch in diese. Dunst-Schalter, Schatten-Stufen und Sichtweite bleiben, wie sie sind.
- Speichern: `world.gd` schreibt `"daytime": _daylight.time` und liest `float(saved.get("daytime", 0.0))`; `"daytime": TYPE_FLOAT` in `SaveGame.TYPES`. `VERSION` bleibt 1.
- `benchmark.gd` und `_start()` in `tools/schau/helfer.gd` rufen `hold(0.35)`: Messungen und alte Drehbücher bleiben vergleichbar.

**Himmel (B):** `assets/sky/sky.gdshader` ersetzt den `ProceduralSkyMaterial`. Alle Werte kommen von `Daylight`, auch die Verschiebung der Wolken (kein `TIME`).
- `up = clamp(EYEDIR.y, 0, 1)`. Farbe `mix(horizon, sky, 1 − pow(1 − clamp(up/0.75, 0, 1), 2.2))`, unter 1° genau `horizon`.
- Schein um die Sonne: `light · pow(max(dot(EYEDIR, sonne), 0), 8) · s · (1 − night) · smoothstep(0.02, 0.12, up)`, s = 0,40 unter 10° Sonnenhöhe, 0,14 ab 40°.
- Sonne: runde Scheibe, Radius 2,3°, #fff7db, hinter Wolken zu 80 % verdeckt, unter dem Horizont unsichtbar.
- Wolken: `uv = EYEDIR.xz / (up + 0.15) · 0.35 + drift`, lesen mit `textureLod`, Stufe `2.5 · (1 − smoothstep(0.1, 0.5, up))`. Deckung mal 0,92 mal `smoothstep(0.07, 0.24, up)`: Unter 4° gibt es keine, darum keine Streifen. Farbe `mix(cloud_shade, cloud, grün)`.

**Bild (G):** `tools/malen/himmel.py` malt `assets/sky/clouds.png`, 1024×1024, kachelt in beide Richtungen, rot = Deckung, grün = Licht (heller Rand, dunkle Unterseite). 6 bis 9 Haufenwolken in drei Größen mit weichen Fransen auf rund 30 % der Fläche, keine eckigen Klötzchen-Wolken. Verlustfrei, mit Verkleinerungen, ohne sRGB.
**Tests (B), `tests/test_daylight.gd`:** Tabelle beginnt bei 0, ist sortiert, jede Zeile hat alle Werte · die Mitte zwischen zwei Zeilen ist der Mittelwert, 0,99 blendet in den Morgen · bei `night` 0,5 ist `energy` 0 · ein Tag dauert 900 s · Speichern bei 0,6 und Laden ergibt 0,6 · ein alter Stand aus `tests/saves/` beginnt bei 0.
**Fertig, wenn:** `tools/schau/tageszeit.gd` (neu) macht je Zeile ein Bild aus Figur und Karte. Morgen, Mittag und Abend liegen paarweise mindestens 0,08 auseinander (mittlerer Farbabstand aller Bildpunkte, 0 bis 1; Vorschau 0,10 bis 0,13) und gefallen dem Kritiker. Genau am Horizont hebt sich der Rand der Welt höchstens 2 von 255 vom Himmel ab, unter 4° ist keine Wolke. Ein Bild mit halb Himmel braucht höchstens 10 % mehr Rechenzeit (Annahme 3 bis 5 %; `viewport_get_measured_render_time_gpu`, alt und neu im Wechsel).

## A3 – Unter der Erde dunkel, die Figur trägt Licht
**Sieht man:** Hinter dem Eingang wird es über 5 Blöcke dunkel. Die Figur hat einen warmen Schein von rund 8 Blöcken, er blendet in 0,6 s auf. Draußen ändert sich nichts.

| Wo | Was gilt |
|---|---|
| Offene Grube, Sprengtrichter | wie draußen, egal wie tief |
| Treppe und Stollen, auch im Hang | erster überdeckter Block voll hell, ab dem sechsten dunkel |
| Raum unter der Erde | rund um den Einstieg hell, 6 Blöcke weiter dunkel, ohne harte Kante |
| Unter Laub, unter Hausdächern, in von Hand gebauten Hütten | wie draußen, nur Schatten |

**Der Weg:** Das Spiel hat keine natürlichen Höhlen. Dunkel ist es also nur, wo jemand unter gewachsenem Boden gegraben hat. Ein kleines Bild von oben sagt dem Shader je Blocksäule Bescheid, wie in 4.6 bei den Dächern. Draußen kostet das je Bildpunkt genau einen Zugriff.
**Bauen (B):** `project.godot`, `[shader_globals]`: `sky_map` (sampler2D, leer), `sky_map_corner` (vec2, 0), `cave_light` (float, 1.0), `night_grey` (float, 0.0). So ist ohne Welt alles hell (Startbildschirm, Tests).
`assets/skylight.gdshaderinc` (neu), eingebunden mit vollem Pfad `res://assets/…` (die Karten-Fassung des Block-Shaders entsteht aus Text):
```glsl
// Wie viel Himmelslicht kommt hier an? 1 = draußen, cave_light = tief unter der Erde. Dieselbe Rechnung: SkyMap.openness
global uniform sampler2D sky_map; // je Blocksäule: rot = ab dieser Höhe freier Himmel, grün = Blöcke bis zur nächsten Öffnung, blau = deren Boden
global uniform vec2 sky_map_corner; // Blocksäule des ersten Bildpunkts
global uniform float cave_light;
global uniform float night_grey;

float skylight(vec3 spot) { // nicht „place“: So heißt im Block-Shader schon eine Variable, Godot bräche ab
	vec2 at = spot.xz - sky_map_corner;
	ivec2 column = ivec2(floor(at));
	ivec2 last = textureSize(sky_map, 0) - ivec2(2);
	if (column.x < 1 || column.y < 1 || column.x > last.x || column.y > last.y) { return 1.0; }
	vec4 here = texelFetch(sky_map, column, 0);
	if (spot.y >= here.r) { return 1.0; } // draußen bleibt es bei diesem einen Zugriff
	at -= 0.5; // von Mitte zu Mitte überblenden, sonst sähe man jede Säule als Stufe
	ivec2 from = ivec2(floor(at));
	vec2 part = at - floor(at);
	float way = mix(mix(texelFetch(sky_map, from, 0).g, texelFetch(sky_map, from + ivec2(1, 0), 0).g, part.x),
		mix(texelFetch(sky_map, from + ivec2(0, 1), 0).g, texelFetch(sky_map, from + ivec2(1, 1), 0).g, part.x), part.y);
	way += max(here.b - spot.y - way - 1.0, 0.0) * 3.0; // steiler als eine Treppe geht es nicht hinunter: Darunter ist Fels
	return mix(1.0, cave_light, clamp((way - 1.0) / 5.0, 0.0, 1.0));
}

vec3 by_night(vec3 color) { return mix(color, vec3(dot(color, vec3(0.2126, 0.7152, 0.0722))), night_grey); } // nachts sieht man weniger Farbe
```
- Blöcke: `AO` aus A1 mal `skylight(place + side * 0.5)`. Figuren (`figure.gdshader`): `AO = skylight(place)`, `place` = Ort in der Welt als neues Varying. In beiden zuletzt `ALBEDO = by_night(ALBEDO)`.
- Häuser, auch die Werkbank im Stollen: `assets/buildings/house.gdshader` (neu, rund 20 Zeilen, nach `site.gdshader`, aber nur von vorn sichtbar): Bild, Neigung, `dye`, `EMISSION` = Bild mal `glow`, dazu dieselben zwei Zeilen. `Models.show_site` gibt ihn fertigen Häusern statt des Werkstoffs aus der Datei (gemerkt wie in `_sites`; Glut: `glow` 1). `site.gdshader` bekommt die zwei Zeilen auch, dort ist `place` der Ort im Modell, der Ort in der Welt heißt anders. In `test_building.gd` hat ein fertiges Haus dann `dye` statt `albedo_color`.
- `world_access.gd`: neues Signal `changed(pos: Vector3i)`, gesendet in `_note_change`.
- `scripts/world/sky_map.gd` (neu, Knoten `SkyMap`, rund 100 Zeilen):
  - Merkt sich je **aufgegrabener** Säule die Höhe ihres Bodens. Aufgegraben = der oberste gewachsene Block (`generator.get_height`) fehlt. Den Boden findet `ground_y(x, z, oben, 64)`, Bäume zählen dort schon nicht.
  - Kacheln 16×16. Beim Laden alle aus `saved_sections`, jede erst, wenn `is_area_loaded` sie kennt. Danach meldet `changed` jede Änderung. Ändert sich ein Boden, werden die Kacheln im Umkreis von 6 Blöcken neu gerechnet.
  - Bild einer Kachel (`FORMAT_RGBAH`): rot = Boden (aufgegraben), sonst gewachsene Höhe + 1. Grün = Weg zur nächsten aufgegrabenen Säule, höchstens 6 (zwei Durchgänge hin und zurück, gerade Schritte 1, schräge 1,41). Blau = Boden jener Säule.
  - Ganzes Bild 256×256 Säulen um die aktive Kamera, rückt in Schritten von 32 (`blit_rect`). Wo niemand gegraben hat: rot −1000, grün 6. Höchstens eine Kachel und ein `ImageTexture.update` je Bild, die nächste zuerst.
  - `openness(place) -> float` rechnet dasselbe für einen Punkt (0 = tief unten, 1 = freier Himmel). `_exit_tree` stellt `cave_light` auf 1 und `night_grey` auf 0, sonst ist die Figur im Startbildschirm dunkel.
- `Daylight` setzt `cave_light = min(1, 0.055 / Leuchtdichte des Umgebungslichts)`. So ist der tiefe Stollen Tag und Nacht gleich dunkel (Mittag 0,17, Nacht 0,75).
- `dark = max(night, 1 − openness(Kopf))`, in 0,6 s nachgeführt. Lampe der Figur = `figure_light` mal `dark`: `OmniLight3D` unter `Head`, `omni_attenuation` 0,7, ohne Schatten, Platz `(0.3, 0.2, 0.3 + 0.4 · Kameraabstand)`. Hinter der Schulter steckt sie nie in der Wand, und die Hand wird höchstens so hell wie mittags.
- Waffen, Werkzeug und alles in der Hand (`Models.weapon`, `HeldItem`): gemeinsames 1×1-Bild als `ao_texture` (`ao_enabled`, `ao_light_affect` 0) mit dem Wert an der Kamera. Er gilt auch für die Waffen anderer Leute, das fällt nicht auf.
- Schatten „aus“: Sonnenstärke mal `openness` an der Kamera, sonst scheint sie durch den Fels.

**Tests (B), `tests/test_sky_map.gd`**, nachgestellte Welt, `cave_light` 0,17: Treppe der Leute (Stufen 1 bis 3 offen): Stufe 4 = 1,0, Stufe 6 = 0,67, ab Stufe 9 = 0,17 · Grube 5×5, 8 tief: Boden, Rand, Wand 1,0 · Gang aus ihr: 1. Block 1,0, 3. Block 0,67, ab dem 6. 0,17 · Gang 12 unter ihr 0,17 · Raum mit Einstieg 1×1: kein Sprung über 0,02 je 1/50 Block · ein Block obendrauf schließt die Säule wieder · ein Hüttendach ändert nichts · Speichern und Laden ergibt dasselbe Bild.
**Fertig, wenn:** Ende eines 16 Stufen tiefen Stollens, Lampe aus, gleiche Kamera wie heute: höchstens halb so hell (gerechnet 40 %). Eine Werkbank dort steht im selben Verhältnis zum Fels wie draußen im Schatten (± 10 %). Zweites Bild mit Lampe: Weg, Wände und Erz klar zu sehen. Mittagsbild draußen höchstens 1 % anders. Rechenzeit draußen höchstens 3 %, im Stollen höchstens 10 % mehr (Annahme). Eine Kachel höchstens 2 ms (Annahme, `Time.get_ticks_usec`), sonst nur eine halbe je Bild.
**Damit ist 4.1 fertig.** Der Besitzer bekommt Bilder von Morgen, Mittag, Abend, Stollen ohne und mit Licht.

## B – Die Nacht
**Sieht man:** Mond, Sterne, blaue Landschaft mit Mondschatten, in der Karte etwas heller. Der Regler wirkt sofort.
**Bauen (B):** die zwei Nacht-Zeilen in die Tabelle, dazu:
- Sterne: `zelle = floor(EYEDIR · 70)`, in 3,5 % der Zellen (fester Zufall) ein Punkt `clamp(1 − 3.2 · Abstand zur Zellenmitte, 0, 1)`, #dcebff, mal `smoothstep(0.5, 1.0, night) · smoothstep(0.08, 0.28, up)`, hinter Wolken weg. Mond: Scheibe, Radius 2,3°, Deckung `smoothstep(0.4, 0.9, night)`. Beide stehen still.
- `night_grey` = 0,55 · `night`. Ohne das wird die Nacht giftgrün statt blau (in der Vorschau ausprobiert).
- Belichtung (`tonemap_exposure`): Figur `lerp(1, Regler, dark)`, Karte `lerp(1, Regler · map_night, night)`. Kein dunkler Schleier.
- Regler: `"night_brightness": 1.0` bei `"display"` in `data/settings.json`, `{"from": 0.7, "to": 2.0}` in `Options.CHOICES`, Zeile in `settings_window.gd`. „Vorgabe wiederherstellen“ gilt dort schon. `_apply_options` gibt den Wert an `Daylight` und lässt es einmal rechnen, denn im Esc-Menü steht `_process` still.
- Rauch über den Häusern leuchtet von selbst und wäre nachts grellweiß: `albedo_color` des Werkstoffs in `smoke.tscn` mit `night` von Weiß nach #565e7a, beim Verlassen der Welt zurück.
- Lebensbalken, Rand und Dreieck des Gegners (4.4) sind unbeleuchtet und bleiben hell. Dafür ist nichts zu tun.

**Bild (G):** `assets/sky/moon.png`, 256×256, blasse Scheibe mit 5 bis 7 gemalten grauen Flecken, weicher Rand, kein Gesicht.
**Messwerte aus dem Fahrplan** für die Zeilen Abend, Nacht und Morgen, je aus Figur und Karte, ohne Oberfläche, Dorf mit Lichtern im Bild. `tageszeit.gd` druckt sie. Helligkeit L = 0,2126 R + 0,7152 G + 0,0722 B der Bildwerte (0 bis 1): ausgefressen = Anteil L über 0,98, unter 5 % · zugelaufen = Anteil L unter 0,03, unter 30 % · Abstand 5. bis 95. Hundertstel über 0,25.
Abstand in der Vorschau (Figur / Karte): Morgen 0,62 / 0,30, Abend 0,48 / 0,29, Nacht 0,29 / 0,31. Geeicht am heutigen Mittag liegt das echte Kartenbild 0,04 darunter, der Abend wird also knapp. Zu wenig: erst nur `energy` dieser Zeile ein Fünftel höher (Morgen 1,8, Abend 2,0, Nacht 0,6), dann nur `sun` (nachts `moon`) 4° höher; beides bringt je rund 0,02. Dämmerung und Frühlicht haben kein gerichtetes Licht und sind flacher: nur ansehen.
**Tests (B):** bei 0,86 steht das Licht im Mond und leuchtet · der Regler ändert die Belichtung nachts, mittags nicht · das Fenster passt in 960×540 (`test_screen.gd`).
**Fertig, wenn:** Abend, Nacht und Morgen bestehen die Messwerte und liegen paarweise mindestens 0,08 auseinander. Nacht mit ausgeschalteter Lampe: Der Weg 3 Blöcke vor den Füßen ist im Mittel mindestens 30 von 255 hell, ein Gegner in 3 Blöcken hebt sich um mindestens 25 % vom Boden ab. Karte bei Zoom 35: eigene Leute und Angreifer mindestens 1,3-mal heller oder dunkler als der Boden. Reicht es nicht: nur `map_night` von 1,35 auf 1,6.
Messweg: ein Bild mit und eins ohne die Leute, nur die Punkte, die sich um mehr als 0,03 ändern (Muster `_brightness` in `tools/schau/figuren.gd`; dort muss `MapView.clear_view` in Zeile 122 `own_haze` heißen, sonst startet das Drehbuch nicht).

## C – Licht in den Häusern
**Sieht man:** In der Dämmerung gehen in beiden Dörfern Laternen und Feuer an, zum Morgen wieder aus. Baustellen bleiben dunkel.
**Bauen (B):** `scripts/world/lights.gd` (neu): `static func create(light: Dictionary) -> OmniLight3D`, `omni_attenuation` 0,7, ohne Schatten, Gruppe „lights“. `Building` legt es an wie `"smoke"` (gleiche Maße), `world.gd` gibt ihm in der Gebäude-Schleife `smoothstep(0.15, 0.6, night)`, nur fertige Häuser leuchten.
Alle Lichter dürfen leuchten, es gibt keine eigene Obergrenze. Weit entfernte blendet Godot selbst aus: `"light_distance": 160` bei `"graphics"`, 80 bei „Niedrig“ (`distance_fade`, ab drei Vierteln davon).
In `data/buildings.json` je Haus: `"light": {"at": [0, 1.45, 1.6], "color": "#ffb870", "energy": 1.8, "range": 7.0}`

| Haus | Quelle | at (x, über dem Boden, z) | Farbe, Stärke, Reichweite |
|---|---|---|---|
| hut | neue Laterne an der Kreuzung der Eingangsstämme | 0, 1.45, 1.6 | #ffb870, 1.8, 7 |
| storehouse | neue Laterne unter dem vorderen Balken | −0.55, 1.4, 1.4 | #ffb870, 1.8, 7 |
| barracks, powder_mill | neue Laternen neben der Tür, bei der Mühle geschlossen | 0.9, 1.5, 1.7 und −0.6, 1.6, 1.7 | #ffb870, 1.8, 7 |
| study, smithy | Feuerschale, Esse (gibt es) | 1.13, 1.3, 1.16 und −0.95, 1.1, 0.5 | #ffb870, 1.8, 7 |
| smelter, bloomery | Ofenmaul (gibt es) | 0.1, 0.6, 1.3 und 0, 0.55, 1.2 | #ff9a50, 1.8, 7 |
| crystal_shrine, rune_table | Kristall, Zeichenring (gibt es) | 0, 1.4, 0 und 0, 1.25, 0 | #73dbff, 1.4, 7 und #66ccff, 1.0, 5 |

**Modelle (G):** vier kleine Laternen in `haeuser.py` (rund 0,22 × 0,32 Blöcke, dunkles Gestell, Scheiben aus dem Stoff `glow`, keine neuen Werkstoffe). Sitzt eine woanders besser, folgt `at` dem Modell.
**Tests (B):** jedes Haus außer der Werkbank hat `light` · fertig und Nacht = an, Tag oder Baustelle = aus · abgerissen = weg.
**Fertig, wenn:** Bilder beider Dörfer bei Nacht aus Figur und Karte: Jedes fertige Haus ist an seinem Licht zu erkennen.

## D – Die Fackel
**Sieht man:** Ein Holzpfosten mit Steinen am Fuß und einer Flamme, die sich bewegt. Man setzt sie wie jeden Block, ein Schlag nimmt sie zurück, man läuft hindurch.
**Daten:** ans **Ende** von `blocks.json`, darunter die Einträge für `items.json` und `recipes.json`:
```json
"torch": {"name": "Fackel", "age": 1, "hardness": 0.1, "required_tool": "none", "drop": {"item": "torch", "amount": 1}, "color": "#c98a3e", "sound": "wood",
	"model": "torch", "solid": false, "light": {"at": [0.5, 1.15, 0.5], "color": "#ffb870", "energy": 2.0, "range": 7.0}}
"torch": {"name": "Fackel", "stack_size": 64, "color": "#c98a3e", "icon": "items/torch", "places_block": "torch", "research_value": 0.0}
"torch": {"pattern": ["W", "S"], "key": {"W": "wood", "S": "stick"}, "result": {"item": "torch", "count": 3}, "requires_tech": "fire"}
```
Drei Fackeln kosten 1,17 Holz, ein Baum (4 bis 6 Holz) ergibt 10 bis 15. „Feuer“ (10 Holz, 3 Feuerstein) braucht man ohnehin für die Bronzezeit, meist vor der ersten Nacht.
**Bauen (B):**
- `block_library.gd`: Ein Block mit `"model"` wird ein `VoxelBlockyModelMesh` aus `assets/blocks/torch.glb` (Maße 0 bis 1, höchstens zwei Flächen). Keine Kollision (`set_mesh_collision_enabled`), Zielkasten 0,3 × 0,95 × 0,3, Ebene `PLANT_LAYER`: Klicks in der Karte gehen hindurch.
- `world_access.gd`: `is_solid` und `is_ground` sind bei `"solid": false` falsch (Liste nach Block-Nummer, die Frage kommt je Wegsuche tausendfach). Leute laufen hindurch und graben sie nicht weg.
- `block_interaction.gd`: Fackeln brauchen `is_ground` unter sich. Zeigt man auf eine Wand, rutscht sie bis zu 3 Blöcke hinunter an deren Fuß, sonst kommt der Hinweis. „Jemand steht im Weg“ gilt für sie nicht. In oder an eine Fackel setzt man keinen Block.
- `lights.gd` hört auf `changed`: Fackel gesetzt = Licht an, weg = Licht weg, Boden darunter weg = `remove` der Fackel (sie ist verloren). Fackeln leuchten immer, auch am Tag.
- `forest.gd` `_on_placed`: nur bei festem Block aufgeben, sonst wüchse neben jeder Fackel nie wieder ein Baum.
- Spielstand: `"lights": {Vector3i: "torch"}`, `TYPE_DICTIONARY` in `SaveGame.TYPES`, fehlt es: leer. In der Hand zeigt `HeldItem` das Modell, 0,3-mal so groß; `test_held_items.gd` nimmt Blöcke mit `"model"` aus.
- Hinweis am Abend über `_tell`, wenn `night` 0,1 überschreitet (der letzte Satz „Freie Leute …“ kommt erst mit E dazu).

**Bilder (G):** `assets/blocks/torch.glb` (Standfackel: Pfosten 0,12 dick und 0,7 hoch, drei Steine am Fuß, Flamme bis 0,95, unter 250 Dreiecke, UV der Flamme 0 unten bis 1 oben), `assets/blocks/flame.gdshader` (unbeleuchtet, gelb nach orange, schwingt mit `TIME`, je Fackel anders), `assets/items/torch.png` 256×256 nach `STIL_BILDER.md`.
**Tests (B), `tests/test_torch.gd`:** setzen, speichern, laden: Licht ist da · Stand ohne `lights` lädt · Boden weg = Fackel und Licht weg · Wegsuche geht durch die Fackel · Haus darüber gebaut = Licht weg · Rezept gesperrt ohne „Feuer“ · der Baum neben der Fackel wächst nach.
**40 Fackeln:** Alle leuchten, keine wirft Schatten. Bei 6 Blöcken Abstand treffen rund 4 Lichter jeden Bodenpunkt (π·7² durch 6²). `tools/messen/fackeln.gd` (neu): gleiches Nachtbild, 8×5 Fackeln, zehnmal abwechselnd ohne und mit, mittlere GPU-Zeit. Erwartet 5 bis 10 % (Annahme). Über 10 %: zuerst `range` von 7 auf 6 (27 % weniger Fläche), neu messen, erst dann `light_distance` von 160 auf 80.
**Fertig, wenn:** Tests grün, höchstens 10 % mehr Rechenzeit, Bild eines Wegs mit Fackeln bei Nacht aus Figur und Karte.

## E – Leute in der Nacht, neu messen
**Sieht man:** Freie Sammler arbeiten nachts nur in 24 Blöcken um ihr Lager. Wer nichts findet, bringt weg, was er trägt, und wartet dort. Befehle, Baustellen, Ausbildung, Soldaten und Angriffe laufen weiter. Für den Gegner gilt dieselbe Halbierung (auf Schwer 36 statt 72 Blöcke).
**Bauen (B):** `"night_reach": 0.5` in `data/work.json`. `Village.night_reach: float = 1.0`; `world.gd` stellt es bei allen Dörfern um, wenn `night` 0,5 kreuzt. In `villager.gd._find_target`: Umkreis der Bäume mal `night_reach`, nur wenn `_is_free()`. `tree_radius` nicht anfassen (die Leine des Anführers und Tests hängen daran). Steine und Erze liegen mit `search_radius` 24 schon nahe.
**Tests (B):** nachts wählt ein freier Sammler keinen Baum in 40 Blöcken, mit Befehl schon · Gegner-Dorf ebenso · nach dem Laden mitten in der Nacht gilt es sofort.
**Messen (B):** `tools/messen/dorf.gd` mit `MODUS=Normal RAID=tot LEICHT=1 HZ=30`, 90 Minuten, je Stufe drei Läufe mit `night_reach` 1.0 und drei mit 0.5. Verglichen wird der mittlere Lauf, denn gleiche Läufe schwanken um bis zu 8 Minuten.
Erwartet: rund 8 % weniger Holz über den Tag, also gut eine Minute Rückstand je Nacht, nach drei Nächten bis knapp vier. Kommt ein Zeitalter mehr als 3 Minuten später: nur `regrow_seconds` in `data/world.json` von 240 auf 220 (rund 8 % mehr Holz, für beide Seiten), neu messen.
**Fertig, wenn:** Jede Stufe: kein Zeitalter mehr als 3 Minuten später, Angriffe zur gleichen Zeit und höchstens ein Soldat anders. Ergebnis in `tools/messen/messwerte.txt`.

## Für alle Schritte
Vor „fertig“ `tools/pruefen.sh` GRÜN, Bilder in 1280×720 und 1920×1080, Unterlagen nachgezogen (`CLAUDE.md`, `GAME_DESIGN.md`, `TECHNIK.md`, Fahrplan). 200 Leute dürfen nicht messbar langsamer werden (`tools/messen/tempo.gd` vor und nach D, wegen `is_solid`).
**Bewusst nicht:** neues Addon · Wetter, Mondphasen · neue Töne (6.2) · Schatten von Lampen · Fackel an der Wand oder für den Gegner · Laterne als Block (7.4, braucht dann nur Daten) · schlafende Leute · andere Angriffe bei Nacht · Uhr in der Anzeige · Licht von Explosionen (4.5).
**Was schiefgehen kann**
- A2: Streifen auf flachem Boden bei tiefer Sonne: `shadow_normal_bias` von 2 auf 3. Alte Drehbücher machen Morgenbilder: Dort fehlt `hold(0.35)`.
- A3: Ein Gang weniger als 7 Blöcke unter einer offenen Grube bekommt einen schwachen Schein. Das ist hingenommen. Der Shader-Teil ist noch nicht übersetzt: Die Rechnung ist geprüft, die Aufrufe sind im Godot-Quelltext nachgelesen.
- B: Die Farben wirken auf echten Bildschirmen anders als hier: Werte nur in `daylight.json` ändern, nie im Code.
- C, D: Lampen haben keine Schatten und scheinen durch dünne Wände. Stört es, `range` senken. Über 512 Lichter im Bild lässt Godot welche weg.
- E: Die Läufe streuen stark. Nie eine Zahl nach einem einzigen Lauf ändern.
- Alle: Der Messrechner hat keine Grafikkarte. Dort gelten nur Vergleiche, echte Zahlen liefert die Leistungs-Probe beim Besitzer.

## Entschieden (was, warum, zurückdrehen)
- **Seitenhelligkeit in AO:** Nur so behalten Sonne und Lampen ihre Kanten. Zurück: eine Zeile im Block-Shader.
- **Dunkel über ein Bild von oben:** Es entscheidet je Bildpunkt, gilt für Blöcke und Figuren und kostet draußen einen Zugriff. Verworfen: ganzes Bild abdunkeln (auch der Ausgang würde dunkel), Rundum-Beleuchtung der Engine (zu teuer), Licht je Block ausrechnen (Arbeit bei jedem Spatenstich). Zurück: `cave_light` in `daylight.json` auf 1.
- **Häuser bekommen einen eigenen kleinen Shader:** Sonst leuchtet eine Werkbank im Stollen taghell heraus. Zurück: `show_site` nimmt wieder den Werkstoff aus der Datei.
- **Offene Gruben und Hütten sind draußen:** „Unter der Erde“ heißt unter gewachsenem Boden, so überrascht es niemanden.
- **Ohne Sonne sind 3:41 von 15 Minuten, ganz dunkel davon 2:15:** Das ist das gewünschte Viertel, und niemand sieht lange wenig. Zurück: Spalte `at`.
- **Blaues Mondlicht statt Schleier:** So bleiben Formen lesbar. Heller oder dunkler: `energy` und `ambient_energy` der Nacht-Zeilen.
- **Karte nachts 1,35-mal heller, Regler bis 200 %:** In der Karte muss man führen können, schlechte Bildschirme brauchen mehr. Zurück: `map_night` auf 1.
- **Mond steht still:** Er ist nur gut drei Minuten da, und ruhige Schatten sehen besser aus. Zurück: `moon` als Spalte in die Tabelle.
- **Fackel ist ein Block:** Setzen, Abbauen, Speichern und Rucksack gibt es dafür schon. Zurück: Rezept löschen, der Block bleibt (alte Stände).
- **Fackel ab „Feuer“, 3 Stück aus Holz über Stock:** Die Forschung bekommt einen Nutzen, den man sieht. Zurück: `requires_tech` löschen.
- **Nur Sonne und Mond werfen Schatten:** Jede Lampe mit Schatten zeichnet die Umgebung bis zu sechsmal neu.
- **Der Gegner stellt keine Fackeln auf:** Holz ist sein Engpass, seine Häuser leuchten wie deine.
- **Leute bleiben nachts nahe, statt zu schlafen:** Ganz aufhören kostete rund 11 % Holz, und das Dorf wirkte tot. Zurück: `night_reach` auf 1.
- **Uhrzeit als eigener Wert im Spielstand:** Aus der Spielzeit gerechnet, begänne ein alter Stand mitten in der Nacht.

**Für „Ideen“:** In der Hütte bis zum Morgen schlafen. · Eine Fackel in der Hand leuchtet weiter als die Lampe. · Der Gegner greift lieber nachts an.
