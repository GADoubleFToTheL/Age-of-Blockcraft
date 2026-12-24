# Stil der Bilder: ruhige Farbflächen mit wenigen, gezielten Schatten

Vorbild ist eine mit flachem Pinsel gemalte Illustration. Gemalt wird mit `bloecke.py` und `malkasten.py`, gemessen mit `messen.py`,
angesehen mit `ansicht.py` und immer auch im Spiel (`tools/schauen.sh <name> tools/schau/bloecke.gd`). Alle Zahlen sind am fertigen Bild gemessen.

**Licht** kommt von links oben (`SUN`). Oberkanten hell und wärmer, Schatten rechts unten, kühler und satter. Nie Schwarz oder Weiß dazumischen.
Tiefe entsteht aus gemalter Höhe (`relief`), nie aus der Helligkeit des Bildes. Der Schatten sitzt nur unten und rechts, höchstens am halben Umriss,
und läuft aus. Oben geht die Form in ihren Grund über. Eine Linie rundherum sieht nach Kunststoff oder Blasen aus. Nur Erze sind ganz umrandet,
alle gleich (`ore`): drei Bildpunkte dunklerer Stein ringsum, Schatten nach rechts unten, nie eine helle Kontur. Die wirkt wie ein Aufkleber.

**Farbtreppe:** vier Stufen je Material, in OKLab-Helligkeit etwa -0,045, -0,018, +0,018, +0,045 um die Grundfarbe, dazu die Fuge (-0,13 bis -0,25).
Dunkel heißt kühler, hell heißt wärmer. Große Formen bekommen mittlere Stufen, die hellste und dunkelste nur kleine (`balance`).

**Ruhe und Betonung:** Boden und Wände sind Bühne, Erze sind das Ereignis. Ein Erz hat zwei- bis fünfmal so viel Kontrast wie sein Stein und einen Umriss,
der ohne Farbe genügt: Feuerstein warmschwarze Knollen mit gebrochener Kreiderinde, Kupfer runde Klumpen mit Grünspan, Zinn Krusten aus Kuppeln, Eisen stumpfe rostrote
Brocken mit einem Drittel stahlgrauer Bruchfläche, Schwefel matte Klumpen mit gelbem Staub, Kristall Säulen. Es füllt ein Fünftel bis ein Drittel des Blocks mit zwei bis
vier Stücken, nie mit Krümeln. Block und Gegenstand (`assets/items/`) zeigen dasselbe Material in denselben Farben.

| Material | Mittlere Farbe | Kontrast | Merkmal |
|---|---|---|---|
| Gras oben | `#67a145` | 0,02 | kurze flache Halme, wechselnde Richtung |
| Lehm | `#c8935e` | 0,03 | heller Ocker, mit der Spachtel gezogen: zwei, drei breite Züge je Block, ein kurzer Riss |
| Erde | `#855e46` | 0,04 | runde Krumen in ungleichen Nestern, dazwischen Ruhe, breite feuchte Stellen, höchstens ein Kiesel |
| Stein | `#928d88` | 0,06 | kantige Platten übereinander, große laufen über die Blockecken, Fugen am Rand halb so dunkel |
| Laub, Rinde | `#316f2f`, `#755440` | 0,10 und 0,15 | Blätter in drei Lagen, nur ein Büschel je Block voll im Licht; senkrechte Risse |
| Holz (Schnitt) | `#b3865a` | 0,22 | Jahresringe |
| Erze im Stein | je Erz eigene | 0,17 bis 0,36 | wenige große Stücke in der Mitte |

Vorschläge für später: Bretter `#a67c52` (0,10, breite Bretter mit kräftigen Fugen, dunkler als Lehm), Ziegel `#94483a` (0,10, dunkler und röter als Lehm, helle Fugen),
Sand `#dcc58f` (0,02, lange weiche Wellen), Schnee `#dfe8ee` (0,015, Schatten bläulich), Nadelwald `#2f6550` (0,15, kühler und dunkler als Laub).
Zwei Materialien, die nebeneinander vorkommen, unterscheiden sich in Graustufen um mindestens 15 von 255 oder deutlich im Farbton.

