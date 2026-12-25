# Bauauftrag Etappe 5: Oberfläche aus einem Guss (5.1, 5.3, 5.4, 5.5, 5.6)

Für Bauer (**B**) und Grafiker (**G**). Grundlage: `p66` (f98ba11). Vorher drin sein müssen 2.7, 3.1 bis 3.4 und 4.1: Schritt 1 fasst dieselben Fenster an, die Bühne braucht das Licht. Der Grafiker kann **sofort** anfangen.
Skizze: `entwurf_5_skizze.jpg`. Maße in Punkten der Grundgröße 1280 × 720. Jedes Fenster passt auch in 1152 × 648 (Oberfläche 110 %), es ist also höchstens **1128 × 624** groß.
„Annahme“ heißt: nicht gemessen, der Messweg steht dabei. `entwurf_5_skizze.jpg` zeigt alle Fenster maßstäblich. Wo sie abweicht, gilt der Text. Weitere Anlagen: Abschnitt 8.

**Ziel der Etappe:** Wer das Spiel zum ersten Mal öffnet, sieht sein künftiges Dorf und will hinein. Wer spielt, sieht auf einen Blick, was geht, was es kostet und was er schon geschafft hat.

## 1 Was für alle Fenster gilt

**So sieht es aus.** Fenster aus Dingen, die im Dorf stehen: vier Rundhölzer, an den Ecken mit Seil gebunden. Oben hängt ein blaues Tuch mit hellem Saum, links darauf das Bild des Hauses und der Name, rechts Reiter, Leben oder Punkte. Innen ruhiges, dunkles Holz. Was man drücken kann, ist ein helles Brett oder eine Kachel mit Holzrand.
Holz, Seil und Tuch kommen aus denselben Bahnen wie bei den Häusern (`tools/malen/hausblatt.py`: `stange`, `seil`, `tuch`, `brett`). **Nicht:** Pergament, Goldschnörkel, Edelsteine, Leuchtränder, Glas.

| Farbe | Wert | Wofür | Kontrast (gerechnet) |
|---|---|---|---|
| Tafel | #2b1f17 | Innenfläche der Fenster | |
| Feld | #1c140e, Rand #8f6a49 | Kacheln, Felder, Rinnen | |
| Schrift | #f4ead6 | alles Wichtige | 13,4 auf Tafel, 5,9 auf Tuch |
| leise | #c9b79c | Erklärung, Hilfezeile. Nie auf Tuch (3,6) | 8,2 |
| fehlt | #ffb060 | Warnung, fehlende Rohstoffe. Nie auf Tuch (3,9) oder hellem Brett (1,4) | 8,9, auf gesperrtem Brett 4,9 |
| erledigt | Haken #9ad672, Fläche #3f6b33 mit heller Schrift | immer mit Haken-Bild | 9,3 und 5,2 |
| Gefahr | #ff8f78 auf Feld | nur der Knopf „Ja, löschen“ (Kachel statt Brett) | über 7 |
| Gold | #ffd76a | laufendes Zeitalter, Titel der Feier | 11,6, auf Tuch 5,1 |
| Brett | #c99d66, Zeiger #e0bb86, gedrückt #a97f4e, gesperrt #54483d | Knöpfe; Schrift #2a180c, gesperrt #d2c5b2 | 6,9 · 9,4 · 4,7 · 5,2 |
| Tuch | #2f57a2, Saum #f4ead6; gewählte Kachel #264a8c | Fensterkopf, „gewählt“, Füllung der Regler | auf der Kachel: Schrift 7,2, fehlt 4,8 |

Nie Farbe allein: „gewählt“ ist blau **und** hat einen hellen Rand von 2, „erledigt“ grün **und** Haken, „fehlt“ orange **und** Worte. Das heutige Grün für „gewählt“ fällt weg.

**Schriften** (SIL Open Font License 1.1, kein geschützter Schriftname, alle Zeichen äöüÄÖÜß„“–…·×° sind drin). Die Dateien liegen samt `LICENSE` in `/tmp/claude-0/s/404036693778/scratchpad/bau/p80_arbeit/schriften/aus/`:
- Überschriften: **Grenze ExtraBold** (`grenze-latin-800-normal.woff2`, 15 KB). Kantig, wie mit dem Messer geschnitzt, ohne den Beigeschmack einer Frakturschrift.
- Lesetext: **Signika** 500, fett 600 (`signika-latin-500-normal.woff2`, `…-600-…`, je 24 KB). Für Schilder gemacht: klare 1, l und I. In Größe 17 so groß wie die heutige in 16 und trotzdem 5 bis 6 % schmaler.
- Größen: Text und Knöpfe 17, große Knöpfe 19, leise 15, Hilfezeile und Namen auf Kacheln 14, Zahlen am Preis 13 (kleinste), Fenstertitel 26, Spalten 20, Spielende 52. „→“ fehlt in beiden Schriften und wird überall ein Bild.

**Bauteile (B), damit kein Fenster mehr sein eigenes Aussehen baut** (alle in `scripts/ui/`)

| Datei | Was | Ersetzt |
|---|---|---|
| `sharp_box.gd` | `SharpBox extends StyleBox`, fertig und geprüft in `entwurf_5_sharp_box.gd.txt`: ein Neun-Felder-Rahmen aus einem dreifach feinen Bild. Innenabstände in `theme.tres` immer ausdrücklich setzen | `StyleBoxTexture` (zeichnet 1 : 1, über 720p unscharf) |
| `window_frame.gd` | `WindowFrame extends PanelContainer`, `static func open_in(window, title, picture = null)`: dunkler Grund (lässt Klicks durch wie heute), Mitte, Rahmen, Tuchkopf 44 hoch. Felder `title`, `head` (rechts im Kopf), `body`, `foot` (Hilfezeile). Innen frei: seitlich 26, oben 56 (ohne Tuch 26), unten 24 (in der Probe vom 25.12.2026 waren es 20, 52, 20: Die Schrift klebte am Rundholz). Was sein Maß fest gerechnet hat (Forschung 1068 breit), wird dafür außen 12 breiter; die auf 764 begrenzten Fenster geben innen 12 her. Dazu die Farben als Konstanten: `MainMenu.WARNING_COLOR` und `ResearchTree.COLOR_DONE` ziehen hierher, auch `guide_card.gd` benutzt sie | den gleichen Aufbau in 11 Fenstern |
| `cost_row.gd` | `CostRow extends HBoxContainer`, `show_cost(cost, have: Callable, points := 0)` | `BuildMode.cost_text` überall, wo ein Preis auf einem Knopf steht. Sätze („Es fehlen: 12 Holz“) bleiben Text |
| `picture_button.gd` | `PictureButton extends Button`: Bild, Name, Preis oder Grund, stehend oder liegend | Textknöpfe in Bauleiste, Ausbilden, Forschung, Klasse, Runentisch |

**Regeln**
- Preis: Bild und nötige Zahl. Im Kasten über der Bauleiste steht bei Mangel „2/5“. Auf Kacheln wird die Zahl orange, in Worten steht es im Kasten oder in der Infozeile.
- Hilft Geld allein nicht, steht statt des Preises der Grund, z. B. „Braucht Bronzewerkzeug“. In der Forschung bleibt der Preis stehen, weil man damit plant.
- Kacheln werden nur neu gebaut, wenn sich ändert, **welche** es gibt. Sonst nur Zahlen ändern: Ein Neubau verschluckt den Klick.
- Im Spiel behalten alle Knöpfe `FOCUS_NONE` (Leertaste springt). Auf dem Startbildschirm geht alles auch mit Pfeiltasten und Enter, der gewählte Knopf hat den hellen Rand.
- Tasten nur als Platzhalter (`Controls.fill`). In diesem Text steht ihr Name in geschweiften Klammern.
- Umrandete Schrift gibt es nur noch über dem 3D-Bild (Typ `HudLabel`), in Fenstern verklebt sie die Buchstaben.
- **Kasten „Nächster Schritt“ (2.7):** Seine Regel bleibt, hinter Fenstern, die ihn berühren, ist er weg. Damit man ihn beim Herstellen lesen kann, sind Rezepte, Lager und Gebäude-Fenster höchstens 764 breit: In 1280 bleiben 10 Punkte frei. Bei „Größe der Oberfläche“ 110 % (1152 breit) reicht das nicht, dort verschwand der Kasten bei offenem Inventar (Fund der Prüfung vom 25.12.2026). Darum rückt `WindowFrame` nach links, wenn es den sichtbaren Kasten berühren würde, höchstens bis 12 Punkte vor den linken Rand: Daneben ist auch dann Platz für 880. `WindowFrame` muss der erste `PanelContainer` im Fenster sein, daran erkennt ihn `guide_card.gd`.

