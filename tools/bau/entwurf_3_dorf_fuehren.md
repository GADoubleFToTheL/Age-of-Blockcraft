# Bauauftrag 3.1 bis 3.4: Dorf führen

Sechs Schritte nacheinander: **A** (3.1) → **B** (3.2) → **C1** Abreißen → **C2** Reparieren → **C3** Drehen (alle drei 3.3) → **D** (3.4). Jeder Schritt ist ein eigener Commit. Danach startet das Spiel, und der Schritt ist für sich fertig.
Zeilennummern: Stand `aeaba76`. Einstellungen (2.2 bis 2.4), Kleidung (4.3) und Häuser (4.6) verschieben sie, im Zweifel zählt der Name der Funktion.
„Punkte“ sind Bildpunkte der Grundgröße 1280 × 720. Jedes Fenster passt in **1152 × 648 Punkte** (110 % Oberfläche).
**Nichts davon ist gestartet oder gemessen, alle Zahlen sind gerechnet.** Was ich nur annehme, trägt den Vermerk (Annahme).
Bauauftrag des Spielentwerfers vom 24.12.2026. Nach dem Bau wird diese Datei gelöscht.

**Vorher nötig:** 2.5 und 2.6 (`Controls.fill`, `data/controls.json`) vor A, die eigenen Häuser aus 4.6 vor C3. A und D ändern beide `map_view.gd`: nie gleichzeitig bauen.

## Gilt für alle Schritte

- **Tasten:** Jede ist eine Eingabe in `project.godot` und eine Zeile in `data/controls.json`. Texte nennen Platzhalter wie `{interact}`, `Controls.fill` setzt sie beim Öffnen ein, nicht in `setup`. Fest dastehen dürfen nur Esc, Strg und die Maus.
- **Spielstand:** `SaveGame.VERSION` bleibt 1. Neue Felder liest das Spiel immer mit Vorgabe (Tabelle unten).
- **Gegner:** Er benutzt dieselben Funktionen, zahlt aus seinem Vorrat und bekommt nichts geschenkt.
- **Zähler** laufen mit `delta`, nie Schritte zählen (`villager.gd` lässt Schritte aus). In der Pause steht alles still.
- **Töne und Bilder:** nichts Neues. Es gibt schon `selected`, `order`, `order_attack`, `build`, `building_destroyed`, `unit_ready`, `click`. Schönere Fenster kommen mit 5.3.
- **Doku:** `GAME_DESIGN.md` (1, 2c, 7), `tools/bau/anleitung.txt` (107 bis 112, 443 bis 482, 849), neue Fallen in `TECHNIK.md`. `CLAUDE.md` bleibt, wie sie ist.

| Eingabe | Taste | Name auf der Seite „Steuerung“ | Gruppe | gilt |
|---|---|---|---|---|
| `rotate_building`, neu in C3 | `physical_keycode` 90, auf deutschen Tastaturen **Y** | Gebäude drehen | Figur, nach „Bauen“ | überall |
| `store_group`, neu in D | Strg, `physical_keycode` 4194326, **fest** | Gruppe merken (angezeigt: „Strg + Zahl“) | Leute befehlen | Karte |
| `attack_target` | G wie heute | Angreifen, vorrücken | Leute befehlen | überall, heute nur Figur |
| `hotbar_1` bis `hotbar_9` | 1 bis 9 wie heute | Schnellleiste, Gruppe aufrufen | Figur | überall, heute nur Figur |

Abreißen bekommt keine Taste, nur einen Knopf. Y liegt neben W A S D und war frei.

**Neue Zahlen in `data/work.json`** (für beide Völker, Modus-Faktoren wirken hier nicht):
```json
"recovery": { "after": 20, "share_per_second": 0.005 },
"demolish_share": 0.5,
"repair": { "calm_seconds": 10, "health_per_second": 10, "cost_share": 0.5 }
```
Gelesen über `village.planner.config`. Ohne Planer oder ohne den Eintrag (viele Tests) gibt es keine Erholung und keine Reparatur.

| Neu im Spielstand | Vorgabe bei alten Ständen | Schritt |
|---|---|---|
| Gebäude `"paid"`: bezahltes, noch nicht repariertes Leben | 0 | C2 |
| Gebäude `"turn"`: Drehung 0 bis 3 | 0 | C3 |
| Person `"group"`: Nummer der Gruppe | 0 = keine | D |

Nach D einen frischen Stand nach `tests/saves/` legen (gedrehte Kaserne, halb repariertes Lager, eine Gruppe). Alte nie löschen.

## A · 3.1 Gebäude aus der Karte bedienen

**Ziel:** Ein Klick auf mein Haus, und ich kann es bedienen. Der Gegner kommt, die Figur steckt im Stollen: Zwei Klicks, und Soldaten sind in Ausbildung.

