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
der ohne Farbe genügt: Feuerstein dunkelgraue Knollen mit glänzendem Muschelbruch und gebrochener Kreiderinde, Kupfer runde Klumpen mit Grünspan, Zinn silberblaue Kuppen mit
scharfer Spiegelkante, jede zweite kantig, Eisen stumpfe rostrote Brocken mit einem Drittel stahlgrauer Bruchfläche, Schwefel matte Klumpen mit gelbem Staub, Kristall Säulen.
Es füllt ein Fünftel bis ein Drittel des Blocks mit zwei bis vier Stücken, nie mit Krümeln. Block und Gegenstand (`assets/items/`) zeigen dasselbe Material in denselben Farben.

| Material | Mittlere Farbe | Kontrast | Merkmal |
|---|---|---|---|
| Gras oben | `#67a145` | 0,02 | kurze flache Halme, wechselnde Richtung |
| Lehm | `#d6ae81` | 0,02 | blasser Ocker in weichen, leicht fallenden Schichten, je Block drei gebogene Fingerrillen oder ein feines Rissnetz, halb so viel Relief wie sonst |
| Erde | `#855e46` | 0,04 | runde Krumen in ungleichen Nestern, dazwischen Ruhe, breite feuchte Stellen, höchstens ein Kiesel |
| Sand | `#dfc58f` | 0,02 | drei lange Windwellen je Block, die sich gabeln, enden und stellenweise ganz verlaufen |
| Waldboden | `#66653f` | 0,04 | braune Nadelstreu, darauf Inseln aus runden Moospolstern. Beide sind gleich hell, sie trennt nur der Farbton |
| Schnee | `#dee8ee` | 0,01 | wenige flache Wehen mit hellem Kamm und bläulichem Schatten, kein Glitzer. An Kanten eine Wechte (siehe Geländekanten) |
| Stein | `#928d88` | 0,06 | kantige Platten übereinander, große laufen über die Blockecken, Fugen am Rand halb so dunkel |
| Laub, Rinde | `#417938`, `#755440` | 0,08 und 0,15 | Blätter in drei Lagen, nur ein Büschel je Block voll im Licht, die Tiefe nie fast schwarz: sonst stehen die Kronen als harte dunkle Klötze auf der Wiese; senkrechte Risse |
| Tanne, verschneit | `#2c5f4d` | 0,10 | gezackte Zweige an brauner Rippe, der Schnee liegt auf dem oberen Drittel |
| Pappel, Schirmbaum | `#578c42`, `#79864a` | 0,09 | helle Herzblätter an hängenden Stielen; kleine ledrige Blätter in dichten Büscheln |
| Holz (Schnitt) | `#b3865a` | 0,22 | Jahresringe |
| Erze im Stein | je Erz eigene | 0,17 bis 0,36 | wenige große Stücke in der Mitte |
| Bretter | `#a37950` | 0,10 | drei ungleich breite, von Hand gehobelte Bretter, je Block höchstens ein Stoß mit Holznägeln |
| Lehmputz | `#dccba8` | 0,01 | ruhigste Wand von allen: flache Kellenzüge im Bogen, einzelne Strohhalme, ein Haarriss |
| Fachwerk | `#9f8468` | 0,44 | dunkle Balken um Putz, die Strebe je Fassung andersherum: Im Schachbrett ergeben sie große V |
| Ziegel | `#965a48` | 0,20 | fünf Reihen ungleich langer Ziegel, helle Fugen, ab und zu ein dunkel gebrannter |
| Bruchstein | `#87817e` | 0,10 | behauene Steine in vier Lagen, die keiner Schnur folgen, die Fugen dunkel. Gemalt von derselben Hand wie der Stein der Häuser (`stein_malen`): Tor und Burg stehen darin wie vom selben Maurer |
| Stroh, oben | `#ac8747`, `#aa8546` | 0,09 | hängende Strähnen in zwei Lagen mit spitzen Fransen; oben liegende Bündel unter zwei Haselruten |
| Schindeln | `#7d543c` | 0,13 | vier Reihen, ungleich breit, unten rund abgenutzt, ab und zu eine graue |
| Pflaster | `#999187` | 0,12 | kleine Kopfsteine in Bögen, die Fugen dunkel und sandig |

**Gebautes** hat eine feste Ordnung, darum zählt der Blockrand doppelt. Fugen liegen nie genau darauf, sonst zieht jede Kante einen harten Strich: Die fünfte Ziegelreihe, die unterste Schindelreihe
und die obere Strohlage laufen darüber hinweg. Balken liegen mittig auf der Kante, zwei Nachbarn ergeben einen ganzen. Mauern unterscheidet die Form: breite Steine in Lagen beim Bruchstein, kleine runde im Bogen beim Pflaster, Platten ohne Fugen beim gewachsenen Stein.

**Glas** (`glass.png`, 256 Punkte, durchsichtig, eine Fassung, kein Relief): vier Rauten in Blei, rundum ein schmaler Holzrahmen. Rahmen und Blei decken ganz, jede Scheibe ist ein wenig anders gefärbt und bricht die zwei Lichtstreifen
an ihrer Bleirute. Vorschlag für den Shader: `tools/bau/welt/neu/glass.gdshader`.

**Festgetretene Erde** (`trodden`, Farbe `#a48562`, Kontrast 0,016): glatt gelaufen und heller als frische Erde, dazu flache Mulden von Schritten, blanke Kiesel, kaum
Stroh. Keine Krumen, daran erkennt man den Weg. Der Rand entsteht im Shader (`wear` in `blocks.gdshader`): von großen Flecken ausgefranst, helle Halme stehen darüber,
gleich dahinter ist die Erde dunkler, davor liegt das Gras gelb. Nie rund und nie mit weichem Verlauf, sonst sieht es aus wie aufgesprüht. Nur Sand macht es anders:
Er behält sein Bild, wird glatter und dunkler und läuft weich aus. Eine Kante liest man dort als Riss im Boden. Nachts nimmt der Shader der Erde das Rot (`EARTH_AT_NIGHT`):
Sonst liegt sie im Fackelschein lachsrot statt golden und im Mondlicht lila. In der Karte gilt das unter Lampen nur halb, sonst hebt sie sich vom Gras nicht mehr ab.

**Geländekanten** (`turf_sides`, `moss_sides`, `snow_sides`): Der Bewuchs hängt über die Kante und deckt gut die halbe Seite, seine Spitzen reichen 0,55 bis 0,90 Block herunter. Darunter bleibt
ein schmaler Streifen Erde oder Fels im weichen Schatten. Eine Erdwand mit dünnem grünem Saum liest jeder als den Grasblock eines anderen Spiels, und ferne Hänge wären braune Terrassen.
- **Länge in großen Wellen,** zwei bis vier Lappen je Block, ungleich breit und tief, auf den Blockrändern eigene (`LOBES`, `PADS`, `DRIFTS`). Gleich lange Halme sehen aus wie ein Baströckchen, viele schmale Zungen wie ein Spitzendeckchen.
- **Gras:** hinten ein dunkler Vorhang, der jede Lücke schließt, davor die Lappen aus schmalen Halmen, oben kurze Halme im Licht. Schatten nur 6 bis 10 Grad kühler als das Gras, sonst wird es smaragdgrün.
- **Moos:** eine Decke aus großen runden Polstern, die kleinen dazwischen. Nur kleine sehen aus wie Kieselsteine. **Schnee:** eine Wechte in weiten Bögen, oben rund und hell, der Bauch
  blau, dazwischen zwei weiche Schichtlinien. Fast alle Schneewände liegen im Schatten: Nur einfarbig weiß gemalt, steht dort eine graue Fläche.
- Der Schatten auf der Erde ist weich und kommt aus dem Umriss des Bewuchses. Ein harter zweiter Zackenrand flimmert von weitem.

**Stufen in der Karte:** Von oben sieht man von jeder zweiten Stufe keine Wand. Darum fängt dort jede Oberkante Licht (0,2 Block breit, auf Gras kräftig, auf Sand, Schnee und Erde halb
so stark), unten bleibt ein dunkler Fuß, und die Wände sind ein Drittel heller als aus Augenhöhe. Ohne die helle Kante stehen auf der Wiese nur lose dunkle Dreiecke.

**Die Wiese lebt von großen, weichen Flecken** (`patches.gdshaderinc`), 20 bis 100 Blöcke weit: kühl und dunkel (0,74/0,88/0,86) bis warm und hell (1,20/1,08/0,82), auch über Laub,
Moos und Grasbüschel hinweg. Eine Wiese in einem Ton sieht aus wie ein Teppich. Stein, Erde und Sand vertragen nur die Hälfte davon.

Zwei Materialien, die nebeneinander vorkommen, unterscheiden sich in Graustufen um mindestens 15 von 255 oder deutlich im Farbton.

**Fassungen:** zwei bis sechs je Bild, immer eine gerade Zahl oder genau eine. Der Shader verteilt gerade und ungerade wie ein Schachbrett: Kein Bild liegt neben sich selbst,
ab vier Fassungen auch nicht zwei Blöcke weiter in derselben Reihe oder Spalte. Die meisten ruhig, eine anders, höchstens eine mit etwas Besonderem.
Was den Rand berührt, ist in allen gleich (`scatter`, `pave`), Auffälliges bleibt innen.
Doppelblatt (`wide=2`, für alle Böden und Wände): zwei Blöcke nebeneinander, gerade und ungerade Fassung mit eigenem Rand. Dieselbe Randform kommt erst zwei Blöcke weiter wieder.
Dafür verlangt `scatter` in allen Blättern dieselbe Anzahl; ausdünnen erst danach und nur innen.
Am Rand ist das Bild genauso hell, dicht und scharf wie in der Mitte. Keine Randzeile oder -spalte liegt mehr als eine Helligkeitsstufe unter dem Bildmittel
(Spalte „Saum“ in `messen.py`, Test `block_pictures`), dafür sorgt `flatten(rows=True)`.
Über den Rand ragen mittelgroße Formen, große nur von Hand gesetzt (`BROAD`): Kleine an den Ecken zählt man in jeder Reihe mit. Formen genau umfahren (`reach`).
Von weitem zählt das Auge alles, was als Ganzes heller, dunkler oder bunter ist als der Rest. Solche Ausreißer stauchen (`calm`, `tanh` in `grass_sheets`).
Wiederholung (`messen.py`: rechts, unten, schräg) bei Böden und Wänden unter 0,3, 0,3 und 0,65, im Foto unter 0,45. Rinde, Grasseite und Erze haben eine feste Ordnung und liegen höher.
Ränder unter 2,0, bei Bild und Relief (Test `block_pictures`). Zusammen höchstens 256 Fassungen (belegt 157), sonst `variants[256]` in `blocks.gdshader` und den Test in `test_world.gd` anheben.

**Wasser** (`water.png`, 512 Punkte, läuft in alle Richtungen um) ist kein Bild, sondern Maß für einen Shader: Rot und Grün Neigung runder Wellen, Blau das Netz aus Lichtlinien,
das die Sonne auf den Grund wirft, Alpha weiche Flecken für den Schaum am Ufer. Von oben klar und türkis, flach gesehen spiegelt es den Himmel. Beim Einlesen muss `process/fix_alpha_border` aus sein,
sonst ändert Godot die Farben dort, wo Alpha klein ist. Der Shader dazu: `assets/blocks/water.gdshader`, von oben und von weitem mit Absicht kräftiger.
**Ufer:** Kein See endet mit einer glatten Kante, sonst sieht er von oben aus wie ausgestanzt. An jedem Ufer liegt ein weißer Schaumsaum von rund 0,15 Block, der mit den Wellen mal
schmaler, mal breiter wird. Dahinter ist das Wasser anderthalb Blöcke weit hell und türkis, man sieht den Sand, dann wird es in weiten Bögen tief und blau. Dünne Wellen laufen durch das Flache ans Land und
verebben dort, nie alle zugleich. Aus Augenhöhe erkennt man daran das Ufer, denn der Saum liegt hinter der Kante.

