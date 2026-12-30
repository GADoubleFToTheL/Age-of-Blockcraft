#!/usr/bin/env python3
"""texte.py: alle Texte des Spiels und ihre englische Fassung (assets/texte/en.po). Der deutsche Satz ist der Schlüssel. Ohne Godot, etwa zwei Sekunden.
  python3 tools/texte.py                      en.po auffrischen: neue Texte dazu, verschwundene heraus, Übersetzungen bleiben
  python3 tools/texte.py --pruefen [datei]    Fehler nennen, Rückgabe 1 (ohne Datei: en.po)
  python3 tools/texte.py --fertig             dasselbe, und es darf nichts mehr fehlen
  python3 tools/texte.py --liste              lesbare Liste Deutsch und Englisch, zum Gegenlesen
  python3 tools/texte.py --mehrfach           Texte, die an mehreren Stellen vorkommen: Heißen sie überall dasselbe?
  python3 tools/texte.py --json               alles mit Fundstelle, Art, Platzhaltern und größter Länge
  python3 tools/texte.py --teile <ordner>     vier Dateien für vier Übersetzer (teil_1.po bis teil_4.po)
  python3 tools/texte.py --einsetzen <datei …>   deren Übersetzungen in en.po übernehmen
Was zusammengesetzt wird, muss im Code durch GameData.say, vor dem Einsetzen. Kleingeschriebene einzelne Wörter auch: Sonst sehen sie aus wie eine Kennung."""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = os.path.join(ROOT, "assets/texte/en.po")
HEAD = 'msgid ""\nmsgstr ""\n"Language: en\\n"\n"Content-Type: text/plain; charset=UTF-8\\n"\n"Content-Transfer-Encoding: 8bit\\n"\n'
PARTS = ["Fenster und Meldungen", "Klassen und Fähigkeiten", "Forschung, Häuser, Leute, Ziele, Einführung", "Gegenstände, Blöcke, Rezepte, Tasten"]
PART_OF = [  # der erste Treffer zählt, alles andere gehört zu Teil 1
	(2, r"data/classes|player/(abilities|hero)\.gd"),
	(3, r"data/(techs|ages|buildings|units|milestones|guide|ai|world)|scripts/(research|buildings)/|(research_tree|train_window|goals_window|age_banner)\.gd"),
	(4, r"data/(items|blocks|recipes|enchantments|controls)|scripts/magic/|(controls|crafting|item_slot|inventory_window|enchant_window|convert_window|stock_window|block_interaction)\.gd")]
CONTEXTS = {  # msgctxt -> was ein Übersetzer dazu wissen muss
	"controls": "Taste oder Eingabe, Seite „Steuerung“",
	"Mehrzahl": "hier die Mehrzahl, ohne diesen Zusatz die Einzahl",
	"Kurzname": "Aufschrift der Taste im kleinen Kästchen einer Fähigkeit. „Enter“ und „PgUp“ passen gerade noch, „Space“, „Home“, „Down“ und „Pause“ sind zu breit",
	"Dezimalzeichen": "Zeichen zwischen den ganzen und den Bruchteilen einer Zahl",
	"Datum": "$1 = Tag, $2 = Monat, $3 = Jahr"}

