# Chapter 1: Mixing and loudness

**[src]** read in a primary or near-primary source; **[prac]** practitioner rule; **[conv]** convention or our synthesis.

## 1. Loudness targets

- **Sony ASWG-R001 v1.10 (2013)** [src, read in full]: home console mixes **-24 LKFS +-2** (LKFS = LUFS); portable -18 +-2. Older documents say -23 (v1.0, 2012). Measured on the **whole mix**, not dialogue-gated, over **at least 30 minutes** of representative play, with BS.1770 meters. Content regularly hitting 0 dBFS is called bad practice.
- **IESD / G.A.N.G. recommendations v03.02 (2015)** [src]: -24 LUFS +-2 LU for Sony, Microsoft and Nintendo console titles; **true peak <= -1 dBTP**; mobile/handheld -16 LUFS +-2 with a loudness range (LRA) of 10 to 15 LU. Monitor at 79 dB SPL in a large room, about 76 dB SPL in a small one.
- **PC**: no standard. Many PC titles sit between -14 and -20 LUFS [conv]. Measured shipped games span about 14 LU (BioShock Infinite -11.8, Portal 2 -14.9, Batman AC -17.1, Borderlands 2 -19.6, Dishonored -23.1, Skyrim -26.0; a forum list, method unstated) [src, low trust]. Sony's 2013 study of 52 games averaged -17.8 LUFS; a 2020s hobbyist survey of 38 games averaged -20.6 (indie -21.6, AAA -19.3) [src].
- **Per category** (Skovde thesis 2023, nine AAA games, short-term loudness for effects and dialogue, integrated 30 s+ for music) [src, student work, approximate]: dialogue about -21, weapon/attack effects about -22, **combat music about -29, exploration music about -34**. So combat music sits ~7 LU under the weapons and exploration music ~12 LU under. Examples: Cyberpunk 2077 weapons -24, combat music -26, exploration music -30; The Last of Us Part II weapons -20, combat music -30, exploration -38.
- **For a PC indie action game played on a laptop or headphones** [conv]: target about **-18 to -20 LUFS integrated** over a 10+ minute capture, true peak <= -1 dBTP, LRA 10 to 18 LU. On a console build, -24.

**Windows** [src: EBU R128 / BS.1770]: momentary = 400 ms ungated; short-term = 3 s ungated; integrated = gated (absolute -70 LUFS, relative -10 LU); LRA = spread of short-term values (10th to 95th percentile after a -20 LU relative gate); true peak at 4x oversampling or more. For one-shots under 400 ms, integrated loudness is meaningless: use the loudest 400 ms (momentary max) or the loudest 100 to 125 ms.

## 2. Bus structure

