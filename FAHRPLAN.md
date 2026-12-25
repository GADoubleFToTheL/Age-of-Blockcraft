# Fahrplan zum verkaufsfertigen Spiel

Diese Liste arbeitet das Team (`/weiterbauen`) von oben nach unten ab, ohne nachzufragen, bis nichts mehr offen ist. Ein Punkt hier ist freigegeben, auch wenn dafür Code nötig ist.
Was dabei offen ist, entscheidet das Team und schreibt es unter „Entscheidungen“. Eigene Ideen kommen nur unter „Ideen“ und werden erst gebaut, wenn der Besitzer sie freigibt.

**So startest du es:** In der Claude-App im Bereich „Code“ (oder auf claude.ai/code) ein neues Gespräch mit diesem Projekt beginnen, Umgebung „age-of-blockcraft“, Modus „Auto“, und `/weiterbauen` schreiben. Es läuft dann Punkt für Punkt weiter und meldet sich nach jedem mit Bild und wenigen Sätzen. `/weiterbauen 3` baut drei Punkte, `/weiterbauen 2.4` genau diesen.
**Anhalten:** „Stopp“ schreiben.
**Gefällt dir etwas nicht:** Schreib es einfach ins Gespräch. Es kommt unter „Rückmeldungen“ und wird zuerst behoben.

`[ ]` offen · `[~]` in Arbeit (seit wann) · `[x]` fertig (mit Datum, Dauer und einem Satz) · **wartet auf dich** · **blockiert** (mit Grund)
„Neu gemessen“ heißt überall: je Schwierigkeitsgrad ein Messlauf im Modus Normal, verglichen mit `tools/messen/messwerte.txt`.

| Etappe | Danach merkt der Spieler |
|---|---|
| 1 Reparieren | Kein Schnellsieg, keine hängenden Leute, das Dorf wächst, nichts ruckelt, kein Spielstand geht verloren |
| 2 Grundausstattung | Vollbild, Einstellungen, eigene Tasten, und das Spiel erklärt sich selbst |
| 3 Dorf führen | Gebäude aus der Karte bedienen, reparieren, abreißen, Verluste ersetzen, Soldaten sauber befehligen |
| 4 Aussehen der Welt | Schönes Licht, echte Nacht, passende Kleidung, sichtbare Treffer, erkennbare Häuser |
| 5 Oberfläche | Startbildschirm, Anzeigen und Fenster wirken wie aus einem Guss |
| 6 Klang | Die Welt lebt: Wind, Dorf, mehr Musik, Kampfmusik |
| 7 Mehr Spiel | Jede Partie ist anders und trägt länger als einen Abend |
| 8 Verkaufsfertig | Englisch, eigener Name, eigenes Symbol, Verkaufsseite, Probefassung |

## Rückmeldungen
Was der Besitzer beim Spielen gemerkt hat. Hat immer Vorrang vor der Reihenfolge unten.

(noch nichts)

## Entscheidungen
Was das Team selbst entschieden hat. Passt dir etwas nicht, schreib es ins Gespräch, dann wird es zurückgedreht.

