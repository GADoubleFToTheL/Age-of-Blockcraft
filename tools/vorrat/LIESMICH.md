# Material-Vorrat

Freie Bilder, Modelle, Töne und Musik, geprüft am 22.12.2026. Alles **CC0**: frei verwendbar, auch verkauft und verändert.
Gehört nicht zum Spiel (Godot übersieht `tools/`). Was gebraucht wird, nach `assets/` kopieren und die Quelle eintragen:
Bilder und Modelle in `CREDITS.md`, Töne zusätzlich je Datei in `assets/sounds/quellen.txt`.

Erst ansehen, dann nehmen: In den Kenney-Paketen liegt zu jedem Modell ein Bild in `Previews/`, dazu `Preview.png` und `Sample.png`.
Auspacken in den Arbeitsordner, nicht ins Projekt: `unzip -q tools/vorrat/kenney_castle-kit.zip -d <ordner>`.

## Bilder und Modelle (Kenney, Lizenztext liegt in jedem Paket)

| Datei | Inhalt | Gut für |
|---|---|---|
| `kenney_castle-kit.zip` | Türme, Mauern, Tore, Fahnen, Belagerungsgerät, Bäume, Felsen | Wachturm, Tor, Mittelalter |
| `kenney_fantasy-town-kit.zip` | Hausteile, Dächer, Marktstände, Laterne, Zäune, Hecken, Brunnen, Mühlen, Wege | Dorf, Mittelalter, Nachtlicht |
| `kenney_retro-medieval-kit.zip` | Fachwerk, befestigte Mauern und Türme, Stege, Fässer, Kisten | Mittelalter, verlassene Lager |
| `kenney_survival-kit.zip` | Zelte, Lagerfeuer, Werkbänke, Werkzeug, Kisten, Felsen, Gras, Bäume (auch Herbst), Wegweiser | Steinzeit, Landschaft, verlassene Lager |
| `kenney_blocky-characters.zip` | 18 Figuren mit je 27 Bewegungen | Einheiten, Kleidung |
| `kenney_mini-characters.zip` | kleine Figuren, Schwert, Speer, Bogen, Pfeil, zwei Schilde | Waffen in der Hand |
| `kenney_blaster-kit.zip` | 18 Schusswaffen, Granaten, Kisten | Pulverzeit |
| `kenney_voxel-pack.zip` | Blockbilder (Sand, Schnee, Eis, Ziegel, Glas, Holz, Erze), Gegenstände, Wildschwein, Fuchs, Sonne, Mond, Wolken | Landschaften, Baublöcke, Himmel, Tiere |
| `kenney_ui-pack-adventure.zip` | Fenster, Knöpfe, Rahmen, Balken, Mauszeiger, auch als SVG | Oberfläche |
| `kenney_particle-pack.zip` | Rauch, Funken, Staub, Feuer, Licht (weiß auf durchsichtig) | Treffer, Einsturz, Fackel |

## Töne

| Datei | Inhalt | Urheber, Seite |
|---|---|---|
| `kenney_interface-sounds.zip` | 100 Klicks, Bestätigungen, „geht nicht“ | Kenney, opengameart.org/content/interface-sounds |
| `kenney_rpg-sounds.zip` | 51: Holz hacken, Türen, Stoff, Leder, Münzen, Metall, Klinge, Schritte | Kenney, opengameart.org/content/50-rpg-sound-effects |
| `rubberduck_100-cc0-sfx.zip` | 100: Schläge, Holz, Metall, Papier, Tür, Glocke, Explosion | rubberduck, opengameart.org/content/100-cc0-sfx |
| `rubberduck_100-cc0-sfx-2.zip` | 100: Luft, Schritte, Steine, Holz, Donner, Schleifen für Wasser und Maschine | rubberduck, opengameart.org/content/100-cc0-sfx-2 |
| `rubberduck_80-cc0-rpg-sfx.zip` | 80: Klingen, Zauber, Feuer, Steine, Tiere (Schmerz, Tod) | rubberduck, opengameart.org/content/80-cc0-rpg-sfx |
| `rubberduck_25-bang-firework.zip` | 25: Knall, Kanone, Schuss | rubberduck, opengameart.org/content/25-cc0-bang-firework-sfx |
| `fantozzi_schritte.zip` | 12 Schritte auf Sand und Stein | Fantozzi, aufbereitet von qubodup, opengameart.org/content/fantozzis-footsteps-grasssand-stone |
| `haeldb_rufe.zip` | 62 Männerrufe und Schmerzlaute (in OGG umgewandelt) | HaelDB, opengameart.org/content/male-gruntyelling-sounds (wahlweise OGA-BY 3.0 oder CC0, genutzt unter CC0) |
| `klang/voegel_und_wind.ogg` | 84 s Vögel und Wind | Spring, Vogelstimmen von isaiah658, syncopika, pauliuw, opengameart.org/content/birds-and-wind-ambient-birds-wind-and-synth |
| `klang/wald.ogg` | 45 s Wald, sehr leise aufgenommen | TinyWorlds, opengameart.org/content/forest-ambience |

