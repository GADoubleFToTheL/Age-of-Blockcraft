# Struck objects, textures, foley from recordings

### Struck objects: modes, partials or samples

| Use | When |
|---|---|
| `modes` | A thing that is hit and rings: knock on a wooden box, a dropped pan, a glass clink, a ceramic cup, a plastic crate. It should sound like its **material**. |
| `partials` | Cartoon and musical hits: a woodblock "tok", a bell "ding". You set each partial's fade by hand. |
| samples | Anything with texture or a messy contact: footsteps, hooves, debris, breaking glass, cloth. Modes give clean resonance, not grit. |

`modes` is a bank of resonators struck by a short pulse. The material sets the mode ratios and how fast each mode dies: higher modes die sooner, and how much sooner is what the ear reads as the material. Set `freq` to the fundamental.

| `modes` | Sounds like | Rings (T60 of a 600 Hz fundamental) |
|---|---|---|
| `metal_bar` | Bar, rod, pipe, tool, cutlery | 5.2 s, capped at 3 s (`damping` 2 still gives 2.6 s; use 2-4 for game hits) |
| `metal_plate` | Pot lid, pan, sheet, tray | 5.2 s, capped at 3 s |
| `glass` | Wine glass, bottle, window tap | 1.5 s |
| `ceramic` | Mug, plate, tile, pot | 0.5 s |
| `wood_bar` | Stick, plank, marimba-ish bar | 0.1 s |
| `wood_plate` | Box side, door, crate, table top | 0.1 s |
| `plastic` | Crate, toy, case: a dead "tock" | 0.03 s |

**Don't trust the doctor's pitch on `modes` layers**, and don't set `expect.pitch` or `lead` on them. Modes are inharmonic: the tracker locks onto whatever pair of modes looks like harmonics, and that changes as the high modes die. `wood_plate` (1, 1.47, 2.09) looks like harmonics 2, 3, 4 of half the fundamental, so a plain knock reads "rising +12 st"; two glasses read "falling". Judge modal sounds by decay, centroid and hits.

With a material, ring time scales with 1 / frequency: a lower `freq` or a bigger `size` rings longer, as real objects do. Your own `[[ratio, gain_db, t60_s]]` list keeps its T60s whatever the pitch. Ratios come from a list John Bower compiled for the Csound manual; glass and metal damping come from a material-perception study (metal extrapolated past its stimuli); the wood, ceramic and plastic damping values are hand-picked, and the ceramic and plastic ratios are borrowed (sources in `sfx.py`, `MATERIALS`).

### Textures: rain, wind, fire, water (synth, measured only, NOT heard)

Ambience textures are thousands of tiny events over a drifting noise floor, which a synth can build: a `grains` layer fires micro-events at random (Poisson) times, `gust` makes filters and levels drift, and `render.loop` makes the loop seamless. The four texture recipes are **measured, not yet approved by ear**: say so in the report, and keep the sample path ready (`tools/vorrat/klang/`).

| Use a **texture recipe** | Use **samples** |
|---|---|
| A steady bed under gameplay: rain, wind, campfire, stream | A hero moment the player listens to: thunder, a roaring blaze, a waterfall close up |
| Retro, cartoon, stylized games; prototypes | Grounded games, once the owner says the synth texture sounds fake |
| You need variants or a loop of any length cheaply | Cloth, footsteps in water, splashes, creatures (no texture recipe for those) |

| Recipe | What it is | Starts from |
|---|---|---|
| `rain_loop` | Broad noise wash (150 Hz-5 kHz) + 900 soft, very short noise drops a second (1.2-6 kHz) that merge into a patter + 4 low, quiet bubble plinks a second. Version 1 (300 sharp drops above 2 kHz, 25 chirps at 1-3 kHz a second) read as a glitch by ear: keep drops dense and soft, chirps rare and low | Audiokinetic's pure-synthesis rain, Farnell's spike rain, van den Doel bubbles |
| `wind_loop` | Noise band-passed at 800 Hz (q 1) whose cutoff and level gust together + a doorway whistle at 400 Hz (q 40) | Farnell, Designing Sound, Practical 18 |
| `fire_loop` | 6 soft crackles a second (20-30 ms noise bursts, 400 Hz-3.5 kHz) + 10 quiet spark clicks + hiss above 1 kHz wandering once a second + a driven low roar, closer to Farnell's roar-first mix (lapping 0.6, hiss 0.3, crackles 0.1). Loud, bright crackles read as error ticks by ear | Farnell's fire (SuperCollider port) |
| `stream_loop` | Flow hiss first: three band-passed noise layers (400 Hz, 1.2 kHz, 3 kHz) on their own gusts + 35 quiet bubble chirps a second at 500-2500 Hz, clustered by a gust on their level, + 20 small ones at 2-4.5 kHz; 8 s loop. Version 1 (170 dense chirps a second over a quiet wash) scored 1/10 by ear, too bloopy and flat; dense raw chirps read as cartoon, so keep bubbles sparse, quiet and under the hiss | Farnell's running water, van den Doel bubbles |

