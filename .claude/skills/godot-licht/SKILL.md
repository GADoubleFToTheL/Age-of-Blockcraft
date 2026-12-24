---
name: godot-licht
description: Licht in unserer 3D-Welt (Godot 4.7.2, Forward+). Bei Sonne, Himmel, Tageszeit, Nebel, Wolken, Wetter, Wind, Schatten, Umgebungsverdeckung, Spiegelung oder wenn eine Szene flach, ausgewaschen oder fleckig wirkt. Nicht für eigene Shader, Farbkorrektur oder Partikel (godot-shader).
---

# Lighting in Godot 4

## So gilt das bei uns

- Nur Windows und Forward+. Was andere Renderer können, ist hier gestrichen. Kantenglättung ist SMAA, nicht MSAA.
- Die Welt entsteht im Spiel aus Blöcken: Vorab gebackenes Licht (LightmapGI, VoxelGI) passt nur auf feste kleine Bühnen, nicht auf das Gelände.
- An und Aus der Effekte steht in `data/settings.json` unter `graphics` (Stufen unter `graphics_presets`), `scripts/world/options.gd` legt darüber, was der Spieler verstellt hat, `scripts/world/world.gd` wendet es an. Neue Zahlen kommen dorthin oder in ein anderes JSON in `data/`, nicht fest in den Code und nicht in .tres-Dateien.
- Bilder: `tools/schauen.sh <name> <treiber.gd>` (`GODOT_PATH=/opt/godot/godot`). Gezeichnet wird in Software: Aussehen lässt sich beurteilen, die Zeit auf einer echten Grafikkarte nicht. Vor „fertig“ `tools/pruefen.sh`.
- Vorlagen liegen in `vorlagen/atmosphere/`. Beim Übernehmen nach `scripts/` und `assets/` kopieren, Typen ausschreiben (`var x: float = …`), Werte aus JSON holen. Übernommenes mit Urheber, Lizenztext und NOTICE in `CREDITS.md` eintragen.
- **Globale Shader-Werte** (`wind`, `wind_time`, `clouds`) nur einmal anmelden und bevor der erste Shader geladen wird, der sie liest, sonst übersetzt er nicht. Einzelheiten in `atmosphere.md`, Abschnitt 6.
- Offene Fragen selbst entscheiden und im Fahrplan unter „Entscheidungen“ festhalten.

| Lage | Datei |
|---|---|
| Nebel, Lichtstrahlen, Himmel, Wolken, Nacht, Wetter, Wind | [atmosphere.md](atmosphere.md) |
| Streifen im Schatten, schwebende Schatten, weiche Schatten, SSAO, Spiegelung | [shadows.md](shadows.md) |
| alles andere (Wahl der indirekten Beleuchtung, Sonne, Lampen, Tageszeit) | weiter unten |

Light a scene on purpose: one key light the eye can name, the rest there to support it. Pick the global illumination
(GI) before placing a single light, since it decides what bounces.

## 1. Choose the GI by renderer and by game

| GI | Moves at run time | Needs | Use for |
|---|---|---|---|
| None, sky ambient only | everything | a sky or an ambient colour | outdoor scenes, stylised games, low-end targets |
| ReflectionProbe | static per probe (`update_mode` Always is expensive) | one box per room, `interior` on indoors | shiny floors and metals; the cheapest step up |
| LightmapGI | lights and geometry baked; dynamic objects lit by its probes | meshes with UV2 and `gi_mode` Static; baked in the editor on a GPU | fixed levels |
| VoxelGI | lights move, geometry is baked | a box per area; `bake()` works at run time too | rooms with moving lights or a time of day |
| SSIL | everything | nothing; only what is on screen bounces | small extra bounce on top of another GI |
| SDFGI | everything, large open worlds | nothing baked; cascades follow the camera | open worlds with a moving sun |

Godot's documented cost, cheapest first: ReflectionProbe, LightmapGI, VoxelGI, SSIL, SDFGI. In a
closed room lit through one window, VoxelGI raised the view's mean brightness 5.2x over no GI. SDFGI raised it 1.7x on
one software driver and almost not at all on a newer one, so check it on a real GPU. SSIL and the probe change it little.