## 2 Punkt 5.3: Schrift, Knöpfe, Regler, Bilder, Kosten

**Ziel:** Jedes Fenster sieht aus wie ein Stück aus dem eigenen Dorf. Was etwas kostet, sieht man, statt es zu lesen.

**Was man sieht**
- **Bauleiste** (Karte und Bau-Modus): je Gebäude eine Kachel 110 × 92, Bild 48, Name 14, Preis mit Bildern 14 und Zahlen 13. Rechnung: Drei Preise sind höchstens 102 breit, elf Kacheln 1250. In 1280 passen alle 11 in eine Reihe, in 1152 in zwei (10 und 1). Heute sind es drei Reihen Text.
- **Kasten über der Bauleiste** beim Zeigen, 600 breit: Name (fett 19), rechts der Preis mit Bildern 20, darunter die Beschreibung, zuletzt orange „Es fehlen: 3 Bronze“.
- **Ausbilden** (Gebäude-Fenster aus 3.1, 600 breit): eine Kachel je Einheit, 132 × 128, Brustbild 64, vier je Reihe. **Klick auf die Kachel = ausbilden.** Gesperrte sind blass (45 %) und tragen den Grund. Gilt ein Grund für alle („Kein Platz (14 von 14) – bau eine Hütte“), steht er einmal orange unter den Kacheln. Alle anderen Zeilen und Knöpfe aus 3.1 bis 3.4 bleiben. Rechnung: sieben Einheiten in zwei Reihen, das Fenster wird rund 520 hoch.
- **Runentisch:** links die Gegenstände als Felder (48) mit Namen, rechts je Verzauberung eine liegende Kachel 300 × 52 mit Preis, daneben der Grund.
- **Kristallschrein:** Feld „1 Kristall“, Pfeil-Bild, Feld „10 Mana“, darunter die Bilder mit „Vorhanden: 12 · 40“, Knöpfe „Umwandeln“ und „Alle umwandeln“.
- **Esc-Menü:** Tuchkopf „Menü“, Bretter 320 × 40 untereinander, Texte wie heute. **Einstellungen:** die Seiten als Reiter im Tuchkopf.
- **Regler:** dunkle Rinne, links vom Knauf blau, Holzknauf 24. **Rollbalken:** Rinne 10 mit Rundholz. **HUD:** Leben und Energie in derselben Rinne, ihre Farben bleiben, die zwei dünnen Balken am Fadenkreuz auch. **Trennlinie:** eingeschnittene Kerbe, zwei Punkte, kein Bild. **Taste** (`KeyButton`): Kachel.

**Was der Grafiker macht**
1. `assets/fonts/`: die drei Schriftdateien und `OFL.txt` mit beiden Urheberzeilen im Wortlaut der `LICENSE`-Dateien („Copyright 2019, The Grenze Project Authors …“, „Copyright 2018 The Signika Project Authors …“).
2. **Rahmenbilder** in `assets/ui/`, **dreifach** gemalt, mit Verkleinerungen (`mipmaps/generate=true`). „Fest“ = Punkte, die an den vier Seiten nicht gestreckt werden. Dazwischen keine Äste, Punkte oder deutlichen Streifen: Auf hohen Knöpfen werden sie breitgezogen (Probe).

| Datei | Bild | Fest | Inhalt |
|---|---|---|---|
| `frame` | 288 × 288 | 36 rundum | vier Rundhölzer, 14 dick, Ecken 36 × 36 mit drei Windungen Seil, innen Tafel, fast glatt |
| `head` | 288 × 132 | 28, 6, 28, 10 | Tuch 44 hoch über dem oberen Rundholz, heller Saum unten, an beiden Enden eine Falte |
| `board`, `board_hover`, `board_pressed`, `board_disabled`, `board_chosen` | 144 × 132 | 12, 10, 12, 14 | Brett mit Fase und dunkler Unterkante 4; gedrückt 2 tiefer; `chosen` = Tuch über dem Brett, heller Rand 2 |
| `field`, `field_hover`, `field_chosen`, `field_done`, `field_disabled`, `field_magic` | 144 × 144 | 8 rundum | vertieftes Feld, Holzrand 2; Zeiger heller Rand; `chosen` #264a8c, `done` #3f6b33, `magic` Rand #a666ff |
| `groove`, `fill`, `thumb` | 144 × 48, 144 × 48, 48 × 144 | 5 rundum | Rinne, Tuchblau mit heller Oberkante, Rundholz senkrecht |
| `knob`, `check`, `lock`, `arrow`, `points`, `energy`, `heart` | 96 × 96 | – | Holzknauf, Haken, Schloss, Pfeil nach rechts, **Forschungspunkt** (kleiner Denkstein mit goldener Spirale, wie an der Denkerhütte), Blitz, Herz |
| `banner` | 1680 × 600 | – | Tuch 560 × 200 an einem Rundholz, Saum, unten drei Zacken (Feier, 5.5) |
| `ornament` | 1560 × 84 | – | Seil 520 × 28 mit zwei Knoten und einer Holzscheibe mit Sonne, ohne Buchstaben (5.1) |

3. **Bilder** in `assets/icons/`: 11 Häuser (`buildings/`), 9 Einheiten (`units/`), 5 Klassen (`classes/`), je 256 × 256, durchsichtig, mit Verkleinerungen. **Nicht malen, aus den eigenen Modellen aufnehmen:** `entwurf_5_bilder.jpg` zeigt die Probe, Gesichter und Häuser sind noch bei 40 Punkten klar. Das Skript wird `tools/malen/aufnahme.gd` (Vorlage: `entwurf_5_aufnahme.gd.txt`), nach neuen Modellen läuft es einfach noch einmal. Noch zu bessern: Häuser auf 92 % des Bildes zuschneiden (heute füllen sie 60 bis 70 %); Speerspitze und Raketenwerfer müssen ganz im Bild sein.

