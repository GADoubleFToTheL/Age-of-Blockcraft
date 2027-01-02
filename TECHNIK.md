# Technik – Aufbau, Werkzeuge, Fallen

Für alle, die am Code arbeiten. Was das Spiel können soll, steht in `GAME_DESIGN.md`, was als Nächstes kommt in `FAHRPLAN.md`.

## Aufbau
- Jedes Skript beginnt mit einem Satz, wofür es da ist. Übersicht: `grep -m1 '^## ' scripts/*/*.gd`
- **Ablauf:** `scenes/menu.tscn` (`main_menu.gd`) füllt `GameSession` (Speicherplatz, Modus, Schwierigkeitsgrad, Klasse) → `scenes/world.tscn`.
  `world.gd` liest in `_ready` alle Daten, baut Blöcke, Gelände, beide Dörfer, Figur, Wald und Gegner; beim Laden kommt danach `_restore`.
  `_process` zählt Forschungspunkte, Rezepte, Ausbildung und das automatische Speichern weiter.
- **Ladebild:** `main_menu.gd` öffnet `LoadingScreen` und hängt es vor dem Szenenwechsel unter die Wurzel, damit es ihn überlebt. `world.gd` meldet am
  Ende von `_ready` die fertige Welt (`wait_for`). Solange es steht, ist das Spiel angehalten und 3D aus, nur das Gelände wächst weiter. Ohne Ladebild
  (Tests, Leistungs-Probe) läuft die Welt gleich los. Zahlen: `"loading"` in `data/settings.json`. Drehbücher warten auf die Meldung „Ladebild zu“.
- **Startbildschirm** (`main_menu.gd`): Die erste Seite (`_home`) steht frei auf der Bühne, alles andere sind Seiten in einem Fenster (`_open_page` …
  `_finish_page`). `_back` ist der eine Weg zurück, für den Knopf und für Esc. Zurück aus der Wahl des Modus geht es dorthin, woher man kam (`_came_from`).
  Jede neue Seite geht durch `_focus_first` und nimmt danach 0,4 Sekunden weder Klick noch Enter an (`FRESH`): Sonst trifft sie der zweite, der noch der alten galt.
  Auch die Maus, die dann schon auf einer Kachel liegt, zählt erst, wenn sie sich bewegt.
  Modus, Schwierigkeitsgrad und Klasse baut `_add_choices` als Kacheln mit Bild: `"brief"` (höchstens zwei kurze Zeilen, `\n` trennt sie) steht auf der Kachel,
  `"description"` darunter im Feld. `"recommended": true` gibt ihr das Fähnchen „Empfohlen“ und die erste Wahl. Klick und Pfeiltasten wählen nur (`_chosen`), weiter geht der blaue Knopf in
  `actions`, ein Doppelklick oder Enter. Wer eine Kachel wählt, sobald sie die Pfeiltasten erreichen, darf nicht aus Versehen darüber laufen: Darum sind die Wege von „Zurück“, Kreuz, Feld und
  blauem Knopf zu den Kacheln fest (`_below`), und für Tab ist die ganze Reihe ein Halt. Bis zur ersten Seite merkt sich `_picks` die Wahl jeder Seite, auch vor und zurück.
  Bei der Klasse stehen im Feld auch ihre Fähigkeiten mit Bild und `"brief"` (`_abilities_of`, alles aus dem Klassenbaum mit `"ability"`), und in jeder Kachel steht statt eines Bilds die Figur
  auf ihrer Bühne (`FigureView`). Nur die gewählte und die unter der Maus leben, die anderen sind stehende Bilder: Fünf 3D-Bühnen in jedem Bild neu zu zeichnen kostete zu viel.
- **Welt:** Es gibt zwei Rechnungen. `WorldGenerator` (Fassung 1) baut die eine Welt von früher und ändert sich nie, das prüft `tests/test_land.gd`.
  `LandGenerator` (Fassung 2) baut aus einer Zahl und `"land"` in `data/world.json` jedes Mal eine andere: bei einem neuen Spiel, wenn
  `GameSession.world_seed` über 0 ist. Das Menü setzt immer eine (`_start` in `main_menu.gd`), 0 gibt es nur ohne Menü, also in Tests. Nach dem Laden steht
  dort die Zahl der Partie. Zahl, Richtung und Volk des Gegners und eine Kopie von `"land"` stehen als
  `"world"` in den Kopfdaten des Spielstands; ohne diesen Eintrag ist es Fassung 1. Neue Werte in `"land"` gelten also nur für neue Spiele, eine
  andere Rechnung darf nur greifen, wenn ein neuer Wert dasteht. So bei den Bäumen: `"crown"` sind feste Lagen (alte Stände), `"clumps"` runde Ballen
  `[Abstand vom Stamm, Höhe über dem obersten Stammblock, Radius, Höhe : Breite]`, daraus rechnet `_clumps` beim Start je Art und Stammhöhe acht verschiedene Kronen.
  `tests/test_land.gd` hält beide Welten aus `tests/saves/` fest und die neue mit einer Summe (`NEW_WORLD`): Wer Zahlen in `"land"` ändert, trägt dort die neue ein.
  Jeder Bereich hat eigenen Zufall (`seed_of`): Ein neues Erz verschiebt keinen Hügel.
- **Wasser** liegt immer auf `WorldGenerator.water` (y −5), einen Block tief. Für `is_solid`, `raycast` und die Wegsuche ist es Luft, wie eine Fackel. Wer Blöcke
  wegnimmt, fragt vorher `WorldAccess.flood_of`: welche Zellen laufen voll (`[]` = keine), `null` = das Wasser fände keinen Halt, also stehen lassen. `remove`
  füllt danach von selbst. Wer dort gar nicht graben soll (Sammler), fragt `holds_water`. Notfall-Graben fragt bewusst nicht, sonst wäre man hinter einem See sicher.
  Gezeichnet wird es als Netz (`_clear_cube` in `block_library.gd`), denn die Oberseite eines Würfels fehlt unter jedem Block darüber, also unter jeder Brücke.
  Von unten sieht man es nicht, darum hält `WorldAccess.way_to_water` die Kamera der Außensicht darüber.
- **Bühne:** Das Dorf hinter dem Startbildschirm (`menu_stage.gd`, zusammengestellt in `data/menu.json`) ist eine eigene kleine Welt in einem
  `SubViewport`: Gelände aus dem `WorldGenerator` als ein einziges Netz, darauf Modelle, `Daylight` mit stehender Uhr und die Umgebung des Spiels
  (`assets/sky/environment.tres`) als Kopie. Kein VoxelTerrain, keine Physik, keine KI. Sie entsteht nach dem ersten Bild, je Bild ein Schritt. Sie
  bewegt sich nur auf der ersten Seite, höchstens 60-mal je Sekunde, bei „Niedrig“ gar nicht, und bleibt stehen, wenn der PC nicht mitkommt
  (`_watch`). Ihr letztes Bild nimmt `MainMenu.backdrop()` ins Ladebild mit. Nah am Dorf stehen nur die Bäume aus `"trees"` (Zellen des Generators,
  8 Blöcke groß): Nach jedem Umstellen prüft `tests/test_menu_stage.gd` rundum, ob etwas vor der Kamera steht. Ohne Bildschirm gibt es sie nicht,
  und ein Drehbuch bekommt sie nur mit `func _init() -> void: MenuStage.on = true`, denn ohne Grafikkarte kostet sie bis zu einer Minute.
- **Zahlen:** Daten immer über `GameData.load_game` lesen, nur dort wirken Volk, Modus und Schwierigkeitsgrad. Forschung, Verzauberung, Klasse und
  Wirkungen auf Zeit ändern Werte einheitlich als `{"stat", "op", "value"}`; abgefragt wird mit `stat("name", grundwert)`: `Research` → `Village` → `Player`
  (nur die Figur kennt die Klasse).
- **Forschung, knappe Punkte:** `"choice"` in `techs.json` macht aus zwei Forschungen „eins von beiden“: gleiches Wort, gleiches Zeitalter, in der Datei
  direkt hintereinander (nur dann stehen sie im Baum untereinander, `tests/test_data.gd` prüft es). `Research.rivals(id)` nennt die andere Seite, ist sie
  erforscht, sperrt `research_problem`. `"research_speed"` wirkt auf alle Punkte aus Gebäuden (`Village.research_per_second`), nicht auf die aus Zielen.
  `"tower_damage"` wirkt auf jeden Schuss eines Hauses, `"toughness"` teilt den Schaden an jedem Haus (`Building.take_damage`). `max_health` bleibt,
  sonst spränge die Lebenszahl aller Häuser. `"train_speed"` teilt die Zeit jeder Ausbildung, auch der laufenden (`Building.train_seconds_left`,
  danach richten sich Fenster und Dorf).
  Der Gegner legt für frühere Forschungen seines Bauplans auch die Punkte beiseite, nicht nur die Rohstoffe (`AiVillage._work_on`).
- **Obergrenze:** `"limit"` in `buildings.json` = so viele darf ein Dorf davon haben, Baustellen zählen mit. `BuildMode.limit_problem` fragen beide Völker.
  Alte Spielstände dürfen darüber liegen, es kommt nur keins dazu. Auch für den Wächter im Turm (`"population"` unter 0) verlangt es dort einen freien
  Platz. Vergeben ist der ab der Baustelle, ein Wohnhaus zählt erst fertig (`Village.population_limit`). Auf der Kachel steht nur der Anfang bis zur Klammer.
- **Einstellungen:** Vorgaben und Grafik-Stufen stehen in `data/settings.json`, in `user://options.cfg` nur, was der Spieler anders haben will.
  `GameData.load_game` legt es übereinander: Vorgabe, dann Stufe, dann einzelne Werte. Umstellen nur über `Options` (`set_value`, `set_preset`,
  `reset`): Es prüft, speichert und meldet `changed` an Figur, Welt und Fenster. Ein neuer Wert braucht seine Vorgabe, die erlaubten Werte in
  `Options.CHOICES` und eine Zeile in `settings_window.gd`. Je Zeile steht ein Wert in der Datei; was eine Fassung nicht kennt, lässt sie stehen.
- **Tasten:** Eine neue Eingabe braucht ihren Eintrag in `project.godot` und eine Zeile in `data/controls.json`, dann steht sie auf der Seite
  „Steuerung“ und lässt sich umlegen (`tests/test_controls.gd` vergleicht beides). `"scope"` sagt, wo sie gilt: Doppelt ist eine Taste nur, wenn beide
  zugleich gelten. `"hold": true` = man hält sie gedrückt (kein Mausrad), `"fixed": true` = nicht umlegbar, `"text"` steht statt einer Taste da
  (z. B. „Strg + Zahl“).
- **Texte nennen nie eine Taste**, sondern die Eingabe: `{interact}`, `{map_view}`. `Controls.fill` setzt ein, was gerade gilt, auch in Texten aus
  `data/`. `Hud.show_hint` macht das selbst. Ein Fenster füllt seine Hilfezeile in `open`, nicht in `setup`: Umgelegt wird mitten im Spiel. Was dabei
  auf dem Bildschirm steht, hört auf `Options.changed`.
- Gemerkt wird die Lage auf der Tastatur, benannt wie auf einer US-Tastatur (`[keys]` in `user://options.cfg`, unter 32 eine Maustaste), gezeigt, was
  dort auf der Taste steht: Die Lage „Z“ heißt auf einer deutschen Tastatur „Y“. Nach jedem Umlegen lässt `Controls.apply` alle Eingaben los, sonst
  bliebe eine gedrückt, deren Taste gerade eine andere Bedeutung bekam, und die Figur liefe von selbst.
- **Einführung:** Die Schritte stehen in `data/guide.json`. Auslöser wie in `data/milestones.json` (`item`, dazu `"count"`, und `building`), neu sind
  `tech` (erforscht) und `milestone` (erreicht; `"unit"` sagt der untersten Zeile, um welche Einheit es geht). `"enemy": true` = nur mit Gegner.
  `guide.gd` rechnet ohne Anzeige aus, welcher Schritt offen ist, `guide_card.gd` zeichnet den Kasten und stößt das Rechnen an: ein Bild nach
  jeder Änderung an Dorf, Inventar oder Forschung und einmal je Sekunde. Im Spielstand steht nur `guide_done`, alles andere ergibt sich aus dem Spiel.
  Ändern sich Texte, Kosten oder Fenster, `tools/messen/einfuehrung.gd` laufen lassen: Es tut nur, was im Kasten steht.
- **Ziele** (im Code `milestone`) stehen in `data/milestones.json`, Seite und Meldung lesen `"name"`, `"description"` und `"group"` von dort. Was geschieht,
  meldet das Spiel mit `Research.notice(Art, id, Anzahl)`: `item`, `building`, `age`, `unit` (Kämpfer), `craft`, `enchant` (Anzahl = Stufe), `people`
  (Anzahl = `head_count`), `find` (eine Kiste geöffnet). Was sich über die Partie summiert, zählt `Village.count` und meldet es selbst: `enemy` und `lost` (jemand fällt), `block` (die
  Figur baut ab, auch durch Sprengen), `leader`, `raid` (Angriff vorbei, Lager steht). Diese Zahlen (`Village.counts`) stehen im Spielstand, auch für die
  Bilanz am Ende. Eine neue Art braucht ihre Meldung im Code und einen Fall in `tests/test_milestones.gd`, ein neues Ziel einer vorhandenen Art nur Daten.
  Beide Völker bekommen die Punkte. Die Seite „Ziele“ (`goals_window.gd`) zeigt je `"group"` ein Regal, höchstens zehn Ziele: eines groß auf der goldenen Tafel, die übrigen auf den Brettern in der Reihenfolge
  der Datei. Jedes braucht ein eigenes `"icon"`. Auf die Tafel kommt das erste offene, das im laufenden Zeitalter zu schaffen ist (`_next_of`). Welches das ist, steht in keiner Datei, `ages_needed` liest es aus den
  anderen: `"age"` und `"drop"` der Blöcke, `"recipe"`, `"convert"` und `"age"` der Gebäude, `"requires_tech"` der Rezepte und Verzauberungen. Den Stand („12/50“) kennt die Seite bei `people`, `block` und `enemy`.
  Was `"enemy": true` hat, fehlt in der friedlichen Welt, die Art `find` in der Welt von früher.
- **Funde** (`finds.gd`, nur mit `LandGenerator`): `"finds"` in `data/world.json` sagt, wann was wo auftaucht, `"find_site"`, wie ein Lager aussieht (`"model"`
  und `"solid"` wie bei einem Gebäude, dazu `"fire"` und `"chest"`). Ein Fund kann unter `"site"` ein eigenes nennen, so das Alte Portal: sein Modell
  und darin das Teil `camp`, von dem Zelt, Feuer, Kiste und Deckel kommen. Je größer der Platz, desto eher landet er in einer fremden Landschaft (7 × 7 Blöcke: in
  20 Welten nie, 9 × 9: zweimal). `state` steht so im Spielstand
  (`"finds"`): Wer dort fehlt, ist noch nicht aufgetaucht, ohne `"at"` gibt es in dieser Welt keinen Platz für ihn. `tick` sucht den Platz über viele Bilder
  (je Bild eine Säule von 16 × 16 Blöcken, die Höhen der fernen kennt noch niemand) und stellt jedes Lager aus `state` hin, auch nach dem Laden. Ein Lager
  ist ein `Building` ohne Volk: Es steht in `Village.landmarks`, eine Liste für alle Völker, und damit in `all_buildings`. Angreifen und benutzen lässt es sich
  nicht. Die Rauchsäule (`scenes/buildings/smoke_column.tscn`) steht auch über dem Dunst (`disable_fog`). Ihre Farben für Tag und Nacht stehen in
  `"find_smoke"`, `Finds.shine` mischt sie: am Tag dunkel vor dem hellen Himmel, nachts unten von der Glut beleuchtet, sonst fände man sie nicht.
- **Das Volk nebenan:** `"nations"` in `data/ai.json` nennt je Volk Name, Farben, Begrüßung (`"hello"`), Plan und was bei `"attack"` anders ist. Was
  darüber steht, gilt für alle. `GameData.load_game` legt das Volk aus `GameSession.nation` darüber (oder das, was der Modus unter `"nation"` festlegt), erst danach rechnen
  Modus und Stufe. `LandGenerator.nation`
  wählt es mit eigenem Zufall aus der Zahl der Welt, `World` merkt es sich als `"nation"` neben der Richtung. Fehlt es (Stände von früher, die Welt ohne
  Zahl), sind es die Eberleute (`DEFAULT_NATION`). Mit einem vierten Volk wohnt in vielen Welten ein anderes, gespeicherte Spiele behalten ihres. Der
  Startbildschirm nennt immer die Zahlen der Eberleute: Sie kommen am frühesten, „kein Angriff vor …“ stimmt also für alle. Ihre Begrüßung gibt `World` nach
  90 Sekunden an `Hud.hello`, dort wartet sie, bis sonst nichts Großes dasteht.
- **Woran man ein Volk am Umriss erkennt**, steht ebenfalls dort. `"people"` nennt je Einheit ihr Teil aus `assets/units/nations/` (`"default"` für alle übrigen),
  jedes Netz darin heißt wie der Körperteil, an dem es hängt (eine Haube dreht sich mit dem Kopf). Wer ein solches Teil trägt, bekommt von `figure.gd` auch den grimmigen Kopf seiner Einheit aus `assets/units/foes/`.
  Heißt dort ein Ordner wie der Anfang des Teils, gilt der: Mit `falcon_wings` kommt der Kopf aus `foes/falcon/`, ohne Kriegsbemalung.
  `"houses"` nennt je Gebäude eines aus `assets/buildings/` (`"part"`), dazu auf Wunsch eine andere Stelle für den Rauch (`"smoke"`), `"icon"` sein Fahnenzeichen. Fehlt etwas davon, sieht es
  dort aus wie bei allen. `World` legt alles als `Village.nation` und `Village.icon` ab, der Spieler hat nichts davon. Räuber haben nur das grimmige Gesicht (`"people"` bei `"guard"` in `data/world.json`). Das Zeichen steht neben der Begrüßung, auf dem Tuch
  „Angriff!“ und als Marke ihres Dorfs im Kompass. Ein neues Volk braucht also nur Daten, Modelle und ein Bild (Test `data`).
