# Chapter 8: What the reference games did

Paraphrased from talks, interviews and write-ups. **[V]** read in the cited source; **[2nd]** secondary or fan write-up; **[M]** memory, unverified. URLs in `sources.md`.

## Hades, Bastion, Transistor (Supergiant; Darren Korb)

- **Hades music** [V]: about 30 tracks, 2.5 hours. Each biome has a playlist (Tartarus 4, Asphodel 3, Elysium 3); about halfway through a biome the next piece starts.
  - Each piece climbs a **section ladder**: an "anticipation" opening (pads, pulsing bass, light percussion); after a few chambers a full folk arrangement with heavier percussion; at a mini-boss or boss a hard-rock version with every stem on; when that fight is cleared, a composed ending tag.
  - Changes land on bar lines: a marker on each measure checks a "section" parameter (FMOD).
  - **Drums come in when enemies appear and drop out when the last one dies.** At each new chamber guitar and bass are randomly chosen: both, bass only, or neither. So a room can be nearly silent, bass-only or full.
  - Pieces have 5 to 8 stems (the run's opening piece only 3: drums, bass, everything else). Korb writes whole songs then cuts them into sections and stems; players never hear a piece start to finish, and each run feels scored.
  - Sung pieces are rare and placed by hand with the writer, outside combat (Orpheus and Eurydice's two versions of one song, minor and major).
- **Hades SFX** [V]: three jobs: feedback and awareness, satisfaction (the sword hitting a skeleton), immersion. Mostly library material layered and processed; custom only where needed. The mix is tuned by playing so effects never mask dialogue or the most important thing at that moment. [2nd] Patch notes added feedback-only sounds: different boon-pick sounds per god, a distinct low-ammo firing sound, a Death Defiance activation sound.
- **Bastion** [V]: music came first and set the tone; the narrator's ~3,000 reactive lines were recorded in a closet; many effects were Korb's processed voice.
- **Lesson for a Hades-like**: biome playlists, a bar-quantised section ladder, drums gated by "enemies alive", random stem subsets per room, an ending tag on boss kills, voice only at chosen moments.

## Doom (2016) and Doom Eternal (id Software; Mick Gordon, Chris Hite, Chad Mossholder)

- [V] **The weapons are the main character.** Nothing ducks them, not even VO; everything else is mixed around them. That is where the power fantasy comes from.
- [V] Weapon construction: real firearm recordings blended with energy and mechanical layers; the Gauss Cannon uses a two-stage impulse (a short hit, a cut to silence, then the main shot: "suck then blast"); heavy distortion as a design tool. The armour pickup is several chunky, distorted metal hits layered.
- [V] Gore from raw meat, macaroni salad, cabbage, celery, wet cloth, pistachio shells.
- [V] Bosses that make noise constantly are mixed 2D, distorted, with the top end pushed so they cut through.
- [V] Music and sound design planned together from the start. Eternal's music has four categories (high combat, medium combat, incidental combat, exploration) placed by level designers.
- [V] Gordon prefers short syncopated bursts to sustained tones in combat music: sustained tones vanish into the mix, short hits stay clear and leave gaps for gunfire.
- Caution: the Eternal OST album was criticised for heavy compression (Gordon said he didn't mix it): wall-to-wall loudness kills impact.

## Overwatch ("The Elusive Goal: Play by Sound", GDC 2016; Scott Lawlor, Tomas Neumann)

- [V] Five goals: a clear mix, pinpoint accuracy, gameplay information, informative hero VO, and Pavlovian response (consistent sounds learnt by repetition).
- [V] Standard HDR audio was tried and dropped for an **importance system** that favours what matters to *this* player now. Threat is judged from how large *you* are on *their* screen, whether they're aiming at or shooting you, distance, and occlusion. A distant enemy aiming at you outranks a near one ignoring you.
- [V] Path distance, not straight-line distance, sets volume (an enemy overhead sounded close but wasn't reachable).
- [2nd] Each sound gets a score of 0 to 120, sorted into High / Medium / Low / Cull buckets; the bucket drives makeup gain and filtering per category. Enemy footsteps louder than friendly ones; enemy ultimates louder than allied ones.
- **Lesson**: rank enemies by threat (winding up an attack on you, line of fire, distance); full mix for the top one or two, the rest pulled down and low-passed, culled below a threshold.

## God of War (2018) (Santa Monica; Mike Niederquell and team)

- [V] **Big threats duck small ones**: when a Troll winds up, sidechain ducking pushes down what is already playing; small enemies and low-damage attacks are pulled back when something bigger happens. Dialogue kept clear by sidechain while incoming attacks stay audible.
- [V] The axe recall: looping random containers whose rate and pitch follow distance; long sweeteners start partway through so their peak lands exactly on the catch. The catch itself is a few loud layers.
- [V] Upgrades are audible: layers blend in as the axe is upgraded.
- [V] Emitter count scales with enemy size; Troll slams get an LFE boost.
- [V] Telegraphs must cut through: some enemies got purer, simpler vocals to cut through dense ones; spawn sounds reworked because testers couldn't hear enemies appear; unusual sources (dolphin, whale, owl) stand out in a busy mix.

## Hyper Light Drifter (Disasterpeace music; Akash Thakkar sound)

- [V] Weapon sounds up to 20 layers, high-end and low-end detail shaped separately and bounced together. Own sources (a 1950s wire recorder, a stethoscope mic), stylised but still readable (a shotgun still reads as a shotgun).
- [V] A boss scream: a pig squeal through the wire recorder, stretched, reverbed, bitcrushed.
- [V] A 50-second loop heard thousands of times at shows became grating. Swelling melodic music is reserved for bosses and vistas; the rest is subtle. The item fanfare blurs music and effect. Reviewers single out its seconds of silence.

## Celeste (Lena Raine music; Power Up Audio sound)

- [V] Dialogue voices from synth tones shaped by modelled formants; emotion from pitch height, movement and speed (chapter 4 has the system). The full FMOD project is public.
- [V] Raine's "Anxiety" cue made the designer rework the scene to match it: music and scene shaped together.

## Hollow Knight (Christopher Larkin)

- [V] Hand-made Foley: shirt for jumps, paper for insect wings, a leather couch for creaks; whooshes are an impact plus a voice-shaped "bubbly" tail. Silksong: unique sounds per enemy and attack type, tied to the musical themes.

## Dead Cells (Yoann Laulan)

- [V] A small synth palette in Ableton; later DLC added guitar, piano, choir. No verified details on its combat audio handling.

## Fatigue and repetition (across sources)

- [V] The everyday sounds (footsteps, swings, common hits) shape the experience more than showpieces. Keep a **nuisance log** in playtests: sounds that are frequent, stick out, or have one odd take; fix anything that crosses a threshold.
- [V] Some sounds stay identical on purpose (Mario's coin) to become Pavlovian cues.
- [V] Recombine layers rather than author more files: handle x swing x sweetener x tail with 5 variants each is 125 to 625 combinations.
- [V] One odd take (different mic or room) breaks the pattern and gets noticed.
- [V] Keep UI and ambience in the music's key; notch or pitch-shift clashes. (An informal test found players hearing out-of-tune audio quit a minute or two earlier; small sample.)
- [V] Variation is harder to notice in play than in isolated listening, but still lowers perceived repetition (York thesis, 2025).
- Synthesis: full density should be rare. Hades gates stems, Doom leaves rhythmic gaps, God of War and Overwatch duck and cull by threat, HLD reserves big music for big moments.
