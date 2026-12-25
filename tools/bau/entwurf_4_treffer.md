# Bauauftrag 4.5: Treffer, Abbau und Einsturz sieht man

Für Bauer (**B**) und Grafiker (**G**). Grundlage: 588cf89. Schritte **A, B, C, D**, nach jedem startet das Spiel und sieht fertig aus.
So soll es aussehen: `tools/bau/entwurf_4_treffer_skizze.jpg`. Aussehen und Zeiten sind im Prototyp erprobt (echte Modelle, echtes Licht), die Rechenzeit im Kampf ist gerechnet. „Annahme“ heißt: im Spiel messen, der Messweg steht dabei.

## Ziel
Jeder Schlag kommt an: Der Spieler sieht in dem Augenblick, in dem er trifft, dass er getroffen hat, und jeder Sieg und jeder Einsturz hat seinen Moment.
Er soll sich beim Abbauen fleißig, im Kampf stark und bei der Explosion mächtig fühlen. Nie darf es ihm die Sicht nehmen.

## Heute (nachgesehen)
- Treffer an Leuten und Häusern: Ton und Lebensbalken, sonst nichts. Besiegte und Häuser sind im selben Bild weg (`queue_free`).
- Abbau: nur der Ladekreis. Block weg: nur ein Ton. Explosion: ein gelber Klumpen (`smoke.glb`), der grau wird, ohne Licht. Pfeile verschwinden dort, wo sie ankommen.
- Töne gibt es für alles hier. **Es kommt kein neuer Ton dazu und kein neuer Text.**

