# Procedures (Godot 4.7.2)

Shortened from the original. "Measured" numbers come from the authors' runs on an Apple M5 Max, 640x360 pictures. The code
belongs to the files in [vorlagen](../vorlagen/vfx_build.gd). Section names keep the original numbers (P1, P6 and P11 are
removed or merged).

## P2. Build an effect in code

Each layer is a dictionary spec. The fire layer of the explosion ([vfx_recipes.gd](../vorlagen/vfx_recipes.gd)):

```gdscript
root.add_child(VB.emitter({
	"name": "Fire", "amount": n(24, menge), "lifetime": 0.7, "one_shot": true, "explosiveness": 0.95, "aabb": mid,
	"pm": {"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.25 * s,
		"direction": [0, 1, 0], "spread": 180.0, "initial_velocity_min": 2.0 * s, "initial_velocity_max": 4.5 * s,
		"damping_min": 5.0, "damping_max": 7.0, "gravity": [0, 1.5, 0], "lifetime_randomness": 0.35,
		"scale_min": 0.7, "scale_max": 1.3, "scale_curve": [[0.0, 0.4], [0.15, 1.0], [1.0, 0.6]],
		"angle_min": 0.0, "angle_max": 360.0,
		"color_ramp": [[0.0, [2.4, 1.3, 0.45, 0.8]], [0.2, [1.8, 0.6, 0.1, 0.75]], [0.55, [0.8, 0.16, 0.03, 0.55]], [1.0, [0.1, 0.02, 0.01, 0.0]]]},
	"draw": {"mesh": "quad", "size": [2.0 * s, 2.0 * s], "material": erode_material("add")},
	"node": {"cast_shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "position": [0.0, 0.5 * s, 0.0]}}))
```

Rules that `VB.apply` and `VB.emitter` enforce:

- An unknown property name causes `push_error`, which makes the job fail.
- `*_curve` arrays become CurveTexture with the Curve range widened (Curve enforces min and max
  since 4.4).
- `*_ramp` arrays become GradientTexture1D with `use_hdr` set when a channel is above 1.
- `fixed_fps` defaults to 60.
- `particle_material()` turns on vertex color, transparency, unshaded and cull disabled, and sets
  particle billboard with `billboard_keep_scale`.

Sub-emitter link (cap computed, AABB copied, child `one_shot` off):

```gdscript
VB.link_sub_emitter(debris, trail, ParticleProcessMaterial.SUB_EMITTER_CONSTANT, 1, 30.0)   # cap 8 x 30 Hz x 0.5 s = 120
```