- **Spieler, Gegner, Räuber:** `World._villages` sind Spieler und Gegner: Vorrat, Forschung, Spielstand, Ausbildung. Die Räuber (Wachen der Funde) sind auch ein `Village`,
  stehen aber nur hinten in `_village.enemies`, und nur, wenn es einen Gegner gibt. Darum gilt: Wer auf Feinde schießt, zielt oder ihnen ausweicht, nimmt
  `enemies` und trifft sie von selbst mit. Wer das Volk meint, das man besiegen muss (Spielende, Warnung vor Angriffen, die Zeile mit seinem Namen), nimmt `enemies[0]`.
  Räuber haben keine Gebäude, kein `research` und kein `main_building`. `spares_houses` heißt: Ihre Leute greifen nur Leute an. Sie sind da, solange das
  Gelände um ihr Lager geladen ist (`Finds._lead`), darum sieht man sie auch von daheim in der Karte; gemerkt wird nur ihre Zahl (`"left"`). Umkehren lässt
  sie wie jeden Soldaten `Unit._lets_go`, nur dass sie einen festen Platz am Feuer haben (`Unit.home`), von dem aus es zählt.
- **Offene Gebäude:** Mit `"solid"` in den Daten stößt man nur gegen die genannten Kästen, sonst gegen den ganzen Grundriss. Wo zwischen ihnen ein Mensch Platz
  hat, führt auch die Wegsuche hindurch (`Building._gaps`), und nur die Kästen verdecken, worauf man zielt (`Building.get_aim_parts`).
- **Großes Portal:** Was es tut und was man davon sieht, steht in `Portal` (`portal.gd`). Es hängt an jedem Gebäude, dessen Daten `"portal"` nennen (`"seconds"`,
  `"light"`). `"near_camp"` begrenzt den Bauplatz: so viele Blöcke vom ersten Lager des Dorfes. Es gilt nur für die Figur (`BuildMode._find_problem`), der Gegner baut ohnehin dicht am Lager (`build_radius`). `left` ist die Uhr: `OFF` = aus,
  über 0 = sie läuft, 0 = geschafft. `stop()` löscht sie wieder (der besiegte Gegner). Sie zählt mit `delta`, steht also im Esc-Menü, und liegt im Spielstand beim
  Gebäude. `World` hört auf `started`, `held` und `destroyed` (Meldung, Horn, `counts["portal"]`, Spielende), `Hud._show_portals` zeigt die Zeilen, und
  `Portal.running(village)` sagt jedem, ob eins läuft. Getroffen wird die ganze Scheibe im Ring, obwohl man zwischen den Hörnern hindurchgeht.
  Was der Gegner tut, steht in `AiVillage._storm`: das eigene einschalten und daheim bleiben oder mit allen gegen das andere ziehen. Mana macht er in
  `_convert_missing` aus Kristall, kurz bevor er bezahlt.
- **Spielende:** `World._check_end` fragt `GameMode.outcome`, `_summary` stellt die Bilanz aus Spielzeit, Zeitalter, Klasse und `Village.counts` zusammen,
  `EndWindow` zeigt sie. Stände von vor den Zählern bekommen beim Laden `counts["incomplete"]`, dann sagt das Fenster dazu, dass Zahlen fehlen.
  Für den Sieg zählt der leichteste Schwierigkeitsgrad, auf dem die Partie lief (`_easiest`, im Stand unter `end`). `Wins` merkt sich je Klasse die gewonnenen in
  `user://siege.cfg`, unabhängig von den Spielständen; ein gewonnener Stand trägt sich beim Laden nach. Tests setzen `Wins.path`. In den Kopfdaten
  steht dann `"won"`, damit schon das Ladebild kein Ziel mehr nennt (`GameMode.goal_text`).
- **Probefassung:** dasselbe Spiel, das vor einem Zeitalter endet. `Program.demo` ist der eine Schalter, gesetzt vom Bau (Merkmal `probe`, `tools/bauen.sh probe`), in Tests
  von Hand, in Drehbüchern mit `FASSUNG=probe` vor `tools/schauen.sh`. Das letzte spielbare Zeitalter trägt `"demo_ends"` in `data/ages.json`, sonst steht die Grenze nirgends.
  `Research.is_full_only(nummer)` sagt, ob man ein Zeitalter hier nie erreicht, `from_age` nennt es dem Spieler („Ab Eisenzeit, im vollen Spiel“). `advance` lehnt dort ab, ohne
  etwas abzuziehen, `ResearchTree` meldet `demo_ended`, und `EndWindow.show_demo_end` zeigt je späterem Zeitalter drei kurze Zeilen mit Bild (`"outlook"` in `ages.json`).
  Solange es offen ist, steht das Spiel wie im Esc-Menü (`EndWindow.open`), anders als hinter „Gewonnen!“: Hier gibt der Nachbar nicht auf.
  - Was ein Eintrag in `data/` dort anders sagt, steht bei ihm unter `"demo"`, zum Beispiel ein Modus ohne das Große Portal: `GameData.load_json` legt es darüber.
    Nennt ein neuer Text etwas Späteres oder kostet etwas Offenes einen späteren Rohstoff, wird `tests/test_demo.gd` rot.
  - Ziele, die nie zu schaffen wären, lässt `GoalsWindow.setup` weg, Schritte des Gegners `AiVillage.configure`: Für einen offenen Schritt legt er alles zurück, er baute
    sonst nie mehr etwas. Soldaten als Ersatz hängt `"plan_more"` beim Volk unter `"demo"` an. `tests/test_demo.gd` spielt jeden Plan auf jeder Stufe durch.
  - Beide Fassungen benutzen denselben Ordner und dieselben drei Plätze, darum findet das volle Spiel die Stände von selbst. Ein Stand mit späterem Zeitalter läuft auch
    in der Probefassung weiter, nur höher geht es dort nicht. Seine Seite „Ziele“ und der Plan des Gegners sind dort kürzer (beide entstehen, bevor der Stand geladen
    ist), im Stand selbst geht nichts verloren. `tests/saves/probefassung.sav` ist ein echter von dort.
  „Noch eine Partie auf …“ gibt Modus und Schwierigkeitsgrad (`World._next_grade`) über `GameSession.next` an den Startbildschirm, der dann gleich nach der Klasse fragt.
- **Blockwelt:** nur über `WorldAccess` lesen und ändern, sonst fehlt die Änderung im Spielstand und der Ton bleibt aus.
- **Boden laden:** vier Arten von Betrachtern (`VoxelViewer`). Die Figur lädt alles rund um sich (`"view_distance"`), jedes eigene Lager und die
  Mitte des Gegner-Dorfs nur Kollision (`_hold_ground` in `world.gd`; steht schon ein Anker in der Nähe, gilt der mit, ein fernes Lager kostet rund 20 bis 35 MB
  und knapp zwei Sekunden Ladezeit), ebenso jeder Soldat des Gegners, der weiter als 64 Blöcke von daheim weg ist, 48 Blöcke um sich
  (`AiVillage._take_ground_along`; ohne Boden bleibt jede Einheit stehen), das „Auge“ der Karte (`Player/MapEye`, gesteuert von `map_view.gd`) nur Bilder. Es öffnet erst, wenn der Boden
  der Figur nicht bis in die Bildecken reicht, wächst Ring um Ring, damit nie viel auf einmal ansteht, und schließt mit der Karte. Was nur das
  Auge geladen hat, gibt es für Dörfer und Einheiten nicht: `WorldAccess` antwortet, als wäre es nicht da (`map_eye`). So ändert Hinsehen
  nichts am Spiel.
- **Tageszeit:** `Daylight` (`daylight.gd`, legt `world.gd` an) zählt die Uhr und stellt in jedem Bild Sonne oder Mond (dasselbe Licht), Umgebungslicht,
  Dunst und Belichtung (in der Karte nachts heller und in der Dämmerung nie dunkler als nachts, dazu der Regler „Helligkeit“), elfmal je Sekunde auch den Himmel (`assets/sky/sky.gdshader`),
  nach der Tabelle in `data/daylight.json`. Zwischen zwei Zeilen wird überblendet. `hold(0.35)` hält die Uhr mittags an: So machen es die
  Leistungs-Probe und alle Drehbücher, sonst wären Bilder und Messungen nicht vergleichbar.
  Wer wissen will, wie dunkel es draußen ist, fragt `night` (0 = Tag, 1 = Nacht), wie hell Laternen und Feuer brennen, sagt `lamps`.
  Ab 0,5 ist Nacht: `World._process` stellt dann `Village.night_reach` um, und danach richten sich die freien Leute (`_find_work` in `villager.gd`: zuerst nur
  nahe am Lager, sonst wie am Tag).
- **Ein neuer Shader für etwas in der Welt** (Pflanze, Glas, Waffe) bindet `assets/skylight.gdshaderinc` und `assets/sky/haze.gdshaderinc` ein und braucht drei
  Zeilen, sonst fällt er nachts, im Stollen oder am Ende der Sicht heraus: `ALBEDO = by_night(Farbe);`, `AO = skylight(Ort);` (mal der eigenen Verdeckung) und
  `FOG = haze(Ort - CAMERA_POSITION_WORLD);`. Der Ort ist der in der Welt, nicht der im Modell. Gehört es zum Boden, dazu `ALBEDO *= map_ground;`: Wasser wird
  damit nachts in der Karte tiefblau, was in der Karte auf dem Boden steht wie die Kronen, nimmt `blue_of` und `light()` aus `assets/blocks/map.gdshaderinc`, sonst steht es dort grau im Blau.
  Was bis über den Horizont aufragen kann, lässt `vertex()` ganz im Dunst wegfallen wie in `blocks.gdshader`, sonst schneidet es Kanten in die Wolken.
  Kein eigener Wert (`uniform`) darf heißen wie eine Variable in einer eingebundenen Datei: Godot verwechselt die beiden, und erst die Grafikkarte lehnt den
  Shader ab. Einlesen und Läufe ohne Bild bleiben grün, darum prüft es `test_shader_values_share_no_name_with_an_included_variable`.
  Eine Ausnahme ist die Lichtsäule des Großen Portals (`assets/effects/beam.gdshader`): Sie ist selbst das Licht, darum kein `by_night` und kein `skylight`,
  und sie zeigt den Weg dorthin, auch weiter als die Sicht reicht, darum kein Dunst. Nur ihr Fuß verblasst ab `haze_range`, dort ist kein Boden mehr zu sehen.
  Leute (`figure.gdshader`) nehmen von `by_night` nur rund ein Drittel, sonst stünden sie nachts da wie aus Stein und die Volksfarbe wäre weg.
  Nachts in der Karte leuchtet ihr Stoff dazu ein wenig selbst (`EMISSION`), im blauen Licht wäre Rot fast schwarz.
  Der Wirbel im Ring (`portal.gdshader`) leuchtet nachts ebenso, hält sich aber an den Dunst, die Kristalle daneben halten sich an alle drei Zeilen.
- **Dunst:** `haze.gdshaderinc` rechnet den Himmel samt Schein der Sonne (`clear_sky`) und Wolken (`clouds`), für den Himmel selbst und für alles, was in der
  Welt steht. So hat es ganz im Dunst genau die Farbe, die der Himmel dahinter hat. Ohne die Wolken stünden ferne Bäume als himmelblaue Löcher darin. Ohne die
  Zeile nimmt es Godots eigenen Dunst in der Farbe des Horizonts und steht am Ende der Sicht wie ausgeschnitten vor dem Himmel. Beginn und Ende (`haze_range`)
  nimmt `Daylight` aus der Umgebung der Kamera, in der Karte also aus ihrer eigenen.
- **Nacht in der Karte:** `map_ground` ist dort nachts das Blau, in dem Boden, Seen und Dunst liegen, sonst überall weiß. Häuser und Leute behalten ihre Farben
  und heben sich deshalb ab. Beim Boden bekommt der Schatten die Farbe ganz, das Mondlicht nur halb, und im Schein einer Lampe ist sie weg. Sand und Schnee
  nehmen nur wenig davon an, sonst sähen sie aus wie Wasser, Sand wird dafür dunkler. Gemessen wird die Farbe ohne den Schatten der Ecken, sonst bekäme Sand dort blaue Flecken. Helles und Warmes wird nachts auch kaum grauer (`block_by_night` in `skylight.gdshaderinc`, in beiden Ansichten und in der Hand),
  sonst läse man Sand als Schnee. In der Dämmerung sind Sonne und Mond aus oder werfen lange Schatten: `Daylight.ground_light` rechnet
  aus, wie viel Licht dem Land gegen die Nacht fehlt, die Belichtung der Karte gleicht es aus, und `map_lamp` dämpft die Lampen am Boden um dasselbe.
- **Dunkel unter der Erde:** `SkyMap` (`sky_map.gd`) merkt sich jede Blocksäule, deren oberster gewachsener Block fehlt, und rechnet daraus ein Bild von
  oben: ab welcher Höhe eine Säule freien Himmel hat und wie weit es sonst bis zur nächsten Öffnung ist. `skylight()` in
  `assets/skylight.gdshaderinc` macht daraus die Helligkeit an einem Bildpunkt, `SkyMap.openness` rechnet dasselbe für einen Ort.
  Jedes Modell bekommt deshalb schon in `Models.open` den `house.gdshader` statt des Materials aus der Datei, auch Waffen und Werkzeug. Blöcke und
  Bilder in der Hand zeigt `assets/blocks/held.gdshader`. Die Lampe der Figur hängt an `Daylight`. Sie geht nach `SkyMap.gloom` an, also schon im engen
  Einstieg unter freiem Himmel, und wird tiefer unten schwächer (`deep`), sonst wäre es dort heller als am Eingang. In der Karte hängt sie drei Blöcke
  über der Figur (`map_energy`, `map_range`). Was man in der Hand hält, liegt auf einer eigenen Ebene (`HAND_LAYER`) und bekommt weniger davon, sonst wäre
  es nachts heller als am Tag. Was ein Drehbuch mit `_tool` an `WorldAccess` vorbei gräbt, sieht `SkyMap` nicht: Dort bleibt es hell.
  Jede Änderung am Boden rechnet eine Kachel neu (gut eine Millisekunde), aber nur im Bild, 128 Blöcke um die Kamera: Sonst bezahlte man für jeden Spatenstich im Dorf des Gegners.
  Das Gelände wirft seine Schatten von beiden Seiten (`cast_shadow` in `world.gd`), sonst scheint die tiefe Abendsonne durch Stollenwände, die man nur von hinten sieht.
  Zwei Werte gehören zusammen: die Weichzeichnung (`soft_shadow_filter_quality` 3 in `project.godot`, darunter liegt ein Punktmuster auf Gesichtern) und der Abstand
  (`shadow_bias` 0.05 in `world.tscn`; mehr, und der Schatten einer Hutkrempe beginnt erst auf der Nase, weniger, und Hänge bekommen bei tiefer Sonne Streifen).
  Reicht ihr Strahl im Fels bis an den Rand der gezeichneten Welt, verdeckt sie dort nichts mehr. `Daylight._apply` blendet sie für die Figur dann ganz aus (`in_rock`).
- **Land von oben:** `LandPicture` (`land_picture.gd`) malt ein Bild mit einem Punkt je Blocksäule: rot = hier liegt ein See, grün = Höhe des obersten
  Blocks. Das rechnet ein eigener Faden, immer wenn die Kamera 32 Säulen weiter ist. `assets/land.gdshaderinc` macht daraus zusammen mit `SkyMap` die
  Oberseite des Bodens (`ground_at`), also auch in Gruben. Daran findet das Wasser sein Ufer und die Karte ihre Geländekanten (helle Oberkante in
  `blocks.gdshader`). Was jemand aufschüttet, steht nicht darin, das merkt sich `SkyMap` (`_raised`, Deckkraft ihres Bilds), sonst liefe eine Kante durch jedes eingeebnete Dorf. Die Welt von früher hat keins (`on_land_map` ist dann überall falsch).
- **Ausgetretener Boden:** `WornGround` (`worn_ground.gd`) führt ein Bild mit einem Punkt je Blocksäule: wie ausgetreten es dort ist. `BlockLibrary.show_worn` gibt
  es den Shadern von Blöcken und Pflanzen. Das ist nur Farbe, kein Block ändert sich. Welches Bild eine Oberseite dort zeigt, nennt `"worn"` in
  `data/blocks.json`; ohne läuft sich dort nichts ab (Gebautes, Fels, Schnee). An der Seite kommt dort das Bild der Unterseite hervor. Die Ringe um die Häuser ergeben sich aus `all_buildings` (auch beim Gegner und in
  Lagern), im Spielstand stehen nur die Pfade (`"paths"`: je Säule x, z und 0 bis 255). Ein gefallenes Haus lässt seinen Ring als Pfad zurück, und der wächst
  zu. Das Bild folgt der Kamera in Schritten von 32 Säulen und geht nur bei Änderung an die Grafikkarte, höchstens einmal je Sekunde. Den Rand fransen erst
  die Shader aus. Auf der Bühne macht das `_wear_ground` in `menu_stage.gd`.
- **Kampf:** Regeln in `combat.gd`, gemeinsam für Figur, Einheiten und Gebäude. `Combat.targets_of` liefert eine neue Liste, über die man
  gefahrlos laufen kann, während Ziele sterben. Alle Lebensbalken sind ein und dasselbe Netz mit eigenen Werten je Balken
  (`assets/ui/health_bar.gdshader`), damit viele zusammen kaum etwas kosten. Der Shader hält sie zwischen 2,5 und 10,5 % der Bildhöhe (`SMALLEST`, `LARGEST`)
  und zeichnet bei vollem Leben nur das Dreieck des Gegners. In der Karte hält er es über dem Kopf, auch von schräg oben (`HEAD`), und teilt seine Farbe durch
  `exposure`: Nachts stellt die Karte das ganze Bild heller, das Rot brannte sonst zu Weiß aus. Ob überhaupt etwas zu sehen ist, sagt `Combat.show_health`. Wer Gegner ist, sagt `Village.is_foe`.
- **Platz im Dorf:** `Village.head_count()` zählt Einheiten und alle in Ausbildung. Wer mit einem Lager kommt (`"spawns"`) und keinen Platz
  hat, wartet als Zahl in `Building.waiting` (steht auch im Spielstand). `_move_in` in `world.gd` sieht in jedem Bild nach, ob einer nachrücken
  kann, egal wodurch der Platz frei wurde. Der Gegner lässt niemanden warten, den er nicht braucht (`_forgo_surplus` in `ai_village.gd`),
  und bildet Sammler nach, die ihm fehlen (`_lost_gatherer`). Das Maß ist beide Male, wie viele seine fertigen Lager mitbringen.
  `Village.changed` meldet auch neue und gefallene Einheiten.
