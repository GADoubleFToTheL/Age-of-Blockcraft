# Chapter 4: Dialogue babble and UI sounds

Confidence: **[src]** read in a primary or near-primary source; **[prac]** practitioner rule of thumb; **[inf]** our inference, a starting value to tune.

## 1. How the well-known babble systems work

**Animal Crossing's "Animalese"** [src: Nookipedia; animalese.js source]
- Built from real recorded speech chopped into one short sound per letter (one per kana in Japanese builds), played back fast and strung together. Each villager has a pitch; mood and text speed shift it. Faster text means faster, higher speech.
- The fan reference version (animalese.js) gives each letter a fixed 75 ms slot cut from a 150 ms recording, pitches by resampling (so pitch and speed move together), and renders non-letters as silence. Its "shorten" mode keeps only the first and last letter of each word: "hello world" becomes four sounds. Fewer sounds per word is the main thing that keeps it from grating.
- What makes it pleasant: the source is **a human voice** (rich, noisy, formant-shaped, never a pure tone), it is fast enough to blur into a "talking" texture, and each character's pitch is stable.

**Undertale / Deltarune** [src: forum and plugin write-ups]
- One very short blip per visible character; spaces and punctuation are silent; each speaker has their own blip timbre (Sans, Papyrus and Toriel are told apart by blip alone). An RPG Maker plugin copying it enforces at least 30 ms between blips and adds a small random pitch.

