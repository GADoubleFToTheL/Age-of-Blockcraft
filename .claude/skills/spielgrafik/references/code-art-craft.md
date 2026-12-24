# Code-art craft: making code-drawn game art look finished

For the agent that draws and for the independent reviewer who has to say why something looks cheap. Section numbers
are those of the original; gaps (13.1, 13.3, 14, 15) are parts that were removed. Numbers marked *house* are the
authors' own starting values, not taken from a source: check them against our own best picture before trusting them.

## 1. Why code art looks unfinished, and the order of work

Code art looks cheap for the same few reasons almost every time:

| Tell | What the eye sees | Where it comes from |
|---|---|---|
| Flat fills with a uniform outline | Clip-art or a vector icon set, not a world | One fill and one outline colour and width on every shape |
| No value plan | Everything is mid-grey once colour is removed, so there is no focal point | Colours picked one by one, never checked in greyscale |
| Light that is mentioned but never drawn | Objects float, with no form and no ground contact | No form shadow, cast shadow or contact shadow, and "lamp glow" is a faint alpha blob |
| Primitive characters | Lollipop heads on rectangles, stick legs, dot eyes, one body recoloured | Character built from bare primitives with no construction |
| Mechanical repetition | Stripes, planks and panels at an exact period | A fixed step with no jitter or variation |
| Dead motion | Things slide linearly; idle is still or uniformly jittery | Linear interpolation on raw time, random shake, nothing overlaps |
| UI from another product | A form glued onto a picture | Panels styled independently of the world's materials |

---

## 2. Value structure and composition

### Numbers (*house*)

- Greyscale range of the play area, using the perceptual lightness channel: 2nd percentile ≤ 0.25 and 98th percentile
  ≥ 0.85. This guarantees a real black and a real light somewhere.
- Dominant value group: ≥ 45% of the stage area.
- Focal region: its local contrast is the highest in a 4×4 grid of the squint view. Focus comes from contrast,
  not from detail alone.
- No UI panel is more than half empty.

### Recipe: greyscale and squint view

Check both every round (Pillow is enough): greyscale with the weights 0.2126 / 0.7152 / 0.0722 for R, G, B;
for the squint test scale that picture down to 1/16 and back up. What survives is the value plan.

---

## 3. Colour

### Numbers (*house*)

- A ramp has 5 steps: deep shadow, shadow, base, light, highlight. Perceptual lightness steps of about
  0.08–0.12, with hue shifted 8–20° per step toward the light colour going up and toward the
  ambient colour going down. Chroma peaks at the base or light step and drops 30–50% at the
  highlight.
- Consistency comes from role organisation and shared ramps, not from few hues.
- High-chroma pixels (perceptual chroma > 0.12): ≤ 10% of the frame, and most of them in the focal
  region and the signal elements.

### Recipe: 5-step ramp from one base colour (Python, uses our Malkasten)

The original moved each step 12 % of the way to the target hue, which is often far too little. Here the
degrees per step are fixed (8 to 20) and stop at the target.

```python
import numpy as np
from malkasten import oklab, from_oklab, rgb   # tools/malen/

def farbtreppe(basis, licht=75.0, schatten=265.0, stufe=0.1, grad=14.0):
    """[deep, shadow, base, light, highlight] as "#rrggbb", input for malkasten.ramp(value, colours)."""
    L, a, b = oklab(rgb(basis)); C = np.hypot(a, b); h = np.degrees(np.arctan2(b, a))
    out = []
    for k in (-2, -1, 0, 1, 2):
        d = ((licht if k > 0 else schatten) - h + 180) % 360 - 180        # shortest way to the target hue
        w = np.radians(h + np.clip(d, -grad * abs(k), grad * abs(k)))
        c = C * {2: 0.6, -2: 0.85}.get(k, 1.0)                            # chroma peaks in the middle
        lab = np.array([np.clip(L + k * stufe, 0.12, 0.97), c * np.cos(w), c * np.sin(w)])
        out.append("#" + "".join("%02x" % round(v * 255) for v in from_oklab(lab)))
    return out
```

