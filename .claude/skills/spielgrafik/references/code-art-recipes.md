# Looks that code reaches reliably

Code reliably reaches the rendering rules of a beautiful scene: palette, light, fog, composition and UI area. Our style
is fixed in STIL.md: this is a toolbox for light, fog and colour inside it, not a menu of new styles. Numbers marked
*start* are uncalibrated starting values; test them on our best and on a known bad picture before using them as a limit.
Numbers of the original are kept (4 to 8 were removed).

### 1. Warm-fog low poly

≤7 main colours in ≤2 hue families; no pure white or black (*start* L* 3–97); fog colour = sky at the horizon (*start* ΔE < 8); two-colour vertical gradient background; hemisphere + **tinted** ambient + one shadowing sun; flat shading with visible facet contrast; constant small motion.

### 2. Atmospheric landscape

Warm sun ~1.0–1.5, blue sky fill ~0.2, warm bounce ~0.3 opposite the sun; albedo ~0.2; exponential fog warmer toward the sun; far hills brighter, bluer, less saturated; horizon at or below the upper third with a leading line; UI < 3% (*start*).

### 3. One palette texture

Every colour from one small palette texture or ≤5 colour masks; change mood by swapping palettes, not relighting; grey-scale shows three value bands (*start* ≥10% each); one sun, lifted shadows, light fog.

### 9. Dark field, point lights

Near-black areas can isolate a focal action; a few coloured point lights frame the composition; emissive accents ignore light and fog; brightest area at the player or the goal (*start* 10–35% lit).

## Traits to try where they fit
1. Colour has one source (palette texture, colour masks or a fixed table); no object brings its own random colour.
2. Value first, hue second: check the palette in grey-scale.
3. Fog and sky are the same colour, so the world never shows its edge.
4. Simple light, but tinted: warm sun, cool fill, warm bounce; ambient is never neutral grey.
5. Few object kinds, many instances, one focal point.
6. Subtraction: remove systems and detail until the read is clear.
7. Composition before props: low horizon plus a leading line.
8. UI almost absent or drawn as part of the scene.
9. Everything moves a little: grass, leaves, water, cloth.

## Common failures in agent-made games
1. UI or foreground panels cover faces, tools or results.
2. Unresolved values and palette: generic silhouettes, no focal point.
3. One hue everywhere, or all values crowded into the mid-tones.
4. Engine defaults: saturated blue sky, saturated green grass, pure white highlights, neutral ambient, fog that does not match the sky.
5. Rewarding "fully procedural" by itself; procedural is a means, the rules above make it beautiful.
6. Too few, too sparse props, or decoration everywhere.
