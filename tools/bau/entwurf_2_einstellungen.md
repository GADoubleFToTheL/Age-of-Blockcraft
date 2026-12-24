# Bauauftrag 2.1 bis 2.6: Schrift, Einstellungen, Steuerung

Drei Aufträge nacheinander: **A** (2.1) → **B** (2.2, 2.3, 2.4) → **C** (2.5, 2.6). Jeder Fahrplan-Punkt ist ein eigener Commit. Spielstände sind nirgends betroffen.
Zeilennummern: Stand `6f8d427`. 1.3, 1.6, 1.8 und 1.9 ändern dieselben Dateien, darum vor dem Beginn neu lesen.
„Punkte“ sind Bildpunkte der Grundgröße 1280 × 720, Godot rechnet sie auf den Bildschirm um. **Jedes Fenster, auch jedes künftige, passt in 1152 × 648 Punkte.** So viel bleibt bei der größten Oberfläche (110 %).
Bauauftrag des Spielentwerfers vom 24.12.2026. Nach dem Bau der sechs Punkte wird diese Datei gelöscht.

**Speicher für B und C, baut B als Erstes:** `scripts/world/options.gd`, `class_name Options`, Muster `Sounds` (kein Autoload, `PROCESS_MODE_ALWAYS`), gestartet in `MainMenu._ready` und `World._ready`.
- Datei bleibt `user://options.cfg`: `[volume]` gibt es schon, neu `[display]`, `[mouse]`, `[graphics]`, in C `[keys]`. Nur Abweichungen speichern, dann kommen bessere Vorgaben aus Updates an. Über eine Zwischendatei schreiben wie `SaveGame.write`. Kaputtes in der Datei: Vorgabe.
- **Vorrang an einer einzigen Stelle:** `GameData.load_game` legt bei `SETTINGS_PATH` als Letztes die Werte des Spielers über `data/settings.json`, `load_json` bleibt die reine Vorgabe.
- `Options` setzt, was am Fenster hängt (Vollbild, Größe, Glättung, Auflösung, Bildrate), und meldet `changed` an `player.gd` (Maus, Blickfeld) und `world.gd` (Sichtweite, Dunst, Schatten, Kartengrenze).
- **Falle:** `Sounds.save_volumes` (`sounds.gd:64`) beginnt mit einer leeren Datei und löscht so alle anderen Werte. Künftig über `Options` speichern.
- **Neu in `data/settings.json`,** `graphics` ersetzt `view_distance` und `effects` (gelesen nur in `world.gd:65` bis `72`):

```json
"display": {"fullscreen": true, "ui_scale": 1.0, "fov": 80}, "mouse": {"sensitivity": 1.0, "invert": false},
"graphics": {"view_distance": 128, "shadows": "fine", "smooth": true, "resolution": 1.0, "max_fps": -1, "ssao": false, "glow": false, "fog": true},
"graphics_presets": {"low": {"name": "Niedrig", "view_distance": 96, "shadows": "off", "smooth": false, "resolution": 0.75},
	"medium": {"name": "Mittel"}, "high": {"name": "Hoch", "view_distance": 160}},
"shadow_levels": {"off": {}, "simple": {"splits": 2, "size": 2048, "distance": 80}, "fine": {"splits": 4, "size": 4096, "distance": 140}}
```
Eine Stufe nennt nur, was von „Mittel“ abweicht, 4.1 ergänzt dort später nur Daten. Gespeichert werden die Stufe und einzelne Abweichungen davon. So bekommt, wer „Niedrig“ gewählt hat, auch neue Effekte gleich in der niedrigen Fassung. `max_fps`: −1 wie der Bildschirm, 0 ohne Grenze; VSync ist nur bei 0 aus. `smooth` ist SMAA aus 1.6. Dazu `"master": 1.0` in `"sound"` und `"master": "Master"` in `Sounds.BUSES`.