**Was der Bauer macht:** Bauteile, `theme.tres` (Button, ChoiceButton, KeyButton, TileButton, TabButton, HSlider, VScrollBar, HScrollBar, ProgressBar, PanelContainer, WindowHead, TooltipPanel, TooltipLabel, HSeparator, VSeparator, Label, QuietLabel, TitleLabel, HudLabel), alle Fenster auf `WindowFrame`, dazu `"icon"` in den Daten (`ItemSlot.icon_of(entry)` liest das schon):
`buildings.json`: `"icon": "icons/buildings/hut"` · `units.json`: `"icon": "icons/units/clubman"` · `classes.json`: `"icon": "icons/classes/mage"`. Die vier Kenney-Bilder in `assets/ui/` werden gelöscht, `CREDITS.md` und `lizenzen.txt` angepasst.
Falle: Den Knauf zeichnet Godot selbst in voller Bildgröße (96 statt 24). Beim ersten Laden des Themes einmal eine `ImageTexture` mit `set_size_override(24 × 24)` einsetzen (in der Probe so scharf wie `SharpBox`).
Text in 2.7, Schritt „Ersten Soldaten ausbilden“, neu: „Klick in der Karte [{map_view}] deine Kaserne an und dann den Keulenkämpfer.“
**Dateien:** neu die vier Bauteile. `theme.tres`, `hud.tscn`, `hud.gd` (`_rebuild_build_bar`, `_show_about`, `about_text`), alle Fenster in `scripts/ui/`, `guide_card.gd`, `item_slot.gd` (`make_style`), `ability_slot.gd`, `data/guide.json`.
**Tests**
- `test_theme.gd` (neu): Jeder Typ oben hat eigenes Aussehen aus `theme.tres`. Alle Buchstaben aus `data/*.json` und „äöüÄÖÜß„“–…·×°“ sind in allen drei Schriften. Die Mitte jedes Knopfbildes hat zur Schrift darauf mindestens 4,5 : 1.
- `test_data.gd`: Jedes Gebäude, jede Einheit und jede Klasse hat ein Bild, mindestens 256 × 256, mit Verkleinerungen.
- `test_cost_row.gd` (neu): 12 von 20 Holz gibt Orange, danach 20 im Vorrat gibt die Schriftfarbe, ohne dass die Kachel neu gebaut wird.
- Angepasst: `test_all_windows_share_one_look`, `test_build_bar_wraps…` (11 Kacheln in höchstens zwei Reihen in 1152). `test_screen.gd` bleibt grün und prüft neu: Rezepte, Kaserne und Lager berühren den Kasten „Nächster Schritt“ nicht, weder in 1280 × 720 noch in 1152 × 648 (`test_windows_that_touch_the_card_hide_it` entsprechend ändern).

**Fertig, wenn:** Bilder von Esc-Menü, Schmiede, Kaserne, Karte und Einstellungen in 1280 × 720 bei 80, 100 und 110 % ohne graues Standardteil und ohne abgeschnittenen Text · eine Fensterecke und ein Knopf in 3840 × 2160 sind scharf · Tests grün.
**Bewusst nicht:** neues HUD-Layout, andere Farben je Volk, Bilder für Verzauberungen, Gruppen in der Bauleiste (erst ab 20 Gebäuden nötig, siehe 7.7).
**Entschieden:** Ausbilden durch Klick auf die Kachel, wie in der Bauleiste (zurück: `PictureButton` liegend und ein Knopf daneben) · Bilder aufnehmen statt malen (zurück: PNG unter gleichem Namen ersetzen) · eigener Rahmen-Zeichner für Schärfe (zurück: `StyleBoxTexture` mit einfach feinen Bildern).

## 3 Punkt 5.4: Forschung, Rezepte und Lager ohne Schieben

**Ziel:** Ein Blick genügt: Was kann ich erforschen, was herstellen, was liegt im Lager?
### Forschung, Magie, Klasse (`research_tree.gd`)
- **Reiter im Tuchkopf:** „Forschung“, „Magie“, „Klasse“, „Ziele“ (ohne Klasse drei). Ein Klick wechselt die Seite, die Tasten bleiben. Alle vier Seiten sind gleich groß (1128 × 624), sonst springen die Reiter unter der Maus weg. Rechts im Kopf: Forschungspunkt-Bild und Zahl, bei „Magie“ dazu Mana und Kristall mit Bild, bei „Klasse“ „Freie Klassenpunkte: 2“.
- **Eine Spalte je Zeitalter**, jede ein vertieftes Feld mit Überschrift (Grenze 20): laufendes gold, erreichte hell mit Haken, künftige leise mit Schloss. Bei „Klasse“ sind es die Stufen 1, 4 und 6.
- **Kästchen** (liegende Kachel): Bild 36, Name 15, darunter der Preis (Bild 14, Zahl 13, zuerst die Forschungspunkte). Im Klassenbaum steht dort bei einer Fähigkeit „[{ability_1}]“ mit Blitz-Bild und Energie, sonst leise „Verbesserung“. Erforscht: `field_done` und Haken. Gesperrt: Bild und Text 45 %.
- **Folgeforschung steht direkt unter ihrer Voraussetzung**, 12 eingerückt, mit einer Winkellinie. Linien aus der Nachbarspalte laufen im Zwischenraum (20 breit), jede Quelle in eigener Spur im Abstand 4. Über mehr als eine Spalte geht heute keine Voraussetzung. Käme eine, nennt sie nur die Infozeile.
- **Aufsteigen** ist das oberste Kästchen der **nächsten** Spalte, als Brett mit „Aufsteigen“ und dem Preis. Fehlt eine Forschung, steht dort „Braucht Steinwerkzeug“. Beim Zeigen: „Aufsteigen: Bronzezeit (Es fehlen: 40 Holz)“ oder „(bereit zum Aufstieg)“.
- **Infozeile** unten, immer zwei Zeilen, Text wie heute („Dorfgemeinschaft: … (Es fehlen: 12 Holz)“). Zeigt man auf nichts: „Kästchen anklicken: erforschen · {research} oder Esc: schließen“ (Klasse: „lernen“ und {class_tree}, Magie: {magic}).
- **Klasse, unterste Zeile:** links „Magier, Stufe 3 · noch 120 Erfahrung bis Stufe 4“, rechts „Punkte neu verteilen“ mit Preis oder Grund.

**Rechnung:** Baum 1068 × 502, die Spalten stehen mittig. Kästchen breit = min(240, (1068 − (n − 1) · 20) / n): bei vier Zeitaltern 240, bei fünf (7.11) 197. Alle heutigen Namen und Preise passen auch dann, erst bei sechs wäre es zu eng. Hoch: Kästchen 52, Abstand 8, Überschrift 34. **Sieben Kästchen** brauchen 446, also passen sechs Forschungen und der Aufstieg je Zeitalter. 7.7 will mindestens fünf. Der längste Infotext ist 1456 breit, zwei Zeilen reichen.
### Rezepte (`inventory_window.gd`, 764 breit, rund 484 hoch)
- **Links** (456): Raster 3 × 3 mit Feldern 48, Pfeil-Bild, Ergebnisfeld 56, daneben der Text (184 breit). Darunter Schnellleiste, zwei Reihen Inventar, Rüstung. Klicks und Hilfezeile wie heute.
- **Rechts** (252): **alle** Rezepte als Bilder, fünf je Reihe, jede Gruppe beginnt eine neue: Grundlagen, Holz, Stein, Bronze, Eisen, Pulver. Heute sind es 27 in sechs Reihen, bis zehn Reihen (50) passt das Fenster in 624. Was hier nicht geht, ist blass (45 %).
- **Zeigen** auf ein Rezept nennt links Name, Zutaten und Grund. **Klick** (Ton `selected`) legt die Zutaten blass (35 %) als Bilder ins Raster und das Ergebnis blass ins Ergebnisfeld. Der Text sagt „Eisenaxt“, „3 Eisen, 2 Stock“, orange der Grund, z. B. „Geht nur hier: Schmiede“, sonst „Es fehlen: 2 Eisen“ (gezählt werden Inventar, Hand und Raster). Ein echtes Stück verdeckt das blasse. Es wird nichts bewegt und nichts verbraucht. Zweiter Klick auf dasselbe Rezept nimmt die Wahl weg.
- Unterwegs ist das Raster 2 × 2. Braucht das gewählte Rezept mehr, erscheint das ganze, mit dem Grund „Braucht das große Raster: Werkbank …“ (Text wie heute).
- Ohne Wahl steht links: „Rezept anklicken: zeigt, wie es gelegt wird“.
### Lager (`stock_window.gd`, 496 breit)
- Ein Raster mit neun Spalten, je Sorte ein Feld mit Bild und Zahl, Reihenfolge wie in `items.json`. 43 Sorten sind fünf Reihen (252 hoch).
- **Linksklick:** ein Stapel, **Rechtsklick:** ein Stück (`inventory_select`, `inventory_one`, wie im Inventar). Ton `click`. Kein Platz: Hinweis „Inventar voll“.
- Rechts bedient dann auch dieses Fenster: In `Player._input` neben `inventory_window` ausnehmen, sonst schließt der Rechtsklick es, wenn „Benutzen“ dort liegt.
- Infozeile beim Zeigen: „Bretter: 120 im Dorf, 14 bei dir“. Hilfezeile: „Linksklick: Stapel nehmen · Rechtsklick: ein Stück · {interact} oder Esc: schließen“. Leer: „Der Vorrat ist leer.“