# Deutsche Wörter, die mehrere Bedeutungen haben oder allein nicht verständlich sind: was hier gemeint ist. Steht in en.po über dem Eintrag.
HINTS = {"Bild": "Überschrift: die Anzeige auf dem Bildschirm", "Ton": "Überschrift: Geräusche und Musik, nicht der Rohstoff", "Gesamt": "Lautstärke insgesamt",
	"Nacht": "Überschrift, darunter: wie hell die Nacht ist", "Hilfe": "Überschrift, darunter: der Kasten „Nächster Schritt“", "An": "eingeschaltet", "Aus": "ausgeschaltet",
	"Einfach": "Stufe der Schatten: grob", "Schön": "Stufe der Schatten: fein", "Schnell": "Spielmodus: kurze Partie", "Lang": "Spielmodus: lange Partie",
	"Karte": "die Kartenansicht", "Figur": "die Figur des Spielers", "Platz": "Platz für eine Verzauberung: „(Werkzeug, 1 Platz)“", "Plätze": "Plätze für Verzauberungen: „(Werkzeug, 2 Plätze)“",
	"Block": "Entfernung: „1 Block“", "Blöcke": "Entfernung: „12 Blöcke“", "N O S W": "Himmelsrichtungen auf dem Kompass, durch Leerzeichen getrennt",
	"Wehr": "Überschrift über Kaserne, Burg, Türmen und Tor", "Werkstätten": "Überschrift über Werkbank, Schmelze, Schmiede und Pulvermühle",
	"Bauen": "Überschrift über den Rezepten für Baublöcke, außerdem die Antwort, wenn man Leute zu einer Baustelle schickt", "Reparieren": "Antwort, wenn man Leute zu einem beschädigten Haus schickt",
	"Hingehen": "Antwort, wenn man Leute an eine Stelle schickt", "Gegner": "Das fremde Dorf. Am Ende der Partie stehen dahinter Volk und Schwierigkeitsgrad",
	"keine": "keine Klasse", "nichts": "„Reparieren kostet nichts“", "oder": "kleines Schild zwischen zwei Kästchen: Nur eins von beiden geht", "Geschafft": "das Portal stand lange genug",
	"Einschalten": "das Große Portal", "Lager": "Haus, in das die Leute Rohstoffe bringen, kein Zeltlager", "Schmelze": "das Haus", "Schmelzen": "die Forschung, eine Tätigkeit",
	"Schreiber": "Forschung: mehrere Leute, die schreiben", "Vorarbeiter": "Forschung: mehrere Leute", "Wächter": "Forschung: mehrere Leute", "Garde": "Forschung: bessere Soldaten",
	"Schütze": "Klasse mit Bogen und Schusswaffen", "Vorbild": "Verbesserung: Der Arbeitsrausch wirkt auch auf die Leute ringsum", "Sparsam": "Verbesserung: Schüsse kosten seltener Munition",
	"Pulver": "Überschrift über den Rezepten mit Schießpulver", "Stock": "Holzstock zum Herstellen", "Erde": "der Block, nicht der Planet", "Pflaster": "gepflasterter Boden",
	"Glück": "Verzauberung: mehr Ausbeute", "Grundlagen": "Überschrift über den einfachsten Rezepten", "Tor": "im Zaun oder in der Mauer", "Menü": "Überschrift nach Esc im Spiel",
	"Umstellen im Startbildschirm": "steht im laufenden Spiel neben der gesperrten Sprachwahl, zwei Zeilen zu je etwa 15 Zeichen", "Verloren": "die Partie", "Gewonnen!": "die Partie", "Ab %s": "%s = ein Zeitalter, davor geht es noch nicht", "Zufall": "steht im leeren Eingabefeld: irgendeine Zahl der Welt",
	"controls:^": "die Taste links neben der 1, auf einer US-Tastatur steht dort `", "controls:´": "die zweite Taste rechts neben der 0, auf einer US-Tastatur steht dort =",
	"Kurzname:N,": "Komma auf dem Ziffernblock, auf einer US-Tastatur ein Punkt", "controls:Num ,": "Komma auf dem Ziffernblock, auf einer US-Tastatur ein Punkt"}
KEYS = {"^", "´", "N,"}  # Zeichen auf deutschen Tasten, für die es auf Englisch ein anderes gibt

# data/*.json: Feld -> Art. Ein Feld, das nach Text aussieht und hier fehlt, meldet --pruefen.
FIELDS = {"name": "Name", "counted": "Name", "title": "Titel", "group": "Titel", "goal_text": "Satz", "description": "Satz", "text": "Satz", "calm_text": "Satz",
	"hello": "Satz", "brief": "Satz", "source": "Satz", "status": "Satz", "done": "Satz", "amount": "Satz", "lacks": "Satz", "site": "Satz", "ready": "Satz", "short": "Taste", "on": "Taste",
	"together": "Taste"}
