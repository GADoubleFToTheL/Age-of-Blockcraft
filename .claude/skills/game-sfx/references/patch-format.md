# Patch format, effects, mutate

## Patch format

```json
{
  "name": "coin",
  "duration": null,
  "layers": [
    {
      "wave": "square",
      "duty": 0.5,
      "freq": [[0, 988], [0.06, 988], [0.06, 1319]],
      "detune_cents": 0,
      "env": {"attack": 0.001, "hold": 0.06, "release": 0.22, "curve": 2.5},
      "filters": [{"type": "lowpass", "cutoff": 9000, "q": 0.707}],
      "drive": 0,
      "gain_db": 0,
      "at": [0],
      "jitter": {"time": 0, "pitch": 0, "gain_db": 0}
    }
  ],
  "key": "C major pentatonic",
  "render": {"variants": 0},
  "master": {"lufs": -16, "peak_db": -1, "highpass": 150},
  "vary": {"pitch": 1, "gain_db": 1},
  "expect": {"pitch": "rising", "duration": [0.2, 0.4], "centroid": [1500, 6000]}
}
```

| Field | Meaning |
|---|---|
| `name` | The output file name: `<name>.wav`, or `<name>_01.wav`... with variants (default: the patch file's name). No `/ \ : * ? " < >` or `\|`, no control characters, and not a Windows device name (`con`, `prn`, `aux`, `nul`, `com1`-`com9`, `lpt1`-`lpt9`). |
| `wave` | `sine` (pure, thin alone), `triangle` (soft), `square` (+`duty`, chiptune), `saw` (buzzy), `noise` (white; shape it with filters), `pluck` (a Karplus-Strong string, see `pluck` below), `sample` (a recording, see `file`) |
| `file`, `start`, `length` | Sample layers only. `file` is a path relative to the patch, or a **list** of paths: variant *i* uses entry *i* (round-robin). `start` and `length` crop it, in seconds. The pitch of a sample is its playback rate (linear interpolation), so higher also means shorter. Without `env`, the whole sample plays with 1 ms / 10 ms fades. |
| `freq`, `cutoff` | A number, or `[[t, value], ...]` breakpoints in seconds from the layer start. Sweeps are exponential. Two points with the same `t` make an instant step (arpeggios). `freq` (not `cutoff`) also takes note names: `"C6"`, `"F#5"`, `"Bb4"`, `"A4"` = 440 Hz, mixable with Hz in one breakpoint list. |
| `caption` | `{"text": "<what is heard>", "type": "gameplay\|ui\|ambient"}` for accessibility captions. `text` without brackets (the file adds them); WARN over 40 characters or in capitals. `type` defaults to `gameplay`. Every recipe carries one. |
| `ucs` | `{"cat": "<CatID>", "fx": "<title>"}` for UCS file names; we do not use these names, new patches can leave it out. `cat` must be a CatID from `ucs_catids.tsv` (the official UCS v8.2.1 list, exact case; a typo fails with "did you mean"). `fx`: a short title, no `_`, preferably under 25 characters (WARN above). Every recipe carries one. |
| `key` | `"<tonic> <scale>"`: `major`, `minor`, `major pentatonic`, `minor pentatonic`, `chromatic`. Short forms: `"C pentatonic"` = major pentatonic, `"Am"` = A minor, `"F#m pentatonic"`. Copy it from `SOUND_STYLE.md` into every patch: `sfx.py` WARNs for each held `freq` note (a scalar, a repeated breakpoint value, or a step target; not sweep ends, partials or fm; a `modes` layer counts as holding `freq` / `size`) more than 30 cents from the scale (held = 20 ms or more, counting the last point to the layer's end). It also WARNs when `vary.pitch` is above 0.3 st, because variants would drift off the scale. |
| `render` | `{"variants": N}`: how many variants to write (N >= 0). An explicit `--variants` on the command line overrides it. |
| `env` | `attack` (min 0.5 ms), `hold` at full level, `release` to exactly zero. `curve` 1 = linear fade, 2-3 = percussive. Layer length = attack + hold + release. |
| `filters` | Applied in order. `lowpass` / `highpass` / `bandpass`; `q` 0.7 = gentle, 4-8 = resonant ring. Bandpass is unity gain at the center. |
| `detune_cents` | Two slightly detuned copies. 5-15 makes it thick instead of thin. |
| `drive` | tanh saturation. 0.5-2 adds warmth and loudness to low thumps. |
| `fm` | `{"ratio": 3, "index": [[0, 2.5], [0.4, 0.3]]}` (sine only). Integer ratio = glassy/bell; 1.4 or 3.5 = metallic/gong. A falling index gives a "bling" that mellows. |
| `partials` | `[[ratio, gain_db, release_scale], ...]` stacks copies of the layer at frequency ratios. Wood/xylophone `[[1,0,1],[2.76,-8,0.5],[5.4,-16,0.3]]`. Bell `[[1,0,1],[2.4,-4,0.8],[5.95,-10,0.5]]`. Rich tone `[[1,0,1],[2,-10,0.6],[3,-18,0.4]]`. |
| `modes` | A material (`wood_bar`, `wood_plate`, `metal_bar`, `metal_plate`, `glass`, `ceramic`, `plastic`) or your own `[[ratio, gain_db, t60_s], ...]` (t60 = seconds to fall 60 dB). Replaces `wave`; `freq` is the fundamental, one value (Hz or a note). Up to 32 modes. Modes at or above 19.8 kHz are dropped (all of them is an error). Every T60 (yours too) is capped at 3 s after `damping`. Default `env` only guards the ends: hold for 75% of the longest T60, then fade to zero; an `env` key you set replaces just that key. |
| `strike` | `{"hardness": 0-1, "position": 0-1}`. Hardness sets the strike pulse from 5 ms (felt mallet, knuckle: dark) to 0.2 ms (metal on metal: bright, a little contact noise); default 0.5. Position (between 0 and 1, not the ends) weights mode *k* by \|sin(π·k·position)\| (exact for a bar, rough for plates and cups): 0.5 = middle, fewer even modes; near 0 = edge, brighter. Default: all modes equal. |
| `size` | Scales the object: 2 = twice as big = one octave down (and a material rings longer). Default 1. `sfx.py` WARNs when `freq` / `size` is below 30 Hz. |
| `damping` | Divides every T60: 2 = stops twice as fast (a hand on it, a soft floor), 0.5 = rings twice as long, still capped at 3 s. Default 1. |
| `vibrato` | `{"rate": 16, "depth": semitones or breakpoints}`. 5-7 Hz = singing. 12-20 Hz with a decaying depth = spring "boing". |
| `gain_db` | Layer balance. The master is normalized afterwards, so only the differences between layers matter. |
| `at` | Start times. A list fires the layer repeatedly (footsteps, gallops, rolls). |
| `jitter` | Per-hit humanizing: ±seconds, ±semitones, ±dB. Layers firing at the same `at` time share the same draw, so stacked layers move together. |
| `lead` | `true` on the melody layer(s). The doctor tracks pitch on those layers rendered alone, so a louder body or pad under the melody can't decide the direction. Set it whenever the patch stacks notes. Only `sfx.py` can use it: `doctor.py` on the exported WAV tracks the mix, so a re-audit can read differently. |
| `duration` | Fixed length in seconds, for loops. Leave it null for one-shots: the tail is trimmed at -60 dB. |
| `grains`, `gust`, `render.loop` | Texture keys: random micro-events, slow filter and level drift, crossfaded seamless loops. See [material.md](material.md). |
| `master` | Final high-pass (Hz, default 20), loudness target (`lufs`), peak ceiling (`peak_db`, default -1) and `limit_db` (default 6). With `lufs` the sound is set to the target (louder sounds are turned down), but raised at most `limit_db` past the gain that puts its peak on the ceiling; that extra is limited, so no peak passes `peak_db`. A sharp transient that still can't reach the target lands quieter (peak-bound): set `expect.lufs` to what it renders. Without `lufs`, the peak is normalized to `peak_db`. `reverb`: `{"mix": 0.1, "decay": 0.4}` adds a small room (`decay`, the RT60 in seconds, is required). Loops wrap their reverb tail seamlessly. |
| `vary` | Variant spread: ±semitones for the whole sound, and up to -dB. Only used with `--variants`. |
| `expect` | What the doctor enforces as FAIL. `pitch`: `rising`, `falling` or `steady` (the net move, ±1 semitone). Ranges `[lo, hi]` for any metric: `duration`, `centroid`, `lufs`, `mmax`, `true_peak_db`, `attack_ms`, `decay_ms`, `hits`, `lead_ms`, `tail_ms`. Always set `pitch` when the sound has a direction, so a wrong sweep can't pass; a chord or stacked notes reads `polyphonic` and isn't checked, so mark the melody `lead`. `allow`: WARNs that are the design, e.g. `["harsh"]` for a bright glint (ids below). |

## Effects, pluck and mutate (v0.7)

Cheap DSP blocks for lo-fi, robot, sci-fi and plucked-string sounds, and `--mutate` for packs of related sounds. All are per layer, all keys are validated like the rest (typos get "did you mean").

**Order inside a layer:** oscillator (or sample, modes, pluck) -> `shape` -> `ring` -> `crush` -> `filters` -> `drive` -> envelope and `gain_db`. The effects come before the filters on purpose: a folder, ring modulator or crusher adds high harmonics and aliasing, and your `lowpass` is what tames them. On a `partials` layer each partial is processed on its own, the same as `drive` and `filters`.

| Key | Meaning |
|---|---|
| `crush` | `{"bits": 1-16, "rate": Hz}`. Bitcrusher plus sample-rate reducer for retro and lo-fi. `bits` quantizes to 2^bits - 1 evenly spaced levels from -peak to +peak, relative to the layer's own peak (4 = gritty, 8 = mild; 1 bit is the sign, a square wave); `rate` (100 to 44100) holds each value for 44100 / rate samples (11025 = 4 samples, 8000 = very crunchy). **Aliasing is the point**: nothing band-limits the hold, so it folds back as inharmonic grit, and the doctor's `harsh` or `air` WARN will often fire; say so in `expect.allow` and the description, or lowpass the layer to soften it. Silence stays silent and the layer still ends at zero, so there are no clicks. On a **decaying** source the quantizer is also a gate: once the layer falls below about one level (roughly -6 dB per bit under its own peak, so -24 dB at 4 bits) it goes silent, which shortens a ring-out; use more bits or a sustaining layer if the tail matters. |
| `ring` | `{"freq": Hz, note or [[t, Hz], ...], "mix": 0-1}`. Ring modulation: a tone at f and a carrier at c become two sidebands at f - c and f + c, with nothing left at f (at `mix` 1). Inharmonic, so robot, sci-fi, metallic; a low carrier (50-150 Hz) buzzes, a high one (1-2 kHz) sounds like a bell. The carrier follows pitch variation like a cutoff does, and on a `partials` layer each partial's carrier is scaled by that partial's ratio too (so the carrier-to-note relationship is the same on every partial; for a fixed carrier put the `ring` on a layer without `partials`). `mix` 0.5-0.7 keeps part of the note, which also keeps the doctor's pitch tracker working (at `mix` 1 it reads the sidebands as a chord: put `lead` on an unmodulated layer). Default `mix` 1. |
| `doppler` | `{"speed": m/s, "distance": m, "pass": s}`: the layer moves past the listener in a straight line, closest (`distance`) at `pass` seconds into the layer. Applied after the envelope, so it works on every layer type (noise, samples, plucks too). Physical: each output moment hears the source when it left it, so the pitch follows f·c/(c − v·cosθ) (30 m/s ≈ +1.6 st approaching, −1.4 st receding), the level follows distance/r (1 at the closest point), and far sound is dulled (lowpass ≈ 5 kHz at 100 m). The first sample's travel time is cut, so the sound starts when triggered and the closest point is heard (r(0) − distance)/343 s before `pass`. Give every layer of a moving object the same `doppler`. Speeds: walking 1.5, a car 15-30, a race car 80, a bullet 300+ (below 343). A small `distance` (0.3-1 m) makes the bend sudden (a swing past the ear); a large one makes it slow (a plane overhead). `--mutate` nudges speed and distance. |
| `shape` | `{"type": "fold" or "hard" or "asym", "amount": 0+}`. Waveshaper, beyond the plain tanh of `drive`. The layer is scaled to +-(1 + amount) of its own peak and bent: `fold` = triangle wavefolder (the peak folds back instead of clipping: bright, metallic, FM-like, odd harmonics); `hard` = clip at +-1 (a corner, so harsher than `drive` at the same amount); `asym` = tanh on the positive half, half-height tanh on the negative (even harmonics: warm to fuzzy). The output is scaled back to the input's peak, so `gain_db` means what it did, and DC (asymmetric curves make it) is removed by a one-pole blocker of about 7 Hz, which is also why a very low layer (under ~100 Hz) loses a little and a long flat-topped clip droops slightly. Default `amount` 1; 3+ is extreme. `drive` is still the right tool for warmth. |
| `wave: "pluck"` | Karplus-Strong string (a plucked guitar, harp, kalimba-like tick). `freq` is one pitch (Hz or note name, 30 to 8000, no sweep). Settings in `pluck`: `decay` (seconds for the fundamental to fall 60 dB, default 0.6, 0.02-5), `brightness` (0-1, default 0.5: how much of the high end survives each trip round the string; 0 is the classic soft KS, 1 keeps the noise burst's brightness; it is a **minimum**: a high note asked to ring long is eased brighter just enough to do so, since a very dark string above ~2 kHz cannot ring for a second), `position` (0-0.5, default 0 = off: where the string is plucked, as a fraction of its length; 0.5 removes the even harmonics, hollow; small values sound thin and nasal). The default `env` only guards the ends (hold 70% of `decay`, fade the last 30%), the string decays by itself; an `env` key you set replaces just that key. The tuning uses a fractional delay, measured within 1 cent from C3 to C7, so notes stay in `key`. No `fm`, `vibrato`, `detune_cents`, `duty`. |

```json
{
  "name": "pluck_demo",
  "layers": [
    {"wave": "pluck", "freq": "G4", "pluck": {"decay": 0.8, "brightness": 0.4, "position": 0.2}},
    {"wave": "saw", "freq": "G4", "env": {"attack": 0.002, "release": 0.12},
     "ring": {"freq": 90, "mix": 0.5}, "shape": {"type": "asym", "amount": 2},
     "crush": {"bits": 5, "rate": 11025}, "filters": [{"type": "lowpass", "cutoff": 3000}], "gain_db": -12}
  ],
  "master": {"lufs": -20, "peak_db": -1}
}
```

### Mutate: a family of related sounds from one patch

`sfx.py patch.json --variants 8 --mutate 0.15` (or `"render": {"mutate": 0.15}` in the patch; the flag overrides it, `--mutate 0` switches it off). For each variant it nudges the patch's own numbers by up to +-15% before rendering, deterministically per seed (`--seed`), like ChipTone's Mutate. A footstep, hit or UI pack from one patch: eight sounds that are clearly cousins, none of them the same.

| | `vary` | `jitter` | `mutate` |
|---|---|---|---|
| What moves | the finished sound: pitch (+-semitones) and level (-dB) | each hit of a layer: time, pitch, level | the patch's numbers: freqs and sweep targets, cutoffs, q, envelope times and curve, fm index, vibrato, drive, detune, duty, partial and mode gains, size, damping, strike, pluck decay/brightness/position, crush `rate` (not `bits`), ring carrier and mix, shape `amount` (not `type`), layer gains, `at` times |
| Timbre changes | no | no | yes (brighter, longer, a different sweep) |
| Length changes | no | a little (hit times) | yes (envelope times) |
| Needs | `--variants` | `at` list | `--mutate` |

Use both: mutate for the character of each variant, `vary` for a last small pitch and level shift. Details that matter:

- **Scale.** Frequencies, times, cutoffs, q, rates and sizes are multiplied by a factor from 1 / (1 + amount) to (1 + amount) (0.15 = -13% to +15%, never negative). Gains move by up to amount x 12 dB (0.15 = 1.8 dB). 0-1 values (mix, hardness, position, brightness) move by up to amount x 0.5, and `duty` by up to amount x 0.4, clamped. Cutoffs stay between 20 Hz and 19.8 kHz, notes between 1 Hz and 19.8 kHz (pluck 30-8000). Envelopes still end at zero.
- **Related, not random.** Times share one patch-wide factor (60%) plus a per-value one. Frequencies (notes, sweep points, ring carriers) share one patch-wide factor (70%) plus a part that is a smooth function of the value's pitch class: the same value, or an octave of it, on another layer moves exactly with it (a `lead` stays on its note, stacked unison and octave layers stay unison and octave), and equal breakpoints inside a sweep stay equal (a held note does not turn into a glide). The intervals **between different notes can still move**, because sweep targets and other pitch classes mutate by their own part (up to about 140 cents at 0.15), so a melody keeps its direction and shape but not exact intervals; use a key (frequencies then stay) when they must hold. Equal values of other curves (cutoff, fm index) also stay equal. `at` times scale together for all layers (they stay in sync) and not at all in a loop (`duration`; a loop layer's own breakpoint times do scale).
- **Only variants.** A patch with no variants (a one-shot) is always rendered as written, `--mutate` or `render.mutate` or not (the flag then WARNs that it was ignored).
- **Never changed:** `wave`, the layer count, partial and mode ratios, fm ratio, sample files, `master`, `vary`, `expect`, `key`, `jitter`. A layer that would turn invalid (every mode above Nyquist) keeps its original values. **A patch with a `key` keeps every frequency as written** (notes, sweeps, ring carriers); everything else still mutates, so a keyed pack stays in key, and `sfx.py` still runs the key check on each mutated variant.
- **Pick the amount by doctor.** 0.05-0.1 = subtle (a pack that still sounds like one object), 0.15-0.25 = clearly different takes, 0.5+ = another sound. Your `expect` ranges and `key` still describe the original, so a large amount can fail them (a sweep that turns into a steady note, a note off the scale): widen `expect` for the rest. Read the doctor lines of all variants.
- **Keep a good one:** `--mutate-save` also writes each variant's patch as `<name>_01.json` beside `<name>_01.wav`. It is a normal one-shot patch (no `vary`, sample paths relative to the output folder), so you can edit it or add it to the project; its pitch and level can differ from the WAV by up to `vary.pitch` and `vary.gain_db`, since that random shift is not part of the patch. A round-robin sample list keeps only that variant's file. Noise, pluck excitation and `jitter` come from the seed, so render the saved patch with `--seed N` (N is in its `description`) to get the same take. `--mutate-save` refuses to overwrite a patch you passed in or another file of the same run (`hit.json --variants 2` would otherwise replace a neighbouring `hit_01.json`), and it needs variants.

```bash
# six cousins of the wood knock, with the patch of every one kept
python3 .claude/skills/game-sfx/scripts/sfx.py .claude/skills/game-sfx/recipes/chest_knock_wood.json -o tools/klang/preview --variants 6 --mutate 0.12 --mutate-save
```