**So läuft es ab**
1. Karte öffnen. Der Hinweis endet neu mit „…, Klick auf ein Gebäude: bedienen“ (`hud.gd:150`).
2. Linksklick auf ein eigenes Gebäude oder eine eigene Baustelle: Ton `selected`, das Gebäude-Fenster geht auf.
3. „Ausbilden“ wirkt wie vor Ort. Das Fenster bleibt offen, drei Klicks reihen drei Leute ein.
4. Esc oder `{map_view}` schließt das Fenster, man bleibt in der Karte an derselben Stelle. Erst das nächste `{map_view}` führt zur Figur, erst das nächste Esc ins Menü.
5. Ein Klick **neben** das Fenster schließt es auch und gilt gleich: Rahmen ziehen, Befehl geben, nächstes Haus anklicken.
```
Kaserne                                      Leben 312 von 400     Baustelle: „Im Bau: 35 %“
Hier bildest du Soldaten aus. Jeder braucht einen Platz im Dorf.   "description", Umbruch bei 560 Punkten
Keulenkämpfer (25 Holz)            [Ausbilden]                     nur bei "opens": "training" und fertig
Speerträger (20 Holz, 5 Bronze)    [Ausbilden]  Ab Bronzezeit
In Ausbildung: Keulenkämpfer – noch 9 s · 2 weitere warten
Esc: zurück zur Karte                                              Figur: „{interact} oder Esc: schließen“
```

| `"opens"` | Gebäude | Was in der Karte geht |
|---|---|---|
| `training` | Kaserne, ab B die Hütte | alles. Bezahlt wird wie beim Bauen: erst Dorf-Vorrat, dann Rucksack |
| `stock` | Lager | „Rohstoffe herausnehmen geht nur vor Ort: Geh mit deiner Figur hin und drück {interact}.“ |
| `crafting` | Werkbank, Schmiede | „Herstellen geht nur vor Ort: …“ (Rest gleich) |
| `enchanting` | Runentisch | „Verzaubern geht nur vor Ort: …“ |
| `convert` | Kristallschrein | „Umwandeln geht nur vor Ort: …“ |
| fehlt | Denkerhütte, Schmelze, Rennofen, Pulvermühle | nur Name, Leben, Beschreibung |

**Was ein Klick trifft**
- Klick heißt: Zwischen Drücken und Loslassen liegen weniger als 8 Punkte (`CLICK_GROW`). Wer zieht, öffnet nie ein Fenster.
- Personen gehen vor, aber nur, wer näher an der Kamera ist als das Haus. Wer dahinter steht, ist verdeckt und zählt beim Klick nicht. Im Rahmen zählt er wie bisher.
- Bäume vor dem Haus stören nicht, sie sind dort durchsichtig. Ein Hügel verdeckt es.
- Eine Auswahl von Leuten ist danach leer, wie heute bei jedem Klick ins Leere. Fremde Häuser und der Bau-Modus: alles wie heute.

**Dateien**
- `map_view.gd`: `_finish_selection` (297) meldet das angeklickte Haus. Den Strahl durch Bäume (336 bis 343) als eine Funktion für Klick und `_command`. Abstand zum Haus: `Combat.ray_distance`. In `_unhandled_input` (277): Ist das Gebäude-Fenster offen, schließt eine Maustaste es und läuft normal weiter, jedes andere Fenster sperrt wie bisher.
- `player.gd`, `_use_building` (466): in der Karte immer `train_window` mit `"map_view"` als Schließ-Taste, in der Figur wie heute.
- `train_window.gd` wird das Gebäude-Fenster. Name und Datei bleiben, `show_building` bekommt „aus der Karte ja/nein“. Leben und Baufortschritt laufen in `_process` mit. Wird die Baustelle fertig, während es offen ist, erscheinen die Zeilen zum Ausbilden von selbst.
- 2.7, Schritt 10 heißt dann: „Klick in der Karte [{map_view}] deine Kaserne an und beim Keulenkämpfer auf Ausbilden.“

**Fallen und Grenzen**
- Der Wurzelknoten `TrainWindow` schluckt heute jeden Klick auf dem ganzen Bildschirm. Für den Klick daneben braucht er `mouse_filter = IGNORE` (so macht es `stock_window.gd:22`).
- Dann trifft man auch die Gebäude-Leiste. `player.gd:109` muss erst das Fenster schließen und dann den Bau-Modus starten.
- `show_building` steigt heute bei derselben Gebäude-Art früh aus: Baustelle und Hilfezeile blieben sonst alt.
- **Bewusst nicht:** Arbeitsstand der Öfen, Ring ums Haus, Sammelpunkt, Umwandeln aus der Ferne.

