---
name: godot-effekte
description: Partikel-Effekte in Godot 4.7 bauen und prüfen – Explosion, Funken, Rauch, Feuerball, Schweif, Einschlag, Wackeln der Kamera; auch wenn Farbe oder Größe über die Zeit nicht wirkt, Partikel verschwinden oder zu teuer sind. Nicht für gemalte Bilder, Block-Texturen oder Ton.
---

# Effekte mit GPUParticles3D

## So gilt das bei uns
- Ziel ist nur Windows-PC mit Forward+. `GODOT_PATH=/opt/godot/godot`. Kantenglättung ist SMAA (MSAA zeichnet helle Linien an jede Blockkante).
- **Zahlen eines Effekts gehören nach `data/` (JSON)**, nicht in `.tres` oder fest in den Code. `VB.emitter()` nimmt ein Wörterbuch,
  dessen Aufbau sich so ablegen lässt; ob ganze Zahlen aus JSON überall richtig ankommen, beim ersten Mal prüfen.
- Die Dateien in `vorlagen/` sind **Vorlagen, bei uns noch nicht gelaufen**: herausnehmen, was gebraucht wird, nach `scripts/` und
  `assets/` übernehmen, Pfade (`SH`, `RT`) anpassen, Typangaben ergänzen. Nicht aus dem Skill-Ordner laden. Was übernommen wird, kommt mit Urheber (Scenario Inc.) und vollem MIT-Text in `CREDITS.md`.
- Flug und Treffer von Geschossen, Explosion und Mündungsfeuer gibt es schon (in `scripts/units/`: `arrow.gd`, `explosion.gd`,
  `muzzle_flash.gd`): dort ansetzen, nichts daneben bauen.
- **Glow ist in `data/settings.json` ausgeschaltet.** Farben über 1 leuchten dann nicht nach; der Effekt muss auch ohne Glow gut aussehen.
- Partikel prallen nur an `GPUParticlesCollision3D`-Knoten ab. Unser Gelände hat keine: Trümmer und Funken fallen durch den Boden,
  wenn keiner dazukommt oder sie nicht vorher ausblenden.
- Bilder macht `tools/schauen.sh` mit eigenem Treiber, genaue Zeitpunkte mit `EXTRA="--fixed-fps 60"`. Hier rechnet kein Grafikchip:
  Zeiten nur im Vergleich vorher und nachher auf demselben Rechner verwenden, nie als Bildrate beim Käufer nennen.
- Messwerte „measured“ und „live“ stammen von den Verfassern, meist auf einem Apple M5. „[added]“ heißt: deren eigenes Urteil ohne Quelle.
- Unsere Tests: `tools/test.sh`, vor „fertig“ `tools/pruefen.sh`.

| Lage | Datei |
|---|---|
| Schritte mit Code: bauen, prüfen, Hülle messen, Bilder zu festen Zeiten, Überzeichnung, Aufräumen | [references/procedures.md](references/procedures.md) |
| Fertigen Effekt beurteilen | [references/critique.md](references/critique.md) |
| Warum etwas so gemacht wird, mit Quelle | [references/expert-notes.md](references/expert-notes.md), [references/sources.md](references/sources.md) |
| Effekt aus Wörterbüchern bauen; Zahlen für Feuerball, Explosion, Einschlag | [vorlagen/vfx_build.gd](vorlagen/vfx_build.gd), [vorlagen/vfx_recipes.gd](vorlagen/vfx_recipes.gd) |
| Stille Fehler finden, Hülle messen, Überzeichnung messen | [vorlagen/vfx_audit.gd](vorlagen/vfx_audit.gd), [vorlagen/vfx_aabb.gd](vorlagen/vfx_aabb.gd), [vorlagen/overdraw.py](vorlagen/overdraw.py) |
| Einmal abspielen und sich selbst entfernen; Kamera wackelt | [vorlagen/fx_burst.gd](vorlagen/fx_burst.gd), [vorlagen/shake.gd](vorlagen/shake.gd) |
| Shader: Feuerkopf, Kern, zerfallende Wolke (hell, deckend), weicher Rauch, Schweif | [fx_fire_head](vorlagen/fx_fire_head.gdshader), [fx_soft_core](vorlagen/fx_soft_core.gdshader), [fx_erode_add](vorlagen/fx_erode_add.gdshader), [fx_erode_mix](vorlagen/fx_erode_mix.gdshader) mit [fx_erode.gdshaderinc](vorlagen/fx_erode.gdshaderinc), [fx_smoke_lod](vorlagen/fx_smoke_lod.gdshader), [fx_trail_follow](vorlagen/fx_trail_follow.gdshader) |