On a nearly grey base colour a hue shift is invisible (chroma close to 0): choose tinted light and shadow colours by hand.

---

## 4. Light and material

### The light model to draw (from the classic academic sequence)

Every lit object shows, in this order from the light: **highlight → light (local colour) →
core shadow (the darkest band just past the terminator) → reflected light (a dim bounce from
the floor or nearby surfaces) → cast shadow → contact or occlusion shadow** (the darkest,
tightest shadow where the object touches the ground). Drawing even three of these (light, core
or form shadow, contact shadow) turns a sticker into an object.

Rules we apply:

- **One key light direction for the whole frame**, written down in our STIL.md, used by every picture. A second, colder fill (the ambient light) colours the shadows.
- **Shadows are hue-shifted and multiplied, never black at an alpha.** Multiply with the deep step of the ambient ramp.
- **Every object that stands on something gets a contact shadow.** A tight dark core plus a wide
  soft falloff.
- **Rim light separates characters from the background.** Give each role a recognizable silhouette
  first, then use rim highlights for separation from the scene.
- **Material is mostly in the highlight**:

| Material | Value range | Highlight | Texture | Notes |
|---|---|---|---|---|
| Polished brass and gold | Very wide (near-black to near-white) | Crisp bands along the form, tinted by the light | Faint brushed streaks | Dark reflections are what make metal look metallic. A uniform yellow reads as plastic. |
| Marble | Narrow, light | Broad and soft, with one crisp sheen at a grazing angle | Veins from layered noise, very low contrast mottling | The veins wander and branch, they are never one bezier |
| Varnished wood | Mid | Soft streak along the grain | Grain stretched 20–40× along the plank, plank-to-plank tone jitter | Plank ends are staggered, seams are darker below and lighter above |
| Cloth | Mid, low contrast | None or very soft | Folds from the silhouette, fine weave noise | Folds radiate from stress points (shoulders, elbows, waist) |
| Paper | Light, narrow | None | Fibre noise, slight edge darkening | Off-white, never pure `#fff` |
| Skin | Mid-light | Soft on forehead, nose and cheek | None at game scale | A warm, saturated band at the terminator stands in for subsurface scattering |
| Glass and windows | Takes the value of what is behind or reflected | One diagonal sheen streak | None | Darker at the top inside a lit room at night |

### Recipe: form shading of a closed shape, in this order

1. The whole shape in the shadow step.
2. The same shape shifted toward the light, clipped to the silhouette, in the base step. The crescent that stays
   dark is the core shadow: 0.12 to 0.25 of the shape size reads as a rounded form, under 0.06 as a misregistered print.
3. A soft radial light falloff in the light step, centred a quarter of the size toward the light, radius 0.45 of the size.
4. Reflected light: base step at about 33 % from the bottom edge up to 30 % of the height, fading out.
5. Optional rim: the shape minus a copy of itself shifted away from the rim light.

### Recipe: contact shadow and ambient occlusion

- Two flattened soft ellipses (height 0.28 of the width), multiplied, in a hue-shifted dark such as `#2a2540`, not black:
  a wide one (radius 1.3 × object width, 22 %) and a tight dark core (0.55 × width, 45 %).
- Corners: a multiplied band in the deep step at 35 %, fading to nothing.

### Low light

A translucent dark layer over the picture does not look like night. It greys every colour toward one value and kills
contrast and chroma. Real low light keeps local contrast in lit areas and loses it in unlit ones: lower and tint
the ambient light, make the lamps strong and warm, and keep emissive things bright.

---

## 5. Texture and materials

Our Malkasten already has seeded, tiling noise (`noise()`, with `stretch`), cells and scattered points. Derive every sample
from the seed and the position, so that rebuilding a picture always gives the same result.