**Fertig, wenn**
- Test (Muster `test_save_world.gd:306`): Klick auf jedes der 11 fertigen Gebäude und auf eine Baustelle öffnet das Fenster mit dem richtigen Namen. Was nur vor Ort geht, steht dort.
- Test: Esc und Karten-Taste führen in die Karte. Ausbilden aus der Karte kostet 25 Holz, und nach 15 Sekunden steht der Soldat da.
- Test: Ziehen über ein Haus öffnet nichts. Person vor dem Haus: Person. Person hinter dem Haus: Haus. Klick daneben: Fenster zu, Rahmen geht. Leiste bei offenem Fenster: Bau-Modus an, Fenster zu. Die vorhandenen Tests für Rahmen und Befehle laufen unverändert.
- `test_screen.gd:35` prüft das Fenster für alle 11 Gebäude, fertig und als Baustelle. Mit sieben Einheiten ist es rund 550 Punkte hoch (Annahme, gerechnet). Bilder mit `tools/schau/fenster.gd` in 1280x720 bei 110 % Oberfläche und in 1920x1080.

**Entschieden:** Ein Fenster für alle Gebäude statt elf (zurück: in `_use_building` die alten Fenster auch in der Karte öffnen) · Klick daneben schließt, weil sonst ein Fehlklick im Kampf Rahmen und Befehle sperrt (zurück: die Zeile in `_unhandled_input` streichen) · Aus der Ferne zählt auch der Rucksack, genau wie beim Bauen aus der Karte (zurück: `null` statt `_inventory` übergeben).

## B · 3.2 Verluste ersetzen, Verletzte erholen sich

**Ziel:** Ein Überfall tut weh, aber das Dorf kommt wieder hoch. Wer Ruhe hat, wird gesund.

**So läuft es ab**
1. Klick auf eine Hütte (oder `{interact}` davor): Zeile „Sammler (15 Holz)“ mit „Ausbilden“. Nach 15 Sekunden kommt der Ton `unit_ready`, der Sammler steht neben der Hütte und sucht sich selbst Arbeit.
2. Kein Platz: „Kein Platz (9 von 9) – bau eine Hütte“, wie in der Kaserne.
3. Wer verletzt ist und 20 Sekunden weder getroffen wird noch zuschlägt, bekommt je Sekunde 0,5 % seines vollen Lebens zurück. Man sieht es am Lebensbalken. Es gilt für alle Einheiten beider Völker, auch für den Anführer des Gegners.

**Daten**
- `data/units.json`, `gatherer`: `"cost": {"wood": 15}, "train_time": 15` statt `"food"`.
- `data/buildings.json`, `hut`: `"opens": "training"`, Text: „Platz für {places} weitere Leute. Wer schon wartet, kommt, sobald ein Platz frei ist.\nHier bildest du auch Sammler aus. Soldaten kommen aus der Kaserne.“

**Gerechnet**
- **Ersatz:** Ein neues Lager kostet 20 Holz und bringt zwei. Fehlt nur einer, ist die Hütte mit 15 Holz billiger. Vier Verluste kosten 60 Holz und mit einer Hütte 60 Sekunden.
- **Wachstum:** Mit Wohnplatz (30 Holz für fünf) kostet ein Kopf über das Lager 16 Holz, über die Hütte 21, also 31 % mehr. Am Anfang ist Holz der Engpass: Niemand wächst schneller als heute.
- **Erholung:** 15 von 25 Leben sind nach 20 + 80 = **100 Sekunden** voll, erlaubt sind 120. Ein Schwertkämpfer mit 10 % ist nach 200 Sekunden gesund, rechtzeitig vor dem nächsten Angriff (240 Sekunden Pause). Unter 0,004 darf der Wert nicht sinken, sonst dauert es länger als zwei Minuten.
- **Kämpfe** ändert das nicht: Dort vergehen keine 20 Sekunden ohne Schlag. Der Heilkreis bringt bis zu 2,4 Leben je Sekunde, die Erholung einem Keulenkämpfer 0,2: Der Heiler bleibt wichtig.

**Gegner:** Fehlen ihm Sammler, bildet er sie nach, bevor er weiterplant (`ai_village.gd`, `think`, 260).
- Soll: so viele, wie seine fertigen Lager mitbrachten (`"spawns"`, je zwei). Vorhanden: lebende, wartende und solche in Ausbildung. Fehlt einer, kommt `{"train": <id aus "spawns">}` als erster Schritt. Fehlt Platz, baut `_with_room` erst eine Hütte.
- Er tut es nur, wenn eine fertige Hütte steht. Sonst legte er Holz für jemanden zurück, den niemand ausbilden kann.
- Die Regel „kein Sammler mehr, also neues Lager“ bleibt und geht vor. Sie hilft auch ohne Hütte und ist in 1.1b gemessen. Die `shortcut`-Kommentare hier (274) und in `world.gd:294` anpassen.

**Weitere Datei:** `villager.gd`: Zähler `_since_fight` gleich nach `buffs.tick` (490), auf 0 in `take_damage` (207) und bei jedem eigenen Schlag oder Schuss (570). Heilen über das vorhandene `heal`. Der Zähler steht nicht im Spielstand: Nach dem Laden dauert es höchstens 20 Sekunden länger.

