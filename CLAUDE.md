# CLAUDE.md – Projektregeln

Das Spielkonzept steht in `GAME_DESIGN.md`. Lies es vor jeder größeren Aufgabe.
Was als Nächstes gebaut wird, steht in `FAHRPLAN.md`, wie der Code aufgebaut ist, in `TECHNIK.md`.

## Über mich
Ich bin kein Programmierer, sondern Elektriker. Erkläre Entscheidungen kurz und verständlich auf Deutsch.
Sag mir ehrlich, wenn etwas eine schlechte Idee oder viel Aufwand ist.

## Technik
- Engine: **Godot 4** – Version **4.7.2 + Voxel Tools 1.7** (godot_voxel Release v1.7)
- Sprache: **GDScript mit Typangaben** (`var speed: float = 5.0`)
- Voxel-Welt: Zylann **godot_voxel** (vorkompilierte Godot-Version von der Releases-Seite)
- Godot-MCP ist eingerichtet: Projekt selbst starten und Fehlerausgabe lesen, bevor du "fertig" sagst.

## Plattform: PC (Windows)
- Ziel ist ein PC-Spiel mit Maus und Tastatur. Kein Handy-Export, keine Touch-Steuerung.
- Renderer: "Forward+".
- **Jede Eingabe über Godot-Input-Actions** (`InputMap`), nie direkt auf Tasten oder Mausbuttons prüfen
  (damit Tasten belegbar sind und später ein Gamepad dazukommen kann).
- Grafik-Einstellungen (Sichtweite, Einheitenlimit, Effekte) in `data/settings.json`, nicht fest im Code.

## Grundregel: Inhalte sind Daten, nicht Code
Alle Spielinhalte stehen in `data/` als JSON. Code liest sie nur ein.
- `data/blocks.json` – Blöcke (Zeitalter, Härte, benötigtes Werkzeug mit Art und Stufe, Drop, Textur aus `assets/blocks/`,
  Material für den Ton: `"sound"`)
- `data/ages.json` – Zeitalter und Aufstiegskosten
- `data/techs.json` – Forschungen (Kosten, Voraussetzungen, Effekte)
- `data/units.json`, `data/buildings.json` (Aussehen: `"model"` nennt ein Modell aus `assets/units/` bzw. `assets/buildings/`;
  was ein Gebäude bringt, steht beim Zeigen auf den Bauknopf: `"description"`, Zahlen darin als Platzhalter wie `{places}`;
  Fernkampf: `"ranged"`, Waffe in der Hand: `"weapon"` aus `assets/weapons/`, Größe des Mündungsfeuers: `"flash"` bei `"ranged"`,
  Länge des Geschosses: `"length"`; ist das Geschoss dasselbe Modell wie die Waffe, wird es geworfen. Anführer: `"leader"`,
  Höhe der Figur: `"height"`, Erfahrung für den Sieger: `"worth"`)
- `data/enchantments.json` – Verzauberungen (für welche Gegenstände, Stufen, Effekte, Kosten)
- `data/settings.json` – Grafik-Einstellungen (Sichtweite, Einheitenlimit, Effekte), Abstand des automatischen Speicherns,
  Vorgaben für Lautstärke und Musik, Ladebild
- `data/sounds.json` – Töne (Dateien aus `assets/sounds/`, Lautstärke, Tonhöhe, Hörweite, Mindestabstand)
- `data/items.json` – Gegenstände (Name, Stapelgröße, Farbe, Bild, welcher Block gesetzt wird, Rucksack-Felder;
  bei Werkzeug und Waffen: Art, Stufe, Haltbarkeit, Wirkung, Modell in der Hand aus `assets/weapons/`; bei Schusswaffen `"ranged"`: Munition, Schaden, Pause,
  Dauerfeuer, Reichweite, Explosion)
- `data/recipes.json` – Rezepte zum Herstellen (Muster im Raster, Ergebnis, nötiges Gebäude, nötige Forschung)
- `data/player.json` – Grundwerte der Figur (Felder in Schnellleiste/Inventar, Abbau-Tempo, Reichweite, Modell)
- `data/classes.json` – Klassen der Figur (Grundwerte, Figur-Modell, Start-Ausrüstung, Klassenbaum mit Fähigkeiten und Verbesserungen;
  Bild einer Fähigkeit: `"icon"` aus `assets/abilities/`), Stufen, Erfahrung, Energie, Kosten fürs Umlernen