UNSEEN = re.compile(r"data/(daylight\.json: times|world\.json: land)\.")  # Namen nur für uns
OWN_CONTEXT = {"controls"}  # diese Dateien haben alles für sich: „Ende“, „Punkt“, „Rollen“ sind dort Tasten
TIGHT = {("controls", "short"), ("controls", "name"), ("buildings", "name"), ("buildings", "description"), ("units", "name"), ("units", "description"), ("techs", "name"),
	("classes", "name"), ("classes", "brief"), ("ages", "name"), ("ages", "text"), ("milestones", "name"), ("milestones", "description"), ("guide", "name"), ("guide", "text"), ("modes", "name"),
	("modes", "brief"), ("difficulties", "name"), ("difficulties", "brief"), ("items", "name"), ("settings", "name")}  # größte Länge = der längste deutsche Text an derselben Stelle: Der passt nachweislich

# scripts/**/*.gd: Was in diesen Aufrufen steht, sieht der Spieler nie.
LOG_CALLS = {"note", "print", "printerr", "push_error", "push_warning", "assert"}
NAME_CALLS = {"get_node", "get_node_or_null", "has_node", "find_child", "find_children", "is_class", "create_from_string", "load", "preload",
	"get_theme_font", "get_theme_font_size", "get_theme_color", "get_theme_stylebox", "get_theme_constant", "get_font", "get_color", "get_stylebox", "get_font_size",
	"set_shader_parameter", "set_type_variation", "set_stylebox", "set_color", "set_font", "set_font_size", "set_constant"}
NAME_BEFORE = re.compile(r"(\bname|theme_type_variation|\bbus)\s*(:=|=)\s*$")
SAME = re.compile(r"(Deutsch|English|Sprache / Language|Master|Effects|Music|finds |Mouse %d|Leistung %s\.txt|=== Normal beendet ===)$|(shader_type|void vertex)")  # heißt überall so
AVOID = re.compile(r"\b(Minecraft|Age of Empires|Town Center|Villager|Crafting Table|Hotbar|Clubman|Whirlwind|Windrunner|Rain of Arrows|Frost Nova|Fortune|Efficiency|Sharpness"
	r"|[Aa]rmour|[Cc]olour|[Cc]entre|[Gg]rey|[Dd]efence)\b|['\"]|\.\.\.")  # Namen aus anderen Spielen, britische Schreibung, gerade Anführungszeichen
FORMATS = re.compile(r"%(?:[-+0]*\d*(?:\.\d+)?[sdfxc]|%)")
GAPS = re.compile(r"\{[^{}]*\}|\$\d")
GERMAN = re.compile(r"[äöüßÄÖÜ„]|\b(und|der|das|nicht|ist|ein|eine|einen|mit|für|auf|oder|wird|von|zu|im|dem|den)\b")


def literals(src):
	"""Jede Zeichenkette eines Skripts mit ihren umschließenden Aufrufen [(Name, Nummer der Klammer, wievieltes Argument)] und der Funktion."""
	escapes = {"n": "\n", "t": "\t", "r": "\r"}
	found, stack, i, func, number = [], [], 0, "", 0
	while i < len(src):
		c = src[i]
		if c == "#":
			i = src.find("\n", i) if "\n" in src[i:] else len(src)
			continue
		quote = next((q for q in ('"""', "'''", '"', "'") if src.startswith(q, i)), None)
		if quote:
			prefix = src[i - 1] if i and src[i - 1] in "&^$" or i and re.search(r"(?<!\w)r$", src[max(0, i - 2):i]) else ""
			j, value = i + len(quote), ""
			while not src.startswith(quote, j):
				if src[j] == "\\" and prefix != "r":
					if src[j + 1] == "u":
						value += chr(int(src[j + 2:j + 6], 16))
						j += 6
						continue
					value += escapes.get(src[j + 1], src[j + 1])
					j += 2
					continue
				value += src[j]
				j += 1
			j += len(quote)
			found.append({"start": i, "end": j, "value": value, "prefix": prefix, "calls": [tuple(s) for s in stack], "func": func})
			i = j
			continue
		if c in "([{":
			name = re.search(r"([A-Za-z_]\w*)$", src[max(0, i - 40):i]) if c == "(" else None  # nur der letzte Teil: „say“ von GameData.say
			number += 1
			stack.append([name.group(1) if name and name.group(1) not in ("if", "else", "in", "and", "or", "not", "return", "elif", "while") else
				"[]" if c == "[" and re.search(r"[\w\])]$", src[max(0, i - 1):i]) else "", number, 0])  # daten["name"]: eine Kennung
		elif c in ")]}" and stack:
			stack.pop()
		elif c == "," and stack:
			stack[-1][2] += 1
		elif c == "f" and not (i and (src[i - 1].isalnum() or src[i - 1] == "_")):
			start = re.compile(r"func (\w+)").match(src, i)
			func = start.group(1) if start else func
		i += 1
	return found


