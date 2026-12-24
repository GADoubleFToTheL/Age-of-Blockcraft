# Bauauftrag 2.7 und 2.8: Das Spiel erklärt sich selbst, Ladebild

Nach 2.1 bis 2.6 bauen (`entwurf_2_einstellungen.md`: `Controls.fill`, `Options`, Einstellungs-Fenster). Erst **B**, dann **A**, je ein Commit. Zeilennummern: Stand `8be46f1`.
„Punkte“ gelten für die Grundgröße 1280 × 720. Alte Spielstände bleiben ladbar. Bauauftrag des Spielentwerfers vom 24.12.2026, nach dem Bau beider Punkte wird die Datei gelöscht.

## A · 2.7 Kasten „Nächster Schritt“

**Ziel:** Wer nie eine Anleitung liest, weiß immer, was er als Nächstes tun kann, und hat nach einer Viertelstunde ein Dorf mit Forschung und Soldaten.

**Der Kasten:** oben rechts, 236 Punkte breit, 12 vom rechten Rand, 40 von oben, `TooltipPanel`, `z_index` 1, Klicks gehen durch. Vier Zeilen: klein „Nächster Schritt“, rechts „3/11“ · Name gelb · Text · Stand orange. Mit den Texten unten 146 bis 250 hoch. In der Probe war er frei neben Inventar, Werkbank, Kaserne, Lager, Angriffs-Warnung und Stufenaufstieg.

| Nr. | Name | Auslöser | Text |
|---|---|---|---|
| 1 | Erstes Holz hacken | item wood 1 | Lauf mit [{move_forward}] [{move_left}] [{move_back}] [{move_right}] zu einem Baum. Schau auf den Stamm und halte [{mine}]. |
| 2 | {count} Holz sammeln | item wood 24 | Das reicht fürs Lager und eine Werkbank. |
| 3 | Lager bauen | building storehouse | Drück [{build}], schau auf freien Boden und drück [{mine}]. Halte sie dann auf der Baustelle. |
| 4 | {count} Bretter machen | item planks 12 | Drück [{inventory}]. Klick auf dein Holz, dann auf ein Feld im Raster, dann auf das Ergebnis, bis es {count} sind. |
| 5 | Werkbank bauen | building workbench | Öffne mit [{map_view}] die Karte. Klick unten auf Werkbank, dann auf freien Boden. Deine Leute bauen sie. |
| 6 | Holz-Spitzhacke machen | item wood_pickaxe 1 | Zurück mit [{map_view}], geh zur Werkbank und drück [{interact}]. Ein Klick auf ein Rezept zeigt sein Muster: erst Stock, dann Holz-Spitzhacke. |
| 7 | Denkerhütte bauen | building study | Sie bringt Forschungspunkte. Bau sie auf der Karte. Stein liegt unter der Erde: Nimm mit [{hotbar_next}] die Spitzhacke und grab. |
| 8 | Steinwerkzeug erforschen | tech stone_tools | Drück [{research}] und klick auf Steinwerkzeug. Danach bauen du und deine Leute schneller ab. |
| 9 | Kaserne bauen | building barracks, `enemy` | Auch auf der Karte [{map_view}]. Hier bildest du Soldaten aus. Irgendwann greift der Gegner an. |
| 10 | Ersten Soldaten ausbilden | milestone first_soldier, `enemy` | Geh zur Kaserne, drück [{interact}] und klick beim Keulenkämpfer auf Ausbilden. |
| 11 | Hütte bauen | building hut | Auch auf der Karte [{map_view}]. Sie schafft Platz für weitere Leute. |
| Ende | Dein Dorf läuft! | – | Ab jetzt entscheidest du. {goal} |

