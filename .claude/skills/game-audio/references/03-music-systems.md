# Chapter 3: Music systems, stingers and silence

## 1. The two techniques

- **Vertical layering (stems)**: synchronised layers of one piece fade in and out by game state (add drums for combat, bass for danger, the lead for a boss). Good for intensity within a state; changes are smooth and can happen any time.
- **Horizontal re-sequencing**: the piece is cut into segments (2, 4 or 8 bars) and the game chooses the next segment, transitioning on beat or bar boundaries, possibly through a transition segment. Good for big state changes (explore to boss, boss phase 2, victory).
- Most good game scores use both: re-sequencing for structure, layering for intensity [src: IRPR, Berklee notes].

## 2. Hades, concretely [src: Gameplay.co "The Sound of Hades" with Darren Korb; Game Developer interview]

- Built in FMOD. Each biome has a small playlist of pieces (Tartarus 4, Asphodel 3, Elysium 3).
- A run-start piece has three stems: drums, bass, everything else.
- During combat all stems play (at least drums and bass). **When a chamber is cleared, the drums drop out**, leaving quieter stems or near-silence, so the clear is *heard* as release.
- Each section also randomly plays with guitar and bass, bass only, or neither, so stretches of near-silence happen naturally.
- Pieces advance through sections every few chambers (intro, then a folk section, then a rock section). A mini-boss or boss triggers the full section; a boss defeat triggers a composed **ending tag** so the music resolves on the victory.
- Section markers on every measure: every change lands on a bar.
- One template of parameter names shared by every piece, so gameplay drives any track the same way.
- Korb's aim: the music should feel like it is scoring your particular run.
- The music is built around a few recurring themes and the singer/character songs tie the score to the story.

## 3. A template for a Hades-like

| game state | music behaviour |
|---|---|
| title | the main theme, composed with a clear start (not a loop's middle), 60 to 120 s before looping |
| hub / home | the theme's calm arrangement; low, sparse; leaves room for dialogue |
| run start / first room | the biome piece's intro section, drums off |
| combat | full stems (drums + bass + lead), intensity layer up when many enemies or low health |
| room cleared | drop drums (and possibly bass) **on the next bar**, optional short clear stinger in key; keep the bed going |
| reward / pick screen | music continues low-passed or reduced; UI sounds in key; no new music start |
| shop / rest room | a separate calm cue, or the bed only |
| boss intro | silence or a sparse bed, a stinger on the reveal, full boss section on the downbeat |
| boss phase change | re-sequence to the next section on a bar; never restart |
| boss defeat | composed ending tag, then silence or the bed |
| death | stop or low-pass the music immediately (death isn't musical), a short dedicated cue, then silence |
| pause | low-pass at ~600 Hz to 1 kHz and -6 dB, or pause the music |

## 4. Godot implementation

- Stems: `AudioStreamSynchronized` (up to 32 streams), tween each layer's dB with `set_sync_stream_volume` over 1 to 4 s (or snap on a bar boundary for drum drops).
- Sections and transitions: `AudioStreamInteractive` with transitions "next bar" and `fade_beats` 1 to 4; filler clips for stingers; set `bpm`, `beat_count`, `bar_beats` on each source stream.
- A thin `MusicDirector` script exposes states (explore, combat, clear, boss, victory, death) and owns every music change; gameplay never starts tracks directly.

## 5. Stingers

- Short musical overlays for events (room clear, reward, level up, boss reveal, death) that also hide seams between sections [src].
- **In the key of the current music**, and quantised: to the next beat (small events) or next bar (big ones). If a stinger has a pickup, schedule it so its downbeat lands on the boundary.
- 1 to 4 s typical [inf]. Death and getting hit are not quantised: they happen now.
- Duck the music 3 to 6 dB under a stinger, or drop a layer.

## 6. Intro / cutscene / title music: what "makes sense" means

Music "makes no sense" to a player when it contradicts the picture or has no shape. Checks:
- **It has a composed beginning and end.** No loop's middle, no 6-second clip looped, no fade-in from nowhere unless the picture fades in too.
- **It follows the picture's emotional arc.** Calm, then threat, then reveal, then resolution; music changes **at** the picture's turns, on bar lines, and the cut points are chosen from the picture, then the music is written (or edited) to them. Editing music by script to arbitrary seconds produces mid-phrase cuts, which are what "makes no sense" sounds like.
- **Genre and instrumentation match what's on screen.** A cowboy guitar under a neon alien city must be a deliberate contrast that the picture explains; otherwise it reads as the wrong track.
- **Tempo and key changes are handled musically.** Join only at bar lines, related keys, with a transition (riser, tape stop, hit, silence) that the picture motivates. A jump from 96 to 148 BPM needs a hard cut on a picture cut, ideally after a beat of silence.
- **It states the game's theme** in a form that returns later (home, combat, boss). Intro music unrelated to the rest of the score is forgettable; a theme that comes back is the hook.
- **Sound effects in a cutscene are sparse and synced to picture events**, and never loop audibly. Leave space: music, a few hits, silence.
- **Silence is allowed.** A beat of silence before a reveal is often the strongest choice.

## 7. Silence and dynamics

- Hades drops drums between fights and randomly thins sections; Hyper Light Drifter is praised for deliberate seconds of silence; Doom 2016 cuts music to near-nothing between arenas so the next one hits harder [src: various].
- Dynamic range is the tool: if everything is loud nothing is. The quiet moments are what make combat loud.
- A rule of thumb: in a 10-minute session, at least 15 to 25% of the time should have no foreground music (just the bed, ambience, or silence) [inf].
- Music in combat sits 6 to 8 LU under the effects (measured games: combat music averages about 7 LU under weapon effects; exploration music about 12 LU under) [src: Skovde thesis, 9 AAA games].

## 8. Repetition

- A 3-minute combat track heard on every room of a 30-minute run repeats 10 times. Use playlists per biome (3 to 5 pieces), section variation, and stem randomisation, and never restart a piece on every room: let it continue across rooms (Hades carries the piece across chambers and only changes layers).
- Loops must be seamless (loop points on bar lines, matching tails) or they click and stutter.