def is_text(value):
	"""Sieht das nach einem Text für Menschen aus? Kennungen sind englisch, klein und ohne Leerzeichen."""
	if re.search(r"\d ?%$|%%", value):
		return True
	if not re.search(r"[A-Za-zÄÖÜäöüß]{2}", value) or re.match(r"(res|user|https?)://|[a-z0-9_./*{}%:\[\]-]+$", value):
		return False
	return bool(re.search(r"[äöüßÄÖÜ„“…–·]| .*[A-Za-z]{2}|[A-Za-z]{2}.* |^\W*[A-ZÄÖÜ][a-zäöü]+", value))


def named_call(literal):
	return next((call for call in reversed(literal["calls"]) if call[0]), ("", 0, 0))


def script_texts(path, wrong):
	"""(Kontext, Text, Fundstelle, Art) aus einem Skript. wrong: hier kommt dazu, was zusammengesetzt wird, ohne durch say zu gehen."""
	src = open(os.path.join(ROOT, path), encoding="utf-8").read()
	found = literals(src)
	contexts, spoken = {}, []  # Klammer von say(…) -> zweites Argument; Bereiche der Listen, aus denen say(NAME[…]) liest
	for one in found:
		name, number, place = named_call(one)
		if name == "say" and place == 1:
			contexts[number] = one["value"]
	for name in set(re.findall(r"\bsay\(\s*([A-Z][A-Z_0-9]*)\b", src)):
		for start in re.finditer(r"const %s\b[^=\n]*=\s*" % name, src):
			end = src.find("\n", start.end())
			spoken.append((start.end(), end))
	i = 0
	while i < len(found):
		one = found[i]
		value, end = one["value"], one["end"]
		while i + 1 < len(found) and re.fullmatch(r"\s*(\\\s*)?\+\s*", src[end:found[i + 1]["start"]]) and not re.match(r"\s*(%|\.)", src[found[i + 1]["end"]:]):
			i += 1  # "a" + "b" über zwei Zeilen ist ein Text
			value, end = value + found[i]["value"], found[i]["end"]
		i += 1
		name, number, place = named_call(one)
		said = name == "say" and place == 0
		listed = any(start <= one["start"] < stop for start, stop in spoken) and not re.match(r"\s*:", src[end:])
		before, after = src[max(0, one["start"] - 60):one["start"]], src[end:end + 60]
		if name == "[]" or name == "say" and place == 1 or value in CONTEXTS or one["prefix"] in ("&", "^", "$") or LOG_CALLS & {call[0] for call in one["calls"]}:
			continue
		if not (said or listed) and (not is_text(value) or name in NAME_CALLS or NAME_BEFORE.search(before)):
			continue
		if not re.search(r"\w|[,%]", value) or SAME.match(value):
			continue
		where = "%s: %s" % (path, one["func"] or "oben")
		if not (said or listed) and (re.match(r"[\s)\\]*(%|\+|\.(format|replace)\()", after) or re.search(r"\+\s*\(*$", before)):
			wrong.append("%s: „%s“ wird zusammengesetzt, geht aber nicht durch GameData.say" % (where, value))
		calls = " ".join(call[0].lower() for call in one["calls"]) + " " + before.lower().rsplit("\n", 1)[-1]
		kind = "Knopf" if re.search(r"button|_add_choice|_choice|_tabs", calls) else "Titel" if re.search(r"open_in|_open_page|show_title|heading|title", calls) \
			else "Satz" if len(value.split()) > 3 or re.search(r"[.!?:]$", value) else "Wort"
		yield contexts.get(number, "") if said else "", value, where, kind


