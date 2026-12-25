# Bauauftrag 4.7: Ich-Sicht mit Hand

Für Bauer (**B**) und Grafiker (**G**). Grundlage: 588cf89. Schritte **A** und **B** (Bauer, sofort) und **C** (Grafiker, sofort und unabhängig; am Ende trägt der Bauer die Modelle ein). Nach jedem startet das Spiel und sieht fertig aus.
So soll es aussehen: `tools/bau/entwurf_4_hand_skizze.jpg`. Haltung, Shader, Hieb, Sprung, Fall und zwei gemalte Werkzeuge sind im Prototyp erprobt (echte Modelle, Mittag und nur unter der Lampe der Figur). **A und B sind als Muster fertig:** `tools/bau/entwurf_4_hand_muster.patch` (gegen 588cf89, mit fünf neuen Tests). Anwenden mit `git apply`. In einer Kopie liefen damit zehn Testreihen grün, und die Bewegungen in der Tabelle sind dort im laufenden Spiel gemessen. Offen sind die Bilder aus „Fertig, wenn“ und wie sich die Bewegung anfühlt.

## Ziel
Der Spieler sieht immer seine eigene Hand im Ärmel seiner Klasse, egal was er hält. Er soll spüren, dass da jemand steht: Die Hand geht mit, springt mit, schlägt zu.
Und er soll stolz auf jede neue Stufe sein: Das Eisenwerkzeug in der Hand sieht aus wie das gemalte Bild in der Leiste.

## Heute (nachgesehen)
- Leere Hand: nichts. Block, Werkzeug, Waffe und Bogen schweben ohne Hand unten rechts. Der Block zeigt schon seine echten Bilder.
- Beim Hieb kippt der Gegenstand nach vorn, sonst steht er still. Beim Springen steht die Figur von außen steif in der Luft oder läuft in der Luft weiter, die Leute auch.
- Spitzhacke, Axt, Schaufel, Schwert, Pfeil und Rakete sind fremde graue Modelle, der Kopf wird eingefärbt. Bogen, Schusswaffen und das Eisenschwert sind schon gemalt (`tools/malen/figuren.py`); das Eisenschwert hält bisher nur der Schwertkämpfer.
- **Die Hand gibt es schon:** Jede Klasse hat einen gemalten rechten Arm mit Faust und Ärmel. Er wird nur noch einmal vor die Kamera gehängt.

## So sieht es aus
| In der Hand | Bild (unten rechts, das Fadenkreuz bleibt frei) |
|---|---|
| nichts | Faust und Unterarm im Ärmel |
| Block, Beere, Stock … | liegt über der Faust |
| Werkzeug, Schwert | Faust um den Stiel, Klinge schräg nach oben |
| Bogen | Faust am umwickelten Griff, der Arm vor dem unteren Bogenarm |
| Pistole, Maschinengewehr, Raketenwerfer | Faust hinten am Griff, der Ärmel darunter |

Der Ärmel je Klasse: ohne Klasse Leinen, Magier Violett mit Goldborte, Heiler Grün mit Stickerei, Krieger Lederhandschuh und Panzerstulpe, Baumeister Leinen, Schütze Petrol mit Goldrand und Lederband. Die Volksfarbe kommt mit.

| Bewegung | Was die Hand tut (Bildpunkte bei 1080 Zeilen) | Von außen (eigene Figur und alle Leute) |
|---|---|---|
| Schlagen, Abbauen, Bauen | wie heute, jetzt mit Arm: in 0,1 s nach vorn, in 0,2 s zurück | wie heute |
| Gehen | wippt bei jedem Schrittton um 17 nach unten und pendelt 12 zur Seite | wie heute |
| Springen | bleibt beim Absprung 30 zurück | ein Knie hoch, linker Arm vor, rechter zurück |
| Fallen | steigt bis zu 60 | Beine lose, beide Arme zur Seite |
| Landen | federt in 0,1 s auf 58 unter die Ruhelage, nach 0,4 s ruhig; bei schwerem Aufprall 143 und 0,5 s | geht in Stehen oder Laufen über (0,15 s) |
| Schuss mit Mündungsfeuer | springt zurück und 4° hoch, nach 0,25 s ruhig | wie heute |