- **Nicht mehr fragen** (24.12.2026, dein Wunsch): Das Team baut ohne OK weiter. Ausgenommen bleibt nur, was unter „Nie ohne mich“ in `CLAUDE.md` steht.
- **Lautstärken neu abgestimmt** (24.12.2026, zu 1.5): Reihenfolge im Alltag ist Warnung und eigener Schaden, eigene Handlung, Kampf in der Nähe, Dorf, Musik. Zurückdrehen: `"volume"` je Ton in `data/sounds.json`.
- **Kantenglättung an** (24.12.2026, zu 1.6): SMAA. Auf dem Messrechner ohne Grafikkarte dauert ein Bild damit rund ein Fünftel länger, auf einer echten Grafikkarte ist es ungemessen (kommt mit 1.11). Zurückdrehen: im Spiel unter Einstellungen, Grafik, oder für alle `"smooth": false` bei `"graphics"` in `data/settings.json`.
- **Leute rücken aus** (24.12.2026, zu 1.7): Nur wenn die Figur stehen bleibt. Eine Wache verlässt ihren Platz also nicht, weil du vorbeiläufst.
- **Karte mit eigenem Auge** (24.12.2026, zu 1.3): Die Karte lädt Boden selbst nach, so weit wie die Sichtweite plus 80 Blöcke. Mehr Speicher (rund 34 MB), solange sie offen ist. Wer ganz im Dunst steht, lässt sich nicht auswählen. Der Dunst der Karte ist immer an, auch wenn `"fog"` aus ist: Er verdeckt, wo der Boden aufhört. Einstellen: `"view_extra"` bei `"map_camera"` in `data/settings.json`; Dunst abschaltbar machen: `own_haze` in `scripts/player/map_view.gd`.
- **Testfassung statt Verkaufsfassung** (24.12.2026, zu 1.9): Bis zum Verkauf bekommst du die Fassung mit genauer Fehlersuche. Die ZIP ist dafür 103 statt 46 MB groß. `tools/bauen.sh verkauf` baut die kleine. Vor dem Verkauf muss mit ihr alles neu bedient werden.
- **Mehr Rechenzeit für schönere Blöcke** (24.12.2026, zu 4.0): Steht man direkt vor dem Boden, dauert ein Bild auf dem Messrechner ohne Grafikkarte bis zu 11 % länger als mit den alten Bildern, sonst nicht messbar. Auf einer echten Grafikkarte misst es Aufgabe H.
- **Kleinstes Fenster 960 × 540** (24.12.2026, zu 2.1): Kleiner lässt es sich nicht ziehen, sonst wird die Schrift unlesbar. Zurückdrehen: `SMALLEST_WINDOW` in `scripts/ui/main_menu.gd`.
- **Erst umdrehen, dann schießen** (24.12.2026, zu 1.4): Wer einen Gegner im Rücken hat, verliert einmal rund 0,2 Sekunden. Im normalen Kampf ändert das nichts (nachgemessen, gleich viele Treffer), nur ein Überfall von hinten mit Maschinengewehren wirkt jetzt stärker. Zurückdrehen: `TURN_SECONDS` in `scripts/units/villager.gd` kleiner stellen.
- **Karte: höchstens vier Arbeitsschläge zugleich** (24.12.2026, zu 6.1): Sonst wird aus einem großen Dorf ein Dauerrauschen. Kampf, Einsturz und Meldungen sind nicht begrenzt. Zurückdrehen: `"map_voices"` in `data/settings.json` (Musik und Pausenuhr zählen mit, 6 sind also vier Schläge), Hörweite: `"map_range"`.
- **Bäume vor Häusern fehlen in der Karte** (24.12.2026, zu 4.6, geändert am 25.12.2026): Nur Bäume der Welt, die ein Gebäude verdecken, und nur in der Karte. Zuerst waren sie durchsichtig, das sah zerfetzt aus. Ein Klick trifft das Haus dahinter. Selbst gesetzte Stämme und Blätter bleiben sichtbar. Zurückdrehen: sag Bescheid, es ist eine Zeile in `scripts/player/map_view.gd`.
- **Leute außerhalb des Bildes rechnen halb so oft** (24.12.2026, zu 1.10): Wer nicht im Bild ist, bewegt sich in halb so vielen, doppelt so großen Schritten, wer steht oder abbaut, in noch weniger. Wer kämpft, rechnet immer voll. Holz-Ertrag (314 zu 313) und Probekämpfe sind gleich geblieben. Zurückdrehen: `UNSEEN_STEPS` und `REST_STEPS` in `scripts/units/villager.gd` auf 1.
- **Lieber langsamer als stockend** (24.12.2026, zu 1.10): Schafft der PC keine 20 Bilder je Sekunde, läuft das Spiel in Zeitlupe weiter, statt immer mehr hinterherzuhinken. Zurückdrehen: `max_physics_steps_per_frame` in `project.godot` (vorher 8).
- **Kurze Töne unverpackt** (24.12.2026, zu 1.10): Jeder Start eines gepackten Tons kostete fast eine Tausendstelsekunde, in einer Schlacht sind das viele. Das Spiel wird dadurch 3 MB größer. Die Physik „Jolt“ wurde ausprobiert und verworfen: höchstens 5 % schneller.
- **Ladebild nur beim Laden** (24.12.2026, zu 2.8): Geplant war es auch beim Verlassen („Das Spiel wird gespeichert …“). Speichern dauert aber nur noch zwei Bilder lang, es würde bloß aufblitzen. Ist das Gelände nach 10 Sekunden nicht ganz fertig, genügt das Land in der Nähe. Zurückdrehen: `"seconds"` bei `"loading"` in `data/settings.json`.
- **Zwei Spiele je Platz** (24.12.2026, zu 1.8): Ein neues Spiel auf einem belegten Platz verdrängt das alte nicht mehr, weil sonst Stunden an Spielzeit mit einem falschen Klick weg wären. Den vorigen Stand desselben Spiels bietet der Startbildschirm nur an, wenn der letzte nicht ladbar ist. Beschädigte Dateien und Spiele, die keinen Platz mehr haben, werden umbenannt (`slot_1_replaced_1.sav`), nie gelöscht. Sie liegen im Spielstand-Ordner und sind klein (nach 44 Spielminuten 135 KB).
- **Vollbild ab Werk** (24.12.2026, zu 2.2): So startet jedes Spiel, das man kauft. F11 oder die Einstellung schaltet auf Fenster. Zurückdrehen: `window/size/mode` in `project.godot` auf 3 und `MODE_FULLSCREEN` in `scripts/world/options.gd`.
- **Oberfläche 80 bis 110 %** (24.12.2026, zu 2.2): Größer passt das Forschungsfenster nicht mehr ins Bild, das alle Kästchen auf einmal zeigt.
- **Lautstärke steht jetzt unter Einstellungen** (24.12.2026, zu 2.2), nicht mehr direkt im Esc-Menü: ein Klick mehr, dafür liegt alles an einer Stelle.
- **„Niedrig“ ohne Schatten** (24.12.2026, zu 2.4): Das spart am meisten auf schwachen Rechnern. Zurückdrehen: `"shadows"` bei `"low"` in `data/settings.json`.
- **Eine Eingabe, eine Taste** (24.12.2026, zu 2.6): Kombinationen wie Strg+K gibt es nicht. Strg, Umschalt und Alt lassen sich aber einzeln belegen. Fest bleiben Esc, F11 und die Maus in Fenstern und Karte.
- **Fackeln: wie hell, wie weit** (25.12.2026, zu 4.2): Sie leuchten 5,5 Blöcke weit und werfen selbst keinen Schatten. Mit sieben Blöcken kosteten 40 Fackeln im Bild 14 % Rechenzeit, erlaubt sind 10, jetzt sind es rund 9 %. Am Tag bleibt unter freiem Himmel ein Drittel ihres Lichts, sonst wird das Gras um sie grell gelbgrün. Zurückdrehen: `"range"` und `"day"` der Fackel in `data/blocks.json`.
- **Fackeln: wo sie stehen** (25.12.2026, zu 4.2): Auf jedem festen Block, auch auf gesetztem Holz, aber nicht auf Laub und nicht in einem Haus. Freie Leute graben nicht unter ihnen, sonst verschwände der Weg, den du abgesteckt hast. Pfeile, Blicke und Klicks in der Karte gehen durch sie hindurch. Zurückdrehen: `foot_below` in `scripts/player/block_interaction.gd`, `_carries_torch` in `scripts/units/villager.gd`.
- **Farben von Morgen, Abend und Nacht** (25.12.2026, zu 4.2): Die Morgensonne ist etwas kräftiger als im Bauauftrag, sonst sah der Morgen in der Karte aus wie der Abend. Die tiefe Sonne ist golden, weiß sah sie aus wie der Mond. Mehr Licht in der Karte bei Nacht macht die Leute schlechter sichtbar, weil der Boden mit heller wird (gemessen). Zurückdrehen: `data/daylight.json`.
- **Dunkle Stollen, Licht der Figur** (24.12.2026, zu 4.1): Dunkel ist es nur unter gewachsenem Boden. Gruben, Krater und selbst gebaute Hütten bleiben hell. Das Licht der Figur geht von selbst an, in der Dämmerung halb. Zurückdrehen: `"cave_light": 1.0` und bei `"figure_light"` `"energy": 0` in `data/daylight.json`.
- **Ein Tag dauert 15 Minuten** (24.12.2026, zu 4.1): in allen Spielmodi und Stufen gleich. Ändern: `"day_seconds"` in `data/daylight.json`.
- **Einführung für alle an** (24.12.2026, zu 2.7): Der Kasten steht auch in alten Spielständen da, bis alles erledigt ist, die Bronzezeit beginnt oder du gewinnst. Bretter und Spitzhacke kamen als Schritte dazu, und es sind 24 statt 20 Holz, sonst reicht es nicht für die Werkbank. Zurückdrehen: `"guide": false` bei `"display"` in `data/settings.json`, einzelne Schritte in `data/guide.json`.
- **Schütze beginnt mit leerer Hand** (24.12.2026, zu 2.7): Mit dem Bogen in der Hand fällt kein Baum, und das ist der erste Schritt. Der Bogen liegt in der Schnellleiste. Zurückdrehen: die Zeile `_player.inventory.select_empty()` in `scripts/world/world.gd` streichen.
- **Reparieren kostet, der Gegner darf es auch** (25.12.2026, zu 3.3): Ein ganz zerstörtes Haus zu reparieren kostet die Hälfte vom Baupreis, 10 Leben je Sekunde und Mann, erst nach 10 Sekunden Ruhe. Der Gegner repariert nach denselben Regeln. Sein Lager ganz allein Stück für Stück klein zu kriegen, klappt deshalb kaum noch, mit acht Soldaten fällt es so schnell wie vorher (39 Sekunden). Zurückdrehen: `"repair"` in `data/work.json`, Rückgabe beim Abreißen: `"demolish_share"` ebenda.
- **Vor dem Abreißen wird gefragt** (25.12.2026, zu 3.3): Vor dem Abbrechen einer Baustelle nicht, dort gibt es ja alles zurück. Dein letztes Lager lässt sich nicht abreißen, ohne Lager wäre das Spiel verloren. Zurückdrehen: `demolish_problem` in `scripts/buildings/building.gd`.
- **Rahmen nimmt zuerst Soldaten** (25.12.2026, zu 3.4): Sind Soldaten und Sammler im Rahmen, gehorchen nur die Soldaten. Einzelne Sammler wählst du, indem du einen Rahmen nur um sie ziehst oder sie anklickst. Zurückdrehen: `_finish_selection` in `scripts/player/map_view.gd`.
- **Bauen und Abreißen gibt jedes Mal Erfahrung** (25.12.2026, zu 3.3): Wer ein Haus baut und wieder abreißt, bekommt beim nächsten Bau noch einmal Klassen-Erfahrung. Das kostet jedes Mal den halben Preis und viel Zeit, Kämpfen bringt mehr. Eine Sperre wäre eine Regel, die man erklären müsste. Zurückdrehen: die Bauzeit abgerissener Häuser merken und beim nächsten Bau abziehen (Zahl im Spielstand, `scripts/world/world.gd`).
- **Getroffen beim Bauen** (25.12.2026, zu 3.3): Ein Soldat, der baut oder repariert, schlägt zurück, sobald er selbst getroffen wird, und baut danach weiter. Vorher ließ er sich beim Klopfen erschlagen. Zurückdrehen: zwei Zeilen in `take_damage` in `scripts/units/villager.gd`.
- **Neue Fenster, Kleinigkeiten** (25.12.2026, zu 5.3): Das Rüstungsfeld steht rechts neben der Schnellleiste, sonst wäre das Inventar zu hoch. „Alles da!“ ist grün, weil Orange jetzt „fehlt“ heißt. Pfeiltasten gehen im Startbildschirm und in den Einstellungen darüber, im Spiel nicht, dort steuern sie die Figur. Zurückdrehen: `scripts/ui/inventory_window.gd`, `title()` in `scripts/ui/main_menu.gd`, `scripts/ui/guide_card.gd`, `_focus` in `scripts/ui/settings_window.gd`.
- **Gesperrte Bilder** (25.12.2026, zu 5.3): Sie bleiben gut lesbar, nennen den Grund und klopfen beim Klick dumpf. Zurückdrehen: `PALE` und `_gui_input` in `scripts/ui/picture_button.gd`.
- **Rechtsklick in Inventar und Lager** (25.12.2026, zu 5.4): Er nimmt ein Stück und schließt das Fenster nicht mehr, auch wenn „Benutzen“ auf der rechten Maustaste liegt. Was im Lager ausgeht, bleibt blass stehen, bis das Fenster zugeht, sonst träfe der nächste Klick die Sorte daneben. Zurückdrehen: `_input` in `scripts/player/player.gd`.
- **Seite „Ziele“ ohne eigene Taste** (25.12.2026, zu 5.5): Man kommt über die Forschung (R) hin. In der friedlichen Welt fehlen die drei Ziele gegen einen Gegner. Die Meldung heißt jetzt „Ziel geschafft: …“ statt „Meilenstein: …“, damit sie zur Seite passt. Zurückdrehen: eigene Eingabe anlegen, Text in `scripts/ui/hud.gd`.
- **Während des Banners ist es ruhig** (25.12.2026, zu 5.5): Die Zeilen für Klasse und Gegner-Dorf sind solange aus, und „Stufe erreicht“ wartet bis danach. Bringt der Aufstieg den Sieg, kommt nur „Gewonnen!“. Zurückdrehen: `show_age` in `scripts/ui/hud.gd`.
- **Gebäude-Fenster in der Karte ohne Abdunklung** (24.12.2026, zu 3.1): Karte und Bauleiste daneben bleiben bedienbar, dunkel sahen sie gesperrt aus. Zurückdrehen: die Zeile `_shade.visible = not _from_map` in `scripts/ui/train_window.gd` streichen.
- **Echte Stimmen, eigene für deine Figur** (24.12.2026, zu 6.4): Schmerz und Tod sind echte Aufnahmen, tiefer gestimmt. Zurückdrehen: andere Dateien in `data/sounds.json` eintragen.
- **Kampfmusik ab dem ersten Treffer** (24.12.2026, zu 6.3): Es zählt jeder Treffer bis 40 Blöcke um dich (in der Karte um die Bildmitte), sie bleibt bis 30 Sekunden nach dem letzten. Zurückdrehen: `"battle"` in `data/settings.json`.
- **„Unter Tage“ heißt für den Klang tiefer als drei Blöcke** (24.12.2026, zu 6.2): Das gilt auch in einer offenen Grube. Zurückdrehen: `"depth"` in `data/settings.json`.
- **Startbild ist echt gebaut, kein Foto** (25.12.2026, zu 5.1): So passt es immer zum Spiel, auch wenn Häuser neu aussehen. Die Kamera beginnt dort, wo die Häuser im Licht liegen. Zurückdrehen: `"start"` und die übrigen Werte in `data/menu.json`.
- **„Löschen“ löscht nichts** (25.12.2026, zu 5.1): Der Platz wird frei, die Dateien bekommen nur einen anderen Namen und bleiben im Spielstand-Ordner liegen. So ist nach einem falschen Klick nichts verloren. Zurückdrehen: `clear` in `scripts/world/save_game.gd`.
- **Gewertet wird die leichteste Stufe** (25.12.2026, zu 5.6): Wer mitten in der Partie auf „Leicht“ stellt, gewinnt sie auf „Leicht“, auch wenn er zuletzt „Schwer“ spielt. Es zählt nur eine Stufe, auf der auch Zeit verging. In Spielständen von früher zählen Gegner, Leute und Blöcke erst ab dem Laden, das steht dann dabei.
- **Wenige Knöpfe statt Liste der Plätze** (25.12.2026, zu 5.1): „Neues Spiel“ und „Noch eine Partie“ nehmen von selbst den ersten leeren Platz. Sind alle drei voll, wird gefragt. „Löschen“ räumt den ganzen Platz, auch das vorige Spiel darauf. Zurückdrehen: `_ready` in `scripts/ui/main_menu.gd` ruft `_show_slots()` statt `_show_home()`.
- **Spielzeit heißt überall „1 Std 23 min“** (25.12.2026, zu 5.6): vorher „1:23 h“, das las sich wie eine Uhrzeit. Zurückdrehen: `play_time_text` in `scripts/world/save_game.gd`.
- **Siegfenster wartet eine Sekunde** (25.12.2026, zu 5.6): Der Sieg fällt mitten im Kampf, der nächste Schlag träfe sonst gleich einen Knopf. Zurückdrehen: `lock_seconds` in `scripts/ui/overwrite_window.gd`.
- **Der Gegner bekommt nur einen brauchbaren Platz** (25.12.2026, zu 7.2): Bei 10 von 300 Zahlen der Welt hätte er im See oder ohne genug Lehm gewohnt. Dann nimmt er jetzt die nächste Himmelsrichtung (nachgerechnet für 1500 Welten). Zurückdrehen: `_is_home_good() and` in `find_enemy` (`scripts/world/land_generator.gd`) streichen.
- **Berge zeigen Fels, Hänge sind ausgefranst** (25.12.2026, zu 7.3): Steile Hänge waren nur Erde und sahen aus wie ein Acker, die Stufen waren zu gleichmäßig. Pfützen unter sechs Blöcken werden zu Ufersand. Alles gilt nur für neue Spiele. Zurückdrehen: in `data/world.json` unter `"land"` die Werte `"steep"` auf 99, `"slopes"` und `"smallest"` auf 0.
- **Im Wasser geht es langsamer** (25.12.2026, zu 7.3): Man watet mit 70 % des Tempos, das Rote Volk auch. Schwimmen gibt es nicht, die Seen sind flach. Zurückdrehen: `"speed"` bei `water` in `data/blocks.json` auf 1.
- **Leistungs-Probe immer in Welt 1** (25.12.2026, zu 7.2): So bleiben künftige Ergebnisse vergleichbar, mit älteren sind sie es nicht. Zurückdrehen: `world_seed = 1` in `scripts/world/benchmark.gd` streichen.
- **Frische Seiten warten kurz** (25.12.2026, zu 5.1): Eine eben geöffnete Seite im Startbildschirm nimmt 0,4 Sekunden lang keinen Klick an, sonst wählt ein Doppelklick gleich auf der nächsten Seite mit. Tasten gehen sofort. Zurückdrehen: `FRESH = 0` in `scripts/ui/main_menu.gd`.
- **Hinter Fenstern steht nichts Halbes mehr** (25.12.2026, zu 5.3): Was ein offenes Fenster anschneidet, ist so lange ganz weg, auch die Bauleiste neben einem Gebäude-Fenster. Nur die Warnung vor einem Angriff bleibt immer sichtbar. Zurückdrehen: die Zeile mit `_clear_behind_windows` in `scripts/ui/hud.gd`.
- **Ein Wort für eine Sache** (25.12.2026, zu 5.3): überall „Schwierigkeitsgrad“, „Leute“, „Inventar“ und „Erfahrung“ statt „Stufe“, „Einwohner“, „Rucksack“ und „EP“. Für die Forschungspunkte steht oben links ihr Bild statt „FP“.
- **Laub heller** (25.12.2026, zu 7.3): Die Kronen standen als dunkle, harte Klötze auf der Wiese. Gleiche Blätter, hellere Töne. Zurückdrehen: `FOLIAGE` und `SUNLIT` in `tools/malen/bloecke.py`.
- **Bilder der neuen Welt** (25.12.2026, zu 7.3 und 7.4): 82 neue Block-Bilder kosten rund 57 MB Grafikspeicher, dafür wiederholt sich kein Muster. Zurückdrehen: weniger Fassungen je Bild in `BLOCKS` (`tools/malen/bloecke.py`).
- **Pflanzen stehen nie im Weg** (25.12.2026, zu 7.3): Man geht, zielt, schießt und baut durch sie hindurch, sonst würde jede Wiese lästig. In der Karte fehlen sie, von so weit oben flimmerten sie nur. Zurückdrehen: `"plants"` und `"shore_plants"` in `data/world.json` leeren, dann wächst in neuen Welten nichts.
- **Baublöcke** (25.12.2026, zu 7.4): Sie sind nur schön, keiner ist stärker als Stein, sonst baut am Ende jeder nur noch aus einem. Das Wichtigste zum Zurückdrehen:
  - Aus Rohstoffen werden gleich viele Blöcke, nur Laternen gibt es zwei aus drei Teilen: `data/recipes.json`.
  - Glas geht auch aus Feuerstein, weil es in alten Welten keinen Sand gibt: `glass_flint` in `data/recipes.json`.
  - Eine Laterne ist aus der Nähe so hell wie eine Fackel und leuchtet einen Block weiter. Stärker war die Wand daneben nur noch ein gelber Fleck: `"energy"` bei `lantern` in `data/blocks.json`.
  - Unter einem Fenster im Boden ist es hell, aber nur in der obersten Schicht: `_look` in `scripts/world/sky_map.gd`.