**Fallen und Grenzen**
- Sammler dürfen den Angriff nicht aufhalten. `more_coming` merken, **bevor** der Sammler-Schritt vorn hineinkommt (aber nach der Lager-Regel, wie heute). In Zeile 460 statt `queued_units()` nur Kämpfer in Ausbildung zählen.
- Der Meilenstein `first_soldier` gilt für jede Einheit. In `world.gd:220` nur Einheiten mit `damage` melden, sonst gibt der erste Sammler die Punkte und hakt in 2.7 Schritt 10 ab.
- **Bewusst nicht:** Nahrung als Rohstoff, Verletzte ziehen sich selbst zurück, Erholung von Gebäuden.

**Fertig, wenn**
- Test: Die Hütte bildet aus, bis kein Platz mehr ist, der nächste wird nicht bezahlt. Der neue Sammler holt von selbst Holz.
- Test: 15 von 25 Leben sind nach höchstens 120 Sekunden voll, auch bei jemandem, der steht oder nicht im Bild ist. Treffer und eigener Schlag setzen die 20 Sekunden zurück.
- Test: Dem Gegner fallen vier von sechs Sammlern, er zahlt 60 Holz und hat wieder sechs, nie mehr. Ein fälliger Angriff zieht trotzdem los.
- `test_data.gd`: die Ausnahme für `"food"` (161) weg, `test_trained_units` (177) prüft alle mit `"trained_in"`, `test_work_data` die neuen Zahlen. `first_soldier` kommt nur durch einen Soldaten.
- Neu gemessen (Abschnitt „Messen“). In `GAME_DESIGN.md` stimmen dann 67 bis 76, 326, 332 und 407 bis 410 nicht mehr.

**Entschieden:** 15 Holz und 15 Sekunden: Ersetzen ist billig, Wachsen teurer als über Lager (zurück: diese zwei Zahlen) · Das Lager bringt weiter zwei Sammler mit, sonst wäre der Anfang ein anderes Spiel (zurück: `"spawns"` leeren) · Erholung in Prozent, damit alle gleich lange brauchen (ausschalten: `"share_per_second": 0`).

## C1 · 3.3 Abreißen und Abbrechen

**Ziel:** Ich habe mich verbaut und bringe es in Ordnung, ohne alles zu verlieren.

**So läuft es ab** (neue Zeile im Gebäude-Fenster, über der Hilfezeile)
1. **Baustelle:** Knopf „Bau abbrechen“, daneben „Du bekommst 40 Holz, 20 Stein zurück.“ Ein Klick genügt, denn man verliert nichts. Fenster zu, Ton `build`, unten „Bau abgebrochen: 40 Holz, 20 Stein wieder im Vorrat“.
2. **Fertiges Gebäude:** Knopf „Abreißen“. Danach steht an derselben Stelle „Nein“, daneben „Ja, abreißen“ und „Wirklich abreißen? Du bekommst 20 Holz, 10 Stein zurück.“ Ein Doppelklick trifft also „Nein“. Esc schließt das Fenster, abgerissen wird nichts.
3. Nach „Ja“: Ton `building_destroyed` am Haus, Fenster zu, unten „Kaserne abgerissen: 20 Holz, 10 Stein wieder im Vorrat“.
4. Geht es nicht, ist der Knopf grau, und daneben steht warum: „Dein letztes Lager kannst du nicht abreißen“ (das wäre die Niederlage) oder „Erst wenn die Ausbildung fertig ist“.
5. Wer eine Baustelle in der Karte setzt, liest neu: „Baustelle gesetzt – freie Dorfbewohner bauen sie von selbst. Klick darauf: abbrechen“ (`build_mode.gd:215`).

**Regeln:** Abreißen gibt die Hälfte zurück, je Rohstoff abgerundet, auch bei einem beschädigten Haus. Abbrechen gibt alles zurück. Es kommt in den Dorf-Vorrat. Aufgefüllter Boden bleibt liegen. Wohnplätze fallen weg, die Leute bleiben. Wer für ein Lager noch auf Platz wartete, kommt nicht mehr, wie bei einem zerstörten. Als letztes Lager zählt das letzte **fertige**. In der Figur-Ansicht geht es bei Kaserne und Hütte mit `{interact}`, sonst über die Karte. Der Gegner reißt nichts ab.

**Dateien:** `village.gd`: `give_back(cost, share)`. `building.gd`: `demolish_problem()` und `demolish()` (erst zurückgeben, dann `health = 0`, `remove_building`, `queue_free`). `train_window.gd` meldet den fertigen Satz an `player.gd`, der das Fenster schließt und ihn zeigt.