## A · 2.1 Schrift und Fenster wachsen mit

**Ziel:** Vom kleinen Laptop bis 4K ist alles im Verhältnis gleich groß, scharf und ganz im Bild.

**Das ist zu tun**
1. `project.godot`, neuer Abschnitt `[display]`: `window/size/viewport_width=1280`, `window/size/viewport_height=720`, `window/stretch/mode="canvas_items"`, `window/stretch/aspect="expand"`.
2. Kleinstes Fenster 960 × 540: `get_window().min_size` in `main_menu.gd`, `_ready`. Eine Projekt-Einstellung gibt es dafür nicht.
3. `player.gd:268`: `screen_relative` statt `relative`. 100 Bildpunkte Mausweg drehen dann überall 25 Grad.
4. **Inventar:** 656 Punkte hoch (gemessen), mindestens 8 weniger. **Lager** (`stock_window.gd:41`): mit allen Rohstoffen 1799 hoch, die Zeilen in einen Rollbereich von höchstens 60 % der Bildhöhe. Titel und Hilfezeile bleiben immer sichtbar.
5. `research_tree.gd:259`: Die Größe des Rollbereichs entsteht nur beim ersten Öffnen. Künftig bei jedem Öffnen und wenn sich die Fenstergröße ändert.
6. `main_menu.gd:168`: Klassenbilder sind 190 × 190 groß und in 4K unscharf, weil `SubViewportContainer` die Streckung nicht mitrechnet. Stattdessen `TextureRect` mit dem Bild der Bühne; Bühne = 190 mal `get_viewport().get_stretch_transform().get_scale().x`, Anzeige bleibt 190.
7. `tools/bedienen.sh` (Zeilen 4, 6, 10) auf 1280x720, Klick-Stellen in `tools/bau/bedienen_neues_spiel.txt` und `bedienen_spielstand.txt` neu aufnehmen.

**Ränder:** 21:9 zeigt links und rechts mehr Welt, Anzeigen bleiben an ihren Ecken. Die Mausstellen der Karte (`map_view.gd:93, 137, 157, 175, 208`) rechnen schon in Punkten, nur nachprüfen. Die Klassenwahl ist mit 608 Punkten knapp, falls 1.9 dort eine Versionszeile ergänzt. Nicht gemessen: Klassenbaum, Schmiede und Kaserne mit Inhalt.

**Bewusst nicht:** Fenstergröße merken, schönere Fenster (5.3), Vorratszeile (5.2).

**Fertig, wenn**
- Bilder aller Fenster in 1280x720, 1920x1080, 2560x1440, 3440x1440, 3840x2160: Schrift mindestens 1,7 % der Bildhöhe (16 Punkte sind 2,2 %), nichts ragt hinaus oder überlappt, Klassenbilder scharf.
- Tests: jedes Fenster höchstens 1152 × 648, auch das Lager mit allen Rohstoffen · 100 in `screen_relative` drehen 25 Grad, egal was in `relative` steht · in 1920x1080 trifft ein Klick in der Karte die Person unter der Maus · kleinste Fenstergröße ist gesetzt.

**Entschieden:** Kleinstes Fenster 960 × 540, dort ist die Schrift noch 12 Bildpunkte hoch. Zurück: eine Zahl.

## B · 2.2, 2.3, 2.4 Fenster „Einstellungen“

**Ziel:** Ein Fenster für alles, aus Startbildschirm und Esc-Menü. Jede Änderung wirkt sofort und ist nach dem Neustart noch da.

