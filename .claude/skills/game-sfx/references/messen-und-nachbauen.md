# Reading the doctor, matching an example

## Reading the doctor

- **peak / LUFS**: the level. LUFS is perceived loudness; compare it against the loudness ladder above.
- **true**: true peak, the waveform's height between samples. Above -1 dBTP it clips once the file is encoded to OGG/MP3. `sfx.py` keeps its output under the ceiling; recordings and old files may not be.
- **max momentary**: the loudest 400 ms. For one-shots it is closer to how loud the sound hits than the whole-file LUFS.
- **attack / decay**: rise time (10% to 90%) and fall to 40 dB down, for the loudest event. Impacts and clicks attack in 0-5 ms; a 30 ms attack on a hit sounds soft.
- **hits**: how many separate events. A one-shot is 1. More than planned means a double trigger or a smeared transient; a gallop loop should show its footfalls. Limits to plan around:
  - Anything more than 30 dB under the loudest moment never counts: ghost notes and far bounces are invisible to `expect.hits`. A click out of near-silence does count.
  - Strikes under 25 ms apart merge (a flam reads 1); 25-30 ms apart can read 2.
  - A roll or footsteps count every strike only if each ring falls before the next: a ring dying 9 dB per 20 ms needs 30 ms between strikes, 4 dB per 20 ms needs 40 ms, 1 dB per 20 ms needs 200 ms. Rings that wobble as they fall (beating modes: bells, metal) need more: 40 ms apart can read 1.
  - A strike more than 15 dB under the one before, landing in its ring, can merge. A strike on a swell reads only if it jumps 6 dB.
  - Booms, slow swells, and tremolo or beating up to 6 dB deep read 1; deeper swings (or a tail that swells back) read a hit per swing.
  - Narrow band-passed noise reads many, the lower the more (120 Hz at Q 4: about 11 over 2 s). Don't set `expect.hits` on engine or wind rumbles.
- **pitch**: the net movement in semitones from the start to the end, with the frequencies. `untracked` means noise or a very short sound, which is normal for clicks, noise hits and foley. `polyphonic` means a chord or stacked notes with no single line to follow: `expect.pitch` is not checked (a WARN, never a FAIL), so mark the melody layer `"lead": true`. Chords shorter than about 0.1 s (UI stabs) are too short to detect as polyphonic and can read a large false move: give them a `lead` layer too. `(lead)` at the end means it was tracked on the lead layers alone.
- **allow**: `expect.allow` (or `doctor.py --allow harsh,flat`) lets WARNs through that are the design; the last line then reads `OK (allowed: harsh)`. FAILs can't be allowed. Ids: `peak` (peak or true peak over -1), `seam` (loop click), `clicks` (starts/ends off zero), `dc`, `silence` (leading silence, e.g. a swell), `tail` (silent tail), `flat` (crest < 6 dB, e.g. a slide whistle), `air` (> 16 kHz), `harsh` (2-5 kHz, e.g. a glint), `untracked` (expected a pitch, found none), `poly` (expected a pitch, found a chord), `ref` (too far from `expect.ref`, see Matching an example sound). Allow only what you meant; say why in the patch `description`.
- **loop seam** (loops only): how hard the wrap point jumps, compared with the file's own biggest steps. Above 2 the loop clicks on every repeat.
- **crest**: peak-to-RMS ratio. Below 6 dB the sound is flat or droning (no transient). Above 20 dB it is mostly a spike with weak body.
- **centroid**: the brightness centre of gravity. UI 1-4 kHz, pickups 1.5-5 kHz, impacts 150-1500 Hz, explosions below 800 Hz, gallops and footsteps 200-1500 Hz.
- **energy bands**: below 80 Hz is weight or rumble. 2-5 kHz above 50% is harsh. Above 16 kHz above 5% means aliasing or hiss.
- **PNG**: the top strip is the amplitude envelope, with white ticks every 100 ms. Below it is the spectrogram: log frequency from 50 Hz at the bottom to 22 kHz at the top, dotted lines at 100 Hz, 1 kHz and 10 kHz, brighter = louder. Things to look for:
  - Sweeps show up as diagonal lines.
  - Noise shows up as vertical smears.
  - A tonal sound shows its harmonics as stacked horizontal lines.