- **Satz zum Gebäude:** `"description"` in `data/buildings.json`. Zahlen stehen darin als Platzhalter (`{places}`, `{people}`, `{points}`, `{range}`, `{input}`,
  `{output}`, `{keep}`, `{seconds}`), denn manche ändert der Spielmodus. `Hud.about_text` setzt sie ein. In der Karte steht er mit Name, Preis und dem,
  was fehlt, im Kasten über dem Brett (`BuildBoard.about`), nicht in `tooltip_text`: Godots Kästchen verdeckt die Meldungen und schluckt außerhalb der Fenster das erste Esc.
  Auf welchem Reiter es steht, sagt `"group"`; ohne `"group"` kommt es in den ersten. Reiter und Kacheln folgen der Reihenfolge der Datei. Ein Reiter ohne
  baubares Gebäude ist weg, ein einzelner auch. Verschiebt sich etwas, `data/guide.json` ansehen: Vier Schritte nennen den Reiter beim Namen.
- **Türme:** Jedes Haus mit `"ranged"` in `data/buildings.json` schießt (`Building.tick_tower`), dazu gehören `"damage"`, `"attack_range"` (ab der Mitte des Hauses),
  `"attack_cooldown"` und in `"ranged"` `"at"`: Dort startet das Geschoss. Ziel ist der Nächste aus allen `village.enemies`, den er sieht. Verdeckt ist, was
  hinter Blöcken steht, Häuser zählen nicht. Wer weiterläuft, weicht aus, wie bei jedem Pfeil. Ohne Ziel sieht er nur zweimal je Sekunde nach. Wen er erreicht,
  sagt `Building.covers`: Danach richten sich auch die Angreifer (`AiVillage._command_soldiers`), sie nehmen sich zuerst den Turm vor. Jeder Turm fängt
  versetzt an (`_towers`) und zählt mit `+=` weiter: Werden zwei zugleich fertig, schießen sie nie im selben Bild. Im Spielstand steht davon nichts.
  Auch die Burg ist so ein Turm: Sie schießt genauso, bildet nebenbei aus und kostet mangels `"population"` keinen Platz.
- **Geschützturm:** ein Turm mit `"explosion"` bei `"ranged"`: Die Kugel trifft alle Gegner ringsum. Leuten, Häusern und Blöcken des eigenen Dorfes tut sie
  nichts (`"crater": 0`, `tests/test_tower.gd`). Heißt ein Teil des Modells `barrel`, dreht es sich erst zum Ziel, dann fällt der Schuss (`BARREL_SPEED`);
  `"at"` ist seine Mündung, wenn es nach vorn zeigt, und dreht sich mit. Mit `"flash"` kommen dort Mündungsfeuer und Rauch heraus (`Effects.smoke`).
- **Rest im Lager:** `"keep"` in einem `"recipe"` (Markt): So viel bleibt danach im Dorf-Vorrat liegen, das Inventar der Figur zählt nicht mit
  (`Building.tick_recipe`). Mit `"or"` hat ein Rezept ein zweites Ergebnis zur Wahl, es entsteht das, wovon weniger Runden im Vorrat liegen. `AiVillage.raw_needs` überspringt solche Rezepte, sonst holten die Sammler des Gegners Stein, sobald Holz fehlt. Der Rest muss für
  jeden Preis in Stein reichen (`test_data.gd`), denn der Markt verkauft schneller, als die Sammler liefern.
- **Tore:** Jedes Haus mit `"passage"` in `data/buildings.json` (erste und letzte offene Spalte über die Breite) ist ein Tor. Fertig besteht es aus drei festen
  Kästen (Pfeiler, Sturz) und einem eigenen Körper im Durchgang (`_make_passage`) auf Ebene 8 (Tore des Spielers) oder 16 (Tore seiner Gegner, `is_foe`). Wer
  woran stößt, sagt `Building.mask_of`: jedes Volk nur an fremde. Als Baustelle ist der ganze Kasten zu (`_show_progress`). Für die Wegsuche lässt
  `blocked_columns(häuser, volk)` die eigenen Durchgänge offen; ohne Volk sind sie zu, so bleibt dort keiner stehen (`_make_room`). Die Flügel (`tick_gate`)
  sind nur fürs Auge und stehen nicht im Spielstand. Stehen sie offen, geht auch ein Schuss oder Zielstrahl hindurch (`get_aim_parts`). Im Bau-Modus rutscht
  es an den Fuß der Mauer, auf die man zeigt (`BuildMode.wall_foot`), dreht sich dabei richtig herum (`turn_into_wall`) und bleibt rot, wo niemand
  hindurchkäme (`leads_through`).
- **Karte am Tor:** `Pathfinder` untersucht je Suche höchstens 300 Felder, um eine Ringmauer herum braucht man tausende. Findet ein Weg nicht ans Ziel, fragt
  `_plan_path` deshalb das nächste eigene Tor (`gate_between`, `way`). Das rechnet einmal alle Wege seiner Gegend aus (`Pathfinder.map_around`, höchstens
  15000 Felder, `MAP_STEP` je Bild und nur ein Tor je Bild), und alle Leute benutzen diese Karte. Neu gerechnet wird, wenn auf einem Weg daraus etwas steht oder
  wenn sie keinen Weg kennt und älter als 30 Sekunden ist. Kommt man laufend nicht ans Ziel (steiler Hang, frisch gegraben), führt sie zur nächsten Stelle
  daneben, dort sucht oder gräbt er weiter. Wer auf die Karte wartet (`_map_grows`), geht schon los, und wer ein Tor in der Nähe hat, gräbt erst, wenn er am
  Ende seines Wegs noch einmal gefragt hat (`_asks_gate`). Steckt er in einem Loch, das nicht auf der Karte ist
  (selbst gegraben), gräbt er sich zuerst dorthin heraus, wo keine Mauer steht (`_spared_columns`).
- **Anführer:** `village.leader` ist beim Spieler die Figur, beim Gegner eine Einheit (`"leader": true` in `data/units.json`). Er steht nicht in
  `village.units` und braucht keinen Platz im Dorf. Wer alle Einheiten samt Anführer braucht, nimmt `village.people()` oder `all_units()`.
  Beim Gegner entscheidet `AiVillage` über ihn: wann er wiederkommt, wen er angreift, wann er ganz verschwindet (kein Lager mehr oder Sieg).
- **Mindestweite:** `"min_range"` in `data/units.json` (Raketenschütze: 6) und bei Türmen in `data/buildings.json` (Geschützturm: 5, ab seiner Mitte). Wer
  näher ist, wird nicht beschossen: `_look_out` in `unit.gd` und `Building.tick_tower` nehmen den nächsten weiter weg, sonst wartet der Schütze. Für
  `Building.covers` zählt sie nicht, sonst liefen die Angreifer dicht am Turm hin und her. Ein Gebäude ist nie zu nah (`Combat.nearest`, letzter Wert). `"building_factor"` sagt, wie viel
  vom Schaden an Gebäuden ankommt; bei Geschossen, die platzen, steht es unter `"explosion"`.
- **Wer beschossen wird, wehrt sich:** Wer bereitsteht, folgt oder vorrückt (`_is_on_guard`), geht auf den los, der ihn trifft, auch wenn der
  weiter weg steht, als er sieht. Alle, die bei ihm bereitstehen, gehen mit (`_call_for_help`). Sonst fiele ein Trupp, ohne sich zu rühren:
  MG und Rakete schießen 16 und 20 Blöcke weit, die meisten sehen 12. Für die Angreifer des Gegners entscheidet `AiVillage`.
  Wer auf ein Haus einschlägt (auch als Angreifer) oder baut, wehrt sich nur gegen den, der ihn selbst trifft und den er sieht, und macht danach
  dort weiter (`_siege`, `_site`). Türme zählen nicht: Die nimmt sich `AiVillage` vor.
- **Satz zur Einheit:** `"description"` in `data/units.json`, zu sehen beim Zeigen auf die Kachel. Er muss in eine Zeile passen (`test_training`) und
  nennt nur Einheiten, die es gibt.
- **Werfer:** Ist die Waffe in der Hand dasselbe Modell wie das Geschoss, wirft die Einheit (`_throws` in `unit.gd`). Sie trifft auch
  durch Wände, und für ihre Reichweite zählt nur die Entfernung am Boden, nicht die Höhe (`_distance_to_foe`). Bogen und Gewehr brauchen freie
  Bahn; dabei zählen nur Blöcke, keine Gebäude.

## Sprachen
Der deutsche Satz im Code und in `data/` ist der Schlüssel, seine englische Fassung steht in `assets/texte/en.po` (Format gettext, eine
Textdatei). Was dort leer ist oder fehlt, erscheint auf Deutsch.
- **Ein neuer Text:** auf Deutsch hinschreiben, `python3 tools/texte.py` trägt ihn in `en.po` ein, dort `msgstr` ausfüllen, `python3 tools/texte.py --fertig` prüft.
  Label, Knopf, Hinweis und Platzhalter eines Eingabefelds übersetzt Godot beim Anzeigen selbst, alles aus `data/` `GameData.load_json`. `.text` liefert weiter
  den deutschen Schlüssel, `atr(text)` das, was dasteht. Namen, Zahlen und Texte, die niemand übersetzen soll: `auto_translate_mode` abschalten.
- **Zusammengesetztes** (`%`, `+`, `format`, `replace`) übersetzt niemand von selbst: `GameData.say("Stufe %d") % level`, also vor dem Einsetzen, nie `tr` (das geht in
  statischen Funktionen nicht). Auch um einzelne kleine Wörter gehört `say`, sonst hält das Werkzeug sie für eine Kennung. Ganze Sätze mit Platzhaltern, keine
  aneinandergeklebten Stücke: Auf Englisch stehen die Wörter anders. Was fehlt, meldet `tests/test_language.gd`.
- **Ein Wort, zwei Bedeutungen:** `GameData.say("Punkt", "Zusatz")` gibt ihm einen eigenen Eintrag (`msgctxt`). `data/controls.json` hat für alles den Zusatz „controls“,
  denn „Ende“ und „Punkt“ sind dort Tasten, und für jedes `"short"` den Zusatz „Kurzname“: „Home“ passt nicht ins kleine Kästchen. Heißen Einzahl und Mehrzahl in
  `"counted"` gleich, bekommt die zweite den Zusatz „Mehrzahl“. Was ein Wort meint, das allein nicht zu verstehen ist, steht in `HINTS` in `tools/texte.py` und damit
  in `en.po` über dem Eintrag.
- **Ein neues Feld mit Text in `data/`** kommt in `FIELDS` in `tools/texte.py`. Kein Text darf wie eine Kennung heißen, `load_json` übersetzte sie mit.
- **Zweimal übersetzen schadet:** Was schon englisch ist, schlägt Godot beim Anzeigen noch einmal nach. Darum darf kein englischer Text zugleich ein deutscher Schlüssel
  sein, der anders übersetzt wird. Das prüft `texte.py`, dazu Platzhalter, Leerzeichen am Rand, gerade Anführungszeichen, Namen aus anderen Spielen und die Länge der Tasten.
- **Zahlen und Tage** nur über `GameData.decimal` und `GameData.dated`. Im Spielstand steht der Tag immer wie auf Deutsch.
- **Mehrzahl** gibt es nur als „1“ oder „viele“. Das reicht für Deutsch und Englisch. Polnisch oder Russisch haben drei Formen: Dafür müsste jede Stelle mit `== 1` auf
  `tr_n` umgebaut werden.
- **Deutsch bleiben** Bericht (`Program.note`, `print`, `push_error`), Fenstertitel, Schriftzug und der Tag im Spielstand.
- **Welche Sprache gilt:** die gewählte (`"language"` in `user://options.cfg`), sonst die des PCs: Deutsch bleibt Deutsch, alles andere wird Englisch
  (`Options.language_of`). Mit dem Editor-Programm, also in Tests, Werkzeugen und in der Testfassung, ist es ohne Wahl immer Deutsch (`locale/test.editor` in
  `project.godot`). `--language en` geht dem vor. Umstellen lässt es sich nur im Startbildschirm, denn eine Partie liest ihre Daten einmal beim Start. Was Texte in
  `static var` behält, muss `Options._apply("language")` oder `MainMenu._read_data` neu lesen.
- **Eine dritte Sprache** braucht eine Tabelle neben `en.po` (Pfad in `project.godot` und in `tools/texte.py`), ihr Kürzel in `Options.CHOICES` und `language_of`, einen Knopf in
  `settings_window.gd`, eine Datei in `MainMenu.LICENSES`, und die Tests brauchen sie in ihrer Liste. Die Schriften haben nur die Buchstaben von Westeuropa.
- **Ansehen:** `PROBE=1 tools/schauen.sh probe tools/schau/sprache.gd 900` zeigt jedes Fenster mit der Probe-Übersetzung `[Ĥéłłô]`: Ohne Klammern geht ein Text am Übersetzen
  vorbei, ohne die rechte ist er abgeschnitten.

## Werkzeuge
Arbeitsdateien liegen außerhalb des Projekts in `$AOB_ARBEIT` (Vorgabe `/tmp/aob`).