The projectile head is [fx_fire_head.gdshader](../vorlagen/fx_fire_head.gdshader) (Le Lu's VisualShader as text), the ribbon that
follows the projectile is [fx_trail_follow.gdshader](../vorlagen/fx_trail_follow.gdshader) (the Octodemy trick).

It is used with `amount` 1, `trail_enabled`, `trail_lifetime` 0.22, a RibbonTrailMesh with 12
sections and `section_length` 0.06, and a taper curve. The material has `use_particle_trails`.

**After a hit**: do not free the projectile at once, that deletes every particle still in the air. Hide head, core and light, set
`emitting = false`, wait for the longest lifetime (or the `fx_linger` meta of the ribbon), then free. An impact on a wall
stands on the surface normal:

```gdscript
static func basis_from_up(up: Vector3) -> Basis:
	var y := up.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	return Basis(x, y, x.cross(y))
```

## P3. Static audit

```gdscript
var r: Dictionary = preload("vfx_audit.gd").new().audit(effect, world)    # world: optional, for its colliders
```

The audit checks each item below. Rows marked [added] are judgment calls without an expert source.

| Check | Severity |
| --- | --- |
| no process material, no draw pass | error |
| color from the process material without `vertex_color_use_as_albedo` | error |
| `scale_curve` with a particle billboard and no `billboard_keep_scale` | error |
| trail without a trail mesh, or without `use_particle_trails` (or `render_mode particle_trails`) | error |
| `AT_COLLISION` sub-emitter with collision off | error |
| child amount below the cap; child AABB not enclosing the parent's | warn |
| collision with no collider | warn |
| tunnelling: step above half the thinnest collider box | warn |
| `collision_base_size` left at 0.01 under a quad wider than 0.05 m | warn |
| default 8 m AABB with a reach above 4 m | warn |
| preprocess on a one-shot | warn |
| angle with `BILLBOARD_ENABLED` | warn [added] |
| shadow-casting additive or unshaded emitter | warn [added] |
| light with shadows | warn [added] |
| `amount_ratio` below 1 | info |
| `fixed_fps` 0 with collision | info |

Tunnelling example: 44.7 m/s at 60 fps gives 0.745 m per tick, against a 0.2 m wall.

## P4. Fit visibility AABBs

```gdscript
effect.free_when_done = false
var boxes: Dictionary = await preload("vfx_aabb.gd").new().fit(effect, longest_lifetime * 1.5 + 0.2)
```

Needs a drawn run. It unions `capture_aabb()` over the effect's life, then grows the box by a margin plus
`longest_axis x (max scale - 1)`, because `capture_aabb()` leaves particle scale out. Sub-emitter children also get the
parent's box. Measure inside the world: the colliders change where particles go.

Measured:

- Live box widths, x in meters: Debris 10.2 to 12.5, DebrisSmoke 10.8 to 13.0, Sparks 9.7 to 10.7, Fire 5.8 to 6.4, Smoke 6.2
  to 6.6, Flash 4.0, Shockwave 2.0. The ranges come from random seeds.
- Flash (a 2 m quad at scale 1) gave exactly 4.0 m. Shockwave (a 1 m quad scaled to 4.5) gave 2.0 m.
- Debris with `collision_base_size` 0.12, spawned at 0.05 m above the floor collider, traveled 0.5 m in total. Raised to
  0.3 m, it traveled 10.2 to 12.5 m.

## P5. Pictures at exact times, then look

With `--fixed-fps 60` every frame advances the game by 1/60 s, so the frame 132 after the start shows t = 2.2 s. Let the scene
run about 8 frames first: noise textures generate on a thread. In a driver for `tools/schauen.sh` (helpers from
`tools/schau/helfer.gd`; `_shot` itself waits two frames unless told otherwise):

```gdscript
effect.play()
var frame: int = 0
for t: float in [0.03, 0.1, 0.2, 0.35, 0.6, 1.0, 1.5, 2.2]:
	await _f(roundi(t * 60.0) - frame); frame = roundi(t * 60.0)
	await _shot("t_%.2f" % t, 0)
```

Seen by the authors on Forward+: flash at 0.03 s, fire with ring at 0.1 to 0.2 s, sparks and debris at 0.35 s, gray smoke with
dotted debris trails at 0.6 to 1.0 s, scorch at 2.2 s.

## P7. Overdraw, calibrated

Two pictures of the same view, without and with the effect, both with
`get_viewport().debug_draw = Viewport.DEBUG_DRAW_OVERDRAW`, then `python3 overdraw.py without.png with.png`
([overdraw.py](../vorlagen/overdraw.py)). The world must stand still between the two pictures.

- Calibration (measured on an Apple M5, Forward+): the PNG is sRGB-encoded, one layer adds 0.0700 of linear luma. Check it once
  here with a few stacked transparent quads before trusting absolute numbers.
- Full explosion, p99 layers: 2.5, 2.5 to 3.0 and 4.9 to 5.9 at 0.2, 0.35 and 0.6 s. Maximum 7.2 to 8.5 layers, covering 10 to
  16% of the frame (smoke at 0.6 s).
- The picture shows whole quads, because overdraw counts the full quad and not the texture's alpha.

## P8. Cost

Measured on an Apple M5 Max, 1280x720, Forward+: stage alone 1.4 to 2.3 ms GPU p95, six full explosions replayed every 2 s 3.4
to 4.0 ms. That says nothing about our target PC; use it only for the relation between the two.

One cold run had a single 212 ms frame, most likely a first-use pipeline compile (not confirmed): show each effect once out of
sight before it matters.

## P9. Shake

[shake.gd](../vorlagen/shake.gd): `add_trauma(a)` adds to `trauma`; `shake = noise(t) * trauma²` goes to `h_offset` and `v_offset`
of the current Camera3D. Measured: maximum |h| 0.12 m (limit 0.30), |v| 0.09 to 0.11 m (limit 0.22), back to exactly 0 after
0.56 s (1/1.8 s).

## P10. Spawn-and-forget lifecycle

[fx_burst.gd](../vorlagen/fx_burst.gd): `play()` restarts its one-shot emitters, counts their `finished` signals, and gives
non-one-shot children (sub-emitter targets) one lifetime more. A safety timer covers (longest + tail) x 2 + 1 s. Finally it
emits `done` and calls `queue_free` (or keeps the node for a pool). Test it in a drawn run, because headless particles never
simulate, so `finished` would never fire. Measured: node count 13 to 63 to 13 after 5 spawns, `done` fired 5 times.

## P12. `sub_emitter_frequency` is in Hz

- The dots are 1/f m apart at 1 m/s (0.25 m at 4 Hz, 0.10 m at 10 Hz).
- Some emissions are missing even with a generous child cap: 4 Hz: 7 of 8. 10 Hz at fixed_fps 60: 13 of 20, at 120: 17 of 20.
  Do not rely on exact counts from sub-emitters; raise `fixed_fps` for denser trails.
- "Setting sub_emitter stops the target emitting on its own" (docs).

## P13. Deterministic frames, premultiplied blend, smoke LOD, duplication

```gdscript
# Seek a particle system to time t, the same frame every run.
p.use_fixed_seed = true; p.seed = 7
p.speed_scale = 0.0
p.restart()
p.request_particles_process(0.4)
```

```gdscript
# Fire into smoke in one system (Brackeys 00:30:56): low alpha adds, high alpha mixes.
mat.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA
mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # and import the texture with process/premult_alpha=true
```

```gdscript
# "Make Unique Recursive, but never the texture" (Brackeys 00:13:59) in code:
var pm2 := pm.duplicate(true)     # embedded curves and ramps copied, external .tres textures shared
```

```gdscript
# Smoke LOD (Le Lu 00:16:40): colour ramp black to white carries the mip level; colour from a uniform.
var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, 1)); g.set_color(1, Color(1, 1, 1, 1))
var ramp := GradientTexture1D.new(); ramp.gradient = g; process_material.color_ramp = ramp
var sm := ShaderMaterial.new(); sm.shader = load("res://assets/effects/fx_smoke_lod.gdshader")
sm.set_shader_parameter("noise_tex", noise_texture_2d_with_mipmaps)
```

Measured:

- Determinism: two seeks to 0.4 s of a 64-particle burst gave max channel difference 0.0 with
  `use_fixed_seed`; the same burst without it differed by 0.50. Two runs gave the same result.
- Premultiplied over a 0.498 gray: alpha 0 gave (0.624, 0.533, 0.498), brighter than the background
  (add); alpha 1 gave (0.4, 0.2, 0.0), the source color (mix).
- Smoke LOD: luminance spread inside the puff 0.105 at 0.05 s and 0.000 at 1.9 s on Forward+; the sheet shows noisy then soft smoke.
- `duplicate(true)`: external `.tres` ramp shared, embedded CurveTexture unique.
  `duplicate_deep(DEEP_DUPLICATE_ALL)` copies the external one too (avoid). `duplicate(false)`
  shares both.
- Enums and defaults: `TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY` 3; `DRAW_ORDER_INDEX` 0 and the
  default; `BLEND_MODE_PREMULT_ALPHA` 4; `DISTANCE_FADE_PIXEL_ALPHA` 1; `sorting_offset` 0.0;
  `fixed_fps` 30.

## Not run by the authors

- **Trail sections refresh bug** (Octodemy iPCzOe-S9EQ 00:02:24: changing `sections` at runtime does not reach the renderer).
  Workaround if seen: set `trail_enabled` false and then true, or reassign `draw_pass_1`.
- **Godotneers 4.2 bugs** (cZ5Ang_Ji8E): lit trail meshes dark on the lit side, TubeTrailMesh vanishing.
- **SDF collision:** baking is editor-only (docs), so it is out for us. Use box or height field colliders.
- TAA ghosting with other draw orders, and the preprocess GPU stall (docs claims).
