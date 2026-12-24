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
| Stein | `#8f8a86` | 0,07 | kantige Platten übereinander, eine mit Knick |
| Laub, Rinde | `#317131`, `#755440` | 0,15 | Blätter in zwei Lagen, senkrechte Risse |
| Holz (Schnitt) | `#b3865a` | 0,22 | Jahresringe |
| Erze im Stein | je Erz eigene | 0,15 bis 0,34 | wenige große Stücke in der Mitte |

Vorschläge für später: Bretter `#b07f50` (0,08, breite Bretter mit wenigen Astlöchern, dunkler als Lehm), Ziegel `#a55c44` (0,10, Fugen heller),
Sand `#dcc58f` (0,02, lange weiche Wellen), Schnee `#dfe8ee` (0,015, Schatten bläulich), Nadelwald `#2f6550` (0,15, kühler und dunkler als Laub).
Zwei Materialien, die nebeneinander vorkommen, unterscheiden sich in Graustufen um mindestens 15 von 255 oder deutlich im Farbton.

**Fassungen:** vier bis sechs je Boden und Wand, drei je Erz. Die meisten ruhig, eine anders, höchstens eine mit etwas Besonderem.
Jede steht neben jeder: Was den Rand berührt, ist in allen gleich (`scatter`, `pave`) und etwas leiser als die Mitte. Auffälliges bleibt innen.
Über den Rand ragen nur mittelgroße Formen: Kleine dort zählt man in jeder Reihe mit, große machen alle Fassungen gleich. Formen genau umfahren (`reach`).
Wiederholung bei Böden und Wänden unter 0,55, im Foto unter 0,45 (darüber zählt das Auge mit). Rinde, Grasseite und Erze haben eine feste Ordnung und liegen bei 0,4 bis 0,7.
Ränder unter 2,0 (Test `block_pictures`). Zusammen höchstens 64 Fassungen, sonst `variants[64]` in `blocks.gdshader` und den Test in `test_world.gd` anheben.

**Häufige Fehler**
- Rauschen statt Formen. Zufall bestimmt Ort, Größe und Drehung, nie den Bildpunkt.
- Die ersten Fassungen nehmen, die herauskommen. Besser zwanzig malen und die schönsten aussuchen (`SLABS`).
- Zu viele gleich große Teile. Es braucht zwei, drei große Formen je Block, sonst wirkt Fels wie Schotter.
- Durchgehende waagerechte Bänder wirken wie Bretter, runde Formen mit Rand wie Blasen, viele kleine Splitter wie Gewusel.
- Graue Töne kippen beim Drehen des Farbwinkels ins Olive. Bei Grau die Abstände in OKLab fest angeben (`GREYS`).
- Nur das einzelne Bild ansehen. Entscheidend ist die Wand aus gemischten Fassungen: nah, aus der Ferne, in Graustufen, in der Karte.

## Figuren

Gemalt mit `figuren.py` (was jeder trägt) und `huellen.py` (Werkbank), Werkstoffe zum Teil aus `werkstoffe.py`. Kleidung, Haar und Gesicht entstehen als genaue Formen und
werden mit gemaltem Licht auf eine einfache Hülle übertragen: etwa 950 bis 1600 Dreiecke und ein Bild mit 1024 Punkten je Figur. Gürtel, Säume und Falten sind gemalt und bekommen keine eigenen Flächen. Skelett und Bewegungen kommen aus „Blocky Characters“ (Kenney).
Ansehen: `figuren.py --probe <name>`, danach im Spiel mit `tools/schauen.sh <name> tools/schau/figuren.gd 400`.

**Ein Merkmal je Figur**, das man in 40 Punkten Höhe und als schwarzen Umriss erkennt, alles andere bleibt ruhig:

| Figur | Merkmal | Hauptfarben neben der Volksfarbe |
|---|---|---|
| Sammler | große Lederschürze mit Tasche und Naht | Leinen, helles Leder |
| Keulenkämpfer | dicker Fellkragen mit Zahnkette, rote Mähne | Fell, Wildleder |
| Speerträger | runder Holzschild mit eingebrannten Zacken am Rand, Lederhelm mit gedrehtem Tuch | dunkles Leder, Bronze |
| Schwertkämpfer | Kettenhaube, Helm mit Nasenschutz, Waffenrock mit Sonne | Eisen, Gold |
| Bogenschütze | spitze Kapuze mit gezacktem Schulterkragen, Köcher | Olivgrün, Leder |
| Pistolenschütze | Zweispitz mit Goldborte, weißer Schulterriemen | Creme, Schwarz, Gold |
| MG-Schütze | breiter Stahlhelm, gekreuzte Patronengurte | Stahl, Messing |
| Raketenschütze | Schutzbrille auf Lederkappe, zwei Raketen auf dem Rücken | dunkle Schürze, Leder |
| Anführer | goldene Krone, weißer Pelzkragen | Gold, Weiß |
| Magier | großer geknickter Spitzhut mit Goldband | Blauviolett, Gold |
| Heilerin | Blätterkranz, langer Zopf | Grün, Leinen |
| Krieger | gewölbte Schulterplatten, roter Helmbusch | Rot, Eisen, Gold |
| Baumeister | Schürze mit Werkzeuggürtel, Planrolle, Schnauzbart | Ocker, Grau |
| Schützin | Hut mit langer Feder, Schulterkragen | Petrol, Gold |