- **Angreifer gehen zuerst auf den Turm los** (25.12.2026, zu 7.6): Sonst hämmerten sie stur weiter auf das Lager, und ein einziger Turm daneben schoss vier von ihnen nieder, ohne einen Schlag abzubekommen. Zurückdrehen: die Zeilen mit `covers` in `_command_soldiers` in `scripts/ai/ai_village.gd` streichen.
- **Der ganze Trupp wehrt sich** (25.12.2026, zu 7.7): Wird einer getroffen, gehen alle, die bereitstehen und ihn sehen, auf den Schützen los. Schusswaffen reichen weiter, als die meisten sehen, sonst fiel einer nach dem anderen, ohne dass sich jemand rührte. Zurückdrehen: die zwei Zeilen mit `_is_on_guard()` in `take_damage` in `scripts/units/unit.gd` löschen.
- **Pistolenschützen sehen 20 statt 14 Blöcke weit** (25.12.2026, zu 7.7): Sonst traf sie der erste Raketen-Schub, bevor sie den Schützen bemerkten. Zurückdrehen: `"sight"` in `data/units.json`.
- **Treffer: Aufblitzen ohne Teilchen** (25.12.2026, zu 4.5): Kein Blut, keine Schadenszahlen, kein Wackeln des Bildes. Eine Figur blitzt höchstens alle 0,35 Sekunden, alle Explosionen zusammen ebenso, damit nichts gefährlich flackert. Zurückdrehen: `FLASH_PAUSE` in `scripts/units/figure.gd`.
- **Schwarz nach der Niederlage** (25.12.2026, zu 4.5): Das Bild wird schwarz und öffnet sich am Lager, sobald das Land dort gezeichnet ist, spätestens nach drei Sekunden. So lange steht die Figur still, und der Schutz läuft noch nicht ab. Anzeige und Meldung bleiben lesbar. Zurückdrehen: `LONGEST` in `scripts/player/hurt_edge.gd` auf 0.2; ganz ohne Schwarz: `_hurt.darken()` in `scripts/player/player.gd` streichen.
- **Dauerfeuer blitzt nicht auf den Wänden** (25.12.2026, zu 4.5): Mehr als drei große Blitze je Sekunde können bei manchen Menschen einen Anfall auslösen, das Maschinengewehr machte im Stollen acht. Das Feuer an der Mündung sieht man weiter bei jedem Schuss, sein Licht brennt jetzt durch und ist halb so hell. Zurückdrehen: `LIGHT` und `AFTERGLOW` in `scripts/units/muzzle_flash.gd`.
- **Besiegte fallen, wo Platz ist** (25.12.2026, zu 4.5): erst nach hinten, sonst zur Seite, zuletzt nach vorn. Ist nirgends Platz, sinken sie in sich zusammen. Zurückdrehen: in `fall` in `scripts/world/effects.gd` nur `figure.collapse("die")` rufen.
- **Splitter nur mit Ton** (25.12.2026, zu 4.5): Ein Schlag, den man nicht hört, wirft auch keine Splitter. Weiter weg als 24 Blöcke sieht man keine. Jeder Splitter trägt ein Stück vom Bild seines Blocks, der Staub hat bei Erzen ihre kräftige Farbe. Zurückdrehen: `CHIP_VIEW` in `scripts/world/effects.gd`; einfarbige Splitter: in `_splinter` dort `side` auf 0 setzen, Farben: `"color"` in `data/blocks.json`.
- **Ein Haus versinkt in seinem Staub, es zerfällt nicht** (25.12.2026, zu 4.5): Zerfallen hieße, jedes der elf Modelle in Stücke zu schneiden. Es neigt sich und ist nach 0,7 Sekunden weg, der Staub nach zwei. Zurückdrehen: den Inhalt von `collapse` in `scripts/world/effects.gd` streichen, dann verschwindet es wie früher.
- **Pfeile stecken nur, wenn sie danebengehen** (25.12.2026, zu 4.5): sechs Sekunden, höchstens 32. In Getroffenen steckt nichts. Bogenschützen schießen den gemalten Pfeil. Zurückdrehen: `STICKING` in `scripts/world/effects.gd`, `"model": "arrow"` in `data/units.json`.
- **Die Hand ist der Arm deiner Figur** (25.12.2026, zu 4.7): kein eigenes Handmodell, darum passt der Ärmel immer zur Klasse. Nur die Hand bewegt sich, das Bild nie. In der Luft geht die Sprunghaltung vor Schlagen und Arbeiten. Zurückdrehen: `_sway_hand` in `scripts/player/player.gd`, erste Zeile von `animation_for` in `scripts/units/figure.gd`.
- **Die Hand bekommt nur die halbe Lampe** (25.12.2026, zu 4.7): Die Lampe der Figur steht dicht vor der Hand und machte alles darin nachts heller als am Tag. Zurückdrehen: `HAND_LIGHT` in `scripts/world/daylight.gd` auf 1.0.
- **Skills von GitHub** (24.12.2026, dein Auftrag): 15 frei lizenzierte Anleitungen, vor dem Einbau Datei für Datei gelesen. Sie helfen nur dem Bau-Team, im Spiel steckt davon nichts. Zurückdrehen: Ordner in `.claude/skills/` löschen.
- **Inhalte der Etappe 7** (25.12.2026, zu 7.5 bis 7.11, die Schritte 1 bis 4 von 12 sind gebaut): Der ganze Plan mit allen Zahlen und dem Weg zurück steht in `tools/bau/entwurf_7_inhalte.md`, Abschnitt 12. Die wichtigsten Punkte:
  - Forschungspunkte gibt es nur noch aus der Denkerhütte (eine je Dorf), aus Zielen und aus Bronze, Eisen und Kristall, nicht mehr aus Stein, Holz und Erde. Sonst ist nach 20 Minuten alles erforscht.
  - Dreimal wählst du endgültig A oder B: Schreiber oder Vorarbeiter, Wächter oder Feldherren, Rekruten oder Garde. Vor dem zweiten Klick warnt das Fenster.
  - Wachturm und Tor kommen schon in der Bronzezeit, weil der erste Angriff in Minute 20 kommt. Jeder Turm kostet einen Platz im Dorf, sonst gewinnt, wer nur Türme baut.
  - Durch das Mittelalter kommt der Gegner rund zehn Minuten später in die Pulverzeit. Geschenkt bekommt er weiter nichts.
  - Der Gegner darf Magie, aber nur für das Große Portal. Steht seines fünf Minuten, hast du verloren. Auf „Mittel“ kann er frühestens in Minute 118 damit beginnen, auf „Schwer“ in Minute 94.
- **Knappe Forschungspunkte** (25.12.2026, zu 7.5), das Wichtigste zum Zurückdrehen:
  - Eine Denkerhütte je Dorf, die Baustelle zählt mit, sonst baut man einfach noch eine: `"limit"` in `data/buildings.json`.
  - Eine endgültige Wahl braucht zwei Klicks, ein Doppelklick zählt als einer: ohne `"choice"` in `data/techs.json` geht wieder beides.
  - „Eisenverhüttung“ kostet 40 statt 30 Punkte, „Eisenwerkzeug“ 60 statt 40: `"points"` in `data/techs.json`.
  - Im Modus „Lang“ gibt es zwei Drittel statt halb so viele Punkte, auch Klassen-Erfahrung, weil Rohstoffe dort auch nichts mehr bringen: `research_points` in `data/modes.json`.
  - Die Verbesserung des Baumeisters heißt „Vorbild“ statt „Vorarbeiter“, weil jetzt eine Forschung so heißt: ein Wort in `data/classes.json`.
- **Nachts nahe am Lager** (25.12.2026, zu 4.2): Freie Leute arbeiten nachts zuerst höchstens 24 Blöcke vom Lager weg, aber nur, solange es dort etwas zu tun gibt. Ausschalten: `"night_reach": 1` in `data/work.json`. Zum Ausgleich wachsen Bäume nach 200 statt 240 Sekunden nach: `"regrow_seconds"` in `data/world.json`.

## Etappe 1 – Reparieren

- [x] **1.1 Kein Sieg nach zwei Minuten** (klein) – fertig am 23.12.2026, Dauer 3 Std. 28 Min.
  Ergebnis: Lager halten auf beiden Seiten 3200 statt 300 Leben. Wer gleich auf das Gegner-Lager einschlägt, hat in Minute 15 mit keiner Klasse auf keiner Stufe gewonnen. Offen blieb der Weg über die zwei Sammler, den schließt 1.1b.
  Zum Ausprobieren: Neues Spiel, zum Gegner-Dorf laufen (oben links steht die Richtung) und auf das Lager schlagen: Nach zwei Minuten steht es noch.
  Heute: Wer gleich zum Gegner läuft und mit bloßen Händen auf sein Lager schlägt, gewinnt nach 132 Sekunden, auch auf „Schwer“ (gemessen).
  Ziel: Das Lager hält für beide Seiten deutlich mehr aus. Der Gegner bekommt dafür nichts geschenkt.
  Fertig, wenn: Der Sturm-Messlauf meldet mit jeder Klasse auf allen drei Stufen vor Minute 15 nie „Gewonnen“. Acht Schwertkämpfer brauchen für das Lager 30 Sekunden bis 3 Minuten. Die Angriffe des Gegners sind danach neu gemessen und bleiben, wie sie waren.
  Hinweis: `health` beim Lager in `data/buildings.json` (300). Mit 3000 blieb der Sieg in einer Probe 8,5 Minuten lang aus. Prüfen, was das für die Verteidigung des eigenen Lagers bedeutet.
  Fallen: Spielstände merken sich das Leben als Zahl, ein heiles Lager aus einem alten Stand käme sonst mit einem Zehntel zurück. Die Erfahrung für zerstörte Gebäude hängt am Leben (`_watch_enemy` in `scripts/world/world.gd`) und soll nicht mitwachsen: Ein Lager brächte sonst 750 statt 75 Punkte. In „Lang“ müssen alle Gebäude des Gegners fallen, auch alle Lager (im Messlauf neun).
- [x] **1.1b Das Rote Volk bekommt auch einen Anführer** (mittel) – fertig am 23.12.2026, Dauer 6 Std. 40 Min.
  Ergebnis: Ein Anführer mit goldener Krone verteidigt das Gegner-Dorf mit Speeren, steht 30 Sekunden nach einer Niederlage wieder da und holt selbst Holz, wenn kein Sammler mehr lebt. Der Magier, der zuerst die Sammler besiegt, gewinnt nicht mehr vor Minute 15 (das Lager hat dann noch 1422 bis 2361 von 3200 Leben). Auch eingemauert, in einer tiefen Grube oder auf einem hohen Turm trifft ihn der Speer. Die Angriffe des Gegners blieben, wie sie waren. Dabei behoben: Stand das eigene Lager unter einem Baum, steckte die Figur nach einer Niederlage im Laub fest.
  Zum Ausprobieren: Neues Spiel, gleich zum Gegner-Dorf laufen: Der Mann mit der Krone greift an. Besiege ihn und warte 30 Sekunden, dann steht er wieder da.
  Heute: Der Gegner startet mit zwei Sammlern und bildet keine nach. Wer sie zuerst besiegt, sieht nie einen Soldaten. Der Magier gewinnt so auf allen drei Stufen in Minute 9,6 bis 9,8 (gemessen). Punkt 3.2 löst das wahrscheinlich nicht: Zu diesem Zeitpunkt hat der Gegner noch keine Hütte und ohne Sammler kein Holz.
  Ziel: Du hast eine Figur, die kämpft, Holz holt und nach einer Niederlage wieder am Lager steht. Der Gegner bekommt genauso eine. Sie verteidigt das Dorf, steht nach 30 Sekunden wieder auf und holt selbst Holz, wenn keine Sammler mehr da sind. An Angriffen nimmt sie nicht teil. Geschenkt ist das nicht, beide Seiten haben dann das Gleiche.
  Gemessen: Probe mit 150 Leben und 6 Schaden je Sekunde, Magier, der sich wehrt, auf „Leicht“ und „Schwer“: Lager in Minute 15 noch 1552 von 3200 Leben, Figur 12-mal besiegt. Der Schütze kam auf „Leicht“ gar nicht ans Lager, die Stärke muss also noch eingestellt werden. Zwei Wachen statt des Anführers helfen nicht, der Magier gewinnt dann in Minute 9,7.
  Fertig, wenn: Der Messlauf `sturm.gd` mit `SAMMLER=1 Q=1` (Magier) meldet auf „Leicht“ und „Schwer“ vor Minute 15 nie „Gewonnen“, auch wenn sich die Figur dort zuerst gegen den Anführer wehrt. Ohne Sammler kommt der Gegner von selbst wieder auf die Beine (Test). Der Anführer übersteht Speichern und Laden, alte Stände laden. Die Angriffe des Gegners sind neu gemessen.
- [x] **1.2 Das Dorf wächst, und das Spiel sagt wie** (klein) – fertig am 24.12.2026, Dauer 1 Std. 50 Min.
  Ergebnis: Steht ein Lager, bevor Platz da ist, warten seine Leute und kommen, sobald eine Hütte steht oder ein Platz frei wird: Drei Lager, dann eine Hütte ergibt 6 Leute. Oben steht zum Beispiel „Leute 4/4 (2 warten auf eine Hütte)“, auch nach dem Laden, der Vorrat hat eine eigene Zeile darunter. Zeigt die Maus auf einen Bauknopf, steht darüber, was das Gebäude bringt, und ein Test schlägt an, wenn der Satz fehlt. Für das Rote Volk gilt dasselbe, es lässt aber keine überzähligen Sammler warten: Sonst könnten sie nach sehr vielen verlorenen Lagern seinen Soldaten alle Plätze wegnehmen. Seine Angriffe blieben, wie sie waren.
  Zum Ausprobieren: Neues Spiel, mit B drei Lager bauen: Nach dem dritten heißt es „Kein Platz – bau eine Hütte“. Dann in der Karte (Tab) auf die Bauknöpfe zeigen und eine Hütte bauen: Zwei Leute ziehen ein.
  Heute: Eine Hütte schafft Platz, aber niemand zieht ein. Baut man das dritte Lager vor der Hütte, sind zwei Leute für immer verloren. Nirgends steht, wie viele Einwohner man hat.
  Ziel: Fehlt Platz, kommen die Leute eines Lagers nach, sobald eine Hütte steht, dazu die Meldung „Kein Platz – bau eine Hütte“. Oben steht „Leute 4/9“. Jedes Gebäude hat einen Satz, was es bringt, sichtbar beim Zeigen auf den Bauknopf.
  Fertig, wenn: Drei Lager, dann Hütte ergibt 6 statt 4 Leute. Speichern und Laden verliert keine ausstehenden Leute. Ein Test schlägt fehl, wenn einem Gebäude die Beschreibung fehlt. Gilt genauso für den Gegner, seine Angriffe sind neu gemessen.
  Hinweis: `_spawn_units` in `scripts/world/world.gd`.