**Fenster:** `scripts/ui/settings_window.gd`, Kind des jeweiligen Menüs, 1100 × 610 für alle Reiter. Kopf: „Einstellungen“, Reiter **Allgemein · Grafik** (in C dazu **Steuerung**). Fuß: „Vorgabe wiederherstellen“ (nur dieser Reiter, ohne Rückfrage) · Hinweiszeile · „Zurück“, auch mit Esc. Regler zeigen rechts ihre Zahl. Reiter und Auswahl sind Knopfreihen, der gewählte Knopf **grün mit weißer Schrift**: Am heutigen „gedrückt“ sieht man bei „An · Aus“ nicht, was gilt. Im Thema als Variante `ChoiceButton`, gedrückt = `button_brown.png` mit `modulate_color` (0.28, 0.47, 0.25). `focus_mode` NONE (sonst löst die Leertaste aus), kein `tooltip_text` (schluckt das erste Esc).

| Allgemein | Auswahl | Vorgabe |
|------------------------------------------|----------------------------------|------------------------------|
| **Bild:** Vollbild („auch mit F11“) | An · Aus | An |
| Größe der Oberfläche | 80 % · 90 % · 100 % · 110 % | 100 % |
| Blickfeld | Regler 60° bis 90°, Schritt 5° | 80° |
| **Maus:** Empfindlichkeit | Regler 5 bis 200 %, Schritt 5 % | 100 % = 0,25 Grad je Bildpunkt |
| Hoch und runter umkehren | An · Aus | Aus |
| **Ton** (rechts): Gesamt · Geräusche · Musik | Regler 0 bis 100 %, Schritt 5 % | 100 % · 80 % · 30 % |

| Grafik (2.4) | Auswahl | Niedrig | Mittel (Vorgabe) | Hoch |
|--------------------|----------------------------------------------|---------|--------------------|---------|
| Sichtweite | 96 · 128 · 160 · 192 | 96 | 128 | 160 |
| Schatten | Aus · Einfach · Schön | Aus | Schön | Schön |
| Kantenglättung | Aus · An | Aus | An | An |
| Auflösung der Welt | 50 · 75 · 100 % | 75 % | 100 % | 100 % |
| Bilder pro Sekunde | 30 · 60 · 120 · Wie der Bildschirm · Ohne Grenze | bleibt | Wie der Bildschirm | bleibt |

Darüber die Reihe „Voreinstellung“ (Niedrig · Mittel · Hoch) mit „Ruckelt das Spiel, nimm Niedrig.“, bei Abweichungen mit „Eigene Werte“. Eine Stufe wählen löscht die Abweichungen, nur die Bildrate bleibt. Rechts neben jeder Reihe ein Satz, alle in einer Spalte: Sichtweite „In Blöcken. Doppelt so weit ist viermal so viel Gelände.“ · Schatten „Kosten viel Rechenzeit. Einfach: gröber und nur in der Nähe.“ · Kantenglättung „Schräge Kanten ohne Treppen.“ · Auflösung „Weniger ist schneller, aber unscharf. Schrift bleibt scharf.“ · Bilder „Weniger Bilder: leiser Lüfter, weniger Strom.“

„Mittel“ ist das heutige Bild. **Gerechnet, nicht gemessen:** geladenes Gelände 144 / 256 / 400 Spalten (bei 192 Blöcken 576). Jedes Teil wird mit „Schön“ bis zu fünfmal gezeichnet, mit „Einfach“ dreimal, mit „Aus“ einmal. 75 % sind 56 % der Bildpunkte. Den Beleg bringt 1.11, dort „Ohne Grenze“ einstellen.

**So läuft es ab**
- Startbildschirm: „Einstellungen“ über „Beenden“. Esc-Menü: „Weiterspielen“ ganz oben, darunter „Einstellungen“ statt der zwei Regler, der Rest wie heute. „Gesamt“ und „Geräusche“ klicken beim Loslassen in der neuen Lautstärke, sonst ist die Pause still.
- Hinweiszeile: „Alles wirkt sofort.“, bei Grafik dazu „Mehr Sichtweite baut sich beim Weiterspielen auf.“ Neu laden muss man nichts (bei der Sichtweite im Quelltext von Voxel Tools gelesen, nicht ausprobiert).
- Vollbild: `window/size/mode=4` in `project.godot`, damit nichts flackert. Beim Start nur umschalten, wenn der Spieler „Aus“ gespeichert hat. Neue Eingabe `fullscreen` (F11), wirkt überall und stellt den Knopf mit um. Als Fenster 1280 × 720, höchstens 90 % der freien Fläche, mittig.
- Spiel nicht mehr vorne: `player.gd` öffnet bei `NOTIFICATION_APPLICATION_FOCUS_OUT` das Esc-Menü, ein offenes Fenster geht dabei zu. Nicht beim Laden, in der Pause oder hinter „Gewonnen!/Verloren“.

