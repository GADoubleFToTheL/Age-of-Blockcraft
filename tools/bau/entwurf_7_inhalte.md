# Bauauftrag Etappe 7, Inhalte: 7.5 bis 7.11
Stand 25.12.2026. Skizze: `entwurf_7_inhalte_skizze.jpg`. Fertige Einträge zum Übernehmen: `entwurf_7_inhalte_daten.json` (dieselben Zahlen wie hier, je Datei „neu“ und „anders“; als Text einfügen, nicht die Datei neu schreiben lassen).
Wo hier „gerechnet“ steht, stammt die Zahl aus einem Rechenmodell, nicht aus dem Spiel. Gemessen wird sie im genannten Schritt.
Grundlage ist der zusammengeführte Stand (Oberfläche der Etappe 5 fertig). Die Welt (7.2 bis 7.4) und die Aufteilung von `villager.gd` (7.1) laufen nebenher.

## 0 Kurz
**Ziel:** Der Spieler hat zweieinhalb Stunden lang alle paar Minuten etwas Neues in der Hand und muss sich entscheiden, was er zuerst nimmt, statt am Ende alles zu haben.

| Augenblick | Was der Spieler heute erlebt | Was er danach erlebt |
|---|---|---|
| Minute 5 bis 20 | Er baut und wartet auf den ersten Angriff | Rauch am Himmel: ein verlassenes Lager, dann Räuber mit einer Kiste. Er geht hin oder nicht |
| Minute 15 bis 40 | Punkte im Überfluss, Stein liegt herum | Punkte reichen nie für alles, zweimal heißt es A oder B. Stein wird zu Türmen, Schleuderern und Steinhäusern |
| Minute 40 bis 60 | Nichts Neues, die Angriffe wachsen | Mittelalter: Burg, Ritter, Armbrust, Markt |
| Ab Minute 60 | Drei Waffen, die sich gleich anfühlen | Drei Waffen mit Aufgabe: Jede schlägt eine andere und verliert gegen eine andere |
| Ab Minute 100 | Den Gegner überrennen oder aufhören | Das Große Portal: fünf Minuten halten, dann gewonnen |

**Gestrichen, weil es kein eigenes Ergebnis bringt:** ein eigenes Material fürs Mittelalter (Stahl, Quader), Windmühle, Lazarett, Rammbock, Pferde, Palisaden als Gebäude.

## 1 Heute, gemessen
Gegner-Dorf, Normal, Mittel, aus vorhandenen Protokollen (`p76_arbeit/mess/nach_dorf_mittel.log`, `p72_arbeit/lauf3/dorf_M220_1.log`). Kein neuer Lauf nötig.

| Minute | 5 | 10 | 15 | 20 | 25 | 30 | 35 | 40 | 45 | 75 | 90 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Punkte übrig | 49 | 155 | 319 | 549 | 842 | 1065 | 1314 | 1547 | 1737 | 2916 | 3616 |
| Stein im Lager | 23 | 113 | 346 | 520 | 1109 | 1652 | 2055 | 2507 | 2920 | 4656 | 5802 |
| Lehm im Lager | 31 | 77 | 234 | 270 | 300 | 323 | 339 | 378 | 390 | 392 | 438 |

- Einnahme um Minute 30: rund 47 Punkte je Minute, davon nur 12 aus der Denkerhütte. Der Rest kommt aus abgelieferten Rohstoffen.
- Stein fließt ab Minute 20 mit 80 bis 135 Stück je Minute, als Abfall der Treppen zu den Erzen. Lehm nur mit rund 5 bis 10. **Überfluss ist Stein, nicht Lehm.**
- Knapp sind Holz (65 je Minute) und vor allem Metall: Ein Eisen kostet rund 2,4 Minuten Arbeit einer Person, ein Holz 4 Sekunden.
- Einheiten haben keine Beschreibung. Der Spieler erfährt nirgends, wofür eine gut ist.

## 2 Mittelalter, ohne alte Spielstände zu beschädigen (7.11)
**Regel:** Der Spielstand merkt sich die Kennung des Zeitalters, nicht nur die Nummer. Dann darf sich die Nummer ändern.

```gdscript
# scripts/research/research.gd
const OLD_AGES: Array[String] = ["stone_age", "bronze_age", "iron_age", "powder_age"]  ## Stände vor dem Mittelalter nennen nur die Nummer
# save_state: zusätzlich "age_id": age_id(age)      ("age" bleibt)
# load_state: statt age = int(state.get("age", 1))
var id: String = String(state.get("age_id", OLD_AGES[clampi(int(state.get("age", 1)), 1, OLD_AGES.size()) - 1]))
age = int(_ages.get(id, {}).get("number", 1))
```
Das gilt von selbst für beide Dörfer (beide haben ein `Research`). Die Klasse der Figur (`Hero`) hat eigenes Speichern und bleibt, wie sie ist. `SaveGame.VERSION` bleibt 1.

**Wo die Nummer 4 heute steht (alle Stellen gesucht), jeweils auf 5:** `ages.json` `powder_age` · `techs.json` `firearms`, `machine_guns`, `rocketry` · `buildings.json` `powder_mill` · `units.json` `pistoleer`, `machine_gunner`, `rocketeer` · `blocks.json` `sulfur_ore` · `ai.json` `"advance": 4`. Nicht betroffen: `modes.json` (`goal_age` 2), Ziele, Rezepte, Verzauberungen (nennen Kennungen). Im Code steht nirgends eine feste 4.

| Alter Stand | Danach |
|---|---|
| Zeitalter 1 bis 3 | unverändert |
| Zeitalter 4 | bleibt Pulverzeit (neue Nummer 5), beim Spieler und beim Gegner. Alles Erforschte bleibt. Mittelalter-Forschungen sind offen und nachholbar, keine ist für die Pulverzeit Pflicht |
| Runenkunde II oder Runenmeisterschaft schon erforscht | bleibt erforscht, auch wenn das Zeitalter dafür noch fehlt |
| Mehrere Denkerhütten | bleiben stehen und arbeiten. Neu bauen geht erst, wenn keine mehr steht |
| Ziel „Mittelalter erreicht“ in einem Pulverzeit-Stand | gilt beim Laden still als erreicht, ohne Punkte und ohne Meldung |
| Welt ohne Zahl (vor 7.2) | Gegner sind die Eberleute (rot wie bisher), keine Funde |

**Zuerst ein Beweisstück:** Unter `tests/saves/` ist kein Stand in der Pulverzeit. Schritt 1 legt mit dem **heutigen** Spiel einen an (`pulverzeit.sav`: beide Dörfer Zeitalter 4, „Schusswaffen“ erforscht, Pulvermühle, zwei Pistolenschützen). Später ist das nicht mehr echt nachzuholen.

## 3 Punkte, Stein und Lehm (7.5)
**Grundsatz:** Pflicht ist billig, Kür ist teuer. Punkte kommen aus Zeit und aus Taten, nicht aus Abraum.

| Quelle | Heute | Danach | Wo |
|---|---|---|---|
| Denkerhütte | 12 je Minute, beliebig viele | 12 je Minute, **eine je Dorf** | `study`: `"limit": 1` |
| Schreibstube (Mittelalter) | – | noch einmal 12, eine je Dorf | neues Gebäude |
| Rohstoffe im Lager | Stein, Holz 0,1 · Erde 0,05 · Lehm 0,2 · Feuerstein 1 · Erze, Schwefel, Schießpulver 0,5 · Bronze, Eisen 1 · Kristall 2 | nur Seltenes: **Bronze, Eisen 0,5 · Kristall 1**, alles andere 0 | `research_value` in `items.json` |
| Ziele | 425 zusammen | 525 (vier neue, Abschnitt 9) | `milestones.json` |
| „Schreiber“ (Wahl 1) | – | ein Drittel mehr aus beiden Häusern | `research_speed` ×1,33 |
| Modus „Lang“ | halbe Punkte | Faktor **0,67** statt 0,5 | `modes.json`: passt zu „alles dauert 1,5-mal so lang“, mit 0,5 kämen 20 Minuten Leerlauf |

**Rechnung bis Minute 60 (Normal):** Preise bis einschließlich Mittelalter 1490 Punkte (90 + 200 + 370 + 830, von jeder Wahl nur eine). Ausgegeben werden bis dahin im Mittel 1140, mit „Schreibern“ 1340. Niemand hat alles, jeder entscheidet.

| Gerechnet mit 300 zufälligen Spielern | Mit „Vorarbeitern“ | Mit „Schreibern“ |
|---|---|---|
| Höchster Punktestand bis Minute 60 (Mitte / 90 % / schlimmster) | 149 / 149 / 149 | 149 / 149 / 175 |
| Längste Zeit ohne neue Forschung (Mitte / 90 %) | 9,4 / 10,2 min | 7,2 / 8,1 min |
| Portalkunde erforscht (früh / Mitte / spät) | 90 / 111 / 126 min | 77 / 92 / 103 min |

Kein Preis bis zum Mittelalter liegt über 150: So bleibt auch der unter 150, der auf das Teuerste spart. Gegner auf „Mittel“: Eberleute 148, Falkenleute 149, Köhlerleute 152. Auf „Leicht“ bleiben ihm bis zu 555 übrig, auf „Schwer“ den Köhlerleuten kurz 247: Er wartet dort auf die Uhr, nicht auf Punkte. Das ist kein Fehler.
Der Anfang bleibt flott: Lager (10) und Denkerhütte (5) geben als Ziele zusammen 15 Punkte, „Steinwerkzeug“ kostet 10.

**Wohin Stein und Lehm fließen**

| Ab Minute | Stein (je Stück) | Lehm |
|---|---|---|
| 15 | „Mauerwerk“ 80, „Steinschleudern“ 40, Wachturm 60, Tor 40, Schleuderer 20 | „Mauerwerk“ 20, „Schreiber“ 40 |
| 24 | Aufstieg Eisenzeit 200 (heute 100), „Steinhäuser“ 100, Steinhaus 120 (zehn Plätze), „Wächter“ 150 | „Steinhäuser“ 30, Steinhaus 30 |
| 36 | Aufstieg Mittelalter 400, „Burgenbau“ 200, Burg 350, „Handel“ 100, Markt 60 | Aufstieg 80, „Schreibkunst“ 60, Schreibstube 60 |
| 45 | Markt: 120 Stein je Minute werden 30 Holz (die Sammler bringen 65) | Steinhäuser |
| 58 | Aufstieg Pulverzeit 500 (heute 150), Geschütztürme 200, Portal 800 | Steinhäuser |