| Befehl | Wofür |
|---|---|
| `tools/einrichten.sh [bau]` | holt Godot, mit `bau` auch die Bau-Vorlagen |
| `tools/test.sh data research` | einzelne Testreihen, wenige Sekunden |
| `tools/pruefen.sh` | alles: einlesen, alle Tests, Spielstart. Letzte Zeile GRÜN oder ROT |
| `tools/schauen.sh <name> <treiber.gd>` | das Spiel mit einem kleinen Treiber starten und Bilder machen (Vorlage `tools/schau/beispiel.gd`), mit `FASSUNG=probe` davor wie in der Probefassung. Höchstens drei Läufe mit Bild gleichzeitig, weitere warten von selbst: Jeder braucht zwei Gigabyte |
| `ORTE="wiese,-144,-160,120,-8" tools/schauen.sh <name> tools/schau/land.gd 900` | Landschaft ohne Spiel: Stellen (x, z, Blick, Neigung, Höhe) einer Welt (`ZAHL`) zu mehreren Zeiten (`ZEITEN="0.35 0.67 0.86"`), aus Augenhöhe oder wie in der Karte |
| `tools/schauen.sh <name> tools/schau/bloecke.gd` | acht feste Blicke auf die Block-Bilder (Landschaft, nah, Musterwand, Grube, Wald, Karte, Flächen, Dorf), einzelne mit `BLICKE="2 3"` |
| `EXTRA="--language en" tools/schauen.sh <name> tools/schau/sprache.gd 900` | jede Seite und jedes Fenster einmal auf Englisch, mit `PROBE=1` in der Probe-Übersetzung. Nennt, was ohne Übersetzung dasteht („OHNE KLAMMERN“) und was über seinen Knopf oder sein Fenster ragt („ZU LANG“). Einzelne Bilder mit `BLICKE="13 18"` |
| `python3 tools/texte.py [--pruefen\|--fertig\|--liste\|--mehrfach\|--json\|--teile <ordner>\|--einsetzen <dateien>]` | alle Texte des Spiels und `assets/texte/en.po`: auffrischen, prüfen, lesbar ausgeben, für vier Übersetzer teilen und wieder zusammensetzen. Zwei Sekunden, ohne Godot |
| `python3 tools/malen/bloecke.py [namen]` | Block-Bilder malen, dazu die Würfel fürs Inventar. Jedes Mal dasselbe Ergebnis. Stil und Zielwerte stehen in `tools/malen/STIL.md` |
| `python3 tools/malen/{rohstoffe,werkzeug,ausruestung,faehigkeiten,verzauberungen}.py [namen]` | Bilder der Gegenstände, Fähigkeiten und Verzauberungen: als Körper gerechnet und beleuchtet, rund eine Minute je Bild. Stil in `tools/malen/STIL_BILDER.md`, Übersicht danach in `/tmp/aob/malen/` |
| `python3 tools/malen/figuren.py [namen]` | Einheiten, Klassen, Waffen und Werkzeug malen: Modell und Bild, zwei bis vier Minuten je Figur, `--probe` in einer Minute nur zum Ansehen. Mit `--feinde` nur die Köpfe der Einheiten noch einmal, mit grimmigem Gesicht, nach `assets/units/foes/` und ohne Kriegsbemalung nach `foes/falcon/` (nach jeder Änderung an einem Kopf neu starten). Werkbank dazu: `huellen.py`, Stil in `tools/malen/STIL.md` |
| `python3 tools/malen/voelker.py [boar falcon charcoal]` | was die Leute der drei Gegner-Völker am Körper tragen, nach `assets/units/nations/`: je Volk ein Bild und zwei bis vier Modelle, rund sechs Minuten je Volk, `--probe` in einer Minute nur zum Ansehen. Stil in `tools/malen/STIL.md`, „Völker“ |
| `python3 tools/malen/voelkerhaeuser.py [boar_hut boar …]` | Aufsteckteile ihrer Häuser nach `assets/buildings/nations/` (je Teil eine Viertelminute) und ihre Fahnenzeichen nach `assets/icons/nations/` (je ein bis zwei Minuten). Nach jeder Änderung an `hausblatt.py`, `haeuser.py` oder `"cloth"` in `data/ai.json` neu starten |
| `python3 tools/malen/eigener_arm.py [namen]` | den rechten Arm der sechs Spielerfiguren noch einmal für die Ich-Sicht malen, viermal so dicht: Modell und Bild nach `assets/units/arms/`, rund anderthalb Minuten je Arm |
| `python3 tools/malen/{risse,hieb}.py` | wie ein Block aufbricht (Risse, Kerbe, Krümel) und der helle Bogen an der Klinge, nach `assets/effects/`, wenige Sekunden |
| `python3 tools/malen/himmel.py` | Wolken und Mond malen, wenige Sekunden. Das Wolkenbild trägt Umriss und Neigung statt Farben, das Licht rechnet `sky.gdshader`. Stil in `tools/malen/STIL.md` |
| `python3 tools/malen/pflanzen.py` | Pflanzen, Büsche, Findlinge und die Blattballen der Kronen: ihre Modelle und ihr gemeinsames Bild `plants.png`, eine halbe Minute. Prüft dabei Größe und Zahl der Dreiecke. Stil in `tools/malen/STIL.md`, „Pflanzen“ |
| `python3 tools/malen/{fackel,laterne}.py` | Modell der Fackel und der Laterne, je eine Sekunde. Sie nutzen Bauteile und Bild der Häuser: nach jeder Änderung an `hausblatt.py` neu starten, sonst sitzen Holz, Stein und Eisen falsch |
| `tools/schauen.sh <name> tools/schau/figuren.gd 400` | alle Einheiten (blau und rot) und Klassen in acht festen Blicken, dazu gemessen, wie viel dunkler sie im Schatten sind. Einzelne Blicke mit `BLICKE="1 7"`, einzelne Figuren groß mit `ATELIER="clubman mage*"` |
| `tools/schauen.sh <name> tools/schau/voelker.gd 1500` | die drei Gegner-Völker nebeneinander: Leute und Dorf nah und aus der Karte, bei Tag und Nacht, dasselbe als schwarze Schattenbilder, Baustellen, Einsturz, ihr Zeichen in der Anzeige. Einzelnes mit `BLICKE="leute schatten"`, mit `OHNE=1` alles ohne ihre Teile |
| `tools/schauen.sh <name> tools/schau/hand.gd 1500` | die Hand der Ich-Sicht bei jeder Klasse und jeder Art von Gegenstand, im Gehen, Springen, Fallen und Schießen, neben demselben Block in der Welt bei Tag, bei Nacht und unter Tage, dazu Sprung und Fall von außen. Mit `EXTRA="--fixed-fps 60"`, einzelne Blicke mit `BLICKE="tafel sprung"`; `BLICKE=gross RES=1920x1080` zeigt alle sechs Ärmel in voller Größe |
| `tools/schauen.sh <name> tools/schau/wirkung.gd 900` | Treffer, Hieb, Besiegte, roter Bildrand, Niederlage, Zielecken, Abbau, Explosion und Geschosse als Bildfolgen mit festen Zeiten, dazu eine Schlacht bei Tag, bei Nacht und aus der Karte. Mit `EXTRA="--fixed-fps 60"`, einzelne mit `BLICKE="treffer tod"` |
| `tools/schauen.sh <name> tools/schau/tageszeit.gd 1500` | ein Dorf zu jeder Zeile aus `data/daylight.json`: aus der Figur, zu Sonne oder Mond und aus der Karte. Dazu gemessen: ausgefressen, zugelaufen und Spanne je Bild, Abstand zwischen den Zeiten, nachts auch, wie weit sich Leute und Angreifer vom Boden abheben. Einzelne Zeiten mit `ZEITEN="Morgen Abend Nacht"` |
| `tools/film/aufnehmen.sh <szene> [klein\|ohne]` | eine Szene aus `tools/film/dreh/` filmen, Full HD mit Ton. `klein` = schnelle Vorschau mit Bildtafel, `ohne` = nur auf Fehler prüfen. Jedes Bild wird einzeln gerechnet, der Film läuft trotzdem in normalem Tempo |
| `tools/film/schneiden.py <ziel.mp4>` | die aufgenommenen Szenen überblenden, Musik aus dem Spiel darunterlegen, Lautstärke angleichen. Reihenfolge und Musik stehen oben in der Datei |
| `python3 tools/verkauf/held.py`, dann `PATCH=$AOB_ARBEIT/verkauf/patch tools/schauen.sh titelbild tools/verkauf/titelbild.gd 900` | Titelbild der Verkaufsseite: den Helden nur fürs Bild feiner und mit festem Blick malen (rund sechs Minuten), dann vier Szenen stellen und in Ebenen aufnehmen, nach `$AOB_ARBEIT/verkauf/ebenen/`. Einzelne Szene mit `NUR=hoch`, zum Ausprobieren `KLEIN=0.5` |
| `python3 tools/verkauf/kapseln.py [name]` | daraus alle Bilder mit Schriftzug in den Größen des Ladens, rund zwei Minuten, nach `$AOB_ARBEIT/verkauf/kapseln/`, dazu `verkauf/tafeln/` zum Beurteilen. Der Name kommt aus `project.godot`, ein anderer als Angabe ist nur zum Ausprobieren (`verkauf/proben/`). Ändert sich der Name, genügt dieser eine Aufruf |
| `python3 tools/malen/oberflaeche.py [namen]` | Rahmen, Knöpfe, Felder und Zeichen der Fenster nach `assets/ui/` malen, alle zusammen in rund zwei Minuten. Feste Ränder je Bild in `TEILE`. Stil in `tools/malen/STIL.md`, „Bedienteile“ |
| `python3 tools/malen/werkbank.py [ordner/] [namen]` | Platte zum Herstellen, Regal im Lager, Nische der Figur, Bühne der Klassen, Runenplatte, Fassung, den Stein des Kristallschreins, Tafel und Brett der Ziele nach `assets/ui/` malen. Maße in `MASSE`, dieselben Zahlen stehen in `inventory_window.gd`, `enchant_window.gd` und `convert_window.gd` |
| `python3 tools/malen/aufnahme.py [buildings/hut units/leader …]` | Bilder der Gebäude, Einheiten und Klassen für die Fenster nach `assets/icons/`, aufgenommen aus ihren Modellen. Ohne Namen alle. Nach jedem neuen Modell laufen lassen, danach `--import` |
| `python3 tools/malen/karten.py [namen]` | Bilder der Spielmodi und Schwierigkeitsgrade nach `assets/icons/`: stellt die Szenen im laufenden Spiel (`karten.gd`), fotografiert und verkleinert sie, alle acht in rund zehn Minuten. Nach großen Änderungen an Blöcken, Häusern, Leuten oder Licht neu starten, danach `--import` |
| `python3 tools/malen/symbol.py [feuerstein\|turm\|banner]` | Programm-Symbol (`icon.png`, `icon.ico` mit sieben Größen) und Startbild nach `assets/icon/`, zwei bis fünf Minuten. Eingebaut ist `banner`, ein anderes Motiv ist ein Aufruf. `--tafeln <ordner>` zeigt alle drei in allen Größen, ohne etwas zu ändern. Stil in `tools/malen/STIL_BILDER.md` |
| `python3 tools/bau/welt/karten.py 1 2 3` | Landkarten der Welten 1, 2 und 3 ohne das Spiel, dieselbe Rechnung wie `LandGenerator`, nur ohne Fels am steilen Hang, ausgefranste Stufen und zugeschüttete Pfützen. Rot ist die erste Richtung des Gegners. Taugt sie nicht, wohnt er im Spiel woanders (`find_enemy`) |
| `python3 tools/malen/messen.py [namen]` | Kontrast, Wiederholung und Ränder der Block-Bilder in Zahlen |
| `python3 tools/malen/ansicht.py <ordner> <bild.png> [namen]` | Block-Bilder in Sekunden ansehen, ohne das Spiel zu starten |
| `tools/bauen.sh [verkauf] [probe] [commit]` | Windows-ZIP und Linux-Fassung aus dem letzten Commit; Datum und Kennung des Commits kommen in die Versionsnummer. Ohne `verkauf` wird es eine Testfassung (siehe „Berichte und Beenden“), mit `probe` die kostenlose Probefassung. Jeder Bau ersetzt den vorigen: Wer beide Fassungen braucht, nimmt die erste ZIP vorher heraus |
| `python3 tools/bau/pruefe_exe.py <spiel.exe> [projektordner]` | liest Name, Beschreibung, Version und alle Symbole aus einer gebauten Windows-Datei und vergleicht sie mit `project.godot` und `icon.ico`, prüft auch, ob die Spieldaten am Ende hängen. Letzte Zeile FERTIG oder FEHLER. `bauen.sh` ruft es auf, `exe_angaben.py` schreibt die Angaben vorher hinein |
| `<Spiel> … -- --leistung` | Leistungs-Probe (`scripts/world/benchmark.gd`, in der ZIP über `Leistung_testen.bat`): drei feste Szenen, zwei bis fünf Minuten, Ergebnis als Textdatei neben dem Spiel. Geprüft mit `tools/bau/bedienen_leistung.txt` |
| `tools/bedienen.sh <name> <schritte.txt>` | die gebaute Fassung mit Maus und Tasten bedienen (Schritte in `tools/bau/`), `STAND=<datei.sav>` legt vorher einen Spielstand auf Platz 1, für `bedienen_probe.txt` `tests/saves/probefassung.sav`. `ALTER_STAND=<datei.sav>` legt ihn in den Speicherordner nach dem früheren Namen, für `bedienen_umzug.txt`. `bedienen_absturz.txt` schießt das Spiel ab und prüft den Hinweis danach. `WINDOWS=1` davor nimmt die Windows-Datei aus demselben Bau |
| `tools/wine.sh [<programm.exe>] [schalter]` | startet ein Windows-Programm unter Linux, mit Wine (`apt-get install --no-install-recommends wine64`). Ohne `.exe` vorn läuft die Windows-Fassung der Engine: `GODOT_PATH=$PWD/tools/wine.sh tools/test.sh save options` prüft Testreihen unter „Windows“ (was dort rot bleiben darf: „Berichte und Beenden“) |
| `python3 tools/verkauf/alles.py` | sammelt alles für die Verkaufsseite (Texte, Spielbilder, Film, Schleifen, Bilder mit Schriftzug) in `$T/verkauf/<Name>_Verkaufsseite.zip`, mit eingesetztem Namen und `Vorschau.html` zum Anklicken, und prüft die Regeln des Ladens und die Zahlen in den Texten. Was wohin kommt, steht in `tools/verkauf/LADENSEITE.md` |

## Fallen
**Spielstände**
- Neue Blöcke in `data/blocks.json` immer ans Ende. `SaveGame.VERSION` bleibt 1: Neue Werte beim Laden mit `get(name, vorgabe)` lesen,
  Unbekanntes weglassen. Alte Stände liegen in `tests/saves/` und müssen laden.
- Das Zeitalter steht als Kennung im Stand (`age_id`), die Nummer daneben ist nur für Stände von früher: Bei ihnen zählt die feste Liste
  `Research.OLD_AGES`. So darf in `ages.json` ein Zeitalter dazwischenkommen und die Nummern dahinter weiterrücken, ohne dass jemand verrutscht.
  Die Nummer steht außerdem als `"age"` in `techs.json`, `buildings.json`, `units.json` und `blocks.json`, als `"advance"` in `ai.json` und in
  `HAEUSER` von `tools/messen/dorf.gd`: Alles dahinter rückt mit. Ziele zu Zeitaltern, die ein Stand schon hinter sich hat, hakt
  `Research.load_state` still ab.
- Lesen und schreiben nur über `SaveGame`. Je Platz: `slot_1.sav` (letzter Stand), `slot_1_previous.sav` (voriger), `slot_1_other_game.sav`
  (das vorige Spiel, von vor „Neues Spiel“ auf dem Platz), `slot_1_replaced_1.sav` … (heile Stände, für die kein Fach mehr frei war) und
  `slot_1_damaged_1.sav` … (beschädigte): Beide bleiben liegen. Dazu nur während des Schreibens `slot_1.sav.tmp` (der neue) und
  `slot_1_previous.sav.tmp` (der ersetzte). In der Datei stehen Kopfdaten, Stand und eine Prüfzahl (MD5 über beides). Stände von vor der Prüfzahl
  gelten als heil, wenn sie wieder gepackt genau dieselben Bytes ergeben; ein geänderter Wert fällt dort nicht immer auf.
- Eine Datei wird nur überschrieben, wenn ein anderer Stand sie überflüssig macht (`supersedes`: dasselbe Spiel, dieselbe `game_version` mit denselben
  Blöcken, derselbe Zweig, mindestens so weit gespielt) und der schon sicher auf der Platte liegt. Alles andere kommt vorher beiseite, deshalb immer `_move_over` statt
  `_move`, wenn am Ziel etwas liegen kann. Je Fassungswechsel und Spiel bleibt so der letzte Stand von davor liegen. Im Editor heißt jede Fassung
  gleich (`0.1 (Entwicklung)`), dort zählen nur die Blöcke.
- Eine ältere Fassung erkennt einen neueren Stand an den Kopfdaten (`problem`: mehr Blöcke, unbekannte Klasse, neuere Fassung der Welt) oder erst nach dem Laden: `World._missing`
  zählt Gebäude, Leute, Gegenstände und Fähigkeiten im Stand, die `data/` nicht kennt. Fehlt etwas, legt `keep_whole` den vollen Stand als voriges
  Spiel daneben, und die Partie wird ein neuer Zweig (`branch` in den Kopfdaten): Er ersetzt den vollen nie, auch wenn er weiter gespielt ist, und der
  Startbildschirm nennt ihn „unvollständig“, solange beide dastehen. Das stimmt nur, solange aus `data/` nichts entfernt wird. `test_old_saves`
  schlägt dann an, aber nur bei dem, was in den alten Ständen vorkommt (11 von 13 Gebäuden, 4 von 9 Einheiten). Alles andere Unbekannte (Forschung,
  Dorf-Vorrat, Verzauberungen) bleibt beim Laden und Speichern unverändert im Stand.
- Godot kann nicht erzwingen, dass etwas wirklich auf der Platte ist, und Windows löscht beim Umbenennen erst das Ziel. Deshalb die Reihenfolge in
  `SaveGame.store`: neuen schreiben und zurücklesen, bisherigen beiseite, neuer bekommt seinen Namen, erst dann wird der bisherige zum vorigen. Scheitert
  ein Umbenennen, kommt er zurück. Ein eigener Stand wird erst nach einer Minute zum vorigen (`settle_seconds`), einer aus einem zweiten Fenster sofort.
  `test_power_failure_at_every_step_of_saving` geht jeden Zwischenstand durch, `_recover` räumt danach auf.
- Zwei Spiele je Platz: Hat der ersetzte Stand eine andere Kennung (`game` in den Kopfdaten) als der neue, wird er nicht zum vorigen Stand, sondern zum
  vorigen Spiel (`_make_previous`). Weiterspielen ersetzt es nie; `take` tauscht die beiden. Stände von früher haben keine Kennung, `_load` nimmt dann
  eine aus dem Inhalt. Testdaten brauchen `game`, sonst zählt jeder Stand als eigenes Spiel.
- „Löschen“ (`clear`) benennt alle Dateien des Platzes in `slot_1_replaced_N.sav` um, auch die Zwischendateien: Sonst holte `_recover` eine zurück.
- Was gleich aus der Liste „Spielstände“ verschwindet, sagt `displaced` voraus (Warnung bei „Neues Spiel“, Rückfrage), bei „Vorigen Stand laden“ die orange
  Zeile in `MainMenu._add_card`. Ändert sich das Umräumen in `store`, `_make_previous` oder `take`, müssen beide mitziehen:
  `test_nothing_disappears_unannounced` geht alle Lagen durch.
- `World.save_game` sammelt alles im selben Bild ein. Das Gelände liegt schon bereit: `WorldAccess` packt jeden geänderten Abschnitt am Ende des Bildes
  (`saved_sections`). Aus dem Zwischenspeicher des Geländes (`VoxelStreamMemory`) dauerte es manchmal über eine Minute, weil Laden dort Vorrang hat.
  Eingesammelt und geschrieben (`store`) wird auf zwei Bilder verteilt, sonst ruckelt es. Was eine Sitzung schon
  als heil geprüft hat, packt sie nicht noch einmal aus (`_sound`: Größe und Uhrzeit der Datei). Tests, die eine Datei beschädigen, müssen `_sound` leeren.
- `SaveGame.read` und `remember` machen den Stand auf dem Platz zum eigenen: Er wird ohne Rückfrage überschrieben. Zum bloßen Ansehen `read_header` nehmen.
- Gebäude merken sich ihr Leben als Anteil (`health` und `max_health`). Ändert sich `health` in `data/buildings.json`, bleiben heile Gebäude heil.
  Stände von vor dieser Regel nennen kein `max_health`; dann gilt `worth` als altes volles Leben. Beim Lager also `worth` nicht ändern.
- Beim Laden zählt die Reihenfolge: erst Klasse, dann Inventar, dann Leben (sonst wird das Leben am falschen Höchstwert gekappt).

**Berichte und Beenden**
- Je Start ein Bericht in `user://berichte/` (Windows: `%APPDATA%\Godot\app_userdata\<Name des Spiels>\berichte`, mit festem Speicherordner
  `%APPDATA%\<Ordner>\berichte`): `bericht.log` ist der laufende,
  die älteren tragen Datum und Uhrzeit des nächsten Starts im Namen. `Program.note("…")` schreibt eine Zeile. Was `Hud.show_hint` zeigt, steht von selbst drin.
- Der Name des Spiels steht nur in `project.godot` (`config/name`, Test `program`). Im Spiel heißt er `Program.title()`, in Anleitung, Vorlage und Batch-Datei
  steht `@NAME@` oder `@DATEI@` (ohne Leerzeichen, so heißen Programm und ZIP), für den Speicherordner `@SPEICHER@`, und `tools/bauen.sh` setzt alles ein.
  Achtung: Auch der Speicherordner heißt wie das Spiel. Wer den Namen ändert, hält sich an den nächsten Abschnitt.
- Die Kennung in der Versionsnummer ist der Commit: `git show <Kennung>` zeigt ihn, `tools/bauen.sh <Kennung>` baut dieselbe Fassung noch einmal.
- **Zwei Fassungen:** Zum Ausprobieren gibt es immer die **Testfassung**. In ihr steckt das Editor-Programm, das jeden Skriptfehler prüft: Das Spiel
  läuft weiter, der Bericht nennt Datei, Zeile und Aufrufkette. Die **Verkaufsfassung** (`tools/bauen.sh verkauf`) ist kleiner und prüft nichts: Ein
  Fehler wird stumm übergangen oder beendet das Spiel, die Skriptzeile steht nirgends. Vor dem Verkauf muss deshalb mit ihr noch einmal alles bedient werden.
  Beide gibt es auch als Probefassung (`probe`, siehe „Aufbau“): Im Bericht steht das hinter der Version, auf dem Startbildschirm auch. Ordner und ZIP heißen
  `<Name>_Demo`, das Programm darin wie immer. In ihr stecken alle Dateien des vollen Spiels, nur der Schalter ist anders.
- **Angaben der Windows-Datei:** `tools/bau/exe_angaben.py` schreibt Name, Beschreibung, Version (`0.1.0.0`, daneben der ganze Text mit Datum und Commit) und
  die sieben Symbole in die fertige EXE, in beiden Fassungen. Es ersetzt nur den Abschnitt mit den Ressourcen, an Ort und Stelle: Länge und Aufbau der
  Datei bleiben, die Daten dahinter verrutschen nicht. Godots eigener Schalter (`application/modify_resources`) bleibt aus: Er lässt 24 x 24 weg und gibt
  dem Symbol einen leeren Namen, die Engine sucht es beim Start aber als `GODOT_ICON`. Firma und Urheber stehen nirgends, bis der Besitzer entscheidet.
  Wird die Datei später unterschrieben (Signatur), dann erst nach diesem Schritt.