**Stand-Zeile:** „Holz: 13 von 24“ (ab Menge 2) · „Es fehlen: 28 Holz, 4 Stein“ (`village.missing`, `BuildMode.cost_text`) · Baustelle: „Im Bau: 35 %“ · Forschung: `research_problem` · Soldat: `queue_text`, sonst `train_problem` · nichts fehlt: „Alles da!“ · Schritt 1: „Ausschalten: Esc, Einstellungen“.

**So läuft es ab**
- Vier Sekunden nach dem Ladebild blendet er ein, vorher liest man unten das Ziel.
- Geschafft: zwei Sekunden grün „Geschafft!“ statt des Textes, dann der nächste offene Schritt.
- Nach dem letzten zwölf Sekunden die Zeile „Ende“ ({goal} = `goal_text` des Modus), danach in diesem Spielstand nie wieder.
- Unsichtbar hinter Esc-Menü, Einstellungen, Spielende und jedem Fenster, das ihn berühren würde (Forschung, bei Oberfläche 110 % auch das Inventar).
- Einstellungen, Allgemein, unter Ton: **Hilfe** · „Nächsten Schritt anzeigen“ An · Aus, Vorgabe An (`"display": {"guide": true}`). Wirkt sofort und für alle Spielstände, mitgezählt wird auch bei „Aus“.

**Wann ein Schritt erledigt ist:** Gezeigt wird immer der erste offene. Wer anders vorgeht, sieht Erledigtes nie, die Nummer springt.
- `item`: sobald die Menge einmal da war (Inventar mit Hand, Dorf-Vorrat), ein späterer Schritt erledigt oder dessen Baustelle gesetzt ist. Ausgeben nimmt nichts zurück.
- `building`: solange ein fertiges steht. Wird es zerstört, kommt der Schritt wieder. `tech`, `milestone`: aus `researched` und `reached`.
- Für immer vorbei: nach dem letzten Schritt, ab der Bronzezeit, nach einem Sieg. Nur das wird gespeichert: `"guide_done": true` im Weltstand, gelesen mit `get(…, false)`.

**Daten:** `data/guide.json`, Schritte als Liste, Auslöser wie in `milestones.json`, neu nur `tech`, `milestone`, `count`. Auch alle übrigen Texte und die Sekunden stehen dort. Erst {count} und {goal} einsetzen, dann `Controls.fill`. Regeln in `scripts/world/guide.gd` (ohne Anzeige prüfbar), Kasten in `scripts/ui/guide_card.gd`. Gerechnet wird bei `changed` von Dorf, Inventar und Forschung und einmal je Sekunde.
`{"name": …, "text": …, "trigger": {"type": "milestone", "id": "first_soldier"}, "unit": "clubman", "enemy": true}`

**Ränder**
- **Alter Spielstand:** `mit_klasse_44min` und `leute_warten` beginnen bei Schritt 4, die anderen vier in `tests/saves/` bei 1. Ist schon alles erledigt, erscheint nichts, auch nicht „Ende“.
- **Figur besiegt:** Das Inventar ist weg, die Häkchen bleiben. **Nach „Verloren“ weitergespielt:** Es geht bei „Lager bauen“ weiter.
- **Schütze:** Mit dem Bogen in der Hand schießt die Maustaste immer, so fällt kein Baum. Nach der Start-Ausrüstung (`world.gd:131`) das erste leere Feld wählen (`Inventory.select`). Andere Klassen: kein Unterschied.
- **Modi:** `enemy` heißt nur mit Gegner, friedlich sind es 9 Schritte. Bei „Schnell“ und „Schwer“ greift der Gegner nach 7 Minuten an, bevor ein Neuling Soldaten hat. Das bleibt so.
- **3.2** (Sammler aus der Hütte): dort `first_soldier` auf Soldaten einschränken, sonst hakt ein Sammler Schritt 10 ab.