## Matching an example sound

An example sound (one of ours, or CC0 from `tools/vorrat/`) can be measured and matched. For **struck objects** (modes: wood, metal, glass, ceramic, plastic) and **whooshes** (swept band-passed noise), use `match.py`. You choose the structure; the script tunes the numbers. Research on synth sound matching found that pairing (an LLM's start + a numeric optimizer) beats either alone.

1. **Analyse.** `python3 .claude/skills/game-sfx/scripts/match.py analyze example.wav --json tools/klang/patches/<name>_draft.json --png`. Every line ends in a confidence:

   ```
   hits: 7 at 0, 220, 380, 495, 575, 635, 745 ms (gaps x0.87 each)  [high]
   tonal 9-212, 218-491 ... ms; noise none  [high]
   modes: 672.5 Hz x [1, 2.752, 5.414], T60 1.31, 1.92, 1.66 s, levels +0, -8, -19 dB  [high]
   closest material: metal_bar (3/3 ratios within 2%), d~513 vs 450  [medium]
   reverb: no separate room slope (tail T60 0.47 s) ...  [low]
   residual, draft vs example: draft lacks 63 Hz-200 Hz (up to 17 dB); draft lacks 3.2 kHz-8.1 kHz (up to 12 dB)  [low]
   ```
   - `[high]` lines are measured: pitch, mode ratios and decays, hit times. Keep them. Fit never moves them either: a spectral distance cannot find a pitch.
   - `closest material` names the `MATERIALS` table whose ratios and decay constant fit best. The draft keeps the measured `modes` list, which is closer than any table. Use the name to describe the sound, and to pick a table when you want a cleaner, more generic version.
   - `residual` is what the draft is missing. **This is where you add layers.** "lacks 63-200 Hz" on an impact is a floor thump (a low sine or modes layer, falling pitch); "lacks 3-8 kHz" is a contact tick or a brighter strike.
   - Very short ticks (about 1 ms) hide inside the analysis frames, so a struck object's draft always carries a quiet contact tick. Fit turns it down if the example has none.
   - `whistle: a steady tone at ~473 Hz ...` on a swept sound is a swung object's aeolian tone, and **the ear hears it as the whoosh's pitch**. The draft has only a noise band; write a candidate with a narrow band-pass noise layer (q 6-10) at that tone over that span, and let fit choose. Look in the spectrogram for the same tone again later and quieter (a second pass or a reflection): a quiet copy of the whistle layer with a later `at` covers it.
   - The PNG is the doctor's spectrogram of the example. Look at it before writing candidates.
2. **Write 1-3 candidates** from the draft when the structure is in doubt: metal_bar vs metal_plate, with or without a thump layer, with or without `master.reverb` (a wet impact hides its room: if the tail T60 is far longer than the material would ring, try one with `reverb.decay` = the tail T60). One candidate is fine when the breakdown is clear.
3. **Fit.** `python3 .claude/skills/game-sfx/scripts/match.py fit tools/klang/patches/<name>_*.json --ref example.wav -o tools/klang/patches` (default 200 renders; it prints a time estimate, usually 1-4 minutes). With several candidates each gets about 30 renders and the best continues. It writes `<name>_fit.json` with `expect.ref` and `ref_distance` already pinned, and prints which numbers moved most.
   - What it tunes by default (at most 10): strike hardness and damping of modes layers; a noise layer's envelope, filter cutoffs (each breakpoint's value, not its time) and q; layer gains relative to layer 0; reverb mix and decay; master highpass. `--free 0.env.release,1.gain_db` picks others.
   - It minimizes the doctor's ref distance plus a time-aligned band term (an average spectrum can't tell a whoosh that rises from one that rises and falls). It also reports a **check metric** it never optimizes. If the distance fell but the check rose, it WARNs: look at both spectrograms before trusting the fit.
4. **Listen.** Put the example next to the fit on a `review.py` page at equal loudness (both at -18 LUFS: a quiet example is otherwise hard to compare), named so they cannot be mixed up (`name_A_EXAMPLE`, `name_B_COPY`). Decide by the check metric and both spectrograms; the owner's later verdict wins.