**Die Kamera wackelt nie**, nur die Hand: Davon wird niemandem schlecht, und das Fadenkreuz bleibt still. In der Karte und in der Schulter-Sicht ist die Hand weg. **Keine neuen Texte, keine neuen Töne, keine neue Einstellung.**

## Der Weg
Verworfen: *Eigenes Handmodell mit Fingern je Gegenstand* (sechs Ärmel mal fünf Griffe neu malen und bewegen, passt nicht zu den Fäusten der Figuren). *Ganze Figur vor der Kamera* (der Körper steckt im Bild, sobald man nach unten schaut, und kostet einen zweiten Satz Bewegungen).
Gewählt: der vorhandene Arm mit fester Haltung je Art. Sechs Ärmel entstehen ohne ein neues Bild, und jede künftige Klasse hat ihre Hand von selbst.

## A – Die Hand
**Sieht man:** alles aus der ersten Tabelle, bei jeder Klasse. **Bilder (G):** keine.
**Bauen (B):** `scripts/units/figure.gd`, `scripts/player/player.gd`, `scenes/player.tscn`.
- `figure.gd`, `func copy_hand() -> MeshInstance3D`: neues `MeshInstance3D` mit dem Netz von `arm-right` und dessen verdoppeltem Werkstoff, darin der Shader `_near`. `_near` entsteht einmal aus dem Text des Figuren-Shaders: `SHADER.code.replace("void vertex() {", "void vertex() {\n\tZ_CLIP_SCALE = 0.1;")`, derselbe Wert wie `Models.draw_in_front`. So steckt die Hand nie in einer Wand, und die Figuren selbst behalten ihren schnellen Shader. Kein Schatten. Fehlt der Arm: `null`. Kein zweites Modell laden, die Figur entsteht in `setup` ohnehin.
- `player.gd`, `_update_held`: `_hand` hängt jetzt an `_sway`, einem neuen leeren `Node3D` namens `Sway` unter `HandLens` in `player.tscn`. (Fest in der Szene, denn manche Tests schießen, bevor es eine Hand gibt.) Hat die Figur ein Modell, kommt einmal `_arm = _figure.copy_hand()` dazu, **neben** `_hand`, nicht darunter. Sichtbar geschaltet wird `_sway`, nicht mehr nur der Gegenstand (`MuzzleFlash` fragt schon nach `is_visible_in_tree`).
- **Der Arm folgt der Faust, dreht sich beim Hieb aber nicht mit.** Drehte er sich mit dem Werkzeug, sähe man mitten im Hieb sein abgeschnittenes Ende an der Schulter (im Prototyp so geschehen). `swing()` ruft darum statt `tween_property` zweimal `tween_method(_swing_to, …)`: `_swing_to(part)` setzt `_hand.transform` auf den Weg zwischen Ruhe und Hieb (`interpolate_with`, dieselben Zahlen wie heute) und dann `_place_arm()`. Liefe der Arm erst in `_process` nach, hinge die Faust ein Bild hinterher, bis zu 40 Bildpunkte neben dem Stiel.
```gdscript
func _place_arm() -> void:  # _fist und _arm.basis setzt _update_held
	if _arm != null:
		_arm.position = _hand.transform * _fist - _arm.basis * Figure.FIST
```
- Auch die leere Hand braucht beim ersten Mal ihre Haltung: `if id != _held_id or _fist == Vector3.ZERO`.
- Die Haltung je Art ersetzt `TOOL_OFFSET`, `TOOL_TURN`, `BOW_OFFSET`, `BOW_TURN` und die Zahl für Schusswaffen. Alles in Blöcken ab `HELD_POSITION` (bleibt 0.32, −0.28, −0.55), `_fist` = Ort + Faust daneben:

| Art | Ort des Gegenstands | Drehung (Grad) | Faust daneben | Unterarm zeigt nach | rollen |
|---|---|---|---|---|---|
| `empty` | – | – | (0, 0.02, −0.02) | (−0.38, 0.42, −0.82) | 10° |
| `thing` (Block, Bild) | (0, 0.07, 0) | nicht anfassen | (0.03, −0.105, 0.03) | (−0.38, 0.42, −0.82) | 10° |
| `tool` (auch Schwert) | (0.09, −0.09, −0.10) | (−25, 50, 0) | (0, 0, 0) | (−0.42, 0.42, −0.80) | 15° |
| `bow` | (0.06, 0, −0.28) | (−10, 55, −5) | (0.028, 0, 0) | (−0.22, 0.55, −0.80) | 0° |
| `gun` (mit `"flash"`) | (0, 0, −0.20) | (0, 0, 0) | (0.03, −0.03, 0.07) | (−0.25, 0.42, −0.87) | 0° |
```gdscript
## Haltung des Arms, dessen Unterarm nach along zeigt. Maßstab wie an der Figur: Dort ist die Waffe WEAPON_SCALE-mal so groß.  (figure.gd)
static func arm_basis(along: Vector3, roll: float) -> Basis:
	var ahead: Vector3 = along.normalized()
	var side: Vector3 = Vector3.UP.cross(ahead).normalized()
	return (Basis(ahead, deg_to_rad(roll)) * Basis(side, -ahead, ahead.cross(side))).scaled(Vector3.ONE / WEAPON_SCALE)
```
**Fertig, wenn:** 6 Ärmel · 5 Arten = 30 Bilder bei 1920×1080, dazu je Art der Höhepunkt des Hiebs: überall Faust und Ärmel, nirgends das Schulterende. Rund um das Fadenkreuz bleiben 90 Bildpunkte frei (gerechnet mit allen 16 Werkzeugen: mindestens 95). Bei Blickfeld 60 und 90 steht alles an derselben Stelle. Dicht vor einer Wand und unter der Erde bleibt die Hand ganz und nicht heller als das Werkzeug.

## B – Bewegung, Sprung und Fall
**Sieht man:** Die Hand lebt, und wer springt, springt. **Bilder (G):** keine.
**Bauen (B), Ich-Sicht:** `player.gd`, gerufen aus `_process`. Ein Ziel, weich nachgezogen, kein Zufall:
```gdscript
## Die Hand geht mit: beim Gehen wippt sie im Takt der Schritte, in der Luft bleibt sie zurück, beim Landen federt sie. Die Kamera bleibt ruhig.
func _sway_hand(delta: float) -> void:
	var aim := Vector3.ZERO
	if not is_on_floor():
		aim.y = clampf(velocity.y * -0.008, -0.04, 0.05)  # höher käme die Schulterplatte des Kriegers ins Bild
	elif Vector2(velocity.x, velocity.z).length() > 0.5:
		var step: float = _walked / STEP_LENGTH  # 0 = der Fuß setzt auf, genau dann klingt der Schritt
		aim = Vector3(sin(PI * step) * 0.012 * _foot, cos(PI * step) ** 2.0 * -0.022, 0.0)
	_dip = move_toward(_dip, 0.0, delta * 0.8)
	aim.y -= _dip
	var part: float = 1.0 - exp(-12.0 * delta)
	_sway.position = _sway.position.lerp(aim, part)
	_sway.rotation.x = lerpf(_sway.rotation.x, 0.0, part)
```
- Wo `_walked` auf 0 geht: `_foot = -_foot` (beginnt mit 1.0). Bei der Landung dort: `_dip = 0.24 if fall > HARD_LANDING else 0.14`. In `flash`, nur bei `size > 0`: `_sway.position.z += 0.05`, `_sway.rotation.x += deg_to_rad(4.0)`. In `_put_at`: `_dip` und `_sway` auf 0.
- Damit im Spiel gemessen (60 Bilder je Sekunde, 1170 Bildpunkte je Block): Gehen zwischen 4 und 21 unter der Ruhelage, 12 zur Seite; Sprung −32 bis +39, Landung −58 nach 0,10 s, ruhig nach 0,38 s; Sturz aus 5 Blöcken +58, Aufprall −143 nach 0,13 s, ruhig nach 0,53 s. Gefällt etwas nicht, nur eine Zahl ändern, nie die Kamera.

