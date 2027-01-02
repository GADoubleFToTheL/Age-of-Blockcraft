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
Alle Farben auf einen Blick: `werkstoffe_tafel.png`. Steinwerkzeuge nehmen `STEIN_WERKZEUG` (wärmer und körniger, sonst hält man sie klein für Eisen), Brocken und Sockel `STEIN_GRAU` oder `STEIN_DUNKEL`.
Erze (Bauteile in `rohstoffe.py`): Kupfer orange mit wenigen Flecken Grünspan, Zinn runde Knollen (`niere()`) auf dunklem Fels, Eisen zwei große helle Brocken in blutrotem Fels (`BLUTFELS`; rostorange hält man klein für Kupfer, Bänder und viele kleine Stücke zerfallen zu Grau),
Schwefel zitronengelb, matt und krümelig mit grünlichem Schatten (goldgelb und blank liest man als Gold), Kristall `prisma`, Feuerstein blaugrau (`abschlaege()`) mit heller Kreiderinde (`KREIDE`). Pulver steht als runde Kuppe mit auslaufendem Fuß und ganz feinem Korn, dazu ein Messbecher: Größere Körner liest man als Kohle, einen spitzen glatten Kegel als Hut.
Rüstungen steigen von warm und matt zu hell und rund: Bronze orange mit Muskeln, Eisen blaugrau mit Lederriemen und Nieten, Platte fast weiß, kugelige Brust mit Rippen, runde Schultern, goldene Säume und kein Leder.
Die Armbrust ist zum Betrachter gekippt (`turn(teil, pitch=58)` vor der Kamera): Flach von der Seite wäre ihr Bogen nur ein Strich. Die Maserung wird mitgedreht. Die Tontafel braucht eine abgeplatzte Ecke und einen Riss, sonst liest man Notizblock; darauf erfundene Kerben, keine echte Schrift.
Stroh ist ein Bündel aus gut vierzig dünnen, glatt abgeschnittenen Halmen, in der Mitte mit einem Halm gebunden: Dicke oder runde Enden liest man als Reisig oder Spargel, Ähren als Getreide.
Flechtwerk (`baskets()`): Die Ruten laufen durch, wölben sich abwechselnd vor und hinter die Stäbe und schwanken etwas, höchstens acht Reihen auf die ganze Höhe, oben ein dicker gedrehter Rand. Einzelne Buckel liest man als Maiskolben. Jahresringe auf Schnittflächen sind Rillen mit einem Riss, erhaben sind es Deckel.
Grünspan, Rinde und andere Beläge enden hart an den Bruchkanten: als Vieleck von vorn aufzeichnen (`malfleck()` nur Farbe, `ausschnitt()` mit Dicke). Weiche runde Flecken wirken gesprüht.

## Aufbau
1. **Umriss zuerst.** Schwarze Fläche in 32 Punkten (Blatt, unterstes Kästchen) muss den Gegenstand verraten. Kopf und Griff ein Drittel dicker als in echt.
2. **Drei Größen von Formen:** eine große ruhige (Klinge, Fels, Klappe), zwei bis vier mittlere (Parierstange, Klumpen, Riemen), höchstens fünf kleine (Niete, Schnalle, Naht). Kleiner als 0.04 sieht in 40 Punkten niemand.
3. **Zwei bis drei Werkstoffe, klar verschieden hell.** Hell gegen dunkel dort, wo der Blick hin soll. Ein kleiner Farbakzent reicht.
4. **Von Hand gemacht:** `seed` und kleine Winkel je Teil verschieden, nichts genau gespiegelt. Beulen mit `uneven(teil, lambda p: waves(p, 0.35, seed), 0.02…0.035)`.
5. **Jede Stufe sieht besser aus als die davor.** Die Köpfe werden von Holz über Stein und Bronze zu Eisen heller und blanker: Eisen mit hartem Glanz quer über die Klinge (`blank()`), Holz etwas dunkler mit drei, vier gezeichneten Maserlinien (`gemasert()`), sonst wirkt es wie Knochen.
6. **Zahlen von `pruefen()`:** dunkel unter 0.25, hell über 0.85, Rand über 0.5. „ruhig“ soll 0.35 bis 0.5 sein, bei Dünnem mit viel Kante (Hacke) auch 0.3. Die Zahlen ersetzen das Ansehen nicht.

