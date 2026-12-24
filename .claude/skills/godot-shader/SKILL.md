---
name: godot-shader
description: Shader, Partikel und Bildnachbearbeitung in Godot 4.7.2 (Forward+). Bei Wasser, Gras, Laub, Einschlägen, Trümmern, Leuchten, Farbkorrektur, Belichtung, Kantenglättung, Grafik-Stufen oder zu teuren Effekten. Nicht für Licht, Himmel, Nebel, Wetter (godot-licht) und nicht für Texturen.
---

# Shaders, particles and post-processing in Godot 4

## So gilt das bei uns

- Nur Windows und Forward+. Was andere Renderer können, ist hier gestrichen.
- **Kantenglättung ist SMAA, nie MSAA:** MSAA zeichnet helle Linien an jede Blockkante. Laub und Gras darum mit Alpha Scissor (Alpha to Coverage braucht MSAA), die Vorlage `foliage.gdshader` ist umgestellt.
- Alle Blöcke zeichnet schon `assets/blocks/blocks.gdshader` mit `scripts/world/block_library.gd`. Laub-Blöcke gehören dazu: dort ändern, keinen zweiten Weg bauen. `foliage.gdshader` ist für einzelne Pflanzen-Modelle.
- Grafik-Stufen stehen in `data/settings.json`, Zahlen zu Effekten in JSON unter `data/`, nicht fest im Code und nicht in .tres-Dateien.
- Bilder: `tools/schauen.sh <name> <treiber.gd>` (`GODOT_PATH=/opt/godot/godot`), Vergleich ohne Änderung am Projekt mit `PATCH=<ordner>`. Gezeichnet wird in Software: Aussehen lässt sich beurteilen, Grafikkarten-Zeit nicht. Vor „fertig“ `tools/pruefen.sh`; es findet Shader-Fehler (`SHADER ERROR`) nur in Dateien, die das Spiel oder ein Test wirklich lädt.
- Vorlagen aus `vorlagen/` ins Projekt kopieren (`scripts/`, `assets/`), Typen ausschreiben (`var x: float = …`), neue Logik mit kleinem Test in `tests/`. Übernommenes mit Urheber, Lizenztext und NOTICE in `CREDITS.md` eintragen.
- Fremde Shader nur mit freier Lizenz (CC0, MIT), nie GPL, jede Quelle in `CREDITS.md`, bei MIT mit vollem Lizenztext. Offene Fragen selbst entscheiden und im Fahrplan festhalten.

| Lage | Datei | Vorlagen |
|---|---|---|
| Gras, Pflanzen, Laubkanten, Streuen, Bodenschichten | [foliage.md](foliage.md) | `vorlagen/foliage/` |
| Bildfolgen, weiche Partikel, Aufprall, Decals | [particles.md](particles.md) | `vorlagen/physics/` |
| Wasser, Wellen, Schaum, Schwimmen | [water.md](water.md) | `vorlagen/water/` |
| Tonwerte, Belichtung, Leuchten, Farbtabelle, SMAA, Vignette | [post-processing.md](post-processing.md) | `vorlagen/post/` |
| Grundlagen, Kosten, Partikel-Regeln, Grafik-Stufen | weiter unten | |

## 1. Shader basics

- A `.gdshader` file starts with `shader_type`: `canvas_item` (2D and UI), `spatial` (3D), `particles`, `sky` or `fog`. Put it
  in a `ShaderMaterial`; expose knobs as `uniform`s with hints (`hint_range`, `source_color`).
- `vertex()` runs per vertex (move, wobble, wind); `fragment()` runs per covered pixel and is where the cost is; `light()` runs
  per pixel per light.
- One `ShaderMaterial` shared by many nodes shares its uniforms: a hit flash set on one enemy flashes them all. Use
  `instance uniform` and `set_instance_shader_parameter("amount", 1.0)` per node, or a duplicated material.
- Grass, leaves and trees (MultiMesh chunks, leaf edges, light through leaves, fades, wind with
  still roots, bodies pushing grass aside), scattering by biome and terrain layers: [foliage.md](foliage.md).

## 2. Three shaders worth having

Dissolve for icons and windows (a `canvas_item`, not for 3D figures; drive `threshold` from 0 to 1 with a `Tween`; `noise_tex` a `NoiseTexture2D`):

```glsl
shader_type canvas_item;

uniform sampler2D noise_tex : hint_default_white, filter_linear, repeat_enable;
uniform float threshold : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float edge_width : hint_range(0.0, 0.2) = 0.05;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	float n = texture(noise_tex, UV).r;
	float t = threshold * (1.0 + edge_width);         // so 1.0 removes everything, edge included
	float keep = step(t, n);
	float edge = keep * (1.0 - step(t + edge_width, n));
	COLOR = vec4(mix(base.rgb, edge_color.rgb, edge), base.a * keep);
}
```

Rim light (fresnel), on top of normal lighting:

```glsl
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform vec4 rim_color : source_color = vec4(0.3, 0.7, 1.0, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 4.0) = 1.5;

void fragment() {
	ALBEDO = albedo.rgb;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = rim_color.rgb * fresnel * rim_strength;
}
```