**Fassungen:** zwei bis sechs je Bild, immer eine gerade Zahl oder genau eine: Der Shader verteilt gerade und ungerade wie ein Schachbrett, kein Bild liegt neben sich
selbst. Die meisten ruhig, eine anders, höchstens eine mit etwas Besonderem. Was den Rand berührt, ist in allen gleich (`scatter`, `pave`), Auffälliges bleibt innen.
Doppelblatt (`wide=2`, für Stein, Erde, Lehm): zwei Blöcke nebeneinander, gerade und ungerade Fassung mit eigenem Rand. Dieselbe Randform kommt erst zwei Blöcke weiter wieder.
Dafür verlangt `scatter` in allen Blättern dieselbe Anzahl; ausdünnen erst danach und nur innen.
Am Rand ist das Bild genauso hell, dicht und scharf wie in der Mitte. Keine Randzeile oder -spalte liegt mehr als eine Helligkeitsstufe unter dem Bildmittel
(Spalte „Saum“ in `messen.py`, Test `block_pictures`), dafür sorgt `flatten(rows=True)`.
Über den Rand ragen mittelgroße Formen, große nur von Hand gesetzt (`BROAD`): Kleine an den Ecken zählt man in jeder Reihe mit. Formen genau umfahren (`reach`).
Von weitem zählt das Auge alles, was als Ganzes heller, dunkler oder bunter ist als der Rest. Solche Ausreißer stauchen (`tanh` in `grass_sheets` und `stone_sheets`).
Wiederholung (`messen.py`: rechts, unten, schräg) bei Böden und Wänden unter 0,3, 0,3 und 0,65, im Foto unter 0,45. Rinde, Grasseite und Erze haben eine feste Ordnung und liegen höher.
Ränder unter 2,0, bei Bild und Relief (Test `block_pictures`). Zusammen höchstens 128 Fassungen (belegt 67), sonst `variants[128]` in `blocks.gdshader` und den Test in `test_world.gd` anheben.

**Würfel fürs Inventar** (`CUBES`, `wuerfel.py`): Block-Bild und gemalte Höhe liegen auf einem echten Würfel im Studio der Gegenstände (`STIL_BILDER.md`).
Jede Seite zeigt nur gut die Hälfte des Block-Bilds, sonst sind Krumen und Platten in 40 Punkten zu klein. Der Würfel muss in 24 Punkten neben Brettern, Stock und Holz
ohne Text zu erkennen sein: Erde an den Krumen, Lehm an drei schräg gezogenen Fingerspuren und runden Kanten. Vorn oben und in der Mitte eine helle Kante (`kante`), Fugen
scharf mit heller Unterkante (`scharf`), sonst wirken sie neben den Werkzeugen weich. Erde ist im Würfel absichtlich heller als im Block, das Feld ist dunkel.

**Häufige Fehler**
- Braun mit waagerechten Strichen. Das liest jeder als Holz, egal welcher Farbton: Erde und Lehm bekommen keine Maserung. Drei waagerechte Rillen sind in klein drei Bretter.
- Rauschen statt Formen. Zufall bestimmt Ort, Größe und Drehung, nie den Bildpunkt. Zwanzig Fassungen malen und die schönsten aussuchen (`SLABS`).
- Zu viele gleich große Teile. Es braucht zwei, drei große Formen je Block, sonst wirkt Fels wie Schotter. Runde Formen mit Rand wirken wie Blasen.
- Den Blockrand abdunkeln oder weichzeichnen, damit man einzelne Blöcke erkennt. Schon 8 % werden auf jeder größeren Fläche zum Gitter.
- Das Relief über den Bildrand hinweg rechnen, wo oben und unten Verschiedenes steht (Grasseite): Im Licht läuft dann unter jedem Block ein heller Strich.
- Gelb, das glänzt oder im Schatten ins Ocker geht. Das ist Gold. Schwefel behält überall denselben Farbton (56 bis 60 Grad) und bleibt matt. Früher stand hier das Gegenteil.
- Schwarz ohne Wärme. Im Schatten der Grube bleiben von Rot, Grün, Blau etwa 51, 57, 70 %: Neutrales Schwarz wird marineblau, darum ist Feuerstein bräunlich angelegt.
- Helle Dreiecke, spitze Splitter, ein dicker Knoten mit dünnem Hals: Das Auge macht Krallenspuren, Vögel und Füchse daraus. Brocken höchstens anderthalbmal so lang wie breit.
- Graue Töne kippen beim Drehen des Farbwinkels ins Olive. Bei Grau die Abstände in OKLab fest angeben (`GREYS`).
- Nur das einzelne Bild ansehen. Entscheidend ist die Wand aus gemischten Fassungen: nah, aus der Ferne, in Graustufen, in der Karte.