**Bauen (B), Haltung in der Luft:** `figure.gd`, `villager.gd` und `player.gd` (je eine Zeile). Zwei Haltungen aus dem Code, für alle 14 Modelle dieselben, denn sie haben dieselben Gelenke (nachgeprüft). Winkel in Grad:
```gdscript
const DEEP_FALL: float = 5.5  ## Blöcke je Sekunde: Erst so schnell ist es ein Fall. Eine Stufe hinunter bringt 4,4, sonst zuckte jeder auf jeder Treppe.
const POSES: Dictionary[String, Dictionary] = {  ## Haltung in der Luft: Eine Bewegung dafür bringen die Modelle nicht mit
	"jump": {"leg-left": Vector3(22, 0, 0), "leg-right": Vector3(-38, 0, 0), "torso": Vector3(6, 0, 0),
		"arm-left": Vector3(-62, 0, 14), "arm-right": Vector3(28, 0, -14), "head": Vector3(-8, 0, 0)},
	"fall": {"leg-left": Vector3(-14, 0, 8), "leg-right": Vector3(12, 0, -8), "torso": Vector3(10, 0, 0),
		"arm-left": Vector3(-20, 0, 52), "arm-right": Vector3(-20, 0, -52), "head": Vector3(12, 0, 0)}}

## Aus create. Alle Figuren eines Modells teilen sich die Sammlung: Nur die erste legt sie an.
static func _add_poses(player: AnimationPlayer) -> void:
	var library: AnimationLibrary = player.get_animation_library("")
	for pose: String in POSES:
		if library.has_animation(pose):
			continue
		var animation := Animation.new()
		for part: String in POSES[pose]:
			var track: int = animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, player.get_node(player.root_node).get_path_to(player.get_parent().find_child(part, true, false)))
			animation.rotation_track_insert_key(track, 0.0, Quaternion.from_euler(POSES[pose][part] * PI / 180.0))
		library.add_animation(pose, animation)

## 1 = steigt, -1 = fällt, 0 = am Boden (oder nur eine Stufe hinunter). Wer gesprungen ist, bleibt bis zur Landung in der Luft.
func lift(on_floor: bool, speed_y: float) -> int:
	if on_floor or (speed_y <= 0.0 and speed_y > -DEEP_FALL and not _shown in ["jump", "fall"]):
		return 0
	return 1 if speed_y > 0.0 else -1
```
- `animation_for` bekommt als letzten Wert `lift: int = 0`; als Erstes darin: `if lift != 0: return "jump" if lift > 0 else "fall"`. `player.gd` und `villager.gd` geben `_figure.lift(is_on_floor(), velocity.y)` mit.
- `_keep_aim` gilt für `walk`, `jump` und `fall`: Die Schusswaffe bleibt oben.

**Fertig, wenn:** Bilder von Sprung und Fall von vorn, von der Seite und aus der Schulter-Sicht, mit leerer Hand, Werkzeug und Pistole, zeigen zwei deutlich verschiedene Haltungen. Leute, die eine Treppe hinauf- und hinuntergehen, zucken nicht. Eine Bildfolge Absprung bis 0,5 s nach der Landung zeigt die federnde Hand bei ruhigem Bild.

