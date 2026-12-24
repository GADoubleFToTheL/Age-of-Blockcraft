---
name: steam-verkaufsseite
description: Entwirft und prüft alles für die Steam-Seite, also Kurztext, Beschreibung, Bildauswahl, Kapselbilder in allen Größen und Trailer (Plan, Aufnahme, Prüfung der Datei). Nutzen für Fahrplan-Punkte rund um Laden, Werbebilder, Trailer. Nicht zum Hochladen oder Veröffentlichen und nicht für Texte im Spiel.
---

# Steam-Verkaufsseite

Drei Teile, je ein Ordner mit `ablauf.md`, `references/` und `scripts/`. Englisch, die Regeln unten gehen vor.

## So gilt das bei uns

- **Nie ohne den Besitzer:** Konto bei Steam, Geld (Gebühr, Künstler, Musik), Hochladen, Veröffentlichen, den Namen ändern. Alles andere fertig machen, der Rest kommt im Fahrplan unter „Nur du kannst das“.
- **Vorgaben von Valve vor Gebrauch frisch nachsehen** (partner.steamgames.com, Adressen in den `sources.md`). Größen, Fristen und Regeln hier sind abgeschrieben und können veraltet sein. Geht das Nachsehen nicht, im Bericht „nicht frisch geprüft“ schreiben. **Nicht bestätigt sind:** Seitenhintergrund 1438 x 810, App-Symbol 184 x 184, Event-Bild 800 x 450 und „mindestens 5 Bilder“. Die Skripte rechnen trotzdem mit diesen Zahlen.
- **Keine Rückfragen:** Fehlende Angaben selbst entscheiden und festhalten. Nur versprechen, was im Spiel ist; jede Zahl nachzählen.
- **Bilder** aus dem echten Spiel mit `tools/schauen.sh`. Kein Foto, kein fremdes Logo, keine Namen anderer Spiele.
- **Trailer aufnehmen:** Godots Filmschreiber (`--write-movie`) nimmt die Fenstergröße des Projekts und ignoriert `--resolution`. Größe in einer Arbeitskopie einstellen.
- **Ordner:** Der Text nennt `launch/`. Dort gehört eine leere `.gdignore` hinein, sonst liest Godot die Bilder ins Spiel ein.
- **Texte prüfen:** Die Wortlisten in `check_store_assets.py` (Spielart, Tätigkeiten, Zeitangaben) sind **englisch**. Bei deutschem Text sagen Warnungen und „bestanden“ dazu nichts. Englisch ist auf Steam die Pflichtfassung.
- **KI angeben:** Texte und Bilder, die ein KI-Programm gemacht hat, fragt Valve im „Content Survey“ ab. Für den Besitzer als Punkt aufschreiben.

| Lage | Datei lesen |
|---|---|
| Kurztext, Beschreibung, Bildauswahl, Sprachen, Systemanforderungen, Fristen, Ablehnung durch Valve | [seite/ablauf.md](seite/ablauf.md), Regeln und Vorlagen: [seite/references/page-rules.md](seite/references/page-rules.md) |
| Kapselbilder: Größen, was darauf darf, aus einem Hauptbild alle Größen machen, Blinzel-Probe | [kapseln/ablauf.md](kapseln/ablauf.md), Größen: [kapseln/references/sizes.md](kapseln/references/sizes.md) |
| Auftrag für einen Künstler (nur wenn der Besitzer einen bezahlt) | [kapseln/references/art-brief.md](kapseln/references/art-brief.md) |
| Trailer planen, Szenenliste, Aufnahme, fertige Datei prüfen | [trailer/ablauf.md](trailer/ablauf.md) |
| Aufbau in Sekunden je Trailer-Art | [trailer/references/beat-sheets.md](trailer/references/beat-sheets.md) |
| Aufhänger finden, Schrifttafeln, Schnitt, Prüfliste | [trailer/references/trailer-craft.md](trailer/references/trailer-craft.md) |
| Dateiformat und Bitrate | [trailer/references/export-specs.md](trailer/references/export-specs.md) |

Verweise wie `references/…` in einem `ablauf.md` meinen den eigenen Ordner. Reihenfolge, wenn alles fehlt: erst Kurztext und Aufhänger, dann Bilder, dann Kapseln, dann Trailer.

## Skripte

Nur Python und ffmpeg, nichts geht ins Netz. Aufruf aus dem Projektordner, Beispiele im jeweiligen `ablauf.md`.

| Skript | prüft oder macht |
|---|---|
| `seite/scripts/check_store_assets.py` | Bildgrößen, Kurztext, Beschreibung, Dateigrößen |
| `kapseln/scripts/capsules.py` | `check`, `make` (alle Größen aus Hauptbild und Schriftzug), `preview` (Blinzel-Probe) |
| `trailer/scripts/check_trailer.py` | Format, Bildrate, Bitrate, Lautheit, Schwarzbild und Stille am Anfang |