**Ränder:** Unter 96 Blöcke geht es nicht, so weit bleiben Dörfer geladen (`village_view_distance`). Die Karte lässt sich seit 1.3 „Sichtweite + `map_camera.view_extra`“ weit schieben und lädt den Boden dafür selbst nach, `_terrain.max_view_distance` (512) deckelt nichts mehr: dort ist nichts zu tun. Bei 60 Grad rutscht das Werkzeug aus dem Bild: Knoten zwischen Kamera und `_hand` (`player.gd:462`) mit `scale.z = tan(40°) / tan(Blickfeld / 2)`. `tools/schauen.sh:13` und `tools/bedienen.sh:10` brauchen `--windowed`, `tools/pruefen.sh:13` startet dann im Vollbild (auf neue Fehlerzeilen achten). Für Aufgabe I: F11 darf nicht das Esc-Menü öffnen.

**Bewusst nicht:** PC automatisch einstufen, Bildschirm wählen, Ton aus im Hintergrund, Einheitenlimit (Spielregel, keine Grafik).

**Fertig, wenn**
- **2.2** Tests: jeder Wert übersteht einen Neustart, auch nach einer Änderung der Lautstärke · alte Datei nur mit `[volume]` gilt weiter · nach „nicht mehr vorne“ steht das Spiel · „Gesamt“ 0 macht den Hauptkanal stumm, über den alle laufen · Esc führt ins Menü, noch einmal Esc ins Spiel. Bilder in 1280x720 mit 100 % und 110 %.
- **2.3** Tests: 100 Bildpunkte bei 50 % drehen 12,5 Grad, Umkehren dreht andersherum, 60 und 90 Grad kommen an der Kamera an. Bilder mit Werkzeug bei 60, 80, 90 Grad.
- **2.4** Tests: Spieler geht vor Stufe, Stufe vor `settings.json` · Stufen nennen nur bekannte Werte · keine Sichtweite unter `village_view_distance`. Bilder einer Stelle mit allen Stufen, kleinster und größter Einstellung. Sichtweite im laufenden Spiel hoch und runter: kein Loch im Boden.
- Anpassen: `test_sounds.gd:204` (erwartet heute, dass auch Unverändertes gespeichert wird) und `:246`, `test_data.gd:394`, `test_world.gd:296`, `GAME_DESIGN.md:239, 426, 435`, `tools/bau/anleitung.txt:124, 333`.

**Entschieden:** „Exklusives“ Vollbild, läuft gleichmäßiger, kann bei Alt+Tab kurz schwarz werden (zurück: `mode=3`) · Größe nur 80 bis 110 %: darunter wird Schrift kleiner als 1,7 % der Bildhöhe, darüber passen Klassenwahl und Inventar nicht (zurück: erst diese Fenster umbauen) · „Niedrig“ ohne Schatten, damit es auf schwachen PCs sicher hilft (zurück: ein Wort in den Daten) · Lautstärke nicht mehr direkt im Esc-Menü (zurück: Regler dort wieder einsetzen).

## C · 2.5, 2.6 Seite „Steuerung“ und Umbelegen

**Ziel:** Jede Taste auf einen Blick, mit zwei Handgriffen umgelegt. Danach nennen alle Texte die neue Taste.

