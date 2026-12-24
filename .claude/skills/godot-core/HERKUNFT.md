# Herkunft

- Projekt: `EL4CTEO/godot-skills`, Ordner `skills/godot-core`
- Commit: `8da5d1602949421bc4d01958a8382d0a3801976a`
- Lizenz: MIT, Text in `LICENSE`
- Urheber: Copyright (c) 2026 EL4CTEO
- Übernommen am 2026-12-24, geändert von Claude Code für Age of Blockcraft. Eine NOTICE-Datei für diesen Teil gibt es nicht.

## Gekürzt und geändert
- Kopf und Abschnitt „So gilt das bei uns“ auf Deutsch neu, Verweise auf Nachbar-Skills, die wir nicht haben, entfernt.
- Weggelassen: `run_godot.py` (verwirft Fehler aus dem C++-Teil, maßgeblich ist `tools/pruefen.sh`), `scene_edit.py` und `scene_edit.gd` (enthält einen Ausdrucks-Auswerter, Szenen ändern wir als Text), damit auch die Prüfschleife und die Hinweise zum offenen Editor.
- `api_lookup.py`: Nachladen aus dem Netz (`git clone`, `raw.githubusercontent.com`) entfernt, `fetch_official_docs()` gibt immer `[]` zurück.
- `_godotx.py`: sucht die Engine zuerst über `GODOT_PATH`, unbenutzte Versionsangabe entfernt.
- Texte von 4.8 auf 4.7.2 umgestellt: Abschnitt über 4.8 durch eine kurze Liste „gibt es bei uns nicht“ ersetzt, Zeilen nur zu 4.8, C#, Android, 2D, macOS und Touch gestrichen.
