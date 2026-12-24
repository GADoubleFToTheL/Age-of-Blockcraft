# Art review rubric (scale 1 to 10)

Ten dimensions with level descriptors concrete enough that two reviewers land on the same number, the definition of a
serious defect, and the way to compare. "craft §" points to [code-art-craft.md](code-art-craft.md).

The original scale of 1 to 5 was doubled. Odd numbers: the level below is fully met and part of the next one.

---

## 1. Levels: what each number means

| Level | Name | Meaning |
|---|---|---|
| 2 | Placeholder | Temporary primitives, incomplete art layers or visible rendering defects dominate the scene. |
| 4 | Prototype | The visual intent is apparent while core scene elements still need final treatment. |
| 6 | Competent (hobby project) | The scene is consistent and legible. The focal point and defining visual traits are only partly readable at thumbnail size. |
| 8 | Professional (can be sold) | Holds up at thumbnail size. The gaps only show at 100% crops or over long play. |
| 10 | Flagship (a model for others) | Also finished at 100% crops. Choices are deliberate and consistent everywhere. |

**How to score a dimension**: read the descriptors from level 4 upward. The score is the highest
level whose **every** criterion is met by **every** shot where the dimension is visible. The
first unmet criterion decides, and you write that criterion down with the shot that fails it.
This "weakest shot, first failed criterion" rule is what makes two reviewers agree: they argue
about one named criterion on one named shot, not about overall impressions.

---

## 2. Dimensions and level descriptors

### 2.1 Silhouette (shape language, character and object design)

| Level | All of these hold |
|---|---|
| 4 | Characters and key objects are recognisable as what they are. They are not geometric placeholders (lollipop heads, rectangles, circles standing in). |
| 6 | Every character kind can be told apart from its **filled black silhouette** at play size, because it differs in at least two of: height, width, head or hat shape, prop, pose. Characters have a neck, hands and feet. No two kinds share one body template recoloured. Key objects have a distinctive outline. |
| 8 | The shape language matches the STIL.md intent (for example, round = friendly, angular = threat) and is consistent across characters, props and UI. Poses are not frontal or symmetric. There is a line of action, weight on one leg, and a head tilt. Expressions (brows, eyes, mouth) change with state. Line weight follows a hierarchy (craft §6). |
| 10 | Silhouettes are iconic: a stranger can name each archetype from the silhouette sheet alone. Proportions are consistent across the cast. The cast looks designed as a set, at the level of our best figure. |

### 2.2 Material

| Level | All of these hold |
|---|---|
| 4 | Each surface has its own colour, and there is some variation (not single flat fills everywhere). |
| 6 | Each main material is identifiable without context: wood reads as wood, metal as metal, stone as stone, cloth as cloth. Large surfaces have texture at ≥ 2 scales (craft §5). Repeated elements are not mechanically identical. |
| 8 | Highlights are material-specific: banded and high-contrast on metal, broad and soft on stone, along the grain on wood. There is wear where hands and feet go. No visible tiling or exact periodicity. The texture amplitude is restrained (it never reads as noise or dirt). |
| 10 | At 100%, the micro-detail at focal points is convincing, and material transitions (edges, seams, joints) are resolved. |

### 2.3 Lighting (and value structure)

| Level | All of these hold |
|---|---|
| 4 | There is a light idea (lamps, windows, a time of day) visible somewhere in the frame. |
| 6 | One key light direction is applied consistently. Objects have a form shadow, and everything standing on a surface has a contact or cast shadow. Shadows are hue-shifted, not grey or black at an alpha. The **greyscale** frame has a real dark and a real light. |
| 8 | There is a clear value plan: in the **squint** view, the focal point is the strongest contrast, and the frame resolves into 2–4 value groups with one dominant. There is rim light on characters, ambient occlusion in corners and at contacts, and light pools that actually light the surfaces under them. Dim and night states keep contrast in the lit areas. |
| 10 | The lighting creates mood. Secondary bounce, emissive sources, atmosphere and light colour all come from one design, and the lighting still reads at thumbnail size. |

### 2.4 Animation

