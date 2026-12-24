---
name: godot-uebersetzen
description: Das Spiel in weitere Sprachen bringen (Fahrplan 8.1 Englisch). Bei tr(), Übersetzungstabellen, Mehrzahl, Platzhaltern, Sprachwahl, fehlenden Schriftzeichen oder abgeschnittenem Text nach dem Übersetzen. Nicht für das Texten auf Deutsch und nicht für Fenster allgemein (spiel-barrierefrei).
---

# Localization in Godot 4

## So gilt das bei uns

- Heute gibt es im Spiel **noch keinen einzigen `tr()`-Aufruf** und keine Tabelle. Alle Texte stehen auf Deutsch in `data/*.json` (`name`, `description` …) und in `scripts/ui/`.
- Texte aus JSON kommen über Code auf den Schirm: Sie müssen dort durch `tr()`, wo sie gelesen oder gezeigt werden, **vor** `format()`. Erst übersetzen, dann Platzhalter füllen.
- **Godots Pseudo-Übersetzung zerstört unsere Platzhalter** wie `{places}` in `data/*.json` (sie schützt nur `%s` und `%d`). Wir brauchen eine eigene kleine Pseudo-Funktion, die alles in `{…}` überspringt, mit einem Test in `tests/`. Godots eingebaute nicht benutzen.
- Ob Schlüssel (`PLAY_BUTTON`) oder der deutsche Satz selbst nachgeschlagen wird, einmal entscheiden, unter „Entscheidungen“ im Fahrplan festhalten, dann überall gleich.
- Was unten „the test“ heißt, ist ein gdUnit4-Test in `tests/` (`tools/test.sh`, am Ende `tools/pruefen.sh`), den es noch nicht gibt. Bilder je Sprache mit `EXTRA="--language en" tools/schauen.sh <name> <treiber.gd>` (`GODOT_PATH=/opt/godot/godot`); Treiber suchen Knöpfe nach deutschem Text (`_click` in `tools/schau/helfer.gd`), das muss auf Englisch mit.
- Eine Übersetzung durch einen bezahlten Dienst gibt es nicht. Das Gegenlesen durch einen Menschen verlangt Punkt 8.1 im Fahrplan.

Every visible string goes through a key, every key has a translation in every shipped language, and the screens still
fit and draw when the language changes.

## 1. Keys and calls

- Labels and buttons translate their own `text` (`auto_translate_mode` inherits "always" from the root): put the key in
  the scene, `PLAY_BUTTON`, not "Play". Nodes showing player names or numbers set `auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED`.
- In code: `tr("KEY")`, `tr("Close", "door")` for a context, `tr_n("ONE_APPLE", "MANY_APPLES", n)` for plurals.
  `atr` follows the node's own auto-translate mode.
- Whole sentences with placeholders, never glued fragments: word order differs between languages.
  `tr("SCORE_FMT").format({"score": score})` with `{score}` in the table, as our JSON texts already do.
- Plurals with `tr_n`, never `A if n == 1 else B`: Polish has three forms for whole numbers, Arabic six, Japanese one.
- A key built at run time (`tr("LEVEL_%d" % i)`) cannot be checked: list the keys it can produce in a comment table, or
  look them up from data that names them.
- Text drawn with `draw_string` or put in a `RichTextLabel` by code is not auto-translated: pass it through `tr`.
- Variants of one line (player gender, age) are contexts of the same key, `tr("WELCOME", "female")`, not new keys. Add
  one only to lines where some language needs it (Destiny branched a line if even one language needed a female form);
  each language then fills it, repeating the text where it needs no difference. A context no table has returns the raw
  key, not the plain line (4.7.2).

## 2. Tables: CSV or gettext

