# Stil der Bilder: ruhige Farbflächen mit wenigen, gezielten Schatten

Vorbild ist eine mit flachem Pinsel gemalte Illustration. Gemalt wird mit `bloecke.py` und `malkasten.py`, gemessen mit `messen.py`,
angesehen mit `ansicht.py` und immer auch im Spiel (`tools/schauen.sh <name> tools/schau/bloecke.gd`). Alle Zahlen sind am fertigen Bild gemessen.

**Licht** kommt von links oben (`SUN`). Oberkanten hell und wärmer, Schatten rechts unten, kühler und satter. Nie Schwarz oder Weiß dazumischen.
Tiefe entsteht aus gemalter Höhe (`relief`), nie aus der Helligkeit des Bildes. Der Schatten sitzt nur unten und rechts, höchstens am halben Umriss,
und läuft aus. Oben geht die Form in ihren Grund über. Eine Linie rundherum sieht nach Kunststoff oder Blasen aus. Nur Erze sind ganz umrandet.
Was im Stein steckt (Eisen), ist umgekehrt beleuchtet: innen oben links Schatten, außen unten rechts eine schmale helle Steinkante.

**Farbtreppe:** vier Stufen je Material, in OKLab-Helligkeit etwa -0,045, -0,018, +0,018, +0,045 um die Grundfarbe, dazu die Fuge (-0,13 bis -0,25).
Dunkel heißt kühler, hell heißt wärmer. Große Formen bekommen mittlere Stufen, die hellste und dunkelste nur kleine (`balance`).

**Ruhe und Betonung:** Boden und Wände sind Bühne, Erze sind das Ereignis. Ein Erz hat zwei- bis fünfmal so viel Kontrast wie sein Stein und einen Umriss,
der ohne Farbe genügt: Feuerstein Knollen, Kupfer runde Klumpen, Zinn Fächer, Eisen kantige Adern, Schwefel dicke Kristalle, Kristall Säulen.
Es füllt ein Fünftel bis ein Drittel des Blocks mit zwei bis vier Stücken, nie mit Krümeln.

| Material | Mittlere Farbe | Kontrast | Merkmal |
|---|---|---|---|
| Gras oben | `#67a145` | 0,02 | kurze flache Halme, wechselnde Richtung |
| Lehm | `#b07652` | 0,02 | mit der Hand glatt gestrichen: große gebogene Fladen, je eine weiche Kante, nirgends ein Strich |
| Erde | `#876047` | 0,04 | runde Krumen in drei Größen, ein bis zwei helle, warme Kiesel, keine Richtung |
| Stein | `#918b86` | 0,06 | kantige Platten übereinander, keine viel dunkler oder heller als ihre Nachbarn |
| Laub, Rinde | `#34732f`, `#755440` | 0,11 und 0,15 | Blätter in drei Lagen, senkrechte Risse |
| Holz (Schnitt) | `#b3865a` | 0,22 | Jahresringe |
| Erze im Stein | je Erz eigene | 0,17 bis 0,35 | wenige große Stücke in der Mitte |

Vorschläge für später: Bretter `#be966a` (0,08, breite Bretter mit wenigen Astlöchern, heller und gelber als Lehm), Ziegel `#94483a` (0,10, dunkler und röter als Lehm, helle Fugen),
Sand `#dcc58f` (0,02, lange weiche Wellen), Schnee `#dfe8ee` (0,015, Schatten bläulich), Nadelwald `#2f6550` (0,15, kühler und dunkler als Laub).
Zwei Materialien, die nebeneinander vorkommen, unterscheiden sich in Graustufen um mindestens 15 von 255 oder deutlich im Farbton.

**Fassungen:** vier bis sechs je Boden und Wand, drei bis vier je Erz. Die meisten ruhig, eine anders, höchstens eine mit etwas Besonderem.
Jede steht neben jeder: Was den Rand berührt, ist in allen gleich (`scatter`, `pave`). Auffälliges bleibt innen.
Am Rand ist das Bild genauso hell, dicht und scharf wie in der Mitte. Keine Randzeile oder -spalte liegt mehr als eine Helligkeitsstufe unter dem Bildmittel
(Spalte „Saum“ in `messen.py`, Test `block_pictures`), dafür sorgt `flatten(rows=True)`.
Über den Rand ragen nur mittelgroße Formen: Kleine dort zählt man in jeder Reihe mit, große machen alle Fassungen gleich. Formen genau umfahren (`reach`).
Wiederholung bei Böden und Wänden unter 0,55, im Foto unter 0,45 (darüber zählt das Auge mit). Rinde, Grasseite und Erze haben eine feste Ordnung und liegen bei 0,4 bis 0,7.
Ränder unter 2,0, bei Bild und Relief (Test `block_pictures`). Zusammen höchstens 64 Fassungen, sonst `variants[64]` in `blocks.gdshader` und den Test in `test_world.gd` anheben.

