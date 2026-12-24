# Chapter 7: Godot 4 audio, the parts that matter

Facts checked against the Godot 4 stable class reference (October 2026). Property names are exact; defaults are in brackets.

## 1. Buses

- The layout lives in `res://default_bus_layout.tres` (project setting `audio/buses/default_bus_layout`). It can also be built in code with `AudioServer.add_bus()`, `set_bus_name()`, `set_bus_send()`, `add_bus_effect()`, `set_bus_volume_db()`. Building in code keeps it in version control as readable script and lets tuning data set the levels.
- Buses send **right to left** only (no loops). A bus with no send goes to Master.
- 0 dB on Master is the digital ceiling. Everything above clips. -6 dB is half the amplitude.
- Players name their bus by string. Renaming a bus silently reroutes its players to Master: rename in one commit with all its users, and assert bus names in a test.
- A bus that has been silent for a few seconds is switched off with its effects. Reverb tails can be cut by this if the bus goes silent mid-tail; it rarely matters.
- `AudioServer.get_bus_peak_volume_left_db(bus, channel)` / `_right_db` give a live peak meter per bus, useful to log a fight's per-bus peaks (see §7).

**Recommended layout for an action game** (left to right in the editor, all eventually reaching Master):

| bus | sends to | effects (in order) | starting level |
|---|---|---|---|
| Master | output | HardLimiter (ceiling -1.0, release 0.1) | 0 dB |
| Music | Master | Compressor (sidechain = Duck) for ducking, LowPass (for the "muffled" state, cutoff 20000 when off) | -6 to -10 dB |
| SFX | Master | none, or a gentle Compressor (threshold -12, ratio 2, attack 1000 us, release 120 ms) as glue | -3 dB |
| SFX/Player | SFX | none | 0 dB |
| SFX/Enemy | SFX | Compressor (sidechain = SFX/Player, threshold -24, ratio 3) so enemies dip when the player acts | -4 dB |
| SFX/World | SFX | Reverb send (see below) | -6 dB |
| UI | Master | none | -8 dB |
| Voice (babble, VO) | Master | HighPass 120 Hz | -4 dB |
| Ambience | Master | Compressor (sidechain = SFX) | -12 dB |
| Reverb | Master | Reverb (wet 1.0, dry 0) | -12 dB |
| Duck | (silent bus: volume -80 or sends nowhere useful) | none | key bus only |

The "Duck" key bus: play a copy of any sound that should push the music down (a dialogue line, a boss roar, a big stinger) on a bus the Music compressor listens to. Godot's compressor `sidechain` property takes a bus name.

## 2. Effects available (and how to use them)

- **AudioEffectHardLimiter**: `ceiling_db` [-0.3], `pre_gain_db` [0], `release` [0.1 s]. The modern limiter; the old `AudioEffectLimiter` is deprecated. Put one last on Master. If it is working more than occasionally (a meter shows > 1 dB of reduction most of the fight), the mix is too hot: fix levels, don't lean on the limiter.
- **AudioEffectCompressor**: `threshold` [0 dB, range -60..0], `ratio` [4, 1..48], `attack_us` [20, 20..2000 microseconds], `release_ms` [250, 20..2000], `gain` [0, -20..20], `mix` [1.0], `sidechain` [empty; a bus name]. For ducking: threshold -30 to -20, ratio 4 to 8, attack 2000 us (the max, 2 ms, still fast), release 300 to 600 ms. Note attack is in microseconds.
- **Filters**: LowPass, HighPass, BandPass, BandLimit, Notch, LowShelf, HighShelf (`cutoff_hz`, `resonance`, `gain`, `db` slope 6/12/18/24). Animate a LowPass on Music for pause, low health, room-clear, "underwater". Keep resonance low (0.5) to avoid a whistle.
- **EQ6 / EQ10 / EQ21**: fixed-band graphic EQs (`set_band_gain_db(band, db)`). Fine for broad bus tilts; for surgical cuts, bake the EQ into the file offline instead.
- **Reverb**: `room_size`, `damping`, `spread`, `hipass`, `dry`, `wet`, `predelay_msec`, `predelay_feedback`. Use one on a send bus, not on every bus. Short and dark for interiors (room 0.3, damping 0.6, hipass 0.2, wet on the send bus 1.0, bus level -14 to -10).
- **Delay, Chorus, Phaser, Distortion (clip / overdrive / lofi), PitchShift, Panner, StereoEnhance, Amplify**: occasional. Distortion "lofi" on a radio-voice bus. PitchShift costs CPU and smears transients; prefer `pitch_scale` on the player.
- **Capture / Record / SpectrumAnalyzer**: analysis and recording. `AudioEffectRecord` on Master can write a WAV of a real play session for offline measurement (see chapter 5): set `recording_active = true`, then `get_recording().save_to_wav(path)`.

## 3. Players