- [x] **1.3 Kein schwebendes Dorf in der Karte** (klein) – fertig am 24.12.2026, Dauer rund 3 Std. reine Arbeitszeit
  Ergebnis: In der Karte stehen Häuser und Leute immer auf Boden, und statt einer scharfen Kante liegt am Rand Dunst. Du kannst die Karte jetzt von zu Hause bis zum Gegner schieben (208 statt 96 Blöcke), auch wenn die Figur daheim steht. Der Boden dort baut sich in wenigen Sekunden auf, von innen nach außen. Ist ein Ziel zu weit weg, sagt das Spiel „Zu weit weg – geh mit der Figur näher heran“. Weit geschoben kostet die Karte rund 11 bis 15 % mehr Rechenzeit, an den drei geprüften Stellen nicht mehr als vorher.
  Zum Ausprobieren: Mit Tab in die Karte, ganz herauszoomen und bis zum Gegner-Dorf schieben: Es steht auf seiner Insel, nicht im Himmel.
- [x] **1.4 Kein Ruckeln auf schnellen Bildschirmen** (klein) – fertig am 24.12.2026, Dauer rund 4 Std. mit zwei Prüfungen
  Ergebnis: Figur, Kamera und Leute gleiten jetzt zwischen den Rechenschritten, auch auf Bildschirmen mit 120 oder 144 Bildern je Sekunde. Gemessen bei 144 Bildern: Beim Gehen stand vorher mehr als jedes zweite Bild still, jetzt keines. Leute drehen sich weich, höchstens 6 Grad je Bild statt auf einen Schlag. Wer einen Gegner im Rücken hat, dreht sich erst um und schießt dann. In der Außensicht zittert nichts, auch wenn eine Wand oder ein Baum hinter dir ist. Nach Laden, Wiederkehr und Versetzen rutscht niemand quer durchs Bild.
  Zum Ausprobieren: Auf einem schnellen Bildschirm geradeaus an einem Baum vorbeigehen und dabei seitlich schauen, dann einen Ausweichsprung machen (Schütze, Taste Q).
- [x] **1.5 Töne sind klar und ausgewogen** (klein) – fertig am 24.12.2026, Dauer rund 1 Std. 30 Min. reine Arbeitszeit
  Ergebnis: Alles in der Welt klingt klarer, weil die Engine den Tönen keine Höhen mehr wegnimmt. Steinklopfen ist jetzt deutlich zu hören, auch in der Außensicht (gehört wird am Kopf der Figur, in der Karte an deren Kamera). Einen Block setzen klingt nach Hinstellen statt nach Zerbrechen, mit je drei Fassungen für Stein, Holz und Erde. Eigener Treffer, fertige Forschung, Meilenstein und neues Zeitalter sind lauter, Raketenabschuss, Schmelzofen, Wurf und Bogen leiser. 40 hämmernde Leute übersteuern nicht. Alles gemessen (`tools/messen/ton.gd`), unabhängig nachgemessen, aber noch von niemandem gehört.
  Zum Ausprobieren: Mit Kopfhörern etwas Stein, Holz und Erde abbauen und wieder hinsetzen, dann mit V in die Außensicht und weiterklopfen. Später: eine Rakete auf eine Wand schießen. Ist die Explosion aus der Nähe zu laut, sag es.
  Heute: Die Engine nimmt allen Tönen in der Welt die Höhen, Steinklopfen geht in der Musik unter. Der eigene Treffer ist einer der leisesten Töne, die Rakete lauter als ihre Explosion. Einen Block setzen klingt wie zerbrechen.
  Fertig, wenn: Gemessen aus 3 Blöcken ohne Musik erreichen alle `hit_stone`-Dateien mindestens −28 LUFS. `player_hurt` höchstens 1 leiser als `strike`, `rocket` mindestens 2 leiser als `explosion`, `furnace` mindestens 3 leiser als `building_done`. Setzen spielt `place_…`, Entfernen `break_…`.
  Hinweis: `attenuation_filter_cutoff_hz = 20500` im gemeinsamen Abspieler (`scripts/world/sounds.gd`), `player_hurt` von −4 auf +3, `rocket` −6, `furnace` −8, `research_done` und `milestone` +5.
- [x] **1.6 Bildfehler weg** (klein) – fertig am 24.12.2026, Dauer rund 2 Std. 40 Min. (vier Punkte gleichzeitig)
  Ergebnis: Das Dach der Schmiede ist aus jeder Richtung sauber rot. Alle Modelle zeigen jede Fläche nur noch von vorn, vorher schimmerte die Innenseite durch. Schräge Kanten sind glatt, ohne helle Linien an den Blöcken. Ein neuer Test sucht in jedem Gebäude, jeder Figur, jedem Gegenstand in der Hand und jedem Geschoss nach Flächen, die genau aufeinander liegen. Unabhängig geprüft: elf Gebäude aus acht Richtungen, kein Loch, kein Flimmern. Ungeprüft bleibt, was die Glättung auf einem schwachen PC kostet.
  Zum Ausprobieren: Eine Schmiede bauen, einmal um sie herumgehen, dann mit Tab in die Karte und langsam schwenken.
- [x] **1.7 Leute bleiben nicht mehr an dir hängen** (klein) – fertig am 24.12.2026, Dauer rund 5 Std. mit zwei Prüfungen
  Ergebnis: Deine Dorfbewohner und Soldaten gehen durch dich hindurch, Gegner und ihr Anführer nicht. Steht jemand genau in dir, wird er in der Ich-Sicht ausgeblendet. Bleibst du dort stehen, wo einer wartet oder arbeitet, rückt er zur Seite. Läufst du nur durch, bleibt er auf seinem Posten.
  Zum Ausprobieren: Ein Lager bauen, dich davorstellen und mit Tab von oben zusehen, wie die beiden Sammler abliefern.
- [x] **1.7b Kein Block mehr in einem Menschen** (klein, gefunden beim Prüfen von 1.7) – fertig am 24.12.2026
  Ergebnis: Kein Block landet mehr in einem Menschen, egal ob du, das Dorf, ein Baum oder eine Sprengladung ihn setzen will. Versuchst du es selbst, steht unten „Jemand steht im Weg“.
  Zum Ausprobieren: Einen Block nehmen und auf einen Dorfbewohner zielen: Er wird nicht gesetzt.
- [x] **1.8 Kein Spielstand geht verloren** (mittel) – fertig am 24.12.2026, Dauer rund 10 Std. mit fünf Prüfungen
  Ergebnis: Zu jedem Spiel bleibt der vorige Stand liegen, und eine Prüfzahl erkennt beschädigte Dateien. Der Startbildschirm bietet dann den vorigen Stand an. Beginnst du auf einem belegten Platz ein neues Spiel, bleibt auch das alte: Du kannst zwischen den beiden wechseln. Erst ein drittes auf demselben Platz verdrängt das vorige vom Startbildschirm, davor steht da, welches. Gelöscht wird nie ein Spiel, auch das verdrängte bleibt als Datei liegen. Liegt auf dem Platz etwas anderes als deine laufende Partie, fragt das Spiel vor dem Überschreiben. Speichern geht sofort, auch kurz nach dem Start. Klappt es nicht (Datenträger voll, Datei gesperrt), steht dauerhaft „Wird gerade nicht gespeichert!“ da. Öffnest du einen Stand aus einer neueren Spielversion in einer älteren, sagt das Spiel, was dort fehlt, und hebt den vollen Stand auf. Alte Spielstände laden weiter.
  Zum Ausprobieren: Auf einem belegten Platz „Neues Spiel“ wählen, kurz spielen, zum Startbildschirm: Unter „Spielstände“ stehen beide Spiele. Mit „Voriges Spiel laden“ geht es im alten weiter.
- [x] **1.9 Fehler hinterlassen eine Spur** (klein) – fertig am 24.12.2026, Dauer rund 6 Std. mit zwei Prüfungen
  Ergebnis: Startbildschirm, Esc-Menü und Spielstand nennen die Version mit Datum und Kennung. Zu jedem Start gibt es einen Bericht mit Windows, Grafikkarte und dem, was geschah. Endete das Spiel nicht normal, sagt es der nächste Start und öffnet auf Wunsch den Ordner mit dem Bericht. Die Windows-Version für dich ist eine Testfassung: Fast alle Programmfehler beenden sie nicht mehr, der Bericht nennt Datei und Zeile. Das Spiel verschickt nichts.
  Zum Ausprobieren: Auf dem Startbildschirm unten rechts und im Esc-Menü ganz unten steht die Version. Das Spiel im Task-Manager beenden und neu starten: Der Hinweis erscheint.
- [x] **1.10 Große Dörfer laufen flüssig** (klein) – fertig am 24.12.2026, Dauer rund 2 Std.
  Ergebnis: Auf dem Messrechner, ohne dass nebenher etwas läuft: 140 Leute 82 Bilder je Sekunde (Ziel 58), 200 Leute 62 (Ziel 45), kein Bild länger als 37 Millisekunden (Ziel 60). Vorher waren es mit 200 Leuten 11 bis 32. Angenommen ist dabei eine Grafikkarte, die ein Bild in 5 Millisekunden zeichnet. Braucht sie 9, sind es 54 und 38 Bilder. Holz-Ertrag und Kämpfe sind gleich geblieben.
  Zum Ausprobieren: Merkt man erst in späten Partien: mit 80 oder mehr Leuten in die Karte (Tab) und schwenken.
- [x] **1.11 Leistungs-Probe für deinen PC** (klein) – fertig am 24.12.2026, Dauer rund 2 Std.
  Ergebnis: In der ZIP liegt „Leistung_testen.bat“. Ein Doppelklick spielt zwei bis fünf Minuten lang drei feste Szenen (Anfang, Dorf mit 80 Leuten, Schlacht 40 gegen 40) und schreibt danach eine Textdatei neben das Spiel: ganz oben in einem Satz, ob es flüssig läuft, darunter Bilder je Sekunde und die Daten des PCs. Deine Spielstände fasst sie nicht an, verschickt wird nichts.
  Zum Ausprobieren: Aufgabe H unten: „Leistung_testen.bat“ doppelklicken und die Textdatei in den Chat ziehen.

## Etappe 2 – Grundausstattung

- [x] **2.1 Schrift und Fenster wachsen mit dem Bildschirm** (klein) – fertig am 24.12.2026, Dauer rund 2 Std. 30 Min.
  Ergebnis: Vom kleinen Laptop bis zum 4K-Bildschirm ist alles im Verhältnis gleich groß, scharf und ganz im Bild. Auf breiten Bildschirmen siehst du mehr Welt, die Anzeigen bleiben an ihren Ecken. Lange Listen (Dorf-Vorrat, Runentisch) rollen jetzt, statt aus dem Bild zu laufen. Die Maus dreht überall gleich schnell. Ein Test öffnet jedes Fenster voll beladen und schlägt an, wenn eines nicht mehr passt.
  Zum Ausprobieren: Das Fenster größer und kleiner ziehen und dabei das Inventar offen lassen: Alles wächst mit.
- [x] **2.2 Einstellungs-Fenster und Vollbild** (mittel) – fertig am 24.12.2026
  Ergebnis: Auf dem Startbildschirm und im Esc-Menü gibt es „Einstellungen“. Auf der Seite „Allgemein“ stellst du Vollbild, Größe der Oberfläche, Blickfeld, Maus und Lautstärke ein. Alles wirkt sofort und ist beim nächsten Start noch da. Das Spiel startet im Vollbild (F11 wechselt), und bei Alt+Tab wartet es im Menü.
  Zum Ausprobieren: Esc, „Einstellungen“, Musik auf 50 % und Oberfläche auf 110 %, beenden, neu starten: Beides ist noch so.
- [x] **2.3 Maus und Blickfeld einstellen** (klein) – fertig am 24.12.2026
  Ergebnis: Die Maus lässt sich von 5 bis 200 % einstellen und hoch und runter umkehren, das Blickfeld geht von 60 bis 90 Grad. Das Werkzeug in der Hand bleibt dabei gleich groß an derselben Stelle.
  Zum Ausprobieren: Mit einer Spitzhacke in der Hand das Blickfeld ganz nach links und ganz nach rechts schieben.