**Daten:** `recipes.json`: jedes Rezept bekommt `"group"`, nur zum Ordnen (Bretter, Stock, Pfeile: „Grundlagen“; Bogen: „Stein“; Kugeln, Pistole, Maschinengewehr, Rakete, Raketenwerfer: „Pulver“; sonst das Material). Reihenfolge = erstes Auftreten in der Datei.
`techs.json`, `"icon"`: stone_tools `items/stone_pickaxe` · fire `items/flint`, sobald es sie gibt (4.2) `items/torch` · paths `abilities/storm_run` · baskets `items/leather_pouch` · scaffolding `items/planks` · community `icons/buildings/hut` · smelting `icons/buildings/smelter` · bronze_tools `items/bronze_pickaxe` · iron_working `icons/buildings/bloomery` · iron_tools `items/iron_pickaxe` · rune_lore `icons/buildings/crystal_shrine` · rune_lore_2 `icons/buildings/rune_table` · rune_mastery `items/mana` · firearms `items/pistol` · machine_guns `items/machine_gun` · rocketry `items/rocket_launcher`.
`classes.json`: Eine Fähigkeit hat ihr Bild schon, aber ohne Ordner (`"ability": {"icon": "fireball"}`): `AbilitySlot` bekommt dafür `static func icon_of(ability)`, der Baum benutzt sie mit. Eine Verbesserung mit einem Wert wie `"fireball.radius"` bekommt von selbst das Bild ihrer Fähigkeit. Nur diese 15 brauchen `"icon"`: hot_ovens `icons/buildings/smelter` · wide_mind, inner_calm, second_wind, reserves `ui/energy` · tough_heart `ui/heart` · strong_arms `items/stone_axe` · rock `items/iron_armor` · quick_blade `items/iron_sword` · tool_care `items/iron_pickaxe` · long_arm `items/bronze_shovel` · thrifty `items/arrow` · sharp_eye `items/crystal` · quick_hands `items/pistol` · master_archer `items/bow`.
**Was der Bauer macht:** `layout()` neu (Spalte = Zeitalter, darin erst die Voraussetzung, dann ihre Folgen; zwei Voraussetzungen in derselben Spalte: unter der letzten), `node_rect()` für Lage und Größe, `line_points` mit den neuen Maßen. `Crafting.ingredients_text` ersetzt `pattern_text`. `ItemSlot.show_ghost(item_id, items)`. Reiter: `static func tabs(current, has_class)`, Signal `page_chosen(id)` an `player.gd`, das ruft `_set_window` mit Fenster und Schließ-Taste. **Grafiker:** nichts Neues.
**Dateien:** `research_tree.gd`, `player.gd`, `inventory_window.gd`, `crafting.gd`, `item_slot.gd`, `stock_window.gd`, `recipes.json`, `techs.json`, `classes.json`.
**Tests**
- `test_research_tree.gd`: Für Forschung, Magie und alle fünf Klassen liegen alle Kästchen in 1068 × 502, keine zwei überlappen, keine Linie läuft durch ein fremdes Kästchen. Dasselbe mit erfundenen Daten: fünf Zeitalter mit je sechs Forschungen und dem Aufstieg.
- `test_screen.gd`: In 1152 × 648 ist in Forschung, Schmiede und Lager kein Rollbalken sichtbar, auch mit 43 Sorten zu 9999.
- `test_inventory_window.gd`: 27 Rezeptfelder liegen im Fenster. Klick auf „Steinaxt“ zeigt die blassen Zutaten an den richtigen Stellen, das Inventar bleibt gleich, ein echtes Stück verdrängt das blasse. Unterwegs zeigt ein großes Rezept neun Felder und den Grund.
- `test_stock_window.gd`: Links nimmt einen Stapel, rechts ein Stück, bei vollem Inventar nichts.
- `test_data.gd`: Jede Forschung und jeder Knoten im Klassenbaum löst ein Bild auf, jedes Rezept hat eine Gruppe.

**Fertig, wenn:** Bild aller Reiter und der Schmiede in 1280 × 720 und 1152 × 648 ohne Rollbalken · 27 Rezepte sichtbar · Zutaten blass im Raster · Tests grün.
**Bewusst nicht:** Zutaten von selbst legen, Suchfeld, Sortieren, Abliefern aus dem Rucksack (unnötig: Bezahlt wird immer auch daraus), Zoomen im Baum.
**Entschieden:** Rezepte nach Material statt nach Art, weil man denkt „ich habe jetzt Bronze“ (zurück: `"group"` ändern) · schmales Rezepte-Fenster ohne Überschriften, damit „Nächster Schritt“ daneben lesbar bleibt (zurück: breiter bauen) · Aufstieg als Kästchen im Baum (zurück: eigene Zeile wie heute) · Lager ohne zweites Raster, die Infozeile sagt, was man bei sich hat.

## 4 Punkt 5.5: Zeitalter-Feier und Seite „Ziele“

**Ziel:** Der größte Schritt im Spiel fühlt sich auch so an, und man weiß immer, was es noch zu holen gibt.
### Die Feier, Schritt für Schritt
1. Klick auf „Aufsteigen“: Das Fenster schließt, die Maus gehört wieder der Figur (oder der Karte).
2. Ton `new_age` (vorhanden). Oben in der Mitte (Oberkante 104) rollt in 0,45 Sekunden ein Banner auf, 560 × 200: Nur ein Ausschnitt wächst, nichts wird gestaucht. Es endet bei 304, über dem Fadenkreuz (360, in 1152 × 648: 324), und lässt den Kasten aus 2.7 frei (der beginnt in 1152 bei 904, das Banner endet bei 856).
3. Darauf hell „Ein neues Zeitalter“ (15), groß und gold „Bronzezeit“ (Grenze 48), dann drei Zeilen (17) mit Bild 24.
4. Nach 10 Sekunden rollt es in 0,3 Sekunden ein. Klicks gehen durch, Esc hält es mit dem Spiel an. Die drei Zeilen stehen danach weiter auf der Seite „Ziele“.
- Unten kommt wie heute „Meilenstein: Bronzezeit erreicht! +20 Forschungspunkte“. Die Zeile „Stufe 4 erreicht! …“ samt Ton **wartet**, bis das Banner weg ist: Jeder Erfolg bekommt seinen Augenblick, und nichts überdeckt sich.
- Endet das Spiel mit dem Aufstieg (Modus „Schnell“), kommt nur das Siegfenster: `_check_end` hängt an `changed` und ist schon gelaufen, wenn `research_tree` sein Signal `advanced` schickt. Ist es dann offen, bleibt es dabei. Steigt der Gegner auf, kommt nichts.