- **Windows nachgebaut:** Mit Wine läuft die echte Windows-Datei auch unter Linux, mit Bild, Maus und Tasten: `tools/wine.sh`, `WINDOWS=1` vor
  `tools/bedienen.sh`. Am 02.01.2027 liefen so der Demo-Plan, die Leistungs-Probe samt Batch-Datei und alle 65 Testreihen. Rot werden dort nur Tests, die selbst
  ein Linux-Werkzeug aufrufen: drei in `language` (`python3`), `test_the_guide_names_the_folder_of_the_game` in `program` (`bash`) und je einer in `options`
  und `program`, der das Speichern mit einem Verweis nach `/proc` scheitern lässt. `save_world` braucht dort länger als die zwei Minuten von `tools/test.sh`.
  Ein echtes Windows ersetzt das nicht: Grafiktreiber, Ton, Vollbild, zweiter Bildschirm und Virenscanner sieht hier niemand.
- **Symbol und Startbild** liegen unverändert in den Spieldaten: Die Engine liest `icon.png`, `icon.ico` und `splash.png` selbst, bevor es Ressourcen gibt.
  Die beiden PNG stehen deshalb auf `importer="skip"`, sonst lägen sie doppelt darin. Die `.ico` kommt nur mit, weil sie im `include_filter` der Bau-Vorlage steht.
- **Anleitung:** In der ZIP liegen `LIESMICH.txt` (`tools/bau/anleitung.txt`) und `README_EN.txt` (`tools/bau/anleitung_en.txt`), gleich gegliedert,
  höchstens 430 Zeilen zu 80 Zeichen. Was neu ist, steht nur in der deutschen, dort nur in Abschnitt 2: Er wird mit jeder Fassung ersetzt, nicht verlängert.
  Preise, Zeiten und Namen sind aus `data/` abgeschrieben. Wer sie dort ändert, ändert beide Anleitungen. Zeilen mit `@PROBE@` davor kommen nur in die Probefassung.
- Das Zeichen `"\ufeff"` (BOM) am Anfang eines Textes im Code geht beim Bauen verloren, im Editor und in den Tests ist es da: Dafür `char(0xFEFF)` nehmen.
- Mehr als 300 Fehlermeldungen je Minute nimmt der Bericht nicht auf, nur noch Notizen (`Program.Brake`), sonst schriebe ein Fehler in jedem Bild etliche
  GB in der Stunde.
- Tritt beim Laden ein Skriptfehler auf (`Program.script_errors`), wird die Partie nie gespeichert: Es fehlt womöglich ein Teil, und das zweite Speichern
  verdrängte auch den vorigen Stand. In der Verkaufsfassung greift das nicht, sie meldet keine Skriptfehler.
- Beenden nur mit `Program.quit`, nie mit `get_tree().quit()`: Die Voxel-Engine arbeitet offene Aufgaben (`VoxelEngine.get_stats()["tasks"]`) sonst
  erst ab, wenn der Zeichner schon weg ist, und stürzt ab (mit 5064 offenen `main_thread`-Aufgaben nachgestellt).

**So bekommt das Spiel einen neuen Namen**
- Vier Zeilen in `project.godot` unter `[application]`, alle im selben Commit. Mit der ersten allein lägen neue Stände in einem dritten Ordner:

      config/name="<neuer Name>"
      config/use_custom_user_dir=true
      config/custom_user_dir_name="<fester Ordnername>"
      config/former_name="<alter Name>"

- Die drei unteren ändert danach niemand mehr, auch wenn das Spiel noch einmal anders heißt. Im festen Ordner (Windows: `%APPDATA%\<fester Ordnername>`, nur
  Buchstaben und Ziffern) liegt dann alles, was die Spieler haben. `former_name` sagt nur, wo die Stände von früher sind (`Program.former_dir`).
- **Von selbst** steht der neue Name auf Startbildschirm, Fenster, Programm, ZIP, im Bericht, in beiden Anleitungen und den Verkaufstexten. Beim ersten Start
  holt `Program.take_over` Spielstände, Einstellungen und Siege aus dem alten Ordner, nur als Kopie und nur einmal: Gibt es im neuen Ordner `saves`, ist es
  erledigt. Was nicht klappt, steht im Bericht und kommt beim nächsten Start. Solange etwas fehlt, liegt neben `saves` der Ordner `umzug`.
- **Von Hand** bleibt: `tools/pruefen.sh` (die Testreihe `program` nennt jede Datei in Spiel und Werkzeugen, in der der alte Name noch steht), bauen
  und mit `bedienen_umzug.txt` durchspielen, den Schriftzug im Startbildschirm ansehen, in beiden Anleitungen den Strich unter der Überschrift auf die neue Länge
  bringen und in der deutschen in Abschnitt 2 einen Satz zum neuen Namen schreiben, die Bilder mit Schriftzug für die Verkaufsseite neu machen.

**Zeit und Pause**
- Das Esc-Menü hält das Spiel an, es öffnet sich auch, sobald ein anderes Programm vorne ist. Wartezeiten mit `delta` zählen, nicht mit `create_timer` (läuft in der Pause weiter).

**Bewegung**
- Gerechnet wird 60-mal je Sekunde, gezeichnet so oft, wie der Bildschirm kann. Godot lässt nur Knoten dazwischen gleiten, bei denen
  `physics_interpolation_mode` an ist: Figur und Einheiten (in ihren Szenen). Für die Welt ist es aus, denn Geschosse, Effekte, Kartenkamera und die
  Bewegungen der Modelle laufen schon in jedem Bild (`_process`).
- Wer eine Figur oder Einheit versetzt, ruft danach `reset_physics_interpolation()` auf, sonst gleitet sie quer durchs Bild (Figur: `_put_at`).
  Eine neue Einheit braucht das nicht.
- Kopf und Kamera der Figur hängen nicht am Körper (`top_level`), `_place_head` stellt sie in jedem Bild hin: Der Ort gleitet, der Blick folgt
  der Maus sofort. Ein Test, der die Figur dreht und gleich danach zielt, ruft es selbst auf. Nach jedem Rechenschritt steht der Kopf genau
  über dem Körper: Dann messen die Federarme der Außensicht, wie weit die Kamera zurück darf, und Arm und Kamera gleiten mit. Sonst zittert
  das Bild, sobald etwas im Rücken ist.
- Jeder Blick durchs Fadenkreuz beginnt bei `BlockInteraction._sight_start`: aus den Augen an der Kamera, von hinten erst auf Höhe der Figur. Sonst trifft man Gras, Blöcke und Gegner,
  die zwischen der Kamera und dem eigenen Rücken stehen. Wer einen neuen Strahl braucht, nimmt denselben Anfang.
- Die gezeichnete Kamera misst man bei `RenderingServer.frame_pre_draw` mit `get_camera_transform()`, ohne `--disable-render-loop`. In
  `_process` ist der Wert veraltet und zeigt ein Zittern, das es nicht gibt.
- Einheiten drehen sich über `_heading` (0,2 Sekunden für eine halbe Drehung), nicht `rotation.y` direkt setzen.

**Große Dörfer**
- Ziel sind 200 Leute mit 45 Bildern je Sekunde. Darum rechnet, wer steht oder abbaut, nur jeden sechsten Schritt, und wer nicht im Bild ist, nur
  jeden zweiten (`REST_STEPS`, `UNSEEN_STEPS` in `unit.gd`), dann gleich für alle auf einmal. In den drei Dateien der Leute also nie Schritte zählen,
  immer `delta`. Nur wer kämpft, rechnet jeden Schritt, sonst treffen die Soldaten außerhalb des Bildes seltener.
- Kommt ein PC nicht mehr mit, holt das Spiel höchstens drei Schritte je Bild auf (`max_physics_steps_per_frame`): Unter 20 Bildern je Sekunde läuft es
  langsamer, statt sich mit immer mehr Schritten festzufahren.
- Arme und Beine bewegen sich nur groß im Bild in jedem Bild, sonst bis zu viermal seltener (`pauses` in `figure.gd`): Das war mit 140 Leuten der
  teuerste Teil. Die Bewegungen laufen deshalb nicht von selbst, `figure.gd` rückt sie mit `advance` weiter.
- `Research.stat` merkt sich die Summe je Wert, bis Zeitalter oder Forschungen sich ändern.
- Kurze Töne sind WAV: Eine OGG-Datei zu starten kostet jedes Mal 0,7 ms, eine WAV-Datei nichts Messbares. Ein Test achtet darauf.

**Neue Dateien**
- Nach einem neuen Bild, Ton, Modell oder Skript einmal einlesen (`tools/pruefen.sh` macht es). Die entstandenen `.import`- und `.uid`-Dateien gehören in den Commit.
- Ein gemerkter Knoten kann inzwischen gelöscht sein: vor jedem Aufruf `is_instance_valid`. Eine Methode aus unseren Skripten an einem gelöschten Objekt (auch in
  einer Variablen mit Typ) oder seine Übergabe an die Engine beendet sogar die Testfassung (Rückgabe 134). Datei und Zeile stehen dann im Bericht.
- Jede Skript-Fehlermeldung zählt als Absturz: Im Editor, in den Tests und in der Testfassung läuft das Spiel danach weiter. In der Verkaufsfassung beendet
  eine Engine-Funktion auf `null` das Spiel sofort (Rückgabe 139), eine Funktion aus unseren Skripten übergeht sie ohne Meldung (beides nachgestellt).
- JSON nur als Text ändern, damit Einrückung und Reihenfolge bleiben. Zahlen aus JSON sind in Godot immer Kommazahlen: `int(...)` nicht vergessen.
- `export_presets.cfg` ist absichtlich nicht im Git. Die Vorlage heißt `tools/bau/export_vorlage.cfg`.

**Bilder**
- Der PC des Spielers zeichnet mit Forward+. Hier läuft das nur mit dem Vulkan-Treiber in Software (`tools/umgebung.sh` stellt ihn ein). Ohne ihn
  weicht Godot auf OpenGL aus: heller, bunter, falsch. `schauen.sh` warnt dann.
- Ob es flüssig läuft, lässt sich ohne Grafikkarte nicht sagen, nur ob etwas mehr Rechenzeit braucht als vorher.
- Himmel im Dunst verschwinden lassen: `fog_sky_affect = 1` (so macht es die Karte). Eine Hintergrundfarbe (`BG_COLOR`) passt nie zum Dunst,
  weil Godot sie bei eingeschaltetem Dunst zweimal umrechnet: Sie wird deutlich dunkler.
- `fog_aerial_perspective` hilft nicht gegen Hügel, die vor dem Himmel stehen: Es nimmt ein unscharfes Bild des ganzen Himmels, sie bleiben als hellere Umrisse stehen.
- `source_color` wirkt bei globalen Shader-Werten nicht. Farben also schon umgerechnet hineingeben: `color.srgb_to_linear()`.
- Umgebungslicht ist eine feste Farbe, nicht der Himmel: Sonst ist Stein im Schatten hellblau. Was nur ohne Sonne dunkler sein soll, gehört im Shader in
  `AO` (so die festen Seitenhelligkeiten der Blöcke, `side_light` in `assets/blocks/patches.gdshaderinc`; beim Laub gehen sie über 1, denn dort scheint der Himmel durch, und an zwei Seiten jedes Stamms, sonst sieht man im Schatten der Krone seine Kante nicht). Das trifft allein das Umgebungslicht, Sonne und Lampen zeichnen ihre Kanten selbst.
- Block-Bilder: 256 breit, Fassungen untereinander, dazu `<name>_n.png` als Relief (rot und grün Neigung, blau Rauheit). Jedes Bild hat eine gerade Zahl
  von Fassungen oder genau eine, zusammen höchstens 256 (`variants[256]` in `assets/blocks/blocks.gdshader`), belegt sind 157.
  `water.png` und `glass.png` zählen nicht mit: Sie sind durchsichtig,
  haben kein Relief und gehören zu eigenen Shadern (`tools/malen/STIL.md`, „Wasser“ und „Glas“).
  Gegenstände zeigen Blöcke als kleinen Würfel aus `assets/items/`, nie das Block-Bild selbst.
- Ein Baublock hat `"made": true` in `data/blocks.json`: Er wächst nirgends, darum lassen ihn Sammler auch im Boden stehen (`WorldAccess.is_built`).
  Was die Figur aus Erde, Stein oder Stämmen setzt (`WorldAccess.place`), steht in `by_hand`, bis der Block verschwindet, auch im Spielstand.
- Ein Block mit `"material"` in `data/blocks.json` bekommt diesen Shader aus `assets/blocks/` statt des gemeinsamen, `"height"` macht ihn niedriger. Glas
  (`glass.gdshader`) zeigt auf jeder Seite sein ganzes Bild und spiegelt schräg den Himmel.
  Wasser (`water.gdshader`): Der Grund scheint durch, je flacher der Blick, desto mehr Himmel spiegelt sich. Von oben und ab rund zehn Blöcken (`above`) zählt
  die Tiefe achtfach, sonst sähe der See in der Karte aus wie nasser Boden. Der See ist überall gleich tief gebaut, am Ufer tut der Shader nur so, als wäre er
  flach, und legt dort den Schaumsaum hin (`shore`, aus `LandPicture`). Die Farbe des Himmels setzt `Daylight` als `sky_top` und
  `sky_horizon` für alle Shader. Was hinter Durchsichtigem gezeichnet bleibt, regelt `transparency_index`: 0 fest, 1 Laub, 2 Wasser (`CLEAR` in
  `block_library.gd`), 3 Glas, 4 Pflanzen. Gezeichnet wird erst das Wasser, dann das Glas (`render_priority`), beide werfen keinen Schatten. Glas im
  gewachsenen Boden zählt für `SkyMap` als offen, darunter ist es also hell. Eine Scheibe steht nicht in der Tiefe des Bildes: Risse zeigt sie beim Abbauen
  deshalb nicht, nur Splitter.
- **Gras, Blumen, Steinchen:** ein Block mit `"mesh"` (Modell aus `assets/blocks/`) und `"solid": false`. Anders als die Fackel zeichnet ihn das Gelände selbst, alle mit
  einem Bild (`plants.png`) und `plants.gdshader`: Der dreht jede Pflanze zufällig um die Mitte ihrer Zelle und wiegt sie im Wind, darum bleiben die Modelle in einem Kreis mit
  Radius 0,44 und unter 0,95. Zwischen 48 und 60 Blöcken schrumpft sie weg, in der Karte fehlt sie (`#ifdef MAP`, siehe zwei Punkte weiter). Der Shader gibt sich als durchsichtig aus
  (`ALPHA = 1.0`, `render_priority` −1): Dann wirft sie keinen Schatten, und Godot zeichnet sie einmal statt mit Tiefe und Schatten bis zu sechsmal. Fürs Gehen,
  Schießen und Klicken in der Karte ist sie Luft wie die Fackel. `WorldAccess.is_flora` fragt danach: Was man auf sie setzt oder baut, ersetzt sie, und `remove` nimmt die Pflanze
  auf dem Block mit. `"plant"` heißt dagegen Baum. Wo was wächst, steht in `data/world.json` bei jeder Landschaft unter `"plants"`: [Anteil der 8×8-Beete, Chance je Säule darin].
  Was oben steht, sucht sich zuerst einen Platz, darum stehen Büsche und Findlinge vor dem Gras.
- **Laub** (`"twigs"` in `data/blocks.json`): Der Block ist ein Netz aus seinem Würfel und einem Blattballen vor jeder Seite (`_leafy` in `block_library.gd`). Ein Ballen liegt genau in der Ebene seiner
  Seite, darum lässt das Gelände ihn mit ihr weg, sobald dort ein Block steht, und er kostet nur am Rand der Krone etwas. Gezeichnet wird er mit `plants.gdshader`: Daran, dass sein Bild um 4 verschoben ist
  (8 = Schnee, bleibt aufrecht), erkennt der ihn, dreht, hebt und kippt ihn und zieht ihn zwischen 72 und 88 Blöcken in den Würfel zurück, in der Karte nie. Schatten wirft nur der Würfel.
  `"twigs"` bei `"graphics"` in `data/settings.json` schaltet die Ballen ab (auf „Niedrig“): Im dichten Wald kosten sie ein Fünftel der Rechenzeit je Bild, gemessen ohne Grafikkarte.
  Damit eine Krone rund aussieht und nicht wie ein Schachbrett aus hellen und dunklen Blöcken, sucht ihr Laub einen Block weiter draußen nach Schatten (`LEAF_LIGHT`, `LIGHT_VERTEX`)
  und hat oben mehr Umgebungslicht als unten (`crown_light` nach der Höhe über dem Boden aus `land_map`), beides in `assets/blocks/patches.gdshaderinc`.
- In der Karte fehlt jeder Baum, der ein Gebäude verdeckt, samt seinem Schatten: `map_view.gd` malt Boden- und Dachhöhe jedes Gebäudes und die Bäume
  rundum in zwei Bilder (`roof_image` und `tree_image` in `block_library.gd`), und eine zweite Fassung der Shader für Blöcke und Blattballen (`#ifdef MAP`,
  `map.gdshaderinc`) sieht nach, ob hinter dem Baum eines steht. Entschieden wird je Baum und nicht je Bildpunkt, sonst bleiben Fetzen und Stummel stehen. Das geht, weil jeder Baum der
  Welt in seinem eigenen 8×8-Feld steht; selbst gesetzte Stämme und Blätter bleiben sichtbar. Zwei Fassungen, damit die Figur dafür nichts bezahlt.
  Nachts bekommt ein Baum dort sein Mondlicht ohne Rücksicht auf Schatten und Neigung (`tree_light`, `light()`): oben voll, an den Seiten gut die Hälfte. Im eigenen Schatten wäre er schwarz.
  Was ein Baum ist, sagt `"plant"` in `data/blocks.json`; ein Klick geht durch alle diese Blöcke hindurch (`through_trees` bei `raycast`).
- Bilder der Gegenstände und Fähigkeiten: 256 breit, gezeigt mit 20 bis 80 Punkten. Darum brauchen neue Bilder in ihrer `.import`-Datei
  `mipmaps/generate=true`, sonst flimmern feine Linien (Test `data`, auch für `assets/ui/`). Für Bilder auf Modellen gilt dasselbe (Test `models`): Godot liest neue ohne ein.
- `Models.open` hebt von jeder Oberfläche eine auf, wie sie aus der Datei kam (`_as_loaded`). Sonst vergisst Godot ihren Shader, sobald sie geändert
  ist, und übersetzt ihn für das nächste Modell neu: Das erste Haus jeder Art hielt das Spiel an (hier 1,2 bis 4 Sekunden, mit der Kopie 0,2).
  Für die Ringe der Fähigkeiten hält `AbilityRing._look` das eine Material. Ein Material legt seinen Shader erst an, wenn man `get_rid()` holt oder es gezeichnet
  wird: Eine Vorlage, die selbst nie im Bild ist, hält ihn sonst nicht fest.