- **Planks**: staggered ends; tone jitter per plank up to ±12.5 % of the ramp; grain stretched about 40:1 along the
  plank; faint figure lines (8 %); dark seams, and just below a seam a thin line about 8 % lighter, where the bevel
  catches the light.
- **Veins in stone**: thin, dark, branching, distorted by noise, over soft mottling at a second, finer scale.
- **Plaster and other calm surfaces**: two scales only, broad mottling (about 15 % of the ramp) and fine noise (about 6 %).

In a block picture the row height and the plank length must divide the picture width exactly, or it does not tile (the
original wood recipe, 22 px rows and 160 px planks, did not and was removed).

---

## 6. Line work

- **Line weight is a hierarchy.** Outer silhouette lines are thickest, interior form lines
  thinner, texture lines thinnest. Background objects get thinner lines or none at all. One
  uniform width on everything flattens depth and reads as an icon set (*house*: at
  1× scale, silhouette 2.5–3.5 px, interior 1–1.5 px, far background 0–1 px).
- **Coloured lines.** Draw a line in the deep step of the object's own ramp, not one global
  ink. A single ink is a deliberate comic-book choice. If you make it, keep it and add tapering
  (vary the width along the stroke) so it looks drawn.
- **Lighter lines on the lit side, heavier on the shadow side** suggests light even in a
  flat style.
- Prioritize distinctive silhouettes with rim highlights rather
  than dark outlines.

---

## 7. One stylisation

Our style is fixed in STIL.md. Mixing stylisations (vector characters on a painterly background, pixel icons in a
vector UI) is the most common source of "not one game" incoherence.

| Style | Looks finished when… |
|---|---|
| **Painterly 2D** (textures, icons) | edges vary (hard at the focus, soft elsewhere), there is colour noise inside planes |
| **Flat shapes with painted light** (UI) | values are planned, every shape is shaded, line weight is varied |
| **Low-poly or toon 3D** (world, figures) | the light is designed (key, fill, rim, AO), there are fog layers, the silhouette reads from the camera |

---

## 8. Character construction from a parts kit

### Principles

- **Proportions set the genre.** Chibi is 2–3 heads tall, cartoon 3–5, stylised 6–7, realistic
  7–7.5, heroic 8. Pick one range for the cast and stay in it.
- **Construct, don't assemble primitives.** A body is a torso mass (rib cage plus pelvis), a
  neck, shoulders that are wider than the head, arms that end in hands, and legs that end in
  feet. Even at 90 px tall, hands and feet (two or three shapes each) and a neck are what
  separate a character from a lollipop.
- **Silhouette first.** Every character kind must be identifiable from a filled black
  silhouette at play size. Vary height, width, head shape, headgear, the prop each carries, and pose. If
  two kinds differ only in colour, they fail.
- **Shape language for personality.** Round shapes read friendly or soft. Squares read stable
  or stubborn. Triangles and points read dynamic or threatening. Give each archetype a dominant shape.
- **Outfit as role.** What someone wears and carries should tell you what they do before any UI does.
- **Expression and pose carry emotion.** Use eyebrows (angle), eyes (open, closed, wide, looking
  away), mouth (5–6 shapes), and the line of action through the body. A body that faces the
  camera with straight legs is a police lineup. Turn people three-quarter, tilt the head,
  weight one leg.
- **Variation without recolouring.** Have ≥ 3 body types per sex or age band, ≥ 4 head or hair
  shapes, and props per role. Recolour on top of that, never instead of it.

---

## 9. Animation in code: the 12 principles applied

The twelve principles: squash and stretch, anticipation, staging, straight-ahead and pose-to-pose
action, follow-through and overlapping action, slow in and slow out, arcs, secondary action,
timing, exaggeration, solid drawing, and appeal. How each principle maps to code:

| Principle | In code |
|---|---|
| Squash and stretch | Scale about the contact point, preserving area: `sy = s`, `sx = 1 / s`. Use it on landing items, bouncing UI chips, a character's hop. Keep it to 0.8–1.2 except for comedy (*house*). |
| Anticipation | Before the main move, a small opposite move for 60–150 ms: a character leans back before stepping, a button sinks before the panel opens. |
| Staging | Only one thing moves big at a time. Keep the rest calm during an event (an age reached, an attack starting). |
| Straight-ahead vs pose-to-pose | Pose-to-pose means keyframed tweens between authored poses (UI, gestures). Straight-ahead means simulation (particles, springs, cloth). |
| Follow-through and overlap | Parts settle after the body stops: hair, a hat, a coat hem, a carried bag. Use a spring per secondary part, offset in phase. |
| Slow in and slow out | Ease every tween (below). Linear motion only for constant mechanical motion (a clock hand, a conveyor). |
| Arcs | Thrown and moving things travel on arcs, not straight lines. Use a parabola or bezier for thrown things and a head bob on a walk. |
| Secondary action | Supporting motion: a villager taps their foot while waiting, a lamp sways. |
| Timing | The number of frames sets weight. Light things are fast and bounce; heavy things are slow and settle. See the timing table below. |
| Exaggeration | Push key poses beyond realism at the moment of meaning. |
| Solid drawing | Characters keep volume when they turn or squash. Don't let parts swim or detach. |
| Appeal | Clear silhouettes, an asymmetric pose, readable faces. |

In Godot the easings are `Tween.TRANS_*` with `EASE_*`; `TRANS_BACK` overshoots by about 10 %. For smoothing toward a
target use `x += (target - x) * (1.0 - exp(-rate * delta))`, never `x += (target - x) * k`: that depends on the frame rate.

### Idle and walk

- Breathing: pivot at the feet, 1–2 % vertical scale, period 2.8–4 s, random phase per person.
- Walk: two body bobs per stride, legs opposed, arms counter-swing (about 0.35 rad against 0.5 rad for the legs), the head lags by about 0.1 cycle.
- Blink: every 2–6 s (random), eyes closed for 100–140 ms.
- A burst of thrown things: stagger 35–70 ms with jitter, so it never reads as a chain.

### Timing table (*house*, at 60 fps)

| Event | Duration | Ease |
|---|---|---|
| Hover response | 80–120 ms | easeOutCubic |
| Button press (down / up) | 60 / 120 ms | easeOutCubic / easeOutBack |
| Panel or card enter | 220–320 ms | easeOutCubic or easeOutBack |
| Panel exit | 150–200 ms | easeInCubic |
| Small thing flying to its target | 420–560 ms | anticipation + easeInOutCubic + settle |
| Screen flash | 1–3 frames | none |
| Screen shake | 150–400 ms | decaying trauma (§11) |

---

## 10. Environment set dressing and detail density

- **Three density zones.** The focal zone has the highest detail and sharpest edges. The
  secondary zone, where play also happens, has medium detail. The rest is calm, with large
  shapes, texture, and light falloff. Calm does not mean empty: a calm wall still has plaster
  mottling, a light gradient, a baseboard and corner AO.
- **Storytelling props in clusters.** Group props in clusters of three (big, medium, small) with overlap, not
  spread evenly.
- **Wear where hands and feet go.** Darker, smoother wood on edges people touch, a worn path toward the door.
- **Break repetition.** Every repeated element (planks, stripes, panels, chairs) gets per-item
  jitter in tone (±4–8% L), size (±3–6%), rotation (±1–2°) and spacing, plus one or two
  intentional exceptions: a missing tile, a different chair, a crooked frame.
- **Each object's state is visible.** Use the game's data to drive dressing, for example a storehouse whose fullness shows as stacks.

---

## 11. Depth and effects

### Depth

- **Atmospheric perspective.** Distant things get lighter, lower in contrast, lower in
  saturation and closer to the sky or haze colour.
