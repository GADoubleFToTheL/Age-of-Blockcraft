# Styles and category recipes

"By ear" and "approved" mean the author's listening rounds, not ours.

## Style

Each style uses one toolset. Use it for every sound in the game so they all feel related.

| Style | Sources | Character |
|---|---|---|
| **Retro / chiptune** | `square` (duty 0.125/0.25/0.5), `triangle`, `noise`; no reverb | Hard pitch steps, arpeggios, short decays |
| **Cartoon / casual** | `sine` + `fm` (bells, bling), `partials` (wood, xylophone, marimba), `vibrato` (boing, wobble), driven sine thumps; small `reverb` (mix 0.08-0.18) | Round, soft and bouncy. Pitch overshoot and settle. No harsh noise and no square buzz. |
| **Grounded / realistic** | **Recorded CC0 samples** in the foley pattern (impact + texture + room). Synth layers only as sweeteners (a sub thump, a filtered-noise tail) or for UI | Sounds like a material, not a synth. Procedural foley built from noise and sine thumps (hooves and footsteps) was rejected by ear as toy-like, so don't ship it. The exception is a struck object: `modes` synthesis (`chest_knock_wood`, `metal_drop`, `glass_clink`) passed the ear test. Weather and water beds (`rain_loop`, `wind_loop`, `fire_loop`, `stream_loop`) are synth textures that measure right but have **not** had an ear check yet: use them as beds, say so in the report, and switch to samples if the owner hears them as synthetic. |

## Category recipes

Starting points. Values are typical ranges; ✓ marks a tested recipe in `recipes/`, named `<sound>_<style>.json`.

