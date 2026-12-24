# Stil der Bilder: ruhige Farbflächen mit wenigen, gezielten Schatten

Vorbild ist eine mit flachem Pinsel gemalte Illustration. Gemalt wird mit `bloecke.py` und `malkasten.py`, gemessen mit `messen.py`,
angesehen mit `ansicht.py` und immer auch im Spiel (`tools/schauen.sh <name> tools/schau/bloecke.gd`). Alle Zahlen sind am fertigen Bild gemessen.

**Licht** kommt von links oben (`SUN`). Oberkanten hell und wärmer, Schatten rechts unten, kühler und satter. Nie Schwarz oder Weiß dazumischen.
Tiefe entsteht aus gemalter Höhe (`relief`), nie aus der Helligkeit des Bildes. Der Schatten sitzt nur unten und rechts, höchstens am halben Umriss,
und läuft aus. Oben geht die Form in ihren Grund über. Eine Linie rundherum sieht nach Kunststoff oder Blasen aus. Nur Erze sind ganz umrandet.

**Farbtreppe:** vier Stufen je Material, in OKLab-Helligkeit etwa -0,045, -0,018, +0,018, +0,045 um die Grundfarbe, dazu die Fuge (-0,13 bis -0,25).
Dunkel heißt kühler, hell heißt wärmer. Große Formen bekommen mittlere Stufen, die hellste und dunkelste nur kleine (`balance`).

**Ruhe und Betonung:** Boden und Wände sind Bühne, Erze sind das Ereignis. Ein Erz hat zwei- bis fünfmal so viel Kontrast wie sein Stein und einen Umriss,
der ohne Farbe genügt: Feuerstein Knollen, Kupfer Klumpen, Zinn Fächer, Eisen gebrochene Adern, Schwefel Sterne, Kristall Säulen.

| Material | Mittlere Farbe | Kontrast | Merkmal |
|---|---|---|---|
| Gras oben | `#66a045` | 0,025 | kurze flache Halme, wechselnde Richtung |
| Lehm | `#d1a777` | 0,04 | weiche, breite, waagerechte Bänke |
| Erde | `#936a4a` | 0,05 | flache Klumpen, waagerechte Pinselzüge, höchstens drei Steinchen |
| Stein | `#928d88` | 0,07 | kantige Platten übereinander, eine mit Knick |
| Laub, Rinde | `#366e35`, `#755440` | 0,15 | Blätter in zwei Lagen, senkrechte Risse |
| Holz (Schnitt) | `#b3865a` | 0,22 | Jahresringe |
| Erze im Stein | je Erz eigene | 0,15 bis 0,34 | wenige große Stücke in der Mitte |

Vorschläge für später: Bretter `#b07f50` (0,08, breite Bretter mit wenigen Astlöchern, dunkler als Lehm), Ziegel `#a55c44` (0,10, Fugen heller),
Sand `#dcc58f` (0,02, lange weiche Wellen), Schnee `#dfe8ee` (0,015, Schatten bläulich), Nadelwald `#2f6550` (0,15, kühler und dunkler als Laub).
Zwei Materialien, die nebeneinander vorkommen, unterscheiden sich in Graustufen um mindestens 15 von 255 oder deutlich im Farbton.

**Fassungen:** vier bis sechs je Boden und Wand, drei je Erz. Die meisten ruhig, eine anders, höchstens eine mit etwas Besonderem.
Jede steht neben jeder: Was den Rand berührt, ist in allen gleich (`scatter`, `pave`) und etwas leiser als die Mitte. Auffälliges bleibt innen.
Formen so genau wie möglich umfahren (`reach`), dann bleibt am Rand wenig gleich. Wiederholung unter 0,55 (ab 0,45 im Foto zählt das Auge mit),
Ränder unter 2,0 (Test `block_pictures`). Zusammen höchstens 64 Fassungen, sonst `variants[64]` in `blocks.gdshader` und den Test in `test_world.gd` anheben.

**Häufige Fehler**
- Rauschen statt Formen. Zufall bestimmt Ort, Größe und Drehung, nie den Bildpunkt.
- Mehrere Fassungen berechnet und alle genommen. Besser fünfzehn malen und die schönsten aussuchen (`SLABS`).
- Durchgehende waagerechte Bänder wirken wie Bretter, runde Formen mit Rand wie Blasen, viele kleine Splitter wie Gewusel.
- Graue Töne kippen beim Drehen des Farbwinkels ins Olive. Bei Grau die Abstände in OKLab fest angeben (`GREYS`).
- Nur das einzelne Bild ansehen. Entscheidend ist die Wand aus gemischten Fassungen: nah, aus der Ferne, in Graustufen, in der Karte.