Texture keys (sources and the formulas in `sfx.py`, section "Textures"):

| Key | Meaning |
|---|---|
| `grains` | Replaces `wave`: micro-events at random times. `rate` events per second, at most 2000 (a number, or `[[t, value], ...]` for a one-shot that builds or dies away; keep it constant in a loop, or the seam jumps in density). `shape`: `click` (one sample; the layer's `filters` colour it: sparks, ticks), `noise` (white-noise burst fading linearly over `length`: crackles, drops on a hard surface), `ping` (decaying sine at `freq`, T60 = `length`: drips), `chirp` (a bubble: sine at `freq` rising as it rings, decay from the bubble's physics, or a faster one that still dies out by `length` if that is shorter: water, drops in puddles). `freq` (Hz, default [800, 2000]) and `length` (s, default 0.02) take a number or `[lo, hi]`, picked per event (log-uniform). `gain_db` (default 6): each event lands up to that many dB quieter. `rise` (default 0.1, the value van den Doel's listeners preferred): how far a chirp climbs (its start is lowered if needed so the whole sweep stays under 19.8 kHz). The layer's `env`, `filters`, `drive`, `gain_db`, `at` and `jitter` work as usual; `freq`, `wave`, `fm`, `partials`, `modes` are errors on it. |
| `gust` | On any layer: slow random drift shared by its filters and level. `rate` (Hz, default 0.3): how often it heads somewhere new (wind 0.5, fire hiss 1). `cutoff`: octaves of total swing around every filter's cutoff. `gain_db`: the level moves between that many dB down and full. Layers with the same gust `rate` in one patch move together (one wind drives the body and the whistle); give a layer another rate to move it on its own. |
| `render.loop` | `true` or a crossfade in seconds, with a fixed `duration`. Renders duration + crossfade and folds the tail over the head with an equal-power crossfade, so noise and grains loop with no click and no level dip. A steady tone or hum (a drone under the wind) must fit the loop in whole periods: it is then crossfaded linearly, with no swell; otherwise it beats or cancels at the seam (a tone half a period off cancels almost to silence in the middle of the crossfade). `true` = min(0.5 s, duration / 4). Anything past duration + crossfade is cut. Without it, a loop wraps its tails onto the start as before (right for gallops; a noise bed longer than the loop would double up). |

Rules for textures:
- **Make every continuous layer last at least duration + crossfade**: `"env": {"hold": <duration + 0.6>}`. A shorter bed fades in from silence across the crossfade, and `sfx.py` WARNs (`WARN render.loop`).
- **Place one-shot events after the crossfade** (`at` later than its length): a thunder clap or a log pop inside the first crossfade seconds is faded down with the head (at 0.1 s of a 0.4 s crossfade, about 8 dB quieter).
- **No `expect.hits`** on textures: the count depends on the seed. Set `centroid`, `lufs` and `duration`, and check them over `--variants 8`.
- Loops sit at -18 to -20 LUFS. Watch `harsh`: flat white noise between 300 Hz and 5 kHz puts half its energy in 2-5 kHz; darken the bed (low-pass 2 kHz) and keep the bright detail in the sparse events.
- Read the spectrogram: drops and crackles are thin vertical lines, bubble chirps short rising strokes, gusts slow swells in the top strip.

```json
{
  "name": "drizzle_loop",
  "duration": 4,
  "render": {"loop": true},
  "layers": [
    {"wave": "noise", "env": {"hold": 4.6}, "filters": [{"type": "lowpass", "cutoff": 2000}],
     "gust": {"rate": 0.3, "cutoff": 0.5, "gain_db": 4}},
    {"grains": {"rate": 80, "shape": "noise", "length": [0.005, 0.015], "gain_db": 12},
     "env": {"hold": 4.6}, "filters": [{"type": "highpass", "cutoff": 2000}, {"type": "lowpass", "cutoff": 8000}]}
  ],
  "master": {"lufs": -20},
  "expect": {"duration": [3.9, 4.1], "lufs": [-21, -19]}
}
```

### The foley pattern (proven by ear)

**One shared impact + a recorded surface texture + a small room.** In the author's project, raw single-recording cuts sounded like six different horses. This layered version was approved there. Start every footstep set from this patch (put your own cuts in `file`):

```json
{
  "name": "step_example",
  "layers": [
    {"wave": "sample", "file": ["<impact_1>.wav", "<impact_2>.wav", "<impact_3>.wav", "<impact_4>.wav"],
     "gain_db": -3, "filters": [{"type": "highpass", "cutoff": 150}, {"type": "lowpass", "cutoff": 3500}]},
    {"wave": "sample", "file": ["<texture_1>.wav", "<texture_2>.wav", "<texture_3>.wav", "<texture_4>.wav"],
     "filters": [{"type": "lowpass", "cutoff": 7000}]}
  ],
  "master": {"lufs": -19, "peak_db": -1, "highpass": 70, "reverb": {"mix": 0.05, "decay": 0.3}},
  "vary": {"pitch": 0.5, "gain_db": 1},
  "expect": {"hits": [1, 2], "duration": [0.06, 0.5], "lufs": [-24, -18]}
}
```

1. **Impact layer.** The same hard hits (e.g. hooves or shoes on stone) for every surface, so it's the same creature everywhere. Muffle it on soft ground: low-pass about 3.5 kHz for dirt, about 2.5 kHz for water and snow, 1.8 kHz for grass and mud. Keep it bright on stone.
2. **Texture layer.** A slice of the surface itself: grit, grass, squelch, splash, crunch.
3. **Room.** `reverb` mix 0.04-0.06, decay 0.3. This glues the two layers into one event.
4. **Variants.** Give `file` a list of 4 cuts per layer. `--variants 4` then pairs cut *i* of each layer, so every variant is a different real footfall.

### Sample workflow

1. **Take a CC0 recording from `tools/vorrat/`** (or an existing file in `assets/sounds/`). Nothing from the net. Four similar recordings give four believable variants.
2. **Unpack** it to `tools/klang/sources` and note the source for `assets/sounds/quellen.txt`.
3. **List the hits** in each recording: `python3 .claude/skills/game-sfx/scripts/slice.py tools/klang/sources/<file> --list`. Each hit is scored on:
   - `peak`: loudness relative to the loudest hit.
   - `clean`: dB above whatever comes before it. Above 25 dB means isolated, below 10 dB means overlapping.
   - `decay`: dB it falls before the next hit.
4. **Pick and render**: `slice.py <files> -o tools/klang/preview --name step_earth --pick 0:29,0:18,... --png`. The slicer trims, fades, cuts the room tail at `--tail-db`, high-passes, and normalizes loudness with up to `--limit-db` of peak limiting. Four different real hits sound better than four pitch-shifted copies of one.
   For the foley pattern, slice into a working folder (`-o tools/klang/sources/hits`) and point the patch's `file` lists at those cuts.
5. **Save the commands** in `tools/klang/patches/<group>.sh`. The script is the editable source, so the whole set can be rebuilt or re-picked later.
6. **Preview.** Lay the set out the way the game plays it, with the old version first if there is one:
   ```
   python3 .claude/skills/game-sfx/scripts/preview.py "tools/klang/preview/step_earth_*.wav" "tools/klang/preview/step_stone_*.wav" \
     --before "assets/sounds/step_earth_*.ogg" "assets/sounds/step_stone_*.ogg" --pattern walk -o tools/klang/preview/steps_ab.wav
   ```
   - Patterns: `gallop`, `canter`, `trot`, `walk`, and `seq` (one after another, for UI and pickups).
   - Run the doctor on it and look at the spectrogram. The file can go into the stage's listening page.

Limits to name in the report:
- Sharp clicks measure 2-4 dB quieter in LUFS than they sound, so allow for it when you set the level.
- A surface with no recording needs a hybrid patch.
- You cannot hear the result: report "measured, not heard", never "good".
