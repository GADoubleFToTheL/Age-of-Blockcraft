# Herkunft

- Projekt: scenario-labs/skills (https://github.com/scenario-labs/skills), Commit 208936255772598e9e64f83a5f6873ea882c474f
- Dort: skills/game-engines/godot/scenario-godot-vfx (Fassung 0.1)
- Lizenz: MIT, siehe LICENSE
- Urheber: Copyright (c) 2026 Scenario Inc.

| Datei hier | Datei dort |
|---|---|
| SKILL.md | SKILL.md (gekürzt, deutscher Teil neu) |
| references/*.md | references/ (procedures, critique, expert-notes, sources) |
| vorlagen/vfx_build.gd, vfx_recipes.gd, vfx_audit.gd | scripts/agentkit/vfx/ |
| vorlagen/vfx_aabb.gd | scripts/agentkit/vfx/vfx_capture.gd, nur fit_aabb |
| vorlagen/fx_burst.gd, shake.gd | scripts/agentkit/vfx/runtime/fx_burst.gd, juice.gd |
| vorlagen/overdraw.py | scripts/gd_vfx.py, nur layers_from_overdraw |
| vorlagen/*.gdshader, fx_erode.gdshaderinc | scripts/agentkit/vfx/shaders/ |

Geändert:
- Entfernt: hitstop() über Engine.time_scale (bremst Dorf und Gegner), alles für Handy, Browser, Compatibility, 2D und CPUParticles,
  die Pflicht zu agentkit und Nachbar-Skills, Verweise auf skill_get und Rückfragen, Editor-Anleitung (gui-paths.md), Bühne und
  Stress-Szene, Selbsttests und Aufnahme-Programm (brauchen agentkit), fx_projectile.gd (unser arrow.gd fliegt und trifft schon;
  basis_from_up und das Warten auf den Schweif stehen in procedures.md P2).
- Vorlagen ohne agentkit: Aufruf mit Knoten statt Auftrag, Texturen im Speicher statt als .tres, `menge` statt Stufen,
  Verweise auf Dateien im selben Ordner. vfx_aabb.gd zählt Spielzeit und schreibt nichts zurück.
- Messwerte vom Apple M5 als solche gekennzeichnet.
