# Herkunft

- Projekt: `nick-vas/hyperdot` (GitHub), Commit `2f11b96fb2f3099dca06111674cb039bce79b20c`
- Übernommen aus: `.agents/skills/godot-shaders-vfx`, `ci/godot/templates/foliage`, `post`, `physics`, `water`
- Lizenz: Apache License 2.0 (LICENSE), dazu NOTICE unverändert
- Urheber: Hyperdot, Copyright 2026 Nikolaos-Nikiforos Vasilikiotis
- Vorlagen (`vorlagen/`): aus `ci/godot/templates/foliage`, `post`, `physics`, `water`, laut NOTICE unter MIT-0 (Text in LICENSE-VORLAGEN.md). Deren Dateiliste nennt diese Ordner nicht, darum behandeln wir sie vorsichtshalber wie den Rest als Apache-2.0.

## Geändert (Dezember 2026)

Alle .md-Dateien wurden gekürzt und angepasst:

- Kopf und Abschnitt „So gilt das bei uns“ auf Deutsch neu geschrieben.
- Gestrichen: Werkzeuge, Prüfläufe und Nachbar-Skills des Projekts (hyperdot, doctor, shot, bench, art), Verweise auf dessen docs, tests und examples, C#, Handy, Web, Mobile- und Compatibility-Renderer.
- Kantenglättung: Stufen mit MSAA, TAA und FSR auf SMAA umgeschrieben; die verkleinerte 3D-Auflösung bleibt nur in der niedrigsten Stufe.
- Schreibweise von C# nach GDScript umgestellt. Treffer-Blitz für 2D-Bilder und Handy-Genauigkeit gestrichen.
- `vorlagen/foliage/foliage.gdshader`: `alpha_to_coverage` samt zwei zugehörigen Zeilen entfernt (Alpha Scissor bleibt).
- `vorlagen/physics/impacts.gd`: `hit()` bekommt den Namen der Oberfläche statt des getroffenen Objekts, weil `Footsteps` (nicht mitgenommen) fehlt.
- Übrige Vorlagen: nur Kommentare geändert.
- Weggelassen: alle *.cs, `vehicle.gd`, `neutral_lut_32.png`.
- Fremder Anteil: Die Zufallsfunktion in `vorlagen/post/film_grain.gdshader` stammt laut Kommentar von Dave Hoskins (MIT).
