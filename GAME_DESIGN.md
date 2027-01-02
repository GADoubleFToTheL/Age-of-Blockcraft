# Spielkonzept – Voxel-Aufbau-Strategiespiel (Arbeitstitel)

Mischung aus Minecraft und Age of Empires: Klötzchenwelt, die man abbauen und bebauen kann,
kombiniert mit Volksaufbau, Forschung, Zeitaltern und Kämpfen gegen KI-Gegner.

## 1. Ansicht und Steuerung

Alle Tasten hier sind Vorgaben. Der Spieler kann sie umlegen (siehe 6f).

- **Figur-Ansicht (Standard):** Du spielst als Anführer in 1st oder 3rd Person (Taste `V` schaltet um).
  Laufen, springen, Blöcke abbauen und platzieren, selbst kämpfen – wie Minecraft.
  Ein Block kommt nie dorthin, wo jemand steht: weder in deine Figur noch in deine Leute oder einen Gegner.
- **Klasse:** Am Anfang jeder Partie wählt man eine Klasse mit eigenen Fähigkeiten (Tasten `Q`, `C`, `T`) und eigenem
  Klassenbaum (Taste `K`), siehe 6e.
- **Kartenansicht (Taste `Tab`):** Kamera fährt nach oben, Spiel läuft weiter (optional langsamer).
  Einheiten mit Auswahlrechteck markieren, Rechtsklick = Befehl (bewegen, abbauen, angreifen, bauen).
  Gebäude-Platzierung und Forschungsmenü sind hier am bequemsten.
  Ein Klick auf ein eigenes Gebäude oder eine Baustelle öffnet sein Fenster: Name, Leben oder Baufortschritt, was es bringt. Soldaten bildet
  man auch von hier aus, bezahlt wird wie beim Bauen erst aus dem Dorf-Vorrat, dann aus dem Inventar. Was die Figur in die Hand nehmen muss
  (Rohstoffe herausnehmen, herstellen, verzaubern, umwandeln), geht nur vor Ort, und das steht dann im Fenster. Es soll im Kampf nicht stören:
  Wer vor dem Haus steht, geht beim Klick vor, Ziehen öffnet nie ein Fenster, und ein Klick daneben schließt es und gilt gleich.
  Solange es offen ist, ist das Bau-Brett weg.
  Die Gebäude stehen unten auf einem Brett mit vier Reitern: Wohnen und Lager, Werkstätten, Wissen und Magie, Wehr. Ein Reiter erscheint mit seinem
  ersten baubaren Gebäude. Name und Preis stehen auf der Kachel, was fehlt, ist an drei Dingen zu sehen: dunkleres Bild, orange Zahl, Satz beim Daraufzeigen.
  Ganz unten im Fenster bricht man einen Bau ab (ein Klick, alles kommt zurück) oder reißt ein fertiges Haus ab: Nach einer Rückfrage kommt
  die Hälfte zurück, je Rohstoff abgerundet, auch bei einem beschädigten (`"demolish_share"` in `data/work.json`). Beides geht in den
  Dorf-Vorrat und zählt nicht als gesammelt, bringt also keine Forschungspunkte. Stehen bleiben das letzte fertige Lager, sonst wäre das
  Spiel verloren, und ein Haus, in dem gerade jemand ausgebildet wird. Der Gegner reißt nichts ab.
  Unter jedem Haus und jeder Einheit liegt Boden: Die Karte lädt ihn dort nach, wo sie hinsieht (`"view_extra"` bei `"map_camera"` in
  `data/settings.json`: so viele Blöcke weiter als um die Figur). Wo er endet, liegt Dunst. Genauso weit lässt sie sich um die Figur
  schieben, von zu Hause also bis zum Gegner. Einheiten gehen nur dorthin, wo Figur oder Dorf das Gelände halten, sonst kommt
  „Zu weit weg“.
- **Bauen:** Im Bau-Modus steht das Haus halb durchsichtig in einem Kasten, grün = geht, rot = geht nicht. `Y` dreht es um 90 Grad, in der
  Karte und bei der Figur, und die Richtung bleibt für das nächste Haus. Einmal gesetzt, dreht es sich nicht mehr. Der Eingang ist nur
  Aussehen: Leute gehen an die nächste freie Stelle der Wand. Der Gegner dreht nichts.
- **Dorfbewohner** arbeiten nach einem Befehl selbstständig weiter (Baum fällen → zum Lager → nächster Baum).
  Ohne Befehl entscheiden sie selbst (siehe 2b). Ein Befehl gilt, bis du sie wieder freigibst (Taste `X`).
- **Soldaten** steuerst du über die Kartenansicht. Im Auswahlrechteck gehen sie vor: Ist einer darin, sind nur Soldaten ausgewählt, und das
  Dorf arbeitet weiter. `Strg` und eine Zahl von 1 bis 9 merkt sich die Auswahl als Gruppe, die Zahl allein ruft sie auf, auch nach dem
  Laden. Jeder ist in höchstens einer Gruppe, wer fällt, fehlt. `G` lässt sie bis zur Maus vorrücken: Unterwegs greifen sie alles an, was in
  Sicht kommt, auch Häuser, und gehen danach weiter. Ein Rechtsklick führt an Gegnern vorbei. In der Figur-Ansicht folgen dir ausgewählte
  Einheiten (Taste `F` = „folgt mir", `G` = „greift an, worauf ich ziele"), und die Zahlen wählen den Gegenstand.

## 1b. Plattformen

Ziel ist ein **PC-Spiel (Windows)** als eigenständige Anwendung. Steuerung mit Maus und Tastatur,
Gamepad eventuell später. Kein Handy-Spiel geplant.

Eine Handy-Version wird nicht von vornherein ausgeschlossen, aber auch nicht eingeplant:
alle Eingaben laufen über Godot-Input-Actions, damit später Gamepad oder Touch ergänzt werden könnten.

## 1c. Geld verdienen (später)

Erst ab einer spielbaren Version, die Spaß macht. Am PC üblich und fair:
- Verkauf über **Steam** oder **itch.io** (einmaliger Kaufpreis, eventuell Early Access)
- Später Erweiterungen (DLC): zusätzliche Völker, Kampagnen, Kosmetik

**Kein Pay-to-Win.** Vorher klären: Steuer / Gewerbe in Österreich.

## 1d. Kostenlose Probefassung (im Spiel und im Laden heißt sie „Demo“)

Dasselbe Spiel, das vor der Eisenzeit endet. Steinzeit und Bronzezeit sind ganz dabei: alle Klassen, alle Modi, Speichern, beide Sprachen, kein Zeitlimit.
„Schnell“ (Ziel: die Bronzezeit) lässt sich dort ganz gewinnen, und wer den Nachbarn schon in der Bronzezeit besiegt, gewinnt auch „Normal“ und „Lang“.
- **Das Ende:** Wer alles für die Eisenzeit beisammen hat und auf „Aufsteigen“ drückt, liest „Geschafft!“ und sieht, was im vollen Spiel kommt: je Zeitalter
  drei Bilder mit ein paar Worten. Abgezogen wird nichts, und solange das Fenster offen ist, steht das Spiel. Esc spielt weiter, der Knopf speichert und führt zum
  Startbildschirm. Kein Kaufknopf, kein Link, keine Mahnung.
- **Ehrlich von Anfang an:** Auf dem Startbildschirm steht „Demo“ und was dabei ist. In der Forschung steht quer unter den späteren Zeitaltern „Im vollen
  Spiel“, auf der Seite „Magie“ und auf Werkzeugen und Waffen ab der Eisenzeit ebenso, und wer dort, in der Kaserne oder mit der Spitzhacke auf etwas
  Späteres zeigt, liest „Ab Eisenzeit, im vollen Spiel“. Ziele, die nie zu schaffen wären, stehen nicht da, kein Modus verspricht das Große Portal und keine
  Klasse Schusswaffen oder einen Markt.
- **Kisten:** In den letzten dreien liegen statt Kristall, Schießpulver und Mana 24, 40 und 60 Bronze. Eisen gibt es nur aus Kisten, es reicht für Laternen.
- **Der Spielstand geht weiter:** Das volle Spiel findet ihn auf demselben PC von selbst und macht genau dort weiter.
- **Der Nachbar** bleibt ebenfalls in der Bronzezeit und greift weiter an. Falken- und Köhlerleute bekommen mehr Keulenkämpfer, Schleuderer und Speerträger,
  weil ihre späteren Soldaten fehlen.

## 2. Kern-Ablauf

Blöcke abbauen → Rohstoffe → Gebäude → Einheiten → Forschung → nächstes Zeitalter
→ neue Blöcke, Gebäude, Einheiten, Verzauberungen → stärkere Gegner → …

## 2b. Kluge Dorfbewohner (Etappe 8)

Freie Dorfbewohner arbeiten nach festen, nachvollziehbaren Regeln – bei dir genauso wie beim Gegner-Volk:
- **Aufgabe selbst wählen:** Sie sammeln, was dem Dorf am meisten fehlt (Wunsch-Vorrat in `data/work.json`). Was schon verarbeitet ist, zählt dabei mit: Liegt
  genug Eisen im Lager, geht keiner Eisenerz holen (`made_into`).
- **Klüger abbauen:** nächstes offen liegendes Vorkommen suchen, einer Ader folgen, nur wenn nötig eine Treppe graben. Was jemand
  selbst gebaut hat (Haus, Blockhütte, Pflaster), lassen sie dabei stehen.
- **Gruben bleiben beim Lager:** Jeder gräbt seine eigene Treppe, auf dem nächsten freien Platz rund um ein Lager und immer dort, wo der Boden noch unberührt ist: Neben alten
  Treppen hat schon jemand das Erz aus den Wänden geholt. Vorher zählte jeder für sich, und die Gruben wanderten mit jeder Stunde weiter hinaus: Ab Minute 50 kam im
  eigenen Dorf kaum noch Erz heim. Der Boden um ein Lager erschöpft sich trotzdem langsam, ein neues Lager auf frischem Boden hilft also auf Dauer.
- **Fertige Gruben schließen sich:** Ist einer mit seiner Treppe fertig, fällt ihr Eingang Block für Block wieder zu, bis dort Gras wächst. Sonst wäre das Dorf nach einer
  Stunde voller Löcher. Offen bleibt sie, solange jemand darin ist, und für immer, wenn die Figur darin eine Fackel aufgestellt oder etwas gebaut hat. Ein einzelnes Loch über einem
  Vorkommen fällt genauso zu, sobald dort eine Minute lang niemand mehr gegraben hat. Zurück kommt nur, was die Leute selbst herausgeholt haben: Was der Spieler gegraben oder
  befohlen hat, bleibt offen. Neue Treppen beginnen mindestens vier Blöcke neben jedem Haus (`"yard"` in `data/work.json`).
- **Für Kristall jeder in seinem Stollen:** Kristall liegt tief und selten. Unten an der Treppe (16 Stufen) geht es 16 Blöcke waagrecht weiter, und jeder gräbt in eine
  andere Richtung (`tunnel_steps` in `data/work.json`). Vorher standen alle in derselben Treppe: Zwölf Leute fanden in einer Viertelstunde drei bis fünf
  Kristalle, jetzt 58 bis 89 (drei Welten gemessen). Alles andere suchen sie wie bisher. Fünf Kristalle gehören zum
  Wunsch-Vorrat: Meist ist also einer unterwegs danach, und er findet 15 bis 17 Stück in einer Viertelstunde. Erst wenn von allem anderen reichlich daliegt, suchen mehrere.
- **Sich absprechen:** Jeder nimmt sich einen Baum, zu dem noch keiner unterwegs ist. Fehlt für ein Vorhaben seltenes Erz,
  suchen mehrere danach (`per_trip` in `data/work.json`: so viel bringt einer davon im Schnitt heim). Das wirkt bisher nur
  beim Gegner-Volk: Deine Gebäude kosten kein rohes Erz, sondern Bronze und Eisen.
- **Baustellen selbst bauen** und **bei Gefahr zum Lager fliehen**.
- **Nachts nahe am Lager bleiben:** Solange die Sonne weg ist (rund dreieinhalb von 15 Minuten), suchen sie zuerst Arbeit, die höchstens 24 Blöcke von
  einem Lager weg ist, ob Baum, Erz oder Treppe. Am Tag gehen sie für Holz bis zu 48 Blöcke weit, das Gegner-Volk auf „Schwer“ 72 und nachts 36
  (`night_reach` in `data/work.json`). Offen Liegendes graben sie nachts nur ab, wenn es dem Dorf fehlt, sonst entstünde neben dem Lager eine Grube.
  Wen die Dunkelheit weiter draußen trifft, der macht seine Ladung dort voll und kommt dann heim. Gibt es in der Nähe nichts Brauchbares, gehen sie so
  weit wie am Tag: Herumstehen soll niemand. Dein Befehl gilt auch nachts. Baustellen, Ausbildung, Soldaten und Angriffe laufen weiter wie am Tag.
- **Immer herausfinden:** Führt kein Weg ans Ziel (enger Schacht, zugebaut), graben sie sich Stufe für Stufe frei: gerade
  in das Nachbarfeld, das dem Ziel am nächsten liegt, und nicht zweimal im Kreis. Das gilt auch für Soldaten.
- **Nicht an dir hängen bleiben:** Deine Leute und Soldaten gehen durch deine Figur hindurch. In wem dabei die Kamera steckt (in der
  Ich-Sicht), der ist kurz nicht zu sehen, sonst füllte sein Gesicht das ganze Bild. Bleibst du in einem stehen, rückt er zur
  Seite und arbeitet dort weiter (nicht im engen Treppenschacht, da ist kein Platz). Gehst du nur hindurch, bleibt er auf seinem
  Posten. Gegnerische Soldaten und ihr Anführer kommen nicht durch dich hindurch.
- **Jeder steht für sich:** Zwei auf demselben Fleck gehen auseinander, im dichtesten Gedränge wenigstens eine Körperbreite. Beim Laufen kreuzen sie sich weiter.
- **Freund und Feind:** Über jedem Gegner steht ein kleines rotes Dreieck, hell umrandet, auch aus der Ferne und in der Karte. Es ist bei jedem Volk und bei Räubern dasselbe.
  So erkennt ihn auch, wer Rot und Grün schlecht unterscheidet. Den Lebensbalken sieht man erst, wenn etwas fehlt, bei Leuten und Häusern beider Seiten,
  beim Gegner mit hellem Rand und dem Dreieck darunter. Heile Häuser zeigen nichts. Von nahem wird ein Balken nie breiter als gut ein Zehntel der Bildhöhe.

## 2c. Leute und Platz

Gilt für dich und das Gegner-Volk gleich:
- Jeder Sammler und jeder Soldat braucht einen Platz. Anfangs hat ein Dorf 4, jede Hütte bringt 5 dazu, die Forschung
  „Dorfgemeinschaft“ noch einmal 5. In der Eisenzeit bringt „Steinhäuser“ das Steinhaus: Platz für 10 Leute auf einmal. Es kostet
  120 Stein, 30 Lehm und nur 10 Holz, für dieselben Plätze brauchen zwei Hütten 60 Holz. Wer gerade ausgebildet wird, hat seinen Platz schon. Der Anführer braucht keinen.
- In der Pulverzeit bringt „Rekruten“ (eine der drei endgültigen Wahlen, siehe 5) noch einmal 10 Plätze.
- Auch der Wächter im Wachturm braucht einen Platz, schon ab der Baustelle, die Besatzung eines Geschützturms zwei. In einem vollen Dorf geht deshalb kein Turm.
- Jedes fertige Lager bringt zwei Sammler mit. Ist für sie kein Platz, warten sie und kommen, sobald einer frei wird: weil eine
  Hütte fertig ist, durch die Forschung oder weil jemand gefallen ist. Wird das Lager vorher zerstört, kommen sie nicht mehr.
- Eine Hütte bringt von sich aus niemanden mit, bildet aber Sammler aus: 15 Holz, 15 Sekunden (`gatherer` in `data/units.json`). So ersetzt
  man Verluste. Wachsen bleibt über Lager billiger: Mit Wohnplatz kostet ein Kopf dort 16 Holz, über die Hütte 21.
- Wer verletzt ist und 20 Sekunden lang weder getroffen wird noch zuschlägt, bekommt je Sekunde 0,5 % seines vollen Lebens zurück (`recovery` in
  `data/work.json`), also nach weniger als vier Minuten alles. Das gilt für alle Einheiten beider Völker, auch für den Anführer. Im Kampf
  hilft es nicht, dort vergehen keine 20 Sekunden ohne Schlag: Der Heiler bleibt wichtig.