**Würfel fürs Inventar** (`CUBES`, `wuerfel.py`): Block-Bild und gemalte Höhe liegen auf einem echten Würfel im Studio der Gegenstände (`STIL_BILDER.md`).
Jede Seite zeigt nur gut die Hälfte des Block-Bilds, sonst sind Krumen und Platten in 40 Punkten zu klein. Der Würfel muss in 24 Punkten neben Brettern, Stock und Holz
ohne Text zu erkennen sein: Erde an den Krumen, Lehm an drei schräg gezogenen Fingerspuren und runden Kanten. Vorn oben und in der Mitte eine helle Kante (`kante`), Fugen
scharf mit heller Unterkante (`scharf`), sonst wirken sie neben den Werkzeugen weich. Erde ist im Würfel absichtlich heller als im Block, das Feld ist dunkel.
Schwierige Paare trennt je ein Merkmal: Sand gelb mit einer Windwelle über die Kante, Putz fast weiß mit Haarriss, Bruchstein vier Lagen breiter Steine, Pflaster viele kleine runde,
Schindeln in Reihen statt Maserung. Glas steht vor gemaltem Himmelblau (`window`), durchsichtig wäre es im dunklen Feld ein schwarzes Loch.

**Häufige Fehler**
- Braun mit waagerechten Strichen liest jeder als Holz, drei gerade Rillen als drei Bretter: Erde bekommt keine Maserung, die Schichten im Lehm fallen schräg und verlaufen.
- Rauschen statt Formen. Zufall bestimmt Ort, Größe und Drehung, nie den Bildpunkt. Zwanzig Fassungen malen und die schönsten aussuchen (`SLABS`).
- Zu viele gleich große Teile. Es braucht zwei, drei große Formen je Block, sonst wirkt Fels wie Schotter. Runde Formen mit Rand wirken wie Blasen.
- Den Blockrand abdunkeln oder weichzeichnen: Schon 8 % werden auf jeder größeren Fläche zum Gitter. Ecken trennt der Shader: Deckel 100 %, Nord und Süd 90 %, Ost und West 74 %.
- Das Relief über den Bildrand hinweg rechnen, wo oben und unten Verschiedenes steht (Grasseite): Im Licht läuft dann unter jedem Block ein heller Strich.
- Sattes, glänzendes Gelb ist Gold, dunkles Gelb ist Moos. Schwefel ist darum im Licht blass zitronengelb und matt, seine Schattenflächen sind ockerbraun.
- Blasses Rosabeige mit Rillen ist Haut. Lehm bleibt beim Farbton um 32 Grad. Dunkler oder satter sieht er bei Rot-Grün-Schwäche aus wie Gras und im Schatten wie Erde.
- Kühles Dunkelgrau. Im Schatten der Grube bleiben von Rot, Grün, Blau etwa 51, 57, 70 %: Stahlblau wird marineblau, darum ist am Feuerstein nur der Glanz kühl.
- Helle Dreiecke, spitze Splitter, ein dicker Knoten mit dünnem Hals: Das Auge macht Krallenspuren, Vögel und Füchse daraus. Brocken höchstens anderthalbmal so lang wie breit.
- Graue Töne kippen beim Drehen des Farbwinkels ins Olive. Bei Grau die Abstände in OKLab fest angeben (`GREYS`).
- Viele schmale Schneezungen sehen aus wie ein Spitzendeckchen, einzelne Kissen wie Watte. Mulden mit hartem Rand sind Fußspuren.
- Nadeln als Fächer liest man als Palme oder Ginkgo: Eine Tanne ist ein Zweig mit Rippe und kurzen Zacken. Hängen Blätter in waagerechten Reihen, werden Girlanden daraus.
- Kellenstriche mit Umriss rundherum sehen aus wie Blätter. Putz bekommt nur die Schattenseite eines Bogens.
- Strähnen mit geradem Anfang: Wo die Lage darüber eine Lücke hat, sieht man einen Schlitz. Der Anfang taucht weich unter (`stalk`).
- `window` reicht nur knapp einen halben Block weit. Was von Rand zu Rand läuft, braucht eine Bahn (`level`, `upright`), sonst fehlt am Rand eine Spalte.
- Kronen mit mehr als 0,10 Kontrast: Aus zehn Blöcken Entfernung wird aus den Blättern Körnung.
- Nur das einzelne Bild ansehen. Entscheidend ist die Wand aus gemischten Fassungen: nah, aus der Ferne, in Graustufen, in der Karte.

## Baumkronen

Die Form steht als `"clumps"` in `data/world.json`: eine Krone ist ein bis vier runde Ballen, jeder Ballen ein Ellipsoid aus Blöcken. Jede Landschaft hat ihren eigenen Umriss, man erkennt sie am Horizont:

| Landschaft | Bäume | Umriss |
|---|---|---|
| Wiese | `round`, `broad`, `slim` gemischt | rund mit gewölbter Kuppe, ausladend und flach mit einem Buckel, schlank wie eine Flamme aus hellem Laub |
| Nadelwald | `fir` | Tanne in Stufen: breite Lage, schmale Lage, breite Lage, oben genau ein Block |
| Sandland | `umbrella` | flacher Schirm, oft mit einem zweiten, tieferen Schirm daneben |
| Fels | `pine` | Kiefer: Nadelpolster an einem sichtbaren Stamm |
| Schnee | `snow_fir` | schmaler, hoher Spitzturm |

- **Verboten:** zwei Lagen 5×5 und darauf eine 3×3 (der Kasten-Baum eines anderen Spiels), eine Spitze aus zwei Blöcken übereinander (Schornstein), zwei gleiche Kronen nebeneinander.
- **Kein Kasten, von keiner Seite.** Sieht man eine Krone von vorn, füllt sie ihren Rahmen höchstens zu neun Zehnteln (`test_land.gd`), gut sind sieben. Eine Säule aus 3×3 füllt ihn ganz. Rund wirkt ein breiter,
  flacher Ballen mit einem kleineren obendrauf; ein kugelrunder hat bei fünf Blöcken Breite schon gerade Wände, und ein zweiter daneben füllt ihm die Ecken.
- Ein Ballen mit Radius 2,83 bis 2,99 ist ein volles Quadrat aus 5×5 Blöcken, darunter fehlen die Ecken: Bei runden Kronen darum unter 2,8 bleiben, bei Schirmen über 3 gehen. Radius 1 gibt ein Plus, 1,42 ein 3×3.
- Tannen brauchen den Wechsel von breiter und schmaler Lage. Ein glatter Kegel hat in der Mitte drei Blöcke hohe Wände und sieht aus wie ein grünes Haus.
- **Blattballen** machen den Umriss weich: Vor jeder freien Seite eines Laub-Blocks liegt eine Fläche, 1,5 Blöcke breit, mit gemaltem Laub, das ringsum ausgeschnitten ist (`laub()` in `pflanzen.py`,
  sechs Felder in `plants.png`). Gemalt wird sie mit den Büscheln des Blocks aus `bloecke.py`, in seinen Tönen und seiner Größe: So sieht man nicht, wo der Würfel aufhört. Außen zeigen alle Büschel nach außen.
  Der Ballen ist überall gleich hell, sonst hat jeder Block einen hellen Fleck in der Mitte und man zählt sie. Der Shader dreht, hebt und kippt jeden anders. Schnee dreht sich nicht, er liegt immer oben.
  Im Mittel ist ein Ballen genau so hell und so gefärbt wie der Würfel dahinter, auch je Himmelsrichtung (`tint` im Shader): Schon ein Zehntel mehr zeichnet ein Gitter. Von der Kante gesehen steckt er im Würfel,
  sonst schwebt dort ein heller Strich. Randpunkte, die ihn nicht mindestens halb decken, fallen weg, sonst scheint zwischen zwei Blättern der Himmel durch.
- Einzelne spitze Blätter aus Dreiecken sehen an einer Krone aus wie Stacheln, auch zu dritt. Das ist ausprobiert.
- **Oben hell, unten dunkel,** in der ganzen Krone und ein wenig in jedem Büschel. Verschieden helle Büschel nach Zufall (über 6 %) sieht man als Schachbrett, einen starken Verlauf je Büschel als Streifen.
- Erst in Python viele Kronen nebeneinander zeichnen und die besten nehmen, dann im Spiel aus Augenhöhe und in der Karte ansehen.

## Figuren

Gemalt mit `figuren.py` (was jeder trägt) und `huellen.py` (Werkbank), Werkstoffe zum Teil aus `werkstoffe.py`. Kleidung, Haar und Gesicht entstehen als genaue Formen und
werden mit gemaltem Licht auf eine einfache Hülle übertragen: etwa 1200 bis 1900 Dreiecke und ein Bild mit 1024 Punkten je Figur. Gürtel, Säume und Falten sind gemalt und bekommen keine eigenen Flächen. Skelett und Bewegungen kommen aus „Blocky Characters“ (Kenney).
Ansehen: `figuren.py --probe <name>`, danach im Spiel mit `tools/schauen.sh <name> tools/schau/figuren.gd 400`.

**Ein Merkmal je Figur**, das man in 40 Punkten Höhe und als schwarzen Umriss erkennt, alles andere bleibt ruhig:

| Figur | Merkmal | Hauptfarben neben der Volksfarbe |
|---|---|---|
| Sammler | große Lederschürze mit Tasche und Naht | Leinen, helles Leder |
| Keulenkämpfer | dicker Fellkragen mit Zahnkette, rote Mähne unter einem Tuch in der Volksfarbe | Fell, Wildleder |
| Speerträger | runder Holzschild mit eingebrannten Zacken am Rand, Lederhelm mit gedrehtem Tuch, zwischen den bronzenen Bügeln mit Stoff bezogen | dunkles Leder, Bronze |
| Schleuderer | Kopftuch, dessen Enden hinten flattern, offener Beutel voller Kiesel am dunklen Schulterriemen, ein Unterarm mit Leder umwickelt | Leinen, braunes Leder |
| Schwertkämpfer | Kettenhaube, Helm mit Nasenschutz, zwischen den blanken Stahlbügeln mit Stoff gepolstert, Waffenrock mit Sonne | Eisen, Gold |
| Bogenschütze | spitze Kapuze mit gezacktem Schulterkragen, Köcher | Olivgrün, Leder |
| Armbrustschütze | breiter Eisenhut mit Stoffbezug, große schräge Bolzentasche an der Hüfte, senkrecht gestepptes Wams | Olivgrün, Rotbraun, Eisen |
| Ritter | geschlossener Topfhelm mit Goldband und Sehschlitz, oben ein gedrehter Stoffkranz, darin eine in Falten gelegte Decke mit blankem Helmgrat, alles unter dem Kranz nacktes Eisen, breite Schulterplatten mit einem Streifen in der Volksfarbe, kurzer Umhang | mattes Eisen (hellste Stelle um 200, mit mehr Glanz liegt Schnee auf dem Helm), Gold |
| Pistolenschütze | Zweispitz mit Goldborte: außen dunkler Filz, Hutkopf und Futter in der Volksfarbe, weißer Schulterriemen | Creme, Schwarz, Gold |
| MG-Schütze | breiter Stahlhelm mit Stoffbezug und Lederband, die Krempe bleibt Stahl, gekreuzte Patronengurte | Stahl, Messing |
| Raketenschütze | Schutzbrille auf einer Kappe mit Lederklappen, oben Stoff mit einem Lederstreifen, zwei Raketen auf dem Rücken | dunkle Schürze, Leder |
| Anführer | goldene Krone mit Samt darin und im Reif, weißer Pelzkragen | Gold, Weiß |
| Magier | großer geknickter Spitzhut mit Goldband | Blauviolett, Gold |
| Heilerin | Blätterkranz, langer Zopf | Grün, Leinen |
| Krieger | gewölbte Schulterplatten, Helmbusch und Umhang in Volksfarbe, Schwert in der Scheide | dunkles Weinrot, Eisen, Gold |
| Baumeister | Schürze mit Werkzeuggürtel, Planrolle, Schnauzbart | Ocker, Grau |
| Schützin | Hut mit langer Feder, Schulterkragen | Petrol, Gold |

