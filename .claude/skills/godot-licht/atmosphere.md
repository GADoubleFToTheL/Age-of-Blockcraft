# Atmosphere: sky, fog, god rays, clouds, night, weather and one wind

Measured by the source project under Forward+ (Mesa's software renderer) on a valley lit by a low sun. Templates in
`vorlagen/atmosphere/`: `wind.gdshaderinc` with `wind.gd`, and `clouds.gdshaderinc` with `clouds_sky.gdshader`,
`cloud_shadow.gdshader` and `clouds.gd`.

## 1. Which fog draws where

- Exponential: `fog_mode` Exponential, `fog_density` 0.01 by default.
- Depth (ours): `fog_mode` Depth, `fog_depth_begin` 10 to `fog_depth_end` 100 m by default; `scripts/world/world.gd`
  sets both from the view distance, so the fog hides the edge of the loaded world.
- Height: `fog_height`, `fog_height_density`.
- Volumetric: `volumetric_fog_enabled`; `FogVolume` with a `FogMaterial` only with volumetric fog on.
- **A FogVolume draws nothing unless the Environment's volumetric fog is on**: it adds density to
  the volumetric fog's grid (`volumetric_fog_density` 0.05 by default; set it to 0 for fog only inside the volumes).
- Cheap: exponential or height fog, with `fog_sun_scatter` for the glow toward the sun and
  `fog_aerial_perspective` (0 to 1) to tint distant things with the sky's colour instead of the flat fog colour.
- Volumetric fog's defaults: `volumetric_fog_length` 64 m from the camera, temporal reprojection on at 0.9 (smooth, but
  it smears behind fast movement; lower it for a racing game).

## 2. God rays

Volumetric fog lights up where each light reaches it: shafts through a gap in a wall come from the
sun's `light_volumetric_fog_energy` (1 by default). In the valley the picture's mean brightness was 0.49 with it and
0.18 with the sun's fog energy at 0: the sun lights the fog, and its shadows cut the shafts (turn `shadow_enabled` on).
Without volumetric fog, fake shafts with a screen-space radial blur of the bright sky toward
the sun's position on screen (a `canvas_item` shader on a full-screen `ColorRect` reading `hint_screen_texture`), or
with additive, unshaded cones placed in the gaps.

## 3. Sky

- **PhysicalSkyMaterial** (`turbidity` 10, `rayleigh_coefficient` 2, `mie_coefficient` 0.005 by default): a real sky
  that follows the sun (section 4 of the skill). Its `night_sky` texture shows where the sky is dark: a star map for
  night.
- **ProceduralSkyMaterial**: a gradient from `sky_horizon_color` to `sky_top_color` with `sky_curve` 0.15; stylised.
- **A sky shader** (`shader_type sky;`) for what neither does: the clouds below, stars that twinkle, two moons.
- Godot redraws the sky's radiance (what it reflects and lights with) when the sky's material changes or, for a sky
  shader that reads `POSITION` as `clouds_sky.gdshader` does, when the camera moves; not when a global uniform
  changes. A mirror ball under clouds raised from none to overcast through `clouds.gd` kept reflecting the clear sky
  (about 0.15 before and after) until `clouds.gd` touched the sky's material each frame or the camera moved 1 cm
  (about 0.95), with the Sky's `process_mode` Automatic (the default) or Real-Time alike. Each redraw is a radiance
  update: a moving camera already pays it every frame.
- Night: a second DirectionalLight3D as the moon (cool, about 4,100 K and 0.1 lux with physical light units on, or a
  pale blue `light_color` at low energy), with `sky_mode` Light Only so the sky does not draw it as a
  second sun; dim the sun to 0 below the horizon. Section 7 of the skill drives both from the time of day.

## 4. Clouds and their shadows (the recipe)

`clouds_sky.gdshader` draws a layer of clouds `height` metres up, seen from below; `cloud_shadow.gdshader` darkens the
sun's light on the ground where that layer is between the ground and the sun. Both read `clouds.gdshaderinc`, so a
shadow passes under its cloud, and both drift with the wind (section 6). `clouds.gd` holds the layer:

| `clouds.gd` | Default | What it does |
|---|---|---|
| `coverage` | 0.45 | 0 clear to 1 overcast |
| `cloud_size` | 600 m | how big a cloud is |
| `height` | 1500 m | the layer's height, for the view and the shadows |
| `softness` | 0.15 | 0.05 crisp edges to 0.5 hazy |
| `sky_material` | empty | the sky's material, touched each frame so reflections follow the clouds (section 3) |

- An upward view held no cloud at coverage 0, about an eighth cloud at 0.3 (between 5% and 15%),
  about four fifths at 0.6 (75% to 90%) and all cloud at 0.9: the coverage is not a share of the sky. Choose it by eye.
- Under a sun 60 degrees up, the ground in a cloud's shadow received the light `cloud_light()` gives (95% of the
  samples within 2% of it), so the CPU's `light_at()` tells a script whether the player stands in shade.
- The GPU's cover agreed with `clouds.gd`'s `cover_at()` within 0.01.
- `cloud_shadow.gdshader` lights the ground itself with Lambert's diffuse term (a `light()` function replaces Godot's).
  To keep Godot's lighting, multiply the albedo by `cloud_light()` with the sun's direction as a uniform instead: that
  darkens the ambient light too.
- One flat layer, not volumetric clouds. Raymarched volumetric clouds are a sky shader that steps through a 3D noise
  per pixel: tens of samples a pixel, expensive.

## 5. Weather

Godot has no weather system. Build one as a state machine (clear, cloudy, rain, storm, snow) whose states set target
values and blend toward them over a few seconds:

- the cloud `coverage` and `softness`, the Environment's `fog_density` or `fog_height_density`, the sun's
  `light_energy` and colour, the ambient light, and the wind's `strength` and `gust_strength`;
- rain or snow: a `GPUParticles3D` that follows the camera (a box emitter above it, `local_coords` off so drops stay
  where they fell), stopped by the ground with a `GPUParticlesCollisionHeightField3D` around the camera
  (`collision_base_size` on the particles is the drop's size), leaning with `Wind.blow_particles()`;
- wet surfaces: lower the roughness and darken the albedo of the ground's materials;
- dust and haze: height fog in a warm colour and slow `GPUParticles3D` motes near the camera;
- heat shimmer: a `canvas_item` shader that offsets `hint_screen_texture` by a scrolling noise, masked to the ground's
  band on screen.

## 6. One wind for everything

`wind.gd` (an autoload named Wind) is the one wind: `direction_degrees` (0 blows toward -Z, 90 toward
+X), `strength` (m/s) and `gust_strength`. Each frame it sets two global shader uniforms, `wind` and `wind_time`, that
`wind.gdshaderinc` reads, and its `velocity_at()` gives the same velocity on the CPU.

- Gusts are waves 24 m long that travel downwind at the wind's speed, so a field sways in waves, not all at once.
- The GPU's `wind_at()` agreed with `velocity_at()` within 0.1 m/s.
- A shader that names a global uniform nobody declared fails to compile. `global_shader_parameter_add` may run only once
  per global, and before the first shader that reads it is loaded. `wind.gd` does so as an autoload: put it first in the
  list, and let no autoload before it `preload` such a shader. `clouds.gd` is a node of a scene whose own shaders are
  loaded before the node enters the tree, too late for the first scene: declare `clouds` in Project Settings > Shader
  Globals (section `[shader_globals]` of `project.godot`); both scripts then skip the add. Declaring all three there is
  the safest way. Reading Godot's list of globals at run time is for the editor only (an error in a game).
- Readers: foliage and grass offset their vertices by `wind_at()` (more at the top of the blade, by `UV.y` or the
  vertex height), water scrolls its ripples along `wind.xy`, particles lean with `Wind.blow_particles(particles, drag)`
  (0.1 rain, 0.5 snow and dust, 1 smoke), cloth and physics push bodies with `velocity_at()`.

## 7. Not in Godot 4.7.2

| Asked for | Godot instead |
|---|---|
| Built-in volumetric clouds | `clouds_sky.gdshader` (one layer), or a raymarched sky shader (section 4) |
| A weather system | a state machine over the values of section 5 |
| A wind system, wind zones | `wind.gd` (section 6); a local gust is an `Area3D` that adds to `velocity_at()` for bodies inside |