## Fähigkeiten
`feld(klasse, licht)` ist der Hintergrund: Farbe je Klasse aus `KLASSEN` (Magier Indigo, Heiler Grün, Krieger Rot, Baumeister Bernstein, Schütze Petrol), licht = `"color"` der Fähigkeit aus `classes.json`.
Motiv füllt 75 bis 85 % und ist deutlich heller als das Feld, die Ecken bleiben ruhig. Unten rechts steht im Spiel der Buchstabe der Taste (rund ein Drittel breit und hoch): dort nichts Helles und nichts, woran man das Motiv erkennt. Lieber das Motiv verschieben als die Ecke abdunkeln: Das legt einen grauen Schleier darüber.
Das Feld des Baumeisters ist heller als die anderen (`HELL`), Braun verschwindet im braunen Fenster. Staub kommt überall aus `staub()`. Reihenfolge: `feld` → `schein` → Schichten mit `auflegen` → `fertig_flach`.
Flammen, Wind, Schweife: `zungen()` in drei bis vier Tönen mit klaren Rändern, dunkel außen, hell innen. Schall und Druck: zwei bis drei gewölbte Sicheln, nach außen größer, vorn hell, hinten dunkel. Ein Gesicht braucht Haut, Augen auf Schwarz liest man klein als Loch. Feste Dinge (Hammer, Fass, Stiefel) mit `photo()` als Modell bauen, `entwickeln()`, dann `auflegen()`.
Ein Gegenstand, der brennt (`torch()` in `ausruestung.py`): Körper mit `ding()` rechnen, die Flamme mit `flammen()` und `glut()` flach dahinter und eine kleine Zunge davor, zuletzt `finish()` um alles. Sie steht senkrecht, auch wenn der Gegenstand schräg liegt, mit drei ungleich hohen Spitzen: Gleich hohe ergeben eine Krone.
Leuchtendes Glas (`lantern()`): die Scheibe als eigener Werkstoff (`Scheibe`), der Glut, Kerze und Flamme direkt aufmalt, ohne Schatten von außen, und `leuchtet=` für den Schein ringsum.
Heilergrün auf Grün, Gelb auf Bernstein, Rosa auf Rot: Motiv fast weiß im Kern, dunkler Saum in der Schattenfarbe des Feldes.

**Verbesserungen im Klassenbaum** zeigen ein eigenes Ding, nie das Bild der Fähigkeit noch einmal, auch nicht mit Pfeil oder Plus. Sie nehmen Feld und Lichtfarbe der Fähigkeit und sagen, was dazukommt: länger = Stundenglas, Laterne, Sonnenuhr;
weiter = Wellen, heulender Wolf, großer Hieb; mehr = drei Fässer, sieben Pfeile. Jede Klasse bleibt bei ihrer Art von Dingen: Magier Feuer, Eis und Fels, Heiler Blatt, Wasser und Licht, Krieger Tiere und Waffen, Baumeister Werkzeug und Gerät, Schütze Vögel, Pfeile und Wetter.
Tiere (Wolf, Hase, Schwalbe, Kopf der Schildkröte) mit gezeichnetem Umriss und `relief()` wölben: Aus Kugeln gebaut sehen sie aus wie Spielzeug.
Geht es um einen Gegenstand oder die Energie, liegt sein fertiges Bild (`aus()`) oder der Blitz auf demselben Feld in der Farbe der Klasse, dazu genau ein Zeichen, was sich ändert: Funken = heißer, Schlagstriche =
härter, Sicheln = schneller, Glanz = hält länger, Wellen = weiter, Plus = mehr, Stern = Meister. Beim Blitz sagt das Drumherum, wem er gehört: Kristallkugel (Magier), Blätter (Heiler), Wind (Krieger), zwei weitere Blitze
(Baumeister). Kein Kästchen im Klassenbaum zeigt ein nacktes Bild ohne Feld.
Was in der Klassenwahl über der Hand schwebt (`buehne()`, `stage_….png`), leuchtet selbst: heller Kern, kein dunkler Saum, runder Schein. Godot zählt schwache Deckung zu hell, deshalb steht sie dort hoch 2,2: Sonst sieht man das Viereck des Bilds.
In der Forschung ist es umgekehrt, dort hat keines ein Feld: `FREI` in `faehigkeiten.py` legt das Motiv einer Fähigkeit nur mit seinem dunklen Saum nach `assets/icons/techs/`.
Dort liegt auch der Tragekorb (`baskets()` in `ausruestung.py`): Den Lederbeutel, den die Forschung vorher zeigte, gibt es im Spiel als eigenen Gegenstand.

## Runensteine
Verzauberungen (`verzauberungen.py`) sind Steine ohne Feld: grauer Stein wie am Runentisch, darin eine leuchtende Einlage aus geraden Stücken mit dunklem Rand. Gleich ist der Stein, verschieden sind Einlage, Steinkante und Licht (Türkis, Grün, Violett, Glutrot).
Die Einlage ist eine Fläche, kein Strich: Dünne Linien sind in 36 Punkten weg. Zwischen zwei Teilen bleibt mindestens 0.05 Stein stehen.