**Fallen und Grenzen**
- Nicht `add_stock` benutzen: Das gibt Forschungspunkte und Meilensteine. Bauen und Abbrechen wäre sonst eine Punkte-Maschine.
- `_clear_view` (`map_view.gd:215`) merkt sich nur die **Anzahl** der Häuser. Eins weg und eins neu bei geschlossener Karte: Die durchsichtigen Bäume stehen falsch. In `set_active(true)` vorher `_marked` leeren.
- Test-Gebäude haben oft kein `"cost"`: `get("cost", {})`.
- **Bewusst nicht:** Taste, Sperre bei Angriff, Zurücknehmen, Rückgabe je nach Leben, mehrere Häuser auf einmal.

**Fertig, wenn** (je ein Test)
- Kaserne abreißen gibt 20 Holz und 10 Stein, eine Baustelle 40 und 20. Forschungspunkte bleiben gleich.
- Erst nach „Ja“ ist das Haus weg. Das letzte fertige Lager und ein Haus mit Ausbildung lassen sich nicht abreißen, beim Hauptlager rückt das nächste fertige nach.
- Wer dort baute oder angriff, macht ohne Fehlermeldung weiter. Das Fenster mit Rückfrage passt in 1152 × 648, dazu ein Bild.

**Entschieden:** Rückfrage im selben Fenster statt eines neuen (zurück: eigenes Fenster wie `OverwriteWindow`) · **Bekannter Trick:** Lager bauen, zwei Sammler bekommen, abreißen spart je Runde 10 Holz. So viel schlägt die Figur in ähnlicher Zeit selbst. Ich nehme ihn hin (zurück: keine Rückgabe bei Gebäuden mit `"spawns"`).

## C2 · 3.3 Reparieren

**Ziel:** Nach dem Angriff packen alle an, und das Dorf ist vor dem nächsten wieder heil.

**So läuft es ab**
1. Ein eigenes Gebäude ist beschädigt und hatte 10 Sekunden Ruhe: Freie Sammler gehen von selbst hin und klopfen (Ton `build`), höchstens zwei je Haus. Der Lebensbalken wächst und verschwindet, wenn es heil ist.
2. Auf Befehl: Leute auswählen, Rechtsklick auf das beschädigte Haus. Das können auch Soldaten, und alle Ausgewählten packen an.
3. Wird es dabei angegriffen, hören alle sofort auf. Sammler fliehen wie bisher, Soldaten kämpfen.

| Lage | Zeile im Gebäude-Fenster | Rechtsklick mit Ausgewählten |
|---|---|---|
| geht | „Reparieren kostet 5 Holz. Freie Leute tun es von selbst.“ | „Reparieren“, Ton `order` |
| nur ein Kratzer | „Reparieren kostet nichts. Freie Leute tun es von selbst.“ | genauso |
| läuft | „Wird repariert.“ | genauso |
| Treffer vor weniger als 10 s | „Repariert wird, sobald 10 Sekunden lang niemand angreift.“ | hingehen wie heute: Der Spieler will dort verteidigen |
| Rohstoff fehlt | „Reparieren geht nicht. Es fehlen: 3 Stein“ | derselbe Satz, niemand geht los, kein Ton |
| heil | keine Zeile | hingehen wie heute |

**Zahlen**
- **Preis:** halber Baupreis mal fehlender Anteil, je Rohstoff gerundet. Halb zerstörtes Lager: 20 × 0,5 × 0,5 = 5 Holz. Bezahlt wird zu Beginn aus dem Dorf-Vorrat, nie aus dem Rucksack. Neuer Schaden kostet neu.
- **Tempo:** 10 Leben je Sekunde und Person, die Bau-Forschung wirkt mit. Zu zweit: Hütte 10, Kaserne 20, Lager 160 Sekunden. Ein halbes Lager ist nach 80 Sekunden heil, vor dem nächsten Angriff (240).
- **Warum 10 Sekunden Ruhe:** Zwei Leute bringen 20 Leben je Sekunde, vier Keulenkämpfer nehmen nur 13. Ohne die Pause wäre ein Lager für kleine Trupps unbesiegbar.

**Dateien**
```gdscript
# building.gd
var calm: float = 0.0    ## Sekunden seit dem letzten Treffer; zählt World._process (212), 0 nach dem Laden
var _paid: float = 0.0   ## Leben, das bezahlt, aber noch nicht repariert ist (Spielstand "paid")
func repair_cost() -> Dictionary                  # für max_health - health - _paid; roundi, Nullen weglassen
func repair_problem(items := {}) -> String        # "" = es kann losgehen oder weitergehen
func needs_work() -> bool                         # Baustelle, oder beschädigt und repair_problem() leer
func add_work(seconds)                            # fertig: bei _paid = 0 zahlen, dann heal(höchstens _paid)
```
- `villager.gd:538`: aufhören, wenn `not needs_work()` statt `is_finished()`. `work_planner.gd:110`: Baustellen zuerst, danach Beschädigte, jeweils das nächste. `map_view.gd:350`: die Tabelle oben.
- **Gegner:** Seine Sammler suchen Arbeit mit derselben Funktion, da ist nichts zu tun. Sein **Anführer repariert nicht**, denn deine Figur tut es auch nicht: `site_needing_builder` bekommt `repair := true`, `villager.gd:621` gibt `village.leader != self` mit.

