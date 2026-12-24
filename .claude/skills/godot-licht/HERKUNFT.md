# Herkunft

- Projekt: `nick-vas/hyperdot` (GitHub), Commit `2f11b96fb2f3099dca06111674cb039bce79b20c`
- Übernommen aus: `.agents/skills/lighting`, `ci/godot/templates/atmosphere`
- Lizenz: Apache License 2.0 (LICENSE), dazu NOTICE unverändert
- Urheber: Hyperdot, Copyright 2026 Nikolaos-Nikiforos Vasilikiotis
- Vorlagen (`vorlagen/`): aus `ci/godot/templates/atmosphere`, laut NOTICE unter MIT-0 (Text in LICENSE-VORLAGEN.md). Deren Dateiliste nennt diese Ordner nicht, darum behandeln wir sie vorsichtshalber wie den Rest als Apache-2.0.

## Geändert (Dezember 2026)

Alle .md-Dateien wurden gekürzt und angepasst:

- Kopf und Abschnitt „So gilt das bei uns“ auf Deutsch neu geschrieben.
- Gestrichen: Werkzeuge, Prüfläufe und Nachbar-Skills des Projekts (hyperdot, doctor, shot, bench, art), Verweise auf dessen docs, tests und examples, C#, Handy, Web, Mobile- und Compatibility-Renderer.
- Gestrichen: Kontaktschatten (`contact_shadow`, erst ab Godot 4.8), Vorlage für ebene Spiegelung (nicht mitgenommen).
- Ergänzt: Hinweis, dass globale Shader-Werte nur einmal und vor dem ersten Shader angemeldet werden dürfen.
- `wind.gd`, `clouds.gd`, `wind.gdshaderinc`, `clouds.gdshaderinc`, `clouds_sky.gdshader`, `cloud_shadow.gdshader`: nur Kommentare geändert, Programm unverändert.
- Weggelassen: `Wind.cs`, `Clouds.cs`.
- Fremder Anteil: Die Zufallsfunktion in `clouds.gdshaderinc` und `clouds.gd` entspricht der Formel von Dave Hoskins (Hash without Sine, MIT). Die Quelle nennt ihn dort nicht.