- [x] **2.4 Grafik einstellen** (mittel) – fertig am 24.12.2026
  Ergebnis: Auf der Seite „Grafik“ gibt es „Niedrig“, „Mittel“ (das bisherige Bild) und „Hoch“. Einzeln umstellen kannst du Sichtweite, Schatten, Kantenglättung, Auflösung der Welt und Bilder pro Sekunde. Neu laden muss man nichts, der Boden baut sich beim Weiterspielen auf.
  Zum Ausprobieren: Im Freien erst „Niedrig“, dann „Hoch“ wählen und jeweils weiterspielen: Der Dunst rückt weiter weg.
- [x] **2.5 Seite „Steuerung“** (klein) – fertig am 24.12.2026
  Ergebnis: Unter „Einstellungen“ zeigt die Seite „Steuerung“ alle Tasten auf einen Blick: Figur, Karte und Leute befehlen, ohne Rollen. Sie ist vom Startbildschirm und im Spiel mit Esc erreichbar. Ein Test schlägt an, wenn eine Eingabe darauf fehlt.
  Zum Ausprobieren: Esc, „Einstellungen“, „Steuerung“.
- [x] **2.6 Tasten umbelegen** (mittel) – fertig am 24.12.2026
  Ergebnis: Taste anklicken, neue drücken, fertig. Liegt dort schon etwas, tauschen beide den Platz, so bleibt nichts ohne Taste. „Vorgabe wiederherstellen“ holt alles zurück, und nach einem Neustart gilt deine Belegung weiter. Jeder Hinweis im Spiel nennt die Taste, die gerade gilt.
  Zum Ausprobieren: Auf der Seite „Steuerung“ das Inventar auf eine andere Taste legen und danach im Spiel auf die Hinweise achten.

- [x] **2.7 Das Spiel erklärt sich selbst** (mittel) – fertig am 25.12.2026
  Ergebnis: Oben rechts steht jetzt ein Kasten „Nächster Schritt“. Er nennt immer nur eine Sache: was du tun kannst, mit welcher Taste, und in Orange, was dafür noch fehlt. Elf Schritte führen vom ersten Baum über Lager, Werkbank, Spitzhacke, Denkerhütte und Kaserne bis zum ersten Soldaten und einer Hütte. Geschafftes hakt sich selbst ab, auch wenn du es anders machst. Danach verschwindet der Kasten, ebenso mit der Bronzezeit oder einem Sieg. Ein Testlauf, der nur tut, was im Kasten steht, und bei jedem Schritt 20 Sekunden überlegt, hatte in allen vier Fassungen nach gut 2 Minuten das Lager, nach gut 6 die erste Forschung und nach 8 bis 9 die Kaserne (verlangt: vor Minute 15). In alten Spielständen geht es bei dem weiter, was dort noch fehlt. Der Schütze beginnt jetzt mit leerer Hand, sonst könnte er keinen Baum fällen.
  Zum Ausprobieren: Neues Spiel starten und nur tun, was oben rechts im Kasten steht. Abschalten: Esc, Einstellungen, Allgemein, „Nächsten Schritt anzeigen“ auf „Aus“.
- [x] **2.8 Ladebild statt leerem Himmel** (klein) – fertig am 24.12.2026
  Ergebnis: Nach der Klassenwahl und bei „Weiterspielen“ steht ein Ladebild mit Balken und dem Ziel des Modus. Es öffnet sich, wenn die Landschaft bis in den Dunst fertig ist, und die Figur steht dann schon am Boden, statt aus dem Himmel zu fallen. Bis dahin läuft keine Spielzeit. Auf dem Messrechner mit vier Kernen dauert es rund 12 Sekunden, davon höchstens 10 für das Gelände. Ein Spiele-PC sollte schneller sein.
  Zum Ausprobieren: Ein neues Spiel starten und zusehen, wie der Balken wächst. Dann mit „Weiterspielen“ noch einmal.

## Etappe 3 – Dorf führen

- [x] **3.1 Gebäude aus der Karte bedienen** (mittel) – fertig am 25.12.2026
  Ergebnis: Ein Klick in der Karte auf ein eigenes Gebäude öffnet sein Fenster, auch bei einer Baustelle: Name, Leben oder Baufortschritt und was es bringt. In der Kaserne bildest du gleich dort Soldaten aus, deine Figur muss nicht mehr hinlaufen. Was sie in die Hand nehmen muss (Lager, Werkbank, Schmiede, Runentisch, Kristallschrein), geht weiter nur vor Ort, und das steht im Fenster. Esc oder Tab führt zurück in die Karte. Ein Klick neben das Fenster schließt es auch und gilt gleich, mitten im Kampf ist also nichts gesperrt. Steht jemand vor dem Haus, wählt der Klick ihn aus.
  Zum Ausprobieren: Mit Tab in die Karte und auf deine Kaserne klicken, dann dreimal auf „Ausbilden“ (je 25 Holz). Klick danach auf eine Baustelle: Dort steht, wie weit sie ist.
- [x] **3.2 Verluste ersetzen, Verletzte erholen sich** (mittel) – fertig am 25.12.2026
  Ergebnis: Die Hütte bildet Sammler aus: 15 Holz, 15 Sekunden, solange im Dorf Platz ist. Der Neue sucht sich selbst Arbeit. Wer verletzt ist und 20 Sekunden lang weder getroffen wird noch zuschlägt, wird langsam wieder gesund (15 von 25 Leben sind nach 100 Sekunden voll). Das Rote Volk darf beides auch: Fallen ihm Sammler, bildet es neue aus, seine Angriffe warten nicht darauf. Gemessen auf „Leicht“, „Mittel“ und „Schwer“: Lässt man es in Ruhe, greift es bis Minute 45 so oft und so stark an wie vorher, danach streut es wie bisher. Fallen ihm vier von 18 Sammlern, sind sie nach 24 Sekunden ersetzt, und der nächste Angriff kommt pünktlich.
  Zum Ausprobieren: In der Karte (Tab) auf eine Hütte klicken und „Ausbilden“ drücken: Nach 15 Sekunden steht ein neuer Sammler daneben und geht los.
- [x] **3.3 Reparieren, Abreißen, Abbrechen, Drehen** (mittel) – fertig am 25.12.2026
  Ergebnis: Nichts bleibt mehr für immer falsch stehen oder kaputt. Einen Bau brichst du in der Karte mit einem Klick ab und bekommst alles zurück, ein fertiges Haus reißt du nach einer Rückfrage ab und bekommst die Hälfte. Nur dein letztes Lager bleibt stehen, ohne Lager wäre das Spiel verloren. Beschädigte Häuser reparieren freie Leute von selbst, sobald dort zehn Sekunden lang niemand mehr zuschlägt. Eilt es, schickst du mit Rechtsklick mehr Leute hin, auch Soldaten. Das kostet Rohstoffe aus dem Dorf-Vorrat, für ein halb zerstörtes Haus ein Viertel vom Baupreis, und das Fenster des Hauses sagt, wie viel es kostet oder was fehlt. Beim Bauen steht jetzt das Haus selbst halb durchsichtig im Kasten, und die Taste Y dreht es. Fällt eine Kaserne, in der noch Leute ausgebildet werden, kommt ihr Preis in den Vorrat zurück. Das Rote Volk repariert auch. Ziehst du dein Dorf weit weg um und reißt das alte Lager ab, arbeitet das neue auch dann weiter, wenn du nicht dabei bist.
  Zum Ausprobieren: In der Karte (Tab) unten „Kaserne“ anklicken, Y drücken und sie quer hinstellen. Klick dann auf die Baustelle und auf „Bau abbrechen“: Alles kommt zurück.
- [x] **3.4 Soldaten sauber führen** (mittel) – fertig am 25.12.2026
  Ergebnis: Ein Rahmen in der Karte wählt nur die Soldaten aus, wenn welche darin sind. Die Sammler dazwischen arbeiten weiter. Strg und eine Zahl merkt sich die Auswahl als Gruppe, die Zahl allein ruft sie wieder auf, auch nach dem Laden. Mit G rücken die Soldaten bis zur Maus vor: Unterwegs greifen sie alles an, was sie sehen, und gehen danach weiter. Mit Rechtsklick gehen sie wie bisher an Gegnern vorbei. Die Zahlen gelten auch, während ein Gebäude-Fenster offen ist.
  Zum Ausprobieren: Zieh in der Karte (Tab) einen Rahmen um deine Soldaten und drück Strg+1. Klick daneben und drück 1: Sie sind wieder ausgewählt. Zeig dann auf eine Stelle hinter einem Gegner und drück G.

## Etappe 4 – Aussehen der Welt

- [x] **4.0 Eigene Bilder für Blöcke, Gegenstände und Fähigkeiten** (groß, dein Wunsch vom 24.12.2026) – fertig am 24.12.2026, Dauer rund 13 Std.
  Ergebnis: Alle 14 Blöcke, 43 Gegenstände und 15 Fähigkeiten sind selbst gemalt, in einem Stil: Licht von oben links, warme Sonnenseiten, kühle Schatten, echte Tiefe im Stein und im Laub. Große Flächen wechseln zwischen mehreren Fassungen. Zwei unabhängige Kritiker, die nicht wussten, welche Bilder neu sind, gaben den Blöcken 8,0 und 8,2 von 10, den Gegenständen und Fähigkeiten 8,0 und 8,3, ohne ein einziges „muss“. Die sechs Erze unterscheiden sich in Farbe und Form, auch im Schatten.
  Zum Ausprobieren: Neues Spiel, einen Wald ansehen, dann in einen Hang graben, bis Erz kommt. Danach das Inventar öffnen (I).

- [x] **4.1 Licht, Himmel, Dunkelheit unter Tage** (mittel) – fertig am 25.12.2026, unabhängig geprüft und bestanden
  Ergebnis: Die Sonne wandert in 15 Minuten über den Himmel: morgens golden, mittags weiß, abends orange, danach violette Dämmerung. Die Schatten wandern mit. Darüber ziehen gemalte Haufenwolken, ihre helle Seite zeigt immer zu Sonne oder Mond. Der Dunst hat immer die Farbe des Horizonts. Stein im Schatten ist grau statt hellblau. Unter der Erde wird es hinter dem Eingang über fünf Blöcke dunkel, am Ende einer Treppe mit 16 Stufen ist es noch 38 % so hell wie früher. Die Figur trägt dort von selbst ein warmes Licht. Der Spielstand merkt sich die Tageszeit, alte Stände beginnen am Morgen. Auf dem Messrechner ohne Grafikkarte kostet der Himmel rund 6 % Rechenzeit, die Dunkelheit 2 bis 3 %.
  Zum Ausprobieren: Mit der Spitzhacke eine Treppe schräg nach unten graben, bis es dunkel wird. Nach rund 10 Minuten ist Abend.
- [~] **4.2 Echte Nacht** (groß, in Teilen) – gebaut am 25.12.2026, unabhängige Nachprüfung am gemeinsamen Stand steht noch aus
  Ergebnis: Auf den Abend folgt eine blaue Nacht mit Mond, Sternen, Mondschatten und Grillen, nach knapp vier Minuten wird es wieder Morgen. In beiden Dörfern gehen in der Dämmerung die Laternen und Feuer an. So findest du jedes fertige Haus auch im Dunkeln, zu Fuß und in der Karte. Neu ist die Fackel: Nach der Forschung „Feuer“ machst du aus Holz und einem Stock drei Stück. Du setzt sie wie einen Block auf den Boden, sie leuchtet immer, auch im Stollen, am hellen Tag im Freien nur schwach, und steht nach dem Laden noch da. Leute laufen hindurch und graben ihr den Boden nicht weg, ein Schlag nimmt sie wieder mit. Ist es dir zu dunkel, macht der neue Regler „Helligkeit“ (Esc, Einstellungen, Allgemein) Nacht und Stollen heller, der Tag bleibt, wie er ist. Alte Spielstände laden wie bisher. 40 Fackeln im Bild kosten auf dem Messrechner rund 9 % Rechenzeit (Grenze: 10 %).
  Nachts suchen sich deine freien Leute zuerst Arbeit nahe am Lager, höchstens 24 Blöcke weit. Wer noch draußen ist, macht seine Ladung voll und kommt dann heim. Gibt es in der Nähe nichts zu tun, gehen sie so weit wie am Tag, damit niemand herumsteht. Was du befiehlst, gilt auch nachts. Für den Gegner gilt dasselbe. Damit das Holz reicht, wachsen Bäume jetzt nach 3:20 statt 4 Minuten nach. In 14 Messläufen griff der Gegner zur gleichen Zeit an wie vorher, auf „Leicht“ einmal mit etwas weniger Leuten. Das dritte Zeitalter erreicht er auf „Schwer“ knapp zwei und auf „Leicht“ knapp drei Minuten später, auf „Mittel“ gleich. In einem großen Dorf sind ab der dritten Nacht trotzdem viele draußen, weil ihre Treppen dann weit weg liegen.
  Zum Ausprobieren: Neues Spiel, „Feuer“ erforschen (R), dann im Inventar (I) Holz über einen Stock legen: Das gibt drei Fackeln. Nach rund 11 Minuten wird es dunkel. Steck mit den Fackeln einen Weg zum Lager ab und sieh ihn dir mit Tab in der Karte an. Dort siehst du auch, dass deine freien Leute jetzt rund ums Lager arbeiten.
