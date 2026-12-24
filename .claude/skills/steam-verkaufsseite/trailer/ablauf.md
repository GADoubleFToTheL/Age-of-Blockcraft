# Trailer plan

Plan a game trailer that shows play from the first second, says the genre in five, leads with
what only this game has, and ends on the name and "Wishlist on Steam". The agent reads the repo
for the game's features, finds the hook, writes a beat sheet and a shot list someone can capture
from, reviews the plan or a finished cut, and checks the exported file. Output:
`launch/trailer/<name>.md`.

A trailer is not a feature list, a random montage or the opening cutscene. Its job is to show
what makes the game different, clearly enough that a viewer can repeat it to a friend.

The first trailer on a Steam page matters most. It autoplays at the top of the page, the first
two trailers play before any screenshot, and Steam cuts its 6-second microtrailer from six
1-second clips taken across the first trailer. Valve warns that a Discovery Queue viewer may give
it under 10 seconds, often muted.

## Inputs

Look in the repo first. Decide what is missing yourself and note it.

1. **The game in one line, its genre and its hook:** README, design docs, store text, the press
   kit. If no line says what is different about this game, write it in step 2.
2. **Features that are in the build:** design docs, feature lists, level and enemy folders, the
   changelog or git log. Only what a player can see today goes in the shot list.
3. **Trailer type and date:** announce, gameplay (page), release date, launch, or a social cut.
   The beat it serves (`announce`, `launch`, ...) and the release date or window.
4. **Music:** the game's soundtrack and who holds its rights, or a library track and its license.
   Whether the composer can make a trailer edit.
5. **Capture setup:** engine, debug or cheat commands, a free camera, a HUD toggle, save files.
6. **Do-not-show list:** spoilers, placeholder art, features that may be cut. Check
   `marketing/rules.md` if it exists.
7. **Who edits, and an existing cut:** the team's editing skill sets the structure in step 3. If
   there is already a cut or an old trailer, go to step 9 first.

## Workflow

1. **Pick the type and length.** Output: one line at the top of the file. Defaults:

   | Type | Length | Goal | Ends with |
   |---|---|---|---|
   | Gameplay (Steam page, first slot) | 60 to 120 s | Show the game to a visitor who chose to look | Wishlist on Steam |
   | Announce | 45 to 90 s | "This exists, it is your genre" | Wishlist on Steam, window |
   | Release date | 45 to 75 s | Give wishlisters a date | Exact date, Wishlist on Steam |
   | Launch | 60 to 90 s | "Out now, buy it" | Available now on Steam |
   | Social cut | 15 or 30 s | Stop the scroll | Name, Wishlist on Steam |

   Valve sets no length. Derek Lieu suggests 90 to 180 s for a store page trailer; shorter is fine
   with less content, and a short trailer with no repeats never looks small. The first trailer on
   the page should be the gameplay one. An announce trailer usually gets the most views and stays
   in press articles for years, so it gets the most care. A release date trailer can be one short
   scene and the date. Check there is enough finished game to fill the length without repeats; if
   not, plan a shorter trailer.

2. **Find the hook and write the message.** Output: a hook line, a one-line message, and the
   share line (what a viewer would tell a friend). Use the questions in
   [references/trailer-craft.md](references/trailer-craft.md). Rules:
   - A hook is new or surprising, and this game's audience wants it (Ryan Clark). Level counts,
     upgrades and boss lists are not hooks.
   - Say what the player is trying to do and how it feels, not the genre label or a feature list.
     No "X meets Y".
   - The hook must be true in the build. A trailer cannot invent one. If the repo shows none, say
     so in the report.
   - Use the same line in the store text and press kit (`seite/ablauf.md`).