**Fallen und Grenzen**
- **Das Start-Lager des Gegners trägt Daten ohne `"cost"`** (`ai_village.gd:333`). Er würde es umsonst reparieren, bis zum ersten Laden. Nach dem Setzen `building.data = data`.
- Repariert der Anführer doch, klopft er ohne Sammler zuerst am alten Lager, statt Holz zu holen. Ein halbes Lager kostet ihn 160 Sekunden, das neue steht dann nach 257 statt 97 Sekunden (gerechnet). Die Erholung aus 1.1b wäre dahin.
- `block_interaction.gd:117` bleibt bei `is_finished()`: Die Figur selbst repariert nicht.
- Reste aus dem Rechnen mit Kommazahlen dürfen nichts kosten (`roundi` ergibt 0) und keine Endlosschleife ergeben.
- **Bewusst nicht:** Reparieren durch die Figur, sichtbare Risse (4.5), Reihenfolge der Häuser einstellen.

**Fertig, wenn** (je ein Test)
- Zwei freie Sammler bringen ein Lager von 1600 auf 3200 Leben in 80 Sekunden (±5) und zahlen genau 5 Holz. Ein dritter arbeitet anderswo weiter.
- Ein Treffer alle 5 Sekunden, zwei Sammler daneben: Das Leben steigt nie. Steht ein gegnerischer Soldat näher als 10 Blöcke, fliehen sie.
- Fehlt der Rohstoff, bleibt niemand hängen. Speichern mitten in der Reparatur: Nach dem Laden wird nicht doppelt bezahlt.
- Kein Sammler lebt, das Lager ist halb zerstört: Der Anführer repariert nicht und beginnt das neue Lager so schnell wie heute.
- Der Gegner zahlt für sein Start-Lager auch vor dem ersten Laden. Alle Stände in `tests/saves/` laden. Neu gemessen.

**Entschieden:** Bezahlen im Voraus, damit niemand ohne Rohstoff klopft (zurück: je Sekunde abrechnen) · Von selbst nur zwei je Haus, sonst steht die Wirtschaft still (zurück: `builders_per_site`, gilt dann auch fürs Bauen) · Der Anführer repariert nicht, damit für beide Seiten dasselbe gilt (zurück: `repair` weglassen).

## C3 · 3.3 Drehen

**Ziel:** Mein Dorf sieht aus, wie ich es will. Türen schauen zum Platz.

**So läuft es ab**
1. Gebäude zum Bauen wählen, in der Karte oder als Figur. Im grünen oder roten Kasten steht jetzt halb durchsichtig das Haus selbst. Ohne das sähe man bei quadratischen Häusern nicht, was die Taste tut.
2. `{rotate_building}` dreht um 90 Grad, Ton `click`. Viermal ergibt wieder den Anfang. Passt es gedreht nicht, wird der Kasten rot wie sonst.
3. Der Hinweis heißt: „Kaserne bauen (40 Holz, 20 Stein) – Linksklick: bauen, {rotate_building}: drehen, …: abbrechen“.
4. Die Richtung bleibt für das nächste Haus, bis man wieder dreht.

**Gedreht wird der ganze Gebäude-Knoten.** `Building.turn` 0 bis 3, `rotation_degrees.y = 90 * turn`. Nur die Kaserne ist nicht quadratisch: aus 4 × 2 × 3 wird 3 × 2 × 4.

| Was | rechnet mit |
|---|---|
| Weg der Leute, Klick, Stehplätze ringsum, Bauplatz, aufgefüllter Boden, Lücke in den Bäumen | `origin` und **gedrehter** `size` (bei 1 und 3 sind x und z getauscht). Wer `building.size` liest, bleibt unverändert |
| Modell, Rauch, Kasten der Kollision, Baustellen-Schnitt | **ungedrehter** Größe, sie hängen am Knoten und drehen mit |
| Eingang | nur Bild, vorn ist +z. Leute gehen wie heute an die nächste freie Stelle der Wand |
| Bauplan des Gegners | Drehung 0 wie heute |

**Dateien:** `building.gd`: `size_of(data, turn := 0)`, `setup(…, turn := 0)`, Spielstand. `build_mode.gd`: `place(…, turn := 0)` als letztes Feld, `_process`, Vorschau in `set_active` aus `Building.build_model`, `Models.dye`, Gerüst aus mit `Models.show_site(…, true)`, `transparency` 0,5, kein Schatten (Aussehen: Annahme, Bild ansehen). `world.gd:471`: `turn` mitgeben.

**Fallen und Grenzen**
- `site.gdshader` vergleicht mit den Maßen des Modells. In `_show_progress` also die ungedrehte Größe an `Models.show_site` geben, sonst fehlt der halb fertigen, gedrehten Kaserne eine Seite.
- **Bewusst nicht:** fertige Häuser drehen, schräge Winkel, Leute kommen aus der Tür, der Gegner dreht.