**Gerechnet, nicht gemessen** (geübt / neu mit 20 s Bedenkzeit je Schritt): Lager 1:30 / 3:30 · Forschung 5:00 / 8:45 · Kaserne 7:30 / 11:00 · Soldat 8:30 / 12:00 · Hütte 9:45 / 13:30. Alles ist Steinzeit, nach dem Lager 145 Holz und 35 Stein. Dauert der Testlauf zu lang, die Reihenfolge ändern, nie die Kosten: Die gelten auch für den Gegner.

**Bewusst nicht:** Pfeile in der Welt, gesperrte Tasten, Belohnungen, eigener Ton, Schritte nach der Steinzeit.

**Fertig, wenn**
- Testlauf `tools/messen/einfuehrung.gd` (ohne Bild, `--fixed-fps 60`) liest nur den gezeigten Schritt, wartet 20 s und tut genau das. Wege darf er springen, wenn er je 5 Blöcke eine Sekunde wartet. Normal, Lang, Schnell und Schütze: Lager, Forschung, Kaserne vor Minute 15.
- Tests: Auslöser und Eingaben gibt es, keine feste Taste · Schritt 2 deckt Lager und Werkbank · Kasten höchstens 260 hoch · andere Reihenfolge, zerstörtes Gebäude, ausgegebenes Holz · friedlich · An/Aus · Speichern und Laden, alte Stände wie oben · Sieg und Bronzezeit beenden · Schütze mit leerer Hand.
- Bilder: Welt, Karte, neben dem Inventar, mit Angriffs-Warnung, bei 110 %.

**Entschieden:** Denkerhütte vor Steinwerkzeug, das Lager bringt im Modus „Lang“ nur 5 der 10 Punkte. Hütte zuletzt, vier Leute passen ohne sie (zurück: Zeilen tauschen) · dazu Bretter, Spitzhacke und 24 statt 20 Holz, sonst gibt es keine Werkbank und keinen eigenen Stein (zurück: Zeilen löschen) · An für alle, auch in alten Spielständen (zurück: ein Wort in `settings.json`) · Schluss mit Bronzezeit oder Sieg (zurück: eine Bedingung).

## B · 2.8 Ladebild

**Ziel:** Vom Klick bis zum ersten Schritt sieht man das Ladebild oder die fertige Landschaft, sonst nichts.

**Inhalt:** Hintergrund wie der Startbildschirm, in der Mitte ein Kasten, 520 breit: Name des Spiels (aus derselben Stelle im Code wie dort) · „Die Welt wird geladen …“ · Balken · Ziel des Modus (`goal_text`). Der Balken ist der Anteil fertiger Spalten (16 × 16 Blöcke) im Umkreis, echt, und geht nie zurück.

**So läuft es ab**
1. Klick auf Klasse oder „Weiterspielen“: `MainMenu._start` öffnet `scripts/ui/loading_screen.gd` (`class_name LoadingScreen`, Muster `Sounds`: ein Knoten unter der Wurzel, `PROCESS_MODE_ALWAYS`, oberste Ebene). Es steht im nächsten Bild und überlebt den Szenenwechsel.
2. `World._ready` baut wie heute. Ist das Ladebild offen, dazu: Pause an, `_terrain.process_mode = ALWAYS`, `get_viewport().disable_3d = true`. In der Probe lud das Gelände so vollständig, die Spielzeit blieb bei 0,000 s. Ohne Ladebild (Tests, direkter Start) ändert sich nichts.
3. Die Figur steht gleich am Boden: vor `_player.setup` (`world.gd:108`) Höhe = `generator.get_height(0, 0) + 1`. Heute fällt sie aus Höhe 40, auch nach einer Niederlage ohne Lager.
4. **Fertig** heißt `_terrain.is_area_meshed(AABB(p − (r, 48, r), (2r, 96, 2r)))`, p = Figur nach `_restore`, r = Sichtweite − 16. Bei 128 sind das 112 Blöcke, dort ist der Dunst zu 80 % dicht. `is_area_loaded` taugt nicht, es heißt nur „Daten da“.
5. Nach 10 Sekunden genügt ein Umkreis von 32, nach 30 öffnet es immer, damit niemand festsitzt. Echte Sekunden (`Time.get_ticks_msec`), nicht Bilder.
6. Öffnen: 3D an, drei Bilder unter dem Ladebild zeichnen, Pause aus, in 0,4 s ausblenden. Erst jetzt laufen Spielzeit, Gegner, automatisches Speichern, Eingaben und die acht Sekunden des Ziel-Hinweises.