Der Gegner braucht bis zur Pulverzeit rund 1800 Stein (heute 500), im ganzen Plan 3700 bis 4700 und 370 bis 410 Lehm. Das ist fast genau, was hereinkommt.

**Code dafür (alles in `scripts/`):**
- `research/research.gd`: `STATS` um `research_speed` erweitern. `"choice"`: Ist eine andere Forschung derselben Gruppe erforscht, sagt `research_problem` „Du hast „Schreiber“ gewählt“.
- `buildings/village.gd`: `research_per_second` gibt `stat("research_speed", total)` zurück.
- `buildings/build_mode.gd`: `limit_problem(id, data, village)` = „Steht schon“, wenn so viele stehen oder im Bau sind. Gefragt in `_find_problem`, beim Gegner in `_build`, in der Bauleiste (Kachel blass, „Steht schon“ statt Preis).
- `ai/ai_village.gd` `_work_on`: Punkte früherer Forschungsschritte zurücklegen, so wie heute schon die Rohstoffe. Ohne das kauft der Gegner Billiges und steigt nie auf.

**Beweis:** Zuerst das gespielte Dorf, das noch nie gemessen wurde: `tools/messen/dorf.gd` bekommt `SPIELER=1`. Dann führt ein zweites `AiVillage` das Dorf des Spielers nach einem eigenen Plan (Reihenfolge im Baum von oben nach unten, keine Angriffe). Danach je ein Lauf:

| Lauf | Soll | Wenn nicht: diese eine Zahl |
|---|---|---|
| `SPIELER=1 DAUER=60`, vorher und nachher | höchstens 850 Punkte nach Schritt 2, 550 nach Schritt 6, **150 ab Schritt 7** (heute hat der Gegner in Minute 60 rund 2350) | über 150: `study` 0,2 → 0,18. Länger als 10 min nichts Neues: → 0,22 |
| `STUFE=Mittel RAID=tot DAUER=60` | Zeitalter 2 / 3 / Pulverzeit bei 15,0 / 24,9–28,3 / rund 54 min, je ± 3 | zu spät: Preis von „Bronzewerkzeug“ bzw. „Eisenwerkzeug“ −10 |

Der zweite Lauf gilt für Schritt 2, solange es noch vier Zeitalter gibt. Mit dem Mittelalter rückt die Pulverzeit absichtlich nach hinten (Konzept, Abschnitt 4). **Das Häkchen bei 7.5 kommt erst nach Schritt 7:** Vorher fehlen die Ausgaben, die den Rest unter 150 halten.

## 4 Der Forschungsbaum
**Bild:** `entwurf_7_inhalte_skizze.jpg` (echte Maße, Ersatzbilder mit gelbem Punkt).

| Maß bei 1152 × 648 | Wert |
|---|---|
| Spalten | 5, je 196 breit, Abstand 20. Eingerückte Kacheln 184 und 172 |
| Zeilen je Spalte | Steinzeit 6 · Bronzezeit 6 · Eisenzeit 5 · Mittelalter 5 · Pulverzeit 6, dazu im nächsten Zeitalter „Aufsteigen“. Platz ist für 7 |
| Kachel | 52 hoch. Punkte und höchstens zwei Rohstoffe, mehr passt nicht nebeneinander |
| Schrift der Namen | bei fünf Spalten 14 statt 15, sonst stoßen „Dorfgemeinschaft“ und „Raketentechnik“ an Haken und Schloss (nachgemessen: 116 von 110 Punkten Platz) |
| Seite „Magie“ | drei Spalten (Eisenzeit, Mittelalter, Pulverzeit) mit 1, 1 und 2 Kacheln |

**So sieht eine Wahl aus:** Beide Kacheln stehen direkt untereinander, ohne Linie. Auf der Fuge dazwischen sitzt rechts ein kleines Schild „oder“ (46 × 17, Mitte 58 vom rechten Rand; verdeckt weder Preis noch Schloss).

| Zustand | Kacheln | Zeile unten beim Zeigen |
|---|---|---|
| noch offen | beide hell, Schild gold | „Feldherren: … Nur eins von beiden: Wächter oder Feldherren.“ |
| erster Klick auf eine von beiden | sie bleibt hell | stattdessen in Orange: „Noch einmal klicken: Feldherren gilt für immer, Wächter fällt weg.“ Zeigt die Maus woandershin, ist das vergessen |
| zweiter Klick | gewählte grün mit Haken, andere blass mit Schloss, statt Preis „nicht gewählt“, Schild grau | „Wächter: … (Du hast „Feldherren“ gewählt)“ |

**Sätze:** Was eine Forschung freischaltet, hängt das Fenster selbst an („Neu: Burg und Ritter.“, aus `"requires_tech"`), hier steht nur der Rest. „Schreiber“ nennt die Schreibstube und „Wächter“ die Burg erst ab Schritt 7, vorher gibt es beide nicht.

| Kennung | Name | Punkte | Kosten | Braucht | Wirkung | Satz für den Spieler |
|---|---|---|---|---|---|---|
| | **1 Steinzeit (wie heute)** | | | | | |
| `stone_tools` | Steinwerkzeug | 10 | 10 Holz 5 Stein | – | `mining_speed` ×1,25 | Figur und Dorfbewohner bauen 25 % schneller ab. |
| `baskets` | Tragekörbe | 15 | 20 Holz | Steinwerkzeug | `carry_capacity` +5 | Dorfbewohner tragen 5 Stück mehr. |
| `scaffolding` | Baugerüst | 15 | 20 Holz | Steinwerkzeug | `build_speed` ×1,5 | Baustellen werden 50 % schneller fertig. |
| `fire` | Feuer | 10 | 10 Holz 3 Feuerstein | – | – | Voraussetzung für die Bronzezeit. |
| `community` | Dorfgemeinschaft | 25 | 30 Holz 10 Lehm | Feuer | `population` +5 | Platz für 5 Leute mehr. |
| `paths` | Trampelpfade | 15 | 15 Stein | – | `unit_speed` ×1,2 | Deine Leute laufen 20 % schneller. |
| | **2 Bronzezeit** | | | | | |
| `smelting` | Schmelzen | 20 | 20 Stein 10 Lehm | Feuer | – | Die Schmelze macht aus Kupfer- und Zinnerz Bronze. |
| `bronze_tools` | Bronzewerkzeug | 30 | 10 Bronze 10 Holz | Steinwerkzeug, Schmelzen | `mining_speed` ×1,25 | Figur und Dorfbewohner bauen noch einmal 25 % schneller ab. |
| `slings` | **neu** Steinschleudern | 30 | 15 Holz 40 Stein | Steinwerkzeug | – | Schleuderer kosten fast nur Stein. |
| `masonry` | **neu** Mauerwerk | 50 | 80 Stein 20 Lehm | Baugerüst | – | Der Wachturm schießt auf Angreifer, durch das Tor kommen nur du und deine Leute. |
| `scribes` | **neu** Schreiber **Wahl** | 70 | 40 Lehm 20 Holz | – | `research_speed` ×1,33 | Denkerhütte und Schreibstube bringen ein Drittel mehr Forschungspunkte. |
| `overseers` | **neu** Vorarbeiter **Wahl** | 70 | 60 Holz | – | `mining_speed` ×1,25 `unit_speed` ×1,1 | Figur und Dorfbewohner bauen 25 % schneller ab, deine Leute laufen 10 % schneller. |
| | **3 Eisenzeit** | | | | | |
| `iron_working` | Eisenverhüttung | 40 (heute 30) | 20 Stein 10 Bronze | Schmelzen | – | Der Rennofen macht aus Eisenerz Eisen. |
| `iron_tools` | Eisenwerkzeug | 60 (heute 40) | 10 Eisen 10 Holz | Bronzewerkzeug, Eisenverhüttung | `mining_speed` ×1,25 | Figur und Dorfbewohner bauen noch einmal 25 % schneller ab. Nötig für Kristallerz. |
| `stone_houses` | **neu** Steinhäuser | 80 | 100 Stein 30 Lehm | Mauerwerk | – | Ein Steinhaus hat Platz für 10 Leute und kostet kaum Holz. |
| `guards` | **neu** Wächter **Wahl** | 130 | 150 Stein 20 Feuerstein | – | `tower_damage` ×1,5 `toughness` ×1,5 | Türme und Burg machen 50 % mehr Schaden, alle Gebäude halten 50 % mehr aus. |
| `warlords` | **neu** Feldherren **Wahl** | 130 | 60 Holz 20 Feuerstein | – | `damage` ×1,2 | Deine Soldaten und du machen 20 % mehr Schaden. |
| `rune_lore` | Runenkunde | 60 (heute 30) | 3 Kristall | Eisenwerkzeug | – | Verzauberungen der Stufe I. |
| | **4 Mittelalter** | | | | | |
| `castles` | **neu** Burgenbau | 110 | 200 Stein 40 Holz | Steinhäuser | – | Die Burg schießt auf Angreifer und bildet Ritter aus. |
| `crossbows` | **neu** Armbrüste | 150 | 40 Holz 30 Feuerstein | Burgenbau | – | Bolzen schlagen durch jede Rüstung. |
| `plate_armor` | **neu** Plattenrüstung | 150 | 25 Eisen | Burgenbau | `armor` +1 | Alle Soldaten bekommen 1 Rüstung mehr. |
| `letters` | **neu** Schreibkunst | 150 | 60 Lehm 40 Holz | – | – | Die Schreibstube bringt noch einmal so viele Forschungspunkte wie die Denkerhütte. |
| `trade` | **neu** Handel | 120 | 60 Holz 100 Stein | – | – | Der Markt tauscht übrigen Stein gegen Holz. |
| `rune_lore_2` | Runenkunde II | 150 (heute 50, Eisenzeit) | 5 Kristall 20 Mana | Runenkunde | – | Verzauberungen der Stufe II. |
| | **5 Pulverzeit** | | | | | |
| `firearms` | Schusswaffen | 100 (heute 50) | 10 Eisen 10 Schwefel | Eisenwerkzeug | – | Die Pulvermühle macht aus Schwefel und Holz Schießpulver. |
| `machine_guns` | Dauerfeuer | 150 (heute 80) | 20 Eisen 20 Schießpulver | Schusswaffen | – | Das Maschinengewehr schießt, solange du die Taste hältst. |
| `rocketry` | Raketentechnik | 250 (heute 120) | 30 Eisen 40 Schießpulver | Dauerfeuer | – | Raketen reißen Krater. |
| `cannon_towers` | **neu** Geschütztürme | 200 | 20 Eisen 200 Stein | Schusswaffen | – | Die Kugeln des Geschützturms treffen mehrere auf einmal. |
| `recruits` | **neu** Rekruten **Wahl** | 250 | 150 Holz | – | `population` +10 `train_speed` ×2 | Platz für 10 Leute mehr, und die Ausbildung dauert nur halb so lange. |
| `elite` | **neu** Garde **Wahl** | 250 | 30 Eisen | – | `damage` ×1,25 `armor` +1 | Deine Soldaten und du machen 25 % mehr Schaden und haben 1 Rüstung mehr. |
| `rune_mastery` | Runenmeisterschaft | 200 (heute 80, Eisenzeit) | 8 Kristall 40 Mana | Runenkunde II | – | Verzauberungen der Stufe III. |
| `portal_lore` | **neu** Portalkunde | 250 | 10 Kristall 40 Mana | Runenmeisterschaft | – | Steht das Große Portal nach dem Einschalten fünf Minuten, hast du es geschafft. |

