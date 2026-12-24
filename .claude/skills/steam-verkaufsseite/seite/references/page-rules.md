# Steam page rules and templates

Valve's rules for each part of the page, our practice where Valve says nothing, and the
templates the skill fills. Every rule names its source; dates and links are in
[sources.md](sources.md).

Contents:

1. Short description
2. About This Game
3. Screenshots
4. Trailer
5. Supported languages
6. System requirements
7. Timing
8. Why Valve rejects a page
9. AI-drafted text
10. Fix list template
11. Practice beyond Valve's rules

## Short description

Rules (Valve, Store Page Written Description):

- A brief synopsis at the very top of the page, next to the header capsule. Also used where
  space is short. Valve: "limited to a few hundred characters".
- Plain text. Line breaks and bullets do not render.
- No time-based text: not "Now Available", "Available on March 4th" or "Prepurchase now". Use
  announcements for time-based news.
- No prices: prices are managed elsewhere.
- No links in any description field, and no implied URLs, even in images or QR codes. Use the
  link fields on the Basic Info tab.
- English is the default and only fallback language, so the English fields cannot be blank.
- "It's often a good idea to mention the game genre."

Guide (community report): 300 characters, where the Steamworks editor stops.

Formula (our practice, after Valve, HTMAG 25 May 2020 and GameDiscoverCo 10 August 2020):

1. Genre: "A [genre] set in [place]." or "The [known thing] [genre]."
2. Hook: the one rule, limit or twist other games in the genre do not have.
3. Actions: 2 or 3 verbs in core loop order (build, trade, defend).
4. Cut: adjectives, lore, feature counts, dates, prices, links, exclamation marks.

Worked example: Balatro opens with a three-word label, "The poker roguelike", then one sentence
with "deckbuilder" and three actions (play, discover, trigger). 187 characters.

Weak vs strong (made-up game):

| Weak | Strong |
|---|---|
| Now available! Over 200 recipes, 40 customers, 12 shops. Wishlist now! | A cozy bakery management sim. Bake bread before sunrise, design your shop and manage the morning rush. Each loaf takes real minutes, so you choose which customers to keep. |

## About This Game

Rules (Valve, Store Page Written Description; Review Process):

- Detailed and coherent. Write less, make it easy to skim with bold key features or headers,
  avoid genre jargon, add GIFs or screenshots of key features.
- Each image under 5 MB; all images under 15 MB in total.
- No links to other websites, no graphics that mimic the Steam UI (a fake wishlist button), no
  advertising of other games. Valve's rule is wider than ads: no text, images, links or widgets
  that point to or reference other products on Steam. So do not name comparable games here.
- Valve: write for "the Newbie Audience" and avoid "walls of text".
- Only features and content available at launch.
- Text inside an image needs a new image per language. Valve suggests images without text.

Our rule of thumb: 150 words or more (Manalens grader). Balatro uses about 280 words, 6 looping
clips and three blocks.

Template:

```text
<1 or 2 plain sentences: what the game is and what the player does. Text comes before any image.>

[GIF 1: the core loop in 4 to 6 seconds, no text]

[b]<What the player does, as a header>[/b]
<2 to 3 sentences: the core loop, in the verbs from the short description.>

[GIF 2: the second system]

[b]<The second system>[/b]
<2 to 3 sentences.>

[b]<What is different>[/b]
<The hook, shown, not claimed. No "unique", "revolutionary" or "next-gen".>

[b]Features[/b]
<A short list of real, counted content and support: 3 biomes, 40 cards, 2 endings, controller
support. Only what the build has.>
```

Headers in plain words, no emoji (practice: many shoppers read emoji headers as generated text).

Use the Steamworks editor's own formatting (it accepts BBCode-style tags). Keep the list short;
bullets render here, unlike the short description.

## Screenshots

Rules (Valve, Store Graphical Assets; announcement of 3 November 2026):

- At least 5 screenshots (**unconfirmed**, check with Valve). No maximum stated.
- 1920x1080 minimum, 16:9.
- No file type or file size stated. PNG or JPG is the safe choice.
- At least 5 categorized as gameplay. Since 3 November 2026, menus, concept art and in-game
  cinematics are allowed if categorized correctly. Still no marketing copy or awards.
- Older doc text: show gameplay only; menu screens only if they are a unique part of the game.
- Not marked "suitable for all ages" by default. Mark at least 4 if the content allows, or Steam
  may not show them in some places, such as front page hovers.