## Stance (the expert delta)

1. **An effect is layers, and the head of a projectile is not particles.** A projectile is head,
   tail and sparks; the head is a shader mesh with scrolling noise and HDR color above 1 (Le Lu
   74XywaLGO5Q 00:00:34, 00:08:05). An explosion is flash, fire, smoke, sparks, debris, shockwave
   and light, each a small system made by duplicating a working one and changing a few values
   (Brackeys htRjt505sPg 00:02:30, 00:13:27). A one-particle system is fine for a shockwave ring
   (00:18:02).
2. **Particle settings fail silently, so audit them in code.** Color and alpha curves do nothing
   without `vertex_color_use_as_albedo`; scale curves do nothing on a particle billboard without
   `billboard_keep_scale`; trails need `trail_enabled`, a Ribbon or Tube trail mesh and
   `use_particle_trails` (Godotneers cZ5Ang_Ji8E 00:09:44, 00:32:54; Brackeys 00:23:44). A
   sub-emitter's own `amount` is a global cap (Godotneers yKoGuBGZatY 00:44:48) and its AABB is not
   inherited (cZ5Ang_Ji8E 01:06:19). [`vfx_audit.gd`](vorlagen/vfx_audit.gd) flags all of these.
3. **`visibility_aabb` is both culling and the collision area** (Godotneers cZ5Ang_Ji8E 00:45:28).
   Measure it rather than guessing: on 4.7.2, `capture_aabb()` pads particle positions by the draw
   mesh's longest axis and ignores per-particle scale (measured: Flash quad 2 m gave a 4 m box; a
   ring scaled to 4.5 m still gave 2 m) [added]. [`vfx_aabb.gd`](vorlagen/vfx_aabb.gd) corrects for scale and must run inside
   the level, because debris without its colliders falls 8 m through the world.
4. **Save with `amount`, never with `amount_ratio`.** `amount_ratio` hides particles and saves nothing
   (GPUParticles3D docs; Bonkahe BUa-mKHEPUM 00:01:18). Lower `amount` and drop whole layers.
5. **Particles do not touch physics.** Gameplay hits come from a ray swept every physics tick;
   particle collision needs GPUParticlesCollision nodes, and the step per tick is speed / fixed_fps,
   with fixed_fps 30 by default (Godotneers cZ5Ang_Ji8E 00:44:23, 00:47:17).
6. **Shake is code you can test.** It comes from smooth noise with decay (Mostly Mad pG4KGyxQp40 00:00:39); trauma
   squared and a 3D camera offset are [added]: [`shake.gd`](vorlagen/shake.gd). No freeze frame through
   `Engine.time_scale`: it would slow the village and the enemy too.
7. **Judge frames, not numbers in the code.** Capture with `--fixed-fps 60`, so frame k is t = k/60 s, at 0.03 to 2.2 s,
   and look at the pictures side by side. Overdraw comes from `DEBUG_DRAW_OVERDRAW` [added].
8. **A trail that follows a node is a particle shader trick.** Pin the particle to
   `EMISSION_TRANSFORM[3].xyz` in `start()` and `process()`, with no forces (Octodemy iPCzOe-S9EQ
   00:05:42).