| SFX | Recipe |
|---|---|
| Coin, retro ✓ | Square at 50% duty, two notes a 4th up (988→1319 Hz), 60 ms + 200 ms decay, plus a quiet octave sine |
| Coin, cartoon ✓ | FM bell (ratio 3, index 2.5→0.3) on B5→F#6, octave shimmer partials, a noise glint on the 2nd note, reverb 0.18 |
| Jump, retro ✓ | Square, 8 cents detune, 180→520 Hz over 180 ms, low-pass opening 2.5→6 kHz |
| Jump, cartoon ✓ | "Boing": sine with rich partials rising 220→540 Hz then settling to 480 Hz, a 16 Hz spring vibrato that decays, a soft band-passed air whoosh |
| Hit, synth placeholder (`hit`) | Noise snap (HP 2 kHz, 15 ms) + driven sine 160→55 Hz (150 ms) + band-pass noise 1200→400 Hz crunch. For a grounded game, replace it with recorded impacts. |
| Footstep, grounded ([material.md](material.md)) | **The foley pattern**: shared CC0 impact (HP 150, LP 3.5 kHz, -3 dB) + dirt texture cut, reverb 0.05, 4 paired variants. Asks -19 LUFS, but the peak ceiling holds it at about -21 (variants -20.7 to -23). Approved by ear. |
| Knock on wood ✓ (`chest_knock_wood`) | `wood_plate` modes at 300 Hz, hardness 0.6, + a box-cavity mode pair at 130 Hz (T60 0.12 s) + a 9 ms noise tick, -19 LUFS (a knock this sharp cannot reach -16 within the default 6 dB `limit_db`) |
| Metal drop ✓ (`metal_drop`) | Your own `modes` at 620 Hz: the `metal_bar` ratios with stronger upper modes (0 / -3 / -6 / -9 / -12 dB) and a near-unison pair at 1.004 that beats, T60 0.7 s for the fundamental. Struck 7 times, gaps shrinking ×0.72 from 0.22 s, levels 0 / -4 / -8 / -11 / -14 / -17 / -20 dB, each at another `position`; a noise tick on every strike; a soft short floor thump (sine 180→90 Hz in 40 ms, -14 dB); highpass 80, reverb 0.1. By ear: v1 (one dominant mode, 5 even strikes) scored 6/10 for lacking layers; a louder 130→55 Hz thump bothered; a 0.9 s ring with a strong beat read as glass, not metal |
| Glass clink ✓ (`glass_clink`) | Two `glass` layers at A5 and 886 Hz, the second at -12 dB: a gentle 6 Hz beat (make the second glass louder or further off in pitch and every beat reads as a hit), hardness 0.9 near the rim, + a 5 ms tick above 5 kHz, -21 LUFS (the same `limit_db` ceiling as the knock) |
| Hit, cartoon ✓ | "Bonk": driven sine 300→70 Hz + woodblock partials at 520 Hz + soft cloth slap, reverb 0.1 |
| UI click ✓ | Noise tick (HP 3 kHz, 6 ms) + triangle 2000→1700 Hz (25 ms), master HP 300 Hz, -20 LUFS |
| UI hover | Sine or triangle at 2-3 kHz, 20-40 ms, 6 dB below the click |
| UI confirm (`ui_confirm`, awaiting ear check) | Two rising notes (major 3rd or 5th), 60 + 120 ms, triangle or square |
| UI error / deny (`ui_error`, awaiting ear check) | Two falling notes, or a buzz at 150-250 Hz (square/saw), 200-300 ms |
| Laser, retro (`laser_retro`, awaiting ear check) | Saw or square, 1500→300 Hz over 100-250 ms + a 5 ms noise click |
| Explosion, retro (`explosion_retro`, awaiting ear check) | Noise with low-pass sweeping 3 kHz→200 Hz over 0.8-1.5 s, driven sub sine 60→35 Hz, noise crack at the start (HP 1 kHz, 30 ms), -12 LUFS |
| Coin, 8-bit lo-fi (`coin_8bit`, approved by ear) | `coin_retro`'s two notes (25% square B5 -> E6) through `crush` 5 bits / 12 kHz, + a triangle octave up at 4 bits; harsh allowed (aliasing is the sound) |
| Robot blip (`robot_blip`, approved by ear) | Saw E4 -> A4 with `ring` 120 Hz at 60% wet + a quiet clean triangle (the `lead`), low-passed at 3.5 kHz |
| Harp / pluck (`pluck_harp`, approved by ear) | Four `pluck` strings C5 E5 G5 C6, 70 ms apart, decay ~1 s, brightness 0.4, position 0.2, small room; no `expect.pitch` (the tracker misreads overlapping rings) |
| Sci-fi zap, folded (`zap_fold`, approved by ear) | Sine 800 -> 150 Hz through `shape` fold (amount 3) at -6 dB, low-passed at 2.2 kHz, over the same clean sine (the `lead`) + a 10 ms noise crack |
| Power-up, retro (`powerup_retro`, awaiting ear check) | Square or saw sweep 200→1200 Hz over 300-600 ms, or a fast rising arpeggio |
| Hurt / damage | Square 600→150 Hz over 150 ms + noise burst, a little drive |
| Death / game over | Square or triangle 600→60 Hz over 0.8-1.2 s, or a slow falling arpeggio |
| Level-up jingle | Major arpeggio C-E-G-C (523/659/784/1047 Hz), 90 ms per note, last note held 400 ms; layer square + triangle an octave up |
| Footstep | Heel hit + toe hit 30-50 ms later: noise LP 800-2000 Hz (by surface) + tiny thump at 100-150 Hz, 80-150 ms. 4-5 variants with jitter. |
| Whoosh / swing ✓ (`whoosh_swing`) | Noise band-pass with center 300→2000→500 Hz (q 1.5-3), envelope peaking 40-60% in, 150-400 ms. By ear: the single sweeping band scored 10/10; a `doppler` pass of a fixed band (8/10) and a two-band thin+body version (8/10) were good but less clean |
| Pass-by / flyby ✓ (`flyby_drone`) | Every layer through the same `doppler`. A quadcopter: four pulse rotors (duty 0.25) close together at 292-305 Hz, each with its own slow vibrato (0.5-0.8 Hz, 0.05 st) so they beat, lowpass 6 kHz; prop-wash noise band 3 kHz q 0.8 at -13 dB; a faint motor whine (sines at 1.19 and 2.38 kHz, -16/-22 dB); 20 m/s at 4 m. By ear: one detuned saw with vibrato read as weird or a UFO, rotors at 120-140 Hz as a motorbike, and a dull lowpass lacked the high whine |
| Magic / sparkle | 15-40 sine layers at 2-8 kHz, 20-40 ms each, `at` scattered over 0.6 s with jitter, plus a soft pad note |