**Texte** (`ages.json`, je Zeitalter `"icon"` und `"news"` mit genau drei Zeilen; die längste ist 446 von 472 breit):
```json
"bronze_age": {"icon": "items/bronze", "news": [
	{"icon": "items/copper_ore", "text": "Kupfer und Zinn abbauen. Die Stein-Spitzhacke reicht."},
	{"icon": "icons/buildings/smelter", "text": "„Schmelzen“ erforschen: Die Schmelze macht Bronze."},
	{"icon": "icons/buildings/smithy", "text": "„Bronzewerkzeug“: Schmiede, Rüstung, Speerträger."}]},
"iron_age": {"icon": "items/iron", "news": [
	{"icon": "items/iron_ore", "text": "Eisenerz abbauen. Dazu brauchst du die Bronze-Spitzhacke."},
	{"icon": "icons/buildings/bloomery", "text": "„Eisenverhüttung“: Rennofen und Bogenschützen."},
	{"icon": "items/crystal", "text": "„Eisenwerkzeug“: Schwertkämpfer, dann Kristalle und Magie."}]},
"powder_age": {"icon": "items/gunpowder", "news": [
	{"icon": "items/sulfur", "text": "Schwefel abbauen. Die Bronze-Spitzhacke reicht."},
	{"icon": "icons/buildings/powder_mill", "text": "„Schusswaffen“: Pulvermühle und Pistolenschützen."},
	{"icon": "items/rocket_launcher", "text": "Danach „Dauerfeuer“ und „Raketentechnik“."}]}
```
(Steinzeit: nur `"icon": "items/flint"`.)
### Die Seite „Ziele“ (vierter Reiter, `goals_window.gd`, schließt mit {research} oder Esc)
- Oben die drei Zeilen des laufenden Zeitalters nebeneinander: „Neu in der Bronzezeit:“ (in der Steinzeit nichts).
- Darunter drei Spalten, je 346 breit: „Dorf“, „Rohstoffe“, „Kampf und Magie“. Je Ziel 44 hoch: links Haken oder leeres Feld, Name, rechts Forschungspunkt-Bild und „+10“, darunter leise die Beschreibung (14). Vor den Punkten der Stand „12/50“, nur bei `people`, `block` und `enemy`.
- Rechts im Kopf: „9 von 25 erreicht“. Rechnung: Zeile oben 62, Überschrift 27, neun Ziele zu 44 und die Hilfezeile sind 510 von 552.
- In der friedlichen Welt fehlen Ziele mit `"enemy": true`, es heißt dann „… von 22 erreicht“. Die Punkte sind die des Modus (Schnell doppelt, Lang halb), aufgerundet wie bei der Gutschrift.

**Die acht neuen Ziele** (`milestones.json`, ans Ende):
```json
"people_10": {"name": "Zehn Einwohner", "description": "Zehn Leute leben in deinem Dorf.", "group": "Dorf", "trigger": {"type": "people", "count": 10}, "points": 15},
"people_40": {"name": "Vierzig Einwohner", "description": "Vierzig Leute leben in deinem Dorf.", "group": "Dorf", "trigger": {"type": "people", "count": 40}, "points": 30},
"blocks_1000": {"name": "Tausend Blöcke abgebaut", "description": "Baue mit deiner Figur tausend Blöcke ab.", "group": "Rohstoffe", "trigger": {"type": "block", "count": 1000}, "points": 20},
"first_raid": {"name": "Erster Angriff abgewehrt", "description": "Ein Angriff ist vorbei, und dein Lager steht noch.", "group": "Kampf und Magie", "enemy": true, "trigger": {"type": "raid"}, "points": 20},
"leader_down": {"name": "Anführer besiegt", "description": "Besiege den Anführer des Gegners.", "group": "Kampf und Magie", "enemy": true, "trigger": {"type": "leader"}, "points": 25},
"enemies_50": {"name": "Fünfzig Gegner besiegt", "description": "Du und deine Leute besiegen fünfzig Gegner.", "group": "Kampf und Magie", "enemy": true, "trigger": {"type": "enemy", "count": 50}, "points": 30},
"iron_armor": {"name": "Eisenrüstung geschmiedet", "description": "Stelle in der Schmiede eine Eisenrüstung her.", "group": "Kampf und Magie", "trigger": {"type": "craft", "id": "iron_armor"}, "points": 15},
"enchant_3": {"name": "Verzauberung der Stufe III", "description": "Verzaubere ein Stück bis zur Stufe III.", "group": "Kampf und Magie", "trigger": {"type": "enchant", "count": 3}, "points": 25}
```
**Rechnung:** zusammen 180 Punkte zu den heutigen 245, alle Forschungen kosten 620. 50 Gegner sind auf Mittel sechs Angriffe (4 + 6 + 8 + 10 + 12 + 14 = 54): der erste nach 20 Minuten, dann je 4 Minuten Pause und der Angriff selbst, also nach rund 50 Minuten. 40 Einwohner brauchen acht Hütten. Erfahrung für die Klasse: 180 · 4 = 720 von 10 000 bis Stufe 8.

**Die 17 vorhandenen** bekommen Gruppe und Beschreibung:
- **Dorf:** first_storehouse „Baue ein Lager.“ · first_study „Baue eine Denkerhütte.“ · bronze_age „Steige in die Bronzezeit auf.“ · iron_age „Steige in die Eisenzeit auf.“ · powder_age „Steige in die Pulverzeit auf.“
- **Rohstoffe:** first_flint „Baue Feuerstein ab.“ · first_copper „Baue Kupfererz ab.“ · first_tin „Baue Zinnerz ab. Es liegt etwas tiefer.“ · first_bronze „Die Schmelze macht sie aus Erz.“ · first_iron „Der Rennofen macht es aus Eisenerz.“ · first_crystal „Baue tief unten Kristallerz ab.“ · first_sulfur „Baue Schwefel ab.“ · first_gunpowder „Die Pulvermühle macht es.“
- **Kampf und Magie:** first_barracks „Baue eine Kaserne.“ · first_soldier „Bilde in der Kaserne jemanden aus.“ · first_mana „Wandle im Kristallschrein Kristall um.“ · first_enchant „Verzaubere etwas am Runentisch.“

**Wo gezählt und gemeldet wird (B).** Ein Zähler je Volk, für Ziele **und** Bilanz (`village.gd`):
```gdscript
var counts: Dictionary = {}  ## was in dieser Partie gezählt wurde: "enemy", "lost", "block", "raid", "leader"
func count(what: String) -> void:
	counts[what] = int(counts.get(what, 0)) + 1
	if research != null:
		research.notice(what, "", counts[what])
```
`Research.notice(type, id, count := 1)` prüft zusätzlich `count >= trigger.get("count", 1)`. Den Stand auf der Seite liefert `counts`, bei `people` `head_count()`.

| Auslöser | Stelle |
|---|---|
| `people` | `world.gd`, `_spawn_unit`, nach dem Hinstellen; dazu einmal je Volk nach dem Laden (alte Stände) |
| `enemy`, `lost` | `world.gd`, `_add_unit`: Stirbt jemand, zählt sein Volk `lost`, jedes Volk in `enemies` `enemy` |
| `leader` | `world.gd`, `_on_leader_fallen` |
| `raid` | `ai_village.gd`, `_command_soldiers`, wo `_raiding` auf `false` geht: neues Signal `raid_over`. `world.gd` zählt nur, wenn `main_building` noch steht |
| `block` | `block_interaction.gd`: `_mine_step` nach `world.remove`, und `harvest` bei Erfolg |
| `craft` | `inventory_window.gd`, `click_slot`, wenn `Crafting.craft` gelingt |
| `enchant` | `enchanting.gd`: dritte Zahl ist die erreichte Stufe |

`counts` steht im Spielstand bei jedem Volk, Vorgabe `{}`. `SaveGame.VERSION` bleibt 1. `first_soldier` gilt nur für Einheiten mit `damage` (so baut es 3.2).
**Gleiche Regeln:** Auch der Gegner bekommt die Punkte für Einwohner und besiegte Leute. Annahme: Das ändert seine Stärke kaum, weil seine Zeitalter an feste Zeiten gebunden sind. Messen mit `tools/messen/dorf.gd`: Seine Soldaten nach 60 Minuten höchstens 10 % über heute. Sind es mehr, zuerst `people_40` von 30 auf 15 senken.
**Dateien:** neu `goals_window.gd`, `age_banner.gd` (keine Funktion `close`, sonst hält `guide_card.gd` es für ein Fenster). `village.gd`, `research.gd`, `world.gd`, `ai_village.gd`, `block_interaction.gd`, `inventory_window.gd`, `enchanting.gd`, `research_tree.gd` (Signal `advanced`), `player.gd`, `hud.gd`, `ages.json`, `milestones.json`. **Grafiker:** `banner`.
**Tests**
- `test_milestones.gd` (neu): Für jede Art in `milestones.json` gibt es einen Fall, der das Ereignis **über die echte Spielfunktion** auslöst (Einheit hinstellen, Gegner sterben lassen, Block abbauen, herstellen, verzaubern, Angriff enden lassen …), danach steht das Ziel in `reached`. Der Test vergleicht seine Fälle mit den Arten in der Datei: Eine neue Art ohne Fall macht ihn rot.
- Alter Stand mit zwölf Leuten: „Zehn Einwohner“ kommt einmal nach dem Laden, beim zweiten Laden nicht mehr.
- Klick auf „Aufsteigen“: Fenster zu, Banner da, nach 11 Sekunden weg, erst dann die Stufenzeile. Modus „Schnell“: Siegfenster und kein Banner. Aufstieg des Gegners: nichts.
- `test_screen.gd`: Seite „Ziele“ mit 25 Einträgen ohne Rollbalken. Banner, Fadenkreuz und Kasten 2.7 überlappen in 1152 × 648 nicht.
- `test_data.gd`: Jedes Zeitalter ab dem zweiten hat drei Zeilen, jede passt mit der echten Schrift in 472. Jedes Ziel hat Beschreibung und Gruppe.

