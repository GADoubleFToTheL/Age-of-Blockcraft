# Foliage and terrain: wind, leaf edges, light through leaves, fades, scattering, ground layers

Measured by the source project under Forward+ (Mesa's software renderer). Templates in `vorlagen/foliage/`: `foliage.gdshader`
(grass and leaves), `scatter.gd`, and `terrain.gdshaderinc` with `terrain.gdshader` and `rock_blend.gdshader`. The sway reads
the one wind of the skill `godot-licht`: copy its `vorlagen/atmosphere/wind.gdshaderinc` beside `foliage.gdshader` and add its
`wind.gd` as the autoload Wind (declare the globals first: `atmosphere.md` there, section 6).

## 1. Grass and trees as MultiMesh chunks

- Never thousands of nodes: one `MultiMeshInstance3D` per patch of ground, so each patch is culled as one box.
  `Scatter.to_multimeshes(transforms, mesh, 16.0)` makes them.
- Stop grass drawing far away with each chunk's `visibility_range_end` (section 4). Blades of two triangles over 128 m, 16 m
  chunks ending at 60 m, eye height:

| Blades | Triangles drawn a frame | Draw calls |
|---|---|---|
| 10,000 | 6,252 | 41 |
| 40,000 | 25,002 | 41 |
| 160,000 | 100,002 | 41 |

  Draw calls stay with the chunks in view; the triangles grow with the blades within range.

## 2. Leaf edges: alpha scissor

A leaf card cut by its texture's alpha, the camera creeping a third of a pixel a frame, without MSAA: with alpha scissor
3.9% of the edge pixels flip a frame, with alpha hash 7.4%.

- **Alpha scissor for leaves and grass**, with SMAA over the finished picture. Alpha to coverage needs MSAA, which we do not
  use; without it, it flips as many pixels as plain scissor.
- Alpha hash shimmers most (`alpha_hash_scale` 1 by default): keep it for things fading in and out.
- `alpha_scissor_threshold` (0.5 by default): raise it for thinner leaves, lower it for fuller ones. Mipmaps average
  alpha away, so far trees thin out: paint the alpha a little fuller, or lower the threshold with distance.

## 3. Light through leaves (backlight) and both faces

A grey leaf (0.5) facing the camera with the sun straight behind it, no ambient light, linear brightness:

| | Forward+ |
|---|---|
| Lit from the front (for scale) | 0.22 |
| From behind, no backlight | 0 |
| From behind, `backlight` 0.5 grey | 0.045 |

- Turn on `backlight_enabled` and set `backlight` to the leaf's thin-light colour (Godot's default is black, off);
  `foliage.gdshader` sets `BACKLIGHT` (a yellow-green by default). Grass and leaves glow against a low sun only with it.
- Cards are seen from both sides: `cull_mode` Disabled (`cull_disabled` in a shader). Godot turns the normal toward the
  camera on the back face: seen from behind with the sun behind the camera, a leaf lit as brightly as from the front
  (0.22), so both sides light correctly; point a card's normals up (or away from the plant's
  centre for a tree's crown) in Blender, or the leaves darken where they face away from the sun.

## 4. Fading at a distance without popping

**A material's distance fade, pixel dither** (`distance_fade_mode` Pixel Dither): a box's
share of its pixels drawn, with `distance_fade_min_distance` 10 and `distance_fade_max_distance` 20 m:

| Distance | 5 m | 12.5 m | 15 m | 17.5 m | 25 m |
|---|---|---|---|---|---|
| min 10, max 20 (fades in: near things out of the way) | 0% | 8% | 39% | 74% | 100% |
| min 20, max 10 (fades out: grass far away) | 100% | 92% | 60% | 25% | 0% |

**A node's visibility range** (`visibility_range_end` 40 m, `visibility_range_end_margin` 10 m, fade mode Self), the
camera backing away:

- Drawn fully to about 35 m, see-through from there (end minus half the margin) to 48 m, gone by 50 m
  (end plus the margin). It fades as the camera moves: a node placed beyond the end is not drawn.
- For grass, a material's dither fade (min above max) with a visibility range just past it stops the draw.

## 5. Wind, still roots, branches and bodies pushing through

`foliage.gdshader` leans each vertex by the wind at the plant's root (`wind_at()` from `wind.gdshaderinc`) times
`sway` (metres a metre-per-second, 0.03 by default) times a weight, plus a small `flutter`. Its uniforms:

- **The weight is 0 at the root**, so the root never moves: by height, `pow(height / plant_height, stiffness)`
  (model each plant standing on y = 0; `stiffness` 2 bends a stem near the top), or by the vertex colour's red with
  `weight_from_color` (paint it in Blender: 0 at the trunk and the root, 1 at the leaf tips; a branch then sways on
  its own, the way pivot-painter weights do).