## C – Gemaltes Werkzeug
**Sieht man:** In der Hand liegt genau das Werkzeug aus der Leiste, an der Figur von außen auch. Jede Stufe hat ihre eigene Form, nicht nur eine andere Farbe.
**Bilder (G):** 17 neue Modelle in `tools/malen/figuren.py` hinter `iron_sword()`, gebaut wie dieses mit `waffe()` und `umhuellen()` aus der Zeichnung ihres Bilds. Griff im Nullpunkt, Stiel nach +y, Schneide nach vorn:

| Modelle | Zeichnung | Griff | k | Bild |
|---|---|---|---|---|
| `wood_`, `stone_`, `bronze_`, `iron_pickaxe` | `werkzeug.…()` | (0, −0.66) | 0.23 | 512 |
| … `_axe` | `werkzeug.…()` | (0, −0.60) | 0.23 | 512 |
| … `_shovel` | `werkzeug.…()` | (0, −0.73) | 0.24 | 512 |
| `wood_sword` / `stone_sword`, `bronze_sword` | `werkzeug.…()` | (0, −0.76) / (0, −0.80) | 0.262 | 512 |
| `arrow` | `faehigkeiten.pfeil(2.3, 1.02, 0.25)` | (0, 0) | 0.2 | 256 |
| `rocket`, Spitze nach +y | `ausruestung.rocket()` | (0, 0) | 0.25 | 256 |

- 512 heißt: in `NAH` aufnehmen. `iron_sword` kommt auch hinein und wird neu gemalt, jetzt hält es der Spieler. 230 bis 620 Dreiecke je Modell, zusammen rund 3,5 MB. Pfeil und Rakete passt `Arrow` selbst auf ihre Länge ein.
- Muster, fertig erprobt (232 und 280 Dreiecke, Bilder in der Skizze); die übrigen gehen genauso:
```python
def iron_axe():
    g = waffe(werkzeug.iron_axe()[0], (0, -0.60), 0.23); kopf, holz, leder, niet = g.teile; g.stoffe[0] = KLINGE
    umhuellen(g, [holz, leder], [(0, y) for y in (-1.00, -0.92, -0.82, -0.78, -0.30, -0.26, 0.70)], oben=False)
    auge = ausschnitt(g, 0, (0.05, 0.78, 0), (0.27, 0.30, 0.3))
    umhuellen(g, [auge, niet], [(0.03, 0.52), (0.03, 0.62), (0.03, 0.94), (0.03, 1.04)], 0.3, nur=[kopf, niet])
    umhuellen(g, [kopf], [(-0.16, 0.76), (-0.40, 0.74), (-0.62, 0.68), (-0.84, 0.63), (-1.06, 0.59)], 0.9, unten=False, nur=[kopf])
    return {"iron_axe": g}

def iron_pickaxe():
    g = waffe(werkzeug.iron_pickaxe()[0], (0, -0.66), 0.23); kopf, holz, leder, niet = g.teile; g.stoffe[0] = KLINGE
    umhuellen(g, [holz, leder], [(0, y) for y in (-1.08, -1.00, -0.88, -0.84, -0.38, -0.34, 0.70)], oben=False)
    auge = ausschnitt(g, 0, (0, 0.80, 0), (0.29, 0.28, 0.3))
    umhuellen(g, [auge, niet], [(0, 0.57), (0, 0.70), (0, 1.04)], 0.3, nur=[kopf, niet])
    for s in (-1, 1): umhuellen(g, [kopf], [(s * x, y) for x, y in ((0.20, 0.80), (0.48, 0.755), (0.79, 0.615), (1.00, 0.44), (1.16, 0.25))], 0.9, unten=False, nur=[kopf])
    return {"iron_pickaxe": g}
```
- Zwei Fallen aus der Probe: Der Stiel muss bis **in** den Kopf reichen (0.70), sonst schaut man darunter hindurch. Und jede Hülle des Kopfs braucht `nur=[kopf]`, sonst erscheint der braune Stiel auf der Schneide.
- Metall mit `KLINGE` (oder `mit(…)` wie beim Schwert), nicht mit dem Werkstoff des Bilds: Der ist für die Leiste dunkel gerechnet, in der Hand sähe er schwarz aus.