**Fertig, wenn:** Bild vom Banner in Figur- und Kartenansicht, Bild der Seite „Ziele“ in 1152 × 648 · `test_milestones.gd` grün für alle Arten.
**Bewusst nicht:** Spielpause bei der Feier, jubelnde Leute, Belohnung zum Abholen, Steam-Erfolge, neue Taste für „Ziele“.
**Entschieden:** Banner statt Vollbild, weil ein Angriff laufen kann (zurück: `age_banner.gd` größer) · Ziele sind die vorhandenen Meilensteine, keine zweite Liste.

## 5 Punkt 5.6: Siegfenster mit Bilanz

**Ziel:** Der Sieg fühlt sich verdient an, und die nächste Partie ist einen Klick entfernt.

**Was man sieht** (620 × 440, Rahmen ohne Tuchkopf): groß „Gewonnen!“ (gold) oder „Verloren“ (hell), der Satz wie heute, dann die Bilanz in zwei Spalten, Namen leise, Werte fett und rechtsbündig:
links „Spielzeit 1 Std 23 min“, „Zeitalter Eisenzeit“, „Besiegte Gegner 54“, „Abgebaute Blöcke 1240“, rechts „Klasse Magier, Stufe 5“, „Gegner Mittel“, „Verlorene Leute 12“.
Knöpfe untereinander, 380 × 44: **„Noch eine Partie, eine Stufe schwerer“** (Tuchblau, darunter leise „Normal, Gegner: Schwer · Dieses Spiel bleibt gespeichert“) · „Speichern und zum Startbildschirm“ · leise „Esc: weiterspielen“.
- Schon auf „Schwer“ gewonnen: „Noch eine Partie auf Schwer“. Verloren: „Noch eine Partie“ mit demselben Grad.
- Ohne Speicherplatz: „Zum Startbildschirm“, und die leise Zeile sagt nur „Normal, Gegner: Schwer“.
- Töne `won` und `lost` wie heute.

**So läuft „Noch eine Partie“:** speichern wie beim Verlassen (samt Rückfrage beim Überschreiben), Startbildschirm, dort sofort „Wähle deine Klasse“ mit gleichem Modus und neuem Grad. Platz: der erste leere, sonst derselbe. Dann steht die bekannte Warnung über den Karten, falls ein Spiel aus der Liste fällt. Scheitert das Speichern, bleibt man im Spiel wie heute.
**Regeln**
- Zahlen: `_play_time`, `research.age`, `hero.age`, `_village.counts` (`enemy`, `lost`, `block`). Gezählt wird, was die Figur selbst abbaut, auch durch Sprengen. Gegner zählen, egal wer sie besiegt. Die Figur selbst ist keiner der „Leute“.
- `Research.advance` meldet neu erst `notice("age", …)`, dann `changed`. Sonst fehlt der Bilanz im Modus „Schnell“ die Stufe, die der Aufstieg gerade bringt.
- Alter Stand ohne `counts`: Darunter steht leise „Gegner, Leute und Blöcke zählen erst seit dem Laden in dieser Fassung.“
- Wer im Esc-Menü den Grad umstellt: Es zählt der **leichteste** dieser Partie (`"easiest"` im Teil `end` des Spielstands, Vorgabe = Grad aus den Kopfdaten). Nur dann steht darunter „Gewertet wird der leichteste Grad dieser Partie.“

**Siege merken** (`scripts/world/wins.gd`): `user://siege.cfg`, je Klasse die gewonnenen Grade. Jeder Modus mit Ziel zählt, ohne Klasse zählt nichts. Geschrieben wie `Options` (`.tmp`, `SaveGame.write_file`, `move`), eine kaputte Datei gilt als leer. Ein geladener Stand mit `reported == "won"` trägt sich von selbst nach. Löschen von Spielständen ändert daran nichts. Tests schreiben in eine andere Datei.
**Tafel auf dem Startbildschirm**, unten rechts, 330 × 150, erst ab dem ersten Sieg: „Deine Siege: 3 von 15“, oben fünf Klassenbilder (40), links „Leicht“, „Mittel“, „Schwer“, in der Kreuzung der Haken oder ein leeres Feld.
**Dateien:** `end_window.gd` (`show_result(result, text, rows, again)`, `menu_requested(action)`), `player.gd` (128: Aktion durchreichen), `world.gd` (`_check_end`, `_end_text`, `_write_save`, `_restore`, `_on_menu_chosen`, `_leave`), `research.gd`, `game_session.gd` (`next`), `main_menu.gd`, neu `wins.gd`. **Grafiker:** nichts Neues.
**Tests**
- Welt starten, drei Gegner und zwei eigene Leute sterben lassen, fünf Blöcke abbauen, speichern, laden, Sieg auslösen: Die Zeilen zeigen 3, 2, 5, die Zeit, das Zeitalter und die Stufe aus der Welt.
- Sieg auf Mittel: Der Knopf führt zur Klassenwahl mit „Schwer“, gleichem Modus und einem leeren Platz. Auf Schwer bleibt es Schwer. Alle Plätze voll: Die Warnung steht da, und kein Stand verschwindet von der Platte.
- Von Schwer auf Leicht umgestellt und gewonnen: Gemerkt wird Leicht. Kaputte `siege.cfg`: leere Tafel, kein Fehler im Bericht.

**Fertig, wenn:** Bild vom Sieg und von der Niederlage, Bild vom Startbildschirm mit Tafel, Tests grün.
**Bewusst nicht:** Punktzahl, Bestenliste, Bestzeit, Bilanz in den endlosen Modi (sie enden nie).
**Entschieden:** leichtester Grad zählt, sonst stellte man kurz vor Schluss auf „Schwer“ (zurück: `GameSession.difficulty_id` benutzen) · Tafel erst ab dem ersten Sieg, davor sagt sie einem Neuen nichts (zurück: immer zeigen).

## 6 Punkt 5.1: Startbildschirm

**Ziel:** In den ersten Sekunden sieht man ein lebendiges Dorf im Abendlicht und will es selbst haben. Mit einem Klick geht das letzte Spiel weiter.

