extends RefCounted
## Probe-Übersetzung für Tests und Bilder (tools/schau/sprache.gd): Auf Englisch heißt „Kein Platz (%d von %d)“ damit „[Kéêíîn Pláâtz (%d vóôn %d)]“,
## rund 40 % länger als auf Deutsch. Was ohne Klammern dasteht, geht am Übersetzen vorbei. Fehlt die letzte Klammer, ist der Text abgeschnitten.

const TABLE: String = "res://assets/texte/en.po"
const KEPT: String = "\\{[^{}]*\\}|\\$\\d|%[-+0]*\\d*(?:\\.\\d+)?[sdfxc%]"  ## Platzhalter bleiben, wie sie sind
const DOUBLED: Dictionary[String, String] = {"a": "áâ", "e": "éê", "i": "íî", "o": "óô", "u": "úû", "y": "ýÿ", "ä": "åã", "ö": "õø", "ü": "ùû",
	"A": "ÁÂ", "E": "ÉÊ", "I": "ÍÎ", "O": "ÓÔ", "U": "ÚÛ", "Ä": "ÅÃ", "Ö": "ÕØ", "Ü": "ÙÛ", "ß": "ss"}  ## alles in unseren Schriften
const SAME: Array[String] = ["Deutsch", "English", "Sprache / Language"]  ## heißt in jeder Sprache so


static func of(text: String) -> String:
	var kept: RegEx = RegEx.create_from_string(KEPT)
	if RegEx.create_from_string("\\p{L}").search(kept.sub(text, "", true)) == null:
		return text
	var inner: String = text.strip_edges()
	var result: String = ""
	var at: int = 0
	for gap: RegExMatch in kept.search_all(inner) + [null]:
		for letter: String in inner.substr(at, (inner.length() if gap == null else gap.get_start()) - at):
			result += DOUBLED.get(letter, letter)
		if gap != null:
			result += gap.get_string()
			at = gap.get_end()
	return text.replace(inner, "[%s]" % result)


## Ab jetzt ist das die englische Tabelle, und das Spiel spricht Englisch.
static func start() -> void:
	var real: Translation = load(TABLE)
	var made := Translation.new()
	made.locale = "en"
	for key: String in real.get_message_list():
		var at: int = key.find("\u0004")  # davor steht der Zusatz (msgctxt)
		made.add_message(key.substr(at + 1), of(key.substr(at + 1)), key.left(maxi(at, 0)))
	TranslationServer.remove_translation(real)
	TranslationServer.add_translation(made)
	speak("en")


static func stop() -> void:
	TranslationServer.remove_translation(TranslationServer.get_translation_object("en"))
	TranslationServer.add_translation(load(TABLE))
	speak("de")


## Wie beim Umstellen in den Einstellungen, nur ohne es zu speichern.
static func speak(locale: String) -> void:
	TranslationServer.set_locale(locale)
	Controls._data = {}


## Was an diesem gezeigten Text nicht aus der Tabelle kommt; leer, wenn alles stimmt. Zahlen, auch römische, und Tasten mit einem Buchstaben
## dürfen dastehen.
static func leak(text: String) -> String:
	text = text.replacen(Program.title(), "")  # der Name des Spiels heißt in jeder Sprache so
	if text in SAME:
		return ""
	var bracket: RegEx = RegEx.create_from_string("\\[[^\\[\\]]*(\\]|$)")
	var plain: RegEx = RegEx.create_from_string("[aeiouäöüßAEIOUÄÖÜ]")
	var inside: String = RegEx.create_from_string("(?<!\\p{L})([A-Z]|[IVX]+)(?!\\p{L})").sub(text, "", true)
	var outside: String = inside
	while bracket.search(outside) != null:
		outside = bracket.sub(outside, "", true)
	return text if plain.search(inside) != null or RegEx.create_from_string("\\p{L}{2}").search(outside) != null else ""


## Dasselbe für alles, was an und unter diesem Fenster zu sehen ist, samt den Kästchen, die beim Zeigen aufgehen.
static func leaks(window: Node) -> Array[String]:
	var found: Array[String] = []
	for part: Control in window.find_children("*", "Control", true, false):
		if part.is_visible_in_tree() and not part is RichTextLabel:
			for text: String in [part.tooltip_text, part.text if part is Label or part is Button or part is KeyText else part.placeholder_text if part is LineEdit else ""]:
				if not leak(part.atr(text)).is_empty() and not found.has(part.atr(text)):
					found.append(part.atr(text))
	return found