## Querbilder
Spielmodi und Schwierigkeitsgrade, 960 × 540: echte Szenen aus dem laufenden Spiel, gestellt und fotografiert (`karten.gd`, gestartet mit `karten.py`). Erst so klein ansehen, wie sie auf der Seite stehen (184 × 104 und 300 × 169): Dort zählt genau **ein** großes Ding, mindestens halb so hoch wie das Bild, vor ruhigem Grund.
- **Eine Reihe, ein Blick:** Die drei Stufen zeigen dasselbe Tor aus derselben Kamera. Nur die Zahl der Gegner (einer, drei, ein Trupp) und das Licht (Tag, Abend, Mondnacht) erzählen, so versteht man sie auch in Grau. Genauso die beiden endlosen Welten: dieselbe Hütte am See, am Morgen mit Blumen, bei Nacht mit Fackeln am anderen Ufer.
- Du bist blau, der Gegner rot mit Hauern. Uns sieht man bei der Arbeit oder von hinten, den Gegner von vorn.
- **Leute** stehen auf dem Boden, ganz im Bild oder vom unteren Rand beschnitten, jeder in anderer Haltung. Das Gesicht ist frei und im Licht, Waffe oder Fackel stehen daneben. Am Rand nichts Wichtiges, oben in der Mitte sitzt das Band „Empfohlen“.
- **Kamera** in Brusthöhe, 31 bis 40 Grad, die Ferne leicht unscharf. Leere Wiese vorn höchstens ein Viertel des Bilds.
- **Licht** ist nur das des Spiels: Die Szene dreht sich zur Sonne, nicht umgekehrt. Nachts leuchten Fackeln in den Händen, der Mond steht dafür im Bild. Wolken kann man schieben (`himmel()`): keine hinter einem Kopf.
- Danach nur verkleinern, wenig schärfen, Farben eine Spur kräftiger. Nichts dazumalen.

## Titelbild und Bilder für den Laden
`tools/verkauf/titelbild.gd` stellt die Szene aus Modellen, Häusern und Licht des Spiels und nimmt sie in sechs Ebenen auf (Himmel, Ferne, Land, Volk, Rote, Held). `kapseln.py` setzt daraus jede Größe eigens zusammen, keine ist nur ein Ausschnitt einer anderen.
- **Was man sieht:** Du stehst vorn, rechts hinter dir dein Volk aus allen Zeitaltern in Blau, links kommen die Roten mit Fackeln, dazwischen die Burg in der Abendglut. **Ein** Blickpunkt: das Gesicht des Helden. In 184 × 69 zählen nur dieses Gesicht und der Name.
- **Gesicht** frei und im warmen Licht. Entschlossen heißt: Das Lid fällt zur Nase hin, die Brauen sind innen tief, der Mund ist zu. Runde Augen und offener Mund wirken erschrocken. Die Klinge zeigt zu den Angreifern, die freie Faust ist vor der Brust geballt. Ein Arm, der nur wegsteht, sieht nach Puppe aus.
- **Helligkeit** in vier Stufen: Held und Schrift, Abendhimmel, Leute halb so hell, Land noch dunkler. Unter der Schrift ist der Boden ruhig und dunkel. Die Ferne (ab 52 Blöcken) wird nicht mit abgedunkelt, sonst stehen harte dunkle Klötze im Dunst. Weit weg von der Sonne ist der Himmel tiefer, davor leuchtet das Gesicht.
- **Leute** machen kleine Schritte: Ein hoch gehobenes Bein zeigt von unten nur eine schwarze Sohle. Sie stehen wie auf einer Tribüne: jede Reihe einen Block höher und höchstens zwei Blöcke weiter hinten, dann ist jedes Gesicht ganz zu sehen. Speere, Schwert und Fackel gehören in die Lücken zwischen den Köpfen. Genau über einem Kopf wird ein Speer zum Hörnchen, eine Keule zum Dutt. Was vor einem Gesicht läge, bleibt weg (leere Hand). Vorn winkt der Sammler mit der Schaufel: Die Hacke ist so breit, dass sie immer jemanden verdeckt.
- **Schriftzug** (`schriftzug.py`): das größte Wort aus behauenem Kalkstein, fetter als die Überschriften im Spiel, je Buchstabe eine Fuge, pflaumenfarbene Tiefe, dunkler Saum. Die übrigen Wörter stehen auf einem blauen Band: was vor dem großen Wort kommt, darüber, was danach kommt, knapp darunter. Mit Band unten steht das große Wort höher, dafür haben die flachen Bilder eigene Maße (`band_unten` in `kapseln.py`): Gesicht und Schwertgriff bleiben frei. Unter 450 Punkten Breite ohne Fugen und heller.
- **Nicht:** Grasblock im Vordergrund, gekreuzte Werkzeuge, Helm im Schild, König mit Krone, goldene Schrift.