**Beim Laden** wirkt außer F11 keine Taste, auch Esc nicht. Ist das Spiel beim Öffnen nicht vorne, geht gleich das Esc-Menü auf (Regel aus 2.2). X beendet **ohne** Speichern: So überschreibt ein versehentlich begonnenes neues Spiel den alten Stand nicht.

**Beim Verlassen** (Startbildschirm oder Beenden) dasselbe Bild ohne Balken: „Das Spiel wird gespeichert …“, ohne Pause wie heute. `MainMenu._ready` schließt es, beim Beenden bleibt es bis zum Schluss (heute grauer Schirm). Speichern misslungen: Bild sofort weg, Meldung wie heute.

**Daten** in `data/settings.json`, im Spielstand nichts: `"loading": {"text": "Die Welt wird geladen …", "save_text": "Das Spiel wird gespeichert …", "margin": 16, "near": 32, "seconds": 10, "give_up": 30, "fade": 0.4}`

**Ränder**
- Der Umkreis geht mit der Figur, auch im Tunnel oder beim Gegner. Alle Modi und Klassen gleich. Bei Sichtweite 192 sind es rund 2,5-mal so viele Spalten, langsame PCs öffnen dann nach Punkt 5.
- `tools/schau/helfer.gd` (`_start`) und die Abläufe für `tools/bedienen.sh` müssen auf das Ende des Ladebilds warten, nach Zeit: Ohne 3D laufen viel mehr Bilder je Sekunde.
- Nebenbei gesehen: Kurz nach dem Start steht oben links „Anführer besiegt“, weil er noch nicht da ist (`hud.gd:280`). Erst zeigen, wenn es ihn schon einmal gab.

**Bewusst nicht:** Tipps, wechselnde Bilder, eigener Ton (die Musik läuft schon), Ladebild nach einer Niederlage.

**Fertig, wenn**
- Bilder 0,1 / 0,6 / 1,2 / 2 / 3,5 Sekunden nach dem Klick und das erste nach dem Öffnen, neues Spiel und `mit_klasse_44min`: Ladebild oder Landschaft ohne Löcher. Auf freiem Rechner höchstens 10 Sekunden (geschätzt 2 bis 4, auf dem belegten waren es 11 bis 60).
- Tests: Spielzeit 0 und kein Esc-Menü beim Laden · nach dem Öffnen sinkt die Figur weniger als 0,1 Blöcke · Ziel-Hinweis volle 8 s · `seconds` 0 öffnet beim Umkreis 32 · Welt ohne Ladebild hält nicht an · X beim Laden: alter Stand unverändert, Ende ohne Absturz · misslungenes Speichern: Ladebild weg.

**Entschieden:** Laden bis in den dichten Dunst statt nur die Nähe, kostet ein paar Sekunden, danach taucht nichts mehr in Stücken auf (zurück: `margin` größer) · die Welt steht still, bis man etwas sieht, sonst bekäme der Gegner Vorsprung (zurück: Pause-Zeile streichen) · fehlt nach 10 Sekunden noch der nächste Boden, wartet es weiter, lieber länger Ladebild als leerer Himmel (zurück: `give_up` 10) · X beim Laden speichert nicht (zurück: `_leave` statt `_quit`).

**Ideen, nicht bauen:** Schritte bis zur Bronzezeit · kurzes Abblenden nach einer Niederlage weit weg vom Lager, dort taucht das Land noch in Stücken auf · Tipps auf dem Ladebild.