- **Volksfarbe** nur auf Stoff (`VOLK`), nie auf Haut, Haar, Metall oder Waffe. Das Skript malt den Stoff hellgrau und schreibt in den Alpha-Kanal, wo gefärbt wird (1 = nie, 0,2 = ganz).
  Aus der Karte sieht man fast nur den Kopf. Von oben ist er bei jeder Einheit, eigen oder fremd, **mindestens zur Hälfte Volksfarbe**, senkrecht (das misst `tests/test_figure.gd`) und im Kartenwinkel (55 Grad): Blankes Blech ist dort bei Freund und Feind gleich grau, und nachts spiegelt es Blau, dann sah ein feindlicher Ritter aus wie ein eigener.
  Wer oben nur Haar, Leder oder Eisen zeigte, bekommt ein Tuch über den Scheitel (`scheiteltuch()`), eng anliegend und ohne Haar darunter: Dick über Haar gelegt bekam es dunkle Flecken. Von vorn, von der Seite und von hinten bleibt der Helm ein Helm: Stoff liegt nur auf der Kuppe.
  Von oben hat jeder seine eigene Zeichnung im Stoff: Kreuz aus Stahl (Schwertkämpfer) oder aus Bronze im Kranz (Speerträger), Grat mit gelegten Falten (Ritter), Goldrand wie ein Auge (Pistolenschütze), breite Krempe mit Lederband (MG) oder mit Knopf (Armbrust), Lederstreifen und Brille (Raketen), Zacken (Anführer).
  Klassen zeigen sie an Schärpe, Armbinde oder Ärmelband, ihre Hauptfarbe ist die ihrer Fähigkeitenbilder.
  Ausnahme Krieger: Leuchtendes Rot heißt auf der Karte Gegner (Eberleute). Darum ist sein Rock dunkles Weinrot, und mindestens ein Fünftel von ihm trägt dort die Volksfarbe.
  Immer auch bei größtem Zoom (80, eine Figur ist dort 13 Punkte hoch) Blau neben Rot, Gelb und Glut-Orange (die drei Völker) ansehen: Braunes Leder und Rot verschwimmen dort zuerst.
- **Stoff** hat große ruhige Flächen und wenige tiefe Falten, die an Gürtel, Ellbogen und Saum entstehen. **Fell** steht nur an Rändern und besteht aus großen, klaren Büscheln wie das Haar (0,15 bis 0,20 breit), darin feine Strähnen: Kleine, wirre Zotten liest man aus der Nähe als Rinde. **Metall** ist auf runden Flächen matt (`BLECH`, `HELMSTAHL`),
  sonst sieht es nach Chrom aus. **Haar** fällt von einem Scheitel, Strähnen aus einem Punkt sehen aus wie ein Strohdach. Enden die Strähnen oben auf dem Kopf in einem Ring, sieht er aus wie eine Baumscheibe.
  Bei Busch und Bürste folgen die Strähnen dem Umriss und stehen auch vorn aufrecht, waagerechte Linien sehen aus wie gestapelte Scheiben.
- **Das Gesicht ist die hellste ruhige Fläche am Kopf.** Kappen, Lederhelme und Haar bleiben dunkler, sonst ziehen sie im Dorf jeden Blick auf sich. In der Karte ist das Tuch in der Volksfarbe das Auffälligste.
  Ausnahmen: blanker Stahl (Ritter, Krieger, Krempe des MG-Schützen) und das graue Haar der Alten, beide matt und mit breitem dunklem Rand.
- **Gesichter** sind freundlich: große Augen, ein Lächeln. Verschieden werden sie durch Hautton, Augenfarbe, Brauen, Nase, Bart und Frisur.
  Nur Feinde schauen grimmig (`FEIND`, `figuren.py --feinde`): dicke Brauen, die zur Nase hin fallen, darunter ein schräges Oberlid, der Mund gerade mit hängenden Winkeln, und quer über Nase und Wangen ein Streifen
  Kriegsbemalung in ihrer Farbe. Es ist derselbe Mensch, kein Ungeheuer: keine roten Augen, keine Reißzähne.
  **Nur die Falkenleute tragen keinen Streifen** (`foes/falcon/`): Schwingen auf dem Rücken und Kriegsbemalung zusammen wären ein Indianer-Klischee.
- **Ohr und Haaransatz:** Wo man an der Kopfseite Haut sieht, sitzt ein Ohr, und das Haar endet davor in Zacken (`ohr=` rückt beides vor eine Mähne). Eine leere Fläche mit gerader Kante sieht aus wie ein Fehler.
  Die Hülle eines Barts wird mit dem Schnurrbart schmaler, sonst steht daneben ein Lappen Haut ab.
- **Von hinten** sieht der Spieler seine Leute die halbe Zeit. Jeder Hinterkopf braucht ein Band in der Volksfarbe oder eine Naht in der Mitte und darunter einen Haaransatz oder Nackenschutz, eine glatte Fläche sieht aus wie eine Truhe.
  Leder bis in den Nacken bleibt eine Truhe, auch mit Naht und Nieten (die wurden zu Türen und Beschlägen): Der Nackenschutz endet auf halber Höhe, die untere Hälfte ist Haar.
  Eine Kapuze ist ein einziges Stück, das hinten im Bogen in einen spitzen, hängenden Zipfel übergeht. Kurz und schräg abstehend war er ein Horn, angesetzt mit einem dunklen Spalt darüber ein angeschnittener Kürbis.
  Eine Naht läuft über den Scheitel bis in die Spitze, je Seite führen drei große Falten auf sie zu, der Saum ist dunkler, und der Kragen reicht so hoch, dass auch beim Nicken kein Nacken frei wird.
  Langes Haar endet in einzelnen Strähnen (`fransen()`), nie an einer geraden Kante. Über einem dicken Kragen biegen sich die Spitzen nach außen (`aus=`), sonst stecken sie darin. Helle Strähnen bleiben auch im Schatten der Mähne hell, dunkelgrau gehören sie zu jemand anderem.
- **Maße:** von der Sohle bis zum Scheitel 2,7. Hüte und Helme enden höchstens 1,35 über dem Hals: Darüber sitzt der Lebensbalken, und die Klassenauswahl schneidet ab.
  Nie zwei Flächen genau aufeinander.
- **Hüfte:** Kittel, Panzer, Robe und Rock enden unter der Hüfte am Rumpf, mit einem ausgestellten Saum, der ungleich auf und ab schwingt (`rock()`). Eine gerade Kante sieht aus wie ein Kasten auf zwei Klötzen. Eine Robe
  hängt darunter geteilt an den Beinen und trägt denselben Stoff: Beim Laufen hebt sich der Schenkel durch den Saum, und dann fällt es nicht auf.
  Alles, was vorn oder hinten als Bahn herunterhängt, ist **ein Stück vom Gürtel bis zum Saum** und sitzt mit etwas Luft am Rumpf: Schürze (`behang()`), Mantel (`rockschoss()`), Schärpenenden und Waffenrock (`streifen()`). Halb auf den Rumpf und halb auf
  die Beine gemalt bricht es an der Hüfte. Unter einer kurzen Lederschürze trägt der Schenkel denselben Stoff, so schmal, dass man ihn erst sieht, wenn sich das Bein hebt. Unter Robe, Waffenrock und Schärpe nicht: Dort kam er
  beim Gehen als eckiger Flicken neben der echten Bahn heraus.
  Der Schenkel ist oben **schmal und rund** (`schoss()`, `robe()`). In der Kampfhaltung dreht sich der Rumpf gegen die Beine, und breite Schenkel standen als Keile durch Rock und Panzer. Was trotzdem durchkommt, sieht aus wie das, durch das es kommt.
- **Schulter:** Umhang, Pelz und Platten über einem anders gefärbten Ärmel sitzen **am Arm** und drehen sich mit (`schulterstoff()`). Am Rumpf fest stieß der Ärmel bei jedem Schritt in Fetzen durch sie hindurch.
  Schwingt der Arm, sieht man ihre Stirnfläche: Falten und eine gerade Naht quer über die Schulter, sonst hängt da eine glatte Kugel. Ein heller Faden darauf wurde zur Schneeflocke.
  Nur eine Kappe aus demselben Stoff wie der Ärmel bleibt am Rumpf (`schulterkappe()`), mit oder ohne Schulterklappe. Sie übernimmt die Falten des Ärmels, liegt am Rand fast an und bekommt beim Malen keinen Schatten von Kopf und Kragen (`allein`), denn den hat der Ärmel auch nicht: Mit eigenen Falten und einem Saum saß sie darauf wie ein Flaschendeckel. Ihr Rand ist höchstens 15 % dunkler als der Stoff.
- **Kragen unter einem Bart:** vorn dünner als hinten, höchstens bis z = 0,40 (die Rumpfmitte ist 0). Beim Ausholen nickt der Kopf um 24 Grad: Ein dicker Pelz schluckte den Bart, und zwei Stücke davon blieben stehen.
- **In Bewegung ansehen, nicht nur im Stand:** im Gehen, in der Kampfhaltung (`guard`) und an vier Stellen im Schlag, von vorn und von hinten. Im Standbild war von all dem nichts zu sehen.
- **Schild:** Seine Rückseite liegt am Unterarm an (`rundschild()`). Eine Handbreit daneben schwebt er.
- **Hand** (`hand()`): Die rechte füllt aus der Ich-Sicht die Ecke des Bildschirms, gut dreimal so groß wie an der Figur. Vier Finger greifen als eine Reihe unter dem Griff durch, der Daumen liegt
  schräg über ihren Spitzen, das Handgelenk ist schmaler als Hand und Ärmel. Nägel nur ohne Handschuh, Röte nur an Knöcheln und Kuppen. Der rechte Arm der sechs Spielerfiguren ist doppelt so dicht gemalt
  wie der Rest (`dichte`). Vor die Kamera halten, bevor er fertig ist: Von dort sieht man nur Innenseite, Daumen und Ärmel.
- **Der eigene Arm** (`eigener_arm.py`, `assets/units/arms/`) trägt dieselbe Kleidung, hat aber ein Blatt nur für sich, rund viermal so dicht, und jeder Finger ist ein eigenes rundes Stück. Das gemalte Licht kommt
  von links oben im Bild des Spielers (`HALTUNG`), nicht von links oben vor der Figur. Klein und genau ist er nur an drei Stellen: Saum (Naht oder Borte), Unterarm (Nieten oder Schnürung), Fingerspitzen (Nägel, Gelenkfalten).
  Dazwischen große ruhige Flächen: eine Platte, eine Stoffbahn, ein Handballen. Alles Helle ist ein Zehntel dunkler als an der Figur, so groß im Bild blendet es sonst. Ändert sich die Kleidung einer Klasse in
  `figuren.py`, hier mitändern.