- Hatte ein beschädigtes Haus 10 Sekunden Ruhe, gehen freie Sammler von selbst hin und reparieren es, höchstens zwei je Haus und Baustellen
  zuerst. Auf Befehl (Rechtsklick in der Karte) packen alle Ausgewählten an, auch Soldaten. Es kostet den halben Baupreis mal dem Anteil, der
  fehlt, einmal im Voraus aus dem Dorf-Vorrat. Jeder schafft 10 Leben je Sekunde, die Bau-Forschung hilft mit (`repair` in `data/work.json`).
  Beim nächsten Treffer hören alle auf: Zwei Leute reparieren schneller, als vier Keulenkämpfer zuschlagen, ein Lager wäre sonst für kleine
  Trupps unbesiegbar. Beim Gegner gilt dasselbe. Sein Anführer repariert nicht, deine Figur auch nicht (nur mit Fähigkeiten der Klasse).
- Fällt ein Haus, in dem noch ausgebildet wird, kommt der Preis dieser Leute ganz in den Vorrat zurück.
- Oben links stehen Zeitalter, Forschungspunkte (ihr Bild mit Zahl) und „Leute 4/9“, mit Wartenden „Leute 4/4 (2 warten auf eine Hütte)“, darunter der Vorrat: je Rohstoff ein
  Bild mit Zahl, höchstens zwei Reihen, Leeres fehlt. Reichte das bis zum Kasten „Nächster Schritt“, werden es mehr.
- In der Karte steht unten je Gebäude eine Kachel mit Bild, Name und Preis, was fehlt, ist orange. Beim Zeigen steht darüber, was das Gebäude
  bringt und in Worten, was noch fehlt. In der Kaserne ist jede Einheit so eine Kachel: Ein Klick bildet sie aus, beim Zeigen steht darunter, wofür
  sie gut ist, wie lange es dauert und was man von dem hat, was sie kostet (bei einer noch gesperrten auch der Preis). Wo es nur eine oder zwei Einheiten gibt (Hütte, Burg), ist jede eine große Karte mit denselben Angaben und dem hellen Knopf „Ausbilden“.
  „Abreißen“ steht überall ganz links unten, weit weg von allem anderen, und fragt nach; die Antworten liegen am anderen Ende.
- Das Gegner-Volk verzichtet auf Wartende, wenn es für jedes Lager schon zwei Sammler hat. Sonst könnten die Sammler immer neu
  gebauter Lager seinen Soldaten mit der Zeit alle Plätze wegnehmen, und es griffe nicht mehr an.
- Fehlen ihm Sammler, bildet es sie in seiner Hütte nach, bevor es weiterplant: nur so viele, wie seine Lager mitgebracht haben. Seine
  Angriffe warten nicht darauf (gemessen auf „Mittel“: Vier von 18 waren nach 24 Sekunden ersetzt, der nächste Angriff kam pünktlich).

## 3. Zwei Fortschrittswege

Der Fortschritt hat **zwei Säulen**, die beide zum Sieg führen können:

- **Technik** – das klassische Zeitalter-System, endet in der Raketen-/Raumfahrtforschung.
- **Magie** – ein eigener Forschungsbaum ab der Eisenzeit, mit eigener Ressource (Mana) und Verzauberungen.

Man muss nicht beides voll ausbauen. Wer stark auf Magie geht, ist in Technik langsamer und umgekehrt
(gemeinsame Ressourcen und Forschungszeit). Das gibt unterschiedliche Spielweisen.

## 4. Zeitalter (Technik)

| # | Zeitalter | Neue Blöcke | Gebäude / Einheiten | Schlüssel-Forschungen |
|---|---|---|---|---|
| 1 | Steinzeit | Holz, Stein, Erde, Lehm, Feuerstein | Hütte, Lager; Sammler, Keulenkämpfer | Steinwerkzeug, Feuer |
| 2 | Bronzezeit | Kupfererz, Zinnerz, Bronze, Ziegel | Schmelze, Kaserne, Wachturm, Tor; Schleuderer, Speerträger | Bronzewerkzeug, Steinschleudern, Mauerwerk, Ziegelbau |
| 3 | Eisenzeit | Eisenerz, Bruchsteinmauer, **Kristallerz** | Schmiede, Steinhaus; Schwertkämpfer, Bogenschütze | Eisenwerkzeug, Steinhäuser, *Magie freischalten* |
| 4 | Mittelalter | – | Burg, Schreibstube, Markt; Ritter, Armbrustschütze | Burgenbau, Armbrüste, Plattenrüstung, Schreibkunst, Handel |
| 5 | Renaissance | Schwefel, Salpeter, Schießpulver, Messing | Pulvermühle, Hafen; Musketier, Kanone | Schießpulver, Feuerwerk *(erste Rakete!)* |
| 6 | Industrie | Kohle, Koks, Gusseisen, Beton | Fabrik, Kraftwerk, Schienen; Gewehrschütze, Dampfpanzer | Dampfkraft, Elektrizität |
| 7 | Moderne | Aluminium, Kunststoff, Stahlbeton, Kupferkabel | Raffinerie, Flugfeld; Soldat, Panzer, Flugzeug | Treibstoff, Funk, Raketentechnik |
| 8 | Raumfahrt | Titan, Verbundstoff, Solarpaneel | Raketenwerk, Startrampe; Drohne, Raketenwerfer | Raketenantrieb, Satellit, **Raketenstart** |

**Stand im Spiel:** Umgesetzt sind Zeitalter 1–4 und danach direkt die **Pulverzeit** als Zeitalter 5 (Schwefel,
Schießpulver, Pulvermühle, Schusswaffen – siehe 6c). Sie fasst die Waffen der Zeitalter 5–7 in einem Schritt zusammen.
Die Tabelle bleibt die Ideensammlung; kommt noch ein Zeitalter dazu, wandert die Pulverzeit weiter nach hinten. Alte Spielstände bleiben dabei,
wo sie waren: In der Pulverzeit gespeichert heißt in der Pulverzeit geladen, und das Ziel „Mittelalter erreicht“ gilt dort still als geschafft.

**Raketenforschung** zieht sich als roter Faden durch: Feuerwerk (5) → Kriegsraketen (6) → Flüssigtreibstoff (7)
→ Orbitalrakete (8). Siegbedingung „Technik": eine Rakete erfolgreich starten.

## 5. Magie

**Ressource:** Kristallerz (ab Eisenzeit abbaubar, liegt tief) → im *Kristallschrein* zu **Mana** verarbeitet.

**Magie-Stufen** (eigener Baum, braucht jeweils ein Mindest-Zeitalter):

| Stufe | Ab Zeitalter | Gebäude / Einheiten | Inhalt |
|---|---|---|---|
| Runenkunde | 3 | Kristallschrein, Runentisch | Erste Verzauberungen (Stufe I), Runenblöcke |
| Elementarmagie | 4 | Magierturm; Feuermagier, Frostmagier | Verzauberungen Stufe II |
| Beschwörung | 5 | Beschwörungskreis; Golem, Elementar | Beschworene Einheiten, magische Mauern |
| Arkane Technik | 6 | Arkanes Labor | Magie + Technik kombiniert (z. B. verzauberte Kanonen, Mana-Generator) |
| Hohe Magie | 7 | Turm der Sterne | Verzauberungen Stufe III, Portal |

Siegbedingung „Magie“, umgesetzt: das **Große Portal** (`great_portal` in `data/buildings.json`), nach „Portalkunde“ im Magie-Baum und dem Pulverzeitalter. Es ist das teuerste
Gebäude (800 Stein, 60 Eisen, 200 Mana, vier Minuten Bauzeit für einen Bauenden), und jedes Dorf hat höchstens eins, nicht weiter als 60 Blöcke von seinem ersten
Lager (`"near_camp"`): Draußen in der Wildnis wäre es kein Kampf um das Dorf mehr, sondern ein Versteckspiel.
- Fertig ist es erst ein leerer Ring. Im Fenster steht der Knopf „Einschalten“ und darunter, was dann geschieht; nachgefragt wird nicht. Danach muss es fünf Minuten
  stehen bleiben (`"seconds"`), dann hat man gewonnen. Ausschalten oder abreißen kann man es in der Zeit nicht. Wird es zerstört, darf man ein neues bauen, und die Uhr
  beginnt von vorn.
- Beide Völker können das. Laufen zwei, zählt das erste, das fertig wird. Wer nach „Verloren“ weiterspielt, gewinnt mit dem eigenen trotzdem noch, und ist der Gegner
  besiegt, erlischt seins. Wo das Spiel kein Ende hat (Endlose Welt, mit oder ohne Gegner), ist es ein Ziel wie die
  anderen: 50 Forschungspunkte, und es leuchtet weiter.
- Zu sehen: Der Wirbel geht im Ring auf, mit dem Hornstoß schießt eine Lichtsäule 240 Blöcke hoch, und eine Welle aus Licht läuft über den Boden. Die Säule sieht man bei
  Tag und Nacht bis ins andere Dorf und in der Karte. Auf einem Tuch oben in der Mitte läuft die Uhr, wo es steht, zeigt der Kompass. Beim Gegner läutet dazu die Alarmglocke. In den
  letzten 30 Sekunden schlägt das Licht einmal je Sekunde, immer kräftiger, die Uhr wird größer, und das Summen schwillt an. Mehr als drei Blitze je Sekunde wären gefährlich.
  Am Ende flammt alles drei Sekunden lang auf, erst dann kommt das Fenster. Fällt es, reißt die Säule von unten her ab.
- Zwischen den Hörnern geht man hindurch, zu treffen ist es dort trotzdem.
- **Läuft dein Portal, kommt der Gegner mit allen Soldaten**, auch mit der Wache, und Neue folgen zu dritt. Unterwegs hält ihn nur auf, wer kämpft oder schießt, keine
  Hütten und keine Sammler. Wer ihm davonläuft, lockt ihn nicht weg. Ist das Portal zerstört, kehrt er um. Unterwegs lädt er das Gelände um sich selbst: Vorher blieb
  er auf halbem Weg stehen, wenn das Portal weit weg und die Figur nicht dabei war.
- **Der Gegner baut selbst eins.** Ab Minute 75 erforscht er nur dafür die Magie („Mittel“, `after` im `plan`), denn der Kristall braucht seine Zeit: Ihn graben seine
  Sammler, sein Schrein macht Mana daraus, geschenkt wird ihm nichts. Ab Minute 108 geht das Portal allem anderen vor, auch neuen Soldaten, seine Angriffe werden
  dann eine Weile kleiner. Gemessen beginnt er bei allen drei Völkern zwischen Minute 110 und 117, ein bis drei Minuten später läuft es. Beginnt er mit dem
  Bau, sagt es eine Meldung. Steht es, schaltet er es sofort ein, und alle seine Leute bleiben daheim. Fällt es, baut er ein neues, sobald er es bezahlen kann. Laufen beide, verteidigt er seins, wenn es zuerst fertig wäre, sonst greift er deins an.

**Abgrenzung zu den Klassen (6e):** Fähigkeiten der Klasse sind angeboren, gelten ab der Steinzeit und kosten Energie,
kein Mana. Der Magie-Baum bleibt Sache des Dorfes (Gebäude, Einheiten, Verzauberungen) und steht jeder Klasse offen.

### Verzauberungen

Am **Runentisch** werden Werkzeuge, Waffen und Rüstungen verzaubert. Kosten: Mana + Kristall
(+ höhere Stufen brauchen Forschung). Links wählt man den Gegenstand. Rechts liegt er in der Schale einer Steinplatte, daneben seine Plätze als Fassungen, frei oder mit Rune („1 Platz frei“), und was er kann, jetzt und mit der nächsten Stufe („Schaden 6 → 7,2“). Passen zwei Runen, aber nur eine hat noch Platz, steht „oder“ dazwischen.
Darunter steht jede passende Verzauberung mit Bild, der Wirkung jeder Stufe („I +20 %“), dem Knopf „Verzaubern“ und links davon immer der Preis, auch solange die Forschung noch fehlt; was fehlt, steht neben dem Namen. Wer nichts Passendes dabei hat, sieht alle Verzauberungen zum Nachlesen.
Jeder Gegenstand hat **Slots** (Bronze 1, Eisen 2, Stahl 3, …). Solange es für Waffen und Rüstungen nur je eine Verzauberung gibt, haben sie höchstens einen: Ein Platz, der
nie voll wird, sieht aus wie ein Fehler. Kommen aus der Tabelle weitere dazu, wachsen die Plätze mit (`"enchant_slots"` in `data/items.json`, ein Test zählt nach).

| Verzauberung | Für | Wirkung |
|---|---|---|
| Effizienz I–III | Werkzeug | schneller abbauen |
| Glück I–III | Werkzeug | Chance auf doppelte Rohstoffe |
| Weitsicht | Werkzeug | auch härtere Blöcke abbaubar (eine Stufe über dem Material) |
| Schärfe I–III | Waffe | mehr Schaden |
| Feuer | Waffe | Brandschaden, zündet Holzblöcke an |
| Frost | Waffe | verlangsamt Gegner |
| Blitz | Waffe | springt auf nahe Gegner über |
| Schutz I–III | Rüstung | weniger Schaden |
| Dornen | Rüstung | Angreifer nimmt Schaden |
| Leichtfuß | Rüstung | schneller laufen |