def data_texts(path, wrong, names):
	"""Dasselbe aus einer Datei in data/, dazu (Datei, Feld). names: hier kommen alle Kennungen dazu, denn load_json schlägt auch sie nach."""
	name = os.path.basename(path)[:-5]
	data = json.load(open(os.path.join(ROOT, path), encoding="utf-8"))

	def walk(value, trail):
		if isinstance(value, dict):
			for key, child in value.items():
				yield from walk(child, trail + [key])
		elif isinstance(value, list):
			for i, child in enumerate(value):
				many = i == 1 and len(value) == 2 and value[0] == value[1] and isinstance(child, str)
				yield from walk(child, trail + [i] + (["Mehrzahl"] if many else []))
		elif isinstance(value, str):
			context = "Mehrzahl" if trail[-1] == "Mehrzahl" else "Kurzname" if trail[-1] == "short" else name if name in OWN_CONTEXT else ""
			keys = [key for key in trail if isinstance(key, str) and key != "Mehrzahl"]
			field = "together" if keys[0] == "together" else "short" if name == "controls" and keys[0] == "keys" and "short" not in data["keys"][keys[1]] else keys[-1]
			where = "%s: %s" % (path, ".".join(str(key) for key in trail if key != "Mehrzahl"))
			if UNSEEN.match(where):
				return
			if field in FIELDS and not (name == "controls" and field == "group") and (re.search(r"[A-Za-zÄÖÜäöüß]{2}", value) or name == "controls" and value in KEYS):
				yield context, value, where, FIELDS[field], (name, field)
				return
			names.add(value)
			if is_text(value) and field != "pattern":  # Buchstaben für Zutaten
				wrong.append("%s: „%s“ sieht aus wie ein Text, aber das Feld \"%s\" kennt tools/texte.py nicht (FIELDS)" % (where, value, field))
	yield from walk(data, [])


def collect():
	"""{(Kontext, Text): {"where": [Fundstellen], "kind", "max", "part"}} in der Reihenfolge der vier Teile, dazu Fehler und Kennungen."""
	entries, wrong, names, longest = {}, [], set(), {}

	def add(context, text, where, kind, group=None):
		entry = entries.setdefault((context, text), {"where": [], "kind": kind, "groups": set()})
		if where not in entry["where"]:
			entry["where"].append(where)
		if group in TIGHT:
			entry["groups"].add(group)
			longest[group] = max(longest.get(group, 0), len(text))
	for path in sorted(glob.glob("data/*.json", root_dir=ROOT)):
		for found in data_texts(path, wrong, names):
			add(*found)
	for path in sorted(glob.glob("scenes/**/*.tscn", root_dir=ROOT, recursive=True)):
		for field, text in re.findall(r'^(text|tooltip_text|placeholder_text|title) = "((?:[^"\\]|\\.)*)"', open(os.path.join(ROOT, path), encoding="utf-8").read(), re.M):
			if is_text(text):
				add("", unescape(text), "%s: %s" % (path, field), "Satz")
	for path in sorted(glob.glob("scripts/**/*.gd", root_dir=ROOT, recursive=True)):
		for found in script_texts(path, wrong):
			add(*found)
	for entry in entries.values():
		entry["max"] = min((longest[group] for group in entry.pop("groups")), default=0)
		entry["part"] = next((part for part, pattern in PART_OF if re.search(pattern, entry["where"][0])), 1)
	return dict(sorted(entries.items(), key=lambda item: item[1]["part"])), wrong, names  # sorted behält sonst die Reihenfolge


def escape(text):
	return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")


def unescape(text):
	return re.sub(r"\\(.)", lambda found: {"n": "\n", "t": "\t"}.get(found.group(1), found.group(1)), text)