## Zwei Rezepte, ein Gegenstand
Jedes Rezept nennt dann sein eigenes Bild (`"icon"` in `recipes.json`): hinten das Ergebnis, vorn links die Zutat (`glas_aus()` in `rohstoffe.py`). Unten rechts steht die Stückzahl.

## Gebäude, Einheiten, Klassen
`aufnahme.py` fotografiert die Modelle des Spiels und gibt jedem Foto Kantenlicht, Umriss und Schatten der Gegenstände. Nichts nachmalen: Nach jedem neuen Modell läuft das Skript noch einmal.
- **Licht** wie oben, die Volksfarbe ist das Blau des Spielers. Das Motiv füllt 0.92 des Bilds, damit es in 40 bis 64 Punkten groß genug ist.
- **Gebäude** schräg von rechts oben, ganz im Bild. **Einheiten** vom Gürtel an, die Waffe ganz im Bild. **Klassen** nur Kopf und Brust, ohne Waffe: Sie stehen im Spiel am kleinsten. Von hinten kommt bei ihnen das farbige Licht ihrer Bühne in der Klassenwahl (`"stage"` in `classes.json`).
- Personen enden unten im Bogen wie eine Büste. Gerade abgeschnitten sehen sie ausgerissen aus.
- Eine lange Waffe macht die Person klein. Der Speer rutscht deshalb für das Foto durch die Faust (`SLIDE`), die Spitze steht nur knapp über dem Kopf. Die Armbrust ist gekippt (`ROLL`): Flach gehalten wäre ihr Bogen ein breiter Strich.

## Programm-Symbol und Startbild (`symbol.py`, `assets/icon/`)
- **Man sieht** ein blaues Banner am Querholz, darauf eine Pfeilspitze aus Feuerstein, mit Seil an einen kurzen Schaft gebunden: ein Volk und womit es anfängt. Drei Farbflächen: warmes Holz, Blau des Spielers, heller Stein. Alles gerade von vorn, die Spitze genau in der Mitte des Tuchs, unter der Stange Luft.
- **Geschlagener Stein** ist matt und eine Spur warm: links vom Grat `#e6e2d8`, rechts `#8f959b`. Ein Dach mit einem Grat, je Seite vier breite, flache Mulden, die sich berühren (`geschlagen`). Glanz und viele kleine Splitter sehen aus wie Alufolie, kleine runde Mulden wie Löffel, waagerechte Grate wie Schindeln, eine tief gebuchtete Schneide wie ein Tannenbaum.
- **Ohne Feld und ohne Schrift.** Das Banner ist selbst der Umriss. Seine Außenkante ist bei 16, 24 und 32 mittelhell (Tuch `#3f78e4`, Stange `#8a5a30`): So hebt sie sich von einer hellen und von einer dunklen Taskleiste ab, eine schwarze verschwindet auf der dunklen. Nur der Feuerstein (Motiv A) braucht ein Feld.
- **Jede Größe ist ein eigenes Bild.** 16, 24 und 32 sind Vielecke in Bildpunkten: gerade Kanten auf ganzen Punkten, Umriss ein Punkt, je Fläche zwei bis drei Stufen. Bei 16 fallen der Umriss um die Spitze und der Schaft weg, das Tuch dahinter ist einheitlich dunkel: Mit hellem Tuch und Schaft liest man eine Rakete. 48 und 64 kommen vom Modell mit `einfach=True`: zwei Abschläge je Seite, zwei dicke Windungen statt drei, der Stein heller. Ab 128 das volle Modell. Der Rand ist fest und überall gleich breit (`fester_rand`, drei Punkte bei 256), ohne Schatten: Ein weicher Saum sieht auf Weiß aus wie schlecht ausgeschnitten. Kein kühles Kantenlicht, auf Holz und Seil wird es lila.
- **Beurteilt** wird in echter Größe auf `#f3f3f3`, `#7a828c` und `#202020` (`--tafeln`). Im laufenden Spiel verkleinert Windows das 256er selbst und grob: Auch ohne Mitteln auf 32 verkleinert muss man es noch erkennen.
- **Startbild:** das Motiv, ein Drittel hoch, in warmem Schein (`#c9793a`, 0.34) auf genau dem Verlauf, den das Hauptmenü zuerst zeigt (`MainMenu.backdrop`, sichtbar ist davon nur die Mitte, 22 bis 78 %). Wer den einen ändert, ändert auch `OBEN` und `UNTEN` in `symbol.py` (Test `program`). Gegen Streifen im Dunkeln rundet ein festes 8x8-Muster, kein Rauschen: Das wöge dreimal so viel. Gemalt ist es in 2560 x 1440: Die Engine verkleinert ohne Zwischengrößen, aus 3840 x 2160 würden auf kleinen Bildschirmen Treppchen.