Verzauberungen gibt es für die **eigene Figur** und (ab Elementarmagie) als **Forschung für ganze
Einheitentypen** („alle Schwertkämpfer: Schärfe I").

## 6. Forschung & Aufrüstungen – Kategorien

- **Werkzeuge:** Abbau-Tempo, welche Blöcke Dorfbewohner abbauen können (Eisenerz braucht Bronzewerkzeug usw.);
  schaltet außerdem die Rezepte für Stein-, Bronze- und Eisenwerkzeug frei (siehe 6a)
- **Militär:** Waffen, Rüstung, Reichweite, neue Einheiten
- **Bau:** Blockhärte, neue Gebäude, Mauern, Zeitalter-Aufstieg
- **Wirtschaft:** Tragekapazität, Lager, Bevölkerungslimit
- **Magie:** eigener Baum (siehe oben)
- **Raketen:** roter Faden durch die Technik-Zeitalter

**Forschungsbaum (Taste R):** Forschungen kosten **Forschungspunkte** und etwas Rohstoffe und wirken sofort.
Punkte gibt es durch:
- **Denkerhütte:** 12 Punkte je Minute (ab dem Mittelalter die Schreibstube noch einmal so viele), und jedes Dorf darf nur eine haben (`"limit"` in `buildings.json`, die Baustelle zählt schon). Wer aus
  einem alten Spielstand mehrere hat, behält sie, und alle arbeiten. Eine neue geht erst, wenn keine mehr steht
- **Seltenes:** Bronze und Eisen bringen einen halben Punkt, sobald sie im Dorf-Vorrat ankommen, Kristall einen ganzen (`research_value` in
  `items.json`). Stein, Holz, Lehm, Erde, Sand und Erze bringen nichts
- **Meilensteine** (`data/milestones.json`): einmalige Punkte für 29 Ziele in drei Gruppen: Dorf (z. B. erstes Lager, Bronzezeit, zehn und vierzig
  Leute), Rohstoffe (z. B. erstes Kupfer, erster Fund, tausend Blöcke abgebaut), Kampf und Magie (z. B. erster Angriff abgewehrt, Anführer besiegt, fünfzig
  Gegner besiegt, Eisenrüstung, Verzauberung der Stufe III). Der Gegner bekommt sie nach denselben Regeln

Punkte sind knapp, man muss sich entscheiden: Sie kommen aus Zeit und aus Taten, nicht aus Abraum.

**Eins von beiden:** An drei Stellen wählt man für immer (`"choice"` in `techs.json`). In der Bronzezeit sind das **Schreiber** (Denkerhütte und Schreibstube bringen
ein Drittel mehr Punkte, gut für Magie) oder **Vorarbeiter** (alle bauen 25 % schneller ab, die Leute laufen 10 % schneller, gut für ein großes Heer).
In der Eisenzeit sind es **Wächter** (Türme und Burg machen 50 % mehr Schaden, alle Gebäude halten 50 % mehr aus, gut für den, der sich daheim verteidigt) oder
**Feldherren** (Soldaten und Figur machen 20 % mehr Schaden, die Figur mit jeder Waffe und jeder Fähigkeit, gut für den, der angreift). „Wächter“ gilt sofort auch für Häuser, die schon stehen. Ihre
Lebenszahl bleibt, es geht nur weniger davon weg.
„Schreiber“ ist billig (50 Punkte) und hat sie nach gut zwölf Minuten wieder hereingeholt, „Vorarbeiter“ wirkt stärker und kostet 90.
Beide Kacheln stehen direkt untereinander, auf der Fuge sitzt das Schild „oder“. Der erste Klick fragt nach („Noch einmal klicken: … gilt für immer,
… fällt weg.“), der zweite gilt, ein Doppelklick zählt als einer. Die andere Seite bleibt danach zu („nicht gewählt“), auch nach dem Laden.
In der Pulverzeit sind es **Rekruten** (zehn Plätze mehr, und jede Ausbildung dauert nur halb so lange, auch die, die gerade läuft: gut für viele Billige) oder
**Garde** (Soldaten und Figur machen 25 % mehr Schaden, dazu eine Rüstung mehr: gut für wenige Teure wie die Ritter). Beide kosten 250 Punkte und gelten sofort
auch für alle, die schon da sind.

Der Baum ordnet sich selbst aus `techs.json` an: je Zeitalter eine Spalte, jede Forschung ist eine Kachel mit Bild und Preis, ihre Folgen
stehen darunter, Linien zeigen den Weg: grün geschafft, hell geht jetzt, dunkelbraun gesperrt. Ein blauer Rand heißt: Das geht jetzt. Grüner Rand mit Haken:
erforscht. Dunkler und mit Schloss: gesperrt. Gold liegt um das, was unten „Als Nächstes“ heißt. „Aufsteigen“ ist ein Brett oben in der nächsten Spalte und
wird golden, sobald der Klick etwas tut; vorher nennt es die Forschung, die zuerst kommt („Erst Steinwerkzeug“), oder zeigt den Preis. In der Zeile unten
steht, was eine Forschung bringt, was sie freischaltet („Neu: Schmiede, Speerträger …“, aus den Daten) und alles, was noch fehlt; zeigt die Maus auf nichts,
steht dort das Nächste, was man erforschen kann. **Forschung, Magie, Klasse und Ziele** sind Reiter eines Fensters, die Tasten `R`, `M` und `K` führen direkt
zu ihrer Seite, auch von einer anderen aus. **Ziele** ist ein Regal für alle Meilensteine: Was erreicht ist, steht in Farbe darauf, was fehlt wie aus Holz
geschnitzt. Auf drei goldenen Tafeln stehen die nächsten Ziele mit Satz, Punkten und Stand („12 von 50“), unten, was im laufenden Zeitalter neu ist (`"news"` in
`ages.json`). Abzuholen ist dort nichts, die Punkte kommen von selbst.

**Ein neues Zeitalter wird gefeiert:** Nach dem Klick auf „Aufsteigen“ geht das Fenster zu, und oben rollt für zehn Sekunden ein Banner auf: der Name
und drei Zeilen, was jetzt geht (`"news"` in `data/ages.json`). Das Spiel läuft weiter, Klicks gehen hindurch. Eine neue Stufe der Klasse meldet
sich erst danach, und wer gleich noch ein Zeitalter erreicht, sieht beide Banner nacheinander.
Endet das Spiel mit dem Aufstieg (Modus „Schnell“), steht nur „Gewonnen!“ da. Steigt der Gegner auf, kommt kein Banner.

## 6a. Herstellen, Werkzeug und Waffen der Figur

**Herstellen im Raster.** Das Inventar (Taste I) hat ein Raster mit 2×2 Feldern, **Werkbank** und **Schmiede**
(Taste E) eines mit 3×3. Man legt Rohstoffe in einem Muster hinein und nimmt das Ergebnis heraus.
- Linksklick nimmt einen Stapel an den Mauszeiger oder legt ihn ab; Rechtsklick legt ein Stück ab oder nimmt die Hälfte. Ziehen mit
  gehaltener Taste geht auch: Losgelassen wird über dem Feld, in das der Stapel soll.
- Das Raster ist eine Platte aus Bohlen mit ausgestochenen Mulden, unterwegs mit vieren: In den anderen fünf stecken Stopfen. Das Ergebnis liegt auf einem blauen Tuch daneben, auf der Schiefertafel steht alles in Worten, auch, dass an der Werkbank alle neun offen sind.
  Darunter Rucksack, die eigene Figur mit ihrer Rüstung und die Schnellleiste.
- Rechts im Fenster stehen alle Rezepte (`data/recipes.json`, eigene Rezepte) auf fünf Reitern: Alltag, Werkzeuge, Waffen, Rüstung, Bauen. Jedes hat Bild, Namen und Zutaten. Was gerade geht, steht vorn
  und hell, dann, wofür Zutaten fehlen, zuletzt das Gesperrte mit Schloss und dem Namen der Forschung oder des Gebäudes, das fehlt. Zeigen nennt auf der Tafel Namen, Zutaten und den Grund oder was fehlt, bei einer
  Forschung auch die Taste dorthin. Es zählt nur, was man bei sich hat; liegt Fehlendes im Dorf-Vorrat, steht dabei, dass man es am Lager holt. Ein Klick legt das Rezept blass ins Raster, das Hinlegen bleibt beim Spieler (wer gleich auf das blasse Ergebnis klickt, liest das auf der Tafel). Was von etwas anderem noch dort
  liegt, geht dabei zurück ins Inventar; passt es nicht hinein, bleibt alles, wie es ist. Ein Muster darf im Raster verschoben oder seitlich gespiegelt liegen.
- Stein-Werkzeug braucht die Forschung Steinwerkzeug. Bronze und Eisen gehen nur an der Schmiede und nach der
  passenden Forschung.
- Bezahlt wird nur aus dem Inventar. Am **Lager** (Taste E) nimmt man Rohstoffe aus dem Dorf-Vorrat heraus: Es ist ein Regal mit einem Fach je Art (Rohstoffe, dann wie die Reiter der
  Werkbank), die Zahl steht auf dem Brett. Linksklick ein Stapel, Rechtsklick ein Stück, darunter steht, was man gerade zeigt und wie viel man davon bei sich hat.
- Reihenfolge am Anfang: Holz mit der Hand → Bretter → Stöcke → Werkbank → Holz-Spitzhacke → Stein.

**Baublöcke** machen ein selbst gebautes Haus schön, stärker als Stein ist keiner. Alle gehen im Inventar, ohne Werkbank (Gruppe „Bauen“):
- Aus Lehm und dem, was man ohnehin hat: Fachwerk (Bretter, Lehm), Lehmputz (Lehm, Erde), Bruchstein (Stein, Lehm). Pflaster aus Stein, Holzschindeln aus
  Brettern. Ziegel aus Lehm brauchen die Forschung „Feuer“. Bretter lassen sich jetzt auch setzen.
- Strohdach aus Stroh: Das gibt jedes Gras, das man wegschlägt, auch Farn, Schilf und Büsche. In einer Welt von früher wächst keins, dort geht nur dieses Dach nicht.
- Glas aus Sand, in Welten ohne Sand aus Feuerstein, beides nach „Feuer“. Man sieht hindurch, und die Sonne scheint durchs Fenster ins Zimmer. Für alle
  anderen ist es ein fester Block.
- Laternen, zwei aus Eisen, Glas und Fackel: Sie leuchten einen Block weiter als eine Fackel und verhalten sich sonst wie sie (6g).
- Es werden so viele Blöcke, wie Rohstoffe hineingehen (nur bei Laternen zwei aus drei Teilen), und jeder kommt beim Abbauen ganz zurück, egal womit:
  Umbauen kostet nichts.

**Werkzeug in der Hand.** Spitzhacke, Axt und Schaufel gibt es in Holz, Stein, Bronze und Eisen (Stufe 1–4).
- Jeder Block nennt in `blocks.json` seine Werkzeug-Art (`tool`) und die nötige Stufe (`tool_level`).
- Die passende Art baut schneller ab. Stein und Erz geben nur mit einer Spitzhacke ab der nötigen Stufe etwas her;
  sonst dauert es lange und es gibt nichts.
- Wer mitten im Abbauen ein anderes Feld der Schnellleiste wählt, fängt den Block von vorn an.
- In der Ich-Sicht sieht man immer die eigene Hand im Ärmel der Klasse, auch wenn sie leer ist: Dann hält sie sich tiefer am Bildrand. Sie wippt im Takt der Schritte, bleibt beim Springen zurück,
  federt beim Landen und stößt beim Schuss zurück. Die Kamera wackelt dabei nie. Was in der Hand liegt, sieht aus wie in der Welt: nachts grauer, unter der Erde dunkel.
- Von außen haben Sprung und Fall je eine eigene Haltung, bei der Figur und bei allen Leuten. Eine Stufe hinunter zählt nicht als Fall.
- Für die Figur zählt das Werkzeug in der Hand. Für Dorfbewohner und das Gegner-Volk zählt weiter die Forschung.

**Haltbarkeit.** Jeder abgebaute Block und jeder Schlag nutzt das Stück in der Hand ab (`durability` in
`items.json`). Ein Balken am Feld zeigt den Rest; am Ende zerbricht es (weiter geht es erst nach dem Loslassen
der Taste). Rüstung hält ewig.

**Schlag-Aufladung.** Ein Schlag trifft erst nach kurzer Pause voll (`attack_cooldown` in `player.json`).
Halten schlägt im Takt mit voller Kraft; wer schneller klickt, trifft schwächer. Die Rüstung des Gegners zählt
zuerst, dann die Aufladung. Anzeige über dem Fadenkreuz.

Offen (Vorschläge): Bretter als setzbarer Block, mehrere Stücke auf einmal herstellen, Reparieren von Werkzeug, Rüstung im Raster in mehreren
Teilen.

## 6b. Spielmodi und Speichern

- **Schnell:** kurze Partie, schnellere Punkte und Bauzeiten, kleines Ziel
- **Normal**
- **Lang:** langsamerer Fortschritt, große Ziele
- **Endlose Welt:** die eigene Welt bleibt gespeichert, das Spiel ist nie „aus“

**Stand Etappe 10 (umgesetzt):**
- **Programm-Symbol und Startbild:** ein blaues Banner, darauf eine Pfeilspitze aus Feuerstein am Schaft, ohne Schrift. So sieht die Programmdatei aus, und so
  steht es die ersten Sekunden auf dem dunklen Braun, aus dem dann der Startbildschirm wird.
- **Startbildschirm:** Dahinter lebt ein Dorf im Abendlicht, die Kamera umkreist es langsam (`data/menu.json`: Lage, Häuser, Leute, Bäume, Kamera). Bei
  Grafik „Niedrig“ und auf einem PC, der nicht mitkommt, ist es ein stehendes Bild.
  - „Weiterspielen“ lädt mit einem Klick den jüngsten Stand, der sich laden lässt; welcher das ist, steht darunter. „Neues Spiel“ nimmt den ersten leeren
    der drei Plätze, sonst wählt der Spieler in der Liste. Danach kommen Modus mit der Zahl der Welt (siehe 6j), Schwierigkeitsgrad (siehe 7) und
    Klasse (siehe 6e). Jede Wahl ist eine Kachel mit Bild und zwei kurzen Zeilen, darunter steht mehr. Ein Klick wählt nur, der blaue Knopf
    unten rechts geht weiter („Weiter mit ‚Normal‘“, „Als Magier beginnen“), ebenso ein Doppelklick oder Enter. „Normal“ und „Mittel“ tragen das
    Fähnchen „Empfohlen“ und sind anfangs gewählt. Wer zurückblättert, findet jede seiner Wahlen wieder. Ohne Gegner steht bei Magier, Krieger und
    Schütze „Diese Klasse ist vor allem zum Kämpfen da.“, und anfangs ist der Heiler gewählt.
  - „Spielstände“ ist die Liste aller drei Plätze mit „Weiterspielen“, „Neues Spiel“ und „Löschen“.
  - Ab dem ersten Sieg zeigt unten rechts eine Tafel, mit welcher Klasse man auf welchem Schwierigkeitsgrad schon gewonnen hat (siehe 7).
  - Esc geht auf jeder Seite dorthin, wohin auch „Zurück“ führt. Alles geht auch mit Pfeiltasten und Enter: Der gewählte Knopf hat einen goldenen Rand, lange Texte rollen mit den Pfeiltasten.
- **Löschen** räumt nach einer Rückfrage den ganzen Platz. Die Dateien bleiben mit neuem Namen im Ordner der Spielstände, das Spiel zeigt sie nur nicht mehr.
- **Mitwirkende und Lizenzen:** Der Text aus `assets/lizenzen.txt`, dieselbe Datei wie `LIZENZEN.txt` in der ZIP. Auf Englisch aus `assets/texte/lizenzen_en.txt`.
- Danach steht ein Ladebild mit Balken und dem Ziel des Modus, bis die Landschaft fertig ist (höchstens rund 10 Sekunden, dann genügt das Land
  in der Nähe). So lange vergeht keine Spielzeit. Wer das Fenster dabei schließt, geht ohne Speichern.
- Modi stehen in `data/modes.json`. Jeder hat ein Ziel (`goal`) und Tempo-Faktoren (`factors`), die beim Einlesen auf
  Zahlen der anderen Dateien wirken (Bauzeit, Ausbildung, Schmelzen, Forschungspunkte, Nachwachsen, Angriffs-Uhr).
  - Schnell: alles doppelt so schnell; wer zuerst die Bronzezeit erreicht, gewinnt (Hauptlager zerstören zählt auch).
    Der Gegner erreicht sie auf „Mittel“ nach etwa 15 Minuten (`after` im Bauplan in `data/ai.json`). Nebenan wohnen hier immer die Eberleute (siehe 7).
  - Normal: Hauptlager des Gegners zerstören.
  - Lang: Bauen, Ausbilden und Schmelzen dauern anderthalbmal so lang, Forschungspunkte gibt es zwei Drittel so viele; alle Gebäude des Gegners zerstören.
  - Endlose Welt: kein Spielende, mit Gegner. Endlose Welt, friedlich: ohne Gegner (`"enemy": false`).
- Gespeichert wird automatisch alle 5 Minuten (`autosave_minutes` in `data/settings.json`), beim Beenden und von Hand
  im Menü (Esc). Im Spielstand: Schwierigkeitsgrad, geändertes Gelände, Figur mit Inventar, Klasse, Erfahrung und Klassenbaum, beide Dörfer (Vorrat, Gebäude, Baustellen,
  Warteschlangen, Forschung), Einheiten, Anführer und Angriffs-Uhr des Gegners, nachwachsende Bäume, Funde, Spielende, Spielzeit, Tageszeit und ob die
  Einführung vorbei ist.
- **Kein Stand geht verloren:** Je Platz liegen der letzte und der vorige Stand auf der Platte. Eine Prüfzahl verrät jeden Schaden an der Datei,
  etwa nach einem Stromausfall. Dann steht am Platz „Der letzte Spielstand ist beschädigt oder fehlt“ mit den Daten des vorigen Stands und dem
  Knopf „Vorigen Stand laden“. Ein beschädigter Stand (der letzte wie der vorige) wird nie gelöscht, nur beiseitegelegt.
- **Eine Minute Abstand:** Wer zweimal innerhalb einer Minute speichert, behält als vorigen den älteren Stand, der dazwischen entfällt.
  Frisch Gespeichertes liegt erst nach einigen Sekunden wirklich auf der Platte: So trifft ein Stromausfall nicht beide Stände.
- **Zwei Spiele je Platz:** Wer auf einem belegten Platz „Neues Spiel“ wählt, behält das alte. Es steht als „voriges Spiel“ darunter, mit dem Knopf
  „Voriges Spiel laden“. Dann tauschen die beiden. Weiterspielen ersetzt das andere nie. Erst ein drittes Spiel auf demselben Platz verdrängt das vorige
  aus der Liste; davor steht orange da, welches. Gelöscht wird es auch dann nicht, seine Datei bleibt mit neuem Namen im selben Ordner.
  Erkannt werden Spiele an einer Kennung in den Kopfdaten (`game`), bei Ständen von früher ergibt sie sich aus dem Inhalt.
- **Stand aus einer neueren Fassung** (jemand startet noch einmal eine ältere):
  - Hat er neue Blöcke oder eine Klasse, die es hier nicht gibt, steht er als „nicht ladbar: Stammt aus einer neueren Spielversion“ da, auch als voriges
    Spiel. Lädt der Stand davor noch, bietet der Platz ihn an. Wer ihn nimmt, sieht den neueren danach als voriges Spiel. Ist das schon belegt, steht
    vorher orange da, dass der neuere aus der Liste verschwindet, und seine Datei bleibt.
  - Kennt die ältere nur einzelne Gebäude, Leute, Gegenstände oder Fähigkeiten nicht, lädt sie ihn ohne diese. 20 Sekunden lang steht unten, was fehlt,
    z. B. „2 Gebäude, 1 Mensch“, und dass man am besten die neueste Version startet. Gespeichert wird weiter. Weil schon das Beenden speichert, steht der
    volle Stand ab dem Laden auch als voriges Spiel da: Dort findet ihn die neueste Version wieder. Ist das schon belegt, bleibt nur seine Datei.
- **Nach jedem Fassungswechsel** bleibt vom Spiel der letzte Stand der alten Fassung liegen, auch wenn danach oft gespeichert wird: eine Datei je Wechsel.
- **Speichern geht sofort,** auch kurz nach dem Start, wenn die Landschaft noch lädt. Der Stand zeigt genau den Augenblick, in dem es beginnt.
- **Rückfrage vor dem Überschreiben:** Liegt auf dem Platz inzwischen ein anderer Stand (Spiel in zwei Fenstern offen, Datei hineinkopiert), steht
  das Spiel still und zeigt beide mit Klasse, Spielzeit und Datum: „Überschreiben“, „Nicht speichern“ oder Esc. Verschwindet dadurch ein weiteres Spiel
  aus der Liste, steht auch das da. Die erste Sekunde sind die Knöpfe grau, damit kein Klick aus dem Kampf antwortet. Kommt während der Frage
  noch ein neuerer Stand auf den Platz, fragt das Spiel mit den neuen Angaben noch einmal. Der überschriebene Stand bleibt liegen: als voriger, wenn er
  aus demselben Spiel ist, sonst als voriges Spiel. Das automatische Speichern fragt wegen desselben Stands nur einmal.
- **Solange nicht gespeichert wird** (abgelehnt oder fehlgeschlagen), steht oben links in der Dorf-Tafel: „Wird gerade nicht gespeichert! Zum Speichern: Esc, dann
  „Speichern““. Lässt sich eine Datei nicht umbenennen, meldet das Spiel „Speichern fehlgeschlagen!“, und die älteren Stände bleiben, wie sie waren.
- **Fehler hinterlassen eine Spur:** Die Versionsnummer, z. B. „Version 0.1 vom 24.12.2026 (9de1bfc)“, steht auf dem Startbildschirm unten rechts,
  unten im Menü (Esc) und in jedem Spielstand. Jeder Start schreibt einen Bericht auf den PC: Version, Windows, Grafikkarte, dann mit Uhrzeit die
  Meldungen an den Spieler, geöffnete Fenster, Angriffe und Fehler. Die letzten fünf bleiben. Endete das Spiel nicht normal, steht das beim nächsten
  Start auf dem Startbildschirm, mit dem Knopf „Bericht-Ordner öffnen“. Verschickt wird nichts.
- Bewusst einfach: Einheiten merken sich Ort, Leben, Getragenes und den Befehl des Spielers – nicht, was sie in dem
  Augenblick gerade taten. Fliegende Pfeile gehen verloren.
- Solange das Menü (Esc) offen ist, steht das Spiel still.
- Offen (Vorschlag): Spielstand umbenennen.

## 6c. Schusswaffen (Pulverzeit)

- **Weg dahin:** Eisenwerkzeug und Burgenbau → Aufstieg in die Pulverzeit (500 Stein) → Forschung Schusswaffen (Pistole, 100 Punkte) →
  Dauerfeuer (Maschinengewehr, 150) → Raketentechnik (250). Nach „Schusswaffen“ gehen auch die „Geschütztürme“ (200).
- **Schwefel** (gelbe Punkte im Stein, 2–10 Blöcke unter der Steinoberkante, mindestens Bronze-Spitzhacke) und Holz
  werden in der **Pulvermühle** zu Schießpulver. Aus Eisen und Schießpulver entstehen an der Schmiede Kugeln und Raketen.
- **Figur:** Mit einer Schusswaffe in der Hand schießt die linke Maustaste immer (kein Abbauen, kein Schlagen).
  Jeder Schuss verbraucht Munition aus dem Inventar und nutzt die Waffe ab. Die Zahl steht über der Schnellleiste,
  der Balken am Fadenkreuz zeigt, wann die Waffe wieder bereit ist. Schärfe wirkt auch auf Schusswaffen.
- **Pistole:** ein Schuss je Klick, genau. **Maschinengewehr:** Dauerfeuer beim Halten, streut.
  **Raketenwerfer:** langsames Geschoss, Explosion mit Schaden im Umkreis und Krater.
- **Explosionen** treffen nur Feinde des Schützen (nicht ihn selbst, nicht seine Leute und Gebäude). Der Boden unter
  Gebäuden und Bäumen bleibt stehen. Gesprengte Blöcke geben nichts her.
- **Einheiten:** Pistolenschütze, MG-Schütze und Raketenschütze aus der Kaserne. Sie kosten Eisen und Schießpulver,
  brauchen danach aber keine Munition (wie der Bogenschütze). Auch das Gegner-Volk steigt so weit auf.
- **Jede ist gegen jemanden gut:** Rüstung zieht von jedem Treffer etwas ab, viele kleine Treffer prallen also an ihr ab, ein großer nicht.
  - Pistolenschütze: der Schnellste, muss aber bis auf 8 Blöcke heran. Schlägt Ritter und Raketenschützen, verliert gegen MG-Schützen.
  - MG-Schütze: hält aus 16 Blöcken ganze Trupps auf, läuft aber am langsamsten.
  - Raketenschütze: schießt mit 20 Blöcken am weitesten und richtet an Gebäuden sechsfachen Schaden an (`"building_factor"`). Wer näher als
    6 Blöcke steht, den trifft er nicht (`"min_range"`), an einem Gebäude darf er direkt danebenstehen. Er braucht jemanden vor sich.
  - Gemessen bei gleichem Eisen (60 je Seite), egal wer angreift: siehe `tools/messen/messwerte.txt`, „Rollen der Einheiten“.
- **Wird einer getroffen, wehrt sich der ganze Trupp:** Wer bereitsteht, folgt oder vorrückt, geht auch auf einen Schützen los, der weiter weg
  steht, als er selbst sieht, und wer bei ihm bereitsteht, geht mit.
- **Geschützturm** (`cannon_tower` in `data/buildings.json`): 200 Stein, 15 Eisen, 20 Schießpulver, 800 Leben und zwei Plätze im Dorf für seine Besatzung.
  Alle vier Sekunden eine Kugel, 20 Blöcke weit. Sie trifft alle Gegner im Umkreis von 2,5 Blöcken, in der Mitte mit 30 Schaden. **Eigene Leute, Häuser und
  Blöcke bleiben heil**, sie reißt auch keinen Krater: Ein Turm, der die eigene Mauer zerlegt, wäre eine Strafe fürs Bauen.
  - Das Rohr dreht sich erst zum Ziel, dann fällt der Schuss, mit Feuer und Rauch aus der Mündung. Wer weiterläuft, weicht der Kugel aus, die hinter ihm nicht.
  - Näher als fünf Blöcke an seiner Mitte trifft er niemanden: Er braucht Leute vor sich, wie der Raketenschütze.
  - Angreifer nehmen ihn sich zuerst vor, wie den Wachturm (6k). Raketenschützen schießen genauso weit und machen an Häusern sechsfachen Schaden.
  - Er schießt lieber auf jemanden, der frei steht, als durch die eigene Burg hindurch. Steht niemand frei, schießt er trotzdem.
  - Gemessen (vier bis zehn Kämpfe, `tools/messen/messwerte.txt`): Zwölf gemischte Angreifer schlagen acht eigene Leute jedes Mal. Steht ein Geschützturm dabei,
    gewinnen die acht drei von vier Kämpfen, gegen sechzehn acht von zehn. Ohne Leute verlieren auch zwei Türme gegen sechzehn fast immer (neun von zehn), einer
    fällt nach 14 Sekunden. Sind drei Raketenschützen dabei, fällt meist auch gleich das Lager.
- **Mündungsfeuer:** kurzer Feuerstoß an der Waffe bei jedem Schuss, bei der Figur, bei allen Schützen und am Geschützturm (`"flash"` = Größe in Blöcken). Sein Licht
  auf Wänden und Boden brennt bei Dauerfeuer gleichmäßig durch, es flackert nie.
- **Daten:** Waffe der Figur = Block `"ranged"` bei `"equipment"` in `items.json`, Einheit = `"ranged"` in `units.json`,
  Explosion = `"explosion": {radius, edge_damage, crater, color}`. Eine weitere Schusswaffe braucht nur Daten.

## 6d. Töne und Musik
- Alle Töne stehen in `data/sounds.json` (Dateien, Lautstärke, Hörweite). Blöcke nennen ihr Material (`"sound": "stone"`),
  Schusswaffen und Gebäude mit Rezept ihren Ton. Geschosse nennen, wie sie stecken bleiben (`"lands"`), der Bogen das Spannen (`"draw"`),
  Einheiten ihren Schlag (`"strike"`). Ein neuer Block oder eine neue Waffe braucht dafür keinen Code.
- Jedes Material hat vier Töne: schlagen (`hit_…`), abbauen (`break_…`), setzen (`place_…`, kurz und dumpf) und betreten (`step_…`).
- Wichtiges ist lauter: Warnung und eigener Schaden, dann die eigene Handlung, Kampf in der Nähe, Dorf, Musik, ganz leise die Umgebung.
- In der Welt kommen Töne aus ihrer Richtung und werden mit der Entfernung leiser; außer Hörweite wird nichts abgespielt.
  Gehört wird am Kopf der Figur, auch in der Außensicht.
- In der Karte hört man, was in der Bildmitte geschieht: Jeder Ton reicht dort weiter (`"map_range"` in `data/settings.json`), dafür sind
  höchstens vier Arbeitsschläge zugleich zu hören (`"map_voices"`). Herausgezoomt wird es leiser.
- Jede Handlung klingt: springen und aufkommen, schlagen und danebenschlagen, Bogen spannen und lösen, Block aufheben, Fenster und Karte auf und zu,
  Gegenstand nehmen und ablegen, Rüstung anlegen, herstellen, umwandeln, zaubern. Stumm sind nur Ansicht wechseln, Zoom und Speichern.
- Geht etwas nicht, klopft es dumpf und leise (`denied`), auch beim Klick auf eine gesperrte Kachel, bei gehaltener Maustaste nur einmal.
  Eine Fähigkeit, die noch wartet, klopft anders (`not_ready`).
- Wer getroffen wird, ist zu hören: Aufprall und Stimme. Die eigene Figur hat eigene Stimmen, alle sind echte Aufnahmen.
- Was oft kommt, ist leise, kurz und klingt nicht zweimal gleich: mehrere Fassungen, dazu leicht wechselnde Tonhöhe.
- Auswählen, ein Befehl und ein Angriffsbefehl haben je einen eigenen kurzen Ton.
- Der eigene Schuss, „Gebäude fertig“, „Einheit fertig“ und die Alarmglocke vor einem Angriff haben keinen Ort: man hört sie
  immer, auch in der Karte.
- Schritte hört man nur von der eigenen Figur.
- Umgebung: Es ist nie totenstill. Draußen hört man Wind und Vögel, nachts Grillen, unter Tage ein dumpfes Rauschen mit einzelnen Tropfen, nahe an
  einem Dorf Feuer und Treiben. Das wechselt weich, in der Karte nach der Bildmitte, und schweigt im Esc-Menü.
- Musik: elf ruhige Stücke (gut 27 Minuten) in zufälliger Reihenfolge, dazwischen Pausen. Nie läuft dasselbe zweimal hintereinander.
- Kampfmusik: drei Stücke. Sie beginnt, wenn in der Nähe die Figur, eigene Leute oder eigene Gebäude getroffen werden oder die Figur einen Gegner
  trifft. 30 Sekunden nach dem letzten Treffer wird es wieder ruhig. Kämpfe weit weg hört man nicht. In der Karte zählt, was man gerade ansieht.
- Bei Sieg und Niederlage erklingt eine eigene Melodie, solange schweigt alle andere Musik.
- Drei Regler in den Einstellungen (siehe 6f): Gesamt, Geräusche, Musik.

## 6e. Klassen der Figur

Beim neuen Spiel wählt man als Letztes eine Klasse. Sie gilt für die ganze Partie. Unter den Figuren stehen die drei
Fähigkeiten der Klasse mit Bild, auf die man gerade zeigt. Alte Spielstände fragen beim Weiterspielen einmal nach und
beginnen bei Stufe 1.
Jede Figur steht auf einer kleinen Bühne, in eigener Haltung und im Licht ihrer Farbe: Feuer über der Hand des Magiers, der Kranz der Heilerin, Schwert, Spitzhacke,
gespannter Bogen. Es bewegt sich nur die gewählte und die unter der Maus (`"stage"` in `data/classes.json`).

| Klasse | Grundwerte | Q (von Anfang an) | C (ab Stufe 1) | T (ab Stufe 4) |
|---|---|---|---|---|
| Magier | Energie lädt schneller, weniger Leben | Feuerkugel | Frostkreis | Feuerbrocken |
| Heiler | erholt sich dreimal so schnell | Heilkreis | Schutzsegen | Große Heilung |
| Krieger | mehr Leben, Treffer geben Energie | Sturmlauf | Rundumschlag | Hornstoß |
| Baumeister | baut doppelt so schnell, Abbauen gibt Energie | Arbeitsrausch | Sprengladung | Alle anpacken |
| Schütze | stärkere Fernwaffen, etwas weniger Leben, startet mit Bogen im Gepäck | Ausweichsprung | Pfeilfächer | Pfeilregen |

- **Erfahrung** gibt es für abgebaute Blöcke (nach Härte), fertige eigene Gebäude, besiegte Gegner (auch durch eigene Soldaten)
  und Meilensteine. Acht Stufen; jeder Aufstieg bringt einen **Klassenpunkt** und macht alle Fähigkeiten 10 % stärker.
  Das goldene Tuch dazu geht, sobald der letzte freie Punkt vergeben ist.
  Gerechnet ist die höchste Stufe im Modus „Normal“ nach etwa 100 Minuten erreicht.
- **Klassenbaum (Taste K):** je Klasse drei Fähigkeiten und sieben Verbesserungen auf den Stufen 1, 4 und 6. Q ist von Anfang an
  gelernt; für die übrigen neun Felder gibt es nur sieben Punkte, man muss sich also entscheiden.
- **Umlernen:** „Punkte neu verteilen“ unter dem Klassenbaum gibt alle Punkte zurück, kostet aber Holz und Stein je gelerntem Feld.
- **Energie und Wartezeit:** Fähigkeiten kosten Energie (blauer Balken neben dem Leben, lädt von selbst nach) und brauchen danach
  eine Pause. Fähigkeiten gehen nicht in der Kartenansicht und nicht im Bau-Modus.
- **Bogen und Pfeile** kann jede Klasse herstellen (Bogen nach der Forschung Steinwerkzeug, Pfeile sofort).
- **Kein Freund-Beschuss:** Fähigkeiten treffen nur Gegner und deren Gebäude; heilen und stärken nur die eigenen Leute.
- **Daten:** alles in `data/classes.json`. Eine neue Klasse, ein neues Feld oder andere Zahlen brauchen keinen Code, solange die
  Arten von Fähigkeiten reichen (`"kind"`): `circle` (Umkreis), `shot` (Geschoss; `building_factor` = so viel vom Schaden kommt
  an Gebäuden an, ohne Angabe alles), `blast` (Sprengladung), `leap` (Sprung),
  `rain` (Pfeilregen). Zahlen im Text (`{damage}`, `{radius}` …) füllt das Spiel aus den Werten. Auf der Auswahlseite passen im
  kleinsten Fenster fünf Klassen nebeneinander; für eine sechste müsste die Seite umgebaut werden.
- **Stärke:** In Probekämpfen im echten Spiel eingestellt. Mit Klasse ist das Spiel leichter als ohne, weil das Gegner-Volk
  keine Klassen hat. Seine Angriffe sind darauf abgestimmt (siehe 7).
- Bewusst einfach: Wände schützen nicht vor Umkreis-Fähigkeiten. Energie, Wartezeiten und laufende Wirkungen stehen nicht im
  Spielstand.
- Offen (Vorschläge): eigene Waffen je Klasse (z. B. Zauberstab), beschworene Helfer, Klassen für das Gegner-Volk.

## 6f. Einstellungen
- Ein Fenster für alles, erreichbar vom Startbildschirm und im Menü (Esc). Jede Änderung wirkt sofort und gilt auch nach dem Neustart.
- **Sprache:** ganz oben auf der ersten Seite, Deutsch oder English. Ohne Wahl gilt die Sprache des PCs, und alles außer Deutsch wird Englisch. Umstellen wirkt im
  Startbildschirm sofort, in einer Partie ist die Zeile gesperrt und sagt, wo es geht. Alle Texte sind übersetzt, ein Test meldet jeden neuen ohne Englisch. Aufbau: `TECHNIK.md`, „Sprachen“.
- **Allgemein:** Vollbild (auch F11), Größe der Oberfläche (80 bis 110 %), Blickfeld (60 bis 90 Grad, vorgegeben sind 70), Empfindlichkeit der Maus, hoch und runter
  umkehren, Lautstärke gesamt, Geräusche und Musik, Helligkeit bei Nacht und unter der Erde (70 bis 200 %), Kasten „Nächster Schritt“ an oder aus.
- **Grafik:** drei Stufen (Niedrig, Mittel, Hoch), dazu einzeln Sichtweite, Schatten, Kantenglättung, Auflösung der Welt und Bilder pro Sekunde.
  Wer einzeln umstellt, spielt mit „Eigenen Werten“. Eine Stufe zu wählen verwirft sie, nur die Bildrate bleibt.
- **Steuerung:** jede Eingabe mit ihrer Taste auf einen Blick, geordnet nach Figur, Karte und Leute befehligen. Umlegen: Taste anklicken, neue
  drücken, fertig. Alle Texte im Spiel nennen danach die neue Taste. Namen und Reihenfolge stehen in `data/controls.json`.
  - Liegt auf der neuen Taste schon etwas, tauschen beide: So bleibt nichts ohne Taste. Das zählt nur, was zugleich gilt: Q löst bei der Figur
    eine Fähigkeit aus und dreht in der Karte das Bild, das stört sich nicht.
  - Fest sind Esc, F11 und die Maus in Fenstern und Karte, damit sich niemand aussperrt. Tasten-Kombinationen wie Strg+K gibt es nicht, denn dann
    löste Strg+K auch K aus. Das Mausrad geht nicht für alles, was man gedrückt hält.
- Vorgaben und Stufen stehen in `data/settings.json`. Gemerkt wird nur, was der Spieler anders haben will (`user://options.cfg`): So kommen bessere
  Vorgaben aus einer neuen Fassung auch bei ihm an.
- Ist ein anderes Programm vorne (Alt+Tab), wartet das Spiel im Menü.

## 6g. Tag, Nacht und dunkle Stollen

- **Ein Tag dauert 15 Minuten.** Ein neues Spiel beginnt am Morgen. Der Spielstand merkt sich die Tageszeit, Stände von früher beginnen am Morgen.
- Die Sonne wandert von Osten über Süden nach Westen und die Schatten mit ihr: morgens golden, mittags weiß, abends orange, in der Dämmerung violett
  und ohne Sonne. Sie glüht in der Mitte weiß und färbt den Himmel um sich: mittags klein und hell, morgens und abends groß und warm. Dicke Haufenwolken
  ziehen über den Himmel und verdecken Sonne, Mond und Sterne. Ihre helle Seite zeigt immer zu Sonne oder Mond, dicht vor der Sonne glüht ihr Rand.
- Was am Ende der Sicht im Dunst verschwindet, geht in genau die Farbe über, die der Himmel dahinter hat: Hügel lösen sich auf, statt als Umriss davor zu stehen.
- Das Menü (Esc) hält auch die Sonne an, die Karte nicht.
- **Nach der Dämmerung kommt die Nacht:** blau, mit Mond, Mondschatten und Sternen. Ohne Sonne sind rund 3:40 von 15 Minuten, tiefe Nacht davon 2:15.
  Sie ist nie schwarz: Den Weg vor den Füßen und jeden Gegner in der Nähe erkennt man auch ohne Lampe. In der Karte liegt der Boden nachts tiefblau mit satten
  Schatten, Seen sind noch dunkler, Schnee liegt silbern da, Sand bleibt sandfarben, nur dunkler. Leute und Häuser heben sich davon ab, und um jedes Licht liegt ein
  warmer Fleck: Dort muss man führen können. Der Regler „Helligkeit“ (6f) macht alles Dunkle heller oder dunkler, am Tag ändert er nichts.
- **In den Dörfern gehen am Abend die Lichter an**, noch bevor die Sonne weg ist, auch beim Gegner: Laternen, Herdfeuer und Öfen leuchten warm, Schrein und Runentisch blau.
  So findet man nachts jedes fertige Haus, aus der Karte und zu Fuß. Baustellen bleiben dunkel, die Werkbank hat kein Licht. Wo es sitzt, steht als `"light"` in `data/buildings.json`.
- **Fackeln** stellt man selbst auf: drei Stück aus Holz über Stock, sobald „Feuer“ erforscht ist. Man setzt sie wie einen Block auf festen Boden, auch auf Holz, nicht auf Laub. Zeigt man
  auf eine Wand aus Blöcken, steht sie an deren Fuß (bis zu drei Blöcke tiefer), bei einem Haus sagt ein Hinweis, dass sie auf den Boden gehört.
  Der kürzeste Klick nimmt sie zurück. Sie leuchtet immer, gut fünf Blöcke weit, im Freien und im Stollen, am hellen Tag im Freien nur schwach. Leute, Pfeile und Klicks in der
  Karte gehen hindurch, und neben ihr wachsen Bäume nach. Auf dem Platz eines gefällten Baums hält sie ihn nur auf, bis sie weg ist.
  Freie Leute graben nicht unter ihr. Gräbt man selbst den Boden darunter weg oder sprengt ihn mit der Sprengladung, kommt sie mit ins Inventar; ist dort kein Platz, bleiben sie und ihr Boden stehen. Wer ein Haus darüberbaut, verliert sie. Der Gegner stellt keine auf.
- Am ersten Abend jedes Spielstarts sagt ein Hinweis, dass Fackeln Licht machen und freie Leute lieber nahe am Lager bleiben, aber nur, solange keine Fackel steht.
- Auf die Arbeit wirkt nur die Nacht: Freie Leute suchen sie sich dann zuerst nahe am Lager (2b). Am Kampf ändern Tageszeit und Dunkelheit nichts.
- **Unter der Erde ist es dunkel.** In Treppe und Stollen nimmt das Licht hinter dem letzten Stück Himmel über fünf Blöcke ab. Tief unten ist es zu
  jeder Tageszeit gleich dunkel. Offene Gruben, Krater, der Platz unter Laub und selbst gebaute Hütten bleiben so hell wie draußen.
- Im Dunkeln trägt die Figur Licht: Ein warmer Schein von rund 8 Blöcken geht von selbst an, nachts und unter der Erde, und im Hellen wieder aus. In einem
  engen Schacht oder Einstieg ist er schon da, sobald der Kopf unter dem Boden ist, in einer weiten Grube bleibt er am Tag aus. Tief unten ist er schwächer: Auf dem
  Weg hinunter wird es immer dunkler, nie wieder heller.
- Alle Zahlen und Farben stehen in `data/daylight.json`, eine Zeile je Tageszeit.

## 6h. Einführung: „Nächster Schritt“
- Wer nie eine Anleitung liest, weiß trotzdem immer, was er als Nächstes tun kann. Oben rechts steht ein Kasten mit genau einem Schritt: was zu tun
  ist, mit den eigenen Tasten, und in Orange, was dafür noch fehlt. Geschafftes hakt sich selbst ab, dann kommt der nächste offene Schritt.
- Elf Schritte, alles Steinzeit: erstes Holz, 24 Holz, Lager, Bretter, Werkbank, Holz-Spitzhacke, Denkerhütte, Steinwerkzeug, Kaserne, erster
  Soldat, Hütte. Ohne Gegner fallen Kaserne und Soldat weg.
- Wer anders vorgeht, sieht Erledigtes nie. Rohstoffe wieder auszugeben nimmt kein Häkchen zurück. Wird ein Gebäude zerstört, kommt sein Schritt wieder.
- Vorbei ist die Einführung nach dem letzten Schritt, ab der Bronzezeit und nach einem Sieg. Abschalten lässt sie sich in den Einstellungen (6f).
- Unsichtbar ist der Kasten hinter dem Menü, dem Spielende und jedem Fenster, das in seine Ecke reicht: zum Beispiel der Forschung, bei 110 %
  Oberfläche auch dem Inventar. Neben Inventar, Werkbank, Lager und Kaserne steht er sonst lesbar daneben.
- Schritte, Texte und Sekunden stehen in `data/guide.json`. Ein weiterer Schritt ist eine Zeile dort.
- Bewusst nicht: Pfeile in der Welt, gesperrte Tasten, Belohnungen, Schritte nach der Steinzeit.

## 6i. Was man sieht: Treffer, Besiegte, Abbau, Explosionen
- **Getroffen:** Die Gestalt wird für einen Augenblick heller und zuckt vom Angreifer weg, ihr Gesicht bleibt zu erkennen. Wo der Schlag sitzt, strahlt
  kurz ein kleiner Stern auf, dazu ein paar Funken und etwas Staub, und die Klinge, die trifft, zieht kurz einen hellen Bogen nach. Kein Blut, keine Schadenszahlen.
- **Besiegt:** Sie kippt um, bleibt knapp zwei Sekunden liegen und verblasst. Sie fällt dorthin, wo Platz ist: nach hinten, vor einer Wand oder an einer
  Kante zur Seite, zuletzt nach vorn. Ist nirgends Platz, sinkt sie in sich zusammen. Im Spiel ist sie sofort weg: Sie steht niemandem im Weg, ist kein
  Ziel und belegt keinen Platz im Dorf.
- **Selbst getroffen:** Der Bildrand wird kurz rot, das Bild wackelt nie. Besiegt wird es schwarz und öffnet sich vor dem Lager wieder, sobald das Land
  dort gezeichnet ist, spätestens nach drei Sekunden. So lange steht die Figur still, und niemand kann sie angreifen.
- **Schatten unter den Füßen:** Unter jeder Gestalt ist der Boden etwas dunkler, auch nachts und im Schatten eines Hauses. So steht sie auf dem Boden und schwebt nicht.
- **Zielen:** Helle Winkel an den Ecken zeigen, welcher Block gemeint ist, auf Schnee so gut wie bei Nacht. Der Block selbst bleibt frei.
- **Abbauen:** Stein reißt, Holz bekommt eine helle Kerbe mit abstehenden Fasern, Erde, Sand, Schnee und Laub krümeln. Bei jedem Schlag fliegen Splitter, die aussehen wie ein Stück vom Block,
  beim Holz schmale helle Späne: vier mit dem passenden Werkzeug, sonst zwei. Ist er weg, zerspringt er und staubt kurz in seiner Farbe. Bei den Leuten im Dorf sieht man es auch, aber nur aus der Nähe. Eine Fackel bekommt keine
  Risse, sie ist mit einem Schlag weg.
- **Explosion:** ein heller Ball und Licht, dann Feuer, das zu Rauch wird, dazu Funken und Brocken aus dem Krater. Rakete und Feuerkugel ziehen eine Rauchspur.
  Dicht vor den Augen wird Rauch durchsichtig, und das Bild wackelt nicht.
- **Haus:** Getroffen splittert und staubt es an der Seite, von der der Schlag kam. Zerstört oder abgerissen neigt es sich und versinkt in 0,7 Sekunden in
  seinem Staub, eine Baustelle ebenso. Im Spiel ist es sofort weg: Platz und Weg sind frei.
- **Daneben:** Pfeil und Speer stecken noch sechs Sekunden im Block oder Boden, bis er weg ist oder die Zeit um.
- Eine Figur blitzt höchstens alle 0,35 Sekunden, egal wie viele auf sie einschlagen. Schneller als dreimal je Sekunde darf nichts blinken, denn davon
  werden manche Menschen krank. Darum leuchten im Gedränge dicht vor dir alle zusammen höchstens dreimal je Sekunde auf: deine eigenen Treffer immer
  zuerst, die der anderen nur, wenn du gerade nicht triffst. Zucken sieht man jeden Getroffenen. Und es glüht auch nur eine nahe Explosion zur selben Zeit:
  Fällt die nächste in die halbe Sekunde danach, raucht sie bloß.

## 6j. Die Welt: vier Landschaften und Seen

Alle Werte stehen in `data/world.json` unter `"land"`. Stände von früher behalten ihre alte Welt, Block für Block.

- **Jedes neue Spiel ist eine andere Gegend.** Sie entsteht aus einer Zahl von 1 bis 999999. Auf der Seite mit den Spielmodi lässt sie sich eintippen,
  leer heißt: irgendeine. Dieselbe Zahl gibt immer dieselbe Welt, auch mit anderem Modus oder Schwierigkeitsgrad. „Noch eine Partie“ nimmt eine neue. Das
  Menü (Esc) zeigt sie unten an, so kann man eine schöne Welt weitergeben.
- **Vier Landschaften**, jede mit eigenem Boden und eigenen Bäumen, die man schon am Horizont am Umriss erkennt: Wiese mit runden, breiten und schlanken Laubbäumen,
  Nadelwald aus gestuften Tannen auf braunem Waldboden, Sandland mit flachen Schirmkronen, Gebirge mit nacktem Fels und Kiefern an den steilen Hängen, oben Schnee und
  schmale weiße Tannen. Von jeder Art gibt es viele Formen, keine ist ein Kasten. Fels und Schnee geben Stein, Waldboden gibt Erde, Sand gibt Sand.
- **Laub ist weich.** Von nah hängen Blattbüschel über die Kanten der Kronen und bewegen sich im Wind, auch in Welten von früher. Das ist nur gemalt: Man klickt, schießt und steht wie am Block. Auf der Grafik-Stufe „Niedrig“ fehlen sie, das spart Rechenzeit im Wald.
- **Beide Dörfer haben es gleich gut:** ebener Platz, genug Bäume, jedes Erz in der Nähe, Seen frühestens nach 24 Blöcken. Der Gegner wohnt immer 160 Blöcke
  weit weg, aber jedes Mal in einer anderen Richtung. Gemessen auf „Mittel“: Ob im Sand oder im Wald, er greift gleich oft an, mit höchstens einem Mann Unterschied.
  Nur in die Eisenzeit kommt er mal nach 21, mal erst nach 29 Minuten, denn er stößt verschieden früh auf Zinn.
- **Seen** liegen alle gleich hoch und sind einen Block tief. Man watet hindurch, mit 0,7 des Tempos (`"speed"` bei `water` in `data/blocks.json`), auch im
  Sprung. Das gilt für die Figur, beide Völker und jeden Angriff: Ein See hält niemanden auf, er bremst nur.
- **Wasser läuft nach.** Wer am Ufer gräbt, verlängert den See, höchstens um 64 Felder auf einmal. Den Grund eines Sees und die letzte Wand vor
  einer zu großen oder zu tiefen Grube kann niemand wegnehmen, auch keine Rakete: „Hier würde Wasser einbrechen“, an der Wand steht dabei, woran es liegt.
  Ein Block im Wasser ist Weg oder Damm; nimmt man ihn weg, ist das Wasser wieder da. Fließendes Wasser, Schwimmen und Eimer gibt es bewusst nicht.
- **Gras, Blumen und Steinchen** wachsen, wo sie hingehören: auf der Wiese Gras und Beete aus Mohn, Glockenblumen und Margeriten, im Nadelwald Farn und
  Pilze, im Sandland dürres Gras, am Ufer Schilf, überall ein paar Steinchen (`"plants"` und `"shore_plants"`). Sie stehen niemandem im Weg: Man geht, schießt
  und zielt hindurch, ein Klick nimmt sie weg, und was man darauf setzt oder baut, ersetzt sie. In der Karte fehlen sie, von so weit oben flimmerten sie nur.
  Gras wächst in Nestern, dazwischen ist die Wiese kurz. Für Hüfthohes sorgt Wildwuchs nach denselben Regeln: Büsche und Findlinge mit Moos, im Nadelwald morsche Stümpfe mit Pilzen,
  im Sandland dürre Büsche, im Schnee verschneite Findlinge. Ein Busch gibt Stroh wie Gras, Stein und Stumpf geben nichts.
  Eine Welt aus der Zeit davor bleibt ohne.
- **Wo Leute gehen, wird der Boden blank.** Um jedes fertige Haus ist die Erde sofort festgetreten, vor der Tür am weitesten. Wo oft jemand geht, entsteht nach
  und nach ein Trampelpfad: Erst liegt das Gras gelb, nach gut einem Dutzend Gängen ist es nackte Erde (sind mehr als zwanzig Leute unterwegs, zählt jeder weniger). Geht dort niemand mehr, wächst der Pfad zu, nach zwölf
  Minuten ist noch die Hälfte zu sehen. Es ist nur Farbe auf Gras, Waldboden und Sand (`"worn"` in `data/blocks.json`), am Boden selbst ändert sich nichts.
  Die Pfade stehen im Spielstand.
- **Im und direkt am Wasser steht kein Haus,** und eine Fackel geht darin aus. Sammler graben weder am Ufer noch unter einem See.

## 6k. Wachturm und Tor

Kommt ein Angriff, während man im Stollen ist, soll zu Hause jemand aufpassen, ohne dass man selbst überflüssig wird. Alle Werte stehen bei `watchtower` in
`data/buildings.json`.

- **Woher:** die Forschung „Mauerwerk“ (Bronzezeit, nach „Baugerüst“). Er kostet 20 Holz und 60 Stein und braucht einen Platz im Dorf (siehe 2c).
- **Was er tut:** Der Wächter in der Krone schießt alle zwei Sekunden einen Pfeil mit fünf Schaden auf den nächsten Angreifer in 14 Blöcken, den er sieht.
  Auf Häuser schießt er nie, durch einen Berg auch nicht (Bäume sind ihm nicht im Weg), und eine Baustelle ist noch unbesetzt. Wer weiterläuft, weicht dem Pfeil oft aus.
- **Was er aushält:** 400 Leben. Er lässt sich reparieren, drehen und abreißen wie jedes Haus.
- **Er zieht die Angreifer auf sich:** Wer in seiner Reichweite auf ein anderes Haus losgeht, nimmt sich zuerst den Turm vor. Solange er steht, bleibt das
  Lager heil. Ohne diese Regel schlugen sie stur weiter auf das Lager ein, und ein einziger Turm schoss sie dabei alle nieder.
- **Was er wert ist (gemessen):** Vier Keulenkämpfer besiegen einen einzelnen Turm, brauchen dafür aber rund 40 Sekunden. Zwei Türme besiegen sie, ein Turm
  mit drei eigenen Keulenkämpfern auch, dann überleben alle drei. Ohne Turm verlieren die drei. Er hilft also, ersetzt aber kein Heer.
- **Ein Erdhaufen schützt ihn nicht:** Wer ohne Fernwaffe auf ein Haus einschlägt, erreicht es vom Boden aus, egal wie hoch es steht.
- Das Gegner-Volk baut selbst einen. In seinem Plan steht er nach dem Eisenwerkzeug, fertig ist er aber oft schon in der Bronzezeit: Während er auf Zinn
  wartet, baut er weiter, was schon geht. Wer sein Dorf angreift, kommt unter Beschuss.

Eine Mauer um das Dorf nützte bisher nichts, sie sperrte die eigenen Leute aus. Dafür gibt es das Tor (`gate`), auch aus „Mauerwerk“:

- **Was es ist:** zwei Pfeiler, ein Dach und zwei Flügel, vier Blöcke breit, der Durchgang zwei breit und drei hoch. 30 Holz und 40 Stein, kein Platz im
  Dorf. Die Mauer daneben setzt der Spieler selbst aus Blöcken. Zeigt er auf eine fertige Mauer, dreht sich das Tor von selbst richtig und setzt sich
  hinein, nicht obenauf. Eine höhere Mauer geht darüber weiter. Wo niemand hindurchkäme (in einer Ecke, in einer dicken Mauer, vor einer Hauswand),
  lässt es sich nicht setzen, und das Spiel sagt, warum.
- **Wer hindurchkommt:** die Figur und ihre Leute, in beide Richtungen und auch mehrere zugleich. Für alle anderen Völker ist es eine Wand. Als Baustelle
  ist es für jeden zu. Ist die Mauer dann schon dicht, graben sich die eigenen Leute wie früher hindurch.
- **Flügel:** Sie gehen auf, wenn jemand vom eigenen Volk näher als drei Blöcke kommt, und eine Sekunde nach dem Letzten wieder zu, beides knarrt. Stehen
  Gegner davor, bleiben sie zu, bis jemand schon fast darin steht. Die Flügel sind nur zu sehen: Es klemmt niemand darin fest, auch nicht, wenn das Tor
  fällt, während er im Durchgang steht.
- **Wege:** Wer hinter einer Mauer arbeitet, läuft durch das Tor, auch wenn es auf der anderen Seite liegt, und gräbt sich nicht mehr durch die eigene Mauer.
- **Gesetztes bleibt stehen:** Beim Arbeiten rührt niemand aus dem Dorf einen Block an, den der Spieler gesetzt hat: nicht den Stein der Mauer in einem Graben
  und nicht den Stamm einer Palisade, auch wenn dort früher ein Baum stand.
- **Schützen auf der Mauer** bleiben oben. Steht einer unten am Fuß, treten sie an die Kante und beugen sich darüber. Hinunter springen sie nur, wenn von
  oben keiner ihn treffen kann, z. B. weil er schon ein Loch in die Mauer gegraben hat. Hinauf brauchen sie eine Treppe aus Blöcken.
- **Angreifer** schlagen auf das Tor ein (600 Leben), wenn es ihr nächstes Ziel ist, sonst graben sie sich wie bisher durch die Mauer.
- Das Gegner-Volk kann es bauen, hat es aber nicht in seinem Plan: Es setzt keine Mauern, da stünde es allein auf der Wiese.

## 6l. Funde: Rauch am Himmel

Es soll sich lohnen, das eigene Dorf auch einmal zu verlassen. Zur festen Minute taucht in der Umgebung etwas auf, was man holen kann, aber nicht muss.
Alle Werte stehen in `data/world.json` unter `"finds"`, ein neuer Fund ist nur ein weiterer Eintrag.

- **So merkt man es:** Eine dunkle Rauchsäule steigt gut 40 Blöcke hoch auf, höher als Bäume und Hügel, nachts von der Glut beleuchtet. Dazu ein leiser Ton, eine
  Meldung und auf dem Kompass eine Kiste mit der Entfernung. Sie bleibt, bis die Kiste offen ist. Bei mehreren zeigt sie die nächste.
- **Dort steht** ein Zelt mit Feuerstelle und Kiste. Wer davorsteht und die Kiste ansieht, öffnet sie mit `E`: Der Deckel klappt auf, der Rauch verweht, und
  was darin war, liegt sofort im Vorrat des Dorfs. Jede Kiste gibt genau einmal etwas. Das Lager bleibt stehen, abreißen kann man es nicht.
- **Beute zählt nicht als gesammelt:** Für Bronze aus der Kiste gibt es also keine Forschungspunkte und kein Ziel „Erste Bronze“. Das erste Öffnen selbst
  ist ein Ziel („Erster Fund“, 10 Punkte).

| Minute | Fund | Entfernung vom Hauptlager | In der Kiste | Wachen |
|---|---|---|---|---|
| 5 | Verlassenes Lager | 55 bis 85 | 16 Bronze, 10 Feuerstein | keine |
| 11 | Räuberlager | 70 bis 110 | 16 Bronze, 6 Eisen | 3 Keulenkämpfer |
| 28 | Lager der Bergleute | 80 bis 130, im Gebirge | 12 Eisen, 4 Kristall | keine |
| 52 | Räuberbande | 90 bis 140 | 20 Eisen, 20 Schießpulver, 30 Forschungspunkte | 2 Schwertkämpfer, 3 Bogenschützen, 2 Keulenkämpfer |
| 78 | Altes Portal | 110 bis 170, in Schnee, Fels oder Sand | 12 Kristall, 60 Mana, 100 Forschungspunkte | 2 Ritter, 3 Armbrustschützen |

- **Das Alte Portal** ist eine Ruine mit eigenem Platz (7 × 7 Blöcke): ein gebrochener Steinring aus denselben Steinen und Zeichen wie das Große Portal, aber
  ohne Licht. Eine Hälfte steht noch, von der anderen liegen die Stücke bemoost davor. Darunter lagern die Wachen. Es ist ein Vorbote: Wer später das Große
  Portal baut, erkennt es wieder. Reparieren oder benutzen kann man es nicht.
- **Räuber** gehören zu keinem Volk. Sie tragen helles, ungefärbtes Leinen und helle Streifen im Gesicht. Das rote Dreieck haben sie wie jeder Gegner. Sie sind nur dem Spieler feind. Sie stehen um ihr Feuer und
  greifen an, wer in Sicht kommt (12 bis 14 Blöcke, am Alten Portal weiter), laufen aber wie jeder Soldat niemandem weiter als zwei Sichtweiten nach.
  Bei ihnen zählt das vom Feuer aus, weglocken lassen sie sich also nicht. Das Dorf überfallen sie nie, auch ein Haus gleich neben ihrem Lager lassen sie
  stehen, nur gegen einen Turm, der auf sie schießt, wehren sie sich. Die Kiste geht erst auf, wenn keiner mehr im Umkreis von 20 Blöcken ist
  (`"guard"`: `"watch"`): „Erst die Räuber besiegen“.
- Sie geben Erfahrung wie andere Gegner und zählen als besiegt. Auch von daheim sieht man sie in der Karte und kann Soldaten hinschicken. Wer weit weggeht
  und wiederkommt, trifft auf die, die noch leben, mit vollem Leben.
- In der friedlichen Welt gibt es dieselben Funde ohne Räuber, mit eigener Meldung („Räuber sind weitergezogen. Ihre Kiste steht noch da.“).
- Im Modus „Schnell“ kommen sie doppelt so früh, in „Lang“ anderthalbmal so spät (`find_time` in `data/modes.json`).
- **Der Platz** ist eben und trocken, frei von Bäumen und mindestens 40 Blöcke weg von jedem Haus und von der Figur. Hat dort schon jemand gegraben oder
  gebaut, nimmt der Fund den nächsten freien. Dieselbe Zahl der Welt gibt dieselben Plätze, solange das Hauptlager an derselben Stelle steht.
- **Spielstände:** Gemerkt wird, was schon aufgetaucht ist, wo es steht, ob die Kiste offen ist und wie viele Wachen noch leben. Ein Stand von
  früher holt nach, was schon fällig war, eins nach dem anderen im Abstand von zwei Minuten. In der alten Welt ohne Zahl gibt es keine Funde.

## 6m. Mittelalter: Burg, Ritter und Armbrustschütze

Zwischen Schwert und Pistole fehlte eine Stufe: Aus der Eisenzeit ging es geradewegs zum Schießpulver. Jetzt kommt davor das Mittelalter mit einem Haus,
das man von weitem sieht, und zwei Soldaten, die einander und den alten etwas entgegensetzen.

- **Burg** (`castle`, Forschung „Burgenbau“ nach „Steinhäuser“): 350 Stein, 60 Holz, 10 Eisen, 2500 Leben, eine je Dorf. Sie bildet Ritter und
  Armbrustschützen aus. Oben zwischen den Zinnen steht ein Bogenschütze. Er schießt wie der im Wachturm, aber 16 Blöcke weit und alle 0,8 Sekunden mit acht
  Schaden. Einen Platz im Dorf kostet er nicht. Angreifer nehmen sich auch sie zuerst vor: Vierzehn, wie sie um Minute 43 kommen, brauchen dafür rund
  45 Sekunden, und so lange bleibt das Lager daneben heil. Mit sieben wird sie allein fertig, allein gegen einen großen Angriff reicht sie also nicht.
- **Ritter** (12 Eisen, 10 Holz): der härteste Nahkämpfer, 140 Leben und 6 Rüstung, dafür langsamer als alle anderen zu Fuß. Pfeile und die Kugeln des
  Maschinengewehrs machen ihm fast nichts. Armbrust und Pistole schon. Er sieht 20 Blöcke weit, so weit, wie Raketen reichen: Sonst trifft der erste Schub
  den stehenden Trupp, bevor er losläuft.
- **Armbrustschütze** (20 Holz, 5 Eisen, Forschung „Armbrüste“): ein einzelner schwerer Schuss mit 26 Schaden, der durch jede Rüstung geht, danach drei
  Sekunden laden. Bei gleich viel Eisen schlägt er Schwertkämpfer und Ritter, und sechs von ihnen halten auch zehn Keulenkämpfer auf.
- **„Plattenrüstung“** gibt allen im Dorf eine Rüstung mehr, auch Sammlern, Anführer und Figur.
- **Für die Figur**, beides an der Schmiede: die **Armbrust** (1 Eisen, 26 Schaden, 2,2 Sekunden Pause, dieselben Pfeile wie der Bogen; hält man die Taste, schießt sie von selbst weiter)
  und die **Plattenrüstung** (8 Eisen, 1 Bronze, 6 Rüstung statt 4). „Runenkunde II“ kommt jetzt mit dem Mittelalter
  (150 Punkte), „Runenmeisterschaft“ mit der Pulverzeit (200 Punkte): So hat auch die Seite „Magie“ in jedem Zeitalter etwas.
- **Aufstieg in die Pulverzeit** kostet jetzt 500 Stein (vorher 150) und verlangt „Burgenbau“: Wohin mit dem vielen Stein, war lange ohne Antwort.
- **Schreibstube** (`scriptorium`, Forschung „Schreibkunst“): 60 Holz, 60 Lehm, 60 Stein, eine je Dorf. Sie bringt noch einmal 12 Forschungspunkte je Minute,
  so viel wie die Denkerhütte, und braucht dafür endlich Lehm.
- **Markt** (`market`, Forschung „Handel“): macht aus 20 Stein 5 Holz oder 1 Eisen, alle zehn Sekunden, von allein, immer das, wovon weniger Portionen daliegen (`"or"`; 200 Holz sind 40, 45 Eisen sind 45, dann gibt es Holz): Ab
  dem Mittelalter fehlt Eisen, nicht Holz. 800 Stein bleiben immer liegen (`"keep"`): Er nimmt
  120 Stein je Minute, ein Dorf in dieser Zeit bringt aber nur 40 bis 70 herein. Mit weniger Rest käme man nie auf die 500 für die Pulverzeit. An den
  Rucksack der Figur geht er nicht. Fehlt dem Gegner Holz, schickt er seine Leute trotzdem in den Wald.
- **Pfeile der Bogenschützen** fliegen so schnell wie der Stein des Schleuderers (45 statt 20 Blöcke je Sekunde). Vorher trafen sie niemanden, der auf sie
  zulief, und vier Bogenschützen verloren gegen vier Keulenkämpfer. Bogen und Armbrust der Figur sind davon nicht berührt. Auch Wachturm und Burg schießen so
  schnell (`"projectile_speed"`): Mit 24 trafen sie nur, wer stand. Gemessen an Leuten, die 24 Sekunden lang quer an der Burg vorbeilaufen: Keulenkämpfer und Sammler
  verlieren 168 statt 8 Leben, Ritter 60 statt 2.
- Wer schon in der Pulverzeit gespeichert hat, behält alles Erforschte und kann die Burg nachholen.

## 7. Gegner

Dieser Abschnitt beschreibt das Volk nebenan. Die Räuber, die manche Funde bewachen, stehen in 6l.

**Drei Völker (Etappe 7, `"nations"` in `data/ai.json`):**
- Nebenan wohnt eines von dreien. Welches, entscheidet die Zahl der Welt, alle drei kommen etwa gleich oft vor. Wer dieselbe Zahl eintippt, bekommt dieselbe
  Gegend und dasselbe Volk. Wählen kann man es nicht: Der alte Plan soll in der nächsten Partie nicht mehr passen.
- Nur im Modus „Schnell“ sind es immer die Eberleute (`"nation"` in `data/modes.json`): Er endet nach einer Viertelstunde, und so früh greift von den dreien nur
  dieses Volk an.
- 90 Sekunden nach Beginn stellt es sich einmal vor (`"hello"`), für zehn Sekunden und nie neben einer anderen großen Meldung. Nach dem Laden nur, wenn davor gespeichert wurde.
  Sein Name steht auf dem Kompass, wenn man zu ihm hinsieht, und in den Meldungen zum Großen Portal. Überall sonst heißt es „der Gegner“, das passt für alle.
- Die Regeln sind für alle gleich, und geschenkt bekommt keines etwas. Anders sind nur Aussehen, Plan und die Angriffe:

| | Eberleute | Falkenleute | Köhlerleute |
|---|---|---|---|
| Farbe | Rot | Gelb | Glut-Orange |
| Fahnenzeichen | Eberkopf | Falkenkopf | Meiler mit Flamme |
| Leute | Eberfell über den Schultern, zwei Hauer | Schwingen auf dem Rücken | Lederhaube und Umhang mit glühendem Saum |
| Lager, Hütte, Kaserne, Burg | Hauer, Borsten und Fell auf dem Dach | hohe Stangen mit Wimpeln, Schwingen | verkohlte Stämme, qualmende Meiler |
| Art | kommen früh und kämpfen von nah | Schützen und Türme | lange ruhig, dann Schusswaffen |
| Was dagegen hilft | Türme und Schützen | Rüstung und schnelle Leute | früh angreifen oder sich rüsten |
| Erster Angriff auf „Mittel“ | 20 min, 4 Leute | 26 min, 5 Leute | 30 min, 4 Leute |
| Größer um, Pause, Wache daheim | 2, 4 min, 3 | 2, 4:20 min, 4 | 3, 5 min, 3 |
| Es ziehen los | die ältesten Soldaten | die ältesten Soldaten | die ältesten, in der Pulverzeit die neuesten |
| Soldaten am Ende (höchstens) | 12 Keulen, 6 Speere, 5 Schwerter, 4 Ritter, 3 Raketen | 8 Bögen, 7 Armbrüste, 5 Schleudern, 4 Keulen, 3 Maschinengewehre, 2 Ritter | 8 Pistolen, 6 Keulen, 5 Maschinengewehre, 4 Raketen, 3 Speere |
| Türme | 2 Wachtürme, Burg | 4 Wachtürme, Burg | 1 Wachturm, Burg |
| Eins von beiden | Vorarbeiter, Feldherren, Rekruten | Schreiber, Wächter, Garde | Vorarbeiter, Feldherren, Garde |
| Pulverzeit frühestens | 58 min | 58 min | 47 min |

- Auf „Leicht“ bleibt nur die halbe Wache daheim (abgerundet: einer, bei den Falkenleuten zwei). Dort hat er auch nur halb so viele Soldaten, und mit der vollen Wache
  kam von den Falkenleuten viermal hintereinander nur ein einzelner Mann.
- Gemessen auf „Mittel“ (Modus Normal, Angreifer jedes Mal besiegt; Minute: Angreifer):
  - Eberleute 20: 4, 25: 5, 29: 5, 34: 10, 39: 10, 43: 12, 49: 14, 54: 18, 59: 15, 63: 7, 72: 21, 77: 12, 83: 12, 91: 19, 100: 23, 108: 21, 113: 10, 128: 25. Gut die Hälfte sind Keulenkämpfer, die ersten zwei Ritter kommen in Minute 54, die ersten Raketen in Minute 91.
  - Falkenleute 26: 5, 31: 7, 36: 9, 41: 11, 47: 13, 52: 15, 57: 17, 64: 19, 74: 20, 80: 21, 90: 23, 100: 25, 109: 25, 114: 9, 125: 25. Vier von fünf sind Schützen: erst Schleuderer, ab Minute 31 Bogen, ab 52 Armbrust, ab 90 Maschinengewehre.
  - Köhlerleute 30: 4, 36: 6, 41: 6, 47: 6, 53: 10, 59: 14, 65: 14, 71: 14, 76: 14, 82: 15, 89: 16, 95: 16, 101: 17, 107: 17, 116: 17, 123: 23. Bis Minute 47 Keulen und Speere, ab 53 vier und ab 59 acht Pistolen, ab 82 eine Rakete, ab 89 das erste Maschinengewehr, in Minute 123 fünf davon und vier Raketen.
  - Das Eisen bremst alle drei (aus Erz kommen rund 30 je fünf Minuten, dazu etwas vom Markt), und ein großer Teil davon ersetzt Gefallene. Darum stehen die ersten Schützen
    mit der neuen Waffe weit vorn im Plan: Sonst griffen alle drei von Minute 60 bis 150 mit demselben Trupp an.
- Die Farbe tragen Kleidung, Fahnen, Planen und Schilde (`"cloth"`). Regel: Feinde tragen immer eine warme Farbe, wir Blau. Das frühere Kohlschwarz der Köhlerleute sah aus wie unsere Ritter. Das sichere Zeichen für
  einen Gegner ist das rote, hell umrandete Dreieck, bei allen Völkern dasselbe: In der Farbe des Volks sah man es auf Sand, Feuer und bei Nacht schlecht. Grün und Lila fielen durch, sie sehen bei Farbschwäche aus wie
  das Blau des Spielers.
- Aus der Nähe erkennt man einen Feind auch am Gesicht: gesenkte Brauen, gerader Mund und quer über Nase und Wangen ein Streifen Kriegsbemalung in seiner Farbe (nur die Falkenleute tragen keinen). Unsere Leute schauen freundlich.
- Jedes Volk erkennt man schon am Umriss, auch nachts und aus der Karte. Das Fahnenzeichen steht auf den Fahnen, neben der Begrüßung, auf dem Tuch „Angriff!“ und auf dem Kompass.
  Die Teile sind nur zum Ansehen: Treffen kann man sie nicht, und Werte ändern sie nicht.
- Der Anführer ist bei allen derselbe, in der Farbe seines Volks und mit der größeren Fassung ihrer Tracht. Stände von früher und Welten ohne Zahl: Eberleute, rot wie bisher.

**Stand Version 0.1 (Etappe 8):**
- Ein Gegner-Volk (`data/ai.json`) mit denselben Regeln wie der Spieler: Eigene Dorfbewohner sammeln und bauen,
  es forscht, steigt auf und bildet Soldaten aus. Es arbeitet eine feste Liste ab (`plan`) – feste Regeln, nichts Gelerntes.
- Erster Angriff auf „Mittel“ im Modus Normal frühestens nach 20 Minuten, mit der Zeit werden die Angriffe größer (`attack`).
- Soldaten aus der Kaserne: Keulenkämpfer (Steinzeit), Schleuderer und Speerträger (Bronzezeit), Schwertkämpfer und Bogenschütze (Eisenzeit). Ritter und Armbrustschütze kommen aus der Burg (6m).
- **Schleuderer** kommen mit „Steinschleudern“ und kosten fast nur Stein (20, dazu 5 Holz), also das, was ein Dorf ohnehin im Überfluss hat. Sie werfen zehn
  Blöcke weit. Gegen gleich viele Keulenkämpfer gewinnen sie, an Rüstung prallen ihre Steine ab: Drei Speerträger schlagen vier von ihnen. So hat die
  Bronzezeit einen Fernkämpfer, der kein Erz braucht. Der Stein fliegt mit 45 Blöcken je Sekunde (`projectile_speed`), langsamer ginge er an jedem
  vorbei, der auf den Schützen zuläuft. Von den Gegnern bilden nur die Falkenleute welche aus.
- Spielende: Sieg, wenn das Hauptlager des Gegners zerstört ist oder das eigene Große Portal fünf Minuten stand (siehe 5). Niederlage, wenn alle eigenen
  Lager zerstört sind oder das Portal des Gegners so lange stand. Das Fenster dazu kommt
  erst, wenn man das Lager einstürzen oder das Portal aufflammen sah, und zieht Bilanz:
  Spielzeit, Zeitalter, besiegte Gegner (egal, wer sie besiegt hat), selbst abgebaute Blöcke, Klasse und Stufe, Name und Stärke des Gegners, verlorene Leute
  (die Figur zählt nicht). Das Spiel merkt sich, mit welcher Klasse man auf welchem Schwierigkeitsgrad schon gewonnen hat. Es zählt der leichteste, auf dem die
  Partie lief, sonst stellte man kurz vor dem Sieg auf „Schwer“. „Noch eine Partie auf Schwer“ geht gleich weiter: derselbe Modus, nach einem Sieg der
  nächste Schwierigkeitsgrad, nach einer Niederlage derselbe. Vorher wird gespeichert, danach wählt man nur noch die Klasse. Wer lieber weiterspielt, hat
  kein Ziel mehr: Auf dem Ladebild und als Hinweis steht dann „Gewonnen – du spielst weiter.“
- Ein Lager hat auf beiden Seiten 3200 Leben (`health`), damit niemand nach zwei Minuten mit bloßen Händen gewinnt: Allein und ohne Waffe
  dauert es länger als eine Viertelstunde. Acht Schwertkämpfer brauchen gut eine halbe Minute.
  Die ersten vier Angreifer brauchen für ein unverteidigtes Lager rund vier Minuten (vorher 24 Sekunden), zwei auf „Leicht“ acht.
  Viel höher darf die Zahl nicht werden: In „Schnell“ auf „Leicht“ kehren die Angreifer nach neun Minuten um.
- Der Gegner startet mit zwei Sammlern und noch ohne Hütte, die sie ersetzt. Damit nicht gewinnt, wer sie gleich zu Beginn besiegt, hat er einen
  Anführer (siehe „Stand Punkt 1.1b“ unten).
- Die Erfahrung für ein zerstörtes Lager richtet sich nach `worth` (300), nicht nach dem Leben: 75 Punkte wie ein anderes großes Gebäude.
  Bei der Burg (800) sind es 200, sonst brächte sie mit 625 mehr als jeder andere Sieg.

**Bewusste Abweichungen vom ursprünglichen Konzept:**
- Die Kaserne gibt es schon in der Steinzeit (sonst gäbe es den Keulenkämpfer nie).
- Einheiten kosten Holz, Bronze, Eisen und Schießpulver. Nahrung gibt es nicht.
- Die KI nutzt Magie nur für das Große Portal (siehe 5), verzaubert also nichts.
- Die KI bekommt nichts geschenkt (`help_per_minute` ist leer). Erze findet sie nur mit Glück beim Graben. Die Eisenzeit erreicht
  sie im Modus Normal auf „Mittel“ nach 20 bis 23 Minuten, auf „Schwer“ nach 18 bis 25, auf „Leicht“ nach rund 35.

**Stand Etappe 16 (stärkeres Gegner-Volk, umgesetzt; alle Zahlen gelten für „Mittel“ und die Eberleute, bis Etappe 7 das einzige Volk):**
- Vorher kamen immer nur drei Keulenkämpfer, denn die Sammler standen sich im Weg und der Bauplan wartete stur auf jeden
  fehlenden Rohstoff. Jetzt teilen sie sich auf (siehe 2b), und solange etwas fehlt, macht das Volk mit dem nächsten Schritt
  weiter, den es bezahlen kann. Was die Schritte davor kosten, legt es zurück.
- `after` an einem Schritt im Plan: vorher (Sekunden seit dem Start) ist er nicht dran. Damit kommt der Gegner nicht vor Minute 15
  in die Bronzezeit, nicht vor Minute 36 ins Mittelalter und spart erst ab Minute 58 für die Pulverzeit. Die Spielmodi ändern diese Zeiten nicht, der
  Schwierigkeitsgrad schon.
- `guard` bei `attack`: So viele Soldaten bleiben bei jedem Angriff als Wache daheim, dazu der Anführer. Los ziehen die, die am längsten da sind, ab dem
  Zeitalter `newest_from_age` die neuesten (Köhlerleute in der Pulverzeit): Sonst stünden ihre ersten Pistolenschützen einen Angriff lang nur Wache.
- Ein Angriff dauert höchstens drei Pausen (`pause` bei `attack`). Danach kehrt er um: Ein einzelner Nachzügler darf nicht alle
  weiteren Angriffe aufhalten.
- Gemessen (Modus Normal, Angreifer jedes Mal besiegt): nach 20 Minuten 4 Keulenkämpfer, dann rund alle 5 Minuten ein Angriff mit zwei
  mehr, 12 nach 43 Minuten. Mit dem ersten Eisen (Minute 34) kommen Schwertkämpfer und Speerträger dazu, in Minute 54 die ersten zwei
  Ritter, da sind es 18 Leute. Danach bremst das Eisen: Bis Minute 113 schwankt es zwischen 7 und 23. Pulverzeit nach 63 Minuten.
- Seit Etappe 7 erforschen die Eberleute in der Bronze- und Eisenzeit auch „Baugerüst“, „Mauerwerk“ und „Vorarbeiter“, bauen um Minute 20 einen Wachturm und in der
  Eisenzeit zuerst den Rennofen. Im Mittelalter sparen sie ab Minute 43 auf die Burg und ab Minute 45 auf den ersten Ritter, noch vor weiteren Schwertkämpfern:
  Vorher kam bis Minute 75 keiner. Markt und zweiter Rennofen stehen davor, dazu kommen ein Steinhaus, „Feldherren“, „Plattenrüstung“ und Schreibstube. „Wächter“, Schleuderer, Bogen- und
  Armbrustschützen lassen sie den Falkenleuten.
- **Angreifer wehren sich** (seit dem 26.12.2026; davor beachteten sie niemanden, solange sie auf ein Haus einschlugen): Wer einen von ihnen trifft, hat ihn
  am Hals, danach geht er ans Haus zurück. Nur der Getroffene dreht sich um, die anderen schlagen weiter. Trifft ein Turm, rückt wie bisher der ganze Trupp
  gegen ihn vor. In 91 von 92 nachgestellten Angriffen hielt das Dorf stand wie zuvor (einmal kam der Schütze in zwei Minuten nicht zum Schuss), das Lager
  behielt mindestens 98 %. Die Figur zahlt aber mehr dafür: Beim ersten Angriff auf „Mittel“ verliert der Krieger allein 92 statt 1 von 120 Leben, der
  Heiler 57 statt 36 von 130, der Baumeister fällt einmal. Magier und Schütze treffen von weitem und verlieren fast nichts.
- Probekämpfe: Den ersten Angriff der Eber- und Köhlerleute (4 Keulenkämpfer) schafft jede Klasse allein, der Baumeister mit zwei eigenen Keulenkämpfern. Gegen den
  der Falkenleute (2 Keulenkämpfer, 3 Schleuderer) gewinnt allein nur der Heiler, mit Bronzerüstung auch Krieger, Baumeister und Schütze. Mit vier eigenen
  Keulenkämpfern schafft es jede. Darum heißt es bei „Mittel“: „Für den ersten reichen ein paar Soldaten“. Ab etwa
  Minute 35 braucht man eigene Soldaten: rund halb so viele, wie Angreifer kommen, wenn sie so gut ausgerüstet sind wie seine.
  Gegen Schwertkämpfer heißt das eigene Schwertkämpfer, oder fast so viele Speerträger, wie er Leute schickt.
- In der Pulverzeit bleiben die Eberleute dabei, von nah zu kämpfen: Die einzige Schusswaffe in ihrem Plan sind zwei, später drei Raketenschützen. Danach wählen sie
  „Rekruten“ und halten sechs statt vier Speerträger. Einen Geschützturm baut keines der Völker.
- Probekämpfe zu den Trupps ab Minute 90, der Krieger (Stufe 7 bis 8, Eisenschwert, Rüstung) kämpft mit, wo nichts anderes steht. Das Dorf hat zwei Wachtürme und
  eine Burg. Gegen Eberleute und Falkenleute halten sechs Soldaten mit Schwert und Bogen in 6 von 6 Kämpfen, verlieren aber meist alle sechs. Die Köhlerleute sind
  härter. „Gemischt“ heißt hier zu gleichen Teilen Keule, Speer, Schleuder, Schwert, Bogen, Ritter und Armbrust:
  - Ihr erstes Maschinengewehr mit einer Rakete (ab Minute 85) halten vierzehn gemischte und zwei Pistolen auch ohne Figur auf (3 von 3), zwei Maschinengewehre (ab
    Minute 100) mit Figur (3 von 3).
  - Den vollen Trupp nach Minute 120 (fünf Maschinengewehre, vier Raketen, acht Pistolen, Keulen, Speere) schlagen zwölf moderne Soldaten und ein Geschützturm in
    3 von 3 Kämpfen. Sechzehn gemischte schaffen ihn nie (0 von 3), vierundzwanzig in einem von zwei. **Es zählt, womit deine Leute kämpfen, nicht wie viele es sind.**
  - Mit vier Rittern dazu war er nicht zu halten (0 von 3), hinter ihrer Rüstung schossen die anderen in Ruhe. Darum bilden die Köhlerleute keine aus.
  - Eine Ringmauer mit Tor hält keinen Trupp lange auf, sie schlagen das Tor ein.
- Stellschrauben: `attack` (`size` erster Angriff, `growth` Zuwachs je Angriff, `guard`, `pause`, `newest_from_age`), die Stückzahlen und `after`
  im `plan`, `help_per_minute` (Geschenke) – alles in `data/ai.json`.
- Warnung: Zieht ein Angriff los, läutet einmal die Alarmglocke. Dazu hängt oben ein rotes Tuch mit dem Zeichen seines Volks: wie viele Angreifer noch
  leben und wie weit der nächste weg ist („Angriff! 9 Soldaten  153 Blöcke“), auch über offenen Fenstern und in der Karte (dort ab der
  Bildmitte gemessen). Schlagen sie auf dein Hauptlager ein, steht dort „Hauptlager in Gefahr!“, und die Glocke läutet noch einmal.
  Fällt eines deiner Häuser, steht auch das da („Werkbank zerstört!“, „Dein letztes Lager ist zerstört.“). Die Richtung zeigt der Kompass, und bist du mehr als 40 Blöcke
  weg, zeigt er auch nach Hause. Das Tuch bleibt, bis der letzte besiegt ist oder sie umkehren. Ist der Gegner besiegt, kehren sie sofort um.

**Stand Etappe 17 (Schwierigkeitsgrad, umgesetzt):**
- Beim neuen Spiel kommt nach dem Modus die Wahl „Leicht“, „Mittel“ oder „Schwer“ (`data/difficulties.json`), außer in der
  friedlichen Welt. Im Menü (Esc) lässt sich die Stufe jederzeit umstellen. Sie steht im Spielstand; Stände von früher laufen
  auf „Mittel“ weiter.
- „Mittel“ ist `data/ai.json`, wie es dasteht. Die anderen Stufen sind Faktoren darauf (`factors`, wie bei den Spielmodi; Modus und
  Stufe werden miteinander malgenommen). Sie ändern nur den Gegner, nie das eigene Dorf.
- Geschenkt bekommt der Gegner auf keiner Stufe etwas.
- Sein Dorf darf jetzt auf jeder Stufe bis zu 70 Leute haben (`unit_limit`, vor Etappe 17 waren es 48), denn so viele braucht der Bauplan auf „Schwer“.
  Auf „Mittel“ sieht der Plan höchstens 54 vor, auf „Schwer“ bei zwei Völkern genau 70.

| Modus Normal, Eberleute | Leicht | Mittel | Schwer |
|---|---|---|---|
| Erster Angriff frühestens nach | 30 min | 20 min | 15 min |
| Ruhe nach einem Angriff | 6 min | 4 min | 6 min |
| Bronzezeit frühestens nach | 30 min | 15 min | 12 min |
| Gewollte Angreifer beim ersten Mal, dann jedes Mal mehr | 2, +1 | 4, +2 | 6, +3 |
| Wirklich gekommen um Minute 30 / 45 / 60 (er schickt nur, wen er übrig hat) | 2 / 4 / 7 | 5 / 12 / 15 | 12 / 21 / 27 |

- Später: auf „Mittel“ bis Minute 130 höchstens 25 Angreifer, meist 12 bis 23. Während er fürs Große Portal spart (um Minute 110), sind es weniger.
  „Leicht“ und „Schwer“ sind mit den neuen Plänen nur bis Minute 65 nachgemessen.
- Probekämpfe auf „Schwer“: Den ersten Angriff (6 Keulenkämpfer) schaffen Magier, Schütze und Heiler allein. Krieger und Baumeister fallen dabei allein
  immer einmal, seit sich Angreifer wehren, mit zwei bis vier eigenen Keulenkämpfern in etwa jedem zweiten Kampf. Das Dorf hält trotzdem. (Das
  Messprogramm weicht nie zurück, ein Mensch schon.) Solange danach nur Keulenkämpfer kommen, braucht man rund zwei Drittel so viele eigene, der
  Baumeister etwas mehr. Ab etwa Minute 35 sind Speer- und Schwertkämpfer dabei. Dann braucht man selbst welche, gut halb so viele,
  wie Angreifer kommen. Auf „Leicht“ schafft jede Klasse den ersten Angriff allein.
- **Holz ist der Engpass.** Im Umkreis von 48 Blöcken um sein Dorf stehen rund 60 Bäume. Nach zehn Minuten sind fast alle gefällt,
  dann bringen auch mehr Sammler nicht mehr Holz heim. Auf „Schwer“ gehen seine Holzfäller deshalb bis zu 72 Blöcke weit (`tree_radius`
  in `data/ai.json`; die eigenen Leute gehen 48). Das bringt ihm in den ersten 30 Minuten rund ein Fünftel mehr Holz.
- Umstellen mitten im Spiel: Vor dem ersten Angriff gilt alles so, als wäre die Stufe von Anfang an gewählt. Danach rechnen sich Größe
  des nächsten Trupps und Wartezeit um. Was der Gegner schon hat, behält er.

**Stand Punkt 1.1b (Anführer des Gegners, umgesetzt):**
- Warum: Wer die zwei Sammler zuerst besiegte, bekam nie Soldaten zu sehen und gewann mit einer Angriffsfähigkeit schon vor Minute 15
  (Magier: Minute 9,6 bis 9,8 auf allen drei Stufen).
- Der Spieler hat eine Figur, die nach einer Niederlage wieder am Lager steht. Jetzt hat auch der Gegner so jemanden: den Anführer mit
  der goldenen Krone. 30 Sekunden nach einer Niederlage (`return_seconds` bei `leader` in `data/ai.json`) steht er wieder da, angekündigt
  von drei Trommelschlägen, solange noch ein Lager steht. Fällt das letzte Lager oder ist die Partie gewonnen, verschwindet er; sonst liefe
  er der Figur bis nach Hause nach. „Anführer besiegt“ steht auf dem Kompass bei seinem Dorf nur, wenn ihn wirklich schon einmal jemand besiegt hat. Er braucht wie die Figur keinen Platz im Dorf.
- Er wirft Speere, 5 Blöcke weit: Mit bloßer Faust wäre jeder vor ihm sicher, der auf das Dach oder auf drei Blöcke Erde steigt.
  150 Leben, 6 Schaden alle 1,2 Sekunden, auf jeder Stufe gleich (`leader` in `data/units.json`).
- Wände halten seinen Speer nicht auf, und wie hoch oder tief das Ziel ist, zählt nicht, nur die Entfernung am Boden. Sonst wäre man neben
  seinem Lager unangreifbar (gemessen): Eingemauert gewann der Magier in Minute 11 bis 12, auf einem zwölf Blöcke hohen Turm der Schütze mit
  dem Pfeilfächer in Minute 14,7, ohne ein einziges Mal besiegt zu werden.
- Dazu geändert: Der Pfeilfächer des Schützen richtet an Gebäuden nur noch die Hälfte an. Er kostet keine Munition, und wer dabei ständig
  seitwärts ums Lager läuft, wird vom Anführer fast nie getroffen. So gewann ein Schütze in Minute 13 bis 15, ohne einmal besiegt zu werden.
  Jetzt hat das Lager in Minute 15 noch 1200 bis 2300 Leben, und er braucht mindestens 20 Minuten.
- Er greift jeden an, der näher als 34 Blöcke an die Dorfmitte kommt (`defend_radius`), und läuft höchstens 48 Blöcke weit hinterher
  (`tree_radius`, auf „Schwer“ 72). Danach geht er auf seinen Posten in der Dorfmitte zurück. An Angriffen nimmt er nicht teil.
- Lebt kein Sammler mehr, holt er selbst Holz und baut ein neues Lager. Das bringt wieder zwei Sammler (gemessen
  rund zwei Minuten, nachdem der letzte Sammler besiegt war und wenn ihn niemand stört). Das geht auch ohne Hütte; steht eine, bildet sie
  danach die übrigen nach.
- Ganz gleich sind Figur und Anführer nicht: Er hat mehr Leben und braucht keine Munition. Dafür hat er keine Klasse und keine Rüstung, erholt
  sich langsamer (siehe 2c) und fehlt nach einer Niederlage 30 Sekunden (die Figur steht sofort wieder da, muss aber erst wieder hinlaufen).
- Erfahrung für einen Sieg über ihn: nur 10 Punkte (`worth`), sonst wäre er alle 30 Sekunden eine Goldgrube.
- Gemessen (Magier, besiegt zuerst die Sammler, nutzt Q, Lager mit 3200 Leben): In Minute 15 steht das Lager auf „Leicht“ und „Schwer“ noch.
  Wehrt er sich zuerst gegen den Anführer, hat es noch 1550 bis 2350 Leben, mauert er sich daneben ein, rund 2200. Läuft er nur ums Lager
  herum und schlägt zu (der schnellste Weg), sind es 1050 bis 1550. Wer so weitermacht, gewinnt doch noch: auf „Leicht“ nach 21 bis 26
  Minuten und rund 20 Niederlagen.
- Nachgemessen zu 3.2, vorher und nachher je ein Lauf auf „Leicht“ und „Schwer“: Derselbe Magier kam jedes Mal gar nicht bis ans Lager, es
  hatte in Minute 15 noch 3100 bis 3200 Leben. Vorher war dann kaum noch jemand vom Gegner übrig. Jetzt, wo er Verluste ersetzt, sind es
  8 bis 12 Sammler und 3 bis 4 Keulenkämpfer.
- Nachgemessen zu 3.3 (der Gegner repariert), „Leicht“: **Allein geht es kaum noch.** Auf dem schnellsten Weg, nur ums Lager laufen und
  zuschlagen, hatte es nach 28 Minuten und 26 Niederlagen noch 1355 von 3200 Leben. Am Reparieren liegt das nicht, denn er besiegt jedes
  Mal zuerst die Sammler (alle drei bis vier Minuten sind wieder zwei da). Warum es länger dauert als zu 1.1b, ist nicht geklärt. Wer die
  Sammler leben lässt, dem reparieren sie das Lager zwischen zwei Anläufen wieder (gerechnet: rund 440 Leben, er selbst schafft je Anlauf
  rund 150). Mit Soldaten dauert es so lange wie vorher.
- Mit Soldaten geht es (nur der Anführer daheim, die Figur hilft nicht mit): acht Schwertkämpfer brauchen rund 40 Sekunden, vier 80, sechs
  Speerträger 106, zehn Keulenkämpfer 111. Mit acht Keulenkämpfern dauert es rund drei Minuten und ist knapp (einer von sechs Läufen ging
  verloren). Sechs verlieren immer, denn er kommt alle 30 Sekunden mit vollem Leben wieder.
- Dazu geändert, für beide Völker: Soldaten, die auf ein Gebäude schlagen, wehren sich zuerst gegen Kämpfer in ihrer Nähe und machen danach
  weiter. Die Angreifer des Gegners lassen sich nicht schon von der Nähe ablenken, sie drehen sich erst um, wenn sie selbst getroffen werden (siehe
  „Angreifer wehren sich“ in Abschnitt 7). Und hinter dem Fenster „Gewonnen!“ kann der Figur nichts mehr passieren.
- Wer bereitsteht und von selbst angreift, läuft niemandem übers ganze Land nach: Nach zwei Sichtweiten (24 Blöcke, Schützen bis 40) kehrt er auf
  seinen Platz zurück und wehrt sich unterwegs nur gegen den, der ihn trifft. Schickst du ihn los, gibt es keine Grenze.

**Wald (`data/world.json`):** Gefällte Bäume wachsen nach: nach einer Pause der Stamm Block für Block, zuletzt die
Krone. Nahe an Gebäuden und dort, wo von Hand gebaut wird, wächst nichts nach. So geht das Holz keinem Volk aus.

## 8. Umfang – ehrlich

Das ist Inhalt für Jahre, wenn man alles fertig haben will. Deshalb:

- **Version 0.1 (Ziel):** Zeitalter 1–3, Runenkunde mit 4 Verzauberungen, 1 KI-Gegner.
- Alles andere kommt **nur als Daten** dazu, sobald 0.1 Spaß macht.
- Grafik am Anfang: einfarbige Würfel und Kapseln. Schöne Modelle zuletzt: eigene Optik-Etappe direkt nach Version 0.1.
- Kein Multiplayer vor Version 1.0.
- Name, Grafiken und Sounds müssen vor einer Veröffentlichung vollständig eigen oder frei lizenziert sein.

## 9. Etappen

1. Setup: Godot (mit godot_voxel), Git, CLAUDE.md, Godot-MCP
2. Voxel-Welt + Spielfigur (laufen, springen, abbauen, platzieren, 1st/3rd Person)
3. Inventar, Rohstoffe, Block-Daten aus `data/blocks.json`
4. Erstes Gebäude + Dorfbewohner, der selbst sammelt
5. Kartenansicht + Befehle an Einheiten
6. Forschung + Zeitalter-Aufstieg aus Daten
7. Verzauberungen (Runentisch, Mana)
8. Gegner-KI + Kampf
→ **Version 0.1**
9. Optik: Welt und Blöcke (Texturen), Gebäude und Figuren (Modelle),
   Fenster und Anzeigen (einheitlicher Stil), Gesamteindruck
10. Spielmodi + Speichern (siehe 6b) – umgesetzt
11. Herstellen im Raster, Werkzeug-Stufen, Haltbarkeit, Schlag-Aufladung (siehe 6a) – umgesetzt
12. Pulverzeit und Schusswaffen: Pistole, Maschinengewehr, Raketenwerfer (siehe 6c) – umgesetzt
13. Töne, Musik und Lautstärke-Regler (siehe 6d) – umgesetzt
14. Modelle für Werkzeug und Schwerter in der Hand, Mündungsfeuer, Schwung in der Ich-Sicht – umgesetzt
15. Klassen für die Figur mit eigenem Klassenbaum, Bogen und Pfeile (siehe 6e) – umgesetzt
16. Stärkeres Gegner-Volk: bessere Wirtschaft, größere Angriffe, Wache im Dorf (siehe 7) – umgesetzt
17. Schwierigkeitsgrad: Leicht, Mittel, Schwer, auch im Spiel umstellbar (siehe 7) – umgesetzt

Wie es bis zum verkaufsfertigen Spiel weitergeht, steht mit prüfbaren Zielen in `FAHRPLAN.md`.

**Merkliste Optik-Etappe:**
- Nur freie Lizenzen (z. B. Kenney, CC0), keine Namen, Grafiken oder Sounds aus bekannten Spielen.
- Stil vorher abstimmen (Auswahl mit Beispielbildern).
- Grafik-Einstellungen bleiben in `data/settings.json`, der Spieler stellt sie im Spiel um (siehe 6f).
- Bis dahin bleiben neue Fenster (Etappe 7 und 8) bewusst schlicht.

**Stand Etappe 9 (umgesetzt):** Stil „freie Asset-Pakete“ von Kenney (CC0), Quellen in `CREDITS.md`. Die Bilder der Blöcke, Gegenstände und Fähigkeiten, alle Figuren, alle Gebäude und die Fenster sind inzwischen selbst gemacht.
- Blöcke: eigene Bilder in `assets/blocks/` (Stil in `tools/malen/STIL.md`), Zuordnung als `"texture"` in `data/blocks.json`. Eine Bilddatei kann mehrere Fassungen enthalten, die das Gelände mischt,
  und ein Relief daneben haben (`_n` am Ende). Weiche Farbflecken über viele Blöcke verhindern, dass sich große Flächen sichtbar wiederholen.
- Einheiten und Spielfigur: eigene, gemalte Modelle in `assets/units/` (Stil in `tools/malen/STIL.md`), Zuordnung als `"model"` in `data/units.json`, `data/classes.json` und `data/player.json`.
  Jede Figur ist an einem Merkmal zu erkennen, jeder Soldat hält seine Waffe (`"weapon"`). Die Farbe des Volks (`"cloth"` in `data/player.json` / `data/ai.json`) färbt nur Kleidung und Armbinden.
- Gebäude: je ein eigenes Modell in `assets/buildings/` (Stil in `tools/malen/STIL.md`), Zuordnung als `"model"` in `data/buildings.json`. Jedes hat einen eigenen Umriss und ein Zeichen
  für seine Aufgabe, nur der Stoff trägt die Volksfarbe. Eine Baustelle wächst Schicht für Schicht, Öfen rauchen und das Mühlrad dreht sich, solange gearbeitet wird.
- Gegenstände: eigene Bilder in `assets/items/` (Stil in `tools/malen/STIL_BILDER.md`), Zuordnung als `"icon"` in `data/items.json`. Ergeben zwei Rezepte denselben Gegenstand, nennt jedes sein eigenes Bild (`"icon"` in `data/recipes.json`).
- Klassenbaum: Jedes Kästchen hat ein eigenes Bild in `assets/abilities/` auf dem Feld seiner Klasse und sagt in einer Zeile, was es bringt. Kein Bild kommt in einem Baum zweimal vor. Die Seite „Magie“ zeigt unter den Forschungen alle Verzauberungen mit ihren Stufen. Verzauberungen sind Runensteine, Spielmodi und Schwierigkeitsgrade haben Querbilder (`"icon"` in ihren Dateien, Bilder in `assets/icons/`).
- Fenster: Rundhölzer mit Seil um eine dunkle Bretterwand, blaues Tuch mit dem Namen, helle Bretter zum Drücken, ein gemeinsames Aussehen in `assets/ui/theme.tres`. Gewählt ist blau mit hellem Rand, erledigt grün mit Haken, was fehlt orange mit Worten: nie die Farbe allein. Was ein offenes Fenster anschneiden würde, ist so lange ausgeblendet, was frei daneben steht, bleibt.
- Himmel, Licht und Dunst je Tageszeit in `data/daylight.json` (siehe 6g); Dunst schaltbar über `"fog"` bei `"graphics"` in `data/settings.json` (in der Karte ist er
  immer an: Er verdeckt, wo der Boden aufhört), glatte Kanten ebenso über `"smooth"`.
- Fehlt eine Angabe oder Datei, bleibt die alte schlichte Form (Farbe, Kapsel, Kasten).
- Werkzeug und Waffen in der Hand: Modelle in `assets/weapons/`, Zuordnung als `"model"` bei `"equipment"` in `data/items.json`.
  Blöcke hält die Figur als kleinen Würfel mit ihren Bildern, alles andere als sein Bild aus dem Inventar (`held_item.gd`).
  Jedes Werkzeug und jede Waffe hat ihr eigenes gemaltes Modell, in derselben Form wie ihr Bild in der Leiste.
- Jeder Gegenstand hat ein Bild (`"icon"` in `data/items.json`, geprüft in `tests/test_data.gd`). Offen (Vorschlag): eigene Schrift.