def read_po(path):
	"""[(Kontext, Text, Übersetzung, eigene Bemerkungen)] ohne den Kopf. Bemerkungen beginnen mit „# “, die mit „#. “ schreibt dieses Werkzeug."""
	entries, now, field, notes = [], {}, "", []

	def close():
		if now.get("msgid"):
			entries.append((now.get("msgctxt", ""), now["msgid"], now.get("msgstr", ""), now["notes"]))
	for line in open(path, encoding="utf-8").read().splitlines() + ["msgid"]:
		line = line.strip()
		if line.startswith("# "):
			notes.append(line)
		start = re.match(r'(msgctxt|msgid|msgstr)\b\s*(?:"(.*)")?$', line)
		if start and (start.group(1) == "msgctxt" or start.group(1) == "msgid" and field != "msgctxt"):
			close()
			now, notes = {"notes": notes}, []
		if start:
			field = start.group(1)
			now[field] = unescape(start.group(2) or "")
		elif line.startswith('"') and field:
			now[field] += unescape(line[1:-1])
	return entries


def write_po(path, entries, table):
	with open(path, "w", encoding="utf-8", newline="\n") as file:
		file.write(HEAD)
		for (context, text), entry in entries.items():
			translation, notes = table.get((context, text), ("", []))
			about = [entry["kind"], CONTEXTS.get(context), HINTS.get(context + ":" + text if context else text), context == "controls" and text.startswith("der ") and "im Satz nach „liegt auf“",
				entry["max"] and "höchstens %d Zeichen" % entry["max"]]
			file.write("\n" + "".join(note + "\n" for note in notes) + "#. %s\n" % " · ".join(note for note in about if note) + "".join("#. %s\n" % where for where in entry["where"][:6]))
			file.write(('msgctxt "%s"\n' % escape(context) if context else "") + 'msgid "%s"\nmsgstr "%s"\n' % (escape(text), escape(translation)))


def problems(entries, rows, whole=True):
	"""Was an einer Tabelle nicht stimmt, je Zeile ein Satz. whole: Es ist die ganze, nicht nur ein Teil."""
	found, table = [], {}
	known = {(row[0], row[1]): row[2] for row in read_po(TABLE)} if not whole and os.path.exists(TABLE) else {}
	for context, text, translation, _ in rows:
		if (context, text) in table:
			found.append("steht doppelt da: „%s“" % text)
		table[(context, text)] = translation
	known.update(table)
	for key in table:
		if key not in entries:
			found.append("gibt es im Spiel nicht (mehr): „%s“%s" % (key[1], " (%s)" % key[0] if key[0] else ""))
	for key in entries if whole else []:
		if key not in table:
			found.append("fehlt in der Tabelle: „%s“ (%s). Auffrischen mit python3 tools/texte.py" % (key[1], entries[key]["where"][0]))
	for (context, text), translation in table.items():
		if not translation:
			continue
		at = "„%s“ → “%s”: " % (text, translation)
		if FORMATS.findall(text) != FORMATS.findall(translation):
			found.append(at + "%s, %d und %% müssen dieselben sein, in derselben Reihenfolge")
		if sorted(GAPS.findall(text)) != sorted(GAPS.findall(translation)):
			found.append(at + "die Platzhalter in Klammern sind nicht dieselben")
		if re.match(r"\s*", text).group() != re.match(r"\s*", translation).group() or re.search(r"\s*$", text).group() != re.search(r"\s*$", translation).group():
			found.append(at + "Leerzeichen am Anfang oder Ende fehlt oder ist zu viel")
		if GERMAN.search(translation):
			found.append(at + "da steht noch Deutsch")
		if AVOID.search(translation):
			found.append(at + "„%s“ bitte anders (Namen aus anderen Spielen nie, amerikanische Schreibung, “ ” ’ und … statt \" ' und ...)" % AVOID.search(translation).group())
		if text.count(" · ") != translation.count(" · ") or text.startswith("Kein Platz (") and " (" not in translation:
			found.append(at + "„ · “ und „ (“ bleiben: Dort trennt das Spiel den Satz")
		again = known.get(("", translation), "")  # Godot schlägt beim Anzeigen noch einmal nach, was schon englisch ist
		if again and again != translation:
			found.append(at + "ist zugleich ein deutscher Schlüssel und würde zu “%s”" % again)
		if context and translation == text and known.get(("", text), text) not in ("", text):
			found.append(at + "gleich wie Deutsch, aber ohne den Zusatz „%s“ heißt es “%s”: Das käme dann auch hier" % (context, known[("", text)]))
		if (context, text) in entries and entries[(context, text)]["kind"] == "Taste" and 0 < entries[(context, text)]["max"] < len(translation):
			found.append(at + "höchstens %d Zeichen, sonst passt es nicht ins Kästchen" % entries[(context, text)]["max"])
	return found