**Warum diese drei Wahlen:** Es geht jedes Mal darum, wen man einsetzt, und beide Seiten stimmen für jemanden.

| Wahl | A | B | Wer nimmt was |
|---|---|---|---|
| 1 Bronzezeit | Schreiber: schneller forschen | Vorarbeiter: mehr Rohstoffe | Wer zur Magie und zum Portal will: A (Portalkunde rund 19 Minuten früher). Wer ein großes Heer will: B |
| 2 Eisenzeit | Wächter: Türme und Mauern halten | Feldherren: draußen gewinnen | Wer sich verteidigt und das Portal hält: A. Wer das Gegner-Lager stürmt: B |
| 3 Pulverzeit | Rekruten: zehn Plätze mehr, doppelt so schnell Nachschub | Garde: jeder Einzelne besser | Viele Billige: A. Wenige Teure (Ritter, eigene Figur): B |

**Code:** `ui/research_tree.gd` (Schild, Zustand „nicht gewählt“, zweiter Klick, Schriftgröße). `STATS` bekommt je Schritt die Werte, die er braucht: `research_speed` (Dorf), `toughness` (`Building.take_damage`: Schaden geteilt durch den Wert, die Lebenszahl bleibt), `tower_damage` (Schuss der Türme und der Burg), `train_speed` (`Building.train_seconds_left`: Ausbildungszeit geteilt durch den Wert). `damage`, `armor`, `population` und die Tempo-Werte wirken schon heute ohne Code, auch auf die Figur.

## 5 Gebäude und Einheiten (7.6, 7.7)
### 5.1 Gebäude: jedes hat eine Aufgabe, die kein anderes hat
| Kennung, Name | Ab | Preis | Leben, Bauzeit, Größe | Besonderes in den Daten |
|---|---|---|---|---|
| `stone_house` **Steinhaus** | Steinhäuser | 120 Stein 30 Lehm 10 Holz | 500, 25 s, 4×3×3 | `population` +10 |
| `scriptorium` **Schreibstube** | Schreibkunst | 60 Holz 60 Lehm 60 Stein | 250, 25 s, 3×3×3 | 0,2 Punkte je s · `limit` 1 |
| `market` **Markt** | Handel | 80 Holz 60 Stein | 250, 20 s, 4×2×3 | Rezept 20 Stein → 5 Holz in 10 s, `"keep": {"stone": 200}` |
| `castle` **Burg** | Burgenbau | 350 Stein 60 Holz 10 Eisen | 2500, 60 s, 6×5×5 | Schaden 8 alle 0,8 s, Reichweite 16 · `opens` "training" · `limit` 1 |
| `watchtower` **Wachturm** | Mauerwerk | 20 Holz 60 Stein | 400, 15 s, 2×5×2 | `population` -1 · Schaden 5 alle 2 s, Reichweite 14 |
| `gate` **Tor** | Mauerwerk | 30 Holz 40 Stein | 600, 15 s, 4×4×1 | `passage` [1, 2]: die zwei mittleren Spalten |
| `cannon_tower` **Geschützturm** | Geschütztürme | 200 Stein 15 Eisen 20 Schießpulver | 800, 30 s, 3×5×3 | `population` -2 · Schaden 40 alle 4 s, Reichweite 20, Mindestabstand 5 · Explosion 2,5 |
| `great_portal` **Großes Portal** | Portalkunde | 800 Stein 60 Eisen 200 Mana | 4000, 240 s, 7×6×3 | `opens` "portal" · `"portal": {"seconds": 300}` · `limit` 1 |

Unverändert: Hütte, Lager, Werkbank, Kaserne, Schmelze, Schmiede, Rennofen, Kristallschrein, Runentisch, Pulvermühle (nur Zeitalter 4 → 5). Denkerhütte bekommt `limit` 1. Das sind 19 Gebäude, die Bauleiste fasst in zwei Reihen 20. Reihenfolge der Leiste: Wohnen, Lager, Punkte, Werkstätten, Magie, Heer, Schutz, Portal (`"reihenfolge"` in der Vorlage; Spielstände nennen Kennungen, die Reihenfolge ist frei).

**Was beim Zeigen auf den Knopf steht:** `"description"` in der Vorlage. `about_text` in `ui/hud.gd` lernt den Platzhalter `{range}`.

### 5.2 Wachturm und Tor (7.6)
**Der Augenblick:** Minute 20, die Glocke läutet. Der Spieler ist unten im Stollen. Er will wissen, dass zu Hause jemand aufpasst, aber nicht, dass er überflüssig ist.

| | Wachturm | Tor |
|---|---|---|
| Was es tut | Schießt alle 2 Sekunden einen Pfeil auf den nächsten Angreifer in 14 Blöcken, nie auf Gebäude. Baustellen schießen nicht | Eigene Leute und die Figur laufen durch die zwei mittleren Spalten (3 hoch). Für Fremde ist es zu |
| Was der Spieler sieht und hört | Pfeil aus der Turmkrone, Bogenton. Ein Wächter steht oben (Teil des Modells) | Kommt jemand Eigenes näher als 3 Blöcke, gehen die Flügel auf, Holz knarrt |
| Grenze | Braucht freie Sicht (`Combat.has_sight`) und einen Platz im Dorf | Angreifer schlagen auf das Tor ein, wenn es ihr nächstes Ziel ist, sonst graben sie sich wie heute durch die Mauer (Stein 3 bis 7 Sekunden je Block) |

Wie viel ein Turm wert ist (gerechnet; + = Verteidiger behalten so viel Leben übrig, − = Angreifer gewinnen):

| Angriff auf „Mittel“ | ohne Turm | mit Türmen |
|---|---|---|
| Minute 20: 4 Keulen gegen 3 eigene | −0,57 | 1 Turm: +0,34 |
| Minute 20: niemand daheim | verloren | 1 Turm: −0,32 · 2 Türme: +0,69 |
| Minute 34: 6 Keulen, 4 Speere gegen 6 eigene | verloren | bis 3 Türme verloren · 4 Türme: +0,45 |
| Minute 44: 14 Angreifer gegen 10 eigene | +0,11 | 1 Turm: +0,47 · 3 Türme: +0,71 |

Ein Turm zählt so viel wie anderthalb bis zwei Keulenkämpfer und kostet wie einer einen Platz. Er hilft, ersetzt aber kein Heer.

**Code:** Turm: `Building.tick_tower(delta)`, aufgerufen neben `tick_training` in `world.gd` `_process`. Ziel über `Combat.nearest(Combat.targets_of(village.enemies, false), …)`, Schuss über `Arrow.shoot` mit dem Gebäude als Schützen (geht heute schon, `village` ist da). Gesucht wird nur alle 0,5 s, solange niemand da ist. Plätze: `Village.population_limit` zieht negative `population` schon ab Baubeginn ab, und `limit_problem` verlangt einen freien Platz, sonst der vorhandene Satz „Kein Platz (15 von 15) – bau eine Hütte“ (`room_problem`). Ohne das wären Türme gratis, sobald das Dorf voll ist. Beim Gegner gilt `_with_room` dann auch für Türme. Tor: `Building.blocked_columns(buildings, village)` sperrt im **eigenen** Dorf die Spalten aus `"passage"` nur oberhalb von 3 Blöcken (drei Aufrufer in den Dateien der Leute). Zusammenstoß: Der Durchgang ist ein eigener Körper mit `collision_layer` 8 (Tore des Spielers) oder 16 (alle anderen). Die Werte 1, 2 und 4 sind belegt (Welt, Leute und Laub, Fackeln). `collision_mask` der Figur und ihrer Leute: 1 + 16, von Gegnern und Räubern: 1 + 8. Zielen und Abreißen treffen das ganze Tor.