3. **List the features and pick a structure.** Output: a feature list from the repo, each with
   where it shows on screen, ranked by how well it shows the hook and then by what a genre fan
   would stop for; and one line naming the structure. Drop anything not in the current build.
   Also list the areas, enemies, tools and verbs available, so the cut can show something new in
   every shot. Structures, easiest first (details in the craft reference):
   - **Simple montage:** loop, variety, end card. For the Steam page only.
   - **Tell, Show, Repeat:** genre-setting gameplay, then a card and the footage that proves it,
     two to four times, then a montage. Best for a first-time editor.
   - **Rising intensity:** cold open, a slower introduction that explains the game, escalation
     with shorter shots, a climax that stops on an open question, end slate, optional short
     "button" after it. For announce and launch trailers.

4. **Write the beat sheet** from [references/beat-sheets.md](references/beat-sheets.md).
   Output: a beat table. Rules:
   - Gameplay in the first second. No studio, engine or publisher logo, no laurels, no slow pan
     before it. Viewers will not wait 15 to 30 s for play (Simon Carless).
   - Genre clear by about 5 s: camera view, HUD and the core verb on screen. Valve recommends the
     first trailer be "primarily gameplay" with the HUD visible.
   - The hook before anything the genre shares, inside the first 10 to 15 s.
   - Teach the game: a viewer who cannot tell what they would do will not wishlist. Show cause
     then effect in order. Use cards or a voice only for what pictures cannot carry.
   - After the cold open, slow down once so the viewer can take the game in, then build. The
     ending is the highest point, and it leaves a question open.
   - Play at every point of the timeline. Many viewers skip ahead, and the microtrailer is cut
     from points all through it.
   - Works muted: short on-screen words (about 3 words a caption), results visible in frame.
   - Shots of about 3 to 5 s; nothing shown more than three times (Lieu). Faster for launch and
     social cuts. One idea per shot, and no two shots with the same place, enemy and action.
   - Title cards: none on what the footage already shows, no content counts, no bare genre or
     verb lists. Each card should fit only this game. Try the plan with all cards removed first.
     Put cards between shots, not over busy play.
   - End card for the last 3 to 5 s: logo, "Wishlist on Steam" (or "Available now on Steam"),
     date or window, platforms. One call to action only. Nothing after it on the Steam page
     trailer; a short button is fine on YouTube and showcase cuts.
   - Story trailer: write every line and card in order as plain text first. It must read as one
     small story.

5. **Write the shot list.** Output: a table with, per shot, the beat, the feature, the exact
   setup to capture it (level, save, debug command, camera), length, HUD on or off, caption, and
   a capture box. Plan about five times more footage than the cut needs. Note where the
   subject sits in the frame (left, center, right) so neighboring shots can keep the viewer's
   eye in one place across the cut.

6. **Plan the music and sound.** Output: a music section. The game's own soundtrack is simplest,
   but looping game music has no build or ending: re-cut
   the track so it starts, builds and ends higher than it began. Map the track's sections to the
   beats. For any
   track, get a written license that names Steam, YouTube, social posts and paid ads, because the
   same trailer ends up in all four. YouTube Audio Library tracks are Content ID safe, but
   Creative Commons ones need credit in the description, and YouTube takes no responsibility for
   "royalty-free" music from other places. Cut on the beat, and land key actions on the beat. Keep
   chosen game sound effects in the mix: they carry how the game feels, and music alone sounds
   flat.

7. **Write the capture notes.** Output: a capture checklist:
   - Capture for the beats, not from hours of normal play. Rehearse each shot and take it many
     times. Play cleanly: no damage and no deaths unless the shot is about them.
   - Game music off, sound effects on, so the edit can use the game's own sound.
   - A clean frame: no button prompts, tutorial popups, unwanted subtitles or stray cursor. For a
     busy screen, crop or zoom to the one thing the shot is about.
   - 1920 x 1080 or more, 60 fps (Steam accepts 30 or 60), steady frame rate. Record at the
     final frame rate.
   - **Our capture:** Godot's movie writer (`--write-movie`) with `xvfb-run`. It takes the window size from the
     project settings and **ignores `--resolution`**, so set 1920 x 1080 there in a working copy, never in the project itself.
     It records sound too; do not combine it with `--headless`.
   - A capture build with no debug text, FPS counters, version watermarks, dev names or
     placeholder art. Hide the OS cursor unless the game uses it.
   - A clean HUD option: capture key shots twice, HUD on (for the loop shots of the gameplay
     trailer) and HUD off (for calm and climax shots, the press kit and capsule art).
   - Debug helpers for the shoot: god mode, spawn commands, free camera, time of day, slow motion.
   - Capture 60 to 90 s of raw gameplay with no music or text for the press kit.