**Waffen und Werkzeug in der Hand** (`club` bis `rocket` in `figuren.py`) entstehen aus denselben Formen und Werkstoffen wie ihr Bild in der Leiste (`waffe()`), damit beides zusammenpasst.
Darum liegt eine einfache Hülle, die sich an einer Linie entlang selbst ausmisst (`umhuellen()`): 200 bis 620 Dreiecke, ein Bild mit 256 Punkten, 512 bei Waffen, die auch der Spieler vor der Kamera hält.
Der Griff liegt im Nullpunkt, bei Schusswaffen und Bogen 0,13 dahinter, dann sitzt er in der Faust. Kein Stiel ist dort genau 0,031 Blöcke halb dick: So hoch liegen die Finger, dann flimmert es. Klingen spiegeln einen hellen Himmel (`KLINGE`), sonst wirken sie im Spiel schwarz. Nie Volksfarbe an einer Waffe.
Nur wo die Nähe es verlangt, weicht das Modell vom Bild ab: Die Bogensehne ist halb so dick (sonst steht ein Brett vor der Kamera), und das Leder am Griff ist dunkler als jede Haut (sonst liest man die Wicklung als weiteren Finger).
Die vier Stufen erkennt man am Umriss, auch ohne Farbe: Holz = Äste, mit Lederriemen gebunden, ein Aststumpf am Stiel · Stein = Splitter in dickem Seil · Bronze = gegossen, mit runden Wülsten · Eisen = kantiger Block mit
goldenem Niet, dünne Spitzen. Jedes offene Ende einer Hülle steckt in einer anderen (Arm in der Tülle, Stiel im Kopf), sonst schaut man hinein. Ein Axtblatt ist eine einzige Hülle von der Schneide bis in die Tülle (`axtblatt()`).
Behauener Stein wird zur Spitze hin auch von der Seite dünn (`spitz()`): Das flache Bild der Leiste zeigt es nicht, in der Hand sah er sonst aus wie ein Fischschwanz.

Maschinengewehr und Raketenwerfer haben eigene Formen in `figuren.py`: Ihre Bilder in der Leiste sind seither gedrungener gemalt. **Was der Spieler vor dem Auge hat** (Kolben, hinteres Rohrende), ist nie eine große goldene Fläche, sondern
dunkler Stahl oder Holz mit schmalem Goldrand, und es ist eine eigene Hülle mit zwei- bis dreifach feinerem Bild (`stueck`, `dichte`). Die Schleuder hängt nach unten: Schützen halten den Arm im Spiel immer nach vorn. Der Kiesel dient klein der
Schleuder und groß der Kanone, seine Höhe misst das Spiel als Länge des Geschosses.

**Häufige Fehler:** Kragen beginnt über dem oberen Ende des Rumpfs, dann scheint am Hals die Wiese durch (untere Kante bei 1,05 oder tiefer) · Hülle liegt mehr als 0,07 unter einem Band oder Riemen (dunkle Flecken) · Muster aus der Unterlage drückt durch den Stoff (glatte Unterlage nehmen) · Bart oder Hutrand schneidet beim Zuschlagen in den Kragen · Schädel oder Haube sticht an den Ecken durch den Hut (`gesicht(hut=…)` sagt, wo der Hut beginnt, dort hört der Schädel auf) · zu kleine Teile: unter 0,03 sieht sie im Spiel niemand ·
Muster rundum nach dem Umfang legen (`borte(um=…)`, `rund`), nicht nach x + z: Das bleibt an zwei von vier Ecken stehen ·
nur die Vorderansicht prüfen, im Spiel sieht man fast immer den Rücken oder den Scheitel.

## Risse, Kerbe und Krümel: So bricht ein Block auf

`risse.py` malt drei Bilder nach `assets/effects/`. Die Deckkraft eines Punkts sagt, ab welchem Fortschritt er offen ist, seine Farbe, wie hell es dort drinnen ist (halb = genau die Farbe des Materials, die gibt das Spiel dazu).

**Stein reißt** (`cracks.png`). Die Linien sind von Hand gesetzt: Am Schlagpunkt bricht zuerst ein eckiges Stück heraus, von dort laufen
fünf gerade Brüche mit harten Knicken zum Rand, gabeln sich an den Knicken und umschließen zuletzt Splitter. Breit am Schlagpunkt, dünn am Ende, nie rund und nie von allein mitten in der Fläche.
Bedeckt sind nacheinander 0,3 / 1,8 / 4,5 / 8,0 / 11,5 % (prüft das Skript). An allen vier Rändern kreuzen sie dieselben Stellen, dann läuft der Riss um die Blockkante weiter.
Drinnen so dunkel wie die Fugen des Steins (rund `#45423e` am Tag), nie schwarz: Sonst liegt er wie mit Tusche gezogen auf dem Block.
Im Spiel liegt der Grund ein Stück tiefer als der Rand und bekommt dasselbe Licht wie der Block. Eine feste Farbe ohne Licht sieht am Tag wie Kreide aus und leuchtet nachts.

**Holz bekommt eine Kerbe** (`notch.png`): zuerst ein schmaler Keil, dann ein breiter Spalt quer zu den Fasern, oben und unten stehen Fasern ab, jede in eigener Länge. Drinnen ist das Holz frisch und hell (`#e8b06c`), viel heller als die Rinde, auch im Schatten der Krone. Seine dunkle Seite bleibt braun, grau sähe sie nach Stein aus. Die Späne haben dieselbe Farbe.
Das ist sein Merkmal: Man sieht aus fünf Blöcken, dass hier gehackt wird. Schon der erste Keil reicht von Kante zu Kante und läuft so um den Stamm. Hört er vorher auf, sieht man über Eck zwei Münder. **Erde krümelt** (`crumbs.png`): ein ausgefranstes Loch mit Brocken und feuchter, dunklerer Erde darin, ohne gerade Linien.
Die Splitter passen dazu: beim Holz schmale helle Späne, viermal so lang wie dick, bei Stein und Erde Brocken mit einem Stück vom Bild des Blocks.

## Zeichen in der Welt

Lebensbalken, Dreiecke und Zielecken sind keine Dinge, sondern Zeichen: ohne Licht und Schatten, mit gleich starken Linien, klein genug, dass man zuerst den Menschen oder den Block sieht.

**Lebensbalken** (`assets/ui/health_bar.gdshader`): runde Enden, dunkle Linie `#1a1312` außen, beim Gegner innen ein cremefarbener Rand `#f5ebd6`, nie reines Weiß. Die Füllung ist oben heller und unten dunkler,
wie ein runder Stab: eigene Leute grün `#5cb83d` bis rot `#db3821`, Gegner immer rot `#e3291a`, egal welches Volk. Das Dreieck hängt unter dem Balken und zeigt auf den, dem er gehört. Unverletzt steht dort nur das Dreieck.
Aus der Nähe höchstens 10,5 % der Bildhöhe breit, aus der Ferne mindestens 2,5 %. In der Karte ist das Dreieck bis zu 1,6-mal so groß, und zwischen ihm und dem Kopf bleibt Luft.

**Zielecken** (`assets/effects/aim.gdshader`): an jeder Ecke des angezielten Blocks ein Winkel, ein Fünftel der Kante lang, warmweiß mit dunklem Rand, überall drei Punkte stark, egal wie nah. Die Mitte jeder Fläche bleibt frei: Dort sieht man, was man abbaut.
Hell mit dunklem Rand liest man auf Schnee so gut wie im Stollen, eine schwarze Linie allein verschwindet nachts.

**Treffer:** Der Getroffene wird 0,1 Sekunden lang in seinen eigenen Farben gut doppelt so hell, etwas wärmer. Nichts färbt ihn weiß, das Gesicht bleibt zu erkennen. Wo es ihn trifft, steht 0,13 Sekunden lang ein Stern mit neun ungleich langen
Zacken, innen fast weiß, außen golden, höchstens so groß wie sein Kopf. Dazu fünf glühende Streifen, vorn heiß und hell (`#ffc75c`), nach hinten dünn und dunkelorange, immer in Flugrichtung, vier runde Funken und ein Wölkchen Staub. Die Klinge, die trifft, zieht 0,12 Sekunden lang einen Bogen wie von einem trockenen Pinsel nach (`hieb.py`): helle Kante an der Spitze, darunter ein paar Strähnen, zum Griff hin nichts.

**Schatten unter den Füßen** (`assets/effects/shade.tres`): ein runder, ganz weicher Fleck, gut einen Block breit, in der Mitte 45 % dunkler. Er ersetzt den Schatten der Sonne nicht, er füllt die Lücke unter den Schuhen:
Ohne ihn stehen alle, die im Schatten oder im Mondlicht sind, wie aufgeklebt da. **Mondschatten** sind halb so dunkel wie die der Sonne (`"moon_shade"`), sonst bleibt darin nur das warme Licht der Lampen übrig, und der Boden wird fleckig braun.

## Häuser

`haeuser.py` baut sie aus den Bauteilen in `zimmerei.py`, `hausblatt.py` malt das eine Bild, das alle teilen (256 Bildpunkte je Block wie die Blöcke).
**Rand:** Jedes Feld darin und jedes Stück auf dem Blatt einer Figur malt 12 Bildpunkte über seine Kante hinaus weiter (`RAND`), Farbe und Färbewert. Die Karte zeigt die Bilder bis zu
16-mal verkleinert, dabei mischen sich Nachbarn ein: Mit weniger Rand standen helle Striche in jeder Dachnaht und auf den Mützen.
Ansehen im Spiel: `tools/schauen.sh <name> tools/schau/haeuser.gd` (einzeln, als Dorf in beiden Volksfarben, Suche nach offenen Stellen).

**Erkennen in dieser Reihenfolge:** schwarzer Umriss (jedes Haus hat eine eigene Dachform und etwas, das über den First ragt), ein Zeichen für die Aufgabe,
Volksfarbe. Alle drei müssen aus der Karte lesbar sein, dort ist ein Haus nur 80 Bildpunkte breit und man sieht vor allem das Dach.

| Haus | Umriss | Zeichen |
|---|---|---|
| Hütte | rund, Strohhaube mit Tuchkranz | Türvorhang zwischen gekreuzten Stämmen |
| Lager | Walmdach, Banner auf dem First | Kornähre, dazu Säcke, Fässer, Kisten auf allen Seiten |
| Werkbank | halber Stamm auf Böcken | steckendes Beil |
| Schmiede | Giebel, eckiger Kamin | Hammer auf dem First, Amboss auf dem Vordach |
| Denkerhütte | spitzer Kegel aus Häuten, Hörner mit dunklen, nach außen gebogenen Spitzen (sonst sind sie eine Mondsichel) | Stern aus Tuch, Spiralstein |
| Kaserne | steiles Bretterdach, gekreuzte Giebel, Mast | Schilde auf dem Dach, drei Krallenhiebe, Pfahlreihe |
| Schmelze | runder Lehmofen mit Schlot | glühendes Maul, gestreiftes Sonnendach |
| Rennofen | hoher Schacht mit Leiter und Kran | Banner mit Flamme |
| Kristallschrein | vier gebogene Pfeiler | großer Kristall |
| Runentisch | runde Platte, vier Ecksteine | leuchtender Zeichenring, Buch |
| Pulvermühle | schmaler Giebel, großes Rad | ein großer gezackter Knall auf dem Vordach, orange mit hellem Rand (ein Fass daneben verschwimmt in der Karte zu einem hellen Fleck) |
| Wachturm | schlanker Steinsockel, breiter Holzkorb, spitzes Dach mit Wimpel | wachsames Auge auf dem Tuch über der Brüstung, dahinter ein Bogenschütze |
| Tor | zwei Pfeiler mit spitzen Hauben, dazwischen ein Dach aus Tuch. Geschlossen ist es dicht: Die Flügel laufen hinter die Pfeiler und schlagen oben am Balken an. In der Mitte eine dunkle Fuge, auf dem rechten Flügel eine Deckleiste, die Bänder enden davor: So liest man zwei Flügel | Torbogen aus Keilsteinen (kein Schlüssel: Weiß auf Rot wäre er ein Stadtwappen) |
| Steinhaus | Bruchstein, darüber vorstehendes Fachwerk, langes Schieferdach mit Zwerchgiebel, zwei ungleiche Kamine | Federbett mit Herz im Giebelfenster, Wäscheleine |
| Burg | dicker runder Turm mit Zinnen und einem hohen Türmchen, davor ein Torbau zwischen zwei spitzen Ecktürmen | Ritterhelm von der Seite (von vorn wird er im Kleinen ein Totenkopf) |
| Markt | zwei gestreifte Sonnendächer, verschieden hoch | mannshohe Waage, Stein gegen Holz wie beim Tausch |
| Schreibstube | Zeltdach, darauf ein Tintenfass mit riesiger Feder | aufgeschlagenes Buch auf dem Dachtuch, Schreibpult hinter dem Bogenfenster |
| Kanonenturm | gedrungener runder Turm mit Bretterbrüstung | Bronzerohr, fliegende Kugel auf dem Tuch |
| Großes Portal | zwei Hörner aus Fels, oben offen | Lichtwirbel im Ring, leuchtende Kristalle, je drei Zeichen auf den Hörnern (aus: alles grau) |
| Altes Portal (Fund) | ein hohes Horn neigt sich über eine Lücke, daneben ein abgebrochener Stumpf | dieselben Zeichen wie am Großen Portal, aber dunkel; Moos und Ranken; darunter das Zelt der Wachen |
| Verlassenes Lager | halb eingesunkenes Zelt, Dreibein mit Kessel | Truhe mit Eisenbändern. Es gehört niemandem, darum trägt es keine Volksfarbe |