### 5.3 Einheiten: jede ist gegen jemanden gut
| Einheit | Zeitalter, Haus | Preis, Ausbildung | Leben | Schaden / Pause | Reichweite | Rüstung | Tempo | Satz im Ausbildungsfenster |
|---|---|---|---|---|---|---|---|---|
| `clubman` Keulenkämpfer | 1 Kaserne | 25 Holz, 15 s | 40 | 4 / 1,2 s | 1,6 | 0 | 4 | Billig und schnell da. Viele davon halten jeden auf, der keine Rüstung trägt. |
| `slinger` Schleuderer **neu** | 2 Kaserne | 5 Holz 20 Stein, 15 s | 30 | 5 / 1,5 s | 10 | 0 | 4 | Fernkämpfer aus fast nur Stein. Gut gegen Keulenkämpfer, prallt an Rüstung ab. |
| `spearman` Speerträger | 2 Kaserne | 20 Holz 5 Bronze, 20 s | 60 | 7 / 1,2 s | 2 | 1 | 4 | Hält mehr aus als Keulenkämpfer und trifft weiter. Gut gegen Keulen und Schützen. |
| `swordsman` Schwertkämpfer | 3 Kaserne | 10 Holz 8 Eisen, 25 s | 90 | 11 / 1 s | 1,6 | 3 | 4 | Stark im Nahkampf und gepanzert. Schwach gegen Armbrust und Maschinengewehr. |
| `archer` Bogenschütze | 3 Kaserne | 30 Holz 3 Eisen, 25 s | 45 | 6 / 1,8 s | 12 | 0 | 4 | Trifft von weitem. Stell jemanden davor, gegen Rüstung hilft er wenig. |
| `crossbowman` Armbrustschütze **neu** | 4 Burg | 20 Holz 5 Eisen, 30 s | 55 | 26 / 3 s | 13 | 0 | 4 | Schlägt durch jede Rüstung: gut gegen Ritter und Schwertkämpfer. Lädt langsam. |
| `knight` Ritter **neu** | 4 Burg | 12 Eisen 10 Holz, 40 s | 140 | 12 / 1,2 s | 1,6 | 6 | 3,4 | Pfeile und Maschinengewehre prallen fast ab. Schwach gegen Armbrust und Pistole. |
| `pistoleer` Pistolenschütze | 5 Kaserne | 6 Eisen 5 Schießpulver, 25 s | 75 | 15 / 1,1 s | 8 | 0 | 4,8 | Schnell und nah dran: gut gegen Ritter und Raketen, schwach gegen MG-Schützen. |
| `machine_gunner` MG-Schütze | 5 Kaserne | 10 Eisen 10 Schießpulver, 35 s | 100 | 7 / 0,2 s | 16 | 1 | 3 | Hält ganze Trupps auf, läuft aber langsam. Seine Kugeln prallen an Rittern ab. |
| `rocketeer` Raketenschütze | 5 Kaserne | 12 Eisen 15 Schießpulver, 40 s | 70 | 50 / 4 s | 20 (ab 6) | 0 | 3,6 | Gegen Gebäude und dichte Trupps. Aus der Nähe wehrlos: Stell Ritter davor. |

**Das Prinzip steckt schon im Spiel:** Rüstung zieht von **jedem** Treffer etwas ab, mindestens 1 bleibt. Viele kleine Treffer (Maschinengewehr 7, Bogen 6) prallen an 6 Rüstung ab, ein großer (Armbrust 26) nicht. Dafür braucht es keine Bonus-Tabelle.

**Kampf bei gleichem Eisen** (60 Eisen je Seite, gerechnet; + = Zeile gewinnt, Zahl = Anteil Leben, der übrig bleibt):

| | Schwert | Bogen | Armbrust | Ritter | Pistole | MG | Rakete |
|---|---|---|---|---|---|---|---|
| Armbrust | **+0,72** | +0,78 | . | **+0,70** | ±0 | −0,31 | ±0 |
| Ritter | ±0 | +0,90 | −0,70 | . | −0,60 | **+0,46** | **+0,69** |
| Pistole | +0,65 | +0,79 | ±0 | **+0,52** | . | −0,49 | **+0,23** |
| Maschinengewehr | +0,70 | +0,87 | +0,29 | −0,47 | **+0,60** | . | +0,38 |
| Rakete | −0,73 | +0,76 | ±0 | −0,69 | −0,25 | −0,52 | . |

Gemischt lohnt sich: 3 Raketen allein verlieren gegen 8 Keulen (−0,63). 3 Raketen hinter 2 Rittern schlagen 4 Maschinengewehre (+0,88) und 7 Pistolen (+0,35). 3 Maschinengewehre halten 18 Keulen auf (+0,74).
**So unterscheiden sich die drei Schusswaffen jetzt** (heute gewinnen alle drei gegen alles Frühere): Pistole = schneller Jäger auf 8 Blöcke, Maschinengewehr = langsame Stellung, Rakete = Belagerung.

**Eigene Figur:** Armbrust aus der Schmiede: 26 Schaden alle 2,2 s, 45 Blöcke weit, schießt Pfeile (Bogen: 6 je 1,0 s). Plattenrüstung: +6, drei Plätze für Verzauberungen. Beide Rezepte stehen in einer neuen Reihe „Mittelalter“ im Inventar.

**Code:** `"min_range"`: Wer näher ist, wird nicht beschossen. Der Schütze nimmt den nächsten, der weiter weg ist, sonst wartet er (Ziel-Wahl der Soldaten und `tick_tower`). `"building_factor"` steht bei der Rakete unter `"explosion"`: `Explosion.blast` nimmt es für `Building`-Ziele mal (heute wirkt es bei Explosionen nicht). `ui/train_window.gd`: Beim Zeigen steht die Beschreibung der Einheit in der Zeile, in der sonst der Grund steht, der Grund dahinter in Klammern.
**Markt, zwei Fallen:** `tick_recipe` tauscht nur, was über `"keep"` liegt, und nur aus dem Dorf-Vorrat, nie aus dem Rucksack. Und `AiVillage.raw_needs` muss Rezepte mit `"keep"` überspringen: Sonst holen die Sammler des Gegners Stein statt Holz, sobald Holz fehlt.

### 5.4 Die beiden neuen Aufstiege und das Neue auf dem Banner
| Aufstieg | Preis | Pflicht | Die drei Zeilen (`"news"`) |
|---|---|---|---|
| Bronzezeit | wie heute | wie heute | Kupfer (wie heute) · Schmiede: „„Schmelzen“, dann „Bronzewerkzeug“: Speerträger, Rüstung.“ · Wachturm: „„Mauerwerk“: Wachturm und Tor halten Angreifer auf.“ |
| Eisenzeit | 150 Holz, **200** Stein, 20 Bronze | wie heute | wie heute |
| **Mittelalter** | 400 Stein, 80 Lehm, 10 Eisen | Eisenwerkzeug, Mauerwerk | Burg: „„Burgenbau“: eine Burg, die schießt, und Ritter.“ · Armbrust: „„Armbrüste“ schlagen durch jede Rüstung.“ · Markt: „„Handel“: Der Markt macht aus Stein Holz.“ |
| Pulverzeit | 200 Holz, **500** Stein, **25** Eisen | Eisenwerkzeug, **Burgenbau** | Schwefel und Pulvermühle wie heute · Portal: „Auf der Seite „Magie“: der Weg zum Großen Portal.“ |

Farbe und Bild des Mittelalters: `icons/buildings/castle`.

## 6 Drei Völker (7.8)
**Der Augenblick:** Neue Partie, Minute 2. Der Spieler liest, wer nebenan wohnt, und überlegt sofort, was dagegen hilft. In der nächsten Partie ist es ein anderes Volk, und der alte Plan passt nicht mehr.

| | Eberleute `boar` | Falkenleute `falcon` | Köhlerleute `charcoal` |
|---|---|---|---|
| Art | früher Angreifer, Nahkampf | Schützen und Türme | lange ruhig, dann Schusswaffen |
| Stoff `cloth`, Schimmer `color` | Rot `#d8392c`, `#ff7a6a` | Gelb `#e8b01e`, `#ffd37a` | Kohle `#34313a`, `#8d8a96` |
| Abstand zum Blau des Spielers (normal / Rot-, Grün-, Blauschwäche; unter 0,1 verwechselbar) | 0,32 / 0,26 / 0,28 / 0,34 | 0,38 / 0,34 / 0,40 / 0,30 | 0,30 / 0,32 / 0,29 / 0,28 |
| Erster Angriff „Mittel“ | 20 min, 4 Leute | 26 min, 5 Leute | 30 min, 4 Leute |
| Wächst um, Pause, Wache | 2, 240 s, 3 | 2, 260 s, 4 | 3, 300 s, 4 |
| Soldaten am Ende (höchstens 30) | 12 Keulen, 6 Speere, 5 Schwerter, 4 Ritter, 3 Raketen | 8 Bögen, 7 Armbrüste, 5 Schleudern, 4 Keulen, 3 MG, 2 Ritter | 8 Pistolen, 6 Keulen, 5 MG, 4 Raketen, 4 Ritter, 3 Speere |
| Wahl 1 / 2 / 3 | Vorarbeiter / Feldherren / Rekruten | Schreiber / Wächter / Garde | Schreiber / Feldherren / Garde |
| Türme | 2 Wachtürme, Burg | 4 Wachtürme, Burg, 2 Geschütztürme | 1 Wachturm, Burg, 2 Geschütztürme |
| Pulverzeit frühestens | 58 min | 58 min | 47 min |
| Begrüßung `hello` | „Deine Nachbarn sind die Eberleute. Sie kommen früh und kämpfen von nah: Türme und Schützen halten sie auf.“ | „Deine Nachbarn sind die Falkenleute. Sie schießen von weitem und bauen Türme: Rüstung und schnelle Leute helfen.“ | „Deine Nachbarn sind die Köhlerleute. Sie bleiben lange ruhig und kommen dann mit Schusswaffen: Greif früh an oder rüste dich.“ |

Grün und Lila sind durchgefallen (Abstand 0,07 und 0,04 bei Farbschwäche). Das sichere Zeichen bleibt der Balken mit weißem Dreieck (4.4).

**Was sonst jeder Gegner nutzt:** Steinhaus ab 38 min, Schreibstube und Markt ab 45 bis 62 min, Großes Portal ab 118 min. **Was er nicht nutzt:** das Tor (er baut keine Mauern; erlaubt ist es ihm, ein Plan-Schritt genügt), Werkbank, Schmiede und Runentisch (wie heute, die braucht nur eine Figur).