**Startseite**
- **Bühne** über den ganzen Bildschirm, darüber links ein dunkler Verlauf (#1c140e, 88 % am Rand, nach 620 Punkten 0).
- Links (x 56): **Schriftzug** aus `application/config/name` in Grenze, höchstens 520 breit und 96 hoch (Größe passt sich an, heute 76), hell, dunkler Umriss 10, Schatten 5 nach unten. Darunter `ornament` (y 138). Wird der Name geändert (8.3), ändert sich der Schriftzug von selbst.
- Ab y 176 Knöpfe 320 × 44, Abstand 8: „Weiterspielen“ (Tuchblau, nur wenn ein Stand lädt; darunter leise seine Zeile, z. B. „Normal · Gegner: Mittel · Magier, Stufe 3 · 42 min · 17.12.2026 14:03“, umbrochen, mit festem Leerzeichen vor jedem „·“) · „Neues Spiel“ · „Spielstände“ · „Einstellungen“ · „Mitwirkende und Lizenzen“ · „Beenden“. Ohne Stand ist „Neues Spiel“ tuchblau.
- Unten rechts „Version …“, darüber die Tafel der Siege. Oben rechts, wenn es ihn gibt, der Hinweis auf den Absturz (Text und Knopf wie heute, Kasten 400 breit).
- Lädt auf einem Platz der letzte Stand nicht, steht unter den Knöpfen orange: „Platz 2: Der letzte Spielstand lädt nicht. Mehr unter „Spielstände“.“

**Wege**
- „Weiterspielen“ nimmt den jüngsten ladbaren letzten Stand (nach `saved_at`), geprüft wie heute in `_play`.
- „Neues Spiel“ nimmt den ersten leeren Platz und geht gleich zur Wahl des Modus. Sind alle belegt, öffnet sich „Spielstände“ mit der Zeile „Alle drei Plätze sind belegt. Wähle, wo das neue Spiel hin soll.“
- „Spielstände“: die heutige Liste mit allen Meldungen und Knöpfen, neu je Platz „Löschen“, unten „Zurück“. Modus, Grad, Klasse: wie heute, im neuen Rahmen.
- **Esc** geht von jeder Seite dorthin, wohin „Zurück“ führt (`_back`, ein Aufruf je Seite). Auf der Startseite tut Esc nichts. Die Einstellungen schließen sich selbst.
- Auf jeder Seite ist ein Knopf vorgewählt: der erste, bei „Löschen“ der sichere.

**Löschen:** Seite „Platz 2 löschen?“, darunter alles, was dort liegt (Zeilen wie in der Liste), dann „Danach ist der Platz leer. Zur Sicherheit bleiben die Dateien im Ordner der Spielstände liegen, das Spiel zeigt sie nur nicht mehr.“ Knöpfe „Nein, behalten“ (vorgewählt) und „Ja, löschen“. Danach unten: „Platz 2 ist jetzt leer.“ Hat ein zweites Fenster den Platz inzwischen geändert oder klappt es nicht, kommen die Sätze aus `_play`.
Technik: `SaveGame.clear(slot)` ruft erst `_recover` und legt dann **alle** Dateien des Platzes mit `_set_aside` beiseite, auch `.tmp` und `replaced_path`: Sonst holt `_recover` eine davon beim nächsten Blick zurück. Gelöscht wird nichts.

**Mitwirkende und Lizenzen:** Fenster 960 × 580, darin der Text aus `lizenzen.txt` (`RichTextLabel` ohne BBCode, `threaded`, Schrift 14, rollt mit dem Mausrad), „Zurück“. Die Datei zieht nach `assets/lizenzen.txt`, damit sie im Spiel und in der ZIP dieselbe ist: `include_filter` in beiden Abschnitten von `export_vorlage.cfg`, `tools/bauen.sh`, `CREDITS.md`.
Neu ganz oben: „=== Mitwirkende ===“ · „Idee, Regeln und Leitung: der Entwickler dieses Spiels“ · „Programm, Texte und Grafiken: mit Hilfe einer KI nach seinen Vorgaben“ · „Musik: RandomMind“ · „Töne: rubberduck, Fantozzi, qubodup, Kenney und die Free Firearm Sound Library“ · „Schriften: Grenze (The Grenze Project Authors), Signika (The Signika Project Authors)“. Einen Namen trägt nur der Besitzer ein. Die ersten zwei Zeilen sprechen für ihn: Vor dem Veröffentlichen (Etappe 8) muss er sie bestätigen.

**Die Bühne** (`scripts/ui/menu_stage.gd`, Zusammenstellung in `data/menu.json`; Probe: `entwurf_5_buehne.jpg`, Skript `entwurf_5_buehne.gd.txt`)
- Ein `SubViewport` mit eigener Welt hinter der Oberfläche: echtes Gelände (128 × 128) aus dem `WorldGenerator`, in der Mitte geebnet, mit `VoxelMesherBlocky.build_mesh` zu **einem** Netz gebaut, darauf zehn Häuser und sechs Leute aus den Modellen des Spiels. Kein `VoxelTerrain`, keine Physik, keine KI. Näher als 34 an der Mitte stehen nur die drei Bäume aus `"trees"`, sonst wächst einer vor die Kamera.
- Der `WorldGenerator` bekommt seine Block-Nummern über eine gemeinsame Funktion, die `world.gd` auch benutzt.
- Licht, Himmel und Wolken von `Daylight` (4.1): `setup` mit Sonne und Umgebung der Bühne, `hold(0.67)` = „Abend“. Die Umgebung aus `world.tscn` wird dafür eine eigene Datei, die Bühne nimmt eine Kopie. Der neue Himmel hat unter dem Horizont dessen Farbe. In der Probe war dieser Streifen noch dunkel und schimmerte zwischen den Bäumen durch.
- Die Kamera umkreist das Dorf in 240 Sekunden (1,5 Grad je Sekunde). `shift` rückt es nach rechts, damit links Platz fürs Menü ist. Wer `"to"` hat, geht zwischen beiden Punkten hin und her (1,5 Blöcke je Sekunde, 2 Sekunden Pause), die anderen spielen `"show"`.
- **Reihenfolge:** Erstes Bild: Oberfläche auf dunklem Verlauf. Dann je Bild ein Arbeitsschritt (Blöcke, Gelände, Netz, danach ein Haus je Bild, vorher mit `ResourceLoader.load_threaded_request` geladen). Ist alles da, blendet die Bühne in 0,6 Sekunden ein. Man kann sofort klicken.
- **Schonend:** höchstens 60 Bilder je Sekunde (`UPDATE_ONCE` nach Zeit), auch bei „Unbegrenzt“. Größe wie das Fenster, höchstens 1080 hoch, mal `resolution` der Grafikstufe. Auf den anderen Seiten hält sie an, das Bild bleibt stehen. Stufe „Niedrig“: ein einziges Bild. Braucht ein Bild ab Sekunde 2 über 60 Bilder im Mittel mehr als 40 ms, hält sie für immer an.
- Ohne Bildschirm (Tests) gibt es keine Bühne. Fehlt ein Modell, fehlt es auf der Bühne, das Menü geht trotzdem.
- **Ladebild:** `MainMenu.backdrop()` und `MainMenu.title()` bleiben. `backdrop()` gibt das letzte Bild der Bühne mit 55 % Schwarz zurück, sonst den dunklen Verlauf. So geht der Klick ohne Bruch ins Laden über.
```json
{"center": [-390, -560], "level": -2, "side": 128, "flat": 13, "blend": 34, "trees": [[-51, -72], [-48, -69], [-47, -71]], "time": 0.67, "haze": [34, 84],
	"camera": {"radius": 23.0, "height": 8.5, "look_up": 2.2, "fov": 45.0, "shift": -5.0, "seconds": 240.0, "start": 110.0},
	"buildings": [
		{"id": "storehouse", "at": [0.0, 0.0], "turn": 0}, {"id": "hut", "at": [-5.6, -2.6], "turn": 60}, {"id": "hut", "at": [-4.6, 4.2], "turn": 130},
		{"id": "hut", "at": [1.6, 6.6], "turn": 175}, {"id": "study", "at": [5.4, -4.4], "turn": -40}, {"id": "smithy", "at": [5.8, 2.2], "turn": -80},
		{"id": "barracks", "at": [-0.4, -6.8], "turn": 0}, {"id": "workbench", "at": [-2.6, 2.6], "turn": 20}, {"id": "smelter", "at": [9.6, -1.4], "turn": -80},
		{"id": "crystal_shrine", "at": [-9.6, 1.6], "turn": 90}],
	"people": [
		{"unit": "gatherer", "at": [-2.4, 3.6], "turn": 0, "show": "interact-right"}, {"unit": "gatherer", "at": [4.4, 5.6], "turn": 20, "show": "idle"},
		{"unit": "clubman", "at": [2.6, -5.0], "turn": 200, "show": "idle"}, {"unit": "spearman", "at": [3.4, -5.8], "turn": 210, "show": "idle"},
		{"unit": "gatherer", "at": [2.9, 1.9], "to": [2.8, -2.4]}, {"unit": "gatherer", "at": [-3.2, 0.2], "to": [-2.8, -3.2]}]}
```
**Was der Grafiker macht:** `ornament`, dann (G3) in `data/menu.json` Häuser, Leute, Bäume und Kamera setzen, bis acht Bilder rundum (alle 45 Grad) gut aussehen. **Was der Bauer macht:** alles andere.
**Dateien:** `main_menu.gd`, `loading_screen.gd`, `save_game.gd` (`clear`), `world.gd` und `world.tscn` (nur Generator und Umgebung), neu `menu_stage.gd`, `data/menu.json`, `game_data.gd` (Pfad), `assets/lizenzen.txt`, `export_vorlage.cfg`, `bauen.sh`. Anpassen: `tools/schau/helfer.gd`, `start.gd`, `fenster.gd` (Klickweg), `tools/bau/bedienen_*.txt` (Klickstellen), `anleitung.txt`.
**Tests**
- `test_main_menu.gd` (neu): Von jeder Seite führt Esc auf dieselbe Seite wie „Zurück“, am Ende auf die Startseite. Löschen: Nach „Nein“ und nach Esc ist jede Datei unverändert. Nach „Ja“ ist der Platz leer, auch beim zweiten Nachsehen und mit einer liegen gebliebenen `.tmp`, die Inhalte liegen Byte für Byte beiseite, die anderen Plätze sind gleich.
- „Weiterspielen“ nimmt von drei Ständen den jüngsten ladbaren. „Neues Spiel“ nimmt den ersten leeren Platz.
- Vorhandene Tests in `test_save.gd`, `test_screen.gd`, `test_hero.gd`, `test_program.gd` rufen `_show_slots()` ausdrücklich auf. `test_screen.gd` prüft auch Startseite, Löschen und Mitwirkende, die vollste Liste in 1152 × 648.
- `test_menu_stage.gd` (neu, ohne Bildschirm): `menu.json` nennt nur Gebäude und Einheiten, die es gibt; das Netz entsteht und hat Dreiecke.

**Fertig, wenn:** Bild der Startseite in 1280 × 720, 1920 × 1080 und 3440 × 1440 zeigt Dorf, Schriftzug und Knöpfe · acht Bilder rundum, kein Baum und kein Hügel vor der Kamera · Zeit vom Start bis zur bedienbaren Startseite höchstens 0,5 Sekunden länger als heute (vorher und nachher gemessen, gleicher Rechner) · Tests grün.
**Bewusst nicht:** eigene Musik, Tageswechsel auf der Bühne, gemaltes Logo (kommt mit 8.4), Umbenennen von Spielständen, einzelnes Löschen eines der beiden Spiele auf einem Platz.
**Entschieden:** echte Bühne statt Standbild oder Film, weil sie jedes neue Haus von selbst schöner macht und klein ist (zurück: ein Bild als `backdrop()`) · Startseite mit wenigen Knöpfen statt der drei Plätze (zurück: `_ready` ruft `_show_slots()`) · Löschen räumt den ganzen Platz.

## 7 Reihenfolge

| Schritt = 1 Commit | Wer | Braucht | Fasst an |
|---|---|---|---|
| G1 Schriften, Rahmen, Zeichen (`banner` erst bis Schritt 9, `ornament` bis Schritt 11) | G | – | `assets/fonts/`, `assets/ui/` |
| G2 25 Bilder aufnehmen | G | – | `assets/icons/`, `tools/malen/` |
| 1 Grundlage: `theme.tres`, vier Bauteile, alle Fenster im neuen Rahmen | B, **allein** | G1 | alle Fenster |
| 2 Bauleiste, Ausbilden, Runentisch, Schrein | Linie A | 1, G2 | `hud`, `train_window`, `convert_window`, `enchant_window`, `buildings.json`, `units.json`, `guide.json` |
| 3 Rezepte, dazu die Meldung `craft` | Linie B | 1 | `inventory_window`, `crafting`, `item_slot`, `recipes.json` |
| 4 Lager | Linie B | 3 | `stock_window` |
| 5 Forschungsbaum und Reiter | Linie C | 1, G2 | `research_tree`, `player`, `techs.json`, `classes.json` |
| 6 Zähler und acht neue Ziele | Linie D | 1 | `village`, `research`, `world`, `ai_village`, `block_interaction`, `enchanting`, `milestones.json` |
| 7 Siegfenster und Siege merken | Linie D | 6 | `end_window`, `world`, `research`, `game_session`, `wins`, `player` (nur Zeile 128) |
| 8 Seite „Ziele“ | Linie C | 5, 6 | `goals_window`, `research_tree`, `player` |
| 9 Feier | Linie A | 2, 8 | `age_banner`, `hud`, `player`, `ages.json` |
| 10 Bühne hinter dem heutigen Startkasten, Ladebild | Linie E | 1, 4.1 | `menu_stage`, `menu.json`, `main_menu`, `loading_screen`, `world_generator`, `world` |
| G3 Dorf setzen | G | 10 | `data/menu.json` |
| 11 Startseite, Esc, Löschen, Mitwirkende | Linie E | 10 | `main_menu`, `save_game`, `lizenzen.txt`, `tools/schau/` |
| 12 „Noch eine Partie“ und Tafel der Siege | Linie E | 7, 11, G2 | `main_menu`, `world`, `end_window` |

Nach Schritt 1 laufen A bis E nebeneinander. Nur `world.gd` (D, E) und `player.gd` (C, D) fassen zwei Linien an, an verschiedenen Stellen. Bis Schritt 12 fehlt im Siegfenster der Knopf „Noch eine Partie“. Nach Schritt 7 kommt ein frischer Spielstand mit `counts` und `easiest` nach `tests/saves/`. Jeder Schritt zieht `TECHNIK.md` mit.

## 8 Geprüft, Risiken, Anlagen

**Geprüft** (eigene Proben, nichts am Projekt geändert): Zeichen und Breiten aller Texte mit den echten Schriften, alle Kontraste gerechnet · alle 20 Bilder von Häusern und Einheiten aufgenommen · `SharpBox` in 1920 × 1080 scharf, `StyleBoxTexture` nicht · Bühne aus drei Richtungen gebaut und angesehen: Blöcke, Gelände und Netz brauchen auf dem ausgelasteten Bau-Rechner rund 1 Sekunde, mit allen Häusern rund 3.
**Nicht geprüft:** alles im laufenden Spiel, die Bühne auf einer echten Grafikkarte, das Lesen und Klicken durch einen Menschen.

**Risiken**
1. Schritt 1 fasst jedes Fenster an. Er muss allein laufen und schnell hinein, sonst gibt es Streit mit allem anderen.
2. Der neue Zeilenabstand der Schrift kann einzelne Fenster höher machen. `test_screen.gd` fängt das ab.
3. Die Bühne kann auf einer schwachen Grafikkarte zu teuer sein. Dagegen: 60 Bilder, 1080 hoch, Standbild als Rückfall.

**Anlagen** (gleicher Ordner): `entwurf_5_skizze.jpg` · `entwurf_5_bilder.jpg` · `entwurf_5_buehne.jpg` · `entwurf_5_sharp_box.gd.txt` · `entwurf_5_aufnahme.gd.txt` · `entwurf_5_buehne.gd.txt` (als `.txt`, damit Godot sie nicht mitliest).

**Ideen** (nur Vorschläge, nicht bauen): Zutaten mit einem Klick ins Raster legen, wenn alles da ist · Bestzeit je Klasse und Grad auf der Tafel der Siege · Leute jubeln beim Aufstieg.