Full-screen grade, on a `ColorRect` (full rect, `mouse_filter` Ignore) in a `CanvasLayer` above the game:

```glsl
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float contrast : hint_range(0.0, 2.0) = 1.0;
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	c = (c - 0.5) * contrast + 0.5;
	c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, saturation);
	COLOR = vec4(c * tint.rgb, 1.0);
}
```

In a 3D game, put that `CanvasLayer` at layer -1: it grades the 3D world but not the UI on layers 0 and up. Posterize,
crosshatch, paper tint, grain and vignette all work there, and cheerful assets under a stark grade give a distinctive look
cheaply.

## 3. What a shader costs

- The fragment shader runs once per covered pixel per layer: cost grows with screen coverage and overdraw, not with the
  number of objects. Large transparent quads (smoke, full-screen effects) are the usual culprits.
- Each texture read costs; filtering costs more. A branch on per-pixel data is expensive; on a uniform it is fine. Quality
  variants are `#define`s or separate shaders, not runtime `if`s.
- Fill-rate bound when a small window is much faster than a large one. Our build machine has no GPU: keep costly effects
  switchable instead of claiming a frame time.
- `Viewport.debug_draw = Viewport.DEBUG_DRAW_OVERDRAW` shows where layers pile up.

## 4. Particles

Flipbooks, soft particles, GPU particle collision and attractors, decals and impact effects:
[particles.md](particles.md). Rigid-body debris: `vorlagen/physics/debris_pool.gd`.

Many particles, trails, sub-emitters and `emit_particle`: `GPUParticles3D`. `CPUParticles3D` has no trails and is slower past a
few thousand particles.

- Bursts (impact sparks, explosions): `one_shot = true`, `explosiveness = 1.0`, `emitting = true`; free it on `finished`
  (`p.finished.connect(p.queue_free)`). Loops (fire, smoke): `one_shot = false`, some `randomness`.
- Footstep dust: a small one-shot burst spawned at the foot on the footstep event, `local_coords = false` so it stays behind.
  Flames on a moving thing: `local_coords = true` so they follow it.
- Sub-emitters: `sub_emitter` points at the child system; `ParticleProcessMaterial.sub_emitter_mode` At End (sparks that burst
  into smoke). 3D trails need `trail_enabled`, a `RibbonTrailMesh` or `TubeTrailMesh` in `draw_pass_1`, and **Use Particle
  Trails** on its material.
- Culling: `visibility_aabb` must contain the effect, or it pops out at the screen edge; too big, and it is never culled.
- Change `amount_ratio`, not `amount`, at run time (`amount` restarts the system). `preprocess` warms a loop up but runs the
  simulation many times at start; keep it short.
- Cost: particle *size* before particle count, since overdraw usually dominates.

## 5. Post-processing and quality tiers

Tonemapping, exposure, glow, LUTs, anti-aliasing, dynamic resolution, Compositor effects, and screen shaders for a
vignette, film grain, chromatic aberration and sharpening: [post-processing.md](post-processing.md).
Water (Gerstner waves the CPU knows for buoyancy, colour by depth, refraction, foam, floating bodies): [water.md](water.md).

A starting point for the settings menu:

| Setting | Low | Medium | High | Ultra |
|---|---|---|---|---|
| `Viewport.scaling_3d_scale` (bilinear) | 0.67 | 1.0 | 1.0 | 1.0 |
| `Viewport.screen_space_aa` | off | SMAA | SMAA | SMAA |
| Shadow atlas, soft filter | 1024, hard | 2048, low | 4096, medium | 8192, high |
| Sun `directional_shadow_max_distance` | 40 | 80 | 120 | 200 |
| SSAO | off | low, half size | medium | high |
| SSR, volumetric fog | off | off | on | on |
| SSIL | off | off | off | on |
| Depth of field | off | far | far and near | far and near, high |
| `Viewport.mesh_lod_threshold` | 4 | 2 | 1 | 0.5 |

Keep tonemapping and glow the same in every tier: they are the look, not a cost. Apply a tier in one function that sets the
`Viewport`, the `Environment` and the sun (`RenderingServer.directional_shadow_atlas_set_size`,
`directional_soft_shadow_filter_set_quality`, `environment_set_ssao_quality`).

## 6. Shaders from GodotShaders.com and elsewhere

Each post there is CC0, MIT or GPL v3, chosen by its author and shown at the bottom of the post; its images and videos are not
covered. Take no GPL shader: it would
bind the whole game. MIT needs its copyright line and licence text in the shipped build: note source, author and licence
beside the file.

## 7. Prove it

- [ ] every new shader loaded by the game or a test and drawn once with `tools/schauen.sh`, no `SHADER ERROR` in the output
- [ ] exposure set on a grey card, and `tonemap_white` raised from Godot's 1 for Reinhard, filmic or ACES
  (`post-processing.md` §2 and §3)
- [ ] pictures of each effect at its peak, before and after, near and far, day and shade
- [ ] each costly effect switchable in `data/settings.json`
- [ ] `tools/pruefen.sh` GRÜN