**Pläne** (Zahl = so viele insgesamt, „ab“ = Minute auf „Mittel“; „Leicht“ ×2, „Schwer“ ×0,8). Im Plan steht jeder Aufstieg **vor** den Soldaten, die Eisen kosten: Sonst bildet er bei jedem Verlust erst wieder Soldaten aus und steigt nie auf.

**Eberleute:** Lager 2 · Hütte · Lager 3 · „Steinwerkzeug“ · Denkerhütte · Lager 4 · Kaserne · Keulenkämpfer 2 · „Tragekörbe“ · Hütte 2 · „Feuer“ · **Aufstieg 2** (ab 15) · Keulenkämpfer 4 · „Trampelpfade“ · Hütte 3 · Keulenkämpfer 6 · Lager 5 · Hütte 4 · Lager 6 · „Schmelzen“ · Schmelze · Hütte 5 · „Bronzewerkzeug“ · **Aufstieg 3** · „Eisenverhüttung“ · Rennofen · „Eisenwerkzeug“ · „Baugerüst“ · „Mauerwerk“ · Keulenkämpfer 8 · Lager 7 · Wachturm · „Vorarbeiter“ · Hütte 6 · Kaserne 2 · Lager 9 · Hütte 7 · **Aufstieg 4** (ab 36) · „Steinhäuser“ · „Burgenbau“ · **Aufstieg 5** (ab 58) · Schwertkämpfer 3 · Speerträger 4 · Steinhaus · Burg · „Feldherren“ · Ritter 2 · Wachturm 2 · „Handel“ · Markt · „Plattenrüstung“ · Ritter 4 · Schwertkämpfer 5 · Keulenkämpfer 12 · „Schreibkunst“ · Schreibstube · „Schusswaffen“ · Pulvermühle · Steinhaus 3 · „Dauerfeuer“ · „Raketentechnik“ · Raketenschütze 3 · „Rekruten“ · Speerträger 6 · „Runenkunde“ (ab 75) · Kristallschrein (ab 75) · „Runenkunde II“ (ab 88) · „Runenmeisterschaft“ (ab 98) · „Portalkunde“ (ab 108) · Großes Portal (ab 118)

**Falkenleute:** Lager 2 · Hütte · Lager 3 · „Steinwerkzeug“ · Denkerhütte · Lager 4 · Kaserne · Keulenkämpfer 2 · „Tragekörbe“ · Hütte 2 · „Feuer“ · **Aufstieg 2** (ab 15) · Keulenkämpfer 4 · „Trampelpfade“ · Hütte 3 · Lager 5 · Hütte 4 · Lager 6 · „Schmelzen“ · Schmelze · „Steinschleudern“ · Schleuderer 4 · Hütte 5 · „Bronzewerkzeug“ · **Aufstieg 3** · „Eisenverhüttung“ · Rennofen · „Eisenwerkzeug“ · „Baugerüst“ · „Mauerwerk“ · Lager 7 · Bogenschütze 4 · Wachturm 2 · „Schreiber“ · Hütte 6 · Kaserne 2 · Lager 9 · Hütte 7 · **Aufstieg 4** (ab 36) · „Steinhäuser“ · „Burgenbau“ · **Aufstieg 5** (ab 58) · Bogenschütze 6 · Steinhaus · „Wächter“ · Wachturm 4 · Burg · „Armbrüste“ · Armbrustschütze 4 · „Schreibkunst“ · Schreibstube · Bogenschütze 8 · Schleuderer 5 · Armbrustschütze 7 · „Plattenrüstung“ · „Handel“ · Markt · Steinhaus 3 · „Schusswaffen“ · Pulvermühle · „Dauerfeuer“ · MG-Schütze 3 · „Garde“ · „Geschütztürme“ · Geschützturm 2 · Ritter 2 · „Runenkunde“ (ab 75) · Kristallschrein (ab 75) · „Runenkunde II“ (ab 88) · „Runenmeisterschaft“ (ab 98) · „Portalkunde“ (ab 108) · Großes Portal (ab 118)

**Köhlerleute:** Lager 2 · Hütte · Lager 3 · „Steinwerkzeug“ · Denkerhütte · Lager 4 · Kaserne · Keulenkämpfer 2 · „Tragekörbe“ · Hütte 2 · „Feuer“ · **Aufstieg 2** (ab 15) · Keulenkämpfer 4 · „Trampelpfade“ · Hütte 3 · Lager 5 · Hütte 4 · Lager 6 · „Schmelzen“ · Schmelze · Hütte 5 · „Bronzewerkzeug“ · **Aufstieg 3** · „Eisenverhüttung“ · Rennofen · „Eisenwerkzeug“ · „Baugerüst“ · „Mauerwerk“ · „Schreiber“ · Lager 7 · Speerträger 3 · Wachturm · Hütte 6 · Kaserne 2 · Lager 9 · Hütte 7 · **Aufstieg 4** (ab 33) · „Steinhäuser“ · „Burgenbau“ · **Aufstieg 5** (ab 47) · Keulenkämpfer 6 · Steinhaus · „Schreibkunst“ · Schreibstube · „Schusswaffen“ · Pulvermühle · Pistolenschütze 4 · „Dauerfeuer“ · MG-Schütze 2 · Pistolenschütze 8 · „Feldherren“ · Burg · „Handel“ · Markt · „Raketentechnik“ (ab 60) · Raketenschütze 2 (ab 60) · MG-Schütze 5 · Raketenschütze 4 (ab 60) · Steinhaus 3 · „Plattenrüstung“ · „Garde“ · „Geschütztürme“ · Geschützturm 2 · Ritter 4 · „Runenkunde“ (ab 75) · Kristallschrein (ab 75) · „Runenkunde II“ (ab 88) · „Runenmeisterschaft“ (ab 98) · „Portalkunde“ (ab 108) · Großes Portal (ab 118)

**Daten und Code:** `data/ai.json` behält das Gemeinsame (Entfernung, Anführer, `unit_limit` 64, `attack` als Grundwerte) und bekommt `"nations"` mit je Name, Farben, `hello`, `attack` (nur Abweichungen), `plan`.
- `GameSession.nation` (Vorgabe `boar`). `GameData.load_game` legt für `AI_PATH` die Werte des Volkes über die gemeinsamen, **bevor** Modus und Stufe rechnen.
- `world.gd`: Neue Welt mit Zahl: Volk = Platz `seed_of("nation") % 3` in der Liste, gemerkt als `header["world"]["nation"]` (kein neues Format, der Eintrag ist ein Wörterbuch). Fehlt er, sind es die Eberleute. `ai_config` erst danach laden.
- Das Startmenü nennt die Zahlen der Eberleute (`main_menu.gd` setzt `nation` beim Öffnen zurück). Sie kommen am frühesten, „Kein Angriff in den ersten 20 Minuten“ stimmt damit für alle. Das Pausenmenü nennt von selbst die des laufenden Spiels.
- `hud.gd`: „Eberleute: 160 Blöcke, rechts“ statt „Gegner-Dorf: …“. 90 Sekunden nach Beginn eines neuen Spiels einmal `hello` als Meldung, 10 Sekunden lang.
- `test_data.gd` (Plan machbar, höchstens 64 Leute auf „Schwer“, Farben) läuft über alle drei. `test_game_end.gd` (Zeile 314) erwartet `ai.json` unverändert und bekommt das Volk dazu. `tools/messen/dorf.gd` nimmt `VOLK=falcon`.

## 7 Entdecken (7.9)
**Der Augenblick:** Minute 5, das Lager steht, die Leute hacken Holz. Hinter dem Wald steigt Rauch auf. Geh ich hin?

| Minute | Fund | Entfernung, Landschaft | Beute (in den Dorf-Vorrat) | Wachen | Meldung (friedliche Welt) |
|---|---|---|---|---|---|
| 5 | `camp` Verlassenes Lager | 55–85, Wald, Wiese | 10 Bronze 10 Feuerstein | keine | „Rauch am Himmel: Dort steht ein verlassenes Lager.“ |
| 11 | `robbers` Räuberlager | 70–110, Wiese, Wald | 10 Bronze 6 Eisen | 3 Keulenkämpfer | „Räuber lagern in der Nähe. Sie bewachen eine Kiste.“ („Räuber sind weitergezogen. Ihre Kiste steht noch da.“) |
| 28 | `miners` Lager der Bergleute | 80–130, Fels, Schnee | 12 Eisen 4 Kristall | keine | „Bergleute haben ihr Lager aufgegeben.“ |
| 52 | `band` Räuberbande | 90–140, Sand, Wald | 20 Eisen 20 Schießpulver, 30 Punkte | 2 Schwertkämpfer, 3 Bogenschützen, 2 Keulenkämpfer | „Eine Räuberbande teilt ihre Beute. Nimm Soldaten mit.“ („Eine Räuberbande hat ihre Beute liegen lassen.“) |
| 78 | `relic` Altes Portal | 110–170, Schnee, Fels, Sand | 12 Kristall 60 Mana, 100 Punkte | 2 Ritter, 3 Armbrustschützen | „Rauch über einem alten Portal. Es wird bewacht.“ („Rauch über einem alten Portal. Niemand ist dort.“) |

**So läuft es ab**
1. Zur genannten Minute steigt an der Stelle eine helle Rauchsäule auf (Rauch der Häuser, dreimal so hoch). Dazu ein kurzer Ton (`milestone`, leise), die Meldung aus der Tabelle und eine Zeile unter dem Gegner-Dorf: „Verlassenes Lager: 72 Blöcke, links“. Sie bleibt, bis die Kiste offen ist. Gibt es zwei offene Funde, zeigt sie den näheren.
2. Vor Ort: Zelt, kalte Feuerstelle, Kiste. Beim Zielen: „E: Kiste öffnen“ (so wie „E: Schmelze benutzen“). Leben noch Wachen im Umkreis 20: Meldung „Erst die Räuber besiegen“, Ton `denied`.
3. E: Der Deckel klappt auf, Holz knarrt. Meldung: „Gefunden: 10 Bronze, 10 Feuerstein. Alles liegt jetzt im Lager.“ Der Rauch verweht, die Zeile verschwindet. Die Kiste bleibt offen stehen.
4. Räuber bleiben am Feuer. Sie greifen an, wer in Sicht kommt (12 bis 15 Blöcke), und kehren um, wenn sie mehr als 20 Blöcke weit weg sind. Sie überfallen nie das Dorf.