- `data/ai.json` – das Gegner-Volk (Name, Farbe, Lage des Dorfes, Start-Gebäude, Anführer, Bauplan, Angriffe)
- `data/work.json` – wie freie Dorfbewohner entscheiden (Wunsch-Vorrat, Suchumkreis, Treppentiefe, Flucht)
- `data/world.json` – die Welt (wie dicht Bäume stehen, wie schnell sie nachwachsen)
- `data/modes.json` – Spielmodi (Name, Ziel, Tempo-Faktoren, mit oder ohne Gegner)
- `data/difficulties.json` – Schwierigkeitsgrade (Name, Beschreibung, Faktoren auf Zahlen in `data/ai.json`: sie ändern nur den Gegner)

Spielstände liegen nicht im Projekt, sondern im Benutzerordner (`user://saves/`, drei Plätze).
Neue Blöcke in `blocks.json` **immer ans Ende** setzen: das Gelände merkt sich Blöcke als Nummer in dieser Reihenfolge,
umsortierte oder gelöschte Blöcke machen alte Spielstände unbrauchbar (sie werden dann mit Meldung abgelehnt).

Neue Inhalte (Block, Forschung, Zeitalter, Verzauberung) = **nur Daten ergänzen**.
Wenn dafür Code geändert werden muss, sag mir vorher warum (außer der Punkt steht freigegeben im Fahrplan, siehe unten).

Effekte von Forschung und Verzauberung werden einheitlich als Werte-Änderungen beschrieben, z. B.
`{"stat": "mining_speed", "op": "mul", "value": 1.25}` – so braucht nicht jede neue Forschung eigenen Code.

## Ordnerstruktur
```
data/        Spielinhalte (JSON)
scenes/      .tscn Szenen
scripts/     GDScript, nach Bereich: world/, player/, units/, buildings/, research/, magic/, ui/, ai/
assets/      Modelle, Texturen, Sounds
tests/       Selbsttests (saves/: alte Spielstände, die immer ladbar bleiben müssen)
tools/       Werkzeuge zum Prüfen, Ansehen, Messen und Bauen (gehören nicht zum Spiel)
```

## Arbeitsweise
- Eine Aufgabe nach der anderen, kleine Schritte. Nach jedem Schritt muss das Spiel starten.
- Nicht ständig fragen: Was im Fahrplan steht oder ich im Chat verlange, wird gebaut. Offenes entscheidest du selbst und hältst es unter
  „Entscheidungen“ im Fahrplan fest (was, warum, wie man es zurückdreht). Gefragt wird nur bei „Nie ohne mich“ (unten).
- Keine Features einbauen, die ich nicht verlangt habe. Ideen als Vorschlag am Ende nennen.
- Neue Logik (z. B. Forschungsbaum, Verzauberung, Rohstoffe) bekommt einen kleinen Test in `tests/`.
- Am Ende jeder Aufgabe: kurz sagen, was geändert wurde und wie ich es im Spiel ausprobiere.
- Git-Commit-Nachricht auf Deutsch vorschlagen.
- Vor „fertig“: `tools/pruefen.sh` muss GRÜN sein.

### Selbstständig weiterbauen (`/weiterbauen`)
- `/weiterbauen` arbeitet `FAHRPLAN.md` ab, bis nichts mehr offen ist. Das Team steht in `.claude/agents/`, der Ablauf in `.claude/skills/weiterbauen/`.
- Ein Punkt in `FAHRPLAN.md` (nicht unter „Ideen“) ist von mir freigegeben. Dafür brauchst du kein OK, auch nicht für Code.
- Arbeitszweig ist `claude/dreamy-mayer-0rnj8m`. Dorthin darfst du geprüfte Stände immer übertragen, nie mit Force-Push.
- Sage ich im Chat, was mir am Spiel nicht gefällt, schreib es unter „Rückmeldungen“ in den Fahrplan.
- Neue Ideen kommen nur unter „Ideen“ und warten auf mich.
- Nie ohne mich: Geld ausgeben, Konten anlegen, etwas veröffentlichen, den Namen ändern, alte Spielstände unbrauchbar machen.

## Nicht verwenden
Keine Namen, Grafiken, Sounds oder Texte aus Minecraft oder Age of Empires.
Nur Assets mit freier Lizenz (z. B. Kenney, CC0) und Code mit MIT-/ähnlicher Lizenz übernehmen.