- [x] **4.3 Passende Kleidung und Waffen** (mittel) – fertig am 25.12.2026
  Ergebnis: Alle Einheiten, der Anführer und die fünf Klassen sind neu gemacht: Fell, Leinen, Leder, Kettenhemd, Uniformrock, Robe. Jede Figur hat ein eigenes Merkmal, und jeder Soldat hält die Waffe, mit der er kämpft. Die Volksfarbe sitzt nur auf Kleidung und Armbinden, das Gesicht bleibt natürlich, und auch der Krieger ist in der Karte als deiner zu erkennen. Im Schatten werden Figuren 28 % dunkler, vorher blieben sie dort hell.
  Zum Ausprobieren: Neues Spiel: Schon bei der Klassenwahl stehen die neuen Figuren da. Danach in der Kaserne Soldaten ausbilden.
- [x] **4.4 Freund und Feind auch ohne Farbe erkennen** (klein) – fertig am 24.12.2026, Dauer rund 1 Std.
  Ergebnis: Über Leuten und Gebäuden des Gegners steht immer ein Lebensbalken mit hellem Rand und weißem Dreieck, auch wenn sie unverletzt sind. Er ist aus der Ferne und in der ganz herausgezoomten Karte noch groß genug zum Erkennen. Eigene Leute zeigen ihren Balken wie bisher erst, wenn ihnen etwas fehlt. Auf einem Schlachtbild ohne Farben ist jeder Gegner zu erkennen, aus der Figur und aus der Karte.
  Zum Ausprobieren: Mit Tab in die Karte und zum Gegner-Dorf schieben.
- [~] **4.5 Treffer, Abbau und Einsturz sieht man** (mittel) – gebaut am 25.12.2026, Nachprüfung am gemeinsamen Stand steht noch aus
  Ergebnis: Wer getroffen wird, blitzt kurz auf und zuckt weg, Freund und Feind, zu Fuß und in der Karte. Besiegte kippen um, liegen kurz da und verblassen; als Ziel zählen sie sofort nicht mehr. Sie fallen dorthin, wo Platz ist, nie in eine Wand und nie über eine Kante. Trifft es dich selbst, wird der Bildrand kurz rot, die Mitte bleibt frei. Nach einer Niederlage bleibt das Bild schwarz, bis es am Lager etwas zu sehen gibt (höchstens drei Sekunden). Dauerfeuer im dunklen Stollen flackert nicht mehr. Beim Abbauen wachsen Risse auf dem Block, bei jedem Schlag fliegen Splitter, die aussehen wie ein Stück von ihm, mit dem richtigen Werkzeug doppelt so viele. Am Ende zerspringt er und staubt. Eine Explosion ist ein heller Ball mit Licht, dann Feuer, das zu Rauch wird, dazu Funken und Brocken aus dem Krater. Raketen und Feuerkugeln ziehen Rauch hinter sich her, Pfeile, die danebengehen, bleiben sechs Sekunden stecken. Häuser splittern, wo man sie trifft, und stürzen in einer Staubwolke ein, auch beim Abreißen und als Baustelle. Im Kampf mit 50 Leuten kostet alles zusammen rund 4 % Rechenzeit (Grenze: 10 %).
  Zum Ausprobieren: Neues Spiel mit der Klasse Magier. Mit Q eine Feuerkugel vor dir auf den Boden werfen, dann einen Baum fällen. Später eine Hütte bauen, in der Karte (Tab) anklicken und abreißen.
- [x] **4.6 Jedes Haus zeigt, was es ist** (mittel) – fertig am 25.12.2026
  Ergebnis: Elf Gebäude, elf eigene Modelle. Man erkennt sie am Umriss, auch aus der Karte. Hütte und Schmiede rauchen, Schmelze und Rennofen nur bei der Arbeit, an der Pulvermühle dreht sich dann das Rad. Die Volksfarbe tragen Fahnen, Planen und Schilde. Eine Baustelle wächst Schicht für Schicht zwischen Gerüststangen. Bäume, die ein Haus verdecken, fehlen in der Karte ganz.
  Zum Ausprobieren: Ein paar Gebäude bauen und mit Tab von oben ansehen.
- [~] **4.7 Ich-Sicht mit Hand** (mittel) – gebaut am 25.12.2026, Nachprüfung am gemeinsamen Stand steht noch aus
  Ergebnis: Du siehst immer deine eigene Hand im Ärmel deiner Klasse. Sie hält Werkzeug, Schwert, Bogen, Schusswaffe, Block oder Fackel, und jedes Werkzeug sieht darin aus wie sein Bild in der Leiste, von Holz bis Eisen. Nachts und unter Tage ist alles in der Hand so dunkel wie die Welt ringsum. Beim Laufen wippt sie, beim Springen bleibt sie zurück, beim Landen federt sie. Das Bild selbst wackelt nie. Von außen hat jede Figur im Sprung und im Fall eine eigene Haltung, deine Leute auch.
  Zum Ausprobieren: Neues Spiel, mit dem Mausrad durch die Leiste drehen, laufen und springen. Mit V siehst du dich von außen.
- [x] **4.8 Scharfe Bilder, erkennbares Eisenerz** (klein) – fertig am 24.12.2026, erledigt mit 4.0
  Ergebnis: Jedes Bild ist 256 Bildpunkte breit (ein Test wacht darüber), Eisenerz ist rostbraun mit dunklen Stahlflächen.
  Zum Ausprobieren: Im Inventar (I) die Erze nebeneinander ansehen.

## Etappe 5 – Oberfläche aus einem Guss

Bauauftrag für 5.1 und 5.3 bis 5.6: `tools/bau/entwurf_5_oberflaeche.md`, so soll es aussehen: `tools/bau/entwurf_5_skizze.jpg`. Schriften, Rahmen und Bilder sofort, die Fenster erst nach 2.7 und 3.1 bis 3.4.

- [x] **5.1 Startbildschirm** (mittel) – fertig am 25.12.2026, unabhängig geprüft, alle Funde behoben
  Ergebnis: Hinter dem Menü steht ein Dorf aus dem eigenen Spiel in der Abendsonne, mit Leuten, die arbeiten, und die Kamera kreist langsam darum. Links stehen Schriftzug und sechs Knöpfe. „Weiterspielen“ nimmt deinen letzten Spielstand und nennt darunter Modus, Klasse, Stufe und Spielzeit. „Neues Spiel“ nimmt den ersten freien Platz. „Spielstände“ zeigt alle drei Plätze, dort kannst du einen auch löschen, nach einer Rückfrage. Neu ist die Seite „Mitwirkende und Lizenzen“. Esc geht von jeder Seite eine zurück. Auf dem Messrechner ohne Grafikkarte baut sich das Dorf in rund fünf Sekunden auf, die Knöpfe gehen sofort. Wie lange es auf deinem PC dauert, steht danach im Bericht des Spiels.
  Zum Ausprobieren: Spiel starten und eine halbe Minute zusehen. Dann „Spielstände“, „Löschen“, und mit Esc zurück.
- [x] **5.2 Vorrat und Dorf auf einen Blick** (klein) – fertig am 24.12.2026, Dauer rund 20 Min.
  Ergebnis: Oben links stehen Zeitalter, Forschungspunkte und Leute in einer Zeile. Darunter steht der Vorrat: je Rohstoff ein Bild mit Zahl, alle 14 in höchstens zwei Reihen. Jeder Rohstoff behält seine Stelle, und was leer ist, fehlt. Ein Test prüft das mit vollem Vorrat auf 1152x648, 1280x720 und 1920x1080.
  Zum Ausprobieren: Spielen und oben links hinsehen. Sobald etwas Neues ins Lager kommt, taucht sein Bild auf.
- [x] **5.3 Schrift, Knöpfe und Regler passen zusammen** (mittel) – fertig am 25.12.2026
  Ergebnis: Alle Fenster sehen aus wie vom eigenen Dorf gebaut: vier Rundhölzer mit Seil, oben ein blaues Tuch mit Name und Bild des Gebäudes. Helle Bretter kann man drücken, Gewähltes ist blau, Erledigtes grün mit Haken, was fehlt orange mit Worten. Jedes Gebäude und jeder Soldat hat ein Bild, Kosten stehen als Bild mit Zahl. Zwei neue Schriften, scharf bis 4K. Der Startbildschirm geht auch mit Pfeiltasten und Enter.
  Zum Ausprobieren: Mit Tab in die Karte, unten über die Häuser fahren, dann eine fertige Kaserne anklicken und auf ein Bild klicken.
- [x] **5.4 Forschung, Rezepte und Lager ohne Schieben** (mittel) – fertig am 25.12.2026
  Ergebnis: Forschung, Magie, Klasse und Ziele sind vier Seiten eines Fensters, alle Kästchen sind auf einen Blick zu sehen, auch bei 110 %. In Werkbank und Schmiede stehen alle 28 Rezepte als Bilder, ein Klick legt die Zutaten blass ins Raster und nennt, was fehlt. Im Lager hat jede Sorte ein Feld mit Bild und Zahl.
  Zum Ausprobieren: R drücken und durch die Reiter klicken, dann an der Werkbank (E) ein Rezept anklicken.
- [x] **5.5 Neues Zeitalter wird gefeiert, Seite „Ziele“** (klein) – fertig am 25.12.2026
  Ergebnis: Beim Aufstieg schließt die Forschung, oben rollt zehn Sekunden lang ein Banner mit dem Namen und drei Dingen auf, die jetzt gehen. Die Seite „Ziele“ (Taste R, vierter Reiter) zeigt alle 25 Ziele in drei Spalten mit Haken, Punkten und Stand („12/50“), acht davon sind neu, darüber noch einmal das Neue im Zeitalter. Die acht neuen Ziele machen den Gegner nicht stärker (nachgemessen über 61 Minuten, ein Lauf je Seite).
  Zum Ausprobieren: R, dann „Aufsteigen“ (100 Holz, 60 Stein, 5 Feuerstein, dazu Steinwerkzeug und Feuer).
- [x] **5.6 Siegfenster mit Bilanz** (klein) – fertig am 25.12.2026, unabhängig geprüft, alle Funde behoben
  Ergebnis: Nach Sieg oder Niederlage siehst du Spielzeit, Zeitalter, Klasse mit Stufe, besiegte Gegner, verlorene Leute und abgebaute Blöcke. Ein Knopf startet gleich die nächste Partie, nach einem Sieg eine Stufe schwerer. Auf dem Startbildschirm zeigt eine kleine Tafel, mit welcher Klasse du auf welcher Stufe schon gewonnen hast (15 Felder). Sie erscheint nach dem ersten Sieg.
  Zum Ausprobieren: Eine Partie auf „Leicht“ gewinnen, dann „Noch eine Partie auf Mittel“ drücken.

## Etappe 6 – Klang

- [x] **6.1 Karte hörbar, Befehle bestätigt** (klein) – fertig am 24.12.2026, Dauer rund 1 Std.
  Ergebnis: In der Karte hörst du dein Dorf arbeiten und kämpfen, so laut wie nötig und beim Herauszoomen leiser (Zoom 10: −27, Zoom 35: −29, Zoom 80: −33 LUFS im Mittel). Auswählen klingt wie ein Tipp auf Holz, ein Befehl wie zwei Holzschläge nach oben, ein Angriffsbefehl wie zwei Trommelschläge mit Klinge. Geht ein Befehl nicht, bleibt er stumm. Die Töne sind gemessen, nicht angehört.
  Zum Ausprobieren: Mit Tab in die Karte, ein paar Leute mit der Maus auswählen und mit der rechten Maustaste losschicken; dann herauszoomen und auf die Arbeit hören.
- [x] **6.2 Umgebungsgeräusche** (mittel) – fertig am 25.12.2026
  Ergebnis: Die Welt ist nie mehr totenstill. Draußen hört man leise Wind und ab und zu einen Vogel, unter der Erde ein dumpfes Rauschen mit seltenen Tropfen, nahe an einem Dorf Feuer und Leute. Das wechselt in 3 Sekunden weich, in der Karte nach der Bildmitte, und schweigt im Esc-Menü. Es hängt am Regler „Geräusche“. Gemessen: −42 LUFS draußen, unter Tage und am Dorf (verlangt: zwischen −50 und −36).
  Zum Ausprobieren: Musik auf 0 stellen, draußen stehen bleiben, dann sechs Blöcke tief graben und danach neben das Hauptlager gehen.
- [x] **6.3 Mehr Musik, Kampfmusik** (mittel) – fertig am 25.12.2026
  Ergebnis: Elf ruhige Stücke (27 Minuten) statt drei, nie zweimal dasselbe hintereinander. Wird in deiner Nähe gekämpft, wechselt die Musik in 2 Sekunden zu einem von drei Kampfstücken, 30 Sekunden nach dem letzten Treffer wird es wieder ruhig. Ob die Stücke passen, entscheidest du beim Hören: Hier sind sie nur gemessen.
  Zum Ausprobieren: Zum Gegner-Dorf laufen und jemanden schlagen, dann 30 Sekunden weglaufen.