## Workflow

1. **Look.** Decide what the player must read (hit, danger, success), at which camera distance, how often it happens at once.
2. **Build in layers** from plain dictionaries with [`vfx_build.gd`](vorlagen/vfx_build.gd); numbers to copy are in
   [`vfx_recipes.gd`](vorlagen/vfx_recipes.gd). Fireball: stretched SphereMesh head with `fx_fire_head`, inverted-Fresnel
   `fx_soft_core`, world-space eroded puffs driven by `INSTANCE_CUSTOM.y` (onetupthree N9ilhL8JFes 00:05:38), velocity
   sparks, ribbon via `fx_trail_follow`, OmniLight3D. Explosion: flash, fire, depth-sorted smoke, colliding sparks, Face-Y
   ring, debris with a 30 Hz smoke sub-emitter, light, scorch Decal.
3. **Audit** the finished node tree with [`vfx_audit.gd`](vorlagen/vfx_audit.gd). GATE: 0 errors; every warning fixed or
   written down.
4. **Fit AABBs in the real world** with [`vfx_aabb.gd`](vorlagen/vfx_aabb.gd). GATE: `old_encloses_live` true for every emitter.
5. **Look at it** at 0.03, 0.1, 0.2, 0.35, 0.6, 1.0, 1.5 and 2.2 s. GATE: nothing all-black, all-white or uniform. By eye:
   the flash reads first, fire turns to smoke, nothing pops, the ring fades, the scorch stays, the head reads as fire with
   its tail behind it.
6. **Budget.** Overdraw at the peak ([`overdraw.py`](vorlagen/overdraw.py)) and frame time before and after, with as many
   effects at once as the game can really show.
7. **Behavior.** A test: node count back to the baseline after N spawns, `done` fired N times, shake bounded and back to 0.

## Expert checklist

- **Replay** with `restart()`, not `emitting = true` (docs).
- **Deterministic frames**: `use_fixed_seed`, then `speed_scale = 0`, `restart()`,
  `request_particles_process(t)`. Two seeks to 0.4 s were pixel-identical; without a fixed seed they
  differed by 0.50 (P13).
- **Fire into smoke in one system**: premultiplied blend (`BLEND_MODE_PREMULT_ALPHA`, texture
  imported with Premultiply Alpha): low alpha adds, high alpha mixes; fade with black and alpha 0
  (Brackeys 30:56 to 32:39). Measured over gray: alpha 0 brightened it, alpha 1 replaced it (P13).
- **Smoke LOD**: [`fx_smoke_lod.gdshader`](vorlagen/fx_smoke_lod.gdshader) maps
  a black-to-white color ramp to mip 0 to 8 of one noise texture, so the puff diffuses almost free;
  color moves to a uniform (Le Lu e_6ZA-xa_DQ 16:40 to 24:20). Detail spread fell from 0.10 to 0.0 over life (P13).
- **Duplicating a system**: Brackeys' "Make Unique Recursive, but never the texture" is
  `duplicate(true)` in 4.7.2: embedded curves become unique, external `.tres` textures stay shared
  (P13). Keep the mesh shared and the material in `material_override` (Brackeys 13:59 to 15:04).
- **Billboard plus direction**: Align Y conflicts with billboards; use `transform_align` Z
  Billboard + Y to Velocity (Brackeys 27:07).
- **Layered transparents flicker**: offset the nodes first, then `sorting_offset` (Brackeys 29:57).
- **TAA ghosting**: `DRAW_ORDER_INDEX` (the 3D default) is the only order with motion vectors; keep
  it for opaque particles (docs).
- **Preprocess** runs the shader `fixed_fps` times per preprocessed second and can stall the GPU;
  never on one-shots (docs, audit `preprocess_one_shot`).