- **Baking needs a GPU in the editor.** Our build machine cannot bake a LightmapGI.
- **Dynamic objects under LightmapGI** take indirect light from its probes (`generate_probes_subdiv`), never direct light
  from baked lights. Keep a moving character's key light `light_bake_mode` Dynamic (the default), or it goes dark.
- **Colour bleeding and bounces:** LightmapGI `bounces` (3), VoxelGI's `use_two_bounces`, SDFGI's `sdfgi_bounce_feedback`
  (0.5). Coloured walls bleed under all three; turn `sdfgi_use_occlusion` on when thin walls leak.

## 2. Leaks

Light through walls or dark seams is almost always density or thickness:

- Walls at least as thick as a VoxelGI cell (`size` / `subdiv`) or an SDFGI cascade's cell. Thin walls leak.
- `interior` on LightmapGI, VoxelGIData and ReflectionProbe indoors: the sky stops lighting the room through the walls.
- LightmapGI `texel_scale` up where seams show, and UV2 islands with padding: import the model with Light Baking set to
  Static Lightmaps, which unwraps UV2.
- Probe density where characters walk: `generate_probes_subdiv` 8 or 16, more probes by hand at doorways.
- Light `shadow_bias` and `shadow_normal_bias` only after the geometry is right; raising them hides peter-panning too.

## 3. Units and colour temperature

Off by default, `rendering/lights_and_shadows/use_physical_light_units`. With it on, values carry over from photographs:

| Light | Value | | Scene | Value |
|---|---|---|---|---|
| Sun, clear day | 100,000 lux (Godot's default) | | Candle | 13 lm |
| Overcast day | 1,000 to 10,000 lux | | Bulb, 60 W equivalent | 800 lm (bulbs 600 to 1,200) |
| Indoor room | 50 to 500 lux | | Streetlight | 60,000 lm |
| Moonlight | 0.1 lux | | Sky background | `background_intensity` 30,000 nits |

- **DirectionalLight3D takes lux; Omni, Spot and Area take lumens.** Omni, Spot and Area default to 1,000 lm.
- **Exposure is mandatory.** With physical units on, give the WorldEnvironment or the Camera3D a
  `CameraAttributesPhysical` (aperture f/16 outdoors and f/2 to f/4 indoors, shutter 1/50 to 1/100, ISO 50 to 400) or
  the view is white.
- **`light_temperature` (Kelvin) does nothing with physical units off.** Godot neither applies nor saves it. Measured in 4.8: 1,500 K and 6,500 K draw the same pixel with units off. With units on, 1,500 K turns white light
  orange (0.48, 0.17, 0.0). Without physical units, set `light_color` instead.
- Kelvin: candle 1,850, sunrise 1,850 to 2,500, warm bulb 2,700, noon sun 5,500 to 6,000, overcast 6,500 (white), shade
  7,500 and more. The temperature multiplies `light_color`, so keep the colour white.

## 4. Sun and sky

- **Physical sky:** `PhysicalSkyMaterial` (`turbidity` 10, `rayleigh_*`, `mie_*`, `sun_disk_scale`) takes its sun from
  the DirectionalLight3D whose `sky_mode` is Light and Sky (the default) or Sky Only. Rotate the light and the sky follows.
- **HDRI and IBL:** `PanoramaSkyMaterial` with an equirectangular `.hdr` or `.exr` lights the scene from the picture
  (`energy_multiplier`). Add a DirectionalLight3D for the sun's shadow, and lower its energy or the panorama's so the
  sun does not light the scene twice (the picture's sun already lights it). `sky_mode` matters only for Physical and
  Procedural skies, which draw the light's sun disk.
- **Ambient from the sky:** Environment `ambient_light_source` Sky (or Background, the default) with
  `ambient_light_sky_contribution` 1.0; lower it indoors without GI, and keep it at 1.0 when GI does the work.
- **Stylised:** `ProceduralSkyMaterial` colours, or a flat background colour with an ambient colour.
- **Fog, god rays, clouds, night, weather and wind:** [atmosphere.md](atmosphere.md); clouds with shadows that match
  them, and one `Wind` autoload whose global uniforms grass, water, particles and clouds all read.

## 5. Lights

- **Area lights** (`AreaLight3D`, new in Godot 4.7): a rectangle of `area_size` (1 x 1 m), `area_range` 5 m, `area_attenuation`
  1.0, with `area_normalize_energy` on so resizing keeps the total light. `area_texture` paints the light (a window, a
  TV). Godot's documentation says that
  under Forward+ one area light in view adds a cost to every object, so use them for hero lights, not ambience.
- **Projectors (gobos, cookies):** `light_projector` on Omni and Spot lights, a texture that shapes the light (blinds,
  leaves, a stained window). Godot has no IES profiles;
  a greyscale projector or the light's `*_attenuation` curve stands in.
- **Emission lights the scene** only through GI: SDFGI, VoxelGI and baked LightmapGI pick up `emission` with
  `emission_energy_multiplier`. Without GI, an emissive screen glows (with glow on) but lights nothing: add an OmniLight3D
  or an AreaLight3D beside it.
- **Limits:** Forward+ draws up to 512 clustered lights and decals in view (`rendering/limits/cluster_builder/max_clustered_elements`).
  Every renderer draws at
  most 8 DirectionalLight3Ds. Past a limit, lights skip meshes silently: split big floors so the lights near each mesh
  stay under the limit.
- **Shadows:** turn shadows off on fill lights. Acne, peter-panning, cascades, SSAO, SSR and probes: [shadows.md](shadows.md).

## 6. Lighting a shot on purpose

- **Motivated:** every light has a source the player could point at (a window, a lamp, a fire, the sky). A light
  with none is a fill, and it stays dim and casts no shadow.
- **Key, fill, rim (three-point):** the key sets direction and colour; the fill lifts shadows to 1/4 to 1/2 of the key
  and opposes it in hue (warm key, cool fill); a rim behind the subject separates it from the background. In a game the
  key is usually the sun or the room's practical light.
- **Bounce:** without GI, a dim Omni with no shadow at the floor where the key lands fakes the bounce.

## 7. Time of day

Rotate one DirectionalLight3D about X for the sun's elevation and about Y for its azimuth. Drive `light_temperature`
(or `light_color`) and `light_energy` (or `light_intensity_lux`) from curves over the day: about 2,000 K low on the
horizon, 5,500 K at noon, a moon at 0.1 lux and 4,100 K at night. Let PhysicalSkyMaterial follow the sun, or blend
two sky materials. Of the GI that bounces the sun, only SDFGI, VoxelGI (lights move, geometry baked) and SSIL (on screen) follow it as it moves; LightmapGI is
baked for one hour. Take a picture at
each key hour (dawn, noon, dusk, night) with `tools/schauen.sh`, with the hour set and held by the driver script.

## 8. Not in Godot 4.7.2

None of these exist in Godot 4.7.2 (nor in 4.8). Say so, use the substitute, and do not invent the API.

| Asked for | Godot instead |
|---|---|
| IES light profiles | `light_projector` texture or the attenuation curve |
| Light portals (windows guiding sky sampling) | `interior` on probes and lightmaps, an AreaLight3D in the window |
| DDGI, radiance cache, surfel GI, Lumen-style hybrid GI | SDFGI (dynamic), VoxelGI (moving lights), LightmapGI (baked) |
| ReSTIR, stochastic many-light sampling | the clustered renderer's light limits; fewer, larger lights |
| Hardware ray tracing: ray queries, BVH, TLAS and BLAS | none in the renderer. Physics ray casts are CPU-only and not for shading |
| RTGI | SDFGI or VoxelGI |
| RT reflections | ReflectionProbe, SSR, sky reflections ([shadows.md](shadows.md)) |
| RT shadows, translucency | shadow maps with PCSS, `shadow_opacity`, subsurface scattering |
| Caustics | a scrolling caustic texture in a projector or a Decal |
| Path tracing | bake LightmapGI with `quality` High or Ultra for stills |
| SVGF, NRD denoising | LightmapGI's `use_denoiser` at bake time |

Custom ray marching or noise in your own shaders is still possible: blue-noise
dithering beats white noise where a shader samples randomly (fewer visible clumps for the same sample count).

## 9. Check it

1. No warning from Godot about units, exposure or an effect in the output of `tools/schauen.sh`.
2. A picture of each level and each key hour with `tools/schauen.sh`; what an effect costs on a real GPU stays unmeasured
   here, so make each costly effect switchable in `data/settings.json`.