- Modelle nur mit `Models.open` laden: Es zeichnet jede Fläche nur von vorn. Die Dateien von Kenney verlangen „von beiden Seiten“, dann flimmern bei
  dünnen Teilen Außen- und Innenfarbe durcheinander. Meldet `tests/test_models.gd` zwei Farben genau aufeinander (zwei Teile eines Gebäudes oder
  ein Teil auf dem Boden), ein Teil in `data/buildings.json` mit `"at"` um 0.02 verschieben.
- **Teile eines Volks:** Bei Leuten hängt `Figure._put_on` das Netz an das Gelenk, nach dem es im Modell heißt (`torso`, `head`), dann macht es Bewegung, Tod und Aufblitzen von selbst mit. Die Oberfläche teilen sich alle
  Teile eines Volks (`_skin`, je Bild und Farbe eine). Beim Haus ist es `Building._badge`, ein Kind des Modells: Gefärbt wird es mit, beim Einsturz versinkt es mit, auf der Baustelle ist es bis zum Schluss unsichtbar.
  Es zählt nicht zu Höhe und Trefferkasten (`_top`, `get_aim_aabb`), sonst träfe man Luft; nur der Lebensbalken steht darüber.
- Häuser: alle teilen ein Bild (`haeuser.png` mit Relief) und höchstens drei Materialien. `cloth` färbt `Models.dye` in der Volksfarbe, ein Stoff je Volk für alle Häuser.
  In der Eckenfarbe steckt der gemalte Schatten, im Alphawert die Höhe für die Baustelle (`site.gdshader`). `Models.show_site` tauscht dafür die Materialien aus, ein fertiges Haus kostet nichts extra.
- `"smoke"` in `data/buildings.json` setzt `scenes/buildings/smoke.tscn` an diese Stelle: sechs Ballen, ab 60 Blöcken Abstand aus. Ein Teil namens `wheel` dreht `tick_recipe`, also nur bei der Arbeit.
- Bewegliches am Haus ist ein eigener Knoten im Modell, sein Nullpunkt ist die Achse: Torflügel `leaf_left` und `leaf_right` (offen: `rotation_degrees.y` +95 und −95), Truhendeckel `lid` im Lager (offen: `rotation_degrees.x` −105),
  Rohr `barrel` im Geschützturm (dreht sich um die Mitte des Turms, siehe „Geschützturm“).
  Im Großen Portal ist `light` alles, was leuchtet: der Wirbel und die Kristalle, gezeichnet von `portal.gdshader`. Er erkennt den Wirbel daran, wo eine Ecke im Modell
  liegt: Wer das Modell ändert, sieht dort nach. `Models.show_site` blendet am Ende der Baustelle jeden Knoten wieder ein, darum ruft `Building` danach `Portal.refresh`.
  Ein eigener Shader am Haus braucht `set_meta("own", Material aus dem Modell)`, sonst weiß `show_site` nicht, wie er als Gerüst aussieht.
- `"light"` in `data/buildings.json` ist die Laterne oder das Feuer des Hauses: `at` wie bei `"smoke"`, dazu Farbe, Stärke und Reichweite in Blöcken. `Lights.create` (`lights.gd`) baut daraus ein Licht ohne
  Schatten, `world.gd` dreht es über `Building.shine` auf, sobald es Abend wird: Wie hell, steht als `"lamps"` je Tageszeit in `data/daylight.json`. Weiter weg als `"light_distance"` (`"graphics"` in `data/settings.json`, bei „Niedrig“ die Hälfte) ist jedes Licht aus. Auf der Bühne des Startbildschirms hängt `menu_stage.gd` dieselben Lichter auf.
- **Fensterscheiben** sind im Modell ein eigenes Material namens `window` (`STOFFE` in `tools/malen/zimmerei.py`): `Models` sagt es dem Shader, `house.gdshader` lässt sie nachts leuchten.
- **Fackel und Laterne:** ein Block mit `"model"` (aus `assets/blocks/`), `"solid": false` und `"light"`. Im Gelände ist er leer und hat nur einen Zielkasten so groß wie sein
  Modell, denn das Netz des Geländes wirft die gemalten Farben der Ecken weg. Modell und Licht stellt `Lights` auf und räumt sie ab, sobald `WorldAccess.changed`
  die Zelle meldet. Im Spielstand stehen sie als `"lights"`: Das Gelände lädt nur in der Nähe, ihr Licht sieht man weiter. Für `is_solid`, `is_ground` und `raycast` ist sie Luft,
  also für Wege, Pfeile und Klicks in der Karte. Nur wer abbaut oder setzt, trifft sie (`pointed_voxel` mit `torches`). Wer Boden wegnimmt oder wachsen lässt,
  fragt `WorldAccess.is_torch` (nur was ein `"model"` hat, Wasser ist auch nicht fest). Das Material `flame` bekommt in `Models` den Shader der Flamme. Am Tag bleibt unter freiem Himmel
  nur der Anteil `"day"` ihres Lichts (`Lights.shine`), sonst wird das Gras grell; gerechnet wird das nur, wenn es dunkel oder hell wird oder `SkyMap` sich ändert.
- **Oberfläche in Punkten:** Sie ist für 1280 × 720 gebaut und wächst mit dem Bildschirm (`[display]` in `project.godot`). Alle Maße im Code sind solche
  Punkte, nur echte Mausbewegungen (`screen_relative`) und nachgestellte Klicks in Tests sind Bildpunkte. Jedes Fenster passt in 1152 × 648 Punkte
  (`tests/test_screen.gd` öffnet alle), lange Listen rollen in einem `FittedScroll`. Bühnen für 3D-Bilder in Fenstern (`SubViewport`) wachsen nicht von
  selbst mit, sonst sind sie in 4K unscharf (`FigureView._fit`). `tools/schau/fenster.gd` fotografiert alles in fünf Größen.
- **Fenster** bauen kein eigenes Aussehen, sie nehmen Bauteile aus `scripts/ui/`:
  - `WindowFrame.open_in(self, "Titel", bild)` legt dunklen Grund, Mitte, Rahmen und Tuch an. Inhalt in `body`, Zahlen rechts im Tuch in `head`, Reiter links im Tuch mit `show_tabs(namen, wähle)` (mit `true` dahinter bleibt der Titel davor stehen) und
    `choose_tab`. Leerer Titel = kein Tuch. Er rückt von selbst neben den Kasten „Nächster Schritt“, solange er höchstens 882 breit ist. Das Tuch hängt nach dem Inhalt im Baum, damit Tab das Kreuz zuletzt erreicht:
    Wer im Fenster nach Texten sucht, sucht in `body`.
    - Fußzeile: `show_help("{interact} oder {release_mouse}: schließen")` zeigt links die Hilfe (`foot`, ein `KeyText`, der umbricht). Führt Esc auf eine andere Seite, steht mit einem zweiten Wert
      („Zurück“) links davor ein dunkler Knopf (`back`). Was weiterführt, kommt rechts in `actions`. Für eine Rückfrage gibt es `ask("Ja, löschen", "Nein, behalten")`: rot das Ja, ganz rechts und blau die sichere Antwort (`back`), links an ihr die Esc-Taste.
      Im Startbildschirm stehen dort auch Meldungen (`MainMenu._say`).
    - Schließen: Kreuz und „Zurück“ schicken die Eingabe `release_mouse`. Ein Fenster muss nur auf sie hören, dann stimmt auch der Ton.
      Ist gerade ein Tipp offen (`tooltip_text`), nimmt Esc ihn mit (`WindowFrame._input`): Godot schlösse sonst erst nur ihn und gäbe die Taste nicht weiter. In Tests
      zeigt sich das nur mit einer echten Taste (`InputEventKey` mit `keycode`), ein `InputEventAction` geht daran vorbei.
    - Tastatur: Beim Öffnen ist nichts gewählt, sonst drückte die Leertaste (Springen) etwas. Die erste Pfeiltaste wählt `first` oder das erste Teil mit `FOCUS_ALL`, ein Mausklick nimmt die Wahl wieder weg. Im
      Startbildschirm bleibt sie (`keeps_choice`). Kacheln (`PictureButton`) machen erst mit, wenn das Fenster ihnen `FOCUS_ALL` gibt.
  - `SaveCard`: Karte eines Speicherplatzes (Liste, Löschen, Überschreiben). `add_save` legt eine Reihe je Spiel an und gibt den Platz für ihre Knöpfe zurück, der wichtigste kommt zuletzt und steht damit ganz rechts.
    „Löschen“ ist rot und hält Abstand (`WindowFrame.keep_apart`).
    Was sie über einen Stand sagt, zerlegt `SaveCard.facts`; `MainMenu.save_text` macht daraus eine Zeile. Das Zeitalter steht nur da, wenn die Kopfdaten es nennen (`"age"`), ein leerer Platz ist eine einzige Zeile (`EmptyCard`).
  - `FigureView.new(modell, waffe, tuchfarbe)`: eine Figur in Bewegung auf eigener Bühne, z. B. im Inventar. Größe über `custom_minimum_size`, `figure.hold("…")` wechselt, was sie hält.
    Mit dem Eintrag der Klasse als viertem Wert steht sie auf der gemalten Bühne der Klassenwahl, so wie `"stage"` in `data/classes.json` es sagt: `"light"` Farbe des Lichts von hinten, `"turn"` Drehung in Grad,
    `"right"` so viele Blöcke rückt sie mit ihrer Baumscheibe nach rechts, `"pose"` Drehung der Körperteile in Grad (Teile wie im Modell: `arm-right`, `leg-left` …), `"shows"` eine Fähigkeit aus dem Klassenbaum, die als Bild
    `assets/ui/stage_<kennung>.png` über der rechten Hand schwebt, `"aims"` hält die Waffe im Anschlag, `"nocks"` ein Geschoss in der linken Hand. `live(false)` macht daraus ein stehendes Bild.
    Figur und Kamera schweben auf ihrer Bühne in 1000 Blöcken Höhe (`ALOFT`): Auch dort liest `figure.gdshader` die Himmelskarte der Welt, und die hält alles unter der Wiese für unter der Erde.
  - Die Farben stehen in `WindowFrame` als Konstanten (`TEXT`, `QUIET`, `MISSING`, `DONE`, `GOLD`, Grund eines dunklen Felds `FIELD`), das gemeinsame Aussehen gibt `WindowFrame.look()`: Es macht aus dem 96er Bild den kleinen Knauf der Regler, für den gewählten einen helleren.
  - `CostRow`: ein Preis als Bilder mit Zahlen. `show_cost(preis, wie_viel_ist_da, punkte)`, was fehlt, ist orange. Auf einem hellen Brett braucht er dunkle Zahlen (`ink`). `show_stock(ids, have)` zeigt damit, wie viel man hat. `PictureButton`: Kachel mit Bild, Name und Preis oder Grund, stehend oder liegend. Sie braucht ihre Breite (`custom_minimum_size`), sonst verkleinert `CostRow.fit` die Bilder im Preis. `explain` meldet, sobald Maus oder Pfeiltasten darauf zeigen,
    `show_locked` macht sie dunkler mit Schloss, aber drückbar. `ActionCard`: große Karte mit Satz, Preis und hellem Knopf, für bis zu zwei Einheiten (`TrainWindow.FEW`) und jede Verzauberung. `show_facts` stellt Dauer und Bestand davor, wo beides sonst nirgends steht.
    Kacheln nur neu bauen, wenn andere da sein müssen (`BuildBoard.rebuild`, `TrainWindow._rebuild`): Ein Neubau mitten im Klick verschluckt ihn. Was fehlt, steht daneben immer auch in Worten.
  - `SharpBox` zeichnet die dreifach feinen Bilder aus `assets/ui/` als Neun-Felder-Rahmen, scharf bis 4K. Mit `ground` liegt unter seiner durchsichtigen Mitte ein zweites Bild, gekachelt statt gestreckt: die Bretterwand aller Fenster (`frame_ground`). Innenabstände stehen immer in `theme.tres`. Weitere Typen dort: `BigButton` (dazu `BigButton2` und `BigButton3`, dasselbe Brett mit anderen Kerben, `WindowFrame.mix_boards` verteilt sie auf eine Spalte), `ChoiceButton` (dunkles Holz, gewählt =
    blau), `TabButton` (auf dem Tuch), `CloseButton`, `TileButton`, `DoneTile`, `LockedTile` (flach, aber drückbar), `ChosenTile` (gewählt aus einer Reihe, siehe `PictureButton.show_chosen`), `DangerButton` (rot, zerstört etwas), `BlueButton` (die eine Hauptsache einer Seite), `QuietButton` (dunkles Holz, Nebensache), `KeyButton`, `Slot…` für Felder, `SaveCard` (Feld mit mehr Rand), `Ribbon` (Label als Fähnchen, „Empfohlen“, „Probefassung“), `TitleLabel`, `ColumnLabel`, `QuietLabel`, `HelpLabel` und `HudLabel` (mit Umriss, nur über dem 3D-Bild).
  - Knöpfe außerhalb eines Fensters (Bau-Brett) haben `FOCUS_NONE`, sonst drückt die Leertaste (Springen) sie. In den Fenstern wandert der goldene Rand (`focus` in `theme.tres`) mit den Pfeiltasten, ein gewählter Regler füllt sich golden. Der helle Rand des großen Knopfs gehört zu seinem Brett. Lange Texte rollen dort mit den Pfeiltasten (`MainMenu._unhandled_input`).
  - `ItemSlot`: ein Feld mit Bild und Zahl. `show_ghost(id, items)` zeigt den Gegenstand nur blass, ohne Zahl: So liegt ein angeklicktes Rezept im Raster. `choosable` macht es mit Maus und Pfeiltasten wählbar,
    `count_below` stellt die Zahl unter das Bild. Losgelassen meldet Godot die Maustaste dem Feld, auf dem gedrückt wurde: `InventoryWindow._drop` sucht das Feld darunter selbst.
  - **Herstellen** (`inventory_window.gd`): Die Platte ist ein Bild, die Felder darüber haben keinen Rahmen. Wo Mulden, Tuch und Tafel liegen, steht zweimal: in `MASSE` (`werkbank.py`) und in den Konstanten des Fensters.
    Die Reiter macht `"group"` in `recipes.json`, Reihenfolge = erstes Auftreten in der Datei, das Bild gibt das erste Rezept. Höchstens zwölf Rezepte je Reiter (Test `inventory_window`): Sechs stehen untereinander (`ROWS`), dann ist rechts Platz für große Zutaten, mehr stehen in zwei Spalten. Ein gesperrtes nennt dort die Forschung (`Research.missing_tech`) oder das Gebäude. Was geht, steht vorn;
    neu geordnet wird nur beim Öffnen und beim Wechsel des Reiters, sonst spränge die Kachel unter der Maus weg. Unterwegs ist es ein zweites Bild (`bench_small`): Stopfen in fünf Mulden, und auf der Tafel steht dazu, wo alle neun offen sind (`MORE`). Ergeben zwei Rezepte dasselbe (Glas), nennt jedes mit `"icon"` sein eigenes Bild, sonst gilt das des Gegenstands.
  - **Runentisch** (`enchant_window.gd`): Die Fassungen kommen aus `"enchant_slots"`, der Text auf den Stufen aus den `"effects"` der Verzauberung (`Enchanting.effect_text`), ihr Bild aus `"icon"`. Auf dem Stein steht, was das Stück jetzt kann und mit der nächsten Stufe kann
    (`Enchanting.value_text`, Name des Werts aus `"measure"`, `"percent"` = als Prozent): nur das Stück, ohne Forschung und Klasse. Den Preis zeigt die Karte (`ActionCard`) immer, der Grund steht kurz neben dem Namen (`Research.short_problem`, die Taste als `KeyText`). Eine passende Verzauberung bekommt die ganze
    Fläche, zwei teilen sie sich, ab der dritten rollt es. Ist für mehrere neue zu wenig Platz am Stück, steht zwischen ihren Zeilen das Schild „oder“ (`ResearchTree.or_sign`).
  - **Kristallschrein** (`convert_window.gd`): Auch der Stein mit den zwei Schalen ist ein Bild, in den Farben von Kristall und Mana. Ein anderes Gebäude, das etwas umwandelt (`"convert"`), braucht sein eigenes.
    Der zweite Knopf rechnet vor, was herauskommt (`Building.convert_times`); Zahlen und Pfeil liegen als Reihe auf ihm.
  - Das Lager ist ein Regal, je Art ein Fach (`StockWindow.kinds`), links ihr Name: Rohstoffe zuerst, dann die Gruppen der Rezepte wie die Reiter der Werkbank; eine eigene `"group"` in `items.json` geht vor.
    Mehr als `ABREAST` Sorten einer Art stehen auf einem zweiten Boden desselben Regals. Was ausgeht, bleibt blass stehen, bis es zugeht: Sonst nähme der nächste Klick die Sorte daneben.
  - **Forschung, Magie, Klasse** (`research_tree.gd`) und **Ziele** (`goals_window.gd`) sind Seiten eines Fensters, alle 1128 × 624, sonst sprängen die Reiter (`ResearchTree.tabs`)
    unter der Maus weg. Die Seite wechselt `Player._show_page`. `layout` stellt je Zeitalter (Klasse: Stufe) eine Spalte auf, Folgen direkt unter ihrer Voraussetzung, sonst in der Reihenfolge der Datei; nur in der ersten
    Spalte steht oben, was in der zweiten zuerst weitergeht (`_leads_to`), sonst kreuzten sich die Linien. Im Klassenbaum nennt jedes Feld seine Zeile selbst (`"row"` in `data/classes.json`, 0 = oben): Was folgt, steht auf der Höhe dessen, was es braucht (Test `research_tree`). Es passen fünf Spalten mit je sechs Forschungen und „Aufsteigen“ darüber. Linien (`lines`) gehen nur innerhalb
    einer Spalte und aus der Spalte davor, jede Voraussetzung in eigener Spur (`_lanes`); alles andere nennt die Zeile unten. Ihre Farbe gibt `way_color`: grün, hell oder dunkelbraun.
    Den Zustand einer Kachel setzt `PictureButton.set_state` (`READY` blau, `DONE` grün, `LOCKED` dunkler), den Rand geben `ReadyTile`, `DoneTile` und `OpenTile` (Klasse ohne freie Punkte). Nur diese vier Seiten benutzen im Theme
    außerdem `ColumnField` (Spalte), `RuneField` (Karte einer Verzauberung), `PointSign` (blaues Stofffähnchen „1 Punkt“, „bereit“), `GoalEdge` (goldener Beschlag über der Kachel, die unten „Als Nächstes“ heißt), `NeededRing` (goldener Ring um alles Nötige), `GoalPlace` (Platz auf dem Regal der Ziele), `CountBar` (goldene Rinne für den Fortschritt eines Ziels) und `GoalCard` (goldene Tafel darüber: Der Rahmen der Pfeiltasten läuft außen herum).
    „Aufsteigen“ ist ein `PictureButton` mit dem Aussehen `GoalBoard`: golden nur, solange der Klick etwas tut, sonst matt, und solange eine Forschung fehlt, steht statt des Preises da, welche zuerst (`_refresh_advance`). Die Zeile unten ist auf allen vier Seiten eine `ExplainRow`: `tell(bild, name, satz, was_gilt, farbe)`, immer gleich hoch.
    Eins von beiden (`"choice"`): Auf der Fuge zwischen den Kacheln sitzt das Schild „oder“ (`SignLabel`, seine Farbe gibt `self_modulate`). Der erste Klick fragt nur nach (`_asked`), auf der
    Kachel und in der Zeile unten. Ein Doppelklick zählt als einer, und zeigt die Maus woandershin, ist die Frage vergessen.
    Was eine Forschung freischaltet („Neu: …“), liest `news_of` aus `"requires_tech"` der Gebäude, Einheiten und Rezepte: In `"description"` steht nur, was sie sonst noch bewirkt.
    Wie groß die Kacheln einer Seite sind, steht in `TILES`: Die Klasse hat nur drei Spalten und darum große Bilder. Im Klassenbaum steht unter dem Namen `"brief"` (eine Zeile, höchstens
    36 Zeichen; jede Zahl darin muss auch in `"description"` stehen, das prüft `test_data`), bei Fähigkeiten dazu Taste und Energie.
    Bis zu vier Magie-Forschungen stehen nebeneinander, jede in ihrer eigenen Spalte (`ages_of(techs, true)`, ein Zeitalter hat dann mehrere) und um `ABOUT` höher: Darauf steht, was sie bringt, und klein die Runensteine, die
    damit eine Stufe bekommen. Ab der fünften ordnen sie sich wie die anderen Forschungen nach Zeitaltern. Darunter zeigt `_add_enchantments` jede Verzauberung mit ihren Stufen, direkt aus `enchantments.json`.
    Bild: `"icon"` in `techs.json`, `ages.json` und an jeder Verbesserung in `classes.json`; eine Fähigkeit bekommt es von selbst. Ohne `"icon"` zeigt eine Verbesserung das Bild ihrer Fähigkeit, das meldet `tests/test_data.gd`: Kein Bild steht zweimal in einem Baum. Nach dem
    Klick auf „Aufsteigen“ kommt das Signal `advanced`, später als `Research.changed`.
  - Ein Fenster misst höchstens 1128 × 624, mit Bild im Kopf 604 hoch (es ragt 22 hinaus). `→` haben die Schriften nicht, dafür gibt es `assets/ui/arrow.png` (Test `theme`).