def main(args):
	entries, wrong, names = collect()
	mode = args[0] if args else ""
	rows = read_po(TABLE) if os.path.exists(TABLE) else []
	table = {(row[0], row[1]): (row[2], row[3]) for row in rows}
	if mode in ("--pruefen", "--fertig"):
		part = args[1:]
		found = problems(entries, read_po(part[0]) if part else rows, not part)
		if not part:
			found += wrong + ["„%s“ ist ein Text und zugleich eine Kennung in data/: load_json übersetzte sie mit" % name for name in sorted(names & {key[1] for key in entries if key[0] not in ("Dezimalzeichen", "Datum")})]
			if "fuzzy" in open(TABLE, encoding="utf-8").read():
				found.append("Das Wort „fuzzy“ darf nicht vorkommen: Godot überspringt den Eintrag dann")
		done = {(row[0], row[1]): row[2] for row in (read_po(part[0]) if part else rows)}
		missing = [key[1] for key in done if not done[key]]
		if mode == "--fertig":
			found += ["noch nicht übersetzt: „%s“" % text for text in missing]
		long = ["Hinweis, länger als der längste deutsche Text an dieser Stelle (%d Zeichen): “%s”" % (entries[key]["max"], done[key])
			for key in done if key in entries and entries[key]["kind"] != "Taste" and 0 < entries[key]["max"] < len(done[key])]
		print("\n".join(long + found + ["%d Texte, %d übersetzt, %d Fehler" % (len(done), len(done) - len(missing), len(found))]))
		return int(bool(found))
	if mode == "--json":
		print(json.dumps([{"text": text, "context": context, "part": entry["part"], "kind": entry["kind"], "where": entry["where"],
			"placeholders": GAPS.findall(text) + FORMATS.findall(text), "max": entry["max"]} for (context, text), entry in entries.items()], ensure_ascii=False, indent=1))
	elif mode == "--liste":
		for number, title in enumerate(PARTS, 1):
			print("\n== %s ==" % title)
			for key, entry in entries.items():
				if entry["part"] == number:
					print("%s\n    %s\n" % (key[1].replace("\n", " / "), table.get(key, ("", []))[0].replace("\n", " / ") or "(fehlt)"))
	elif mode == "--mehrfach":
		for (context, text), entry in entries.items():
			if len({where.split(":")[0] for where in entry["where"]}) > 1 or sum(key[1] == text for key in entries) > 1:
				print("„%s“%s: %s" % (text, " [%s]" % context if context else "", ", ".join(entry["where"])))
	elif mode == "--teile":
		os.makedirs(args[1], exist_ok=True)
		for number in range(1, len(PARTS) + 1):
			write_po(os.path.join(args[1], "teil_%d.po" % number), {key: entry for key, entry in entries.items() if entry["part"] == number}, table)
	elif mode in ("", "--einsetzen"):
		for path in args[1:]:
			for context, text, translation, notes in read_po(path):
				if (context, text) not in entries:
					print("Gibt es im Spiel nicht: „%s“ (%s)" % (text, path))
				elif translation:
					table[(context, text)] = (translation, notes)
		for key in table:
			if key not in entries and table[key][0]:
				print("Entfallen: „%s“ → “%s”" % (key[1], table[key][0]))
		os.makedirs(os.path.dirname(TABLE), exist_ok=True)
		write_po(TABLE, entries, table)
	else:
		print(__doc__)
		return 1
	if mode in ("", "--einsetzen", "--teile"):
		for number, title in enumerate(PARTS, 1):
			mine = [key for key in entries if entries[key]["part"] == number]
			print("Teil %d, %s: %d Texte, %d Wörter, %d übersetzt" % (number, title, len(mine), sum(len(key[1].split()) for key in mine), sum(bool(table.get(key, ("",))[0]) for key in mine)))
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