**Warum die Beute lohnt:** 10 Bronze sind genau „Bronzewerkzeug“, 20 der Aufstieg in die Eisenzeit. Das sind zusammen einige Minuten Vorsprung, aber keine Pflicht. Die Räuber sind ein echtes Wagnis: Mit Steinschwert allein geht es gerechnet gerade unentschieden aus (ohne Ausweichen und Fähigkeit), mit einem Soldaten klar gut (+0,44). Die Bande schafft man mit vier Schwertkämpfern (+0,69), das Alte Portal mit acht (+0,57).

**Regeln und Ränder**
- Der Ort kommt aus `seed_of("finds")`: im Ring der Tabelle ein ebener, trockener Platz 5 × 5 in der ersten genannten Landschaft, sonst in der nächsten, mindestens 40 Blöcke von beiden Dörfern. Gibt es keinen, entfällt der Fund.
- Wachen stehen erst da, wenn die Figur näher als 60 Blöcke kommt (dort ist das Gelände geladen), und verschwinden jenseits von 90. Gemerkt wird nur ihre Zahl.
- Spielstand: `"finds": {id: {"told", "open", "left"}}`, neuer Schlüssel in `SaveGame.TYPES`. Fehlt er, gilt die Uhr: Was schon fällig war, erscheint nacheinander im Abstand von zwei Minuten.
- Friedliche Welt: gleiche Funde ohne Wachen, mit dem anderen Text. Alte Welten ohne Zahl: keine Funde.
- Der Gegner sucht nicht danach. Er bekommt nichts, der Spieler nur, was er sich holt.

**Daten und Code:** `"finds"` in `data/world.json`. Neue Datei `scripts/world/finds.gd` (Uhr, Ort, Kiste, Wachen, Speichern). Sie merkt selbst, ob die Figur näher als 4 Blöcke steht und zur Kiste schaut, und zeigt den Hinweis über `show_interact_hint`. In `player.gd` nimmt E erst das Haus im Fadenkreuz, sonst die Kiste. Beute über `Village.give_back` (zählt nicht als gesammelt). Die Räuber sind ein `Village` mit ungefärbtem Leinen (`cloth` `#a08e6e`), nur dem Spieler feind. Es hängt hinten an `_village.enemies`, damit `enemies[0]` der Gegner bleibt, und steht nicht in `_villages` (kein Vorrat, keine Punkte, nicht gespeichert). In der friedlichen Welt gibt es kein drittes Dorf. `_warn_of_raid` und `GameMode.outcome` sehen weiter nur `enemies[0]`.

## 8 Das Große Portal (7.10)
**Der Augenblick:** Der Spieler hat zwei Stunden gebaut. Jetzt drückt er selbst auf den Knopf, der alles entscheidet, und muss fünf Minuten halten, was er gebaut hat.

**Preis:** „Portalkunde“ 250 Punkte, 10 Kristall, 40 Mana. Bau: 800 Stein, 60 Eisen, 200 Mana (20 Kristalle). Der ganze Weg der Magie samt Portal braucht 56 Kristalle. 4000 Leben, 240 s Bauzeit (zu zweit zwei Minuten).

**So läuft es ab**

| Schritt | Eigenes Portal | Portal des Gegners |
|---|---|---|
| Baubeginn | wie jedes Haus | Meldung „Die Eberleute bauen ein Großes Portal.“ |
| fertig | Fenster (Klick in der Karte oder E): Titel „Großes Portal“, Knopf **„Einschalten“**, darunter „Danach muss es fünf Minuten stehen bleiben. Der Gegner schickt alle seine Soldaten.“ Ohne Gegner nur der erste Satz | er schaltet sofort ein |
| eingeschaltet | Lichtsäule bis zum Himmel, tiefer Hornstoß, dann leises Summen, das lauter wird. Meldung „Das Portal läuft. Halte es fünf Minuten!“ Oben links in Gold: „Portal: 4:12“. Der Knopf wird zu „Noch 4:12“ | dieselbe Säule über seinem Dorf, Alarmglocke. Meldung „Das Große Portal der Eberleute läuft. Zerstöre es in fünf Minuten!“ In Orange: „Portal der Eberleute: 4:12 · 158 Blöcke, rechts“ |
| letzte 30 Sekunden | Säule pulsiert, Zahl blinkt nicht, wird größer | ebenso |
| zerstört | Säule bricht ab. „Dein Portal ist zerstört. Du kannst ein neues bauen.“ | „Das Portal der Eberleute ist zerstört.“ Er baut ein neues, sobald er es bezahlen kann |
| fünf Minuten um | Sieg: „Dein Großes Portal stand fünf Minuten.“ | Niederlage: „Das Große Portal der Eberleute stand fünf Minuten.“ |

Abschalten geht nicht. Läuft beides, gewinnt das erste. In der Pause steht die Uhr. Reparieren ist erlaubt, geht aber erst nach 10 Sekunden Ruhe.

**Was der Gegner tut:** Läuft das Portal des Spielers, bricht sofort jeder Soldat auf, auch die Wache, mit dem Portal als Ziel. Nachschub zieht in Gruppen ab 3 nach. Läuft sein eigenes, bleiben alle daheim. Beides steht im normalen Angriffs-Code (`_command_soldiers`), geschenkt wird nichts.
**Sein Weg dahin:** Ab Minute 75 Runenkunde und Schrein, dann Runenkunde II (88), Meisterschaft (98), Portalkunde (108), Portal (118). Auf „Leicht“ ab 236, auf „Schwer“ frühestens 94 (den Eberleuten fehlen bis rund 117 die Punkte). Der Spieler hat die Portalkunde gerechnet mit 92 bis 111 Minuten, also meist einen Vorsprung.

**In welchem Modus:** „Normal“ und „Lang“: Sieg oder Niederlage, zweiter Weg neben dem alten Ziel. „Schnell“ endet in der Bronzezeit, es kommt nie dazu. „Endlos“ und „friedlich“: Ziel „Das Große Portal“ mit Haken und Punkten, das Spiel läuft weiter, das Portal bleibt an.

Texte in `modes.json`: Beschreibung „Normal“: „Normales Tempo. Gewonnen hast du, wenn das Hauptlager des Gegners zerstört ist oder dein Großes Portal fünf Minuten steht.“ `goal_text` „Normal“ und „Lang“: am Ende „ Oder halte später das Große Portal fünf Minuten.“

**Code:** `Building`: `portal_left` (−1 = aus), `start_portal()`, gespeichert mit dem Gebäude. `GameMode.outcome` bekommt „eigenes Portal fertig“ und „fremdes Portal fertig“. `world.gd`: Uhr, Meldungen, `_end_text`. `train_window.gd`: Knopf für `"opens": "portal"`, in `player.gd` öffnet dieser Wert dasselbe Fenster wie `"training"`. `hud.gd`: Zeile (wie die der Funde auch in `beside`, sonst läuft sie hinter das Tuch). `ai_village.gd`: einschalten, Alarm, und Mana machen: `raw_needs` rechnet Mana über `"convert"` in Kristall um, vor dem Bezahlen wandelt der Schrein das Fehlende um. `data/work.json`: `crystal` in `dig_stairs_for` (beide Seiten): Als Beifang kommen nur 1 bis 5 Kristalle in fünf Minuten, das reicht bis Minute 118 gerade so nicht. Die Treppe (16 Stufen) erreicht die Kristalle (9 bis 16 Blöcke unter dem Fels).

## 9 Neue Ziele
| Kennung | Name | Satz | Gruppe | Punkte | Auslöser |
|---|---|---|---|---|---|
| `medieval_age` | Mittelalter erreicht | Steige ins Mittelalter auf. | Dorf | 30 | `age` |
| `first_tower` | Erster Wachturm | Baue einen Wachturm. | Dorf | 10 | `building` |
| `first_find` | Erster Fund | Öffne die Kiste in einem verlassenen Lager. | Rohstoffe | 10 | neu: `find`. Fehlt in Welten ohne Funde, wie heute die Ziele gegen einen Gegner |
| `great_portal` | Das Große Portal | Schalte es ein und halte es fünf Minuten. | Kampf und Magie | 50 | neu: `portal` |

Mehr nicht: Jedes neue Haus als Ziel wäre Füllung. Es sind dann 29. Auf der Seite „Ziele“ hat eine Spalte zehn Zeilen, dafür wird die Zeile in `ui/goals_window.gd` 42 statt 44 hoch.

## 10 Schritte
Jeder Schritt ist ein Commit mit Tests und `TECHNIK.md`/`GAME_DESIGN.md`, danach startet das Spiel. Alles, was in der Spalte „Aus der Vorlage“ steht, sind reine Daten. Code nur aus dem genannten Grund.