- **Feier zum neuen Zeitalter:** `Hud.show_age(eintrag aus ages.json)` lässt `AgeBanner` oben in der Mitte aufrollen, `"news"` sind genau drei Zeilen mit
  Bild. `Player` ruft es nach `ResearchTree.advanced`, aber nur, wenn die Forschung noch offen ist: Endet das Spiel mit dem Aufstieg, steht da schon
  „Gewonnen!“. Es lässt Klicks durch, hinter einem Fenster ist es weg und steht so lange still. Kommt bis dahin noch ein Zeitalter, hängt dessen
  Banner gleich danach (`_ages`). „Stufe N erreicht!“ wartet auf das Signal `gone` des letzten, und was es berührt, ist ausgeblendet (bei Oberfläche 110 % die Dorf-Tafel).
- **Anzeige im Spiel:** `hud.gd` verteilt nur, gezeichnet wird in Teilen: `VillagePanel` (oben links), `Compass` (oben Mitte), `WarningCloth` (Tücher darunter,
  `new(bild, golden)`), `HeroBar` (unten: Bild, Balken, Gürtel, Fähigkeiten), `BuildBoard` (Karte), `HintBand` (Hinweise). Jedes bekommt seine Werte mit einem
  `show_…` oder `say` und rührt nur an, was sich geändert hat: Labels vergleichen selbst, wer selbst zeichnet, vergleicht vor `queue_redraw`.
  - **Tasten als Kappen:** `Controls.fill(text, true)` setzt statt „E“ ein Zeichen aus dem freien Bereich von Unicode, `KeyText` zeichnet daraus die Kappe. Maustasten
    haben ein Bild (`"pictures"` in `data/controls.json`). Ein Text, der im Spiel eine Taste nennt, geht darum an `HintBand.say`, `WarningCloth.say` oder `KeyText.say`,
    mit Platzhalter und ungefüllt. Wer den fertigen Satz braucht (Test, Vorleser), liest `.text`.
  - **Kompass:** Norden ist −z, Osten +x. `Hud._look_around` stellt die Zeichen zusammen (`{name, at, picture, …}`, das Wichtigste zuerst), `Compass` rechnet Lage, Pfeil und Entfernung. Neue
    Zeichen kommen dort dazu. Ganz hinten steht das eigene Hauptlager, ab `HOME` Blöcken Entfernung. Es steht nur da, was der Spieler schon weiß. In der Karte zählt die Blickrichtung der Karte, und zwar ab der Bildmitte.
- Soll ein Klick neben ein Fenster ankommen (Karte, Bau-Brett), braucht auch sein Wurzelknoten `MOUSE_FILTER_IGNORE`: Ab Werk schluckt er
  jeden Klick auf dem ganzen Bildschirm. Das Gebäude-Fenster (`train_window.gd`) macht es so, `map_view.gd` schließt es beim Klick daneben und bei allem, was in der Karte befiehlt (`COMMANDS`, Zahlen 1–9), und führt es gleich aus.
- **Ist ein Fenster offen, gehört ihm der Bildschirm** (`Hud._clear_behind_windows`, die einzige Stelle dafür): Alles aus `Hud._parts` ist weg, auch hinter
  Esc-Menü, Einstellungen und Rückfragen. Zwei Ausnahmen: Das Tuch „Angriff!“ hängt immer da, und der Kasten „Nächster Schritt“ bleibt neben den Fenstern, in denen man
  ihn ausführt (`GuideCard.stays_beside`), dort rückt das Fenster zur Seite. Ein neues Fenster muss dafür nichts tun, sein `WindowFrame` steht in der Gruppe `GROUP`. Ausgeblendet wird mit
  `visibility_layer`: So springt nichts, und wer sich mit `modulate` selbst ausblendet, merkt nichts davon.
- **Keine Nachricht geht verloren:** Bei `Hud.show_hint` entscheidet die Zeit. Ab 4 Sekunden (`NEWS_SECONDS`) ist es eine Nachricht: Sie steht sofort da und zugleich in `_waiting`,
  bis sie die halbe Zeit zu lesen war. Verdrängt etwas sie vorher, kommt sie danach noch einmal. Kürzer ist es die Antwort auf einen Klick, die kommt nicht wieder. Ist ein Fenster offen,
  wartet beides samt Ton, danach kommt eins nach dem anderen; „Stufe N erreicht!“ wartet auf `_cleared` und geht mit dem letzten freien Klassenpunkt, den es meldet (`_tells_point`). Was auf einen Klick in einem Fenster antwortet, das offen bleibt, gehört darum
  nicht in `show_hint`, sondern in dessen Fußzeile. In der Kartenansicht hängt die Zeile oben unter dem Kompass (`set_map_mode`), über dem Bau-Brett läge sie auf dem Dorf.
- Entfernung bis zu einem getroffenen Block: `VoxelRaycastResult.distance`. Der Abstand zu `position` misst bis zur Ecke des Blocks, bis zu 1,7 daneben:
  Ein Klick auf den Fuß einer Wand träfe dann den Boden davor.
- Das Spiel startet im Vollbild (`window/size/mode` in `project.godot`), die Werkzeuge starten es mit `--windowed`.
- Das Blickfeld ist einstellbar, vorgegeben sind 70 Grad von oben nach unten (`"fov"` in `data/settings.json`), auf einem Breitbild rund 102 von links nach rechts. Was der Spieler in der Hand hält, hängt an `HandLens` vor der Kamera: Es streckt sich so, dass die Hand bei jedem
  Blickfeld gleich aussieht. Neues in der Ich-Sicht gehört auch dorthin.
- Die Hand der Ich-Sicht ist der rechte Arm der eigenen Figur, eigens dicht gemalt (`assets/units/arms/<Modell>.glb`, `Figure.copy_hand`), die Haltung je Art steht als `GRIPS` in `player.gd`. Ein Schwert ruht dazu tiefer und weiter rechts (`SWORD_MOVE`, `SWORD_TURN`), sonst steht die Klinge vor dem Ziel. Eine neue
  Klasse hat ihre Hand von selbst: Gibt es für ihr Modell keinen eigenen Arm, nimmt das Spiel den der Figur. Beim Gehen, Springen und Landen bewegt sich nur `Sway`, nie die Kamera.
- Sprung, Fall und die Kampfhaltung zwischen zwei Schlägen (`"guard"`) sind Haltungen aus `Figure.POSES`, keine Bewegungen aus dem Modell. Ein neues Modell braucht dafür dieselben sechs Glieder.
- Wer im Gehen zuschlägt oder zaubert, dessen Beine gehen weiter, und nur der rechte Arm kommt von oben herunter (`Figure.swing`, bei der eigenen Figur zu jedem `Player.swing`).
- Kanten glättet SMAA (`"smooth"` bei `"graphics"` in `data/settings.json`): ein Filter über das fertige Bild der Welt, Schrift und Fenster bleiben
  unberührt. Kein MSAA in der Welt, es zeichnet helle Linien an Blockkanten (gemessen: rund 200 zu helle Bildpunkte je Bild, bei SMAA keiner).
- `PATCH=<ordner>` bei `schauen.sh` probiert andere Bilder oder Daten aus, ohne das Projekt zu ändern.

**Gelände laden**
- `max_view_distance` am Gelände deckelt alle Betrachter, auch das Auge der Karte. Es steht darum fest auf 512. Die Sichtweite ist nur
  `view_distance` am Betrachter der Figur, das geht auch im laufenden Spiel. Kartengrenze und Dunst der Karte richten sich danach.
- Der Generator rechnet auf mehreren Fäden zugleich: Was er sich merkt, braucht eine Sperre (`LandGenerator._lock`), und eingerichtet sein muss er,
  bevor das Gelände ihn bekommt.
- `is_area_meshed` heißt „fertig“, nicht „zu sehen“: Auch Abschnitte mit reiner Kollision rund um die Dörfer zählen.
- Einen Betrachter zu öffnen oder zu schließen kostet ein langes Bild (gemessen rund 30 ms). In kleinen Schritten wird es nicht besser: fast
  gleich lange Bilder, nur mehr davon.
- Betrachter gelten für jedes Gelände im Programm. Ein Test mit eigenem Gelände räumt beides mit `free()` weg, sonst laden sie das nächste mit.

**Töne**
- Lautstärken im Spiel messen (`tools/messen/ton.gd`), nicht an der Datei: Reichweite, Regler und Begrenzer verändern sie.
- `AudioStreamPlayer3D` nimmt jedem Ton ab Werk die Höhen, auch ganz nah, je leiser, desto mehr. `sounds.gd` schaltet das ab.
- `Sounds.at` und `Sounds.ui` nehmen den Namen als Text in derselben Zeile: Ein Test liest ihn dort und meldet, wenn es ihn nicht gibt. Steht der
  Name in den Daten (`"sound"`, `"lands"`, `"draw"`, `"strike"`), erst in eine Variable holen.
- Kurze Töne mischt `tools/klang/mischen.py` aus den Aufnahmen in `tools/vorrat/`, mit fester Lautheit je Datei. Im Spiel leiser oder lauter: `"volume"`.
- `"pitch"` streut die Tonhöhe zufällig nach oben und unten (1,06 = 6 %). Werte unter 1 tun nichts, Godot hebt sie auf 1. Tiefer wird ein Ton nur in
  der Datei (`speed` in `mischen.py`).
- Musik: `Sounds.battle(ort)` meldet einen Treffer (über `Combat.sound_battle`), alles Weitere macht `sounds.gd`. Was dauernd läuft, hängt unter dem
  Musik-Spieler `_music`: Die Kinder von `Sounds` selbst sind die kurzen Töne, und die werden gezählt (`"voices"`).
- Umgebung: Töne mit `"loop": true` in `data/sounds.json` laufen dauernd, `Sounds.surround(name, lauter)` blendet von einem zum nächsten. Welcher dran ist,
  entscheidet zweimal je Sekunde `World._surroundings`. Die Dateien rechnet `tools/klang/umgebung.py`, im Kreis, darum haben sie keine Naht.
  `portal_hum` läuft nahe an einem eingeschalteten Portal und schwillt bis zum Ende an (`Portal.swell`). `portal_start` geht in seine Teiltöne über.
- Neues Musikstück: Datei nach `assets/music/`, in `data/settings.json` mit seiner Lautstärke in Dezibel eintragen (ruhige Stücke kommen damit auf rund
  −19 LUFS, die für den Kampf auf −16,5), Herkunft in `quellen.txt` und `CREDITS.md`.
- Gehört wird am Knoten `Head/Ears` der Figur, in der Karte an `MapView/Ears`, ein Viertel des Weges von der Bildmitte zur Kamera. Entfernungen
  zum Ohr also ab `get_audio_listener_3d()` messen, nicht ab der Kamera.

**Wirkungen fürs Auge**
- `Effects` (`scripts/world/effects.gd`) zeigt alles Kurzlebige: Aufblitzen, Besiegte, Splitter, Wolken, steckende Pfeile. Neue Wirkungen rufen dort an (`Effects.hit(…)`)
  und legen nie eigene Teilchen-Knoten an. Feste Obergrenzen stehen oben in der Datei. Ohne Welt tun die Aufrufe nichts.
- Splitter und Wolken sind je ein fester Vorrat (`MultiMesh`). Das Programm schreibt beim Losfliegen einmal Ort, Richtung und Zeit, den Flug rechnet die
  Grafikkarte (`assets/effects/`). Die Zeit steht mit im Ort (`basis.y.z`): Die vier freien Zahlen je Teilchen speichert Godot auf PCs ohne Vulkan nur grob, und nach
  einer halben Stunde fehlten die meisten Splitter. Sind alle unterwegs, geht das älteste. Beim Zeichnen kosten die Wolken am meisten, darum ist jede ein knappes Achteck (`_octagon`).
  Ob es um eine neu gemalte Wolke noch passt (`CLOUD`), sagt ein Test.
- `Sounds.at` und `Sounds.ui` sagen zurück, ob der Ton kam, und nur dann fliegen Splitter: Bild und Ton gehören zusammen.
- Besiegte und zerstörte Häuser sind am Bildende weg. Vorher geben sie ihre Gestalt oder ihr Modell an `Effects.fall` und `Effects.collapse` ab.
  `fall` sucht unter vier Richtungen eine, in der keine Wand und kein Haus steht und überall Boden ist.
- An einem Dorf hat das Gelände immer Kollision (Anker in `world.gd`), auch wenn dort noch nichts gezeichnet ist. `has_collision` und `is_visible_around` sagen
  dort also nicht, ob man etwas sieht. Das Schwarz nach einer Niederlage (`HurtEdge`) fragt darum auch, ob die Engine beim Zeichnen einen Stau hat
  (`Player._is_land_drawn`).
- Neue Oberflächen richtet die Grafikkarte beim ersten Zeichnen ein, das kann stocken. Darum sind beide Vorräte und eine Figur, die blitzt und verblasst (`Effects.rehearse`), schon
  hinter dem Ladebild kurz im Bild. Ob im Spiel noch etwas entsteht, zählt Godot mit: `Performance.PIPELINE_COMPILATIONS_DRAW` und `…_SURFACE`.
- Ein Splitter trägt ein Stück vom Bild seines Blocks (`BlockLibrary.any_side`), die Staubwolke hat `"color"` aus `data/blocks.json`.
- So bricht ein Block auf: `cracks.gdshader` liest aus der Deckkraft des Bilds, ab welchem Fortschritt ein Punkt offen ist, aus der Farbe, wie hell es dort drinnen ist. Welches der drei Bilder dran ist, entscheidet
  der Ton des Blocks (`"sound"` in `data/blocks.json`): `"wood"` die Kerbe, Erde, Sand, Schnee und Laub die Krümel, alles andere die Risse (`BREAKS` in `block_interaction.gd`).
- Der Stern am Treffer (`puff.gdshader`, `STAR` in `effects.gd`) ist eine Wolke aus demselben Vorrat. Trifft die Figur selbst, liegt er auf der Höhe, auf die sie zielt.
- Der Schatten unter den Füßen ist ein `Decal` (`Figure._shade`). Er liegt nur auf dem Gelände (`Figure.GROUND_LAYER`, in `world.tscn` beim `VoxelTerrain`), nicht auf Schuhen und Häusern,
  und verschwindet ab 40 Blöcken. Decals und Lampen teilen sich 512 Plätze je Bild.
- Ein Treffer hellt auf, indem er die Farben der Gestalt malnimmt (`Figure.white`, `BLEND_MODE_MUL`). Farbe dazuzugeben legt einen weißen Schleier über das Gesicht.
- Wem eine Fähigkeit hilft oder schadet, der leuchtet in ihrer Farbe (`Figure.glow`, `assets/units/glow.gdshader`), und zwar an den Kanten. Eine gleichmäßige Farbe darüber lässt nachts nur einen Umriss übrig.
- Der Bogen an der Klinge (`SwingArc`) ist ein Netz aus den letzten Lagen der Waffe und hängt an ihr. Es gibt je Waffe nur einen, und er kommt höchstens so oft wie das Aufblitzen.
- Mehr als drei Blitze in der Sekunde über einem Viertel des Bildes machen manche Menschen krank (WCAG 2.3.1). Darum blitzt eine Figur
  höchstens alle 0,35 s (`Figure.FLASH_PAUSE`). Näher als vier Blöcke vor den Augen (`Effects.EYES`) zählen alle Getroffenen zusammen: höchstens drei je
  Sekunde, und wen die Figur selbst trifft, der geht vor (`Effects._may_shine`). Wer nicht aufleuchten darf, zuckt nur und verliert zwei Funken. Der helle
  Bogen an fremden Waffen verschwindet auf den letzten drei Blöcken vor den Augen (`SwingArc`).