**Bauen (B), sobald alle 17 da sind:** `data/items.json`: Bei den 16 Werkzeugen und Schwertern wird `"model"` der eigene Name (`"model": "stone_pickaxe"`). Dann fällt das Einfärben weg: `Models.HEAD`, `color` in `Models.weapon` und in `Figure.hold` (neu: `hold(model, gun = false)`); Aufrufer: `player.gd`, `villager.gd:155`, `scripts/ui/main_menu.gd:317`, `tools/schau/figuren.gd:71`. Löschen mit `.import`: `axe`, `pickaxe`, `shovel`, `sword`, die fremden Fassungen von `arrow` und `rocket`, und `assets/weapons/Textures/`, sobald auch `smoke` weg ist (4.5 C). `CREDITS.md`: den Absatz „`assets/weapons/`“ unter Kenney streichen, die neuen Namen in die Zeile zu `figuren.py`.
**Fertig, wenn:** Ein Bild je Werkzeug neben seinem Bild aus der Leiste, in der Hand und an der Figur: gleiche Form, gleiche Farben, keine Lücke, kein Flimmern (`test_models.gd`). Die vier Stufen nebeneinander sind klar verschieden.

## Wer wann baut
| Schritt | Dateien | Verträgt sich mit |
|---|---|---|
| A, B | `player.gd` (Hand, eine Zeile Bewegung), `player.tscn`, `figure.gd`, `villager.gd` (eine Zeile) | **4.5 A fasst `figure.gd` und `player.gd` auch an: derselbe Bauer oder nacheinander.** 3.3 und 3.4 ändern in `player.gd` und `villager.gd` andere Stellen |
| C, Bilder | `tools/malen/figuren.py`, `assets/weapons/` | allem (4.3 ist fertig) |
| C, Daten | `items.json`, `models.gd`, `figure.gd`, eine Zeile in `main_menu.gd` | nach A. Der Oberfläche (5.x) die eine Zeile ansagen |
Licht und Nacht (4.2), Karte und Häuser: keine gemeinsame Datei.

## Tests (B)
**Neu, `tests/test_hand.gd`:**
- *Immer eine Hand:* für alle fünf Klassen und ohne, mit leerer Hand, Stein, Eisenspitzhacke, Eisenschwert, Bogen und Pistole: Der Arm ist da, hat das Netz des eigenen Modells und die Volksfarbe, und die Faust liegt am Griff (0,001 genau), in Ruhe und auf dem Höhepunkt des Hiebs.
- *Nie das Schulterende:* Alle Ecken des Arms über y 0 liegen in Ruhe und beim Hieb unter dem unteren Bildrand (gerechnet: mindestens 1,11-mal so weit unter der Mitte).
- *Weg, wo sie nicht hingehört:* Schulter-Sicht und Karte unsichtbar, danach wieder da.
- *Ruhige Kamera:* Nach Gehen, Sprung, Landung und Schuss steht die Kamera unverändert im Kopf. 0,1 s nach der Landung ist die Hand mindestens 0,035 Blöcke tiefer, nach 0,6 s wieder in Ruhe.
- *Luft:* `lift` am Boden 0; 4,8 → 1; danach −2 → −1; −4,4 ohne Sprung → 0; −6 → −1. `animation_for` mit 1 und −1. Jede Haltung führt alle sechs Glieder, und nach `idle` steht jedes Modell wieder gerade.