- Localized versions: drop a version in another language on the screenshot's thumbnail, or end
  the file name with the language (foo_japanese.jpg).
- Valve: showing the in-game UI helps players understand how they interact with the game.

Order (our practice, from the Balatro hover read of 19 November 2026 and HTMAG 25 May 2020):
the store hover tooltip cycles the first 4 screenshots, not the trailer. Make them 4 different
things:

| Position | Job |
|---|---|
| 1 | Core action, HUD on |
| 2 | Second system |
| 3 | Reward or progress |
| 4 | Variety (many units, cards, biomes) |
| 5+ | Depth: shop, map, late game, menus if they matter |

## Trailer

Rules (Valve, Trailers):

- .mov, .wmv or .mp4; H.264 and AAC preferred; up to 1920x1080; 16:9 preferred; 30 or 60 fps;
  5,000+ Kbps; 44 or 48 kHz audio.
- Valve highly recommends a first trailer that is primarily gameplay with the HUD visible.
- The Discovery Queue may give you less than 10 seconds.
- Steam shows the first two trailers before the screenshots.
- Microtrailers: Steam makes 6-second loops from six 1-second clips of the first visible
  trailer. You cannot edit them.
- Upload early: first in, first out; a re-upload goes to the back; no release while converting.

Practice (Derek Lieu via Game Developer 19 April 2021; GameDiscoverCo 19 September 2022):

- No logos or slow pans before play. Viewers do not wait 15 to 30 seconds for gameplay.
- 90 to 180 seconds for a store trailer; shots of about 3 to 5 seconds.
- Many viewers scrub the progress bar, so every point of the timeline shows play.
- Do not stack old trailers on the page.

Practice (Marnix Wyns, Steam Store Page Checklist, 28 November 2026): 30 to 50 seconds; a cold
open with 4 or 5 different highlights in the first 15 seconds; no shot over about 6 seconds; a
5 to 8 second end card ("Wishlist now" or "Demo out now"); the same trailer on YouTube. The
length differs from the 90 to 180 seconds above; a shorter cut is safer in the first slot.

Check: list the first 10 seconds shot by shot. Fail if shot 1 is not play.

## Supported languages

Rules (Valve, Localization and Languages):

- Over 60% of Steam users use Steam in a language other than English.
- Language support for visibility comes from the game's languages, not the store page. A
  translated page helps the visitor read; a translated game helps Steam show it.
- List interface, full audio and subtitles per language only where the build has them. A
  language on the page that the build lacks is a "feature not in the build".

## System requirements

Rules (Valve, Review Process):

- Minimum requirements for every platform the game supports. Recommended are optional.
- Reviewers compare them with the build.
- Platforms on the page must match the platforms set in Steamworks.

Practice (Manalens guide, 24 November 2026): lines are OS, Processor, Memory, Graphics, Storage.
Start the OS line at Windows 10 (the Steam client supports Windows 10 and later since
1 January 2024). Write them from tests on real hardware.

Template:

```text
Minimum (Windows)
OS: Windows 10 64-bit
Processor: <tested CPU>
Memory: <n> GB RAM
Graphics: <tested GPU or "integrated graphics, OpenGL x.y">
Storage: <build size rounded up> available space
```

## Timing

| Step | Rule | Source |
|---|---|---|
| First game | Wait 21 days between paying the app fee and release | Valve, Onboarding |
| Page review | Mark ready at least 7 business days before it must be live; usually 3 to 5 business days | Valve, Review Process |
| Build review | Up to 12 business days (3 November 2026 backlog) | Valve announcement |
| Coming Soon | Public for at least 2 weeks before release | Valve, Coming Soon |
| Release date | Exact date 60+ days ahead for the Personal Calendar page, 3 weeks for the front page | Valve, Personal Calendar |
| Date lock | Changeable until 2 weeks before; a delay of more than 24 h inside the last 2 weeks drops the game off the calendar | Valve, Release Dates; Personal Calendar |
| Queue (claim) | About 47 days for a new Steamworks account and 15 days for a build review right now | HTMAG, 19 November 2026 |

Put the page up "as soon as presentable" (HTMAG, 19 November 2026): wishlists only collect while
the page is public, and Steam gives no special boost to a newly announced page.

## Why Valve rejects a page

Each mapped to Valve's rule (Review Process, Graphical Asset
Rules, Store Graphical Assets, Written Description, Library Assets):