8. **Write the export and delivery plan.** Output: an export table and a send list. Specs in
   [references/export-specs.md](references/export-specs.md): Steam wants .mp4, .mov or .wmv,
   H.264 and AAC preferred, up to 1920 x 1080, 30 or 60 fps, 5,000 Kbps or more, 44.1 or 48 kHz
   audio. YouTube recommends MP4, H.264, AAC-LC 48 kHz, 8 Mbps (30 fps) or 12 Mbps (60 fps) at
   1080p. Send list:
   - **Steam page:** the owner uploads it days early (Valve converts trailers first in,
     first out, and the game cannot release while one converts), drag it to the first slot, set
     the category, and pick a thumbnail frame with no text. Remove trailers that no longer show
     the game.
   - **YouTube:** the owner's channel, if there is one, with the Steam link first in the description.
   - **Press kit:** a direct 1080p MP4 download plus the raw gameplay.
   - **Trailer channels, showcases and aggregators:** list the ones that cover the genre and their
     submission rules, for the owner to send it. A clear, polished cut matters: aggregators skip games that are hard to
     understand from the trailer.
   - **Social:** 30 and 15 s cuts (16:9).
   - **Next Fest:** a public trailer must be on the base game page; Valve pulls trailers for the
     official fest trailer, and you can opt out by a set date.

9. **Review, then run the checks.** Output: review and check results in the file.
   - On the plan: every shot names a feature from step 3, the first beat starts at 0 s with
     gameplay, the hook is in by 15 s, and the last beat is the end card.
   - On the plan or a finished cut: go through the 11-point review checklist in
     [references/trailer-craft.md](references/trailer-craft.md), easiest fixes first: unknown
     logos, slow intro, repeats, no game audio, eye trace, flat music, unfocused capture,
     overloaded frames, generic cards, scattered story, hook not first. To review a video file,
     pull frames with ffmpeg (one every 2 s) and read them; say plainly that sound was measured, not heard,
     and motion was not judged.
   - Suggest that the owner shows the cut to someone who has not played, with no explanation, and asks
     "what do you do in this game?" and "how would you tell a friend about it?". Also check
     that single frames read at small size.
   - Before export, the quality check in the same reference: spelling, title-safe text, capture
     overlays, wrong button prompts, mixed frame rates, flash frames, audio sync, the end slate
     held to the last frame.
   - On the export:

     ```bash
     python3 .claude/skills/steam-verkaufsseite/trailer/scripts/check_trailer.py launch/trailer/announce.mp4
     python3 .claude/skills/steam-verkaufsseite/trailer/scripts/check_trailer.py cut30.mp4 --profile social --max-seconds 30
     python3 .claude/skills/steam-verkaufsseite/trailer/scripts/check_trailer.py announce_yt.mp4 --profile youtube
     ```

     It fails on a wrong container, frame rate, bit rate, aspect ratio, sample rate, black frames
     at the start, or a social cut over its length, and warns on codec, resolution, silence at
     the start, black gaps, and loudness away from -14 LUFS or a true peak over -1 dBTP. Exit 0
     means it passes; `--strict` turns warnings into failures.

10. **Hand off.** Draft only. Never upload or submit. The upload goes under "Nur du kannst das".

## Output

`launch/trailer/<name>.md`, for example `launch/trailer/announce.md`:

```markdown
# Announce trailer: <game>

- Type: announce. Length: 75 s. Beat: announce. Date: 2027-03-10 (with the Coming Soon page).

## Hook and message
Hook, one-line message, share line. Structure: rising intensity.

## Beat sheet
| Time | Beat | On screen | Text | Music |
|---|---|---|---|---|
| 0-5 s | Cold open | Boss splits into 8 slimes | none | drop |
| 5-15 s | Premise | Farm at dawn, player plants | You farm by day. | verse |
| ... | | | | |
| 71-75 s | End card | Logo on key art | Wishlist on Steam. 2027. | final hit |

## Shot list
| # | Beat | Feature | Setup | Length | HUD | Caption | Captured |
|---|---|---|---|---|---|---|---|

## Music
Track, composer, license (Steam, YouTube, social, ads: yes/no), credit line.

## Capture checklist
## Export and send list
## Review and checks
```

## Measure

Steam does not report trailer views. Measure what visitors do: the page wishlist rate (wishlist
adds divided by store page visits) for about 14 days before and 14 days after a new first
trailer, leaving out days with a sale, a festival or a big creator video. Change only the trailer
in that window.

## Gotchas

- **No hook:** a trailer that could be any game in the genre is the hardest mistake to fix and
  the most costly. Lead with what is new, then show the familiar.
- **Feature list cards:** "50 levels" and "Run, jump, climb" could be any game. Cut them or
  write cards that fit only this one.
- **Music only:** muting the game's sound effects makes play feel weightless.
- **Looping music:** a trailer cut to a loop ends at the energy it started with.
- **Repeats:** the same room and enemy twice makes the game look small. Shorten the trailer.
- **Read and watch at once:** dialogue boxes, popups and cards over fast play. Split them.
- **Following the pattern too closely:** the structures are a start. A one-shot trailer or a
  joke can beat the standard arc if it still shows the hook and how the game plays.
- **Logo first:** a studio or engine logo before play costs viewers and can land in the
  microtrailer. Put logos on the end card or leave them out.
- **Cinematic first trailer:** a story or CG trailer in slot one hides the game. Put it second.
- **Trailer stack:** old trailers pile up on the page. Keep one or two that show today's game.
- **Upload on launch day:** processing is a queue, and the game cannot release while a trailer
  converts. Upload days early. Re-uploading puts it at the back of the queue.
- **Odd sample rate or resolution:** the most common reason a Steam upload fails. Export 48 kHz
  and 1920 x 1080.
- **Debug text in the footage:** FPS counters and version stamps show up in press coverage for
  years. Check every shot at full screen.
- **Music claims:** an unlicensed or "royalty-free" track from a random channel can get the
  YouTube upload claimed. Get the license in writing before the edit.
- **Promising cut features:** every shot must be in the build players will get.
- **Quotes and laurels in the trailer:** allowed in a trailer (Valve's no-quotes rule covers
  capsules), but they belong at the end, never before gameplay.

## Version notes

- Steam file specs, microtrailer, slot order, thumbnails and processing: Steamworks Trailers
  documentation, as read by Manalens on 18 and 24 November 2026.
- YouTube 1080p bit rates (8 and 12 Mbps) and 48 kHz AAC-LC: YouTube Help, recommended upload
  encoding settings, as of November 2026.
- Next Fest trailer pull dates: June 2027 fest, Valve pulls trailers 3 May 2027, opt-out by
  3 June 2027 (Steamworks June 2027 page, read 3 December 2026). The February 2027 fest was
  cancelled by Valve (Steamworks page read 3 December 2026). Check the current fest page.
- The -14 LUFS loudness target is our practice, not a Valve or YouTube rule.
- Lengths and shot timing are trailer editors' advice (Derek Lieu 2021, GameDiscoverCo 2022), not
  platform rules. See [references/sources.md](references/sources.md).
- Hook, message, structure, title card, capture and review advice: Derek Lieu's "Start here"
  guide and "10 common indie game trailer mistakes" (2020), the Trebella and Lieu GDC messaging
  talk, Ryan Clark on hooks, and Game Maker's Toolkit, read 10 December 2026. Editors' advice,
  not platform rules. Valve's HUD-visible guidance applies to the first Steam trailer; editors'
  advice to hide the HUD applies to shots where it clutters.

Last verified 2026-12-10.
