# Chapter 2: Sound-design craft for action games

Confidence: **[src]** sourced; **[prac]** practitioner rule; **[inf]** our inference.

## 1. Every sound has a job

Before making a sound, write its one-line spec: **what it tells the player, how often it plays, its priority, its frequency lane, its length, its loudness target.** Supergiant (Darren Korb) frames game audio as three jobs: feedback on the player's inputs, situational awareness, and making actions feel satisfying [src]. A sound that does none of these is decoration and should be quiet or cut.

## 2. The layer stack

Most impacts, shots and hits are built from up to five layers [src: Violet Recording, Lior Tega, IRPR]:

| layer | job | band | length | notes |
|---|---|---|---|---|
| transient (click, crack, snap) | timing; the ear locks on to it | 1 to 8 kHz | 2 to 20 ms | very fast attack; slightly saturated; mixed hot for the first few ms |
| body | identity: what is it, what material | 150 Hz to 2 kHz | 50 to 250 ms | carries the character; saturate lightly for harmonics |
| sub / weight | size and force | 30 to 120 Hz, plus harmonics at 80 to 250 Hz | 80 to 400 ms | dry and short in fast games; a long sub smears rapid hits; small speakers can't play it, so add upper harmonics |
| tail | space and aftermath | depends | 100 ms to 1 s | keep cores dry; add the space with the room's reverb; short for frequent sounds |
| sweetener / mechanism | specific detail: casing, hammer, blade ring, sparkle | often 3 to 10 kHz | short | quieter; used sparingly; often placed just before the transient on guns |

Rules:
- **Start layers together**; a deliberate 2 to 10 ms offset between transient and body changes perceived size.
- **Give each layer its own band** (EQ them apart) so they don't mask or phase-cancel.
- **Glue** with gentle compression or saturation on the composite, without flattening the transient.
- **Layers come from one design.** Assemble a family from the same transient/body/sub set with variations, rather than generating each variant as an unrelated whole sound.
- **Sub-only is not weight.** A 40 to 60 Hz sine is inaudible on laptops, TVs and phones and is a boom on headphones. Weight needs 80 to 250 Hz harmonics and a transient.

## 3. Recipes by category

### Melee impact (the player's blade hit)
- Swing and contact are **separate events**. The whoosh says "I attacked"; the contact says "I hit". A whiff must sound clearly different from a hit [src: Hades talk and practice].
- Contact = transient (steel snap, 1 to 5 ms attack) + body (flesh/armour material, 80 to 200 ms) + small sub thump for heavy hits + optional sweetener on crits. Total 150 to 350 ms.
- **The contact is louder than the swing**, by 4 to 8 dB at the moment of contact. A whoosh louder than the hit makes every hit feel like a miss.
- Fire it on the contact frame (the first frame of hit-stop); do not delay it to the end of the freeze; drive audio on unscaled time.
- Per combo step: same family, pitch and weight stepping (light, light, heavy finisher: finisher lower, longer, +3 dB, with more sub and a tail).
- Different materials (flesh, armour, shield, goo) change only the body layer; the transient stays the same so the player always recognises "my hit".

### Whoosh / swing
- Noise through a band-pass that sweeps with the arc; peak at the fastest point; length from the animation (fast 100 to 200 ms, heavy 250 to 450 ms); lower and longer for heavier weapons. Quiet relative to the contact (prac).
- No impact baked into a whoosh. No tonal whistle unless it's the identity of the weapon.

### Gunshot
- Five layers: mechanism (hammer, click) slightly before, transient crack, body (the report), sub thump, tail (room or outdoor, distance variants) [src: Tega].
- Clip/saturate the transient before the limiter so it stays sharp. For rapid fire, keep every layer short.
- The player's gun owns the top of the mix by peak, but only if it's the main verb: the loudest sound should be the action the player does most and cares most about.
- Shell casings, cocking clicks and other detail layers are 12 to 20 dB under the shot and wide-spread in pitch (+-8%), and can be dropped entirely when many shots fire close together.

### Footsteps
- Per surface, 4 to 8 variants (heel and toe as separate pools if possible); pitch +-3 to 5%, volume +-1.5 dB; no repeats [src: CRI; prac].
- In a top-down action game, footsteps are **background**: 15 to 25 dB under the weapon hits. They play constantly (100+ per minute) and are the most fatiguing sound if loud or bright. Many top-down games make the player's steps nearly subliminal and give enemies none except heavy ones (as tells).
- Low-mid content (150 Hz to 1 kHz), short, no clicky top. Silence them during dashes and attacks.

### Player hurt (damage taken)
- Its own category, distinct from anything the player does to enemies: a different timbre (a crunch, a glass/electric crack, a grunt, a low "thud + ring"), slightly longer than other hits so it registers [src: student team study; prac].
- Briefly duck the music and other SFX (3 to 6 dB for 200 to 400 ms) so it cuts through.
- Scale with damage tier (small chip vs big hit). Add a low-health state (heartbeat, a low-pass on music, a breathing loop) that the player can turn off.
- **Must be audible on small speakers**: energy at 200 Hz to 3 kHz, not just a sub boom.