**Würfel fürs Inventar** (`CUBES`, `wuerfel.py`): Block-Bild und gemalte Höhe liegen auf einem echten Würfel im Studio der Gegenstände (`STIL_BILDER.md`).
Jede Seite zeigt nur gut die Hälfte des Block-Bilds, sonst sind Krumen und Platten in 40 Punkten zu klein. Der Würfel muss in 24 Punkten neben Brettern, Stock und Holz
ohne Text zu erkennen sein: Erde an den Kieseln, Lehm an drei schräg gezogenen Fingerspuren und runden Kanten.

**Häufige Fehler**
- Braun mit waagerechten Strichen. Das liest jeder als Holz, egal welcher Farbton: Erde und Lehm bekommen keine Maserung. Drei waagerechte Rillen sind in klein drei Bretter.
- Rauschen statt Formen. Zufall bestimmt Ort, Größe und Drehung, nie den Bildpunkt.
- Die ersten Fassungen nehmen, die herauskommen. Besser zwanzig malen und die schönsten aussuchen (`SLABS`).
- Zu viele gleich große Teile. Es braucht zwei, drei große Formen je Block, sonst wirkt Fels wie Schotter.
- Durchgehende waagerechte Bänder wirken wie Bretter, runde Formen mit Rand wie Blasen, viele kleine Splitter wie Gewusel.
- Den Blockrand abdunkeln oder weichzeichnen, damit man einzelne Blöcke erkennt. Schon 8 % werden auf jeder größeren Fläche zum Gitter.
- Das Relief über den Bildrand hinweg rechnen, wo oben und unten Verschiedenes steht (Grasseite). Im Licht zieht dann unter jedem Block ein heller Strich entlang.
- Gelb mit grauem oder grünem Schatten. Im Schatten der Grube bleiben von Rot, Grün, Blau etwa 51, 57, 70 %: Gelb wird oliv. Seine dunklen Stufen gehen darum ins Ocker.
- Äste und Zacken quer zur Ader, ein dicker Knoten am Anfang mit dünnem Hals, ein heller Fleck in einem kleinen Stück: Das Auge macht Vögel, Füchse und Fische daraus.
  Alles läuft in eine Hauptrichtung (`VEINS`) und beginnt schmal. Glanz sitzt unten an der Ader, oben auf einer Spitze liest er sich als Schnee.
- Graue Töne kippen beim Drehen des Farbwinkels ins Olive. Bei Grau die Abstände in OKLab fest angeben (`GREYS`).
- Nur das einzelne Bild ansehen. Entscheidend ist die Wand aus gemischten Fassungen: nah, aus der Ferne, in Graustufen, in der Karte.

## Häuser

`haeuser.py` baut sie aus den Bauteilen in `zimmerei.py`, `hausblatt.py` malt das eine Bild, das alle teilen (256 Bildpunkte je Block wie die Blöcke).
Ansehen im Spiel: `tools/schauen.sh <name> tools/schau/haeuser.gd` (einzeln, als Dorf in beiden Volksfarben, Suche nach offenen Stellen).

**Erkennen in dieser Reihenfolge:** schwarzer Umriss (jedes Haus hat eine eigene Dachform und etwas, das über den First ragt), ein Zeichen für die Aufgabe,
Volksfarbe. Alle drei müssen aus der Karte lesbar sein, dort ist ein Haus nur 80 Bildpunkte breit und man sieht vor allem das Dach.

| Haus | Umriss | Zeichen |
|---|---|---|
| Hütte | rund, Strohhaube mit Tuchkranz | Türvorhang zwischen gekreuzten Stämmen |
| Lager | Walmdach, Banner auf dem First | Kornähre, dazu Säcke, Fässer, Kisten auf allen Seiten |
| Werkbank | halber Stamm auf Böcken | steckendes Beil |
| Schmiede | Giebel, eckiger Kamin | Hammer auf dem First, Amboss auf dem Vordach |
| Denkerhütte | spitzer Kegel aus Häuten, Hörner | Stern aus Tuch, Spiralstein |
| Kaserne | steiles Bretterdach, gekreuzte Giebel, Mast | Schilde auf dem Dach, drei Krallenhiebe, Pfahlreihe |
| Schmelze | runder Lehmofen mit Schlot | glühendes Maul, gestreiftes Sonnendach |
| Rennofen | hoher Schacht mit Leiter und Kran | Banner mit Flamme |
| Kristallschrein | vier gebogene Pfeiler | großer Kristall |
| Runentisch | runde Platte, vier Ecksteine | leuchtender Zeichenring, Buch |
| Pulvermühle | schmaler Giebel, großes Rad | Fass mit Funke auf dem Vordach |

**Volksfarbe** tragen nur Stoffe (Material `cloth`, hell und neutral gemalt): Banner, Planen, Vorhänge, Kragen. Sie liegt oben, 10 bis 20 % der Fläche in der Karte.
Das Zeichen darauf ist cremeweiß und besteht aus höchstens neun großen Vielecken, von weitem bleibt sonst nur ein zerknitterter Fleck.
Es gehört auf ein Tuch, das sich steil nach vorn neigt oder senkrecht hängt. Auf den Seiten des Dachs steht es in der Karte schräg und wird unleserlich.
Holz, Stein und Stroh haben in jedem Volk dieselbe Farbe. Eisenbänder bekommen einen warmen Ton, blaugrau hält man sie für Volksfarbe.