- Measured from the side, the blade stood within 0.01 m of where a top lean of `sway` times `Wind.velocity_at()` on
  the CPU puts it, and the root stayed within 0.012 m of still; with red 0.5 at the top it leaned half as far.
- **A mesh with no vertex colours reads `COLOR` as white**: with `weight_from_color` on, its root swayed as far as its
  top (0.2 m both). Paint the weights, or leave the option off. A MultiMesh with `use_colors` multiplies each
  instance's colour into `COLOR`: an instance tinted with red 0.3 swayed 0.3 as far, root and all. Tint those another way.
- The top comes down as it leans (by lean squared over twice `plant_height`), so a blade keeps about its length.
- **Bodies pushing through**: set `pushers` (up to 8, `Vector4(x, y, z, radius)` in world space, y the body's feet)
  and `pusher_count` on the material each frame, from the player and the creatures near the camera. A blade's top
  leans away by `push` (0.6 m) times `1 - smoothstep(0, radius, distance)`: 0.47 m at 0.3 m from a pusher of radius
  1 m, and the blade stood where that lean puts it, on a mesh and on a MultiMesh instance alike (the root is the
  instance's place). A body more than twice its radius above or below the root (a bird, a bridge) pushes nothing. For a trail that stays (flattened grass), draw the bodies
  into a top-down `SubViewport` each frame and read it as a texture instead.
- Check the wind with two pictures (`tools/schauen.sh`) some frames apart: the changes are at the tops, none at the roots.

## 6. Scattering by biome (seeded)

`scatter.gd` (`class_name Scatter`) places plants and rocks the same way from the same seed:

1. `Scatter.poisson(seed, area, spacing)`: points no two closer than `spacing` (Bridson's Poisson-disc sampling): even
   cover without clumps or rows. Seed 7 over a 64 m square at 1.5 m gave 1,173 points, none closer than 1.5 m.
2. `Scatter.place(seed, points, height, rules)`: kept where the rules allow, standing on the ground (`height` is a
   Callable (x, z) -> metres), turned and sized from the seed. Rules: `max_slope_degrees`, `min_height`, `max_height`,
   `noise` (a `FastNoiseLite`) with `noise_min`, `scale_min` and `scale_max` (0.8 to 1.2), `align_to_slope` (false for
   grass and trees, which grow up; true for rocks and debris). Every kept plant met every rule.
3. `Scatter.to_multimeshes(transforms, mesh, chunk_size)`: one MultiMesh per chunk.

- One call per kind: big rocks first, then bushes kept away from them (filter points near a rock), then grass with a
  smaller spacing. Derive each kind's seed from the world's.
- Poisson-disc sampling is slow for hundreds of thousands of points in GDScript: use it for rocks, bushes and trees,
  and a jittered grid (one point per cell, offset by the seed) for grass.

## 7. Terrain layers

For meshes the game builds itself, not for our block terrain (`assets/blocks/blocks.gdshader` draws that).

`terrain.gdshaderinc` blends four ground layers painted by a splat map (red, green, blue, alpha: layers 0 to 3) by
height: each layer's texture holds its height in alpha, and the highest layer wins, so grass grows between stones
instead of fading over them.

- `blend_depth` sets how far below the highest layer another still shows. Across a painted fade from stones to grass,
  5% of the ground showed mixed colours with `blend_depth` 0.05 and 81% with 1 (a plain fade).
- `terrain.gdshader` draws a mesh's ground in world space (layers meet across chunks without seams). A splat map is a
  texture over the terrain (`splat_area`: its corner and size in metres); paint it in an image editor or write it from
  a script (`Image.set_pixel`, then `ImageTexture.create_from_image`).
- **A rock, root or wall that grows out of the ground**: `rock_blend.gdshader` includes the same layers and gives its
  base the ground's colour at that world point, fading to its own texture over `blend_height` (0.4 m). Give it the
  terrain material's textures.
- More than four layers: a second splat map and four more layers (two `terrain_weights()` calls), or a texture array
  with the layer's index in the splat map.

## 8. Not in Godot 4.7.2

Godot has no terrain, landscape or foliage node (no class with those names), and no foliage painting tool.

| Asked for | Godot instead |
|---|---|
| A terrain node with sculpting and painting | our block terrain, or a mesh from a heightmap with `terrain.gdshader` |
| Foliage painting in the editor | `Scatter` from a script, MultiMesh > Populate Surface |
| SpeedTree-style wind | `foliage.gdshader`'s weights painted in the vertex colour (section 5) |
| Grass that bends where the player walks | `pushers` (section 5) |