**Fertig, wenn**
- Test für alle 11 Gebäude in allen vier Richtungen: Kollision, Klick-Kasten, gesperrte Spalten und Stehplätze passen zusammen, das Modell ragt unter 1,9 Blöcken nicht hinaus.
- Test: Die Taste wirkt in Karte und Figur. Eine gedrehte Kaserne samt Baustelle übersteht Speichern und Laden, alte Stände laden mit 0. Ein Soldat läuft um die gedrehte Kaserne herum, nicht hinein.
- Bilder: vier Richtungen der Kaserne, fertig und halb gebaut, dazu die Vorschau in Karte und Figur.

**Entschieden:** Eine Taste, eine Richtung, denn viermal drücken reicht (zurück: zweite Eingabe). Vorschau mit Modell (zurück: nur der Kasten).

## D · 3.4 Soldaten sauber führen

**Ziel:** Mein Trupp hört auf mich, und das Dorf arbeitet weiter.

**So läuft es ab**
1. **Rahmen:** Ist mindestens ein Kämpfer darin, wählt er nur Kämpfer. Hinweis: „5 Soldaten ausgewählt – Rechtsklick: hingehen oder angreifen, {attack_target}: vorrücken, Strg+Zahl: Gruppe merken“ (bei einem „1 Soldat ausgewählt …“). Ohne Kämpfer bleibt alles wie heute. Ein Klick ist ein kleiner Rahmen, dieselbe Regel gilt.
2. **Gruppe merken,** nur in der Karte: Strg halten und 1 bis 9 drücken. „Gruppe 2: 5 gemerkt“, Ton `order`. Ist niemand ausgewählt, kommt der Satz von heute („Niemand ausgewählt …“), und die alte Gruppe bleibt.
3. **Gruppe aufrufen,** nur in der Karte: 1 bis 9 ohne Strg. „Gruppe 2: 5 ausgewählt“, Ton `selected`. Leer: „Gruppe 2 ist leer – erst auswählen, dann Strg+{hotbar_2}“, die Auswahl bleibt.
4. **Vorrücken,** in der Karte: Mit der Maus auf eine Stelle zeigen und `{attack_target}` drücken, kein zweiter Klick. „5 rücken vor“, Ton `order_attack`. Zeigt die Maus auf einen Gegner oder sein Haus, greifen sie ihn an wie beim Rechtsklick.
5. Unterwegs greifen sie alles an, was in Sicht kommt, auch Häuser, und gehen danach weiter. Am Ziel bleiben sie stehen.

**Regeln**
- Eine Person ist in höchstens einer Gruppe, die Nummer hängt an ihr. Wer fällt, fehlt von selbst. Neu merken ersetzt die alte Gruppe. Auch Sammler dürfen hinein.
- Ziele beim Vorrücken: dieselbe Regel wie bei Soldaten, die bereitstehen (`_look_out`, Sichtweite je Einheit). Beim Angriff auf ein Haus gehen Kämpfer vor, wie heute.
- Nur Kämpfer rücken vor. Sind keine dabei: „Nur Soldaten können angreifen“. Sammler in der Auswahl arbeiten weiter. Zu weit weg: der Satz von heute.
- Jeder andere Befehl beendet das Vorrücken. Nach dem Laden stehen sie, wo sie waren, wie heute beim Hingehen.
- In der Figur-Ansicht bleiben 1 bis 9 die Schnellleiste, und G greift an, worauf man zielt. Die Auswahl gilt dort weiter. Friedlich ist Vorrücken einfach Hingehen.

**Dateien:** `map_view.gd`: `_finish_selection` (297), `_command` (328) bekommt „vorrücken ja/nein“ statt einer Kopie, Tasten in `_unhandled_input` (277). `villager.gd`: `group`, `_march` (Ziel oder `null`), `order_advance(point)` = `order_move` und danach `_march` setzen, `_take_order` (272) löscht es, `_look_out` (339) gilt auch für `MOVE` mit `_march`.

**Fallen und Grenzen**
- Strg+1 löst auch `hotbar_1` aus (nachgeschlagen): Zuerst fragen, ob `store_group` gehalten wird.
- Nach dem Kampf zeigt `_goal` noch auf den Gegner. In 545 bis 550 vor `_start_walk` wieder `_goal = _march` setzen.
- Die Angreifer des Gegners führt `AiVillage`. Sie benutzen das Vorrücken nicht, dort ändert sich nichts.
- **Bewusst nicht:** Aufstellungen, Zahl über den Köpfen, Halten und Rückzug, Vorrücken aus der Figur-Ansicht, Gruppen für Gebäude.