**Bestehende, die mitgehen:** `test_held_items.gd`: `test_gun_stays_up_while_walking` auch für `jump` und `fall`, mit `iron_axe` statt `axe`. In Schritt C: `test_every_tool_and_weapon_has_a_model` prüft statt der Kopffarbe, dass `"model"` der eigene Name ist; `test_color_changes_only_the_head_of_this_one` entfällt; der Test darunter tauscht nach Modellnamen; `test_everything_in_the_hand_is_dark_underground` ohne Farbe. `test_firearms.gd:176`, `:179`, `test_models.gd:141`, `:152`: `hold` ohne Farbe. `test_building.gd:375`: `iron_axe`. `test_firearms.gd`, `test_tool_swings_forward_and_back`, und `test_options.gd` (Blickfeld) bleiben, wie sie sind.
**Drehbücher:** `tageszeit.gd`, `figuren.gd`, `haeuser.gd`, `bloecke.gd` in `tools/schau/` verstecken `_sway` statt `_hand`. Neu `tools/schau/hand.gd` für alle Bilder oben.

## Ränder
- **Spielstand:** unverändert, Modellnamen stehen nicht darin. **Klasse ohne Modell:** keine Hand, der Gegenstand schwebt wie heute.
- **Esc-Menü:** Die Hand steht still. **Friedlich, alle Stufen, Gegner-Volk:** Sprung und Fall gelten für jeden, die Hand nur für die Figur.
- **Bildschirme:** Alles misst sich an der Bildhöhe. Das Schulterende liegt unter dem unteren Rand, also stört auch ein sehr breiter Bildschirm nicht.
- **Rechenzeit:** ein Netz mit rund 100 Dreiecken und eine Rechnung je Bild, dazu je Figur ein Vergleich. Annahme: nicht messbar. Trotzdem einmal `tempo.gd` vorher und nachher (Grenze 2 %).

## Bewusst nicht
Zweite Hand · einzelne Finger · Wechsel-Bewegung beim Umschalten · Bogen spannen, Nachladen · eigener Körper beim Blick nach unten · Wackeln der Kamera · Schein von Segen oder Frost auf der Hand · andere Handschuhe je Rüstung · neue Bilder für die Leiste. Stock, Beere und andere flache Dinge bleiben Bilder.

## Was schiefgehen kann
- **Faust neben dem Stiel** bei einem neuen Modell: nur „Faust daneben“ dieser Art ändern, höchstens 0,02.
- **Die Hand drängt sich auf:** nur `HELD_POSITION.y` von −0.28 auf −0.31. Das Schulterende rückt dadurch weiter hinaus, nicht herein.
- **Werkzeugkopf zu nah am Fadenkreuz** (unter 90 Bildpunkten): nur die Drehung des Werkzeugs von 50° auf 40° (gerechnet: bringt rund 25).
- **Nachts** (kommt erst mit 4.2) noch nicht gesehen, nur unter der Lampe in völliger Dunkelheit: Dort sind Hand und Werkzeug warm und gleich hell, nichts ist ganz weiß.

## Entschieden
- **Der Arm der Figur statt eines neuen Handmodells.** Zurück: `_arm` nicht anlegen.
- **Nur die Hand bewegt sich, nie das Bild**, darum braucht es keinen Schalter. Zurück: `_sway_hand` nicht rufen.
- **In der Luft geht die Haltung vor Schlagen und Arbeiten**, so wie heute das Laufen: Die Leute springen fast nur auf dem Weg. Zurück: die erste Zeile in `animation_for`.
- **Eigenes Modell je Stufe statt gefärbter Köpfe:** Nur so passt die Hand zur Leiste. Zurück: `"model"` in `items.json`.

## Für „Ideen“
- Zweite Hand an Bogen und langen Schusswaffen.

## Für `TECHNIK.md` (Vorschlag)
„Die Hand der Ich-Sicht ist der rechte Arm der eigenen Figur (`Figure.copy_hand`), die Haltung je Art steht in `player.gd`. Bewegt wird nur `_sway`, nie die Kamera. Sprung und Fall sind zwei Haltungen aus `Figure.POSES`; ein neues Modell braucht dafür dieselben sechs Glieder.“
