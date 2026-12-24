# Chapter 5: Judging audio without ears

Claude cannot listen. Measurement can catch most technical faults and many aesthetic ones, but not all. The protocol: **measure every asset, render and measure the mix as it is really heard, compare to references, and put what numbers can't decide on one short listening page per stage.** Never report "sounds good"; report numbers and say what was not heard.

## 1. Asset metrics and thresholds

`scripts/audio_check.py files ...` computes all of these (NumPy and ffmpeg).

| metric | what it catches | threshold (one-shots unless noted) |
|---|---|---|
| true peak (4x oversampled) | clipping, inter-sample overs | <= -1 dBTP per file; mix <= -1 dBTP |
| first / last sample | clicks at start/end | under -48 dBFS (else 1 to 2 ms fade-in, 5 to 20 ms fade-out) |
| DC offset | thumps on start/stop, wasted headroom | mean under 0.5% of peak |
| onset (time to within 20 dB of peak) | late sound, felt as input lag | <= 5 ms for action sounds; <= 15 ms for anything gameplay-timed |
| silent tail | voice slots held for nothing | trailing near-silence <= 100 ms |
| length | blur, voice exhaustion | frequent hits 0.15 to 0.4 s; UI 0.03 to 0.25 s; tells 0.4 to 1.0 s |
| momentary max (loudest 400 ms) / loudest 125 ms | perceived loudness of a short sound | within 1 dB across takes of one event; family targets in SKILL.md §5 |
| crest factor | squashed or droning sound | impacts >= 12 dB (15 to 20 ideal); < 10 on a short sound = squashed |
| spectral centroid | brightness | frequent combat sounds 600 Hz to 3 kHz; centroid > 4 kHz on a sound heard 10+ times a minute = fatiguing |
| band shares (<150, 150-500, 500-2k, 2-6k, >6k) | lane, harshness, thinness | >6 kHz share > 30% = fizz; 2-6 kHz share > 45% on a loud sound = harsh; <150 Hz share > 70% = **sub-only, inaudible on laptops/phones** |
| tonal share (energy in the 5 strongest narrow peaks) | beeps, boops, whines | > 50% with centroid > 400 Hz on a short non-musical sound = a beep; any steady tone > 1 kHz in a bed = a whine |
| spectral flatness (100 Hz-10 kHz) | noise vs tone | impacts 0.05 to 0.35; < 0.01 = a pure tone |
| sharpness (acum, DIN 45692 style) | piercing quality | <= 1.75 to 2 acum for anything that repeats (the annoyance model's knee) |
| loop seam | clicks/surges at the loop | sample jump across the wrap no bigger than the file's typical step; RMS of the last and first 50 ms within 1 dB |

Proper psychoacoustic metrics (MoSQITo, a Python package we do not have): ISO 532-1 Zwicker loudness (sones), DIN 45692 sharpness (needs 48 kHz), roughness (Daniel and Weber), ECMA-418 tonality. **Zwicker/Fastl psychoacoustic annoyance**: PA = N5 x (1 + sqrt(wS^2 + wFR^2)), with wS = (S - 1.75)+ x log(N5 + 10) and wFR = 2.18 / N5^0.4 x (0.4 F + 0.6 R) (N5 = loudness exceeded 5% of the time in sones, S sharpness in acum, F fluctuation strength, R roughness). Loudness dominates it. Use it to **rank candidates**, not as a pass/fail [src: arXiv 2410.22208; Cook].

## 2. Pool metrics (variation health)

`audio_check.py pool take1 take2 ...`:
- Loudness spread across takes <= 1 dB (after gain trims); <= 3 dB raw.
- Spectral similarity between takes 0.6 to 0.97: above 0.97 the takes are near-identical (machine-gun risk); below 0.6 they are different sounds (the "sometimes it's another sound" problem).
- Length spread under 30%.
- Count: frequent events >= 4 takes (or layered combinatorics).

## 3. Rate metrics (how often, how dense)

Log every play in a bot run (event, time, take, gain, pitch, position, bus). Then compute:
- **Plays per minute per event.** Anything over 20 a minute is a "frequent" sound: strictest thresholds for brightness, tonality, length and variation.
- **Repetition index**: the share of plays that are the same take at the same pitch (within 1%) as a play in the previous 2 s. Want < 5%.
- **Events per gameplay action**: how many separate events fire on one hit / shot / step. More than 3 unrelated events per action is a sound-salad risk; consolidate into one designed composite.
- **Concurrent voices** over time: peak and 95th percentile per category; steals and rejections per event.
- **Inter-onset intervals** of the same event: a regular pattern (low variance) at 4+ per second reads as a buzz.

## 4. Render the mix and measure what the player hears

Assets that pass alone can fail together. Two ways:
1. **Offline render (preferred for an agent)**: from the play log and the WAVs, render the mix in Python: each play placed at its time with its gain, pitch (resample), pan, bus level, ducking and limiter applied as the game would. Deterministic and windowless.
2. **In-engine capture**: an `AudioEffectRecord` on Master during a scripted run (works with `--headless` in 4.7.2, measured here; see chapter 7 §7).

On the render, measure:
- Integrated loudness (target §1 of chapter 1), LRA (10 to 18 LU for an action game), true peak.
- **Short-term loudness timeline** (3 s windows): flat stretches with no valleys = no dynamics; spikes > 10 LU over the median = something too loud.
- **Per-bus and per-category share** of loudness (render each bus separately): in combat the player's sounds should be the largest effects share; music 6 to 8 LU under the effects; ambience 15+ LU under; UI and babble well under the music's foreground.
- **Masking estimate**: for each important event (tell, player hit, damage taken), compare its band energy in its own 50 to 150 ms window against everything else in that window, per critical band (or third-octave). Require the event to be >= 6 dB above the rest in at least one band that defines it; a tell must be >= 3 dB above the bed in its lane. This is a rough partial-loudness estimate; a full model (Glasberg and Moore) is better if available.
- **Frequency-balance timeline**: the long-term spectrum of a fight should resemble a reference game's (see §5); excesses at 2 to 6 kHz or > 6 kHz relative to the reference predict harshness; a deficit at 100 to 300 Hz predicts thin; an excess under 80 Hz predicts boom.
- **Small-speaker check**: re-render through a laptop curve (high-pass 4th order at ~180 Hz, a gentle dip above 10 kHz) and re-run the masking check; every gameplay-critical sound must still pass. Sub-only sounds disappear here.
- **Limiter activity**: share of time the limiter reduces gain by > 1 dB; want < 2% of the time.

## 5. Reference matching

- No published LUFS exists for Hades or Doom's in-game mix. Get references by measuring: a gameplay capture with no commentary that the owner supplies. OST albums are mastered far louder (around -10 to -14 LUFS) and are not mix references.
- Build reference **profiles per family** (player melee hit, gunshot, footstep, UI confirm, enemy tell, damage taken, combat music bed): length, centroid, band shares, crest, onset, tonal share. Rank candidates by normalised distance to the profile and log the numbers with every choice.
- Use typical values where no reference exists (chapter 1 §8 and SKILL.md §5).

## 6. A/B by numbers

For any change, measure before and after the same way (same render of the same bot run) and report the differences in a table: loudness, peak, LRA, per-family centroid and band shares, masking margins of key events, repetition index, voice counts. A change is "better" only on the metrics it targeted and only if it doesn't worsen the others. Keep the before files (lossless) so it can be reverted.

## 7. Musical checks

- **Tempo and bar grid**: estimate BPM (onset autocorrelation) and the first downbeat; every edit point must fall on a bar line within 10 ms; crossfades >= 1 beat.
- **Key**: estimate the key (chroma vs key profiles, Krumhansl-Schmuckler); joined sections must share a key or be closely related; stingers and tonal UI must fit the current key. Score clashes with a sensory dissonance model (Sethares or Plomp-Levelt on the spectral peaks of the UI sound + the tonic triad).
- **Loop seams**: as in §1, at the bar line.
- **Phrase lengths**: sections should be 4, 8 or 16 bars; a cut at bar 3 of an 8-bar phrase sounds wrong even if it's on a bar line.
- **Shape**: a cue with no change in short-term loudness or density for 60 s+ in a scene with changing picture is suspect.

## 8. What numbers cannot decide (listening page, never wait for the answer)

Taste, genre fit, whether something "sounds like a gun", emotional fit, cultural associations, whether a voice is cute or annoying. For these:
- Build a **listening sheet**: a single WAV with numbered, announced (or spaced) clips at in-game levels, each 1 to 4 s, with a written list of times. Before/after pairs side by side.
- Ask **forced-choice questions** that take seconds to answer: "1, 2 or 3 for the blade hit?", "too loud / right / too quiet?", "does 4 sound like a revolver: yes/no?". Never ask open-ended "how does it sound?" or ask the human to tune numbers.
- Keep it to under 2 minutes of listening per round.
- Record the answers as data (which profile won) so future picks can be ranked against the human's choices.
- When the owner's verdict contradicts the numbers, the owner is right: update the thresholds.

## 9. Reporting honestly

- Say what was measured and how, what was rendered in context, and **what no one has heard**.
- Never claim a sound is pleasant, punchy or fitting from numbers alone; say it "passes the checks for X".
- List the sounds the human should hear first (most frequent, most changed).