- **Near-camera quads**: `distance_fade_mode` Pixel Alpha fades by distance without a depth read;
  proximity fade softens intersections.

## Numbers

| Value | Relative to | Source |
| --- | --- | --- |
| Head HDR color (2, 1.3, 0.6); sparks (2, 1.3, 0.5); spark lifetime 0.3 s | glow threshold 1.0 | Le Lu 00:08:05, 00:28:15 |
| Head render priority 2 over the core's 1; inverted Fresnel power 4 to 5 | nested transparent meshes | Le Lu 00:18:25 |
| Shockwave: 1 particle, 0.4 to 0.5 s | one-shot burst | Brackeys 00:18:34 |
| Tunnel step = v_max / fixed_fps; fixed_fps 30 by default | thinnest collider | Godotneers 00:47:17, docs |
| `collision_base_size` default 0.01 m | visible particle size | Godotneers 00:57:27 |
| Child `amount` at least parent amount x per-event count (AT_END, AT_COLLISION, AT_START); CONSTANT mode: parent amount x Hz x child lifetime | sub-emitter cap | Godotneers 00:44:48 (per event); CONSTANT derived [added], both in `link_sub_emitter` |
| `sub_emitter_frequency` is in Hz: dots 1/f m apart at 1 m/s | measured 4 and 10 Hz | live V10 |
| Overdraw per layer: 0.070 linear luma (Forward+), measured on an Apple M5 | DEBUG_DRAW_OVERDRAW PNG | live V11 [added] |
| Explosion p99 layers at the 0.6 s peak: 4.9 to 5.9 full, 2.3 to 3.3 at 40 % of the particles (seeds vary) | 640x360 view at about 5 m | live V11, 3 runs |
| GPU p95, 1280x720, **Apple M5 Max**, not our target PC: stage alone 1.4 to 2.3 ms; six looping full explosions 3.4 to 4.0 ms | the frame | live V12, 3 runs |
| Particle counts, explosion / fireball: 208 / 57 full, 34 / 23 at 40 % | `menge` 1.0 / 0.4 | kit [added] |
| Shake 0.30 x 0.22 m at trauma 1, decay 1.8/s | the camera | [added], typical range in Mostly Mad note |
| Smoke ramp about 0.06 linear for mid gray on Forward+ | the same frame | live V5 [added] |

## Common mistakes

| Mistake | What it looks like | Fix |
| --- | --- | --- |
| Vertex color off | white quads, curves ignored | `vertex_color_use_as_albedo` |
| Keep scale off on a particle billboard | scale curve ignored | `billboard_keep_scale` |
| Trail without `use_particle_trails` | chopped flat pieces | set it on the trail mesh material |
| Child amount under the cap | sub-emitter trails thin out | `link_sub_emitter` computes the cap |
| Default 8 m AABB | effect pops out, collisions stop | `vfx_aabb.gd` in the world |
| `collision_base_size` larger than the spawn height | debris stuck at the origin (measured: 0.5 m of travel instead of 10 to 12 m) | spawn above the collider |
| `emitting = true` to replay | one-shot sometimes skipped | `restart()` (docs) |
| Freeing the projectile on hit | world-space trail vanishes at once | stop emitters, wait for the trail to die, then free |

## Godot 4.7 notes

- `capture_aabb()` pads by the draw mesh's longest axis and ignores particle scale (4.7.2, measured).
- Headless draws nothing and particles never simulate there: `finished` never fires, so tests of that need a drawn run.
- Curve enforces `min_value` and `max_value` since 4.4, so widen the range for scale curves above 1.
  AgX arrived in 4.4. Glow defaults changed in 4.6 (intensity 0.8 to 0.3): retune older effects.
- Particle shaders use `start()` and `process()`; a Godot 3 `vertex()` writing `VELOCITY` fails.
- Not run by the authors on 4.7.2: the trail sections refresh bug (Octodemy) and Godotneers' 4.2 trail and SDF bugs.