| Level | All of these hold |
|---|---|
| 4 | Things that change state move, rather than popping. |
| 6 | Movement has authored timing. On a walk the support changes visibly as weight shifts. Something is alive at idle: breathing, blinking, ambient motion. There are no unintended pops, jitter or frame-rate dependent changes in speed. |
| 8 | Anticipation and settle on the main actions. Follow-through on secondary parts (hair, coat, bags). Thrown objects travel on arcs. The timing matches the weight (light vs heavy). Characters react to events (they look, flinch, cheer). |
| 10 | Motion carries personality: archetypes move differently. Event choreography is staged (one big thing at a time). |

### 2.5 Effects (VFX and feedback)

| Level | All of these hold |
|---|---|
| 4 | Important events have some visual feedback. |
| 6 | Effects have anticipation → impact → dissipation phases. Particles fade and shrink rather than vanishing. Effects don't hide the play or the focal point, and there is no cheap additive glow over light backgrounds. |
| 8 | Feedback is sized to importance. Screen shake is noise-based and decays. Effects share the palette and the light. Events are telegraphed visually before text explains them. |
| 10 | The effects are a signature: memorable, readable and polished. |

### 2.6 Composition (framing, focal hierarchy, density)

| Level | All of these hold |
|---|---|
| 4 | The play area is visible and not clipped. |
| 6 | No bars, no void, no unloaded edge of the world is visible. The UI does not squeeze the world. There are no tangents between major shapes. The picture is crisp. |
| 8 | A single focal point per state, where contrast, saturation, edge sharpness and detail converge. Foreground, middle and background planes overlap. Detail density is graded: high at the focus, calm (but not empty) elsewhere. Groups are varied, not lined up in rows. |
| 10 | Each key state is framed as deliberately as a key-art illustration. The composition guides the eye through the decision. |

### 2.7 Palette (colour harmony)

| Level | All of these hold |
|---|---|
| 4 | Colours come from a stated palette, and there are no clashing primaries. |
| 6 | Every colour belongs to the STIL.md palette ramps. Role colours are unique: the danger colour is used only for danger. Shadows and lights shift in hue, not only in value. |
| 8 | There is a saturation hierarchy, with the highest chroma at the focus and on signals and calm large areas. Gamut is limited, so everything reads as one light condition. Day, night and event states each have a designed palette, not a filter. |
| 10 | Colour is a signature, recognisable from a blurred thumbnail. |

### 2.8 UI integration

| Level | All of these hold |
|---|---|
| 4 | The UI is legible and doesn't overlap itself. |
| 6 | The UI uses the world palette and fonts from STIL.md. No panel is more than half empty in its typical state. Overlays never cover the focal point during play. Controls look pressable and have hover and press states. |
| 8 | The UI is built from the world's materials (paper, brass, wood, enamel and so on), with the same light direction and line weight as the world. State shows in the world first and the HUD repeats it. Transitions are eased and short. |
| 10 | The UI feels like part of the world: you could not swap it for a generic UI kit without the game losing its identity. |

### 2.9 Art direction (distinctive, cohesive graphic identity)

The identity is the one concept that ties the frame, the space outside the world, the UI skin,
the characters and the big moments together (craft §13).

| Level | All of these hold |
|---|---|
| 4 | STIL.md names a concept, and at least one layer (world, UI or background) visibly follows it. |
| 6 | All four layers (frame, background, UI skin, character conceit) follow the stated concept. The UI shares the world's palette, line weight and corner or angle language. No layer looks like a default component or a different product. |
| 8 | **Crop test**: of ten random 10% crops from the shot set, at least 8 are recognisable as this game. Game states change the identity's own colourways and light, not overlays. Characters react in the world. The key moments are staged as ceremonies. |
| 10 | Memorable at a glance: a stranger shown one thumbnail could pick this game out of a lineup of the genre. Apply the game's distinct visual identity consistently across the scene. |

### 2.10 Life (cast, interaction and spatial staging)