## So läuft es ab
| Moment | Die ersten 60 ms | Danach | Vorbei nach | Teilchen |
|---|---|---|---|---|
| **Treffer** an Leuten, Gegnern, Anführern, eigener Figur (von außen) | ganze Gestalt sofort warmweiß (#fff0d1, 55 % deckend), sie kippt 12° vom Angreifer weg | Weiß weg nach 0,10 s, wieder aufrecht nach 0,18 s | 0,18 s | keine |
| **Tod** (alle, auch Anführer) | der letzte Treffer blitzt wie jeder, sie reißt die Arme hoch | kippt nach hinten, liegt nach 0,48 s, verblasst von 1,8 bis 2,4 s, die Waffe mit ihr | 2,4 s | keine |
| **Eigene Figur getroffen** (Ich- und Schulter-Sicht) | Bildrand sofort dunkelrot (#8c1f1a, ganz außen 55 % deckend, innere 70 % frei) | bleibt 0,2 s, klingt in 0,4 s ab. Neue Treffer halten ihn, er blinkt nicht | 0,6 s | keine |
| **Eigene Figur besiegt** | Bild schwarz, sie steht schon am Lager | öffnet sich weich | 0,9 s | keine |
| **Schlag auf einen Block**, passendes Werkzeug | 4 Splitter fliegen dem Schläger entgegen, Risse wachsen mit dem Fortschritt | fallen, bleiben kurz liegen, schrumpfen | 0,8 s | 4 |
| … mit der Hand oder falschem Werkzeug | dasselbe mit 2 Splittern | | 0,8 s | 2 |
| … durch Leute | 2 Splitter, keine Risse | | 0,8 s | 2 |
| **Block weg** (Figur, Leute, Krater) | 12 Splitter fliegen auseinander, 2 kleine Staubwolken | fallen auf den Boden darunter | 1,0 s | 12 + 2 |
| **Haus getroffen** | 3 Holzsplitter, 1 Staubwolke an der Stelle, die dem Angreifer am nächsten ist | | 0,8 s | 3 + 1 |
| **Haus stürzt ein** (auch Baustelle) | Ruck, Staub schießt ringsum am Fuß heraus | neigt sich um 7° und versinkt in 0,7 s in seinem Staub, Bretter fliegen | 2,2 s | 24 + 24 |
| **Explosion** | heller, fast weißer Ball, nach 30 ms so breit wie die halbe, nach 100 ms wie die ganze Schadensweite, dazu Licht | ab 0,15 s orange, ab 0,6 s dunkler Rauch, der steigt und verweht; Funken | 2,4 s | 16 + 17 |
| **Rakete, Feuerkugel fliegt** | – | alle 2 Blöcke eine kleine Rauchwolke | 0,5 s | 1 |
| **Pfeil oder Speer daneben** | steckt im Block oder im Boden | | 6 s | – |

**Ein Besiegter ist ab dem Treffer nur noch ein Bild.** Die Einheit verschwindet wie heute sofort, nur ihre sichtbare Gestalt bleibt zurück: Sie ist kein Ziel, versperrt keinen Weg, zählt nicht zur Bevölkerung, steht nicht im Spielstand, trägt keinen Lebensbalken.
**Fähigkeiten** erben das: Feuerkugel, Feuerbrocken und Sprengladung bekommen die neue Explosion in ihrer Farbe (`"color"`), Wirbel und Pfeilregen lassen Getroffene zucken, die Pfeile des Regens stecken im Boden. Ringe, Heilung und Segen wirken stark genug und bleiben.

**Was in der Karte und in der Ferne wegfällt** (gemessen ab der Kamera, die gerade zeichnet)
| | bis 24 Blöcke | bis 96 Blöcke | Karte (Kamera 10 bis 80 Blöcke weit weg) |
|---|---|---|---|
| Splitter, Block weg | ja | nein (unter 3 Bildpunkte) | erst ganz nah |
| Haus getroffen, Einsturz, Explosion, Rauchspur | ja | ja | ja |
| Aufblitzen, Zucken, Umfallen | ja | ja | ja: So sieht man von oben, wo gekämpft wird |
| Bildrand, schwarzes Bild, Risse | nur aus der Figur | – | nein |

## Zahlen
**Feste Obergrenzen, für beide Völker zusammen:** 384 Splitter, 192 Wolken, 24 Liegende, 32 steckende Pfeile, 1 Licht. Ist ein Vorrat voll, ersetzt das Neueste das Älteste. Je Bild höchstens 4 „Block weg“ (ein Krater nimmt bis zu 65 Blöcke).
**Reicht das?** Schlacht mit 50, jeder Schlag sitzt (Schaden je Sekunde gegen Leben aus `units.json`): 4 bis 6 Besiegte je Sekunde mit Keule, Speer, Schwert oder Bogen, 12 mit allen Waffen gemischt, 18 nur mit Maschinengewehren. Mit 24 Liegenden bleibt jeder dann 2,4 s, 2 s und 1,3 s zu sehen, also immer länger als die verlangte Sekunde. Danebengeschossene Pfeile rund 4 je Sekunde · 6 s = 24. Eine Explosion hält 17 Wolken 2,4 s, ein Haussturz 24: acht Explosionen und zwei Häuser zugleich passen hinein (mit 128 fraß im Prototyp der fünfte Haussturz die Explosionen weg). Zehn Leute und die Figur beim Abbau: 10 · 3,3 Schläge · 2 · 0,8 s = 53 Splitter.
**Nie gefährlich für lichtempfindliche Menschen:** Eine Figur blitzt höchstens alle 0,35 s (2,9-mal je Sekunde, die Grenze ist 3), ebenso alle Explosionen zusammen mit Ball und Licht. Eine Explosion dazwischen zeigt nur Feuer, Rauch und Funken. Der Bildrand ist dunkelrot, nicht grellrot, und blinkt nicht. Ein gleichmäßiger Kampf in der Karte hellt unter 1 % des Bildes auf.
**Rechenzeit, gerechnet je Bild im Kampf mit 50 (Kosten heute rund 6 ms, erlaubt also 0,6 ms):**
Zucken 50 · 2 µs = 0,10 ms · Aufblitzen höchstens 143 je Sekunde · 30 µs = 0,07 ms · Umfallende rund 4 zugleich (bei 8 Besiegten je Sekunde) · 40 µs = 0,16 ms · Liegende und Pfeile nachsehen 56 · 0,5 µs = 0,03 ms · Teilchen anlegen unter 0,01 ms (gemessen: Explosion 101 µs, Block weg 26 µs, Schlag 6 µs). Zusammen **0,37 ms = 6 %** (Annahme, siehe „Messen“). Vorsichtig gerechnet: Einzeln und ohne Bild gemessen kosten Drehen 0,4, Blitz an oder aus 4, eine Bewegung weiterrücken höchstens 8 und das Umhängen 15 µs. Oben steht das Vier- bis Fünffache, als Reserve für das Weitergeben an die Grafik: Das war in der Messung nicht enthalten.

## Der Weg
**Ein Knoten `Effects` macht alles Sichtbare**, so wie `Sounds` alles Hörbare. Das Spiel ruft nur `Effects.burst(…)` und weiß sonst nichts davon. Ohne Welt (Startbildschirm, Tests) tun die Aufrufe nichts.
Splitter und Wolken sind je **ein** Vorrat für das ganze Spiel (`MultiMesh`): Das Programm schreibt je Teilchen einmal Ort, Tempo und Startzeit hinein, den Flug rechnet die Grafikkarte. Darum kosten fliegende Teilchen den Prozessor nichts, es entstehen keine neuen Knoten, und die Obergrenze kann niemand überschreiten.
Verworfen: *Ein Teilchen-Knoten je Treffer* wie beim Schornstein (bei gut 60 Treffern je Sekunde ständig neue Knoten, keine gemeinsame Grenze). *Nur Bewegungen ohne Teilchen* (billig, aber Abbau, Einsturz und Explosion blieben leer).
**Bild und Ton gehören zusammen:** Ein Schlag wirft genau dann Splitter, wenn sein Ton gespielt wurde. So kommen Takt, Hörweite und die Grenze gleichzeitiger Schläge ohne eigene Rechnung mit. Dafür melden `Sounds.at` und `Sounds._play` zurück, ob der Ton kam (`-> bool`, jedes frühe `return` wird `return false`). Lautstärke 0 ändert daran nichts.

## A – Getroffene zucken, Besiegte fallen um
**Sieht man:** Kämpfe haben Wucht. Jeder Treffer blitzt, jeder Besiegte fällt.
**Bauen (B):**
- `scripts/world/effects.gd` (neu): `class_name Effects extends Node3D`, `static var _node: Effects`, gesetzt in `_enter_tree`, geleert in `_exit_tree`. `world.gd` legt ihn gleich nach `_world_access` an (`setup(_world_access)`). `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF` (nötig, siehe „Was schiefgehen kann“). Er pausiert mit dem Spiel.
- `static func hit(figure: Figure, attacker: Node3D)`: ruft `figure.strike(Ort des Angreifers)`, ohne gültigen Angreifer den Ort einen Block vor der Figur.
- `static func fall(figure: Figure)`: hängt die Gestalt mit `reparent` hierher um, `figure.play("die")` mit `speed_scale` 0,7. Ist die Bewegung zu Ende, `set_process(false)`. Ab 1,8 s `transparency` aller Teile von 0 auf 1 in 0,6 s (geht mit unserem Shader, erprobt) und `cast_shadow` aus, dann löschen. Liegt unter ihr kein Block mehr (`_world.is_solid`), fällt sie mit 16 Blöcken je s². Liste höchstens 24, die älteste geht zuerst.
- `figure.gd`, `strike(from: Vector3)`: Achse `Vector3.UP.cross(weg vom Angreifer)`; `_process` dreht das Modell (Kind 0, die Bewegungen drehen nur Knoten darunter) **vor** der Zeile `if _due < _pause` um `deg_to_rad(12) · max(0, 1 − t/0,18)²`. Weiß: **ein** gemeinsamer Werkstoff für alle (`static`, unbeleuchtet, `Color(1.0, 0.94, 0.82, 0.55)`), über das vorhandene `_cover`, 0,10 s lang, frühestens 0,35 s nach dem letzten. Er wird nur aufgelegt, nie verändert: So blitzt allein diese Figur. `glow` merkt sich seinen Werkstoff in `_glow`: Nach dem Blitz kommt er wieder (`_cover(_glow)`), sonst verlöre ein Gefrorener sein Blau.
- `villager.gd`, `take_damage`: nach `Combat.show_health` `Effects.hit(_figure, attacker)`. Vor `queue_free()`: `Effects.fall(_figure)` und `_figure = null` (alle Stellen fragen schon nach `null`). Sonst ändert sich dort nichts, damit bleibt jede Regel („zählt sofort nicht mehr“) wie heute.
- `scripts/player/hurt_edge.gd` (neu, rund 35 Zeilen): `class_name HurtEdge extends CanvasLayer`, `layer = 0` (über der Welt, unter der Anzeige). `TextureRect` über das ganze Bild (gestreckt) mit `GradientTexture2D` (`FILL_RADIAL` von (0,5; 0,5) nach (1,0; 0,5), bis 0,70 frei, bei 1,0 `#8c1f1a` mit 55 %) und darunter ein schwarzes `ColorRect`, beide `MOUSE_FILTER_IGNORE`. `strike()`: `_left = 0.6`, Deckung `min(1, _left / 0.4)`. `wake()`: schwarz, in 0,9 s weich auf 0. In der Karte unsichtbar.
- `player.gd`, `take_damage`: überlebt sie den Treffer, `Effects.hit(_figure, attacker)` und `_hurt.strike()`; sonst in `_die` nach `_put_at` nur `_hurt.wake()` (sie steht dann schon mit vollem Leben am Lager, dort darf nichts blitzen). Die eigene Figur hinterlässt keinen Liegenden.

## B – Risse, Splitter, Staub beim Abbauen
**Sieht man:** Der Block bricht unter den Schlägen auf und zerspringt. In der Nähe fliegen auch bei den Leuten Späne.
**Bilder (G):** `assets/effects/cracks.png`, 256×256, grau, **ohne** sRGB, verlustfrei, mit Verkleinerungen. Die Helligkeit sagt, ab welchem Fortschritt ein Punkt ein Riss ist (0 = sofort, 1 = nie). Der Malcode liegt fertig vor: `tools/bau/entwurf_4_risse.py.txt` wird `tools/malen/risse.py` (Aufruf mit dem Zielnamen). Bedeckt bei Fortschritt 0,15 / 0,35 / 0,55 / 0,75 / 0,95: 0,3 / 1,8 / 4,5 / 8,0 / 11,9 %. G darf es feiner malen, wenn diese Treppe ± 2 bleibt.
**Bauen (B):**
- Die drei Shader (unten) nach `assets/effects/`, die beiden Vorräte in `Effects` (je ein `MultiMeshInstance3D`, Farbe und eigene Werte an, `custom_aabb` 20 000 Blöcke weit, `cast_shadow` aus, anfangs Startzeit −1000). Sie sind immer sichtbar: Leer kosten sie nichts, und ihre Shader sind schon hinter dem Ladebild fertig.
- `static func chips(box: AABB, from: Vector3, color: Color, many: int)`, `static func burst(cell: Vector3i, color: Color)`. Beide nur bis 24 Blöcke von `get_viewport().get_camera_3d()`, `burst` höchstens viermal je Bild. Wie tief ein Splitter fällt: höchstens 6 Blöcke nach unten `is_solid` fragen, einmal je Aufruf.
- `block_interaction.gd`, `_mine_step`: `if Sounds.at(…hit…): Effects.chips(Kasten des Blocks, _head.global_position, Blockfarbe, 4 if fits else 2)`. Risse: ein Würfel 1,004 mit `cracks.gdshader` als Kind von `_cursor` in dessen Mitte; `_set_progress` setzt `progress` und `visible = value > 0`. Bei Blöcken mit `"model"` (Fackel) bleibt er aus. Fürs Bauen an einer Baustelle ist `_cursor` schon heute unsichtbar.
- `villager.gd`, `_mine`: dieselbe Zeile mit `global_position + Vector3.UP` und 2 Splittern.
- `world.gd`, Signal `removed`: nach dem Ton `Effects.burst(pos, Blockfarbe)`. Damit gilt es für Figur, Leute und Krater.
- `data/blocks.json`, `"color"` an die gemalten Bilder angleichen (bisher nur Ersatz für ein fehlendes Bild, also ohne Nebenwirkung): `stone` #938e88, `dirt` #855e46, `grass` #728745, `log` #765641, `clay` #d6ae81. Erze, Flint und Laub bleiben: Ihre kräftige Farbe verrät, was man gerade abbaut.

## C – Explosion, Rauchspur, steckende Pfeile
**Sieht man:** Feuer, Licht, Rauch und Funken in der Größe des Schadens. Danebengeschossenes steckt.
**Bauen (B):**
- `Effects.blast(at: Vector3, radius: float, color: Color)`. Licht: ein `OmniLight3D` ohne Schatten, Reichweite 3 · radius, Stärke 3, in 0,25 s auf 0, Farbe der Explosion zu 30 % mit Weiß gemischt.
- `explosion.gd`: am Ende `Effects.blast(at, radius, Color.html(explosion.get("color", "#ff8a2a")))`. `_show`, `SECONDS` und der Parameter `root` entfallen, `extends RefCounted`. Die Kraterblöcke vorher mischen (`shuffle`), sonst fliegen nur Splitter aus einer Ecke. Eigene Bodensplitter gibt es nicht: Ohne Krater bleibt der Boden heil, mit Krater werfen ihn die Blöcke selbst.
- `assets/weapons/smoke.glb` samt `.import` löschen.
- `arrow.gd`: Geschosse mit `"explosion"` rufen alle 2 Blöcke `Effects.trail(global_position)`. In `_land` nach dem Ton, nur mit `"lands"`: `Effects.stick(self, _world)`.
- `Effects.stick`: Liegt 0,25 Blöcke vor der Spitze ein fester Block, bleibt das Geschoss so. Sonst (Einheiten zielen auf die Körpermitte) kommt es einen halben Block weiter in den Boden, 40° geneigt; ohne Boden in 3 Blöcken Tiefe (`ground_y`) verschwindet es wie heute. Nur sein Aussehen (Kind 0) wird umgehängt, das Geschoss selbst endet wie heute. Es verschwindet nach 6 s oder sobald sein Block weg ist.
- `arrow_rain.gd`: die Welt als letzten Wert an `Arrow.create` geben. `data/units.json`, `archer`, `"ranged"`: `"model": "arrow"` (heute ein weißer Stab).

## D – Häuser: Treffer und Einsturz (nach 3.3 „Reparieren, Abreißen, Drehen“)
**Sieht man:** Ein Angriff auf ein Haus splittert, und wenn es fällt, sinkt es in seinen eigenen Staub.
**Bauen (B):** `building.gd`, `take_damage`: Kommt der Ton `hit_building`, dann `Effects.knock(get_aim_aabb(), attacker.global_position + Vector3.UP)` (3 Splitter #b3865a, 1 Wolke; ohne Angreifer nichts). Bei 0 Leben vor `queue_free()`: `Effects.collapse(_model, get_aim_aabb())`. Dieselbe Zeile in `demolish()` aus 3.3.
`Effects.collapse(model: Node3D, box: AABB)` hängt das Modell um (null: nur Staub) und bewegt es mit einem Tween: Höhe um `box.size.y + 0.3` nach unten, 5° und −7° geneigt, 0,7 s, langsam anfangend (`TRANS_QUAD`, `EASE_IN`). Dann löschen. Rauch, Licht und Balken gehen mit dem Haus sofort weg. Platz, Bevölkerung und Weg sind wie heute sofort frei.

## Shader und Würfe (erprobt)
`Effects._throw(kind, at, speed, size, life, last, color, delay = 0.0)` schreibt ein Teilchen. Maße der Fläche: x = `size`, y = `life`, z = `last` (Splitter: so viele Blöcke tiefer bleibt er liegen, Wolke: Deckkraft), Ort = `at`. Eigene Werte: Tempo und Startzeit `_now + delay`. Farbe mit `srgb_to_linear()`, Alpha = Glut (0 Splitter und Staub, 1 Feuer und Funken, 2 der helle Ball). `_now` läuft in `_process` mit `delta` und geht als `now` in beide Shader.

`assets/effects/splinter.gdshader`
```glsl
shader_type spatial;
render_mode skip_vertex_transform, shadows_disabled;
// Splitter: Den ganzen Flug rechnet die Grafikkarte, das Programm sagt nur, wo, wohin und wann er losfliegt (Effects._throw).
#include "res://assets/skylight.gdshaderinc"
const float GRAVITY = 16.0;
uniform float now; // Uhr der Effekte, steht im Esc-Menü
varying vec3 place;

void vertex() {
	float age = now - INSTANCE_CUSTOM.w;
	float life = MODEL_MATRIX[1].y;
	float up = INSTANCE_CUSTOM.y;
	float air = clamp(age, 0.0, (up + sqrt(up * up + 2.0 * GRAVITY * MODEL_MATRIX[2].z)) / GRAVITY); // danach liegt er
	float size = MODEL_MATRIX[0].x * (age < 0.0 ? 0.0 : 1.0 - smoothstep(0.7 * life, life, age));
	vec2 turn = air * vec2(9.0, 7.0) + vec2(float(INSTANCE_ID % 7), float(INSTANCE_ID % 5));
	mat3 spin = mat3(vec3(cos(turn.x), 0.0, -sin(turn.x)), vec3(0.0, 1.0, 0.0), vec3(sin(turn.x), 0.0, cos(turn.x)))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(turn.y), sin(turn.y)), vec3(0.0, -sin(turn.y), cos(turn.y)));
	place = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * air - vec3(0.0, 0.5 * GRAVITY * air * air, 0.0) + spin * VERTEX * size;
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(spin * NORMAL, 0.0)).xyz;
}

void fragment() {
	ALBEDO = by_night(COLOR.rgb);
	EMISSION = COLOR.rgb * COLOR.a * 2.0; // Funken glühen
	AO = skylight(place);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
```
`assets/effects/puff.gdshader` (`picture` = das vorhandene `smoke.png`, vier gemalte Ballen)
```glsl
shader_type spatial;
render_mode skip_vertex_transform, shadows_disabled, depth_draw_never, cull_disabled;
// Staub, Rauch und Feuer: eine gemalte Wolke, die aufgeht, langsamer wird und verschwindet.
// COLOR.a: 0 = Staub, 1 = Feuer, das zu Rauch wird, 2 = heller Ball, der bis zuletzt glüht.
#include "res://assets/skylight.gdshaderinc"
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform float now;
varying vec3 place;
varying flat float age; // 0 = gerade entstanden, 1 = weg
varying flat float cover;

void vertex() {
	float seconds = now - INSTANCE_CUSTOM.w;
	age = clamp(seconds / MODEL_MATRIX[1].y, 0.0, 1.0);
	cover = seconds < 0.0 ? 0.0 : MODEL_MATRIX[2].z * (1.0 - age * age);
	float size = seconds < 0.0 || age >= 1.0 ? 0.0 : MODEL_MATRIX[0].x * mix(0.45, 1.0, sqrt(age));
	float turn = float(INSTANCE_ID) * 2.4;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	place = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * (1.0 - exp(-4.0 * max(seconds, 0.0))) / 4.0 + vec3(0.0, 0.35 * max(seconds, 0.0), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz + vec3(corner, 0.0);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; // hell wie der Boden, egal von wo man schaut
	UV = (UV + vec2(float(INSTANCE_ID % 2), float(INSTANCE_ID / 2 % 2))) / 2.0;
}

void fragment() {
	vec4 paint = texture(picture, UV);
	paint.rgb *= 2.2; // das Bild ist im Mittel 0,45 hell: So hat die Wolke genau die verlangte Farbe
	float heat = COLOR.a > 1.5 ? 1.0 : COLOR.a * (1.0 - smoothstep(0.12, 0.55, age));
	ALBEDO = by_night(mix(paint.rgb * mix(COLOR.rgb, vec3(0.11, 0.10, 0.095), min(COLOR.a, 1.0)), vec3(0.0), heat));
	EMISSION = paint.rgb * mix(COLOR.rgb, vec3(1.0, 0.80, 0.42), COLOR.a > 1.5 ? 0.6 : 1.0 - smoothstep(0.0, 0.3, age)) * heat * 1.3;
	ALPHA = paint.a * cover * smoothstep(0.4, 1.6, -VERTEX.z); // dicht vor der Kamera durchsichtig: nie blind im Rauch
	AO = skylight(place);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
```
`assets/effects/cracks.gdshader`
```glsl
shader_type spatial;
render_mode unshaded, shadows_disabled;
// Risse auf dem Block, den die Figur abbaut. Die Helligkeit im Bild sagt, ab welchem Fortschritt ein Punkt ein Riss ist.
uniform sampler2D picture : filter_linear_mipmap;
uniform float progress;
varying vec3 spot;
varying vec3 side;

void vertex() {
	spot = VERTEX + 0.5;
	side = abs(NORMAL);
}

void fragment() {
	vec2 at = side.x > 0.5 ? spot.zy : side.y > 0.5 ? spot.xz : spot.xy;
	ALBEDO = vec3(0.02, 0.016, 0.018);
	ALPHA = 0.8 * smoothstep(0.0, 0.05, progress - texture(picture, vec2(at.x, 1.0 - at.y)).r);
}
```
| Aufruf | Teilchen | Ort | Tempo, Blöcke je s | Größe | Leben s | Farbe, `last` |
|---|---|---|---|---|---|---|
| `chips` | n Splitter | nächster Punkt des Kastens, 0,12 gestreut | 1,2–2,4 zum Schläger, 1,0 beliebig, 0,8–2,0 hoch | 0,05–0,09 | 0,8 | Block ± 14 % Helligkeit |
| `burst` | 12 Splitter | im Block verteilt (0,8 der Kante) | 2,0–4,5 · Abstand zur Mitte nach außen, 1,0–2,6 hoch | 0,08–0,17 | 1,0 | Block ± 14 % |
| | 2 Wolken | Mitte ± 0,2 | 0,8 beliebig | 1,3 | 0,6 | 60 % Block + 40 % #d8cdb8, 0,5 |
| `blast` (r = `radius`) | 1 Wolke, der Ball | Mitte + 0,4 hoch | 0 | 2,2 r | 0,12 | #ffebb8, Glut 2, 1,0 |
| | 10 Wolken, Feuer | obere Halbkugel, 0,15 r | 1,6–2,8 r nach außen | 0,75–1,05 r | 0,8–1,2 | Farbe, Glut 1, 0,95 |
| | 6 Wolken, Rauch, 0,1–0,3 s später | ± 0,4 r, 0,6 hoch | 1,5–3,5 hoch, 0,6 beliebig | 1,0–1,35 r | 1,5–2,1 | #7d756f, 0,65 |
| | 16 Splitter, Funken | Mitte | 7–12 beliebig, 3 hoch | 0,05–0,10 | 0,35–0,6 | #ffc759, Glut 1 |
| `trail` | 1 Wolke | am Geschoss | 0,2 beliebig | 0,5 | 0,5 | #9a938c, 0,5 |
| `knock` | 3 Splitter wie `chips`, 1 Wolke | nächster Punkt des Hauses | wie `chips`; Wolke 0,5 | 1,0 | 0,6 | #b3865a; #b9aa92, 0,6 |
| `collapse` (w = 0,75 · Breite, 2 bis 5) | 16 Wolken, bis 0,25 s später | am Fuß ringsum | 1,5–3,5 nach außen | 0,8–1,2 w | 1,2–1,9 | #b9aa92 ± 8 %, 0,9 |
| | 8 Wolken, 0,05–0,4 s später | mitten im Haus | 0,6 beliebig | 0,8–1,2 w | 1,0–1,6 | #b9aa92 ± 8 %, 0,85 |
| | 24 Splitter | im Haus verteilt | 1,5–4 nach außen, 1–3 hoch | 0,10–0,24 | 1,3 | #b3865a ± 25 % |

Das Muster, mit dem die Bilder entstanden sind: `tools/bau/entwurf_4_effects.gd.txt`. Es rechnet alle Würfe außer `trail` und `knock` schon genau so. Im Spiel fehlen noch: der Knoten aus Schritt A, Reichweite und Grenze je Bild, die 0,35 s zwischen zwei Blitzen, das Licht und die Tiefe des Bodens.

## Wer wann baut
| Schritt | Dateien | Wartet auf |
|---|---|---|
| A | `effects.gd`, `hurt_edge.gd` (neu); `figure.gd`, `villager.gd`, `player.gd` (nur `take_damage`, `_die`), `world.gd` | nichts. Mit den Soldaten-Gruppen (3.x) nur zwei Zeilen Berührung in `villager.gd` |
| B | drei Shader, `effects.gd`; `block_interaction.gd`, `villager.gd` (eine Zeile), `world.gd` (eine Zeile), `sounds.gd`, `blocks.json` (fünf Farben) | `cracks.png` von G (das Muster reicht zum Anfangen). Fackel und Nacht ändern in `blocks.json` andere Zeilen |
| C | `explosion.gd`, `arrow.gd`, `arrow_rain.gd`, `abilities.gd` (ein Aufruf), `units.json` | B (die Vorräte) |
| D | `building.gd` (drei Zeilen) | 3.3, weil Drehen und Abreißen dieselbe Datei umbauen, und auf die Hauslichter aus 4.2 |
G malt `cracks.png` und sieht die Farben von Staub und Feuer bei Tag, Abend und Nacht an. Sonst braucht 4.5 keine Bilder. An `scripts/ui/`, der Karte und dem Block-Shader ändert dieser Auftrag nichts.

## Tests (B)
**Neu, `tests/test_effects.gd`** (ein `Effects`-Knoten mit einer Welt-Attrappe wie in `test_arrow.gd`, Zeit über `_process(delta)`):
- *Besiegt heißt sofort weg:* Nach dem tödlichen Treffer, noch im selben Bild: nicht in `village.units`, `Combat.is_alive` falsch, nicht in `Combat.targets_of`, ein Platz mehr frei. Die Gestalt hängt unter `Effects` und enthält keinen `CollisionObject3D`. Nach 1,0 s voll zu sehen (`transparency` 0), nach 2,5 s weg. Dasselbe für den Anführer.
- *Kein Gleiten:* `physics_interpolation_mode` des Knotens ist aus.
- *Obergrenzen:* 40 Besiegte ergeben 24 Liegende, die ersten sind weg. 40 Pfeile ergeben 32. 500 `burst` ändern weder `instance_count` noch die Zahl der Knoten.
- *Blitz:* Treffer bei 0 und 0,2 s blitzen einmal, bei 0,36 s wieder. Eine zweite Figur desselben Modells bleibt dunkel. Ein laufender `glow` ist nach dem Blitz wieder da. Nach 0,2 s steht die Figur genau aufrecht.
- *Explosion:* zwei innerhalb von 0,1 s zeigen einen Ball und ein Licht; das Licht wirft keinen Schatten.
- *Pfeil:* steckt im Block, ist weg, sobald der Block weg ist; ein Fehlschuss einer Einheit steckt im Boden darunter; ohne Boden bleibt nichts.
- *Haus:* Nach 0 Leben ist das Dorf es im selben Bild los, das Modell ist nach 0,8 s gelöscht. Auch als Baustelle.
- *Ohne Welt:* Jeder statische Aufruf läuft ohne Knoten durch.
- *Bildrand:* Zehn Treffer im Abstand von 0,1 s: Die Deckung fällt nie und steigt nie über 55 %. Er fängt keine Maus.

**Bestehende, die mitgehen:** `test_abilities.gd:22` und `test_firearms.gd:49`: `child is Explosion` streichen, die Klasse ist kein Knoten mehr. `Explosion.blast` ohne den ersten Wert: `arrow.gd`, `abilities.gd:148`, `test_sounds.gd:361`, `test_firearms.gd:152`, `:327`, `:338`, `tools/messen/chaos.gd:66`. `test_models.gd:154`: `["smoke"]` wird `[]`. `test_sounds.gd`, `test_only_near_sounds_play`: dazu prüfen, dass `Sounds.at` nah `true` und fern `false` meldet. `test_arrow.gd` bleibt, das Geschoss endet wie heute.
Danach `tools/messen/chaos.gd` mit drei verschiedenen `SAAT`: kein Fehler, kein vergessener Knoten.

## Messen (B, nach C und noch einmal nach D)
`tempo.gd` bekommt `TEIL=kampf`: 25 gegen 25 auf freiem Feld vor der Figur, alle Waffenarten reihum, Leben mal 40, damit es dauert. Alle 0,25 s fällt abwechselnd auf jeder Seite einer und wird ersetzt, jede Sekunde eine Explosion ohne Krater, vier Sammler bauen daneben ab. Fünfmal im Wechsel 10 s mit und 10 s ohne Effekte (`Effects._node = null`, danach zurück), Ausgabe je Teil `_cpu()` je Spielschritt und der Unterschied in Prozent. Aufruf `EXTRA="--headless --max-fps 60"`, sonst läuft nichts.
**Soll: höchstens + 10 %, erwartet + 3 bis + 6 %.** Darüber zuerst nur diese eine Zahl: Zucken und Blitzen nur bis 48 Blöcke von der Kamera (heute ohne Grenze). Reicht das nicht, danach 24 Liegende auf 12. Ergebnis nach `messwerte.txt`.
Zeichnen: dieselbe Schlacht mit Bild (960×540), `viewport_get_measured_render_time_gpu`, 8 Wechsel, dazu eine Explosion 6 Blöcke vor der Kamera. Soll im Mittel + 10 %. Darüber zuerst die 6 Rauchwolken der Explosion auf 4. Erster Treffer, erster Abbau und erste Explosion nach dem Laden: kein Bild über 50 ms länger als sonst.

## Ränder
- **Spielstand:** Es ändert sich nichts, `VERSION` bleibt 1. Liegende, Risse, Pfeile und Teilchen werden nie gespeichert, sie hängen nur unter `Effects`. Wer mitten im Kampf lädt, sieht sie nicht mehr.
- **Beide Völker** gleich, auf allen Stufen. **Friedlich:** Abbau und, mit 3.3, Abreißen; der Rest kommt dort nicht vor.
- **Esc-Menü:** Alles steht still, weil die Uhr der Effekte mit der Welt anhält. Karte, Inventar und andere Fenster halten sie nicht an.
- **Unter der Erde und nachts:** Splitter, Staub und Liegende sind so dunkel wie die Umgebung, nur Feuer und Funken leuchten.
- **Kleine und große Bildschirme:** Der Bildrand ist ein gestrecktes Bild und passt immer. Bei 1152×648 bleibt die Mitte ebenso frei.
- **Wechsel in die Welt und zurück:** `_exit_tree` leert `_node`, sonst zeigt ein neues Spiel auf einen gelöschten Knoten.

## Fertig, wenn
1. `tools/schau/wirkung.gd` (neu, Aufruf mit `EXTRA="--fixed-fps 60"`, dann ist ein Bild genau 1/60 s) macht Bildfolgen nach 2, 6, 12, 21, 36, 60, 90 und 132 Bildern (0,03 bis 2,2 s) von: Treffer, Tod, Abbau mit Werkzeug und Hand, Block weg, Haus getroffen, Einsturz, Baustelle fällt, Explosion bei Tag und Nacht, Pfeil daneben; dazu Treffer, Einsturz und Explosion in der Karte. Das erste Bild jeder Folge unterscheidet sich deutlich vom Bild davor.
2. Alle Tests oben und `tools/pruefen.sh` sind grün.
3. Die Messung oben ist eingehalten und steht in `messwerte.txt`.
4. In der Schlacht mit 50 bleibt das Fadenkreuz lesbar: Kein Bild der Folge ist zu mehr als einem Drittel von Rauch bedeckt, wenn die Figur 8 Blöcke daneben steht.
5. In keiner Folge blitzt eine Figur, ein Ball oder der Bildrand öfter als dreimal in einer Sekunde.

## Bewusst nicht
Kamerawackeln (dann bräuchte es einen Schalter) · Anhalten der Zeit · Blut · Schadenszahlen · Pfeil zum Angreifer am Bildrand · Trümmer, die liegen bleiben · wegfliegende Körper und Rückstoß · Rauch oder Schäden an angeschlagenen Häusern · Pfeile, die in Leuten oder Häusern stecken · Risse bei den Leuten · Splitter beim Setzen eines Blocks · ein Liegender der eigenen Figur (sie steht im selben Augenblick am Lager, zwei wären verwirrend) · ein eigener Regler für Effekte · neue Töne.

## Was schiefgehen kann
- **Streifen quer durchs Bild:** Übernimmt ein neues Teilchen den Platz eines alten, gleitet es sonst einen Rechenschritt lang von dort herüber (ausprobiert: bei 240 Bildern je Sekunde vier Bilder lang). Mit `PHYSICS_INTERPOLATION_MODE_OFF` am Knoten steht es sofort richtig (auch ausprobiert). Ein Test hält die Einstellung fest.
- **Ein Haus am Hang** sinkt sichtbar an der offenen Seite in die Erde. Der Staub am Fuß verdeckt es. Reicht das nicht: Neigung zur Bergseite, sonst nichts.
- **Vergessene Verweise auf die Gestalt:** Nach dem Tod ist `_figure` null. `villager.gd` läuft bis Bildende weiter; alle fünf Stellen fragen schon danach, neue müssen es auch.
- **Das Lager ist weit weg:** Nach 0,9 s ist der Boden dort vielleicht noch nicht geladen. Dann `wake()` erst rufen, wenn `_ground_loaded` wieder wahr wird, bis dahin bleibt es schwarz.
- **Zu bunt im Großkampf:** Zuerst die Splitter je Haustreffer senken (3 auf 2), dann das Weiß der Figuren (55 auf 40 %).

## Entschieden
- **Aufblitzen ohne Teilchen bei Treffern an Leuten:** Man muss sehen, *wer* getroffen ist, nicht *wo*. Mit Teilchen wären es im Großkampf über 200 je Sekunde. Zurück: `Effects.hit` um einen `chips`-Aufruf ergänzen.
- **Alle fallen nach hinten**, denn das kann die mitgelieferte Bewegung. Eine zweite Richtung wäre eine neue Bewegung für alle 14 Modelle.
- **Das Haus versinkt, statt zu zerfallen:** Zerlegen hieße jedes der elf Modelle in Stücke schneiden. Zurück: `Effects.collapse` leeren, dann verschwindet es wie früher.
- **Erze splittern in ihrer kräftigen Farbe**, nicht im grauen Mittel des Bildes: So sieht man, was man abbaut. Zurück: `"color"` in `blocks.json`.
- **Bild folgt dem Ton** (kein Ton, kein Splitter): spart eine zweite Taktung. Zurück: eigener Takt in `Effects.chips`.
- **Danebengeschossenes nur in Blöcken und Boden**, 6 s lang: In einem Haus oder einer Figur müsste es mitwandern und mitgelöscht werden.
- **Schwarz nach der Niederlage** statt eines Bildsprungs: Man versteht, dass man woanders steht. Zurück: `wake()` nicht rufen.

## Für „Ideen“
- Angeschlagene Häuser rauchen ab halbem Leben (der Vorrat an Wolken ist dann schon da).
- Der Anführer fällt langsamer und mit eigenem Hornstoß.

## Für `TECHNIK.md` und `CLAUDE.md` (Vorschlag)
`CLAUDE.md`, `data/blocks.json`: „Farbe der Splitter beim Abbauen: `"color"`“.
„`Effects` (`scripts/world/effects.gd`) zeigt alles Kurzlebige: Aufblitzen, Liegende, Splitter, Wolken, steckende Pfeile. Neue Wirkungen rufen dort an und legen nie eigene Teilchen-Knoten an. Feste Obergrenzen stehen oben in der Datei. Eine Figur und alle Explosionen zusammen blitzen höchstens alle 0,35 s.“