- **Edge control.** Hard edges at the focal point, softer edges in the background. Mixing lost
  and found edges is a large part of what makes painted art look intentional.

### Effects (VFX) timing and readability

- **Three phases**: anticipation (build-up, telegraph) → impact (the brightest and biggest moment,
  1–3 frames) → dissipation (longest, decaying). Most cheap effects have only the middle.
- **Size feedback to the action.** Add tweening, colour, flashes and particles one at a
  time so they remain distinct. Check that the strongest effect still leaves the next action readable.
- **Drive screen shake with decaying noise amplitude.** Keep a 0–1 impact value and let it
  decay over time. Square the value to taper the motion and scale coherent noise by that magnitude.

- **Particles**: few, purposeful (6–20 per event, *house*), with size over life (fast grow,
  slow shrink), colour over life (hot to cool, bright to the shadow ramp), and alpha fading to
  zero. Spawn from the source, on arcs, with drag.
- **Glow**: additive only over dark backgrounds and in small areas. On a light
  background additive blending washes to white and reads as "cheap glow".
- **Telegraphing state**: an event should be *seen* before it is read. The world changes first, only then does the text appear.

---

## 12. UI art integration

- **One world, one material family.** The UI is made of materials from the world, in the same palette ramps, lit from the same direction (a 1 px light edge on the
  light side, a shadow on the other).
- **Diegetic where it helps.** Show the state in the world first; the HUD repeats it compactly. In-world readouts make the world feel alive and
  reduce the HUD.
- **No empty panels.** A panel that is more than half empty at its typical state is a layout
  bug. Size panels to content, or fill them with the world.
- **Typography matches the period and the material.** One display face for titles, one text face for reading. Use tabular figures for
  numbers that change.
- **Overlays never cover the focal point.** Toasts and summaries go in reserved bands, and a
  modal dims the world with a tinted multiply rather than flat black at an alpha.

---

## 13. Graphic identity: frame, background, UI and characters as one art direction

Sections 2–12 make each element finished. This section makes them **one game**. A graphic
identity is a single concept that explains every visual choice on screen: the frame around the
world, the space outside the world, the UI skin, the characters, and the big moments. The test:
crop any 10% of a screenshot (a button, a corner of background, one character) and the game is
still recognisable.

### 13.2 Keeping the identity together

1. **Share three things across all layers** (world, UI skin, figures, title and menu pictures): the same small UI
   palette (an ink, a paper and one accent, plus the role colours), the same line weight and shadow style, and the
   same angle or corner language (rounded vs slanted vs scalloped).
2. **Map state to the identity**, not to overlays: calm, tension and night are different light and colours (§4), never
   a translucent rectangle.
3. **Design the two or three ceremonies**: the moments the game is about. Each gets staging, anticipation, a reveal
   and an aftermath (§9, §11).
4. **Check identity with crops.** Cut ten random 10 % crops from the pictures. Each should be recognisable as this
   game, and none should look like a default component.

**Ceremony moment** (the structure, for any key check or reveal):

| Beat | Duration (*house*) | What happens |
|---|---|---|
| Hush | 150–250 ms | The light changes and the camera pushes in |
| Build-up | 400–900 ms | The object of chance or judgement appears big |
| Reveal | 80–150 ms | A snap: overshoot (easeOutBack), a flash for 1–2 frames, a sound |
| Result | 600–1200 ms | The outcome in the role colour, a short line of text, and characters reacting in the world |
| Release | 200–300 ms | Back to the play view, with the consequence visible in the world |

Always skippable after the first time, and never longer than about 2.5 s in total.

---

## 16. Sources

- Björn Ottosson, *A perceptual color space for image processing* (2020)
- Raymond Schlitter, *Pixelblog 1: Color Palettes*
- Richard Williams, *The Animator's Survival Kit* (2001); the twelve principles of animation (1981)
- Arthur Wesley Dow, *Composition* (1899)
- Everything marked *house*: the authors' own values, unverified.