**Zeichen erfinden, nicht abschreiben:** keine echten Runen (viele sind politisch besetzt), kein Stern mit Halbmond (auch nicht auf zwei Flächen nebeneinander), kein Sechseckstern, keine geteilte Raute, keine Sonne mit Strahlen
(weiß auf Blau oder Rot steht sie auf Fahnen von Staaten und Parteien), nichts aus Wappen oder von Marken. Auf Stein stehen leuchtende Kerben aus geraden Strichen, darunter ein dunkler Rand.

**Gebaut wie von Hand:** Balken leicht krumm und verschieden dick, Bretter und Schindeln ungleich breit, nichts gespiegelt. Zuerst drei bis fünf große Formen,
dann Dachlagen und Balken, Kleinkram nur an zwei, drei Stellen in Augenhöhe. Jede Seite hat etwas zu zeigen, auch die Rückwand.

**Licht im Modell:** Die Farben der Ecken tragen den Schatten (unter dem Dach, in den Winkeln und am Boden dunkler und kühler) und warmen Schein vor Feuer.
Leuchtendes (`glow`) bleibt klein: ein Feuer, ein Kristall. Es zeigt sein Bild doppelt so hell wie der Rest, deshalb ist es im Blatt dunkel gemalt.
Waren in dunklen Ecken bekommen weniger Schatten (`licht`), sonst erkennt man sie aus Augenhöhe nicht.

**Baustelle:** Das Haus wächst von unten, die Schnittkante ist rau und innen aus rohem Holz, vier Stangen mit Laufbrett zeigen, dass noch gebaut wird (`geruest`, eigener Knoten `site`).
Kleine Dinge erscheinen im Ganzen, sobald die Wand so hoch ist: Ihre Höhe steht im Alphawert der Eckenfarbe. Ein Ding ist, was `stellen()` zusammen bewegt (Plane mit Stangen, Korb am Kran)
oder `heften()` verbindet (Zeichen auf Tuch, Balken mit Stirnseiten). Sonst schweben Zeichen, Kappen oder Fahnenzipfel in der Luft. Große Teile zum Drehen: `ganz=False`, sie wachsen mit.

**Rauch** (`rauch.py`, `"smoke"` in `data/buildings.json`): wenige gemalte Ballen mit heller und dunkler Seite. Hütte und Schmiede rauchen immer, Öfen nur bei der Arbeit.

**Maße:** vorn ist +z. Unter 1,9 Blöcken ragt nichts über die Grundfläche, darüber höchstens 0,35. Höchstens etwa 3500 Dreiecke und drei Materialien (`haus`, `cloth`, `glow`).

| Material | Mittlere Farbe | Merkmal |
|---|---|---|
| Stroh | `#a87f3f` | flache Halmbündel, unten Zotteln, höchstens drei Lagen |
| Schindeln, Schiefer | `#87573a`, `#495266` | jede einzeln und schief, in den Fugen dunkle Dachhaut |
| Balken, Bretter, Stangen | `#966d4a`, `#b0865e`, `#ba9164` | lange Risse und Äste, nur wenige Beilspuren |
| Bruchstein | `#87817e` | wie der Stein-Block, an den Ecken große Quader |
| Lehm, Putz | `#bc8c67`, `#d7bd94` | Putz nur in Feldern zwischen Balken, sonst überstrahlt er alles |
| Häute, Fell, Leder | `#4a4667`, `#9e866b`, `#8a5a3d` | Häute nachtblau gefärbt, mit gemalten Sternbildern, dicke Nähte, am Saum Fell |
| Ziegel | `#a86141` | eine Lage je Feld, jede Lage sitzt ein wenig anders |
| Kristall | `#156498` | sechs Streifen, jede Fläche des Kristalls nimmt einen eigenen |

Stein-, Bronze- und Pulverzeit erkennt man am Material: erst Stroh, Häute, Lehm und Rundholz, dann Fachwerk, Ziegel und Schiefer, zuletzt dunkles Holz mit Eisenbändern.

**Häufige Fehler**
- Querrillen in gleichem Abstand über den ganzen Balken: Das Auge liest Bambus. Maserung und Risse laufen längs, auch auf schräg gestellten Hölzern.
- Zeichen auf dem Dach nur von der Seite beurteilen. Das schräge Dach verkürzt sie in der Karte: Ein Hammerkopf mit spitzem Ende wurde dort zum Beil,
  einer mit zwei stumpfen Enden bleibt ein Hammer. Immer in Kartengröße ansehen und das Zeichen so drehen, dass es dort aufrecht steht.
- Säume und Zeichen genau auf das Tuch legen. Zwei Flächen in derselben Ebene flimmern (Test `models`), 2 bis 4 Hundertstel davor reichen.
- Balkenenden und verdeckte Seiten weglassen, die man aus einem anderen Winkel doch sieht. `BLICKE="loch"` zählt sie und legt Bilder ab,
  jeder Fleck größer als eine Schindelfuge ist ein Fehler.