## Verboten
Verläufe über Kanten hinweg · Zufallsrauschen als Oberfläche · gerade Reihen aus gleichen Teilen · Schrift, Rahmenlinien, Funkelsterne · reines Schwarz oder Weiß als Fläche · eigene Farben neben den Werkstoffen · erkennbare Formen aus anderen Spielen.

## Häufige Fehler
| Man sieht | Ursache | Abhilfe |
|---|---|---|
| Figuren im Titelbild flach und dunkel | Jede Ebene hat ihre eigene Kameramaske, und ein Licht gilt nur, wenn die Kamera auch die Ebene des Lichts sieht | `layers` am Licht setzen (`ALLES` in `titelbild.gd`) |
| Stein wie Kartoffel oder Orangenhaut | `rau` zu groß, zu viele Splitter | `rau=0.003`, `flaechen` 10 bis 14, `schalen` 7 bis 16 |
| Kästchen oder Gitter im Leder | `noise()` als Beule benutzt | `waves()` für die Form, `noise()` nur für Farbe |
| Rüstung wie Leder oder Haut | Platten so dunkel wie die Riemen, weicher Glanz | Platten heller, harte Himmelskante oder schräge Lichtbahn (`BRONZE_GUSS`, `glanz()`), Riemen deutlich dunkler |
| Metall wie Plastik | Fläche spiegelt nur einen Ton | Schliff, Kehle oder Fase einbauen, damit Flächen verschieden stehen |
| Dunkles verschwindet im Feld | große dunkle Fläche am Umriss | helleren Werkstoff an den Rand, Kante breiter, `kante=0.25` in `bild()` |
| Schwarzes Loch um Erz | `mulde` zu groß | `mulde=-0.12` |
| Teil abgeschnitten oder fehlt | `near()` zu eng | Hülle größer, das Teil muss ganz hineinpassen |
| Lichtschein mit gerader Kante | Motiv zu nah am Rand | `fuelle=0.84` |
| Henkel sieht aus wie bei einer Tasse | Loch im Umriss | Riemen an den Körper anlegen, auf der Schattenseite, und nur einen: Zwei zerschneiden klein das Muster |
| Etwas ganz anderes | Zeichen mit fester Bedeutung | Vermeiden: heller Pelzrand am Stiefel (Nikolaus), gleiche Bögen hintereinander (Funkzeichen), gleiche schmale Strahlen (Finger), glattes Rohr mit Messingringen (Fernrohr), zwei Flammenspitzen (Tulpe), blanke runde Körner (Beeren), gerade Platte am Stiel (Beil), goldene Scheibe am Rohr (Kanone mit Wagenrad; vier dicke Patronen am Gurt sagen auch klein Maschinengewehr), graue Platte am Bein (Gips), Goldring auf dunkler Kuppe (Auge), flache Ringe um eine Mitte (Zielscheibe, Auge), Stiel mit Wicklung und heller Spitze (Pinsel), Ring aus Steinen mit Feuer darin (Lagerfeuer), dicke Schäfte, die gerade aus einer Wolke hängen (Qualle), hohe schmale Stufen am Horizont (Stadt), Sichelmond neben Sternen oder Hammer (Fahnen): lieber Vollmond |
| Tier wie Spielzeug, mit Gelenken | aus Kugeln und Stäben gebaut | Umriss zeichnen, `relief()`, darüber `facets()` für Fell oder Schuppen, dazu Krallen, Mund, dunkle Ohrspitzen |
| Wiese oder Wasser verwaschen | weiche Flecken statt gemalter Stufen | drei bis vier Töne mit klarem, ungleich gezacktem Rand (`new_dawn`, `wide_ring`) |
| Kerben mit Treppenmuster | `engrave()` drückt nur bei z > 0 ein, die Fläche liegt genau auf 0 | Teil 0.05 weiter vorn bauen und danach mit `move()` zurückschieben |
| Dauert länger als eine Minute | jedes Teil wird überall gerechnet | kleine Teile in `near()`, Farben prüfen mit 128 |
