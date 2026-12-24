---
name: game-audio
description: Mischung, Lautheit, Busse, Musik-Regie und Beurteilen von Ton durch Messen statt Hören, dazu Handwerk je Geräuschart und Godot-Audio. Nutzen, wenn etwas zu laut, schrill, eintönig oder verdeckt ist oder Musik auf das Spiel reagieren soll. Nicht für das Berechnen einzelner Geräusche (game-sfx).
---

# Game audio: the operating manual

## So gilt das bei uns

- Ablauf und Bericht: `.claude/agents/tonmeister.md`. Geräusche herstellen: Skill `game-sfx`. Keine Rückfragen: selbst entscheiden, festhalten, weiter. Melden als „gemessen, nicht angehört“, je Etappe eine Hörseite unter zwei Minuten.
- Töne sind Daten: `data/sounds.json` (Dateien, Lautstärke, Tonhöhe, Reichweite, Mindestabstand). Alles spielt über `scripts/world/sounds.gd` (`Sounds.at`, `Sounds.ui`), das auch die Busse anlegt und den Begrenzer auf Master setzt. Kein zweites Autoload daneben, keine `.tres` mit Ton-Inhalten.
- **Aufnehmen geht in 4.7.2 auch ohne Fenster:** `--headless` mit `AudioEffectRecord` auf Master, oder `xvfb-run` mit `--write-movie`. Nur beides zusammen stürzt ab.
- Unser Spiel ist 3D aus Ich-Sicht und Karte, kein Hades-artiges Draufsicht-Actionspiel. Die Pegel in §5 sind Startwerte, kein Gesetz; es gilt die Reihenfolge der Lautheit aus `tonmeister.md` und das Ziel im Fahrplan-Punkt.
- Kein SciPy im Container: `scripts/audio_check.py` rechnet mit NumPy und ffmpeg (`scripts/klang.py`).
- Abschnitt 7 (ein bezahlter Dienst) ist entfallen, die Nummern der übrigen sind geblieben.

| Lage | Datei lesen (`references/`) |
|---|---|
| Lautheit, Busse, Absenken, Stimmenzahl, Verdeckung | `01-mixing-loudness.md` |
| Aufbau je Geräuschart, Varianten, typische Fehler | `02-sound-design-craft.md` |
| Musik reagiert auf das Spiel, Stille, kurze Einwürfe | `03-music-systems.md` |
| Knöpfe, Menüs, Belohnungen, Sprech-Laute | `04-dialogue-babble-ui.md` |
| Messen, Mischung aufnehmen, Hörseite, Bericht | `05-judging-without-ears.md` |
| Töne selbst rechnen, fremde Musik schneiden | `06-synthesis.md` |
| Klassen und Vorgaben von Godot, Aufnahme | `07-godot4-audio.md` |
| Wie bekannte Spiele es gelöst haben | `08-case-studies.md` (Quellen: `sources.md`) |

Claude cannot listen. Sound is made and judged by **design rules, measurement and rendering the mix**.

1. Before making any sound, read §1 (laws) and write the sound's spec (§2).
2. Make it with the matching recipe (§3) and chapter 6 or the skill `game-sfx`.
3. Level it into the mix template (§5).
4. Judge it with §6 **in context**, not alone.
5. Run the checklists (§9) before handing anything over, and report honestly (§10).

## 1. The laws

1. **Every sound has a job.** Feedback on the player's input, awareness of threats, or satisfaction (Korb's three jobs for Hades). A sound with no job is quiet or cut.
2. **Hierarchy beats loudness.** If everything is loud, nothing is. Threats are never masked; the player's main verb is the loudest; everything else is mixed around them (Doom: nothing ducks the weapons).
3. **The loudest sound is the thing the player does most and cares most about.** If the blade does most of the damage, the blade's *contact* owns the top of the mix, not a gun used occasionally.
4. **Contact beats motion.** A hit is louder than its swing (4 to 8 dB at contact). A whiff must sound different from a hit.
5. **Weight is not sub-bass.** A 40 to 60 Hz sine is silent on laptops and phones and a boom on headphones. Weight = transient + 80 to 500 Hz body + a short sub.
6. **No beeps.** A pure tone is a test signal. UI, confirms and pings are noise-plus-pitched-body sounds, soft-attacked and in the music's key.
7. **The most frequent sounds matter most.** Footsteps, swings and basic hits play 20 to 100+ times a minute. They get the most variants, the shortest tails, the softest top end and the lowest levels relative to their importance.
8. **One designed sound per action.** Don't stack three unrelated sounds (tick + thud + ping) from different sources on one event; design one composite with coherent layers.
9. **Variation stays one sound.** Takes differ in detail (pitch +-3 to 6%, level +-1 dB), never in character or loudness.
10. **Tells end on the strike.** Every dangerous attack has a consistent, unique, rising wind-up 0.4 to 1.0 s long that lands on the hit frame, in a lane the player's sounds leave free.
11. **Silence is a sound.** Drop the drums when a fight ends (Hades); leave gaps; let the clear be heard as release. Constant density is fatigue.
12. **Music follows the game.** Combat music reacts to combat (stems on bars), cutscene music follows the picture's turns, and one theme ties the score together. A track that ignores the game, or a short clip looped, "makes no sense".
13. **Judge in context, at real rates, on small speakers.** A sound alone is not the sound the player hears.
14. **Numbers are evidence, not ears.** Never claim a sound is good; say which checks it passes and what no one has heard.