| | CSV (`keys,en,fr,...`) | gettext (`.po` per language) |
|---|---|---|
| Who edits | You, a spreadsheet | Translators and their tools (Poedit, Weblate, Crowdin) |
| Context, plurals | `?context` and `?plural` columns, a `?pluralrule` row (Godot 4.6+); other forms on the next rows with an empty key | `msgctxt`, `msgid_plural`, `msgstr[n]` with a `Plural-Forms` header |
| Import | Makes `<name>.<locale>.translation` beside the CSV | Loaded as is |
| Notes for translators | Columns whose header starts with `_` | `#.` comments |

- CSV and PO files are UTF-8 (a BOM is skipped). Godot reads a UTF-16 table as no translation at all and a Big5 or
  Windows code-page one as U+FFFD boxes; the test must fail on both. Quote a CSV cell with a comma, newline or `"` and
  double the inner `"`. The delimiter is an import option (comma, semicolon or tab).
- Register every table in Project Settings > Localization > Translations
  (`internationalization/locale/translations`). Commit the `.csv.import`; the `.translation` files are made by the import.
- Godot skips a PO entry after any `#` comment containing the word "fuzzy", not only `#, fuzzy` flags.
- An empty cell or a missing entry falls back to `internationalization/locale/fallback` (default `en`), then shows the
  key itself. Players see `MENU_PLAY`, so the test must fail on both.
- The editor's POT generation has no command line in 4.7: the test reads the keys from `data/*.json` and the code itself.

## 3. The test: tables complete

It fails on duplicate keys (same key and context twice), untranslated entries (an empty cell, a fuzzy or empty PO entry, fewer
plural forms than the language needs), texts in `data/*.json` and keys in `tr`/`tr_n`/`atr` calls that no table has, entries whose
placeholders (`{…}`, `%s`, `%d`) differ from the source, text over its length limit, tables that are not UTF-8, and
characters no font has (`Font.has_char`, section 6).

**Length limits**, set before translation starts from the box each text must fit, live in CSV columns Godot's import skips
(any header starting with `_`):

| Column | Limit |
|---|---|
| `_max` | characters, for every language |
| `_max_<locale>` (`_max_ja`, `_max_pt_BR`) | characters for that language, instead of `_max`; `_max_pt` covers `pt_BR` too |
| `_lines` | lines (`\n` in a cell is a line break) |

Characters are what a reader counts; line breaks are not counted. PO files have no limits.

## 4. Pictures and sounds per language: translation remaps

- Project Settings > Localization > Remaps (`internationalization/locale/translation_remaps`): a source resource
  and one file per locale, each saved as `path:locale`. Code and scenes use the source path; Godot loads the current
  locale's file instead, and reloads it when the locale changes.
- Text painted into art (signs, posters) stays in one language unless remapped. Never let it carry what the player needs
  (a "this way" sign: use the HUD, a voice line or an icon), never make a symbol of an English initial (Destiny's "U" for
  the Underwatch: translated names start with other letters), and check what dirt or a decal over a few letters spells.
- A target that does not exist only warns at run time and plays the source; a target without `:locale` is never used.

## 5. The pictures: screens fit and draw

Take each window in each language, and once with our own pseudo text: accented, 40% longer and bracketed,
`[_Ĥéłłô_]`. Text with no brackets on screen was never translated (a hard-coded string); a missing `]` was cut off.

| Problem | Meaning | Fix |
|---|---|---|
| cut off | A clipped or trimmed label or button is narrower than its text, a wrapped label shows fewer lines, or rich text without a scroll bar is higher than its box | Let containers size it, wrap it, or give it room; German and Finnish run about 30% longer |
| off screen | Part of the text is outside the window | Anchor it inside a container |
| missing glyphs | None of the control's fonts has these characters | Add a fallback font (below) |

Missing glyphs are what a picture cannot show: the default font has system fallback on, so this machine draws CJK
and Arabic from its own fonts and a player's may not.

## 6. Fonts, scripts and punctuation