**Volksfarbe** tragen nur Stoffe (Material `cloth`, hell und neutral gemalt): Banner, Planen, Vorhänge, Kragen. Sie liegt oben, 10 bis 20 % der Fläche in der Karte.
Das Zeichen darauf ist cremeweiß und besteht aus höchstens neun großen Vielecken, von weitem bleibt sonst nur ein zerknitterter Fleck.
Es gehört auf ein Tuch, das sich steil nach vorn neigt oder senkrecht hängt. Auf den Seiten des Dachs steht es in der Karte schräg und wird unleserlich.
Auf welligem Tuch liegt es 3,5 bis 6 Hundertstel Block über dem Stoff, sonst sticht eine Falte hindurch.
Holz, Stein und Stroh haben in jedem Volk dieselbe Farbe. Eisenbänder bekommen einen warmen Ton, blaugrau hält man sie für Volksfarbe.

**Zeichen erfinden, nicht abschreiben:** keine echten Runen (viele sind politisch besetzt), kein Stern mit Halbmond (auch nicht auf zwei Flächen nebeneinander), kein Sechseckstern, keine geteilte Raute, keine Sonne mit Strahlen
(weiß auf Blau oder Rot steht sie auf Fahnen von Staaten und Parteien), nichts aus Wappen oder von Marken. Auf Stein stehen leuchtende Kerben aus geraden Strichen, darunter ein dunkler Rand.
**Leuchtendes** (Material `glow`) nimmt seine Farbe nur aus dem Bild, eingefärbte Ecken wirken dort nicht. Einen anderen Ton sucht man im Feld: `kristall` reicht von fast weißem Türkis bis Nachtblau, `gluteisen` von Gelb bis Rot.

**Ruine** (`old_portal`): Sie nimmt Linien, Steine, Zeichen und die Plätze der Kristalle vom heilen Bau (`great_portal`), sonst erkennt ihn niemand wieder. Tot heißt: Kerben ohne das leuchtende Stück, Kristalle im
Feld `eisen` statt `kristall` (Ecken 0,60 / 0,94 / 1,0), abgeschlagen mit heller, schiefer Bruchfläche (regelmäßig sieht sie aus wie eine Blüte). Auch Brüche im Stein sind heller und wärmer als die Außenhaut.
Moos ist das Feld `fell` mal Grün (`MOOS`, drei Töne). Es liegt nur auf dem, was nach oben zeigt, und dort, wo Stein in den Boden geht: Einzelne Polster daneben sind bloß dunkle Flecken. Laub bleibt dunkler als Moos, sonst
leuchtet es nachts. **Rauch** steigt durch eine Lücke im Umriss, nie vor dem Teil, an dem man das Bauwerk erkennt: Aus 60 Blöcken ist die Säule breiter als ein Horn. Darum steht der alte Ring andersherum als der neue.

**Gebaut wie von Hand:** Balken leicht krumm und verschieden dick, Bretter und Schindeln ungleich breit, nichts gespiegelt. Zuerst drei bis fünf große Formen,
dann Dachlagen und Balken, Kleinkram nur an zwei, drei Stellen in Augenhöhe. Jede Seite hat etwas zu zeigen, auch die Rückwand.

**Licht im Modell:** Die Farben der Ecken tragen den Schatten (unter dem Dach, in den Winkeln und am Boden dunkler und kühler) und warmen Schein vor Feuer.
Leuchtendes (`glow`) bleibt klein: ein Feuer, ein Kristall. Es zeigt sein Bild doppelt so hell wie der Rest, deshalb ist es im Blatt dunkel gemalt.
Waren in dunklen Ecken bekommen weniger Schatten (`licht`), sonst erkennt man sie aus Augenhöhe nicht. Ebenso Leisten und Grate auf dem Dach: Ihre
schmalen Seiten sind aus der Karte dünner als ein Bildpunkt, fast schwarz werden daraus gestrichelte Linien.
Die vier Häuser ohne Feuer (Hütte, Lager, Kaserne, Pulvermühle) haben eine Laterne (`laterne()`, 0,22 × 0,32 Blöcke, dunkles Eisen). Ihre Scheiben sind unten bernsteinfarben und
oben rot: Hellgelb fällt am Tag auf. Sie hängt an einem Strick vor dunklem Grund und in der Karte unter dem Zeichen des Hauses, nie davor; bei der Mühle hoch am Giebel, weit weg vom Pulver.

**Baustelle:** Das Haus wächst von unten, die Schnittkante ist rau und innen aus rohem Holz, vier Stangen mit Laufbrett zeigen, dass noch gebaut wird (`geruest`, eigener Knoten `site`).
Kleine Dinge erscheinen im Ganzen, sobald die Wand so hoch ist: Ihre Höhe steht im Alphawert der Eckenfarbe. Ein Ding ist, was `stellen()` zusammen bewegt (Plane mit Stangen, Korb am Kran)
oder `heften()` verbindet (Zeichen auf Tuch, Balken mit Stirnseiten). Sonst schweben Zeichen, Kappen oder Fahnenzipfel in der Luft. Große Teile zum Drehen: `ganz=False`, sie wachsen mit.

**Rauch** (`rauch.py`, `"smoke"` in `data/buildings.json`): wenige gemalte Ballen mit heller und dunkler Seite. Hütte und Schmiede rauchen immer, Öfen nur bei der Arbeit.

**Maße:** vorn ist +z. Unter 1,9 Blöcken ragt nichts über die Grundfläche, darüber höchstens 0,35. Höchstens etwa 3900 Dreiecke und drei Materialien (`haus`, `cloth`, `glow`).

| Material | Mittlere Farbe | Merkmal |
|---|---|---|
| Stroh | `#a87f3f` | flache Halmbündel, unten Zotteln, höchstens drei Lagen |
| Schindeln, Schiefer | `#87573a`, `#495266` | jede einzeln und schief, in den Fugen dunkle Dachhaut |
| Balken, Bretter, Stangen | `#966d4a`, `#b0865e`, `#ba9164` | lange Risse und Äste, nur wenige Beilspuren |
| Bruchstein | `#87817e` | wie der Block Bruchstein, an den Ecken große Quader |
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
  jeder Fleck größer als eine Schindelfuge ist ein Fehler. Der Lauf gehört zu jedem neuen Haus: Auch Flächen, die verkehrt herum liegen, sieht man sonst nicht
  (die Kerben am Großen Portal fehlten im Spiel ganz, die Kapuze des Wächters von hinten).

## Völker

Alle Völker benutzen dieselben Leute und Häuser. Was ein Gegner-Volk unterscheidet, steckt obendrauf: `voelker.py` baut die Teile der Leute, `voelkerhaeuser.py` die für Lager, Hütte, Kaserne und Burg
und die Fahnenzeichen. Wer was trägt, steht in `data/ai.json`. **Jedes Volk hat eine Grundform**, dieselbe an Leuten, Häusern und Zeichen. Erst sie, dann der Stoff, zuletzt die Farbe:

| Volk | Form | Leute | Häuser | Zeichen |
|---|---|---|---|---|
| Eberleute | ein U | Ein Eberfell liegt als dicke Rolle um Schultern und Rücken, seine Zotten hängen senkrecht, vorn ist es offen. Zwei Hauer steigen neben dem Kopf daraus auf, über den Rücken läuft ein Borstenkamm. | Zwei Hauer, größer als ein Mann, wachsen aus dem Dach. Auf dem First Borsten und Fell. | Eberkopf von vorn, hell auf Rot |
| Falkenleute | ein V | Zwei Schwingen aus langen Federn stehen hinter den Schultern, die innersten ragen über den Kopf. | Hohe Stangen mit langen Wimpeln, an den Giebeln dieselben Schwingen. | Falkenkopf von der Seite, dunkel auf Gelb |
| Köhlerleute | ein A | Haube mit First, ihr Dach glüht, die Seiten sind rußiges Leder, darunter ein enger dicker Lederkragen und ein Umhang, der unten weit ausschwingt wie ein Zelt. Alle Säume glühen. | Verkohlte Stämme lehnen aneinander und kreuzen sich oben. Daneben qualmt ein Meiler. | Meiler dunkel, die Flamme hell, auf Orange |