**2.5 Seite:** dritter Reiter, ohne Rollen (Probe gezeichnet, passt). `data/controls.json`: je Eingabe Name, Gruppe, Geltung, fest, halten, dazu die deutschen Tastennamen. Eine neue Eingabe braucht dort nur eine Zeile. Name 184, Taste 160 Punkte breit, Zeile 27 hoch (schmale Knopf-Variante im Thema).
- **Figur,** zwei Spalten: Vorwärts W · Rückwärts S · Nach links A · Nach rechts D · Springen Leertaste · Abbauen, schlagen Linke Maustaste · Block setzen Rechte Maustaste · Benutzen E · Bauen B · Ansicht wechseln V · Fähigkeit 1 Q · Fähigkeit 2 C · Fähigkeit 3 T ‖ Inventar I · Forschung R · Magie M · Klasse K · Karte Tab · Menü, zurück Esc (fest) · Vollbild F11 (fest) · Voriges Feld Mausrad hoch · Nächstes Feld Mausrad runter · Stapel nehmen Linke Maustaste (fest) · Ein Stück nehmen Rechte Maustaste (fest). Darunter „Schnellleiste“ mit neun kleinen Knöpfen 1 bis 9.
- **Karte:** Verschieben „wie Laufen“ · Links drehen Q · Rechts drehen E · Näher heran Mausrad hoch · Weiter weg Mausrad runter
- **Leute befehlen:** Auswählen Linke Maustaste (fest) · Befehl geben Rechte Maustaste (fest) · Folgen an/aus F · Angreifen G · Freigeben X

Feste Tasten stehen als Schrift da: Esc, F11 und die Maus in Fenstern und Karte, 6 von 42. Die übrigen 36 sind umbelegbar. Bis 2.6 sind alle Tasten Schrift.

**Tastennamen:** `scripts/ui/controls.gd`, `class_name Controls`. Gespeichert wird die Lage der Taste, angezeigt, was darauf steht (`DisplayServer.keyboard_get_label_from_physical`), auf Deutsch: Leertaste, Umschalt, Strg, Eingabe, Rücktaste, Pfeil hoch, Bild runter, Entf, Pos1, Num 1, Mittlere Maustaste, Maustaste 4. **Falle:** Ohne Bildschirm meldet dieser Aufruf jedes Mal einen ERROR, `pruefen.sh` würde rot: bei `DisplayServer.get_name() == "headless"` die Lage selbst nehmen. Die Kästchen der Fähigkeiten sind 48 breit, dort Kurzformen (Leer, Ums, M1, M4).

**2.6 Umbelegen**
1. Klick auf eine Taste: Sie zeigt „Taste drücken …“, die Hinweiszeile „Neue Taste oder Maustaste drücken. Esc oder ein Klick daneben: abbrechen.“
2. Die nächste Taste gilt sofort und wird gespeichert (`[keys] inventory=74`; unter 32 ist es eine Maustaste): „Inventar liegt jetzt auf J.“ Die linke Maustaste zählt nur mit der Maus auf dem wartenden Knopf.
3. Schon vergeben: **tauschen** und sagen: „Inventar liegt jetzt auf R, Forschung dafür auf I.“ So bleibt nichts ohne Taste. Trifft es zwei (Q in Figur und Karte), tauschen beide.
4. Geht kein Tausch, bleibt alles, wie es war. Feste Taste: „F11 ist fest für Vollbild.“ Stößt die alte Taste beim anderen wieder an: „R ist schon für Forschung vergeben. Lege zuerst Forschung um.“
5. „Vorgabe wiederherstellen“: `[keys]` löschen, `InputMap.load_from_project_settings()`: „Alle Tasten sind wieder wie am Anfang.“