| Level | All of these hold |
|---|---|
| 4 | A character is visible and can move or speak, but has no continuous purpose in the place, or the space reads as flat. |
| 6 | Two or more distinguishable characters share a legible layered or 3D space. The player sees an actor react to each of their actions. |
| 8 | During a quiet beat characters pursue visible goals and look toward their work or partners. Different outcomes get different performances, with readable anticipation, impact and recovery. |
| 10 | Cast, camera and props compose each important moment. Relationships and stakes come through movement, responses and short exchanges at play speed. Location, actor, action and consequence remain immediately readable under pressure. |

---

## 3. Serious defects ("muss")

**Definition.** A defect that a typical buyer would notice **within three seconds at normal viewing size** and call
cheap, broken, unreadable or ugly. It would not survive in a screenshot on a store page. Name the picture and the area.

| Defect | Test |
|---|---|
| Blurry or upscaled world or icon | soft edges next to crisp text at 100% |
| Void, unloaded edge or bars visible | by eye |
| Placeholder geometry standing in for characters or units | silhouette sheet (4.3) |
| One body template recoloured for different characters | silhouette sheet: outlines nearly identical |
| Unlit flat fills across the world (no form or contact shadows) | greyscale view |
| A dim or night state that is a translucent veil (grey mud) | colour and greyscale view |
| UI covering the focal point during normal play, or text overlapping or clipped | normal-size picture |
| Panels that are mostly empty | by eye |
| Obvious tiling, z-fighting, flicker, popping or sliding feet | 100% crops and a series of frames |
| Emoji or system glyphs used as art; text baked into images | inspection |
| World, UI and figures read as unrelated products | the crop test: fewer than 5 of 10 crops recognisable |
| Missing or placeholder textures | log and picture |

**Usually "soll"**: mechanical repetition that is only visible at 100%; a weak but present idle motion; one prop with an
unclear read; slightly uniform line weight.

**Minor**: small inconsistencies at 100% that a player would not notice in play.

Count distinct defects, not instances. A defect that is fixed in some pictures but not in others is still open. If you
are unsure, apply the three-second test on the thumbnail; still unclear means "soll".

---

## 4. Comparison

### 4.1 Pairs, without knowing which is which

- Compare the new picture with the picture from before the change and with our own best picture of the same kind (wide
  view, close-up, busy moment, UI-heavy view). No pictures from other games.
- Same view, same crop, same size. Keep one uncropped game view for composition and UI.
- Left and right in random order, neutral file names. For each pair and dimension record which side is more finished, or
  "can't tell". Only then is it revealed.
- Worse than our best at **thumbnail size** (about 320 px wide): that dimension is 6 at most. Worse only at 100% crops:
  8 at most.

### 4.2 Views to check, per picture

| View | How | What it reveals |
|---|---|---|
| Thumbnail | whole frame at about 320 px wide | first-glance read, focal point, overall harmony (the three-second test) |
| 100% | not scaled | crispness, edge quality, texture, small defects |
| 100% crops (about 400×400) | focal point, one character, the busiest material, the UI-world boundary, one frame corner | material, line weight, UI integration |
| Greyscale | luminance only (craft §2) | value plan: is there a real dark and light, and is the focal point the strongest contrast? |
| Squint | greyscale downscaled to 1/16 and back | whether the composition survives as masses |
| Colour-only | heavy blur in colour | palette harmony, saturation hierarchy, role-colour misuse |
| Flip | horizontal mirror | composition balance; mirroring shows imbalances you have stopped seeing |
| Crop test | 10 random crops, each 10% of the frame area, shown without context | identity: is each crop recognisably this game? |

### 4.3 Silhouette sheet

Render every character kind (and the key objects) as a black fill on white, at play size, side by side. Can someone who
hasn't seen the game name or distinguish each kind? Record which pairs are confusable.

### 4.4 Motion

Look at a series of frames around idle and around the largest event: pops, sliding feet, linear tweens, unsynchronised
parts, effects that end abruptly. What the pictures cannot show is reported as not checked, never guessed.

---

## 5. Two reviewers, verdict

- A difference of 1 or 2 on a dimension: take the lower score. More: each names the shot and the first unmet criterion.
  The lower score stands unless the other reviewer can show the criterion is met in that shot.
- Good enough: no "muss" open. The weakest picture and dimension decide, never the mean. "Can be sold"
  stays at 8.
- Never loosen a number to make a round pass. If evidence is missing, name it.