- **Zuerst der schwarze Schatten.** `BLICKE="schatten"` zeigt Leute und Dörfer der drei Völker schwarz auf hell, so groß wie im Spiel und in der Karte. Wer dort eines nicht sofort benennt, braucht größere Formen, keine Einzelheiten.
- **Feinde tragen warm, wir Blau.** Eberleute Rot, Falkenleute Gelb, Köhlerleute Glut-Orange, und zwar an denselben Stellen wie bei uns das Blau: Ärmel, Band am Helm, Rock. Die Köhlerleute waren zuerst kohlschwarz, da hielt man sie für unsere Ritter.
- Am Rumpf, nicht am Kopf: Gesicht, Helm, Hut und Waffe bleiben frei, daran erkennt man Rang und Waffe. Nur die Haube sitzt am Kopf. Wer dort schon etwas trägt, bekommt sie nicht: nie eine Kopfbedeckung über einer anderen.
- **Nichts liegt breit auf den Schultern.** Ein Kragen endet, wo die Arme anfangen. Darüber hinaus steht er ab wie der Hut eines Pilzes und verdeckt die Ärmel, und von oben ist die Volksfarbe weg. Ein Umhang bleibt bis unter die Hände zwischen den Armen und wird erst dort weit.
- **Fell ist kein Bart.** Rund um den Hals geschlossen sah das Eberfell von vorn aus wie ein zweiter brauner Vollbart. Darum öffnet es sich vorn, zwischen Kinn und Fell liegt immer Volksfarbe oder Hemd. Es ist mittleres Braun, weniger rot als jeder Bart, mit hellen Spitzen und hellem Saum (`KEILER`). Fast weiß war es auch schon: Da las man es als Schafwolle, und es überstrahlte das Rot. Vorn endet es auf den Schultern.
- **Fell ist kein Flügel.** Flach, vom Rückgrat nach außen gefächert und unten spitz zusammenlaufend las man es von hinten als zwei Schwingen, und die gehören den Falkenleuten. Hinten ist es darum eine volle Rolle mit waagerechtem, zottigem Saum. Prüfstein: die drei Völker von hinten nebeneinander, 60 Bildpunkte hoch.
- Mehrere Fassungen je Volk, nach dem, was die Einheit sonst trägt: schwer für Nahkämpfer und Anführer, schmal für Schützen (Köcher, Raketen und Bogen liegen darüber) und Ritter (Schulterplatten stoßen beim Gehen durch das schwere), klein auf den Röcken der Pulverzeit.
- Danach jede Einheit jedes Volks einmal von hinten und von oben ansehen: `VOLK=boar ATELIER="leader gatherer …" tools/schauen.sh <name> tools/schau/figuren.gd 900`.
- Der Anführer trägt dasselbe eine Nummer größer und dichter.
- Handfest wie Kleidung und Bau: Fell, Horn, Leder, Seil, Ruß. Volksfarbe auch hier nur auf Stoff.
- An einem Haus ragt unter 1,9 Blöcken nichts hinaus, dort arbeiten Leute. Ausnahme ist der Meiler in der freien Ecke neben dem Lager.
- Je Teil ein Netz, dazu eins am Kopf, wenn dort etwas sitzt. Leute: 200 bis 1450 Dreiecke, ein Bild je Volk, sein Alpha sagt wie bei den Figuren, was gefärbt wird. Häuser: 1300 bis 4100 Dreiecke, das Bild der Häuser, höchstens drei Materialien.
- **Häufige Fehler:** gleich hohe Spitzen in einer Reihe (Krone oder Zaun, also zur Mitte hin höher und jede anders) · Federn mit runden Enden und Lücken bis zum Fuß (eine gestreifte Hand) oder alle gleich lang (das Rad eines Truthahns; eine Schwinge ist innen am längsten, spitz, unten überdeckt, davor liegt Deckgefieder) ·
  Hauer ohne dunkle Spitze, die nach außen kippt (Banane), oder aus dem Feld `putz` (ein geschälter Ast; Elfenbein ist das weiße `tuch` mit Falten der Länge nach) · Borsten senkrecht und breit (ein Zaun; sie sind schmal, unten fast schwarz und nach hinten gekämmt) oder als Reihe großer Dreiecke (ein Fächer aus Blättern; viele feine, ungleich lang) · Kohle in Schwarz (nachts und als Fläche ohne Form, also dunkles Violettgrau mit heller Asche oben) · Meiler mit glattem Hals (ein Krug) oder ohne Stangen darüber (im Umriss ein runder Haufen) · Umhang aus gewölbten Streifen mit einer Fuge dazwischen (eine Daunenjacke; Lederstreifen liegen wie Schuppen übereinander, jede Kante genäht) oder überall Asche (Stein; sie liegt nur oben auf) · Umhang ohne Futter (wer besiegt am Boden liegt, zeigt die Unterseite: schwarz wird sie eine Platte, also innen helles, rohes Leder) · Kragen über dem Halstuch der Figur (beim Vorbeugen sticht nur dessen Vorderkante heraus, ein loses Rechteck; unter dem Kinn liegt der Kragen tiefer als das Tuch) ·
  helles Zeichen auf Gelb (nicht zu lesen, dort ist es dunkel) · Vielecke verkehrt herum gezeichnet, dann fehlen sie auf einer Seite.

**Die Farbe einer Ecke ist Licht, kein Bildwert:** Das Spiel nimmt sie mit dem Bild mal. 0,2 sieht halb so hell aus, 0,05 ein Viertel, über 1 wird abgeschnitten. Verkohltes Holz ist darum 0,15 und nicht 0,4,
und Helles (Asche, Elfenbein) braucht ein helles Feld darunter.

Ansehen: `voelker.py --probe boar`, danach im Spiel mit `tools/schauen.sh <name> tools/schau/voelker.gd 1500`.

## Pflanzen

`pflanzen.py` baut Gras, Blumen, Farn, Pilze, Schilf und Steinchen, dazu den Wildwuchs (Busch, dürrer Busch, Findling mit Moos oder Schnee, morscher Stumpf), als kleine Modelle
(`assets/blocks/<name>.glb`) mit einem gemeinsamen Bild (`plants.png`, 1024 Punkte, Felder mit 12 Punkten Rand). Jede Pflanze steht im Umkreis 0,44 um die Mitte ihrer Zelle, ist niedriger als 0,95 und
hat höchstens 44 Dreiecke (Schilf 60, Gras 28, Findling 130, Stumpf 160, dürrer Busch 170, Busch 260), das prüft das Skript.

- **Halme und Blätter sind gebogene, spitze Flächen**, die von der Mitte nach außen fallen. Nie zwei gekreuzte Bilder, nie durchsichtige Löcher im Bild: Der Umriss ist gebaut, die Feinheit gemalt.
  Nur das Laub der Kronen ist ausgeschnitten (siehe „Baumkronen“).
- **Wildwuchs** füllt die Lücke zwischen Grasbüschel und Baum und ist höchstens hüfthoch: Man geht hindurch, darum ragt nichts über die Zelle. Er hat echte Flächen, das Licht macht der Shader. Gemalt ist nur: Fuß
  dunkel und kühl, oben hell und warm, darunter ein weicher Schatten, sonst schwebt er. Fels, Rinde und Laub sind Ausschnitte aus den Block-Bildern daneben.
  Moos liegt als eine Decke auf dem Stein, von oben nach außen abgewickelt (`haut()`), und das Licht läuft weich darüber. Je Fläche einzeln gemalt zerfällt es von nah in Dreiecke. Es besteht aus denselben Polstern
  wie auf dem Waldboden (`moss_lump`), jedes hell zur Mitte und dunkel nach außen. Lauter gleiche Ovale mit dunklem Rand sind Schuppen.
  Merkmale: Findling mit schiefer Moosmütze in runden Lappen, Stumpf hohl und schief abgebrochen mit drei orangen Porlingen, Busch aus drei ungleichen Ballen, dürrer Busch aus krummen Ruten,
  daran wenige spitze Blätter, unten welk und oben noch grünlich. Jedes sitzt mit dem Fuß am Zweig, sonst schweben Schnipsel.
- **Gras steht in Nestern**: wenige Beete, darin dicht, dazwischen kurze Wiese. Überall gleich verstreut sieht es aus wie ausgesät.
- Beleuchtet wird jede Pflanze wie der Boden darunter (Normale nach oben) und sie dreht sich zufällig. Licht ist darum so gemalt, dass es aus jeder Richtung stimmt: Fuß dunkel und kühl, Spitze hell und warm,
  eine Hälfte des Blatts dunkler. Eine Blüte liest man als Schale, weil ihre Mitte dunkel ist und zwei ihrer Blätter tiefer liegen. Auch die Margerite ist eine flache Schale: Eine Scheibe ist von der Seite nur ein Strich. Ihr Stiel sind zwei gekreuzte Streifen: Ein einzelner verschwindet von der Seite, und rote Fetzen schweben im Gras.
- **Merkmale:** Mohn vier runde Blätter um eine dunkle Mitte, Glockenblume hängt am Bogen und hat drei helle Zipfel, Margerite gelber Knopf, Farn Wedel aus kleinen Wedeln, Steinpilz dicker Stiel unter braunem Hut
  (nie rot mit Punkten), Schilf mit samtigen Kolben, dürres Gras struppig und strohfarben.
- Halme verschieden weit um ihre Achse drehen, sonst sind von einer Seite alle dünn wie ein Strich.
- Vorschlag für den Shader (Drehung, Wind, Verschwinden ab 48 Blöcken, kein Schatten): `tools/bau/welt/neu/plants.gdshader`.

## Fackel

`fackel.py` baut das Modell aus den Bauteilen und dem Bild der Häuser, `assets/blocks/flame.gdshader` malt und bewegt die Flamme, `torch()` in `ausruestung.py` malt das Bild
fürs Inventar. Modell, Hand und Bild zeigen dieselben Teile in denselben Farben.

Man erkennt sie in dieser Reihenfolge: die Flamme (ein gutes Drittel der Höhe), das Bündel in Pech zwischen drei Zinken, der krumme Ast mit Rinde und Stummel, drei Steine am Fuß.
Ihr Merkmal ist der oben gespaltene Ast: Er hält das Feuer wie eine Hand. Ein gerader Stab mit gelber Spitze gehört anderen Spielen.
- **Flamme:** ein großer Tropfen mit schiefer Spitze, daneben zwei kleine, ungleich hoch. Undurchsichtig, fünf Farben mit klaren Grenzen von `#d8481c` bis `#fff6cf`: Der Shader nimmt sie aus Höhe
  und Blickwinkel, darum ist jede Flamme von allen Seiten außen rot und innen hell. Nur die Spitzen schwingen, jede Fackel in ihrem eigenen Takt.
- Gleich hohe Spitzen sehen aus wie eine Krone, zwei wie eine Tulpe.
- Direkt unter der Flamme muss es dunkel sein (Pech). Vor hellem Holz und Seil verliert sie ihren unteren Rand.
- Seil um etwas herum: Das Seilfeld läuft um den Ring (`rund="u"`), jede Windung ist ein eigener Ring. Längs aufgelegt sieht es aus wie zerknülltes Papier.
- Die Steine lehnen am Ast und fallen nach außen ab. Senkrecht daneben sehen sie aus wie Becher.

## Laterne

`laterne.py` baut das Modell (`assets/blocks/lantern.glb`, höchstens 300 Dreiecke) aus Bauteilen und Bild der Häuser, `lantern()` in `ausruestung.py` malt das Bild fürs Inventar.
Man erkennt sie am spitzen Blechdach mit Ring über vier leuchtenden Scheiben, 0,42 breit und 0,72 hoch: neben der Fackel gedrungen, eckig und ruhig statt flackernd.
- Die Kerze ist auf jede Scheibe gemalt. So sieht man sie von allen Seiten, ohne dass Glas durchsichtig sein muss.
- **Glut:** rund um die Flamme Honiggelb, zum Rand hin Bernstein und Orange, nur Kerze und Flamme blasser. Ist die Scheibe selbst schon hellgelb, verschwindet die Kerze und es bleibt eine Glühbirne.
- Scheiben und Kerze sind die Fläche `glow`: Sie leuchten mit der Farbe des Bilds, die Eckfarbe färbt sie nicht. Alles andere ist dunkles Eisen, damit das Licht der hellste Punkt bleibt.

## Himmel

`himmel.py` malt das Wolkenbild und den Mond, `assets/sky/sky.gdshader` beleuchtet die Wolken. Ansehen im Spiel: `tools/schauen.sh <name> tools/schau/tageszeit.gd`,
dazu immer einmal steil nach oben und einmal flach zum Horizont.

**Wolken:** neun dicke Haufenwolken in drei Größen, ungleich verteilt mit großen Lücken, auf rund einem Viertel des Himmels. Oben runde Köpfe mit klarem Rand, unten ein flacher,
weicher Boden. Die helle Seite zeigt immer zur Sonne, der Boden ist dunkler und kühler, vor der Sonne tragen sie einen hellen Saum.
Darum hat das Bild keine Farben: Rot ist der Abstand zum Umriss (0,5 = Rand, dort fein abgestuft, sonst wird die Kante zackig), Grün und Blau sind die Neigung der gemalten Fläche.
Fest gemaltes Licht stünde auf einer Seite des Himmels auf dem Kopf. Die Farben stehen in `data/daylight.json` (`cloud`, `cloud_shade`).
- Eine Wolke ist gebaut aus ein bis drei großen Bällen, Köpfen in ungleichen Größen um ihren Rand und runden Tupfern darüber. Eckige Tupfer sehen aus wie zerrissenes Papier,
  viele kleine am Boden wie Schuppen, gleichmäßig verteilte Wolken wie Popcorn.