**Doppelt ist nur, was zugleich gilt.** **Überall:** Laufen, Karte, Forschung, Magie, Klasse, Freigeben, Menü, Vollbild. **Karte:** Drehen, Näher, Weiter, Auswählen, Befehl geben. **Inventarfenster:** Stapel nehmen, Ein Stück nehmen. **Figur:** alles übrige, auch Folgen und Angreifen. Die letzten drei stoßen nur mit sich selbst und mit „überall“ zusammen, Q für Fähigkeit 1 und für Links drehen bleibt also richtig.

**Ränder**
- Umschalt, Strg und Alt sind eigene Tasten und werden gespeichert. Kombinationen wie Strg+K gibt es nicht: Sonst löst Strg+K auch K aus, oder W geht nicht, solange jemand Umschalt hält (beides nachgeprüft).
- Mausrad auf etwas, das man hält (Laufen, Springen, Abbauen, Karte drehen): „Das Mausrad geht hier nicht, diese Taste muss man halten können.“ Windows-Taste: „Diese Taste gehört Windows.“
- Unsinn, Unbekanntes oder feste Eingaben in der Datei: überspringen. Legt ein Update eine neue Eingabe auf eine Taste, die der Spieler vergeben hat, gilt seine Wahl, beide zeigen „(doppelt)“.
- In `_input` fangen und das Ereignis verbrauchen, sonst schaltet F11 um oder Esc schließt das Fenster. F11 wirkt darum erst in `_unhandled_input`. Liegt „Inventar“ auf einer Maustaste, schließt sie das Fenster nicht, solange die Maus darüber steht. Esc geht immer.

**Texte ohne feste Taste,** 22 Stellen: Platzhalter wie `{map_view}`, `Controls.fill` setzt den Namen ein. `hud.gd:147, 202` · `abilities.gd:70` · `hero.gd:104` · `ability_slot.gd:41` und `research_tree.gd:180` (über `hero.gd:15`) · `research_tree.gd:16` · `train_window.gd:49` · `convert_window.gd:53` · `enchant_window.gd:79` · `stock_window.gd:46` · `player.gd:125` · `build_mode.gd:130, 132, 212, 214` · `map_view.gd:101, 115, 127, 197` · `crafting.gd:77` · `world.gd:225`. Umbelegt wird mitten im Spiel: Hilfezeilen beim Öffnen setzen statt in `setup`, Kästchen und Kartenzeile bei `Options.changed`. Esc und die festen Mausklicks dürfen dastehen.

**Bewusst nicht:** Gamepad, zwei Tasten je Eingabe, `ui_…`-Tasten. Strg+Zahl aus 3.4 kommt später als feste Zeile dazu.

**Fertig, wenn**
- **2.5** Test: jede Eingabe aus `project.godot` steht genau einmal auf der Seite, mit der Taste aus `InputMap`; Seite höchstens 1152 × 648. Bilder in 1280x720, 1920x1080 und mit 110 %.
- **2.6** Tests, Eingaben über `Input.parse_input_event`: umlegen, speichern, `InputMap` frisch laden, neue Taste wirkt, alte nicht · Tausch, Ablehnung, Mausrad, Esc, Klick daneben, Vorgabe, kaputte Datei · keine feste Taste in sichtbaren Texten (Skripte, Szenen, Daten). Bild während „Taste drücken …“. Einmal mit deutscher Tastatur prüfen (`setxkbmap de`): Y und Z richtig herum. In `tools/bau/anleitung.txt:342` ein Satz, wo man Tasten ändert.

**Entschieden:** Tauschen statt ablehnen (zurück: Schritt 3 streichen) · keine Kombinationen, der Hinweis im Fahrplan ließe auch sie zu (zurück: Zusatztasten mitspeichern und überall genau vergleichen) · Maus in Fenstern und Karte fest, damit sich niemand aussperrt (zurück: „fest“ in den Daten löschen).

**Ideen, nicht bauen:** Menüs ganz ohne Maus bedienbar · Oberfläche bis 150 % für Leute, die schlecht sehen · Wackeln und Blitze abschaltbar.