**Celeste** [src: Kevin Regamey (Power Up Audio) thread; FMOD's Celeste sample project]
- Each character's voice is a synth through a parametric EQ that imitates vowel formants, with the formants automated between vowels, and pitch played live on a pitch wheel.
- Per emotion: about 40 good syllables, split into 20 quick passing ones, 10 stressed ones and 10 sentence endings.
- Playback rules: never the same syllable twice running; stressed syllables less often; when the line finishes typing, play an **ending syllable** (or stop at once if a stressed one is sounding). Emotion is carried by pitch: high/low, steady/wandering, slow/fast.
- This is the best model for a synthesised voice: it is designed as a performance, not a beep per letter.

**Others** [src, lighter]: Banjo-Kazooie's are real performed gibberish voices. A Short Hike uses simple pitched blips. Night in the Woods cut most murmur. Springbound (devlog) loops about 40 samples of a real sustained voice (a single wave cycle sounded robotic), spreads characters over a 7-semitone range, glides pitch about 0.1 s at each word start, adds slight vibrato, and closes a low-pass to about 280 Hz between words so word boundaries read.

## 2. Babble recipe (starting values)

1. **Source**: a voiced, noisy, formant-shaped sound. Best: real recorded vocal syllables. Synth fallback: a band-limited saw or pulse (not a sine) through two or three formant band-passes, plus a 5 to 10 ms breath-noise onset. Formants (adult male, Peterson and Barney): "ee" 270/2290 Hz, "eh" 530/1840, "ah" ~730/1090, "oo" ~300/870 [src for ee/eh; others standard values]. Scale formants up 15 to 20% for a small or female voice.
2. **Syllable**: 50 to 90 ms, attack 3 to 8 ms (no click), most of the length a decay, ends at exactly zero. A tiny pitch glide (up 1 to 2 semitones over the syllable, down at sentence ends) makes it sing rather than beep.
3. **Rate**: throttle by **time**, not letters: one syllable every 60 to 100 ms at normal text speed (that is about every 3 letters at 40 letters a second). Never under 30 ms apart.
4. **What to skip**: spaces, punctuation, digits. Optionally first-and-last-letter of each word only.
5. **Pitch**: a base per character spread over about a fifth to an octave across the cast; per-syllable variation of +-1 to 2 semitones, never the same take twice running; rise at "?", fall at the end of a statement, stress on "!". Optional: quantise syllable pitches to a pentatonic scale in the music's key so babble never clashes with the score [inf].
6. **Endings**: when the line finishes, play one longer ending syllable (100 to 160 ms, falling or rising by mood). This is what makes it sound like a sentence.
7. **Level**: under the music's foreground, about 6 to 10 dB under the gameplay hits; the dialogue box is usually up when combat is paused, so it competes with music and UI, not with combat. Duck music 3 to 6 dB while a line types [inf/prac].
8. **Spectrum**: centroid 500 Hz to 2 kHz; some energy at 2 to 4 kHz is needed for "voice" presence (a centroid under 400 Hz with nothing above 4 kHz reads as a muffled toot). Low-pass at 5 to 6 kHz, high-pass at 120 Hz.
9. **Accessibility**: an option to turn babble off; fewer syllables when the player fast-forwards; the first press completes the line and its ending syllable.

**Failure modes**: a sine or pure-harmonic tone per letter (the "beep" complaint); the same pitch on every syllable (drone); too dense (a hum) or too sparse (a metronome); all characters using one timbre; clipping clicks at syllable edges; babble louder than the music; babble continuing after the text is complete.

## 3. UI sound design

**Grammar** [prac]: rising pitch = confirm / forward; falling = back / cancel; dull, low or slightly detuned = denied / error; nearly inaudible = hover.

**Durations** [prac]: hover 30 to 80 ms (or silent); click/select 30 to 150 ms; confirm 100 to 250 ms (two rising notes, a third or fifth); big moments (purchase, upgrade taken, level up) 300 to 800 ms and richer; error 150 to 400 ms, falling. Trim to the transient, no dead air.

**Timbre**: never a bare sine. Recipe: a 5 to 15 ms band-passed noise tick (2 to 6 kHz, low level) for definition, plus a pitched body (triangle, soft FM 1:1 or 1:2 ratio, or a plucked string) at a 300 Hz to 1.5 kHz fundamental with a 40 to 150 ms exponential decay, plus optional low thump under 200 Hz for important actions. High-pass at 120 Hz, tame 2 to 5 kHz, 2 to 10 ms fades. Pitch the tonal parts to the music's key. One shared short room reverb for the whole UI set glues it into a family.

**FM bell (for "glass"/"chrome" UI)** [src: Chowning]: carrier:modulator 1:1.4, index peaking around 10 and decaying with the amplitude. For UI, shorten to 80 to 250 ms with an index of 2 to 5 decaying in about 30 ms. Whole-number ratios stay in tune; 1:1.4 or 1:3.5 give metal and glass.

**sfxr reference points** [src: jsfxr source]: the "pickup coin" preset is a square/saw at about 565 to 2860 Hz, no attack, 0 to 23 ms sustain, 23 to 570 ms decay, with a 50% chance of an upward arpeggio jump (the classic two-note coin). "blipSelect" is a 20 to 180 ms single tone, 145 to 1270 Hz, high-passed. Chip presets are a fine starting shape but read as retro; for a modern look, replace the raw square with a filtered, enveloped, slightly noisy tone.

**One family**: design the confirm sound first, then derive hover (shorter, quieter, higher-passed), back (the confirm's interval inverted), error (lower, duller, a minor second), purchase/take (confirm plus a low thump and a sparkle tail).

**Rate limits**: held-stick scrolling must not machine-gun: at most one hover sound per 60 to 80 ms, or only when the scroll stops; no sound when focus moves programmatically; a UI sound playing while the same one is still loud should be skipped, not stacked.

**Loudness**: quieter than feels natural. Short-term about -26 to -30 LUFS for clicks against hits around -20 to -23 [prac/inf]. A UI cue can start to grate by the tenth play: judge by the hundredth.

## 4. Pickups and rewards

Two or more bright notes rising by a consonant interval, on the exact frame of collection, short and dry, level-matched across the set so a chain of pickups doesn't pile up. Scale with value: bigger reward, more notes, higher, a longer tail [prac]. A rapid chain should step up a scale (Peggle 2 plays peg hits as rising diatonic scales that fit the current harmony) and reset after a pause.