- Auch sonst gilt die Grenze: Das Licht des Mündungsfeuers (`MuzzleFlash.Shine`) brennt bei Dauerfeuer durch. Explosionen näher als
  zehn Umkreise (`Effects.DAZZLING`) glühen nur eine zur selben Zeit (`SHINING`), die dazwischen rauchen: Auch ihr Feuer ist so hell, dass es als Blitz zählt.
  Aus demselben Grund ist ein fremdes Geschoss unsichtbar, solange es dem Auge näher als `Arrow.EYE` ist: Helle Kugeln dicht vor der Kamera füllen das halbe Bild.

**Einheiten**
- Drei Schichten in `scripts/units/`, jede erbt von der davor. Im Spiel gibt es nur `Villager`, auch jeder Soldat ist einer.
  - `walker.gd`, Körper und Wege: Werte aus `units.json` (`setup`), Gestalt, laufen, springen, sich freigraben, Platz machen.
  - `unit.gd`, Befehle und Kampf: `_physics_process` mit einem Zweig je Zustand, Befehle, Angriff, Flucht, Bauen, Treffer, Spielstand.
  - `villager.gd`, Arbeit: suchen, Bäume, Vorkommen, Steinbruch, abbauen, abliefern.
  - Nie nach oben greifen. Was unten gebraucht und oben entschieden wird, steht unten fast leer und wird oben überschrieben: `_path_target`
    (wohin), `_arrive` (angekommen), `_give_up` (kommt nicht weiter), `_find_work`, `_mine`. Jede Schicht regelt darin ihre Zustände und ruft
    für die übrigen `super()`. Keine Datei über 600 Zeilen.
- Einheiten lesen `unit_speed`, die Figur `move_speed`. Grundwerte nie überschreiben, Wirkungen auf Zeit laufen über `buffs.gd`.
- Bremst man Gegner auf unter ein Viertel, geben sie nach 3 Sekunden ihr Ziel auf.
- Einheiten liegen auf Kollisions-Ebene 2 und stoßen nur an Ebene 1 (Gelände, Gebäude, Figur) und an fremde Tore (8 oder 16), nie aneinander. Für die eigenen Leute setzt
  `World._add_unit` eine Ausnahme mit der Figur. Damit keiner in ihr stehen bleibt, ruft jeder Zustand, in dem eine Einheit steht, `_make_room`
  auf (`unit.gd`, `_physics_process`); ein neuer solcher Zustand gehört dort und in `_can_go_on_from` dazu. Genauso gehen zwei auseinander, die auf demselben Fleck
  stehen: auf ein freies Feld (`free_spot`), im Gedränge in eine Lücke (`_gap`), nie vor die Nase der Figur (`NOSE`). Unsichtbar ist eine eigene
  Einheit nur, solange die Kamera in ihr steckt (`_camera_inside`).
- Baustelle und Angriffsziel einer Einheit können schon gelöscht sein, auch wenn sie mitten im Schritt den Zustand wechselt (`_after_mining`).
  Ein gelöschtes Objekt abzufragen meldet Godot nur mit Glück als Skriptfehler, sonst stürzt das Spiel ab (Signal 11): vorher `is_instance_valid`.
- `height` in `data/units.json` ist nur fürs Auge, Platz braucht jede Einheit gleich viel. Gemessen wird bis zum Scheitel, Hut und Krone ragen darüber hinaus.
- Volksfarbe: `"cloth"` in `data/player.json`, `data/ai.json` (je Volk) und `data/world.json` (Räuber). `figure.gdshader` färbt nur den Stoff, den der Alpha-Kanal des Bildes nennt (1 = nie, 0,2 = ganz). Alpha ist hier also
  keine Durchsichtigkeit. Ab 20 Blöcken Entfernung verstärkt der Shader die Farbe, sonst wird sie beim Verkleinern blass und Freund und Feind sehen auf der weggezoomten Karte gleich aus.
  Dieselbe Farbe tönt schlichte Formen ohne Modell. Lebensbalken und Dreieck eines Gegners sind immer rot (`health_bar.gdshader`). Gleiche Figuren eines Volkes teilen sich eine Oberfläche, wer eine davon ändert, ändert alle.
- Ab gut 10 Blöcken zeichnet Godot einfachere Fassungen der Figuren (`LOD_BIAS` in `figure.gd`). Fehlt aus der Nähe ein Teil von Hut oder Saum, ist der Wert zu klein. Der Kopf behält überall alle
  Dreiecke, denn aus der Karte sieht man fast nur ihn, und vereinfacht knickten Kreuz und Grat auf dem Helm: `generate/lods` = 2 in seiner `.glb.import`, das schreibt `kopf_ganz()` beim Malen.
- Neue Figur = Modell mit denselben sechs Teilen und Bewegungen (`tools/malen/figuren.py`) und der Name als `"model"` in den Daten. Danach `tools/malen/aufnahme.py` für ihr Bild in den Fenstern.
- Frisches Gelände trägt erst, wenn seine Kollision geladen ist. Figur und Einheiten warten so lange (`has_collision` in `WorldAccess`), sonst
  fallen sie endlos durch die Welt.
- Gelände trägt nur an seiner Oberfläche: Wer mitten in einem Block steckt, fällt durch die Welt. Code, der Blöcke setzt, prüft deshalb
  vorher, ob dort jemand steht (`BuildMode.site_problem`, `Forest._someone_in`, `BlockInteraction._place_selected`).
- Wer die Figur versetzt, stellt `_ground_loaded` auf `false`. Dann wartet sie auf das Gelände und rutscht nach oben, falls sie in einem Block
  steckt (z. B. im Laub über dem Lagerdach).
- Den Signalen `died` und `destroyed` keine Parameter hinzufügen: Viele Stellen binden eigene Werte daran.
- **Wonach freie Leute graben,** entscheidet `WorkPlanner.pick_item` nach `data/work.json`: gesucht wird, wovon im Verhältnis zum Wunsch am wenigsten da ist,
  Verarbeitetes eingerechnet (`"made_into"`, `with_products`). Was offen da liegt, merkt sich `WorkPlanner.remember` nach Spalte und nach Blockname. Als jeder noch alles
  durchging, kostete das in einem großen Dorf ein Siebtel der Rechenzeit. Liegt nichts offen da, gräbt `Villager` eine Treppe (`_start_quarry`). Sie beginnt auf dem
  nächsten freien Platz rund um ein Lager (`WorkPlanner.stair_place`, Raster `STAIR_GAP` = 5 × 5), jeder gräbt seine eigene, und `Village.stairs` merkt sich, was vergeben ist
  oder nicht taugt. Taugen heißt auch: Ringsum müssen drei Viertel des Gesteins noch stehen (`FRESH`, `_fits_quarry`). **Darauf nicht verzichten:** Neben alten Treppen ist das
  Erz aus den Wänden schon geholt. Als die Plätze enger lagen, stimmte der Ertrag an Stein, aber ab Minute 75 kam nur noch halb so viel Eisen heim. Steht das Gesuchte unter
  `"tunnel_steps"`, geht die Treppe am Fuß waagrecht weiter. Nach unten führt die Wegsuche
  nur über den Eingang (`_way_in`), sie sieht höchstens 300 Felder. Beide Grabungen eines Sammlers bleiben gemerkt (`_other_quarry`): Sonst fände er nach einem Wechsel nicht zurück.
  Jede von selbst begonnene Treppe steht mit Anfang, Richtung, Länge, letztem Besuch und ihren von oben offenen Blöcken (`DUG`) in `Village.pits` (auch im Spielstand).
  `Pits.tick` sieht je Dorf viermal in der Sekunde nach einer davon und setzt wieder ein, was keiner mehr braucht, mit dem Boden, der dort gewachsen ist (`WorldGenerator.cover`,
  `WorldAccess.fill_in`). Der Sammler erfährt es über `reopen_pit`. Jeden Block meldet `Villager._dig` mit `Pits.remember`. Gehört er zu keiner Treppe (ein Vorkommen knapp unter dem
  Gras, der Fluchtweg aus dem Boden), steht er als Grube der Länge 1 in der Liste und wartet `KEEP_SECONDS`. Wer an `_dig` vorbei gräbt, muss sich dort ebenso eintragen, sonst
  bleibt sein Loch für immer. **Nie nach der natürlichen Höhe auffüllen:** Dort hat vielleicht der Spieler gegraben, oder es führt eine neuere Treppe hindurch.
  Steht an einer Stelle ein Haus oder sein Boden, sagt `Village.has_house_at`: Dort wird weder gegraben noch aufgefüllt.

- Schon Bezahltes kommt mit `Village.give_back` zurück, nie mit `add_stock`: Das zählt als gesammelt und gäbe Forschungspunkte und Meilensteine.
- `Building.demolish` (Abreißen) sendet kein `destroyed`: Daran hängen Erfahrung, Sieg und der Preis der Leute, die dort noch in Ausbildung waren.
- Ob ein Haus Leute braucht, sagt `Building.needs_work()`, für Baustellen und für Beschädigte. Reparieren geht erst nach zehn ruhigen Sekunden (`calm`, zählt
  `World._process`, steht im Spielstand) und nur mit dem Eintrag `"repair"` in `work.json`: Tests brauchen dafür einen Planer und setzen `calm` selbst.
- Ein gedrehtes Haus (`Building.turn`) dreht seinen ganzen Knoten. `origin` und `size` gelten, wie es steht (Breite und Tiefe sind bei 1 und 3
  Vierteldrehungen vertauscht). Was am Knoten hängt, rechnet mit der ungedrehten `size_of(data)`, und eine Stelle im Haus ist immer
  `to_global(...)`, nie `origin` plus Zahl.
- Nach einem Kampf zeigt `_goal` einer Einheit noch auf den Gegner: Wer danach weitergehen soll, braucht sein Ziel ein zweites Mal (`_march` beim Vorrücken).
- Strg und eine Zahl lösen auch die Eingabe der Zahl allein aus: Zuerst fragen, ob `store_group` gehalten wird.

**Harmlose Meldungen:** Vulkan und ALSA beim Start, `Condition "status < 0"` (kein Tongerät), `resources still in use at exit`.

## Messen
Zahlen nicht schätzen, sondern messen: `EXTRA="…" tools/schauen.sh <name> tools/messen/<datei> [Sekunden]`. Ohne Zeichnen läuft das Spiel im Zeitraffer.
`--rendering-method dummy` spart auch das unsichtbare Zeichnen: 15 Spielminuten dauern bei drei Läufen gleichzeitig rund 5 statt 15 Minuten. Für Bilder weglassen.
Rechenzeiten nur mit `--headless` vergleichen, abwechselnd alter und neuer Stand: Mit Fenster zählt das Zeichnen mit, und auf vollem Rechner schwanken Zeiten um ein Viertel.
Bricht ein langer Lauf ohne Fehlermeldung ab (Signal 11, „corrupted double-linked list“), denselben mit `GODOT_PATH="$PWD/tools/messen/absturz.sh"` davor wiederholen: Dann steht der Aufrufweg im Protokoll (braucht gdb).
Die Schalter (Klasse, Stufe, Dauer …) stehen oben in jeder Datei, frühere Ergebnisse in `tools/messen/messwerte.txt`. Ohne `ZAHL` ist es Welt 1, dort wohnen die Eberleute wie in allen älteren Messungen.

| Datei | Beantwortet | `EXTRA` |
|---|---|---|
| `sturm.gd` | Wie schnell gewinnt, wer gleich zum Gegner läuft und sein Lager schlägt? Mit `SAMMLER=1` besiegt er erst dessen Sammler, mit `Q=1` benutzt er seine Fähigkeit. Tricks gegen den Anführer: `KREIS`, `TANZ`, `HOCH` (auch eingemauert), `FERN`, `SCHWERT`. Mit `TRUPP=8`: Wie lange brauchen acht Schwertkämpfer? | `--rendering-method dummy --fixed-fps 60 --disable-render-loop` |
| `dorf.gd` | Was hat das Gegner-Dorf wann, wie groß sind seine Angriffe, wie viele Sammler sind nachts weit draußen? (Nur hier läuft die Uhr mit, sonst ist immer Mittag.) Ohne Angabe sind es die Eberleute, egal wer in der Welt wohnt, `VOLK=falcon` oder `VOLK=charcoal` nimmt ein anderes Volk. Mit `SPIELER=1` wirtschaftet daneben ein zweites Dorf, das wie ein Spieler alles bauen und erforschen will, ohne Angriffe und ohne Magie: Wie viele Punkte bleiben ihm übrig, wie viele Minuten je Zeitalter ist nichts mehr zu erforschen? `WAHL=<Forschung>` nimmt bei „eins von beiden“ die andere Seite, mehrere mit Komma. `FUNDE=5`: Fünf Minuten nach jedem Rauch liegt auch die Beute aus der Kiste im Lager, wie bei einem Spieler, der hingeht. `EILIG=1`: Es steigt auf, sobald nichts mehr zu erforschen ist, statt erst alle Häuser und Soldaten der Zeit zu haben. `ANGRIFFE=1`: Der Gegner greift dieses Dorf wirklich an, mit `OHNE=1` hat es weder Soldaten noch Türme. Hält es ohne die Figur? `SPEICHERN=74` und `LADEN=<Datei>` teilen einen langen Lauf in zwei | wie oben |
| `kampf.gd` | Gewinnt jede Klasse gegen echte Angriffe, mit wie viel Verlust? Mit `PAARE="machine_gunner:6/pistoleer:10"`: Welcher Trupp gewinnt ohne die Figur, egal wer angreift? | wie oben, die Paare mit `--headless --fixed-fps 60 --disable-render-loop` |
| `angriff.gd` | Wehrt ein ganzes Dorf mit Türmen, eigenen Soldaten und der Figur einen Trupp des Gegners ab, oder fällt das Lager? Je Fall steht da, wie lange es dauert, wer übrig bleibt und wie viel Leben das Lager noch hat. Mit `RING=17` steht eine Mauer mit Tor darum. | wie `sturm.gd` |
| `turm.gd` | Wie viel hält ein Wachturm gegen den ersten Angriff, allein und neben Verteidigern? Mit `HAUS=castle` dasselbe für die Burg gegen Angriffe ab Minute 40, mit `HAUS=cannon_tower` für den Geschützturm in der Pulverzeit. | wie `sturm.gd` |
| `portal.gd` | Hält ein laufendes Großes Portal, das des Spielers oder das des Gegners, wenn 20 oder 8 Soldaten kommen? Mit `BAU=1`: Baut der Gegner seins, schaltet er es ein, gewinnt er? Mit `KRISTALL=0` dazu: Wie schnell graben seine Leute den Kristall? | wie `sturm.gd` |
| `chaos.gd` | Verträgt das Spiel wildes Durcheinander ohne Fehler? | `--headless --fixed-fps 60 --disable-render-loop` |
| `tempo.gd` | Wie viele Bilder je Sekunde bleiben bei 80, 140, 200 Leuten? Mit `TEIL=kampf`: Was kosten Treffer, Splitter und Explosionen im Kampf 25 gegen 25? Auf vollem Rechner dazu `RUHE=1`, das misst nur sie. Mit Bild misst derselbe Aufruf das Zeichnen. Mit `TEIL=turm`: Was kosten zwölf Wachtürme und acht Tore bei 200 Leuten? | `--headless --max-fps 60`, Kampf und Turm mit `--headless --fixed-fps 60 --disable-render-loop` |
| `ton.gd` | Wie laut kommt jeder Ton beim Spieler an, übersteuern 40 hämmernde Leute mit Rakete, was hört man im Dorf, in der Karte, in Ruhe? Mit `TEIL=musik`: Wie laut ist jedes Musikstück, wie klingt der Wechsel zur Kampfmusik? Mit `TEIL=umgebung`: die Schleifen draußen, unter Tage, am Dorf und nachts. Braucht `ffmpeg`, läuft in Echtzeit. | wie `tempo.gd` |
| `mauer.gd` | Bringen die Sammler ihre Sachen durch das Tor einer Ringmauer heim, ohne an ihr zu graben? Mit `OFFEN=1` zum Vergleich ohne Mauer. | wie `sturm.gd` |
| `heimweg.gd` | Kommen die Leute ins Lager, wenn die Figur sieben Minuten davorsteht? Vorrat nach 375 Sekunden, längster Heimweg, wie lange jemand in ihr steht. | wie `sturm.gd` |
| `einfuehrung.gd` | Kommt ein Neuling, der nur den Kasten „Nächster Schritt“ liest, vor Minute 15 zu Lager, erster Forschung und Kaserne? Er denkt je Schritt 20 Sekunden nach, drückt die Tasten aus dem Text und klickt mit der Maus. | wie `sturm.gd` |
| `fackeln.gd` | Wie viel länger rechnet ein Nachtbild mit 40 Fackeln im Blick? Dreißigmal abwechselnd ohne und mit. | keines, dafür `RES=960x540` |
| `profil.gd` | Welche Funktion kostet in einem gewachsenen Dorf wie viel? Lädt den Spielstand `STAND`, die Tabelle macht `python3 tools/messen/profil.py <lauf.log> [alt.log]`. | `--headless --fixed-fps 60 --disable-render-loop -d` |
| `gedraenge.gd` | Wie oft und wie lange stecken zwei Leute ineinander, zu fünft und zu zehnt um die Figur, acht gegen acht, vor einem Haus, beim Marschieren? | `--headless --fixed-fps 60 --disable-render-loop` |
| `ruckeln.gd` | Gleitet alles bei 144 Bildern je Sekunde? Schritte der Kamera beim Gehen, Blick nach der Maus, Drehung der Leute, Versetzen, Ausweichsprung. | `--rendering-method dummy --fixed-fps 144 --disable-render-loop` |

Stürzt ein Messlauf mit „signal 11“ ab und steht davor `propagate_notification`, war es der Ton-Teil der Engine (zweimal in Dutzenden Läufen, nachgelesen in
`audio_server.cpp`, `_mix_step`): Er kopiert die Lautstärke eines Tons, und zwei Bilder später gibt das Spiel sie frei. Im Zeitraffer auf vollem Rechner sind zwei
Bilder sehr kurz. Einfach neu starten. Im Spiel müsste Windows den Ton genau dabei länger als 30 Millisekunden anhalten.

Jeder Lauf braucht einen Kern: höchstens drei gleichzeitig, `tempo.gd` allein. Der Zufall ist jedes Mal anders, deshalb drei Läufe vergleichen statt einen.

Bekannte Grenzen stehen im Code als `shortcut: …` (`grep -rn "shortcut:" scripts`).