- **Volksfarbe** nur auf Stoff (`VOLK`), nie auf Haut, Haar, Metall oder Waffe. Das Skript malt den Stoff hellgrau und schreibt in den Alpha-Kanal, wo gefärbt wird (1 = nie, 0,2 = ganz).
  Aus der Karte sieht man nur Kopf und Schultern: Jede Einheit trägt die Farbe an mindestens einer dieser Stellen. Klassen zeigen sie an Schärpe, Armbinde oder Ärmelband, ihre Hauptfarbe ist die ihrer Fähigkeitenbilder.
  Immer auch bei größtem Zoom (80, eine Figur ist dort 13 Punkte hoch) Blau neben Rot ansehen: Braunes Leder und Rot verschwimmen dort zuerst.
- **Stoff** hat große ruhige Flächen und wenige tiefe Falten, die an Gürtel, Ellbogen und Saum entstehen. **Fell** steht nur an Rändern. **Metall** ist auf runden Flächen matt (`BLECH`, `HELMSTAHL`),
  sonst sieht es nach Chrom aus. **Haar** fällt von einem Scheitel, Strähnen aus einem Punkt sehen aus wie ein Strohdach. Enden die Strähnen oben auf dem Kopf in einem Ring, sieht er aus wie eine Baumscheibe.
  Bei Busch und Bürste folgen die Strähnen dem Umriss und stehen auch vorn aufrecht, waagerechte Linien sehen aus wie gestapelte Scheiben.
- **Das Gesicht ist die hellste ruhige Fläche am Kopf.** Kappen, Lederhelme und Haar bleiben dunkler, sonst ziehen sie im Dorf jeden Blick auf sich. In der Karte ist das Tuch in der Volksfarbe das Auffälligste.
  Ausnahmen: blanke Stahlhelme (Schwertkämpfer, Krieger, MG-Schütze) und das graue Haar der Alten, beide matt und mit breitem dunklem Rand.
- **Gesichter** sind freundlich: große Augen, ein Lächeln. Verschieden werden sie durch Hautton, Augenfarbe, Brauen, Nase, Bart und Frisur.
- **Maße:** von der Sohle bis zum Scheitel 2,7. Hüte und Helme enden höchstens 1,35 über dem Hals: Darüber sitzt der Lebensbalken, und die Klassenauswahl schneidet ab.
  Was unter die Hüfte hängt, gehört geteilt an die Beine, sonst schneidet es beim Laufen durch. Nie zwei Flächen genau aufeinander.

**Waffen in der Hand** (`club` bis `rocket_launcher` in `figuren.py`) entstehen aus denselben Formen und Werkstoffen wie ihr Bild in der Leiste (`waffe()`), damit beides zusammenpasst.
Darum liegt eine einfache Hülle, die sich an einer Linie entlang selbst ausmisst (`umhuellen()`): 260 bis 620 Dreiecke, ein Bild mit 256 Punkten, 512 bei Waffen, die auch der Spieler vor der Kamera hält.
Der Griff liegt im Nullpunkt, bei Schusswaffen und Bogen 0,13 dahinter, dann sitzt er in der Faust. Klingen spiegeln einen hellen Himmel (`KLINGE`), sonst wirken sie im Spiel schwarz. Nie Volksfarbe an einer Waffe.

**Häufige Fehler:** Hülle liegt mehr als 0,07 unter einem Band oder Riemen (dunkle Flecken) · Muster aus der Unterlage drückt durch den Stoff (glatte Unterlage nehmen) · Bart oder Hutrand schneidet beim Zuschlagen in den Kragen · Schädel oder Haube sticht an den Ecken durch den Hut (`gesicht(hut=…)` sagt, wo der Hut beginnt, dort hört der Schädel auf) · zu kleine Teile: unter 0,03 sieht sie im Spiel niemand ·
nur die Vorderansicht prüfen, im Spiel sieht man fast immer den Rücken oder den Scheitel.