| # | Schritt (Punkt, Größe) und warum Code | Aus der Vorlage | Code in | Wartet auf | Fertig, wenn |
|---|---|---|---|---|---|
| 1 | **Zeitalter mit Kennung** (7.11, klein): Der Stand kennt nur die Nummer | – | `research.gd` | – | `pulverzeit.sav` liegt bei, angelegt **vor** der Änderung. Test: Kommt eine Nummer dazwischen, bleibt der Stand in der Pulverzeit |
| 2 | **Punkte werden knapp** (7.5, mittel): „eins von beiden“, „eine je Dorf“ und Punkte zurücklegen gibt es nicht | Punktwerte in `items`, Faktor „Lang“, Preise `iron_working` `iron_tools`, `scribes`, `overseers`, `study` | `research.gd`, `research_tree.gd`, `village.gd`, `build_mode.gd`, `hud.gd`, `ai_village.gd`, `dorf.gd` | 1 | Die zwei Läufe aus Abschnitt 3. Bild der Wahl in allen drei Zuständen. Test: Laden behält die Wahl, die andere Seite bleibt zu, keine zweite Denkerhütte (auch nicht beim Gegner) |
| 3 | **Jede Einheit hat eine Rolle** (7.7, klein): Mindestabstand, Faktor bei Explosionen und der Satz im Fenster fehlen | `units` „anders“ (noch ohne `age`) | Dateien der Leute, `explosion.gd`, `train_window.gd` | 7.1, Welt B | `kampf.gd` bei gleichem Eisen: Maschinengewehr schlägt Pistole, Pistole schlägt Rakete, je mindestens 3 von 4 |
| 4 | **Wachturm** (7.6, mittel): Häuser schießen nicht | `masonry`, `watchtower`, Ziel `first_tower`, Banner Bronzezeit. Gegner: „Mauerwerk“ und ein Turm | `building.gd`, `village.gd`, `build_mode.gd`, `world.gd`, `hud.gd`, `ai_village.gd` | 2 | Test: trifft Angreifer, keine Häuser, nicht durch Berge, nicht als Baustelle. In einem vollen Dorf geht kein Turm. Bild: Turm schießt nachts. 200 Leute und 12 Türme kosten höchstens 3 % Tempo |
| 5 | **Tor** (7.6, klein): Häuser sperren alle | `gate` | `building.gd`, Dateien der Leute, `player.gd` | 4, 7.1, Welt B | Test: Eigene gehen durch, Fremde nicht. Steht das Tor am nächsten, schlägt der Fremde darauf. Es geht auch als Plan-Schritt des Gegners |
| 6 | **Bronze- und Eisenzeit voll** (7.7, mittel): nur `toughness`, `tower_damage` | `slings`, `slinger`, `stone_houses`, `stone_house`, `guards`, `warlords`, Preis `rune_lore`, Aufstieg Eisenzeit. Gegner: Plan der Eberleute bis vor „Aufstieg 4“, danach der heutige | `building.gd` | 2, 4 | Test zählt in beiden mindestens 5 Forschungen, 3 Gebäude, 2 Einheiten. Angriffe bis Minute 45 wie heute ± 15 % |
| 7 | **Mittelalter** (7.11, groß): Markt mit Rest im Lager. Vier Commits, erst zusammen übertragen: Nummern · Burg, Ritter, Armbrust · Schreibstube, Markt · Armbrust und Platte für die Figur | `medieval_age`, `powder_age`, alle Nummern 4 → 5, `castles` bis `trade`, `rune_lore_2`, `castle`, `scriptorium`, `market`, `knight`, `crossbowman`, zwei Gegenstände, zwei Rezepte, Ziel. Gegner: Eberleute bis vor „Dauerfeuer“ | `building.gd`, `ai_village.gd` | 1, 3, 6 | Alle Stände laden, `pulverzeit.sav` zeigt „Pulverzeit“. `SPIELER=1`: höchstens 150 Punkte bis Minute 60. Die übrigen fetten Felder in 5.3. Bilder von Baum, Banner, Burg |
| 8 | **Pulverzeit voll** (7.7, mittel): nur `train_speed` | `cannon_towers`, `cannon_tower`, `recruits`, `elite`, `rune_mastery`, Preise `firearms` `machine_guns` `rocketry`. Gegner: Rest der Eberleute bis Minute 75 | `building.gd` | 7 | Test zählt überall 5 / 3 / 2. Nur die Pulverzeit hat erst zwei Gebäude, das dritte ist das Portal |
| 9 | **Drei Völker** (7.8, mittel): Wahl aus der Zahl der Welt | `nations` in `ai.json` | `game_data.gd`, `game_session.gd`, `world.gd`, `hud.gd`, `main_menu.gd`, `dorf.gd` | 8 | Drei Läufe über 60 min: Bei jedem Volk ist mehr als die Hälfte der Angreifer aus seiner Spalte in Abschnitt 6. Laden behält das Volk |
| 10 | **Entdecken** (7.9, mittel): Funde gibt es nicht | `finds` in `world.json`, Ziel `first_find` | neu `finds.gd`, `world.gd`, `hud.gd`, `player.gd`, `save_game.gd`, `goals_window.gd` | Welt B, der letzte Fund auf 7 | Der Messlauf meldet zwei Funde zwischen Minute 5 und 20. In 20 Welten hat jeder Fund einen Platz. Bild der Rauchsäule |
| 11 | **Großes Portal** (7.10, mittel): neue Art zu gewinnen | `portal_lore`, `great_portal`, Ziel, Texte in `modes`, Kristall in `work`, Banner Pulverzeit, Plan-Schritte ab Minute 75 | `building.gd`, `game_mode.gd`, `world.gd`, `train_window.gd`, `player.gd`, `hud.gd`, `ai_village.gd` | 8, 9 | Tests: gewonnen nach 300 s, nicht nach Zerstören, Laden mittendrin, friedlich läuft es weiter, der Gegner kann es. Bild der Säule bei Nacht |
| 12 | **Messen und nachstellen** (alle, mittel): kein Code | – | – | 11 | Tabelle unten |

**Nebeneinander:** 1, dann 2, dann 4 können sofort beginnen, neben 7.1 und dem Weltbau. 3 und 5, sobald 7.1 und Welt B fertig sind. 10 neben 6 bis 8, denn es fasst andere Dateien an. Nacheinander: 6, 7, 8, 9, 11. Grafik und Töne laufen ab sofort nebenher, ein Haus ohne Bild wird nicht eingebaut.
**Häkchen im Fahrplan:** 7.5 nach Schritt 7 · 7.8 nach 9 · 7.9 nach 10 · 7.10 nach 11 · 7.6, 7.7 und 7.11 nach 12, dort werden die Angriffe gemessen.
**Mit dem Weltbau abstimmen:** `blocks.json` (dort nur eine Zahl bei `sulfur_ore`, in Schritt 7), `items.json` (neue Einträge ans Ende).
**Tests, die sich ändern müssen:** Zeitalter 4 als Pulverzeit in `test_inventory_window`, `test_screen`, `test_research_tree`, `test_research`, `test_firearms` (Schritt 7) · `test_age_banner` erkennt Lager-Rohstoffe an `research_value`, künftig an den 14 Rohstoffen selbst (Schritt 2) · Listen erlaubter Werte in `test_data` (`STATS`, `opens`, Auslöser der Ziele).
**`CLAUDE.md`:** Die Zeilen zu `ai.json`, `world.json` und `buildings.json` brauchen je einen Halbsatz (Völker, Funde, `limit`/`choice`), Text über die Leitung.

### Was gemessen wird (Schritt 12), immer nur eine Zahl je Lauf ändern
| Lauf (`nice -n 10`, nacheinander) | Soll | Sonst diese Zahl |
|---|---|---|
| Je Volk, „Mittel“, 150 min | Zeitalter 15 / 22–28 / 36–43 / 58–68, Köhlerleute 15 / 22–28 / 33–42 / 47–60 | Pulverzeit zu spät: `iron` im Aufstieg 25 → 15 |
| derselbe | alle 10 Minuten Neues bis zum Portal (Baubeginn 118 bis 130), es läuft spätestens Minute 135 | Kristall fehlt: `portal_lore` 10 → 6 |
| Eberleute, drei Stufen, 60 min | „Mittel“ 20:4 25:6 30:8 34:10 39:12 44:14, „Leicht“ und „Schwer“ wie in `messwerte.txt`, je ± 15 % | `attack.growth` |
| `SPIELER=1` mit 6 Soldaten und 2 Türmen, Angriffe an | hält „Mittel“ bis Minute 45 in 4 von 5 Läufen. Ganz ohne Soldaten und Türme fällt das Lager vor Minute 40 | Turm-Schaden 5 → 6 oder 4 |
| Ritter gegen alles (`kampf.gd`) | verliert bei gleichem Eisen gegen Armbrust und Pistole | Leben 140 → 120 |
| 20 gemischte Soldaten gegen das laufende Portal, alle Verteidiger daheim (`sturm.gd` mit diesem Ziel) | zerstört es rechtzeitig in 3 von 5 Läufen (gerechnet +0,39 bis +0,79). 8 schaffen es nie | Leben 4000 → 3200 |

## 11 Listen für Grafik und Ton
Stil: `tools/malen/STIL.md` (Häuser, Figuren), `STIL_BILDER.md` (Bilder). Alles aus vorhandenen Bauteilen von `haeuser.py` und `figuren.py`. Mittelalter heißt: Bruchstein, Schiefer, Fachwerk. Keine echten Wappen, keine echten Runen. Volksfarbe 10 bis 20 % aus der Karte.

**Neun Häuser** (höchstens 3900 Dreiecke, jedes mit eigenem Umriss). `light` und `smoke` in `buildings.json` trägt ein, wer das Modell baut: Sie hängen an seiner Form.

| Modell | Größe | Aussehen | Wiederverwenden |
|---|---|---|---|
| `watchtower` | 2×5×2 | Bruchsteinsockel, darauf Holzkorb mit spitzem Schindeldach, ein Wächter steht darin, Leiter außen | `mauer`, `ecksteine`, `leiter`, `schindeln` |
| `gate` | 4×4×1 | zwei Steinpfeiler, Balken darüber mit Tuch, zwei Bohlenflügel als eigene Teile zum Aufdrehen | `mauer`, `dachtuch` |
| `stone_house` | 4×3×3 | Erdgeschoss Bruchstein, oben Fachwerk, Schieferdach, zwei Kamine mit Rauch | `mauer`, `fachwerk`, `schindeln` |
| `castle` | 6×5×5 | dicker runder Hauptturm mit Zinnen, davor ein niedriger Torbau, langes Tuch vom Turm | `mauer`, `ecksteine`, `dachtuch`, `schild` |
| `scriptorium` | 3×3×3 | Fachwerk mit großem Bogenfenster, darin ein Schreibpult, auf dem Dach eine riesige Feder | Aufbau der Denkerhütte, `fachwerk` |
| `market` | 4×2×3 | offene Stände unter zwei gestreiften Planen, Fässer, Säcke, eine große Waage | `markise`, `fass`, `sack`, `korb`, `kiste` |
| `cannon_tower` | 3×5×3 | gedrungener runder Steinturm, oben ein bronzenes Rohr auf Holzlafette, Kugelstapel | `mauer`, `pulverfass` |
| `great_portal` | 7×6×3 | zwei schräge Steinhörner bilden einen offenen Ring, Kristalle wachsen daraus, aus: grau, an: Licht füllt den Ring | `kristall`, `kerben` vom Schrein. Für das „Alte Portal“ dasselbe, zwei Blöcke eingesunken und schief |
| `camp` | 5×2×5 | Zelt aus Leinen, kalte Feuerstelle, Kiste mit eigenem Deckel | `dachtuch`, `kiste`, `holzstapel` |

