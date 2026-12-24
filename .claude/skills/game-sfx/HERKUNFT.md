# Herkunft

- Projekt: GhazaGG/Game-Sound-Effect-for-Claude, Ordner `skills/game-sfx`
- Commit: c633dbbc40e5e95c8072047f7965b70d58c54986
- Lizenz: MIT, Copyright (c) 2026 GhazaGG (siehe `LICENSE`)
- `ucs_catids.tsv`: Universal Category System v8.2.1, laut Kopfzeile gemeinfrei. `scripts/sfx.py` prüft damit das Feld `ucs` der Rezepte.

## Geändert
- Weggelassen: `scripts/freesound.py` (Netz, Schlüssel), alle Probe-WAVs, die Rezepte `hoof_dirt_foley`, `horse_gallop`, `horse_gallop_cartoon` (das Muster des ersten steht in `references/material.md`), Tests, Beispiele, Webseite.
- `SKILL.md` von 543 Zeilen gekürzt, Einzelheiten nach `references/` verschoben, Fragen an den Benutzer und Anhören durch Messen, Berichten und eine Hörseite je Etappe ersetzt. Teile für Unity, Unreal, Web, Handy, Konsole, UCS-Dateinamen und Untertitel-CSV gestrichen. Pfade auf unser Projekt umgeschrieben.
- Überschrift „approved by ear“ bei Regen, Wind, Feuer, Wasser berichtigt: Der Text darunter sagt, sie seien nur gemessen.
- `scripts/review.py`: zwei Hinweise zu Safari und iPhone entfernt. Übrige Skripte unverändert.
- `templates/SOUND_STYLE.md`: Engine und Ordner eingetragen.
