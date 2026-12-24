# Chapter 6: Making the sounds

Ready-made recipes and a renderer are in the skill `game-sfx`. This chapter is the craft behind it.

## 1. Pipeline per sound
1. Write the spec first: role, frequency lane, length, priority, how often it plays (chapter 2).
2. Make or cut 4 to 6 candidates per layer. Keep raw files.
3. Condition each: trim to the transient (onset under 5 ms), DC removal, 2 ms fade-in if needed, 10 to 30 ms fade-out, cut the tail where it falls 50 dB under the peak, high-pass at the lane's floor, gentle low-pass if fizz above 10 kHz isn't wanted.
4. Measure with `scripts/audio_check.py` and **reject** by the thresholds in SKILL.md §6. Rank the survivors by distance to the reference profile for that sound family.
5. Level the chosen takes to one momentary-max within 1 dB.
6. Check the pool's similarity (`audio_check.py pool`): takes must be variations of one sound (similarity 0.6 to 0.97), not five different sounds.
7. Render the event in context (chapter 5 §4) with its neighbours before accepting.

## 2. Synthesis in NumPy

Synthesis gives exact control and perfect consistency across variants. Use it for UI, babble, sub layers, transients, tells, risers and drones; use recordings (`tools/vorrat/`, CC0) for organic material (flesh, creature voices, foley, crowds).

**Building blocks**
- Envelopes: exponential decays (`exp(-t/tau)`), tau 5 to 30 ms for clicks, 30 to 150 ms for bodies, 100 to 400 ms for subs. Attack ramps of 1 to 5 ms (never 0 samples, it clicks; never above 10 ms on an impact, it softens).
- Pitched sub: a sine starting at 90 to 150 Hz dropping to 40 to 55 Hz over 80 to 250 ms (exponential), then add its 2nd and 3rd harmonics at -10 to -14 dB (or soft-saturate with `tanh(drive*x)`) so it is audible on laptop speakers.
- Transient: 2 to 15 ms of noise, band-passed (1 to 8 kHz), sharply enveloped; or a single-cycle click filtered; mix 6 to 12 dB above the body for the first 5 ms.
- Body: a filtered noise burst (band-pass 200 Hz to 2 kHz, resonance moderate) or a pitched membrane (2 to 4 inharmonic partials, ratios like 1, 1.59, 2.14, 2.65 for a drum/plate), 30 to 150 ms.
- Metal: inharmonic partials (FM with non-integer ratio, or a modal bank with 6 to 12 partials at ratios such as 1, 2.76, 5.40, 8.93), short decays for small objects.
- Whoosh: pink or white noise through a band-pass whose centre sweeps up then down with the motion (400 Hz to 3 kHz to 600 Hz) and an amplitude envelope peaking at the fastest point; 120 to 300 ms for fast swings.
- Riser / tell: noise or saw with a rising band-pass or pitch over the wind-up length, ending exactly at the strike frame, plus a short "lock" transient at the end.
- Drones / beds: several detuned oscillators or filtered noise layers with slow random modulation (0.05 to 0.3 Hz); no single steady sine above 1 kHz; loop lengths in prime-ish ratios.
- Reverb in synthesis: keep one-shots dry; give the game one reverb send per space.

**NumPy notes**: generate at 48 kHz in float64, filter in the frequency domain (`np.fft.rfft`, multiply, `irfft`, with zero padding as in `scripts/klang.py`; SciPy is not installed), band-limit any saw/square (sum harmonics below Nyquist or use PolyBLEP), end every file with a zero sample and a fade, write 24-bit or float WAV, keep a seed per variant for reproducibility. Normalise by momentary loudness, not peak.

## 3. Music from another source (a composer, a library)

- Treat delivered music like any asset: measure tempo, key, loudness, sections and loop points; reject what doesn't fit.
- Never cut music by script at arbitrary times: cut only at bar lines computed from the tempo and the first downbeat (verify the downbeat by onset strength), cross-fade over 1 beat or more, keep key compatibility between joined sections (same key or a related one: relative major/minor, a fifth).
- A theme should be shared across contexts (title, home, combat, boss, ending) as arrangements; disconnected tracks with no shared motif make the game's music feel random.