## 2. The sound spec (write this first)

```
event:        blade_contact_flesh
job:          confirm the player's blade hit (feedback + satisfaction)
plays:        ~25 a minute in combat (from a bot run)
priority:     2 (threats 1, player actions 2, enemies 3, pickups/UI 4, music 5, ambience 6)
lane:         transient 2-5 kHz, body 150 Hz-1.5 kHz, short sub on finishers only
length:       0.15-0.35 s, onset < 5 ms, tail fades by 0.35 s
level:        momentary max -18 LUFS at the bus (2 dB under the finisher)
variation:    3 transients x 3 bodies, pitch +-4%, level +-1 dB, no repeats
fuses with:   swing (4-8 dB under it at contact), enemy reaction (one composite)
```

## 3. Recipes by category (details in chapter 2)

**Melee impact (the player's hit)**
- Transient: steel snap, 1 to 5 ms attack, 2 to 5 kHz.
- Body: the material (flesh, armour, goo), 80 to 200 ms, 150 Hz to 1.5 kHz. Material changes only the body; the transient means "my hit" every time.
- Sub: short, only on heavy hits. Sweetener only on crits.
- 150 to 350 ms in all. Fire on the contact frame; never delay it for hit-stop.
- Combo steps share the family; the finisher is lower, longer and +3 dB.

**Swing / whoosh**
- Band-passed noise sweeping with the arc, peaking at the fastest point; 100 to 450 ms by weapon weight.
- **4 to 8 dB under the contact.** No impact baked in; no whistle unless it is the weapon's identity.

**Gunshot**
- Mechanism click slightly before, crack transient, report body, short sub, room tail.
- Casings and cocking 12 to 20 dB under the shot with wide pitch spread; drop them when shots come fast.

**Footsteps**
- 4 to 8 variants per surface, pitch +-3 to 5%, 150 Hz to 1 kHz, short, no clicky top.
- **15 to 25 dB under the hits**; silent during dashes and attacks. In top-down games, nearly subliminal.

**Damage taken (the player)**
- A timbre nothing else uses (crunch, electric crack, glass, grunt), 300 to 600 ms.
- Energy at 200 Hz to 3 kHz so small speakers carry it (not a sub boom).
- Ducks music and other SFX 3 to 6 dB for 200 to 400 ms; scaled by damage tier; a low-health state the player can switch off.

**Enemy hit / death**
- Short, quieter than the player's contact, coloured by enemy family, fused into the player's hit composite.
- Death = final contact + a shorter removal layer; many at once = one voice slightly louder.

**Enemy tells**
- Unique per enemy type, identical every time (Pavlovian).
- Rising pitch, filter or density over 0.4 to 1.0 s, ending exactly at the strike with a "lock" transient.
- Lane 1 to 4 kHz with a timbre unlike the player's; gentle distance falloff; immune to culling and ducking; on SFX, never inside music.
- Prominence scales with danger; big tells duck small enemy chatter (God of War).

**Pickups / rewards**
- Two or more bright rising notes in the music's key, on the frame, short and dry.
- Chains step up a scale and reset after a pause; bigger reward, more notes.

**UI**
- Rising = confirm, falling = back, dull = denied, near-silent = hover. 30 to 250 ms.
- A noise tick plus a pitched body (triangle, soft FM or pluck at 300 Hz to 1.5 kHz), soft attack, high-passed at 120 Hz, tamed at 2 to 5 kHz, in key.
- One family derived from one confirm sound; hover limited to one per 60 to 80 ms.
- Quieter than feels natural; judge it by the hundredth play.

**Ambience**
- A 30 s+ bed (or 2 to 3 loops of mismatched, prime-ish lengths) plus randomised one-shot details with minimum re-fire times.
- **No steady tone above 1 kHz.** 25 to 35 dB under the hits; fades in over 1 to 3 s; ducked in combat; long loops fade back after 15 to 30 s (LittleBigPlanet).

**Stingers**
- 1 to 4 s, in the current key, quantised to the next beat (small) or bar (big); music ducked or a layer dropped under them.
- Death and damage are not quantised: they happen now.

**Babble (Animal Crossing / Celeste style; chapter 4)**
- Source: voiced and formant-shaped (real vocal syllables, or a band-limited saw through 2 to 3 formant filters with a breath onset). Never a sine.
- Syllables 50 to 90 ms, 3 to 8 ms attacks, small pitch glides; one every 60 to 100 ms **by time** (never per letter at full rate); spaces and punctuation skipped.
- A base pitch per character, spread across the cast; +-1 to 2 semitones per syllable; no repeats; rise on "?"; a longer **ending syllable** when the line completes.
- Centroid 500 Hz to 2 kHz with some 2 to 4 kHz presence; music ducked 3 to 6 dB while a line types; an off switch.

**Music**: see §8 and chapter 3.

## 4. Variation and voices

- Pools with no-repeat random (`AudioStreamRandomizer` default). Frequent events 4 to 8 takes or layered combinatorics (3 x 3 x 3 = 27).
- Pitch: +-3 to 6% (0.5 to 1 semitone) for the player's signature sounds; +-6 to 12% for impacts, steps, debris; tonal UI 0 or musical steps.
- Level: +-1 to 2 dB (+-3 for background). Takes levelled to one momentary max within 1 dB first.
- Caps: repeated impacts 2 to 4 voices, retrigger window 30 to 60 ms; merge same-frame duplicates into one play +1 to +3 dB; enemy budget 6 to 8 voices; total 32 to 64; steal oldest/quietest with a 50 to 120 ms fade; the player's main verb and all tells always get a voice.

## 5. Mix template (PC/laptop/headphone indie action game)

Levels are short-term or momentary loudness **as heard** (after all bus gains), measured on a rendered mix. Console builds: shift everything 4 to 6 dB down to land at -24 integrated.

| layer | target | notes |
|---|---|---|
| whole mix, integrated (10+ min of play) | -18 to -20 LUFS | true peak <= -1 dBTP; LRA 10 to 18 LU; limiter active < 2% of the time |
| player's main contact hits | momentary max -14 to -18 | the top of the mix; never ducked |
| player's secondary weapon | -14 to -18 by peak, matched to its importance | |
| damage taken | as loud as the top hit, distinct timbre | ducks others briefly |
| enemy tells | 0 to 4 dB under the player's hits, but **unmasked** (§6.4) | never ducked or culled |
| enemy attacks, reactions, deaths | 6 to 10 dB under the player's hits | |
| swings, whooshes | 4 to 8 dB under their contact | |
| footsteps, casings, foley detail | 15 to 25 dB under the hits | |
| pickups, rewards | 6 to 10 dB under the hits | |
| UI clicks / hovers | short-term -26 to -30 / -32 to -36 | |
| babble | 3 to 6 dB under the music's foreground while a line types; music ducked | |
| combat music | 6 to 8 LU under the combat effects (~-24 to -28 short-term) | measured games: ~7 LU under |
| explore / hub music | 10 to 14 LU under where combat effects would be (~-28 to -34) | |
| ambience bed | 15 to 25 LU under the hits (~-32 to -40) | ducked in combat |

**Buses** (chapter 7 has the Godot layout): Master (HardLimiter -1) <- Music (ducking compressor keyed by a Duck bus; low-pass for pause/clear) / SFX (Player, Enemy, World sub-buses; Enemy compressor keyed by Player) / UI / Voice / Ambience (keyed by SFX) / Reverb send. Ducks: big hits and damage taken -2 to -4 dB on music and other SFX (5 to 10 ms attack, 150 to 300 ms release); dialogue and stingers -6 to -10 dB on music (20 to 50 ms attack, 400 to 800 ms release).

**Frequency lanes**: sub 30 to 80 Hz (one owner at a time); impact bodies 80 to 250 Hz (+ harmonics to 500); music bed 200 Hz to 2 kHz; player transients 1 to 6 kHz, very short; tells 1 to 4 kHz, distinct timbre; UI 500 Hz to 4 kHz; sparkle 6 to 12 kHz, quiet; ambience high-passed at ~150 Hz. High-pass everything that doesn't need lows at 80 to 120 Hz. Cut the masker's lows rather than boosting the masked sound.

**Space**: keep one-shots dry; give each room type one shared reverb send (short and dark indoors). Assets with different baked-in rooms never sound like one place.

## 6. Judging without ears (protocol; details in chapter 5)

**6.1 Measure every file** (`python3 .claude/skills/game-audio/scripts/audio_check.py files <files>`). Reject or fix if:

| check | fail when |
|---|---|
| true peak | > -1 dBTP |
| clicks | first or last sample > -48 dBFS |
| DC | mean > 0.5% of peak |
| onset | > 5 ms for an action sound (> 15 ms anything timed) |
| silent tail | > 100 ms |
| length | frequent hit > 0.4 s; UI > 0.25 s; tell outside 0.4 to 1.0 s |
| crest factor | < 12 dB on an impact (< 10 = squashed) |
| sub-only | > 70% of energy under 150 Hz on any gameplay-critical sound |
| fizz | > 30% of energy above 6 kHz |
| harsh | > 45% of energy at 2 to 6 kHz on a loud sound; centroid > 4 kHz on a sound heard 10+ times a minute |
| beep | > 50% of energy in narrow peaks with centroid > 400 Hz on a non-musical short sound; any steady tone > 1 kHz in a bed |
| sharpness | > 2 acum on a repeating sound |

**6.2 Measure every pool** (`audio_check.py pool`): loudness spread <= 1 dB; spectral similarity 0.6 to 0.97; enough takes for the play rate.

**6.3 Measure rates** from a bot run's play log: plays per minute per event (> 20 = frequent: strictest thresholds), repetition index (same take within 1% pitch in the last 2 s) < 5%, events per action <= 3, peak concurrent voices per category, inter-onset regularity.

**6.4 Render the mix** offline from the play log (or record in engine) and measure: integrated, LRA, true peak, the short-term timeline (valleys exist; no spike > 10 LU over the median), per-bus shares against §5, the **masking margin** of every tell, player hit and damage-taken (>= 6 dB above everything else in a defining band within its 50 to 150 ms window; tells >= 3 dB over the bed in their lane), limiter activity, and the same again through a **laptop curve** (high-pass ~180 Hz): every critical sound must still pass.

**6.5 Compare** against reference profiles per family (a measured gameplay capture, or typical values). A/B every change by the same measurements on the same render; keep the before files.

**6.6 Music checks**: tempo and downbeat; every edit on a bar line within 10 ms and at a phrase boundary (4/8/16 bars); keys of joined sections compatible; stingers and tonal UI in key (dissonance score); loop seams clean; short-term loudness changes where the picture changes.

**6.7 One listening page per stage**, under 2 minutes, only forced-choice questions; never wait for the answer ("1, 2 or 3?", "too loud / right / too quiet?", "does this read as a revolver?"). The owner's verdict overrides the numbers: update the thresholds.

## 8. Music system rules (chapter 3)

- Stems (vertical) for intensity within a state; sections (horizontal) for big changes; both on bar lines. Godot: `AudioStreamSynchronized` + `AudioStreamInteractive`, with `bpm`/`beat_count`/`bar_beats` set.
- Hades model: biome playlist of 3 to 4 pieces carried across rooms (not restarted per room); a section ladder (anticipation, full arrangement, boss rock version, ending tag); **drums on while enemies live, off on the bar after the last dies**; random stem subsets per room; full density only for bosses.
- Title: a composed theme with a real start, 60 to 120 s before it loops. Hub: the theme's calm arrangement. Death: cut or filter now, a short cue, silence.
- Cutscenes: cut the picture first, then score to its turns; edit music only at bar lines and phrase ends, in related keys, with a motivated transition; sparse sound effects synced to picture events; never a short clip looped; silence allowed.
- One theme shared by title, hub, combat and boss arrangements; disconnected tracks with no shared motif feel random.
- In a 10-minute session, aim for 15 to 25% of the time with no foreground music.

## 9. Checklists

**Before making a sound**: spec written (§2); play rate known; lane chosen and free; how it fuses with its neighbours decided; reference profile picked.

**Before integrating**: §6.1 and §6.2 pass; levelled into §5; caps, gaps and variation set; on the right bus; tells immune to culling; onset trimmed; plays on the hit frame.

**Before handing a mix over**:
- Bot run rendered and measured (§6.3, §6.4), including the laptop curve.
- No frequent sound brighter than 4 kHz centroid; no beeps; no sub-only critical sound; no steady whine.
- The player's main verb is the loudest family; contact > swing; tells unmasked; damage taken unmistakable.
- Music reacts to combat (stems or sections), has valleys, sits 6 to 8 LU under the effects; no loop shorter than 60 s on a cue the player hears repeatedly.
- Before/after table for every change; originals kept.
- A listening sheet of the 5 to 10 most important or most changed sounds, with forced-choice questions.

**When someone says "the sound is awful"**: run the triage in this order: (1) levels and hierarchy in the rendered mix (what's loudest, is contact > swing, footsteps too loud?); (2) the most frequent sounds' brightness, tonality and repetition; (3) sub-only weight vs their playback device; (4) sound salad (events per action); (5) mismatched spaces and sources (baked reverbs, different "worlds"); (6) music behaviour (does it react, does it loop, does it fit); (7) clicks, DC, latency. Unless the owner said otherwise, assume PC speakers and headphones, and check the laptop curve too.

## 10. Reporting

Report numbers, what was rendered and how, and **what no one has heard**. Never write "sounds great", "punchy" or "pleasant" from measurement. Name the sounds to listen to first. If a rule here couldn't be followed or produced something worse, say so.