**Fertig, wenn** (je ein Test)
- Zehn Sammler und fünf Soldaten im Rahmen, Rechtsklick auf den Boden: Nur die fünf gehen los, die zehn arbeiten weiter. Nur Sammler im Rahmen: alle zehn sind ausgewählt.
- Strg+2 merkt, 2 ruft auf, auch nach Speichern und Laden. Gefallene fehlen. In der Figur-Ansicht wechselt 2 nur den Gegenstand.
- Fünf Soldaten rücken 30 Blöcke vor, am Weg stehen zwei Gegner: Beide fallen, alle übrigen kommen an. Mit Rechtsklick gehen sie wie bisher vorbei.
- `rotate_building` und `store_group` stehen in `project.godot`, in `test_input_actions_exist` und auf der Seite „Steuerung“. Die Seite passt noch in 1152 × 648.

**Entschieden:** G sofort statt G und dann Klick: ein Griff weniger und kein Zustand, den man vergisst (zurück: wie der Bau-Modus auf den Klick warten) · Im Rahmen gewinnen Soldaten immer. Wer Sammler will, zieht ihn ohne Soldaten (zurück: eine Zeile in `_finish_selection`).

## Messen

`<Schalter> EXTRA="--rendering-method dummy --fixed-fps 60 --disable-render-loop" tools/schauen.sh <name> tools/messen/<datei> <Sekunden>`, höchstens drei Läufe zugleich. Ergebnisse nach `messwerte.txt`, Vergleich dort in 131 bis 172.

| Wann | Lauf | Ich erwarte | Grenze |
|---|---|---|---|
| nach B, nach C2 | `dorf.gd`, `RAID=tot LEICHT=1 DAUER=61`, je Stufe einer | keinen Unterschied, dort greift niemand den Gegner an | Angriffe ±1 Minute und ±1 Mann (ab Minute 50 ±3), Holz bis Minute 30 ±10 %, Zeitalter in der bisherigen Spanne |
| nach B | `dorf.gd` auf „Mittel“ mit neuem Schalter `VERLUST=25`: In Minute 25 fallen vier Sammler | Ersatz in 1 bis 2 Minuten | nach höchstens 3 Minuten vollzählig, der nächste Angriff kommt pünktlich (±1 Minute) |
| nach B, nach C2 | `sturm.gd`, `KLASSE=Magier SAMMLER=1 Q=1`, Leicht und Schwer | Das Lager behält mehr Leben | in Minute 15 nie „Gewonnen“, Rest mindestens 1500 (heute 1547 bis 2361) |
| nach C2 | `sturm.gd`, `STUFE=Leicht KLASSE=Magier SAMMLER=1 Q=1 KREIS=1 DAUER=1800` | Lager fällt später als heute (Minute 21 und 26) oder gar nicht | keine, nur aufschreiben |
| nach C2 | `sturm.gd`, `STUFE=Leicht`, `TRUPP=8`, dann `TRUPP=10 EINHEIT=clubman` | kaum Unterschied | 50 Sekunden (heute 39), 140 Sekunden (heute 111) |
| nach B | `kampf.gd`, zwei Lagen, gleiche `SAAT` vorher und nachher | keinen Unterschied | Überlebende ±1 |

**Passt etwas nicht, immer nur eine Zahl ändern und neu messen:** Dorf erholt sich zu langsam: Sammler 15 → 12 Holz, wächst es schneller als heute: 20. Kämpfe verändert: `after` 20 → 30. Ein Heer kommt nicht mehr durch: `health_per_second` 10 → 5.

## Größte Risiken

1. **Allein zermürben wird viel schwerer.** Heute fällt das Gegner-Lager einem Magier auf „Leicht“ nach 21 und 26 Minuten, obwohl er rund 20-mal besiegt wird. Künftig reparieren zwei Sammler zwischen zwei Anläufen rund 440 Leben, er schafft je Anlauf 139 bis 160 (gerechnet). Es gewinnt, wer Soldaten schickt, ohne Pause schießt oder immer zuerst die Sammler besiegt. Das folgt aus „der Gegner repariert nach denselben Regeln“. Was der Messlauf zeigt, kommt in `GAME_DESIGN.md` ab 412.
2. **Sammler jagen lohnt weniger.** Der Gegner ersetzt sie, statt für immer schwächer zu bleiben. Jeder kostet ihn aber 15 Holz, 15 Sekunden und die Arbeit dazwischen.
3. **Dieselben Stellen, mehrere Baustellen.** `player.gd`, `map_view.gd` und `building.gd` ändern auch 2.6 und 4.6. Vor jedem Schritt neu lesen.
4. **Ein Fenster mitten im Kampf** kann stören. Dagegen: Personen gehen vor, Ziehen öffnet nichts, ein Klick daneben schließt. Ob das reicht, sagt nur ein Mensch, der spielt.

**Ideen, nicht bauen:** Sammelpunkt: Neue Soldaten gehen von selbst zu einer Stelle · Die Figur repariert selbst mit der linken Maustaste · Zahl zweimal drücken springt in der Karte zur Gruppe.