- Mix **buses, not sounds**: group everything into a few buses that are also the player's sliders (Music, SFX, Voice/Dialogue, UI; Ambience optional), with sub-buses under SFX (player, enemies, world, foley) [src: Bridgett; Game Developer mistakes list]. The SFX slider must cover all non-music, non-voice sound.
- One limiter on Master as a **safety net** at -1 dBTP; if it is reducing gain more than occasionally, the mix is too hot [src: ASWG headroom; conv].
- Start every mix by **pulling everything down** from the dev build (Scarface's first step, "where everything ran at maximum") [src].
- Set the game-wide ducks first (dialogue, big threats, the hub vs combat) before per-event tweaks [src: Scarface].
- Snapshots (mix states): a default, combat, boss, pause, dialogue, low health, death. Only the highest-priority active snapshot applies to a group (Heavenly Sword's priority stack; LittleBigPlanet's master and child snapshots) [src].
- Fable II treated **attenuation radius as a mix parameter as important as volume** (a sword hit audible to 60 m, a scrape to 30 m), and bounded the range between the loudest sound (a troll slam) and the quietest baseline (player footsteps) [src].
- LittleBigPlanet turned looping sounds down automatically after about 15 s, ramping over 30 s: long loops should fade back as the ear gets used to them [src].
- Sessions run 4 to 10x longer than a film (Simon Ashby): fatigue is a design constraint [src].

## 3. Ducking and sidechain

- Ducking = turning one thing down while another plays. General values (broadcast sources, low authority): depth 6 to 12 dB, attack 10 to 80 ms, hold ~200 ms, release 250 ms to 1.5 s, ratio about 4:1 [src, low].
- **For combat** [conv]: big impacts and player damage duck music and other SFX by 2 to 4 dB (attack 5 to 10 ms, release 150 to 300 ms); dialogue and stingers duck music 6 to 10 dB (attack 20 to 50 ms, release 400 to 800 ms); enemy telegraphs duck enemy chatter by 3 to 6 dB.
- God of War: when a big enemy winds up, sidechain ducking pushes down what is already playing; dialogue kept clear by sidechain while incoming attacks stay audible [src].
- Doom: **the player's weapons never duck**, not even for VO [src]. Pick one class of sound that is never ducked: the player's main verb.

## 4. HDR audio and priority

- **Frostbite HDR** (DICE, Battlefield Bad Company): assets carry logical loudness values; the loudest current sounds set a moving window and quieter ones are attenuated or culled. It is a culling system with priority = loudness, not compression. In Battlefield 4 player foley was removed from HDR so explosions no longer culled footsteps [src].
- **Wwise HDR** (Ashby; best-practice articles): the listening room reproduces only ~40 to 50 dB of range; author sounds around 0 dB and let loud ones push the window; let only the **transient** of loud sounds move the window (a tail threshold 3 to 6 dB under peak); keep UI, music and narrator out of HDR; badly set attack/release causes pumping [src].
- **Overwatch** dropped HDR for a threat/importance system (chapter 8) [src].
- For a small game [conv]: a simple priority scheme is enough: categories with voice budgets, threat sounds immune to culling, and a short duck of everything else on the most important events.

## 5. Voice limits

- Per-sound caps and retrigger windows; a resolution rule at the cap (prevent new / stop oldest / stop farthest / stop lowest priority / stop quietest); fade stolen voices (Unreal "voice steal release") instead of cutting [src: Unreal concurrency docs].
- Merge identical sounds triggered in the same frame into one slightly louder play (+1 to +3 dB) rather than stacking [src, low trust; conv].
- Starting numbers [conv]: repeated impacts 2 to 4 voices, retrigger window 30 to 60 ms; enemy category budget 6 to 8 voices; total 32 to 64 for a 2D/top-down action game; the player's main attack always gets a voice (steal from enemies first).

## 6. Distance

- Inverse square gives -6 dB per doubling of distance [src]. For top-down and isometric games, **screen-space distance** (Torchlight Frontiers) works better than world distance; keep tells on-screen-audible at any distance [src].
- Godot's 3D players low-pass with distance by default (chapter 7).

## 7. Frequency lanes and masking

- The ear is most sensitive at 2 to 5 kHz (equal-loudness contours, ISO 226): energy there sounds loudest per dB and is where harshness lives [src for sensitivity; harshness is practitioner consensus]. Frequent sounds should not concentrate there.
- **Upward masking**: low-frequency energy masks higher sounds far more than the reverse. Fix masking by cutting the lows of the masker, not by boosting the masked sound's upper mids [src].
- High-pass everything that does not need lows: 80 to 120 Hz for most effects, 100 to 200 Hz for pads and UI. Choose **one owner of the sub below ~60 Hz** at any moment (the player's heavy hits or the boss). Keep lows mono [src/prac].
- **Lane map** (starting point [conv]):

| family | lane |
|---|---|
| sub / weight (one owner) | 30 to 80 Hz |
| impact bodies | 80 to 250 Hz (plus harmonics to 500 Hz) |
| music bed | 200 Hz to 2 kHz, leaving room where cues sit |
| player's hit transients | 1 to 6 kHz, very short |
| enemy telegraphs | 1 to 4 kHz, a distinct timbre from the player |
| UI | 500 Hz to 4 kHz, soft, short |
| air, sparkle, pickups | 6 to 12 kHz, quiet |
| ambience | broad but very low, high-passed at ~150 Hz |

## 8. Transients and punch

- Crest factor = peak minus RMS (dB). PSR = true peak minus short-term loudness; PLR = true peak minus integrated loudness [src].
- Raw drums ~16 to 18 dB crest; a mastered song 8 to 12; a sine 3 [src]. **Impact one-shots should keep >= 12 dB, ideally 15 to 20**; pads and ambience 4 to 10 [conv].
- Compression with a fast attack flattens the milliseconds that carry punch; use slow attacks (10 to 30 ms) or transient shapers [src/conv]. A perceptual punch model (Fenton and Lee, AES 2015) scores transient energy and onset sharpness by octave band, correlating 0.85 with listeners: punch is onset sharpness, not level [src].
- Leading silence of even a few ms makes a trigger feel late. Trim to the transient [src].

## 9. Silence and dynamic range

- A sound that breaks a silence hits harder than the same sound in constant noise; a constant-intensity mix flattens into noise the brain tunes out [src, practitioner].
- Silence needs intent: removing music without leaving ambience feels dead [src].
- Plan a loudness curve across a run (quiet hub, building rooms, loud bosses, release after) instead of peak loudness everywhere [conv].
- Madsen's warning about literal design: sounds only on obvious events produce "islands of sound surrounded by silence" with no flow [src].

## 10. Mixing checklist

1. Everything down; set bus levels from the targets; limiter as safety.
2. Set the hierarchy: what is never ducked, what is never culled, what is always quiet.
3. Set the ducks and snapshots.
4. Check frequency lanes per family; high-pass everything; one sub owner.
5. Voice budgets and retrigger windows from measured trigger rates.
6. Play (or bot-play) 10 to 30 minutes and measure: integrated, LRA, short-term timeline, per-bus share, limiter activity, peak voices.
7. Check on small speakers (or a simulated laptop curve: high-pass 150 to 200 Hz, chapter 5) and on headphones.
8. Mix passes concentrate on the first 30 minutes of play: it's what everyone hears (Prototype gave the first 2 to 3 hours extra attention) [src].