- Einige Wolken liegen über dem Bildrand, sonst läuft eine leere Gasse über den ganzen Himmel. Zwischen zweien bleiben mindestens 40 Bildpunkte frei, sonst entsteht ein grauer Saum.
- Jede Form (letzte Zahl in `WOLKEN`) zuerst aus allen vier Richtungen ansehen. Von zehn taugen zwei: Eckige sehen aus wie Zuckerstücke, zerklüftete wie Bimsstein.
- Was vor einer Wolke im Dunst verschwindet, nimmt deren Farbe an, nicht die des blauen Himmels daneben (`haze`).
- Die Wölbung (`up + 0.5` im Shader) hält sie auch am Horizont als Wolken. Je flacher die Decke gespannt ist, desto mehr werden sie dort zu Strichen.

**Mond:** Scheibe `#faf4e3`, warm gegen das Blau der Nacht, Licht von links oben, rechts unten `#c6c7d3`. Die kühlen grauen Flecken liegen als Bogen nur links, rechts unten bleibt es leer:
Flecken auf beiden Seiten und unten liest jeder sofort als Gesicht. Keine Ringe um die Krater, klein sehen sie aus wie Augen.

**Sonne:** kein gelber Kreis. Ein Kern, der in der Mitte weiß ist, ein weicher Rand, dicht darum Gleißen, dann ein Schein, der den Himmel färbt und weit draußen von selbst
aufhört. Mittags klein, hell und fast weiß (`#e8f3ff`), morgens cremefarben, abends groß und orange (`#ff9d60`). Vor Blau nie Pfirsich: Das mischt sich zu schmutzigem Grau.
Wolken im Schein nehmen seine Farbe an, dicht vor der Sonne glüht nur ihr Rand. Zahlen: `sun_core`, `glow`, `glow_strength`, `glow_size`.
Der Mond hat nur einen zarten, kühlen Hof. **Sterne:** wenige helle, viele schwache, ohne Reihen, nie vor einer Wolke.

**Nacht in der Karte:** Eine gleichmäßig aufgehellte Wiese sieht aus wie Eis, graublau wie Schnee. Mondnacht wird daraus durch drei Farben: Schatten sattes Tiefblau (`#041525`),
Gras im Mondlicht blaugrün (`#264d5e`, das Grün gerade noch zu ahnen), Lichtflecken golden, nie orange, sonst liegt dort Sand. Die Dämmerung ist schieferblau. Leute und Häuser
bekommen das Blau nicht ab, nur so stehen sie hell davor. Das Dunkelste und Blauste ist der See (`#16325b`, hell nur die Wellen). Schnee liegt silberblau daneben
(`#7595cf`), Sand grau mit einem Hauch Wärme (`#7b7e81`): So blau wie die Wiese sähen beide aus wie Wasser, und blaugrau wie früher läse man Sand als Schnee. In der Dämmerung bringt
schon die Sonne die Wärme mit: Noch mehr davon, und der Sand glüht orange. Dasselbe gilt aus Augenhöhe:
Was hell und warm ist (Sand, Lehm, Putz), behält nachts seine Farbe, alles andere wird grauer. Leute verlieren nur 0,2 statt 0,55 ihrer Farbe (`figure.gdshader`): Haut und Volksfarbe muss man auch im Mondlicht erkennen. Zahlen: `map_ground` (je dunkler, desto mehr heben sie sich ab), `map_night` (macht alles zusammen wieder hell).

## Bedienteile

`oberflaeche.py` malt Rahmen, Knöpfe, Felder, Zeichen, Banner und Zierseil nach `assets/ui/`. Holz, Seil und Tuch sind dieselben wie an den Häusern, das Licht kommt auch hier von links oben.
Es sind Werkzeuge, keine Deko: Die Mitte bleibt ruhig, der Text darauf hat mindestens 4,5 : 1 (prüft das Skript bei jedem Lauf).

| Teil | Farbe | Merkmal |
|---|---|---|
| Rundholz (Rahmen, Rollbalken) | `#7f5434` | deutlich dunkler als alles, was man drücken kann. Äste und Risse nur in den Ecken, dort drei Windungen Seil |
| Brett (Knopf) | `#b48953`, Kante `#7f4f2d` | Fase mit scharf geknickten, ungleich gekappten Ecken, zwei Risse von den Enden her, unten sieht man die Dicke |
| Tuch (Fensterkopf, gewählt, Banner) | `#2f57a2`, Saum `#f4ead6` | heller Saum, Falten nur an den Enden, vom breiten Fuß am Saum zur Spitze |
| Hauptknopf (`board_chosen`) | `#396ac0`, oben heller, Saum `#fff3da` | dasselbe Brett, blau gestrichen: heller als das Tuch, der Saum fast drei Punkte breit. So liegt er auch im Graubild vor den hellen Brettern. Schrift `#fffaf0` |
| Feld, Rinne | `#1c140e`, Rand `#8f6a49` | vertieft: Schatten fällt von links oben hinein, rechts unten eine helle Lippe |
| Wand (`frame_ground`, der Grund aller Fenster) | `#241a13` bis `#32251c` | zwölf breite, stehende Bretter mit langer, ruhiger Maserung: Quer liegende hätten ihre Fugen mitten in den Textzeilen. Zu den Rändern hin macht sie der Rahmen (`frame`) dunkler. Das Bild (1152 × 672 Punkte) ist größer als jedes Fenster, also wiederholt sich nichts, und halb so fein wie der Rest: Es ist nur Grund |
| Umrisse | Holz `#1b100b`, Tuch `#0f1730`, Seil `#2a180d` | ein Punkt breit, nie Schwarz |

- **Dreifach gemalt:** Ein Punkt der Grundgröße 1280 × 720 sind drei Bildpunkte. Was schmaler ist als ein Punkt, sieht man nur auf großen Bildschirmen, also darf nichts Wichtiges darin stecken.
- **Gestreckt:** Zwischen den festen Rändern (`TEILE`) macht `strecken()` einen weichen Übergang. Risse, Äste und Falten bleiben ganz in den Ecken, sonst läuft an der Grenze ein Schmierstreifen über den Knopf.
- **Zustände auch ohne Farbe:** Maus darüber = heller Rand ringsum. Gedrückt = zwei Punkte tiefer, oben ein dunkler Spalt, kaum noch Kante. Gesperrt = flach, ohne helle Kante. Gewählt = Tuch
  mit hellem Saum. Verzaubert = doppelter Rand.
- **Drei Zustände einer Kachel, überall dieselben:** *Geht jetzt* = blauer Rand, drei Punkte breit mit heller Kante, alles in voller Kraft (`field_ready`). *Fertig* = dunkler Grund, grüner Rand,
  Haken, das Bild auf 86 % (`field_done`). *Gesperrt* = Bild in voller Farbe bei 73 % Helligkeit, Rand und Schrift leise, ein einziges Schloss; hängt es schon über der Spalte, trägt die Kachel keins. Fehlen nur Rohstoffe, bleibt der Rand
  blau, und die Zahl im Preis ist orange. Grüne Flächen gibt es nicht: Gegen Ende ist das meiste fertig, dann leuchtete das Falsche.
- **Zeichen** kommen aus dem Studio der Gegenstände (`STIL_BILDER.md`), aber mit doppelt so dickem Umriss: Man sieht sie in 14 bis 36 Punkten. Leute (`people`) sind
  keine neu erfundenen Köpfe, sondern zwei aus den eigenen Bildern der Einheiten ausgeschnitten: vorn ein ganzes, freundliches Gesicht, dahinter im Schatten eine blaue Mütze.
- **Jedes Fenster ist gleich gebaut** (`WindowFrame`): innen ringsum 34 Punkte Rand, oben 56 unter dem Tuch. Reiter immer links im Tuch, Zahlen rechts, ganz rechts das Kreuz: zwei geschälte Zweige, in der Mitte mit
  Seil gebunden wie die Ecken des Rahmens (`close`, 28 Punkte). Unten links die Hilfe mit gezeichneten Tasten. Führt Esc auf eine andere Seite, steht davor ein dunkles
  „Zurück“; schließt es nur, reichen Kreuz und Taste. Unten rechts steht nur, was weiterführt. Fragt ein Fenster nach, hängt die Esc-Taste direkt an der sicheren Antwort: Allein unten links sähe sie aus wie ein dritter Weg.
- **Vier Knöpfe, sonst keine:** Blau (`BlueButton`) die eine Hauptsache einer Seite, helles Holz (`Button`) alles Gewöhnliche, dunkles Holz (`QuietButton`, `#705236`) die Nebensache,
  Rotbraun (`DangerButton`, `#8c3428`) was etwas zerstört. Ein roter Knopf steht 60 Punkte vom nächsten weg (bei Gebäuden „Abreißen“ ganz links unten), die sichere Antwort ist blau. Ein vertieftes Feld ist nie ein Knopf.
- **Große Knöpfe übereinander** (Startseite, Menü) sind reihum drei verschieden gesägte Bretter (`SAEGE`), sonst sitzt jede Kerbe an derselben Stelle. Was hinausführt oder Nebensache ist (Mitwirkende, Beenden), steht nach
  einer Lücke, dunkel und kleiner.
- **Kacheln** (`PictureButton`) stehen da, wo viel zur Wahl steht, **Karten** (`ActionCard`: großes Bild, Satz, Preis, heller Knopf) da, wo es höchstens zwei Dinge gibt. Nie eine kleine Kachel in einem großen, leeren Fenster.
  Reihenfolge überall: was geht, dann wofür etwas fehlt, zuletzt das Gesperrte. Gesperrt = etwas dunkleres Bild, Schloss **auf** dem Bild und ein Wort warum. Je Karte ist ein Knopf hell, sonst keiner. Zwischen Name und sichtbarem Rand bleibt Luft.
- **Karte** (Spielstände): links das Bild, 64 Punkte, daneben leise der Platz und das Zeitalter mit seinem Bild, groß wer es ist, leise der Rest. Rechts die Knöpfe, alle gleich breit, der wichtigste blau und bei jeder Karte an derselben Stelle ganz rechts, daneben nichts Helleres. Nur „Löschen“ ist schmaler, rot und steht für sich.
  Ein leerer Platz ist nur eine Zeile hoch: heller Rand, darin schimmern die Bretter der Wand durch (`field_empty`), eine geschnitzte Figur (`nobody`) und „Leer“. Ein dunkles Feld ohne Inhalt sähe aus wie ein schwarzer Balken.
- **Bildkachel** (Modus, Schwierigkeitsgrad, Klasse): oben das Bild von Rand zu Rand, darunter der Name (17) und leise (14) ein oder zwei kurze Zeilen, alle Kacheln einer Reihe gleich lang. Der ganze Satz
  steht in einem Feld unter der Reihe und gehört zur gewählten. **Gewählt** heißt: Die ganze Kachel ist blaues Tuch mit hellem Saum. Die Bilder der anderen sind nur 7 % dunkler, bis die Maus auf sie zeigt: Man soll sich in jedes verlieben können. Ein Klick wählt nur,
  weiter geht es mit dem blauen Knopf unten rechts, der die Wahl beim Namen nennt. Bei der Klasse stehen dort auch ihre Fähigkeiten: Bild (44), Name, leise der kurze Satz.
- **Fähnchen** (`ribbon`, „Empfohlen“): schmales Tuch auf der oberen Kante der Kachel, beide Enden eingeschnitten, vom Bild verdeckt es nichts. Golden, denn Blau heißt „gewählt“. Höchstens eines je Reihe.
  In Blau mit hellem Saum (`ribbon_blue`: „1 Punkt“, „bereit“) heißt es „geht jetzt“, hängt über die rechte obere Ecke und darf öfter vorkommen.
- **Liegende Kachel** (Forschung, Magie, Klasse): links das Bild, so hoch wie die Kachel ohne Rand, daneben der Name und darunter Preis oder leise ein Satz. Je weniger Spalten, desto größer das Bild.
  Haken und Schloss sitzen auf der Bildecke, sonst fehlt dem Namen der Platz. Auf der Seite „Magie“ ist die Kachel eine Karte: darunter leise ein Satz und klein (30) die Runensteine, die sie bringt. Die Runen leuchten dort immer, auch gesperrt: Man soll auf einen Blick Magie sehen. Die Spalten der vier Seiten haben dasselbe dunkle Feld an derselben Stelle (`field_column`), ihr Rand ist halb so hell wie der einer Karte.