- [x] **6.4 Jede Handlung klingt** (mittel) – fertig am 25.12.2026
  Ergebnis: Alles, was die Figur tut, klingt jetzt: springen, aufkommen, danebenschlagen, Bogen spannen und lösen, Block aufheben, Sachen nehmen und ablegen, Rüstung anlegen, herstellen, umwandeln, Fenster und Karte auf und zu. Klopft es dumpf, geht etwas gerade nicht. Wer getroffen wird, ruft; die eigene Figur hat eigene Stimmen. Stumm sind nur Ansicht, Zoom, Vollbild und Speichern.
  Zum Ausprobieren: Inventar öffnen, einen Gegenstand hin- und herlegen, dann draußen springen und mit E ins Leere greifen.

## Etappe 7 – Mehr Spiel

Bauauftrag für 7.2 bis 7.4: `tools/bau/entwurf_7_welt.md`, so soll es aussehen: `tools/bau/entwurf_7_welt_skizze.jpg`, Vorlagen und Landkarten-Werkzeug in `tools/bau/welt/`. Reihenfolge: Bilder, dann die Welt aus einer Zahl, Landschaften und Seen, Pflanzen, Baublöcke, Messen.
Bauauftrag für 7.5 bis 7.11: `tools/bau/entwurf_7_inhalte.md` (zwölf Schritte), so sieht der neue Forschungsbaum aus: `tools/bau/entwurf_7_inhalte_skizze.jpg`, fertige Einträge für die Daten: `tools/bau/entwurf_7_inhalte_daten.json`.

- [x] **7.1 Vorarbeit: das Skript der Leute aufteilen** (groß) – fertig am 25.12.2026
  Ergebnis: Aus einem Skript mit fast 1.200 Zeilen sind drei geworden: Körper und Wege, Befehle und Kampf, Arbeit. Jedes hat höchstens 512 Zeilen. Im Spiel merkst du davon nichts, und das ist nachgewiesen: Dieselbe Partie lief im alten und im neuen Stand Schritt für Schritt genau gleich, auch fünf Minuten lang mit wilden Befehlen. Kein Test musste geändert werden. Das heimgebrachte Holz über 45 Spielminuten weicht um 1,2 % ab (erlaubt: 10 %).
  Zum Ausprobieren: Hier gibt es nichts Neues zu sehen. Alles andere in dieser Etappe wird dadurch sicherer.
- [~] **7.2 Jede Partie eine andere Welt** (mittel) – gebaut am 25.12.2026, unabhängige Prüfung im Spiel steht noch aus
  Ergebnis: Jedes neue Spiel beginnt in einer anderen Gegend. Die Zahl der Welt steht im Menü (Esc). Beim neuen Spiel kannst du sie eintippen und bekommst dieselbe Welt noch einmal, leer lassen heißt: eine neue. Alte Spielstände behalten ihre Welt. Für 1500 Zahlen nachgerechnet: Beide Dörfer haben Platz, Bäume und Erz, der Gegner kommt zu Fuß an.
  Zum Ausprobieren: „Neues Spiel“, bei „Zahl der Welt“ eine 1 eintippen, nach dem Start Tab drücken und die Karte rund 100 Blöcke nach links unten schieben. Dort liegen Wiese, Nadelwald, ein See und ein verschneiter Berg nebeneinander.
- [~] **7.3 Vier Landschaften** (groß, in Teilen) – fertig gebaut am 25.12.2026. Landschaften, Bäume und Seen sind geprüft, die Prüfung der Pflanzen steht noch aus
  Ergebnis: Wiese, Nadelwald, trockenes Sandland und verschneite Höhen gehen ineinander über, jede mit eigenen Bäumen. Dazwischen liegen flache Seen, durch die man watet. Auf der Wiese wachsen hohes Gras und Beete aus Mohn, Glockenblumen und Margeriten, im Nadelwald Farn und Pilze, im Sand dürres Gras, am Ufer Schilf, überall liegen ein paar Steinchen. Sie stehen niemandem im Weg: Man geht und schießt hindurch und baut einfach darüber. Gras, Farn und Schilf geben Stroh. Auf dem Messrechner kosten die Pflanzen höchstens 7 % Rechenzeit (Grenze: 10 %). Alte Spielstände behalten ihre Welt, wie sie war, ohne Pflanzen.
  Zum Ausprobieren: Neues Spiel und einmal rund ums Lager laufen. Ein Klick nimmt ein Grasbüschel weg.
- [~] **7.4 Baublöcke** (mittel) – gebaut am 25.12.2026, unabhängige Prüfung steht noch aus
  Ergebnis: Zehn neue Blöcke machen ein selbst gebautes Haus schön: Bretter, Ziegel, Bruchstein, Fachwerk, Lehmputz, Strohdach, Holzschindeln, Pflaster, Glas und Laterne. Alle entstehen im Inventar, ohne Werkbank. Ziegel, Glas und Laternen brauchen die Forschung „Feuer“. Durch Glas sieht man hindurch, und die Sonne scheint durchs Fenster ins Zimmer. Umbauen kostet nichts: Jeder Block kommt beim Abbauen ganz zurück.
  Zum Ausprobieren: Im Inventar (I) bei den Rezepten unter „Bauen“ aus Brettern und Lehm Fachwerk machen und ein kleines Haus mit Fenster bauen.
- [~] **7.5 Forschung und Vorräte bleiben eine Entscheidung** (mittel) – erster Teil gebaut am 25.12.2026
  Bisher: Forschungspunkte kommen nur noch aus einer Denkerhütte je Dorf, aus Zielen und aus Bronze, Eisen und Kristall. In der Bronzezeit gibt es die erste endgültige Wahl: „Schreiber“ (die Denkerhütte bringt ein Drittel mehr Punkte) oder „Vorarbeiter“ (schneller abbauen und laufen). Der erste Klick fragt nach, der zweite gilt. Nach einer Stunde liegen in einem gespielten Dorf rund 800 statt 1640 Punkte herum, beim Gegner 751 statt rund 2300. Alte Spielstände laden, behalten ihr Zeitalter und auch mehrere Denkerhütten.
  Zum Ausprobieren: In der Bronzezeit R drücken und auf „Schreiber“ oder „Vorarbeiter“ klicken.
  Noch offen: die zweite und dritte Wahl (Eisenzeit, Pulverzeit), lohnende Verwendung für Stein und Lehm (Türme, Burg, neue Häuser), die Grenze von 150 Punkten (nach dem Mittelalter).
  Heute: Ab Minute 20 gibt es Forschungspunkte im Überfluss, am Ende ist immer alles erforscht. Nach einer Stunde lagen im Gegner-Dorf 2.500 bis 5.200 Stein ohne Verwendung.
  Fertig, wenn: Bis Minute 60 nie mehr als 150 Punkte übrig, der Gegner erreicht die Zeitalter höchstens 3 Minuten anders als heute (gemessen). Forschungen in Stufen, an zwei bis drei Stellen eine echte Wahl zwischen A und B, das Fenster sagt warum. Für Stein und Lehm gibt es bis Minute 60 immer eine lohnende Verwendung.
  Hinweis: Die meisten Punkte kommen aus abgelieferten Rohstoffen (`research_value` in `data/items.json`), nicht aus der Denkerhütte. Gemessen wurde bisher nur am Gegner, vorher einmal an einem gespielten Dorf nachmessen.
- [~] **7.6 Wachturm und Tor** (mittel) – der Wachturm ist gebaut am 25.12.2026, das Tor ist in Arbeit
  Bisher: In der Bronzezeit gibt es nach der Forschung „Mauerwerk“ den Wachturm. Er schießt alle zwei Sekunden auf Angreifer im Umkreis von 14 Blöcken. Angreifer nehmen sich zuerst den Turm vor: Solange er steht, bleibt das Lager heil. Der Wächter darin braucht einen Platz im Dorf, darum kann man nicht nur mit Türmen gewinnen. Der Gegner baut sich auch einen.
  Zum Ausprobieren: In der Bronzezeit „Mauerwerk“ erforschen (R) und vor Minute 20 einen Turm neben das Lager stellen.
  Fertig, wenn: Ein Turm schießt auf Angreifer, ein Tor lässt nur eigene Leute durch. Beides kann auch der Gegner bauen. Die Angriffe sind neu gemessen und bleiben schaffbar, aber nicht harmlos.
- [~] **7.7 Jedes Zeitalter gut gefüllt** (groß, je Zeitalter ein Teil) – erster Teil (Rollen der Soldaten) gebaut am 25.12.2026
  Bisher: Jede Einheit ist gegen jemanden gut, und die Kaserne sagt es beim Zeigen. Gemessen bei gleich viel Eisen: Maschinengewehr schlägt Pistole, Pistole schlägt Rakete, je 12 von 12 Kämpfen. Raketen treffen Gebäude doppelt, aber niemanden näher als 6 Blöcke. Wird einer getroffen, wehrt sich der ganze Trupp.
  Zum Ausprobieren: In der Kaserne mit der Maus auf eine Einheit zeigen.
  Noch offen: Schleuderer, Armbrustschütze und Ritter, mehr Forschungen und Häuser für Bronze-, Eisen- und Pulverzeit.
  Fertig, wenn: Jedes Zeitalter hat mindestens 5 Forschungen, 3 Gebäude und 2 Einheiten. Bis Minute 150 kommt im Messlauf mindestens alle 10 Minuten etwas Neues.
- [ ] **7.8 Drei Gegner-Völker** (mittel)
  Fertig, wenn: Drei Völker als Daten, eigener Name, Farbe und Plan (früher Angreifer, Bogenschützen, Schusswaffen). Gleiche Regeln, nichts geschenkt. Messläufe über 60 Minuten zeigen klar verschiedene Truppen.
- [ ] **7.9 Es gibt etwas zu entdecken** (mittel)
  Heute: Bis zum ersten Angriff in Minute 20 passiert nichts Unerwartetes.
  Fertig, wenn: Verlassene Lager mit Vorräten und eine kleine neutrale Gefahr, als Daten. Zwischen Minute 5 und 20 meldet der Messlauf mindestens zwei Ereignisse.
- [ ] **7.10 Sieg durch das Große Portal** (mittel)
  Heute: Gewinnen kann man nur durch Krieg, die Magie führt zu keinem Ende.
  Fertig, wenn: Ein teures letztes Bauwerk muss nach dem Einschalten fünf Minuten stehen bleiben, dann ist gewonnen (Test, auch dass Zerstören es verhindert). Gilt in „Normal“, „Lang“ und als freiwilliges Ziel in der friedlichen Welt. Der Gegner kann es auch.
- [~] **7.11 Mittelalter** (groß, in Teilen) – Vorarbeit gebaut am 25.12.2026
  Bisher: Spielstände merken sich ihr Zeitalter jetzt mit Namen statt mit Nummer. So rutscht niemand zurück, wenn das Mittelalter dazwischenkommt. Im Spiel ist davon noch nichts zu sehen.
  Ziel: Das Zeitalter aus dem Konzept zwischen Eisenzeit und Pulverzeit.
  Fertig, wenn: Es ist so gefüllt wie die anderen (7.7), alte Spielstände laden, die Angriffe sind neu gemessen.

## Etappe 8 – Verkaufsfertig
Zum Schluss alles einmal mit der Verkaufsfassung bedienen (`tools/bauen.sh verkauf`): Bei Fehlern verhält sie sich anders als die Testfassung.

- [ ] **8.1 Englisch** (mittel)
  Fertig, wenn: Jeder sichtbare Text hat einen englischen Eintrag mit denselben Platzhaltern (Test). Bilder aller Fenster auf Englisch: kein deutsches Wort, nichts abgeschnitten. Vorgabe ist die Sprache von Windows. Ein Mensch mit gutem Englisch liest gegen.
  Hinweis: Verkaufen darf man auch ein rein deutsches Spiel, dann fehlen aber die meisten Käufer. Muss vor Verkaufsseite und Probefassung fertig sein.
  Hinweis: Gemessen: Godots eingebaute Probe-Übersetzung zerstört unsere Platzhalter wie `{places}`, also eine eigene kleine, die `{…}` überspringt. Ganze Sätze als ein Eintrag, zuerst eine Fachwort-Liste.
- [x] **8.2 Nachweise vollständig** (klein) – fertig am 24.12.2026, Dauer rund 15 Min.
  Ergebnis: Die Lizenzdatei nennt jetzt auch, was im Voxel-Baustein steckt (LZ4, FastNoise2, FastNoise Lite, meshoptimizer, SQLite), mit einem Test. In `CREDITS.md` steht für Programm, Texte, Bilder, Töne und Musik, ob KI beteiligt war, dazu ein kurzer ehrlicher Satz für die Verkaufsseite auf Deutsch und Englisch. Neue Bilder und Töne werden dort laufend nachgetragen.
  Zum Ausprobieren: `CREDITS.md` öffnen, Abschnitt „Wo KI beteiligt war“.