**Drei Figuren** (1100 bis 1700 Dreiecke, ein Merkmal): `slinger` = Sammler mit Stirnband und Steinbeutel quer über der Brust · `crossbowman` = Bogenschütze mit Eisenhut und Bolzentasche · `knight` = Schwertkämpfer mit geschlossenem Topfhelm, breiten Schulterplatten und kurzem Umhang in Volksfarbe, hält `iron_sword`. **Räuber** brauchen nichts Neues: vorhandene Figuren in ungefärbtem Leinen.

**Drei Waffen:** `sling` (Lederschlaufe mit Stein) · `crossbow` (breiter Bogen quer auf Holzschaft, auch vor der Kamera) · `pebble` (runder Stein, klein für die Schleuder, groß als Kanonenkugel).

**Drei gemalte Bilder** (256 × 256): `items/crossbow` · `items/plate_armor` (runder Brustpanzer mit Schulterstücken, heller als die Eisenrüstung) · `items/clay_tablet` (Tontafel mit Strichen und Griffel, für „Schreiber“). **Elf Fotos** macht `aufnahme.py` aus den Modellen (acht Häuser, drei Figuren).

**Sieben Töne** (aus dem CC0-Vorrat, `tools/klang/mischen.py`): `crossbow` trockener Schlag, kein Nachschwingen · `cannon` tief, kurz, mit Rollen · `gate` Holz knarrt, schwer · `chest` Deckel klappt, Metall · `portal_start` Hornstoß, der in ein Summen übergeht · `portal_hum` Schleife, tief, ohne Melodie · `trade` Münzen und Säcke, leise. Die Schleuder nimmt `throw`.

## 12 Grenzen, Risiken, Entscheidungen
**Bewusst nicht:** Katapult, Rammbock und Belagerungswerkstatt (Rakete und Ritter decken das ab) · Stahl und andere neue Rohstoffe (der Vorrat zeigt genau 14) · Magierturm und beschworene Wesen · Handel mit Völkern · Türme zum Besetzen · eigene Figuren oder Häuser je Volk, ein Volk im Menü wählen · Abschalten des Portals · Füll-Forschungen („+5 %“).

| Risiko | Woran man es merkt | Was dann |
|---|---|---|
| **Eisen beim Gegner ist Glückssache.** Heute schwankt die Pulverzeit zwischen Minute 50 und 65, jetzt hängen zwei Aufstiege daran | Zeitalter 4 oder 5 kommt mehr als 10 Minuten später als im Plan | Eisen im Aufstieg senken, nichts schenken |
| **Kampfwerte sind gerechnet, nicht gespielt.** Das Modell kennt keine Hügel, Bäume und Umwege | Ein fettes Feld in 5.3 kippt | eine Zahl je Paar, zuerst Leben |
| **Punkte sind nie an einem gespielten Dorf gemessen.** Wer Rohstoffe langsamer heranschafft als angenommen, sammelt doch Punkte an | `SPIELER=1` über 150 | Rate der Denkerhütte. In Schritt 7 gemessen: Es fehlt Erz für den Aufstieg, eine kleinere Rate hilft da nicht (`tools/messen/messwerte.txt`) |
| **Der Gegner kommt nie zu seinen Rittern.** In Schritt 7 gemessen (Mittel, 75 min): Die Burg steht ab Minute 45, aber alles Eisen geht in Schwertkämpfer und den Aufstieg | Kein Ritter in den Angriffen | Im Plan vor „Schwertkämpfer 3“ einen Ritter setzen, mit `"after"` 2700, also erst wenn die Burg steht, und neu messen |
| Neun Fälle (drei Völker, drei Stufen) statt drei: viel Rechenzeit | – | „Leicht“ und „Schwer“ nur bis Minute 60 messen |
| Umnummerieren trifft sechs Datendateien auf einmal | ein alter Stand zeigt das falsche Zeitalter | Schritt 1 vorher, `pulverzeit.sav` |

**Annahmen, nicht geprüft:** Der Ton-Vorrat enthält Passendes für alle sieben · die Rauchsäule ist aus 85 Blöcken zu sehen · das Tor klemmt niemanden ein, der beim Zugehen darin steht (die Flügel sind nur Bild, der Durchgang bleibt für Eigene immer frei) · die Läufe in Abschnitt 1 sind teils älter als die Nacht-Regel (freie Leute bleiben nachts nahe am Lager), der Gegner könnte heute etwas weniger Eisen haben.

| Entschieden | Warum | Zurückdrehen |
|---|---|---|
| Stein, Holz und Erde bringen keine Punkte mehr, nur Bronze, Eisen und Kristall | Heute kommt nur ein Viertel aus der Denkerhütte, der Rest fällt im Lager nebenbei an. „Sammeln“ aus dem Konzept bleibt für Seltenes | `research_value` in `items.json` |
| Nachgestellt beim Bauen von Schritt 6: `paths` 25 statt 15 Punkte, `slings` 50 statt 30, `masonry` 70 statt 50, `scribes` 50 statt 70, `overseers` 90 statt 70. Diese Zahlen gelten, nicht die in Abschnitt 4 | Im gespielten Dorf war alles erforscht, lange bevor die Bronze für den Aufstieg reichte, und „Schreiber“ brauchte 17,7 Minuten für seinen Preis | die alten Zahlen in `techs.json` |
| Schleuderer hat 40 statt 30 Leben, sein Stein fliegt 45 schnell. Die Rakete trifft Gebäude sechsfach | Mit 30 Leben verlor er gegen gleich viele Keulenkämpfer: Der Stein ging an jedem vorbei, der auf ihn zulief. Mit doppeltem Schaden war die Rakete an Gebäuden langsamer als das Maschinengewehr | `health`, `projectile_speed`, `building_factor` in `units.json` |
| Nachgestellt beim Bauen von Schritt 7: Der Markt lässt 800 statt 200 Stein liegen, Ritter sehen 20 statt 12 Blöcke weit, Pfeile der Bogenschützen fliegen 45 statt 20 schnell | Der Markt nimmt 120 Stein je Minute, ein Dorf bringt 40 bis 70: Mit 200 käme es nie auf die 500 für die Pulverzeit. Raketen reichen 20 weit, der erste Schub traf die stehenden Ritter. Bogenschützen verloren gegen gleich viele Keulenkämpfer | `keep` in `buildings.json`, `sight` und `projectile_speed` in `units.json` |
| Beim Bauen von Schritt 8: Das Rohr des Geschützturms dreht sich zum Ziel, erst dann schießt er. Seine Kugel schadet nur Gegnern und reißt keinen Krater. Beim Zeigen steht auch die Reichweite | Die Kugel flog sonst nach hinten durch den eigenen Turm. Ein Turm, der die eigene Mauer zerlegt, wäre eine Strafe fürs Bauen. Wachturm und Burg nennen ihre Reichweite auch | Teil `barrel` im Modell umbenennen (dann steht es starr), `crater` in `buildings.json` |
| Nachgestellt beim Bauen von Schritt 9: Die Eberleute sparen ab Minute 43 auf die Burg und ab 45 auf den ersten Ritter. Falkenleute: fünf Schleuderer vor weiteren Keulen. Köhlerleute: „Vorarbeiter“ statt „Schreiber“, drei Wachen statt vier, und in der Pulverzeit ziehen die Neuesten zuerst los. Die Balkenfarben sind kräftiger als in Abschnitt 6. Noch ohne Geschütztürme | Ein Ritter kam bis Minute 75 nie. Beim ersten Angriff der Falkenleute war nur ein Schütze dabei. Zum ersten der Köhlerleute kamen manchmal nur zwei Leute, ihre ersten Pistolenschützen hielten einen Angriff lang daheim Wache, und Punkte lagen ungenutzt da | `nations` in `ai.json` |
| Eine Denkerhütte je Dorf | sonst ist die Antwort auf jede Knappheit „noch eine“ | `limit` streichen |
| Wahl gilt für immer, mit zweitem Klick | sonst nimmt man später beides | `choice` streichen |
| Wachturm schon in der Bronzezeit (Konzept-Tabelle: Eisenzeit) | Der erste Angriff kommt in Minute 20, da hilft er | `age` und Spalte von `masonry` auf 3 |
| Türme kosten Plätze | sonst gewinnt, wer nur Türme baut | `population` auf 0 |
| Keine Bonus-Tabelle „gut gegen“ | Die Rüstung erledigt das schon, ein Satz sagt es dem Spieler | – |
| Pulverzeit rückt für den Gegner von rund 54 auf 58 bis 68 | Das Konzept will es so, sobald das Mittelalter da ist | `after` im Plan |
| Der Gegner nutzt Magie, aber nur für das Portal | 7.10 verlangt es. Der Satz „Die KI nutzt keine Magie“ im Konzept fällt weg | Plan-Schritte ab Minute 75 streichen |
| Völker und Funde stehen in `ai.json` und `world.json` | keine neuen Dateien, gleicher Lader | – |
| Funde nur für den Spieler | Der Gegner sucht nicht. Er verliert dadurch nichts | – |

**Für „Ideen“**
- **Belagerungswerkstatt:** ein Katapult für das Mittelalter, wie in der Konzept-Tabelle, falls Mauern beliebt werden.
- **Nachbarn mit Gesicht:** Der Anführer jedes Volkes sagt beim ersten Angriff einen eigenen Satz.
- **Räuber merken sich dich:** Wer ihr Lager ausräumt, bekommt später Besuch.