- **Wege zwischen Kacheln:** vier Punkte breit mit dunklem Rand, runde Ecken. Zwischen zwei Spalten sind 38 Punkte frei, jede Voraussetzung hat darin ihre eigene Spur. Die Farbe sagt, wie weit man ist: grün = geschafft
  (im Klassenbaum alles, was von einer gelernten Karte ausgeht), heller Sand (`#c3b7a2`) = geht jetzt, Dunkelbraun (`#6b4e35`) = gesperrt. Zeigt man auf eine Kachel, werden ihre Wege golden, und alles Nötige bekommt einen goldenen Ring.
  Im Klassenbaum steht jede Folge auf der Höhe dessen, was sie braucht. Laufen zwei fremde Karten nebeneinander her, liest man einen Weg, den es nicht gibt.
- **Gold am Rand heißt Ziel:** ein Beschlag aus Goldblech, an den Ecken genagelt (`beschlag()`), sonst nirgends. Das nächste Ziel steht auf einer dunklen Tafel darin (`goal_card`), und um die Kachel, die unten „Als Nächstes“ heißt, liegt er allein (`goal_edge`).
  „Aufsteigen“ ist ein helles Brett darin (`board_goal`), aber nur, wenn der Klick etwas tut. Vorher ist es matt und dunkel wie jeder gesperrte Knopf und nennt, was zuerst kommt („Erst Steinwerkzeug“). Dieser Satz oder der Preis liegt in einem
  dunklen Feld, denn Orange ist auf hellem Holz nicht zu lesen.
- **Die Zeile unten** (`ExplainRow`, 72 hoch) erklärt auf allen vier Seiten, worauf man zeigt: Bild (54), groß der Name, dahinter in Gold, Grün oder Orange, was gerade gilt, darunter der Satz. Nie leer: Zeigt man
  auf nichts, steht dort das Nächste, was geht.
- **Zeile in den Einstellungen:** links der Name (17), direkt darunter leise und klein (14), was es bewirkt, daneben die Knöpfe, zusammen bis zum rechten Rand der Spalte. Nie die Erklärung rechts hinter die Knöpfe: Dazwischen klafft ein Loch.
  Das Gewählte ist blau und das Hellste der Reihe, alles andere dunkles Holz.
- **Erste Seite:** Schriftzug, Zierseil und Knöpfe sind genau gleich breit (440 Punkte), sonst wirkt die Spalte schief.
- **Häufige Fehler:** weiche Flecken auf dem Tuch (sieht aus wie Tarnmuster, lange ruhige Bahnen nehmen) · Schatten auf Blau mit der Farbtreppe für Holz (leuchtet, `ton()` rechnet Blau anders) ·
  Strähnen eines Seilendes aus einem einzigen Punkt (wird ein Fischschwanz) · Grate im Herz (wird ein Edelstein).

**Gemalte Plätze** (`werkbank.py`): Wo man Dinge hinlegt, liegt ein ganzes Bild, kein Raster aus Kästchen. Es zeigt den Ort, an dem man steht. Die Felder darüber haben keinen eigenen Rahmen, nur einen hellen Ring unter der Maus.

| Teil | Farbe | Merkmal |
|---|---|---|
| Werkbank-Platte (`bench`, unterwegs `bench_small`) | Holz `#a1744a`, Kante `#5d3a22` | drei Bohlen, genagelt. Mulden, mit dem Hohleisen ausgestochen: links oben Schatten, rechts unten Licht, jede anders rund. Unterwegs vier, in den übrigen fünf sitzt bündig ein Stopfen aus Hirnholz mit Jahresringen und einem Trockenriss. Kreis und Kreuz läse man als „hier hineinlegen“. Darüber liegt nichts, sonst zählt man die Mulden falsch |
| Darauf | Tuch `#2f57a2`, Eisen `#6d7787`, Späne `#e6c48e` | Das Ergebnis liegt auf einem blauen Tuch mit hellem Saum. Ist es leer, sieht man den gestickten Umriss einer Spitzhacke (`cloth_mark`): Eine leere blaue Fläche mit hellem Rand hielte man für einen Knopf. Der Hammer daneben zeigt, was hier geschieht (statt eines Pfeils). Wenige Späne, nur am Rand |
| Schiefertafel | `#2a303a`, Leiste `#b98d5a` | hier steht alles in Worten: Name, Zutaten, Grund. Wischspuren ganz leise, die Schrift hat Vorrang |
| Nische (`niche`) | Bretter `#3a2a20` | dunkel, damit die Figur davor leuchtet. Sie steht auf einer Baumscheibe |
| Bühne der Klassen (`stage`, darüber `stage_light`) | Bretter `#33241b`, Licht je Klasse | dieselben Bretter und dieselbe Baumscheibe, größer und mit Dielen. Von hinten kommt Licht in der Farbe der Klasse: Es liegt auf den Brettern, am Boden und als Kante auf der Figur. So kennt man die fünf schon an der Farbe. Jede hat eine eigene Haltung und zeigt mit einer Hand, was sie kann: Waffe, Werkzeug oder ihre Fähigkeit. Das Gesicht bleibt frei, und bei zweien, die ähnlich dastehen, ist eine gedreht. Vor der erhobenen Faust hängt ein kleines, kühles Fülllicht: Ihre Unterseite ist dunkel gemalt, sonst hätte die Figur zwei verschiedene Hände |
| Runenplatte (`rune_slab`) | Stein `#86817f`, Zeichen `#3fdbe6` | graue Platte mit abgeschlagenem Rand, warm genug, dass sie neben dem Holz nicht lila wirkt. Schale im Ring aus vierzehn eigenen Zeichen, sie leuchten nur schwach; eines weist zum Feld mit dem Namen |
| Zieltafel (`goal_card`) | Bretter `#3a2a20`, Beschlag golden | dieselbe Nische mit Baumscheibe, darauf steht das Bild der Sache wie eine Trophäe. Rechts daneben ruhiges, dunkles Holz für die Schrift |
| Regalbrett (`shelf`) | oben `#b58550`, vorn `#77502c` | die Bilder stehen auf der hellen Oberkante, nie davor. Jedes zweite Brett gespiegelt, sonst zählt man Äste und Nägel |
| Noch nicht erreicht (`carved.gdshader`) | `#2b1f16` bis `#a88661`, Kante `#b38f66` | dasselbe Bild wie aus dunklem Holz geschnitzt, nur hell und dunkel, ringsum eine helle Schnittkante: Der Umriss hat mindestens 3 : 1 gegen die Wand. Nicht das ganze Bild aufhellen, sonst fällt das Erreichte daneben nicht mehr auf. So ist das Regal auch am Anfang voll, und jede Farbe darauf ist ein Erfolg |
| Fortschritt eines Ziels, auch der Balken für alle im Kopf (`groove_gold`) | `#46320f`, Rand `#b98a34` | eine Rinne wie die anderen, aber schon leer golden: Ein schwarzer Schlitz sähe kaputt aus. Darauf die Zahl („0 von 10“) |
| Stein des Kristallschreins (`shrine_slab`) | Stein `#86817f`, links `#3fdbe6`, rechts `#a06cf5` | dieselbe Platte wie am Runentisch, mit zwei Schalen im Kerbenring. Das Licht läuft durch eine breite Rinne von der einen in die andere und wird dabei violett: ein Pfeil, den es dort wirklich gibt. Unter jeder Schale ein dunkles Schriftfeld, darunter ihr Knopf, genauso breit. Der rechte rechnet vor, was herauskommt: „Alle: 12 → 120 Mana“ |
| Regalfach (`rack`) | Rückwand `#1f1810`, Brett `#754a2c`, Kante `#c08f58` | ein Fach je Art, zwischen zwei Pfosten. Die Dinge stehen auf der hellen Vorderkante, die Zahl steht darunter auf dem Brett, mit zwei Nägeln fest. Ganz links ihr Name, dann erst die Ware, nie dazwischengequetscht. Passt eine Art nicht in eine Reihe, hat ihr Regal zwei Böden und trotzdem nur einen Namen |
| Fassung (`socket`) | Bronze `#b97b38` | Ring mit vier Krallen, leer ein dunkles Loch mit Raute, voll sitzt ein Runenstein darin. Neben den großen steht leise „1 Platz frei“. Passen zwei neue Runen, aber es ist nur ein Platz da, hängt zwischen ihren Zeilen dasselbe Schild „oder“ wie in der Forschung |

- **Zahl unter dem Bild**, wo man nur entnimmt (Vorrat): Dort steht auch „1“ und „0“. Auf dem Bild nur in den Feldern, die man trägt.
- **Dunkler, nie durchsichtig:** Was gesperrt ist oder noch fehlt, verliert Licht, aber keine Farbe (`PictureButton.PALE`, 73 %). Halb durchsichtig mischt sich der dunkle Grund hinein, und jedes Bild wird graubraun.
  Nur was gar nicht da ist, ist **blass** (60 % Deckung, auf dem blauen Tuch 55 %): ein Rezept, das zum Vormachen im Raster liegt, und Ausgegangenes im Regal.

**Beim Spielen auf dem Bild** liegt der kleine Bruder dieser Fenster: dieselben Stoffe, aber dünner und leiser, am Rand, damit die Welt der Star bleibt. Nichts steht nackt auf der Welt.

| Teil | Farbe | Merkmal |
|---|---|---|
| Tafel (`panel`) | `#2b1f17`, Deckung 90 % | dünne Stangen, an jeder Ecke zwei Windungen Seil. Dorf-Tafel, Bild der Klasse, Gürtel, Fähigkeiten, Bau-Brett, „Nächster Schritt“ |
| Gürtel | drei Tafeln, dazwischen `tie` | dreimal drei Fächer, mit Seil zusammengebunden: das eine Merkmal, an dem man die Anzeige erkennt |
| Streifen (`band`) | `#17100b`, Deckung 76 % | ein Strich mit dem breiten Pinsel, die Enden laufen aus. Für alles, was nur kurz dasteht, und für den Kompass |
| Tuch (`warning`, `warning_gold`) | `#a42e27` oder `#dba63a` | an einer Stange unter dem Kompass, Saum hell. Rot = Gefahr, golden = etwas Gutes. Eines unter dem anderen, das Dringendste zuerst |
| Kappe (`key`) | `#dcb780`, Kante `#7f4f2d` | jede Taste in jedem Text. Maustasten sind eine Maus, die gemeinte Taste leuchtet orange |

- **Ist ein Fenster offen, gehört ihm der Bildschirm:** Die ganze Anzeige ist so lange weg, auch hinter dem Esc-Menü. Es bleiben nur das rote Tuch „Angriff!“ und, neben Herstellen,
  Ausbilden und Vorrat, der Kasten „Nächster Schritt“. Meldungen und goldene Tücher warten, bis es zu ist.
- **Maße in Punkten (1280 × 720):** Rand zum Bildschirm 12, alles im Raster von 4. Schrift: Titel 20 bis 23, Zahlen und Meldungen 17, Balken und Namen 14, klein 13, kleiner nichts.
- **Eins leuchtet je Gruppe:** im Gürtel das gewählte Fach (größer, Tuch mit Naht), auf dem Kompass der Keil aus Messing, unter dem Kompass das Tuch. Leuchtet alles, leuchtet nichts.
- **Nichts nur durch Farbe:** Leben hat ein Herz, Energie einen Blitz, Fehlendes ein dunkleres Bild und einen Satz, ein besiegter Anführer den Haken.