- [ ] **8.3 Der neue Name überall** (mittel, **wartet auf dich**: Aufgabe A)
  Fertig, wenn: Der alte Name kommt in Spiel, Programm und Beipackdateien nicht mehr vor. Der Speicherordner bekommt einen festen Namen, der nie mehr geändert wird, Stände und Einstellungen aus dem alten werden übernommen (Test).
- [ ] **8.4 Eigenes Programm-Symbol und Startbild** (klein, nach 8.3)
  Fertig, wenn: Ein Prüfprogramm liest Name, Version und Symbol aus der gebauten Windows-Datei. Das Symbol ist auch in 16x16 erkennbar.
- [ ] **8.5 Verkaufsseite vorbereiten** (groß, nach 8.3)
  Fertig, wenn: Text auf Deutsch und Englisch, mindestens fünf Spielbilder ab 1920x1080 mit fünf klar verschiedenen Szenen, ein Film von etwa einer Minute, alle Bildgrößen, die der Laden verlangt (Prüf-Skript). Nichts versprochen, was fehlt.
  Hinweis: Alle Bilder mit Forward+ aufnehmen (`tools/schauen.sh`), sonst stimmen die Farben nicht. Der Film ist erst zum Verkaufsstart Pflicht, die Vorschau-Seite darf ohne ihn online.
  Hinweis: Gemessen: Godots Filmschreiber nimmt die Fenstergröße des Projekts und beachtet `--resolution` nicht, das Ergebnis mit ffmpeg nach H.264 (yuv420p) wandeln. Der Laden schneidet einzelne Sekunden als Vorschau heraus: keine langen schwarzen Strecken und keine reinen Text-Tafeln.
- [ ] **8.6 Kostenlose Probefassung** (mittel, nach 8.1 und 8.3)
  Ziel: Der Anfang bis zum zweiten Zeitalter zum Ausprobieren, mit einem Hinweis auf das volle Spiel. Der Spielstand lässt sich dort weiterspielen.
  Fertig, wenn: Dasselbe Bau-Skript baut beide Fassungen. In der Probefassung endet das Spiel sauber am Ziel (Test). Ein Stand daraus lädt im vollen Spiel (Test).

## Nur du kannst das
Der Agent bereitet vor, entscheiden und unterschreiben musst du.

- [ ] **A Neuer Name.** Der jetzige erinnert an zwei Spielreihen desselben Konzerns. Vor der Verkaufsseite ändern, jetzt kostet es fast nichts.
- [ ] **B Dein Claude-Tarif.** Die Bedingungen für Privatkunden in Europa erlauben nur nicht-geschäftliche Nutzung, überlassen dir aber die Rechte an den Ergebnissen. Beim Anbieter schriftlich nachfragen, was für dich gilt, möglichst bald.
- [ ] **C Gewerbe, Steuer, Sozialversicherung.** Wirtschaftskammer, SVS und Steuerberater fragen, bevor der erste Euro kommt. Im selben Gespräch: Produkthaftung für Software (in Österreich ab April 2027 geplant) und das EU-Cybergesetz.
- [ ] **D Verkaufskonto.** 100 Dollar je Spiel, dazu Mehrwertsteuer. Ab Zahlung mindestens 21 Tage Wartezeit, die Steuerprüfung dauert bis zu 30 Tage, die Vorschau-Seite muss mindestens zwei Wochen online sein. Erst zahlen, wenn der Name feststeht.
- [ ] **E Nach jeder Etappe selbst spielen.** Ob es Spaß macht, gut klingt und flüssig läuft, kann der Agent nicht beurteilen.
- [ ] **F Drei bis fünf Fremde spielen lassen,** zwei Stunden ohne Hilfe: einmal nach Etappe 2, mit anderen Leuten noch einmal vor dem Verkauf. Noch nie hat jemand Fremdes das Spiel gespielt.
- [ ] **G Titelbild und Schriftzug** am besten von einem Zeichner, erst wenn der Name feststeht.
- [ ] **H Leistungs-Probe starten** (geht jetzt): Doppelklick auf „Leistung_testen.bat“ in der ZIP, auf deinem PC und auf einem schwachen Laptop, die Textdateien in den Chat ziehen. Daraus entstehen die Mindestanforderungen.
- [ ] **I Unter Windows ausprobieren** (nach 2.2): Vollbild, Alt+Tab, zweiter Bildschirm. Und eine E-Mail-Adresse nennen, an die Käufer Fehler melden.
- [ ] **J Messe für Probefassungen.** Steam zeigt dort eine Woche lang neue Spiele, jedes Spiel darf nur ein einziges Mal mitmachen. Nächster Termin 14. bis 21. Juni 2027 (Anmeldung bis 25. April), danach Oktober 2027. Lieber den späteren nehmen als mit etwas Halbfertigem antreten.
- [ ] **K Mit Kopfhörern anhören** (mit der nächsten Windows-Version): Alle Töne sind gemessen, gehört hat sie noch niemand. Drei Stellen: im Gegner-Dorf mit dem Schwert zuschlagen (klingen die Stimmen echt?), der Wechsel zur Kampfmusik und nach 30 Sekunden zurück (passt die Stimmung?), Musik auf 0 und eine Minute draußen, dann neben dem Hauptlager stehen (stören Vögel oder Knistern?).
- [ ] **L Wer steht unter „Mitwirkende“?** Dort steht jetzt „Idee, Regeln und Leitung: der Entwickler dieses Spiels“ und „Programm, Texte und Grafiken: mit Hilfe einer KI nach seinen Vorgaben“. Sag vor dem Verkauf, ob dein Name hinein soll. Den Satz zur KI rate ich dir zu lassen: Auf Steam musst du es ohnehin angeben.

## Ideen
Vorschläge des Agenten, noch nicht freigegeben.

- **Treffer am Gebäude besser sehen:** Ein Faustschlag nimmt dem Lager 2 von 3200 Leben, der Balken wirkt lange voll. Er hat keinen Hintergrund und schrumpft zur Mitte, man sieht nicht, wie viel fehlt.
- **Reparieren als Anteil:** Große Heilung (60) und „Alle anpacken“ (100) bringen einem Lager nur noch 2 bis 3 % statt 20 bis 33 %.
- **Eigenes Lager direkt vor dem Gegner-Dorf:** Wer sein erstes Lager dort baut, steht nach jeder Niederlage sofort wieder vor dem Gegner. Gerechnet (nicht gemessen) gewinnt der Magier so in Minute 10 bis 14, trotz Anführer. Möglich wäre: Steht das Hauptlager näher als 80 Blöcke am Gegner, geht es nach einer Niederlage am Startpunkt weiter.
- **Aus der Ferne unantastbar:** Wer aus mehr als 34 Blöcken auf das Gegner-Dorf schießt (Gewehre reichen 60 bis 90 Blöcke, der Pfeilregen 40), den greift dort niemand an.
- **Auf drei Blöcken Erde sicher:** Nahkämpfer erreichen eine Figur auf einer drei Blöcke hohen Säule nicht. Nur Schützen und der Anführer treffen sie.
- **Anführer zielt voraus:** Ein Schütze, der ständig seitwärts ums Gegner-Lager kreist und dabei schießt, wird kaum getroffen (0 bis 2 Treffer je Minute). Seit der Pfeilfächer an Gebäuden nur die Hälfte anrichtet, braucht er dafür mindestens 20 Minuten. Mit 300 Pfeilen und zwei Bögen dauert die Belagerung knapp 9 Minuten, so viele Pfeile hatte beim Messen aber niemand vor Minute 10 beisammen. Möglich wäre: Der Anführer läuft ihm in den Weg und wirft dorthin, wo er gleich sein wird. Nur schneller laufen oder weiter werfen reicht nicht (gemessen).
- **Häuser halten Schüsse auf:** Bogen- und Gewehrschützen schießen durch Gebäude, auf beiden Seiten. Echter wäre es, wenn Häuser Schutz böten. Beim Messen verlor das eigene Dorf dann aber viel öfter (5 statt 10 von 10 nachgestellten Angriffen abgewehrt), die Schützen müssten vorher lernen, sich besser aufzustellen.
- **Seltener Abbruch mitten im Spiel:** Einmal in rund 60 langen Messläufen brach das Spiel mitten in der Partie ab („corrupted double-linked list“, Code 134). Die Ursache ist unbekannt, wahrscheinlich liegt sie in der Engine oder in Voxel Tools. Klären ließe sich das nur mit vielen Dauerläufen. Das Spiel speichert alle fünf Minuten von selbst, mehr geht dabei nicht verloren.
- **Esc wirkt sofort:** Zeigt die Maus im Inventar auf einen Gegenstand und sein Hinweistext ist zu sehen, schließt das erste Esc nur den Text, erst das zweite das Fenster (nachgestellt, betrifft alle Fenster mit Hinweistexten). An den Bauknöpfen ist das seit 1.2 gelöst.
- **Angreifer wehren sich nicht:** Schlagen die Soldaten des Gegners auf ein Gebäude ein, beachten sie niemanden, der sie dabei angreift. Eigene Soldaten wehren sich seit 1.1b zuerst. Beim Gegner würde das die Angriffe schwerer machen, sie müssten neu abgestimmt werden.
- **Folgende rücken der Kamera aus dem Bild:** Mit fünf oder mehr Leuten im Gefolge stehen in der Schulter-Sicht oft große Köpfe direkt vor der Kamera (gemessen: 12 % der Zeit). Möglich wäre: Wer der Kamera zu nah kommt, wird durchscheinend.
- **Karte im Wald:** Ganz nah herangeholt steckt die Kamera manchmal in einer Baumkrone. Sie könnte dann etwas höher bleiben.
- **Lederbeutel und Rucksack nützen nichts:** Beide Bilder und die Felder dafür (`extra_slots` in `data/items.json`) gibt es, aber kein Rezept, und mehr Platz bringen sie auch nicht. Möglich wäre: in der Werkbank aus Leder herstellen, sechs und zwölf Felder mehr. Dafür fehlt noch das Leder.
- **Noch mehr Leute flüssig:** Eine Person besteht aus 13 einzeln gezeichneten Teilen. Zu einem Teil zusammengefasst, zeichnet die Grafikkarte ein Dorf mit 200 Leuten deutlich leichter. Lohnt erst, wenn die Leistungs-Probe auf deinem PC zeigt, dass die Grafikkarte bremst.
- **Gelände in größeren Stücken:** Das Gelände wird in Würfeln von 16 Blöcken gezeichnet. Mit 32 wären es viel weniger Einzelteile, dafür dauert jeder abgebaute Block etwas länger. Auch das erst nach der Leistungs-Probe.
- **Genaue Fehlerberichte auch in der Verkaufsfassung:** Mit einer Einstellung (`always_track_call_stacks`) nennt auch die kleine Fassung im Bericht Datei und Zeile. Kostet auf dem Messrechner etwa 5 % Rechenzeit.
- **Speichern auf einem anderen Platz, Spielstände benennen:** Eine Partie speichert immer auf ihrem eigenen Platz, und „Löschen“ räumt immer den ganzen Platz, auch das vorige Spiel. Denkbar wäre: auf einen anderen Platz speichern, nur eines der beiden Spiele löschen, Namen vergeben.
- **Schnellerer erster Start:** Beim allerersten Start muss die Grafikkarte die Farb- und Lichtprogramme übersetzen. Godot kann das beim Bauen der Windows-Version vorwegnehmen (Einstellung „Shader Baker“, dafür muss das Bau-Werkzeug mit Bildschirm laufen). Lohnt sich nur, wenn der Start auf deinem PC spürbar dauert: Im Bericht des Spiels steht „Das Dorf ist nach … s zu sehen“.
- **Tab bei offenem Fenster:** Heute schließt Tab nur das Fenster, erst der zweite Druck öffnet die Karte. Beides in einem wäre flüssiger.
- **Werkzeug zerbrochen:** Die Holz-Spitzhacke hält 60 Blöcke. Danach sagt niemand, dass man eine neue braucht.
- **Angeschlagene Häuser rauchen:** Ab halbem Leben steigt dunkler Rauch auf, so sieht man auch in der Karte, wo es brennt.
- **Der Anführer fällt langsamer:** mit eigenem Hornstoß, damit man den großen Moment nicht verpasst.
- **Zweite Hand an Bogen und langen Waffen:** In der Ich-Sicht hält heute nur die rechte Hand die Waffe.
- **Rohstoffe je Landschaft** (zu 7.3 und 7.9): im Gebirge mehr Eisen, im Sand mehr Kupfer. Dann lohnt sich das Wandern.
- **Geräusche je Landschaft** (zu 7.3): Grillen im Sandland, Wind auf den Höhen, Frösche am See.
- **Belagerungswerkstatt** (zu 7.11): ein Katapult für das Mittelalter, falls Mauern beliebt werden.
- **Nachbarn mit Gesicht** (zu 7.8): Der Anführer jedes Volkes sagt beim ersten Angriff einen eigenen Satz.
- **Räuber merken sich dich** (zu 7.9): Wer ihr Lager ausräumt, bekommt später Besuch.

## Erledigt