- Godot's default font (Open Sans SemiBold) covers Latin, Cyrillic, Greek and Hebrew; it has no Chinese, Japanese,
  Korean, Arabic or emoji.
- Ship the fonts: a project font with `fallbacks` (Noto Sans CJK, Noto Naskh Arabic; SIL Open Font License) in the theme
  (`gui/theme/custom` or `gui/theme/custom_font`). A `SystemFont` resolves on the player's machine, so it is no
  guarantee. Set `allow_system_fallback = false` on shipped fonts while testing so this machine looks like a player's.
- Thai, CJK, Khmer and other scripts break lines with dictionary data: export with
  `internationalization/locale/include_text_server_data = true` (about 4 MB).
- Chinese is two locales, translated apart and named by script: `zh_CN` and `zh_TW` (or `zh_Hans`, `zh_Hant`). Godot
  gives zh_HK the Traditional table and zh_SG the Simplified one. A converter is no translation (words differ between
  China, Taiwan and Hong Kong), and "Chinese" alone in a menu says nothing.
- CJK letters are denser: a size still readable in Latin can blur in Chinese, and one point size is not one height
  across scripts. Look at the smallest text in that language, not only at the pseudo pass. Keep one family per
  style down the fallback chain: a serif CJK fallback under a sans Latin font looks broken even to non-readers.
- Letter spacing (`FontVariation.spacing_glyph`) stays at 0 or above for running text, and text boxes in fixed art keep
  room above and below the letters for stacked accents. `Label.uppercase` widens text: pseudo-test with it on.

### Punctuation and spaces

The English table uses real marks (`’ “ ” – — … × −`, one ellipsis character, a non-breaking space inside
`Level 3` and `10 HP`, one space after punctuation, at most one `!`). The rules are
English ones: each language has its own quotation marks, dashes and spacing, so a translator sets those and nobody
converts them by rule. Keep the marks in the table, not concatenated in code, check that every font in the chain has them,
and keep translated strings in the same case as the source (`Label.uppercase` capitalises on display).

## 7. Right-to-left

- `TranslationServer.set_locale("ar")` mirrors Control layouts that inherit their direction: containers reverse,
  anchors and left/right alignment swap. Sprites and the game world do not mirror.
- Test it without a translation: `get_tree().root.set_layout_direction(Window.LAYOUT_DIRECTION_RTL)`. The project setting
  `force_right_to_left_layout_direction` does not apply when run from the editor binary.
- Arrows, progress bars and "next" icons that mean a direction need a mirrored variant; numbers and clocks do not flip.
- Arabic letters join only with the Advanced text server (the default; `internationalization/rendering/text_driver`).

## 8. Language selection

- Start in the system language when it is shipped (`TranslationServer.set_locale(OS.get_locale_language())`), let the
  player change it in settings, and save that choice with the settings (the `ConfigFile` of `scripts/world/sounds.gd`), not in the save game.
- Each language's name in its own language in the menu: `TranslationServer.get_locale_name` gives English names.
- `--language fr` on the command line starts the game in that locale.

## 9. Godot's pseudolocalization (not for us)

`TranslationServer.pseudolocalization_enabled = true` protects `%s`/`%d` but accents `{name}`, so a string formatted with
named placeholders shows `{šćôŕé}` instead of its value. Plural (`tr_n`) strings are not pseudolocalized. Use our own function
(top of this file).

## 10. Prove it

- [ ] the test passes: no duplicate, untranslated, unknown or too long keys, same placeholders, no missing glyphs
- [ ] every text in a fixed box has `_max` (and `_lines`) in its row
- [ ] our own pseudo function leaves `{…}` alone (test), and its pictures show every visible string bracketed, none cut off
- [ ] pictures of every window in every language: no word of the other language, nothing cut off
- [ ] a test sets each shipped locale and checks `TranslationServer.translate` returns no raw key for the menu's keys
- [ ] the settings menu changes the language at run time and the choice survives a restart