| Problem | Valve rule |
|---|---|
| Page lists features or content not in the game at launch | Only features and content available at launch |
| Capsule has no readable name or logo | Capsules need a readable product title or logo |
| Base capsule shows a score, award, discount or call to action | Base capsules: game art, name and official subtitle only |
| Screenshot carries awards, marketing copy or a product description | Use the page's own spaces for copy and awards |
| Fewer than 5 screenshots | At least 5 screenshots |
| Description thin or hard to follow, or has outside links | Detailed and coherent; no links to other websites |
| Short description has time-based text | No time-based text |
| Images copy Steam buttons, or advertise other games | No graphics that mimic the Steam UI; no ads for other games |
| Library hero has text | The library hero cannot include text |
| Build does not start on a listed OS | Must start on all supported operating systems |
| A listed feature (controller support) is not in the build | All listed features implemented in the current build |
| In-game purchases skip the Steam Wallet | Use the Steam Wallet for in-game transactions |

Capsule and library rows belong to `kapseln/ablauf.md`; list them here only when Valve's note names
them.

## AI-drafted text

Rules (Valve, Content Survey; Store Page Written Description; Review Process):

- The Content Survey asks about AI used to create content "that ships with your game, and is
  consumed by players", and names artwork, sound, narrative and localization. Game Developer
  reported on 16 January 2026 that the rewritten form also counts AI content in marketing assets
  and on the store page, described in a text box.
- Valve says efficiency gains from AI tools in your workflow are not the focus of that section.
- Valve reviews AI content the same way as all other content. Under the Steam Distribution
  Agreement, the game must be consistent with its marketing materials, so an invented feature is
  the risk, not the tool.

Our reading: text that AI wrote and you published counts; a spelling check on text you wrote
does not. If unsure, describe it in one plain sentence in the survey.

What AI gets wrong (Manalens practice): features from the genre rather than the build, numbers
nobody counted ("hundreds of items"), generic adjectives, and names of other games.

Steps (Manalens practice):

1. Give the model only facts you can show: the fact table, the verbs, real counts, the pitch.
2. Ask for several short drafts. Pick one and rewrite it yourself.
3. Mark every claim and check it against the current build. Cut what you cannot show in a
   screenshot or the trailer.
4. Remove dates, prices, links and other game names.
5. Read it aloud as a player who has never played the genre.

Ownership: the U.S. Copyright Office concluded on 29 January 2025 that AI output is protected
only where a person determined enough of the expressive elements, and that prompts alone are not
enough. Text you rewrote line by line is safer to call yours than pasted output.

Translations: AI-drafted store translations count as localization in the Content Survey. Valve
suggests localization QA by a second company or by players who speak the language, and text
inside images must be translated and uploaded again.

Announcements: the last two announcements tied to the game show below the DLC section of the
store page (Valve, Events and Announcements Tools). An AI-drafted patch note there is page text
too: check each fix and date.

## Fix list template

```markdown
## Fix list
### Blocks review
- [ ] <what> in <where>. Fix: <one line>. Rule: <Valve page>.
### Costs wishlists
- [ ] <what>. Fix: <one line>.
### Polish
- [ ] <what>. Fix: <one line>.
```

## Practice beyond Valve's rules

From Marnix Wyns's Steam Store Page Checklist (read 28 November 2026), in our words. These are
one marketer's practice, not review rules, so they go under **Costs wishlists** or **Polish**.

| Part | Valve | Practice |
|---|---|---|
| Capsule | Readable name or logo; art, name, subtitle only | Custom or stylized logo, strong contrast with the art, logo inside the template safe area, a border; no AI art |
| Short description | A few hundred characters; mention the genre | Genre, end goal and player verbs; no lore names |
| Screenshots | At least 5 | 7 or more; main mechanic first; varied colour and scenes; no menus in the first few |
| Trailer | First trailer mainly gameplay | 30 to 50 s, cold open, end card, also on YouTube |
| About This Game | Skimmable; media size limits | Near 1,000 characters; text first; 2 to 4 clips about 800 px wide; features list; no emoji headers |
| Links | Website in the link fields, not the text | Discord, YouTube, website or press kit; follow your discussion board |
| Languages | Store and game localization are separate | English, German, Brazilian Portuguese, Latin American Spanish, Russian, Simplified Chinese, Japanese, Korean; tick the game's own languages too |
| Tags | At least 5; up to 20 count | 15 to 20 |
| Release date | Exact date for the Personal Calendar | Month or year until under 2 months out |
| Launch of the page | None | Developer homepage set up; announcement post and press release on the day the page goes public |