- **AudioStreamPlayer** (non-positional: UI, music, the player's own sounds), **AudioStreamPlayer3D** (positional).
- `max_polyphony` [1]: how many overlapping plays one player node can carry. When exceeded, **the oldest is cut** (a hard cut can click; fade it yourself if it matters). One player with polyphony 4 is cheaper and simpler than four players.
- `pitch_scale` [1.0] multiplies the sample rate: pitch and speed change together (fine for one-shots).
- `volume_db` [0]; `volume_linear` is the same in linear.
- Pausing: players stop when their node is paused. UI and dialogue sounds that must play during a pause menu need `process_mode = PROCESS_MODE_ALWAYS`.
- **AudioStreamPlayer3D** defaults worth knowing: `attenuation_model` inverse distance, `unit_size` 10, `max_db` 3, `max_distance` 0 (no cutoff), `panning_strength` 1.0, and **`attenuation_filter_cutoff_hz` 5000 with `attenuation_filter_db` -24**: distant sounds are low-passed by default. For a top-down game where the camera is far from everything, this can dull every enemy tell; check it. Set `attenuation_filter_db` to 0 to disable it, or raise the cutoff.
- For a fixed top-down camera, positional audio is mainly panning. Many top-down games play everything near-2D with a mild pan (`panning_strength` 0.3 to 0.6) and a gentle level falloff, so off-screen threats stay audible.

## 4. Streams

- **AudioStreamRandomizer**: a pool of streams with weights. `playback_mode` [random, no repeats] / random / sequential; `random_pitch` [1.0] is a *multiplier range*: 1.05 means between 1/1.05 and 1.05 (about +-0.85 semitone); `random_pitch_semitones` sets the same thing in semitones; `random_volume_offset_db` [0]: 2.0 means +-2 dB. `add_stream(index, stream, weight)`. This is the built-in round-robin; use it instead of hand-rolled pickers unless you need per-take gain trims.
- **AudioStreamPolyphonic**: one player, many sounds started from code (`get_stream_playback().play_stream(stream, offset, volume_db, pitch_scale)`). Good for UI and babble pools.
- **AudioStreamInteractive** (4.3+): interactive music. Clips plus a transition table: `from_time` immediate / next beat / next bar / end; `to_time` same position / start / previous position; `fade_beats`; fade modes disabled / in / out / cross / automatic; optional filler clip (for a stinger between two sections); auto-advance and "hold previous" (return to the held clip after a stinger). Switch at runtime with `(player.get_stream_playback() as AudioStreamPlaybackInteractive).switch_to_clip_by_name(&"combat")`.
- **AudioStreamSynchronized**: up to 32 streams played in lock-step; `set_sync_stream_volume(index, db)` changes a layer's level. This is vertical layering (stems). Tween the per-layer dB over 1 to 4 s rather than jumping.
- **AudioStreamPlaylist**: plays a list in order or shuffled, with `fade_time`.
- Beat-aware transitions need the source files to know their tempo: `AudioStreamOggVorbis` / `AudioStreamMP3` have `bpm` [0], `beat_count` [0], `bar_beats` [4], `loop` [false], `loop_offset` [0]. Set them (in the import dock or in code) or "next bar" means nothing.
- **AudioStreamGenerator**: push frames from GDScript for runtime synthesis. Fine for a babble voice or a theremin; for anything heavy, synthesise offline in Python and import WAVs.
- **AudioStreamWAV** import: compression mode (since 4.3 the default is QOA, a lossy but cheap codec; use "PCM" for very short, transient-critical sounds if a test shows smearing), loop mode and points, `edit/trim` (cuts leading/trailing silence), `edit/normalize` (peak-normalises: **turn it off**, it undoes deliberate level choices), force mono. Use OGG for music and long beds, WAV for short one-shots.

## 5. Timing

- Audio output latency on desktop is typically 15 to 30 ms (`AudioServer.get_output_latency()`). Add the onset delay inside the file (the time from sample 0 to the first loud sample) and the frame you trigger on. Budget: a hit sound should be audible within about 50 ms of the visual hit. Trim files so the transient is at sample 0 to 5 ms.
- Trigger impact sounds on the hit frame, not at the end of hit-stop. Hit-stop freezes the picture; the sound must still play at once (it sells the freeze).
- Music sync: `AudioStreamPlayer.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()` gives the heard position. Use it to land stingers or visuals on a beat.

## 6. Voice management Godot does not do for you

Godot has no global voice limiter, no priority system and no HDR. Our one place for this is the `Sounds` class in `scripts/world/sounds.gd` (a node made on first use, not an autoload; never build a second sound system). Extend it there if a rule is missing. The rules worth having, per event: a cap on simultaneous voices, a minimum gap between starts, a priority (player > threat > enemy > world > UI chatter), a per-event and global "steal the oldest/quietest with a 50 to 120 ms fade" rule, a per-category budget (for example, at most 6 enemy voices at once), and a "never the same take twice running" picker with pitch and volume spread. Route every play through it so the rules hold and so tests can count plays.

## 7. Headless testing

- Caps, gaps, bus routing and play counts can be checked through the one place that plays all sounds (ours: `scripts/world/sounds.gd`).
- **Recording works in 4.7.2, measured here:** `--headless` with an `AudioEffectRecord` on Master records the real mix, and so does `xvfb-run` with `--write-movie`. Use one or the other: **both together crash.**
- Or reconstruct the mix offline from a log of (time, event, take, gain, pitch, bus) and the sound files: deterministic and needs no window (chapter 5).