Aus diesen Aufnahmen mischt `python3 tools/klang/mischen.py <ordner> [ton …]` die Töne fürs Setzen, Steinklopfen, eine Explosion und alle Handlungen der Figur immer wieder gleich,
`python3 tools/klang/umgebung.py <ordner>` die Dauerschleifen der Umgebung.
Einfache Klänge (Grillen, Höhle, Feuerknistern, Hörner, Glocken) lassen sich auch selbst berechnen, so entstanden schon `raid`, `heal` und `horn`.

## Musik (18 Minuten ruhig, 5 Minuten Kampf)

Titel, Urheber und Seite stehen auch in jeder Datei.

| Datei | Stück | Urheber | Seite: opengameart.org/content/… |
|---|---|---|---|
| `musik/ruhig_kings_feast.ogg` | Medieval: King's Feast, 130 s | RandomMind | medieval-kings-feast |
| `musik/ruhig_market_day.ogg` | Medieval: Market Day, 140 s | RandomMind | medieval-market-day |
| `musik/ruhig_minstrel_dance.ogg` | Medieval: Minstrel Dance, 139 s | RandomMind | medieval-minstrel-dance |
| `musik/ruhig_bards_tale.ogg` | Medieval: The Bard's Tale, 159 s | RandomMind | medieval-the-bards-tale |
| `musik/ruhig_lament.ogg` | Fantasy: Lament for a Warrior's Soul, 163 s | RandomMind | fantasy-lament-for-a-warriors-soul |
| `musik/ruhig_grasslands.ogg` | GrassLands Theme, 164 s | DST | grasslands-theme |
| `musik/ruhig_town_theme.ogg` | Town Theme RPG, 97 s | cynicmusic | town-theme-rpg |
| `musik/ruhig_field_of_dreams.ogg` | The Field Of Dreams, 85 s | pauliuw | the-field-of-dreams |
| `musik/kampf_medieval_battle.ogg` | Medieval: Battle, 79 s | RandomMind | medieval-battle |
| `musik/kampf_battle_theme_a.ogg` | Battle Theme A, 96 s | cynicmusic | battle-theme-a |
| `musik/kampf_final_battle.ogg` | The Final Battle, 146 s | skrjablin | the-final-battle |

## Fehlt etwas?

1. Selbst zeichnen, bauen oder berechnen.
2. Sonst eine Seite suchen, die Programmen das Laden erlaubt: erst `robots.txt` lesen. Schriften mit SIL Open Font License gibt es auf `raw.githubusercontent.com/google/fonts`.
3. **opengameart.org und kenney.nl verbieten es KI-Programmen (`robots.txt`), dort lädt der Agent nichts.** Das macht der Besitzer von Hand: ihm den Link nennen,
   er lädt die Datei auf GitHub in diesen Ordner („Add file“, „Upload files“, höchstens 25 MB je Datei).

Jede neue Datei bekommt hier eine Zeile mit Urheber, Lizenz und Seite.
