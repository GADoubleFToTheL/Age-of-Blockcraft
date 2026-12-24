# Herkunft

- Projekt: cjdum/claude-gamedev-skills, Ordner `skills/game-audio`
- Commit: fcf144901646b260d563c5205c39ae76fa9b1cef
- Lizenz: MIT, Copyright (c) 2026 cjdum (siehe `LICENSE`)

## Geändert
- Alles zu ElevenLabs gestrichen (Abschnitt 7 der `SKILL.md`, erster Teil von Kapitel 6, Beschreibung, Einzelverweise), ebenso Csound und Web-Export. Kapitel 6 heißt jetzt `06-synthesis.md`; der Arbeitsablauf je Ton daraus ist geblieben.
- Kapitel 5 und 7 berichtigt: Aufnehmen mit `--headless` geht in Godot 4.7.2 (bei uns gemessen), nur nicht zusammen mit `--write-movie`.
- Fragen an den Menschen durch eine Hörseite je Etappe ersetzt.
- `scripts/audio_check.py`: SciPy-Aufrufe durch `scripts/klang.py` (eigene Arbeit, NumPy und ffmpeg) ersetzt. Einkanalige Dateien werden als ein Kanal gemessen (vorher wurden OGG-Dateien immer auf zwei Kanäle verdoppelt).
- Deutscher Kopf mit „So gilt das bei uns“ und Lesetabelle ergänzt.
