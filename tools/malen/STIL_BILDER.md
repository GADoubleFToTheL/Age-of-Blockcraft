# Stil der Bilder: eine Seite für alle

Ein Bild ist eine Funktion, die `modell, art` (oder `modell, art, dict(…)`) zurückgibt. `bild(modell, art, "items/name")` macht den Rest:
Kamera, Einpassen, Licht, Kantenlicht, Schärfe, Umriss, Schatten. Beispiele: `werkzeug.py` (feste Dinge), `faehigkeiten.py` (Licht),
Bausteine: `werkstoffe.py`, Ziel: die fertigen Bilder in `assets/items/` und `assets/abilities/`.

## Feste Werte (nicht ändern)
| Was | Wert |
|---|---|
| Kamera | `KAMERA`: werkzeug (roll -42), brocken, behaelter, faehigkeit. `dreh=` nur, wenn der Umriss sonst nicht zu erkennen ist, höchstens 15 Grad |
| Größe im Bild | 0.90, mit Lichtschein (`leuchtet=`) 0.84. Rechnet `einpassen()`, nie von Hand zoomen |
| Umriss | 0.016 der Bildbreite (4 Punkte bei 256), dunkle Eigenfarbe. Nie schwarz, nie doppelt so dick |
| Licht | links oben vorn, kühle Kante rechts unten. Nie ein eigenes Licht bauen |
| Gebrochene Kante | Stein 0.025, Metall 0.03, Holz und Leder 0.04 bis 0.08. Unter 0.015 verschwindet das Glanzlicht |
| Vorschau / fertig | `size=128, aa=1` / `size=256, aa=3` |

Längliches wird aufrecht entlang y gebaut (Griff unten bei y = -1), die Kamera legt es schräg. Werkstoffe kommen nur aus `werkstoffe.py`, Abwandlung mit `mit(EISEN, …)`.
Steinwerkzeuge nehmen `STEIN_WERKZEUG` (wärmer und körniger, sonst hält man sie klein für Eisen), Brocken und Sockel `STEIN_GRAU` oder `STEIN_DUNKEL`.
Erze: Kupfer `KUPFER` + `TUERKIS`, Zinn runde Knollen (`niere()` in `rohstoffe.py`) auf dunklem Fels, Eisen dunkle Bänder und Knollen in rostrotem Fels, Schwefel `SCHWEFEL` mit `knolle`, Kristall `prisma`, Feuerstein fast schwarz mit hellen Bruchkanten (`abschlaege()` in `rohstoffe.py`).

## Aufbau
1. **Umriss zuerst.** Schwarze Fläche in 32 Punkten (Blatt, unterstes Kästchen) muss den Gegenstand verraten. Kopf und Griff ein Drittel dicker als in echt.
2. **Drei Größen von Formen:** eine große ruhige (Klinge, Fels, Klappe), zwei bis vier mittlere (Parierstange, Klumpen, Riemen), höchstens fünf kleine (Niete, Schnalle, Naht). Kleiner als 0.04 sieht in 40 Punkten niemand.
3. **Zwei bis drei Werkstoffe, klar verschieden hell.** Hell gegen dunkel dort, wo der Blick hin soll. Ein kleiner Farbakzent reicht.
4. **Von Hand gemacht:** `seed` und kleine Winkel je Teil verschieden, nichts genau gespiegelt. Beulen mit `uneven(teil, lambda p: waves(p, 0.35, seed), 0.02…0.035)`.
5. **Zahlen von `pruefen()`:** dunkel unter 0.25, hell über 0.85, Rand über 0.5. „ruhig“ soll 0.35 bis 0.5 sein, bei Dünnem mit viel Kante (Hacke) auch 0.3. Die Zahlen ersetzen das Ansehen nicht.

## Fähigkeiten
`feld(klasse, licht)` ist der Hintergrund: Farbe je Klasse aus `KLASSEN` (Magier Indigo, Heiler Grün, Krieger Rot, Baumeister Ocker, Schütze Petrol), licht = `"color"` der Fähigkeit aus `classes.json`.
Motiv füllt 75 bis 85 % und ist deutlich heller als das Feld, die Ecken bleiben ruhig. Reihenfolge: `feld` → `schein` → Schichten mit `auflegen` → `fertig_flach`.
Flammen, Wind, Schweife: `zungen()` in drei bis vier Tönen mit klaren Rändern, dunkel außen, hell innen. Feste Dinge (Hammer, Fass, Stiefel) mit `photo()` als Modell bauen, `entwickeln()`, dann `auflegen()`.
Heilergrün auf Grün, Gelb auf Ocker, Rosa auf Rot: Motiv fast weiß im Kern, dunkler Saum in der Schattenfarbe des Feldes.

## Verboten
Verläufe über Kanten hinweg · Zufallsrauschen als Oberfläche · gerade Reihen aus gleichen Teilen · Schrift, Rahmenlinien, Funkelsterne · reines Schwarz oder Weiß als Fläche · eigene Farben neben den Werkstoffen · erkennbare Formen aus anderen Spielen.

## Häufige Fehler
| Man sieht | Ursache | Abhilfe |
|---|---|---|
| Stein wie Kartoffel oder Orangenhaut | `rau` zu groß, zu viele Splitter | `rau=0.003`, `flaechen` 10 bis 14, `schalen` 7 bis 16 |
| Kästchen oder Gitter im Leder | `noise()` als Beule benutzt | `waves()` für die Form, `noise()` nur für Farbe |
| Metall wie Plastik | Fläche spiegelt nur einen Ton | Schliff, Kehle oder Fase einbauen, damit Flächen verschieden stehen |
| Dunkles verschwindet im Feld | große dunkle Fläche am Umriss | helleren Werkstoff an den Rand, Kante breiter, `kante=0.25` in `bild()` |
| Schwarzes Loch um Erz | `mulde` zu groß | `mulde=-0.12` |
| Teil abgeschnitten oder fehlt | `near()` zu eng | Hülle größer, das Teil muss ganz hineinpassen |
| Lichtschein mit gerader Kante | Motiv zu nah am Rand | `fuelle=0.84` |
| Henkel sieht aus wie bei einer Tasse | Loch im Umriss | Riemen an den Körper anlegen |
| Dauert länger als eine Minute | jedes Teil wird überall gerechnet | kleine Teile in `near()`, Farben prüfen mit 128 |