**What ear checks on CC0 examples taught** (five sounds, three rounds, all 8-10/10 in the end):
- "The copy is pitched higher" on an impact: the copy lost the example's strongest low mode. Check the `modes:` line's f0 against the example's loudest ring in the spectrogram.
- "Not high enough" / "too dry" / "pitch wrong" on a whoosh: look for a missing **whistle** before adding reverb. With the whistle in place the listener preferred the drier fit over a wetter one.
- When the distance and the ear disagree, put both versions side by side on the listening page.

**Limits.**
- It only matches what the synth can make. Foley with grit (footsteps, cloth, debris, water) belongs to the sample pipeline.
- Real recordings match worse than the synth's own renders. Every published sound matcher found the same.
- Levels that change from hit to hit (a bouncing object getting quieter) are not in the draft: `at` holds the times only. Split the hits into layers with their own `gain_db` if it matters.
- Don't chase 0. About 3 or less is close.

**Hand matching** still works for anything else, and for small changes after a fit:

1. Render a first version from the words, as usual.
2. `python3 .claude/skills/game-sfx/scripts/doctor.py out.wav --ref example.wav` (also `out_*.wav --ref example.wav`; add `--png` for the picture). The example can be WAV, OGG or MP3.
3. Read the `ref:` line, change the patch toward it, render again, repeat until the distance stops falling. Two or three rounds is normal; don't chase 0.
4. Once it is right, pin it in the patch: `"expect": {"ref": "refs/example.wav", "ref_distance": 4}` (path relative to the patch file; the batch summary then shows the distance). Over the limit it WARNs with id `ref` (`expect.allow` lets it through).

The `ref:` line lists up to 4 of the biggest differences, always as "the render is ... than the example", after both are scaled to the same level:

`ref: 14 dB darker above 8 kHz | 7 dB darker at 3-8 kHz | 3 hits vs 1 (2 too many) | decay 355 ms longer | distance 12.1`

- `N dB more / less <band>`: low end below 200 Hz, 200-800 Hz, 0.8-3 kHz. "More" means turn that band down (lower filter gains, lower the layer that lives there); "less" means add it.
- `N dB brighter / darker <3-8 kHz | above 8 kHz>`: darker means open the low-pass or add a high layer, brighter means close it.
- `decay N ms longer / shorter`, `attack ... slower / faster`, `0.2 s longer / shorter overall` (audible length): change `release`/`attack`/`duration`.
- `3 hits vs 1 (2 too many)` / `1 hit vs 3 (2 too few)`: the render has 3, the example 1 (or the reverse). `pitch rising vs steady`: the render's direction differs.
- `distance`: RMS dB gap over the 1/3-octave bands from 63 Hz (spectral shape; the level is matched by the median band gap, so a sub-bass layer or a different sample rate doesn't tilt every band) plus penalties for decay, attack, length, hit count and pitch direction (details in `ref_compare`). 0 is the same character, about 3 or less is close, 6 or more is far. `close match` means no single difference stands out. Bands too narrow for a short sound are skipped (a 60 ms burst is not judged below about 290 Hz). A distance of about 2-3 is just seed variation between two renderings of the same kind of noise (more for clicks under 20 ms and short-decay noise hits): don't chase it.
- `--png --ref` adds a strip on the right of the spectrogram: average spectrum of the render (orange) and the example (cyan) on the same log-frequency rows, so a gap in brightness or low end is visible.

It compares character (brightness, length, weight, hit count), not waveforms: a distance near 0 is a very similar sound, not a copy. Use a reference to match a feel, not to reproduce a copyrighted recording; use CC0 examples only. The example is only read locally and never sent anywhere.

**Licence of the example.** Analysing a file to write a new patch is what a designer does with a reference by ear: the output is a recipe, never the example's audio. Never copy the example into the game's audio folder or into a patch as a sample layer. Some sound libraries forbid AI/ML training (Sonniss GDC bundle, BOOM Library). This is not training, but note the example's source and licence in the patch `description` so it can be checked.