### Enemy hit and enemy death
- Enemy hit reactions are short, quieter than the player's contact, and coloured by enemy family. They are part of the player's hit feedback, so they should fuse with the contact sound, not compete: one composite, not three separate unrelated sounds stacked.
- Death = the final hit's contact + a removal layer (pop, dissolve, collapse) that is shorter and quieter. Many simultaneous deaths: one voice per group, a slight level boost instead of stacking.

### Enemy tells (telegraphs)
- Every attack that can seriously hurt gets a **consistent wind-up sound**, unique per enemy type, whose prominence scales with its danger [src: combat design references; Overwatch's priority thinking].
- Shape: a rising sound (pitch, filter or noise density) that **ends exactly at the strike frame**, plus a "lock" transient at the end. 0.4 to 1.0 s long; human reaction is about 0.2 to 0.25 s, so a shorter tell is not dodgeable [inf].
- Tells sit in their own lane (often 1 to 4 kHz presence, distinct from the player's lane), and are never ducked by the player's sounds. Route on SFX, never inside the music (a parry cue mixed into music became inaudible when players lowered music: Expedition 33 report) [src].
- Off-screen threats need the tell more than on-screen ones: keep distance attenuation gentle for tells.

### Projectiles
- Fire sound (short), travel loop only for slow or dangerous projectiles (quiet, panned), impact sound; incoming projectiles aimed at the player can get a subtle whizz.

### Pickups, rewards, stingers
- Bright rising two-note shapes in the music's key; scale with value; chain upward; on the exact frame (chapter 4 §4). Room-clear and reward moments belong to the music system's stingers (chapter 3).

### Ambience
- Layers: a long bed (30 s or more, or 2 to 3 loops of mismatched lengths so they rarely line up), plus randomised one-shot details with probability and a minimum re-fire time [src: CRI ambience tutorial; IRPR].
- No steady tone above 1 kHz (whines are the most fatiguing thing a game can play continuously). Beds sit very low (25 to 35 dB under hits) and are ducked by combat.
- Fade in over 1 to 3 s on room entry. Quieter during fights; it fills the silence after a fight.

## 4. Variation

- "Machine-gun effect": the same sample retriggered identically sounds mechanical [src].
- Pool with no-repeat random (Godot `AudioStreamRandomizer` default).
- Pitch spread: +-0.5 to 1 semitone (+-3 to 6%) for the player's own signature sounds; +-1 to 2 semitones for impacts, footsteps, debris; 0 for tonal UI unless stepped musically [src: Unreal guide ~+-10% cap; Roblox ~5% on gunfire; prac].
- Volume spread: +-1 to 2 dB; up to +-3 dB for background.
- Variant counts: frequent sounds (player attack, hit on enemy, footsteps) 4 to 8; normal 3; rare 1 to 2. Randomise **per layer** to multiply combinations (3 transients x 3 bodies x 3 subs = 27).
- Variation must stay **one sound**: takes 6 dB apart in loudness, or with different characters, read as "sometimes it's a different sound", which is worse than repetition.
- Combo escalation: step the pitch by scale degrees (1.059^n per semitone), cap after 5 to 8 steps, reset after 1 to 2 s idle [src: Peggle 2 / Prosser].

## 5. Feedback hierarchy

Order of importance (mix and voice-priority order) [inf, consistent with Overwatch and Korb]:
1. Threats to the player: tells, incoming attacks, damage taken.
2. The player's own actions and confirmations (hits landed, resource events).
3. Other enemy actions.
4. Pickups and UI.
5. Music.
6. Ambience.

Threats rank above the player's own sounds in *audibility* (never masked, never culled), while the player's hits rank highest in *loudness*. Enforce it with buses, sidechain ducking (enemy chatter ducked by tells and by the player's hits), voice priority and frequency lanes. Overwatch scored each enemy by threat to the listener (one aiming at you outranks one closer but ignoring you), and still had to iterate to make danger readable [src].

## 6. Timing and latency

- Onset inside the file under 5 ms for any action sound (trim pre-roll). An impact whose transient arrives 50+ ms late feels like lag; players blame the controls, not the sound.
- Total budget from input to heard transient: about 50 to 80 ms (frame + output latency + file onset).
- Hit-stop: sound plays at once, uninterrupted, and the freeze's length scales with the hit's weight.

## 7. Common amateur mistakes (checklist)

- Every sound normalised to full scale; no hierarchy.
- Whoosh louder than the hit; swing and hit indistinguishable.
- Several unrelated sounds stacked on one event (tick + thud + ping + squelch), each from a different source: a "sound salad" that blurs into noise.
- Pure-tone beeps for UI and hit confirms.
- Sub-only booms for weight (inaudible on small speakers, woofy on headphones).
- Bright, clicky high end on the most frequent sounds; steady whines in beds.
- Takes at different loudness; one take of a frequent sound.
- Long tails on frequent sounds, eating voices and blurring.
- Baked-in reverb from different "rooms" on every asset, so nothing sounds like it's in the same place.
- Music too loud, or music that never changes with the game.
- No silence: every moment filled.
- Clicks at file start/end, DC offset, clipping.
- Telegraphs too quiet, too short, or masked by the player's own sounds.
- Judging sounds one at a time instead of in the mix, at the rate they really play.
