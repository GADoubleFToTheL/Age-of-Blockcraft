class_name SaveGame
extends RefCounted
## Spielstände: je Speicherplatz der letzte Stand und der vorige, dazu das Spiel, das vorher auf dem Platz war. Eine Datei besteht
## aus drei Teilen: Kopfdaten (für den Startbildschirm), der ganze Stand, dann eine Prüfzahl über beides, an der jeder Schaden auffällt.
## Geschrieben wird mit Godots eigenem Format (wie store_var): das behält ganze Zahlen und Block-Koordinaten, anders als JSON.

enum {LAST, PREVIOUS, OTHER_GAME}  ## der letzte Stand, der davor, das vorige Spiel (von vor „Neues Spiel“ auf diesem Platz)

const VERSION: int = 1  ## erhöhen, wenn sich der Aufbau des Spielstands ändert: ältere Stände werden dann abgelehnt
const WORLD_VERSION: int = 2  ## die neueste Rechnung der Welt, die dieses Spiel kennt (LandGenerator)
const SLOTS: int = 3
const NO_SAVE: String = "Kein Spielstand"
const BROKEN: String = "Der Spielstand ist beschädigt"
## Was der Startbildschirm und die Welt ungeprüft benutzen. Stände von früher haben keine Prüfzahl: dort fällt ein Schaden sonst
## erst als Skriptfehler auf, und der beendet die gebaute Fassung.
const TYPES: Dictionary = {"mode": TYPE_STRING, "difficulty": TYPE_STRING, "class": TYPE_STRING, "saved_at": TYPE_STRING,
	"game_version": TYPE_STRING, "game": TYPE_INT, "branch": TYPE_INT, "level": TYPE_INT, "version": TYPE_INT, "play_time": TYPE_FLOAT, "block_names": TYPE_ARRAY, "world": TYPE_DICTIONARY, "terrain": TYPE_DICTIONARY,
	"player": TYPE_DICTIONARY, "villages": TYPE_ARRAY, "forest": TYPE_DICTIONARY, "finds": TYPE_DICTIONARY, "lights": TYPE_DICTIONARY, "paths": TYPE_PACKED_INT32_ARRAY, "by_hand": TYPE_DICTIONARY, "ai": TYPE_DICTIONARY, "end": TYPE_DICTIONARY, "daytime": TYPE_FLOAT}

static var dir: String = "user://saves"  ## Tests schreiben woanders hin
static var settle_seconds: float = 60.0  ## so lange gilt ein Stand als vielleicht noch nicht auf der Platte (_too_soon)
static var _known: Dictionary = {}  ## Platz -> Kennung des Stands, den dieses Spiel geladen, geschrieben oder angekündigt hat (remember)
static var _own: Dictionary = {}  ## dasselbe ohne den angekündigten: „Neues Spiel“ kündigt nur an, der Stand dort ist aus einem anderen Spiel
static var _sound: Dictionary = {}  ## [Größe, Zeit] der Dateien, die dieses Spiel schon geprüft hat (_is_sound)
static var _classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH).get("classes", {})


static func path(slot: int) -> String:
	return "%s/slot_%d.sav" % [dir, slot]


static func previous_path(slot: int) -> String:
	return "%s/slot_%d_previous.sav" % [dir, slot]


## Das vorige Spiel dieses Platzes. Weiterspielen ersetzt es nie, erst ein weiteres „Neues Spiel“ (davor warnt der Startbildschirm).
static func other_game_path(slot: int) -> String:
	return "%s/slot_%d_other_game.sav" % [dir, slot]


static func _file(slot: int, which: int) -> String:
	return [path(slot), previous_path(slot), other_game_path(slot)][which]


## Zwischenname: Der bisherige Stand wartet hier, bis der neue sicher liegt. Dann erst wird er zum vorigen.
static func replaced_path(slot: int) -> String:
	return previous_path(slot) + ".tmp"


## Beschädigte Dateien werden nie gelöscht, sondern durchnummeriert danebengelegt.
static func damaged_path(slot: int, number: int) -> String:
	return "%s/slot_%d_damaged_%d.sav" % [dir, slot, number]


## Ebenso heile Stände, die ihren Platz verlieren (_move_over): Der Startbildschirm zeigt sie nicht mehr, aber keiner ist weg.
## shortcut: ohne Obergrenze (rund 1 MB je Datei), nötig erst, wenn jemand Hunderte Spiele auf demselben Platz beginnt
static func kept_path(slot: int, number: int) -> String:
	return "%s/slot_%d_replaced_%d.sav" % [dir, slot, number]


static func write(slot: int, header: Dictionary, state: Dictionary) -> bool:
	return store(slot, pack(header, state))


## Kopfdaten und Stand als Bytes. Was sich danach im Spiel ändert, kommt nicht mehr hinein.
static func pack(header: Dictionary, state: Dictionary) -> PackedByteArray:
	header["version"] = VERSION
	header["checksum"] = true  # fehlt hinten die Prüfzahl, ist die Datei abgeschnitten und nicht von früher
	return _record(header) + _record(state)


## Schreibt erst in eine Zwischendatei und liest sie zur Probe. Dann macht der bisherige Stand Platz, die Zwischendatei bekommt
## ihren richtigen Namen, und zuletzt wird der bisherige zum vorigen. Scheitert etwas davon, kommt er zurück: false heißt, es liegt
## alles da wie vorher. Geht der Rechner mittendrin aus, räumt _recover auf.
static func store(slot: int, content: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	_recover(slot)
	content = content + _record(_checksum(content))
	var last: String = path(slot)
	var tmp: String = last + ".tmp"
	if not write_file(tmp, content):
		return false
	var room: bool = not FileAccess.file_exists(last) \
		or (_move_over(last, replaced_path(slot), slot) if _is_sound(last) else _set_aside(last, slot))
	if not (room and move(tmp, last)):
		if not FileAccess.file_exists(last):
			move(replaced_path(slot), last)
		if FileAccess.file_exists(last):  # sonst ist die Zwischendatei der letzte Stand und bleibt liegen
			DirAccess.remove_absolute(tmp)
		return false
	_sound[_stamp(last)] = true
	if _too_soon(slot) and FileAccess.get_md5(replaced_path(slot)) == _own.get(slot, ""):
		DirAccess.remove_absolute(replaced_path(slot))
	else:
		_make_previous(slot)  # auch einen ganz jungen, wenn ihn ein zweites Fenster geschrieben hat
	_own[slot] = FileAccess.get_md5(last)
	_known[slot] = _own[slot]
	return true


## Wer zweimal kurz nacheinander speichert, behält den älteren vorigen: sonst träfe ein Stromausfall beide.
static func _too_soon(slot: int) -> bool:
	return _is_young(replaced_path(slot)) and _is_sound(previous_path(slot)) and supersedes(_header(path(slot)), _header(replaced_path(slot)))


## Das Betriebssystem bringt Geschriebenes erst nach einigen Sekunden wirklich auf die Platte, und Godot kann das nicht erzwingen.
static func _is_young(file_path: String) -> bool:
	return absf(Time.get_unix_time_from_system() - FileAccess.get_modified_time(file_path)) < settle_seconds


## Der ersetzte Stand wird zum vorigen; ist er aus einem anderen Spiel als der letzte oder tauscht mit ihm (swapped), zum vorigen
## Spiel. Klappt das nicht gleich, holt _recover es nach.
static func _make_previous(slot: int, swapped: bool = false) -> void:
	var replaced: String = replaced_path(slot)
	var game: int = _game(path(slot))
	# Der letzte Stand des anderen Spiels war kaputt und ist schon beiseitegelegt: Dann bleibt von ihm der vorige.
	if not FileAccess.file_exists(replaced) and _previous_moves_on(slot, game):
		move(previous_path(slot), replaced)
	if not FileAccess.file_exists(replaced):
		return
	if not _is_sound(replaced):
		_set_aside(replaced, slot)
	else:
		_move_over(replaced, previous_path(slot) if not swapped and game in [_game(replaced), -1] else other_game_path(slot), slot)


## Ist der vorige Stand aus einem anderen Spiel als diesem und das als voriges Spiel nicht schon genauso weit da (egal in welcher Fassung)?
static func _previous_moves_on(slot: int, game: int) -> bool:
	return not _game(previous_path(slot)) in [game, -1] and not supersedes(_header(other_game_path(slot)), _header(previous_path(slot)), ["game"])


## Was auf dem Startbildschirm keinen Platz mehr hat, sobald hier dieses Spiel gespeichert ist (header: seine Kopfdaten, {} = ein neues).
static func displaced(slot: int, header: Dictionary) -> Array:
	_recover(slot)
	var game: int = header.get("game", 0)
	var last: int = _game(path(slot))
	var result: Array = [PREVIOUS]
	if not last in [game, -1]:  # der letzte wird zum vorigen Spiel
		result = [PREVIOUS, OTHER_GAME]
	elif last == -1 and _previous_moves_on(slot, game):
		result = [OTHER_GAME]
	return result.filter(func(which: int) -> bool: return not supersedes(header, _header(_file(slot, which))))


## Kennung des Spiels, aus dem dieser Stand ist; -1 = er fehlt oder ist kaputt.
static func _game(file_path: String) -> int:
	return int(_header(file_path).get("game", -1))


## Kopfdaten einer Datei, ohne gleich den ganzen Stand auszupacken; leer, wenn sie fehlt oder kaputt ist.
static func _header(file_path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ) if _is_sound(file_path) else null
	var header: Variant = null if file == null else file.get_var()
	if header is Dictionary and header.get("game", 0) != 0:
		return header
	var parts: Array = _load(file_path)  # von früher: Die Kennung steckt im Inhalt
	return {} if parts.is_empty() else parts[0]


static func _set_aside(file_path: String, slot: int) -> bool:
	var name_of: Callable = damaged_path if _load(file_path).is_empty() else kept_path
	var number: int = 1
	while FileAccess.file_exists(name_of.call(slot, number)):
		number += 1
	return move(file_path, name_of.call(slot, number))


## Umbenennen, auch wenn schon etwas so heißt. Überschrieben wird nur, was ein Stand überflüssig macht, der sicher auf der Platte
## liegt. Alles andere kommt vorher beiseite, das vorige Spiel immer: Es stand auf dem Startbildschirm.
static func _move_over(from: String, to: String, slot: int) -> bool:
	if FileAccess.file_exists(to):
		var other: String = other_game_path(slot)
		var spare: bool = to != other and [from, other].any(func(file_path: String) -> bool:
			return not _is_young(file_path) and supersedes(_header(file_path), _header(to)))
		if not spare and not _set_aside(to, slot):
			return false
	return move(from, to)


## Macht der erste Stand den zweiten überflüssig (Kopfdaten)? Nur im selben Spiel, wenn er mindestens so weit gespielt ist, und in
## derselben Fassung: Eine ältere lädt den Stand einer neueren gar nicht, oder es fehlt danach etwas (keep_whole).
static func supersedes(newer: Dictionary, older: Dictionary, same: Array = ["game", "version", "game_version", "block_names", "branch"]) -> bool:
	return not newer.is_empty() and same.all(func(key: String) -> bool: return newer.get(key) == older.get(key)) \
		and float(newer.get("play_time", 0.0)) >= float(older.get("play_time", 0.0))


## Schreibt eine Datei und liest sie zur Probe: Ein volles Laufwerk fällt beim Schreiben nicht auf, erst die Datei ist dann zu kurz.
static func write_file(file_path: String, content: PackedByteArray) -> bool:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(content)
	file.close()
	if FileAccess.get_file_as_bytes(file_path) != content:
		DirAccess.remove_absolute(file_path)
		return false
	return true


## Umbenennen mit etwas Geduld: Virenscanner halten frisch geschriebene Dateien unter Windows kurz fest.
static func move(from: String, to: String) -> bool:
	for i: int in 10:
		if DirAccess.rename_absolute(from, to) == OK:
			return true
		if not FileAccess.file_exists(from):
			break
		OS.delay_msec(50)
	return false


## Beim letzten Speichern ging der Rechner aus, bevor alles seinen richtigen Namen hatte. Die Zwischendatei ist dann der letzte
## Stand, wenn der fehlt oder kaputt ist, und der ersetzte wird zum vorigen.
static func _recover(slot: int) -> void:
	var tmp: String = path(slot) + ".tmp"
	if FileAccess.file_exists(tmp) and (not FileAccess.file_exists(path(slot))
			or not _is_sound(path(slot)) and _is_sound(tmp) and _set_aside(path(slot), slot)):
		move(tmp, path(slot))
	if not FileAccess.file_exists(replaced_path(slot)):
		return
	if not FileAccess.file_exists(path(slot)):
		move(replaced_path(slot), path(slot))
	elif not _too_soon(slot):
		_make_previous(slot)


## Der Spieler nimmt den vorigen Stand oder das vorige Spiel: Er rückt an die Stelle des letzten. Ist der heil (beim vorigen Stand dann
## aus einer anderen Fassung), wird er zum vorigen Spiel, sonst kommt er beiseite. false = es ging nicht, nichts ist verloren.
static func take(slot: int, which: int) -> bool:
	_recover(slot)
	var last: String = path(slot)
	if not _is_sound(_file(slot, which)):
		return false
	var swap: bool = not _load(last).is_empty() and (which == OTHER_GAME or not FileAccess.file_exists(other_game_path(slot)))
	if FileAccess.file_exists(last) and not (_move_over(last, replaced_path(slot), slot) if swap else _set_aside(last, slot)):
		return false
	if not move(_file(slot, which), last):
		move(replaced_path(slot), last)
		return false
	_make_previous(slot, swap)
	return true


## Räumt den ganzen Platz. Gelöscht wird nichts, jede Datei liegt danach beiseite, auch die Zwischendateien: Sonst holte _recover eine
## davon beim nächsten Blick zurück. Der letzte Stand geht zuletzt. false = etwas ließ sich nicht umbenennen und liegt noch da.
static func clear(slot: int) -> bool:
	_recover(slot)
	return [path(slot) + ".tmp", replaced_path(slot), previous_path(slot), other_game_path(slot), path(slot)].all(func(file_path: String) -> bool:
		return not FileAccess.file_exists(file_path) or _set_aside(file_path, slot))


## Der letzte Stand ist aus einer neueren Fassung, und hier fehlt etwas daraus. Schon beim Beenden wird er überschrieben. Damit ihn die
## neuere noch anbietet, steht er deshalb auch als voriges Spiel da. false = dort liegt ein anderes, dann bleibt nur seine Datei.
static func keep_whole(slot: int) -> bool:
	var other: String = other_game_path(slot)
	if _game(other) == _game(path(slot)) and not supersedes(_header(other), _header(path(slot))):
		_set_aside(other, slot)  # ein unvollständiger Rest desselben Spiels: Der volle Stand ist mehr wert
	if not FileAccess.file_exists(other) and DirAccess.copy_absolute(path(slot), other) != OK:
		DirAccess.remove_absolute(other)
	return supersedes(_header(other), _header(path(slot)))


## Liegt auf dem Platz ein Stand (auch ein unlesbarer)?
static func exists(slot: int) -> bool:
	_recover(slot)
	return [LAST, PREVIOUS, OTHER_GAME].any(func(which: int) -> bool: return FileAccess.file_exists(_file(slot, which)))


## Kopfdaten eines Stands dieses Platzes: Modus, Spielzeit, Datum, Block-Namen ({} = leer oder beschädigt).
static func read_header(slot: int, which: int = LAST) -> Dictionary:
	return _read(slot, 0, which)


## Der ganze Stand ({} = leer oder beschädigt).
static func read(slot: int, which: int = LAST) -> Dictionary:
	if which == LAST:
		_recover(slot)
		_own[slot] = FileAccess.get_md5(path(slot))
		_known[slot] = _own[slot]
	return _read(slot, 1, which)


static func _read(slot: int, index: int, which: int) -> Dictionary:
	_recover(slot)
	var parts: Array = _load(_file(slot, which))
	return {} if parts.is_empty() else parts[index]


## Was jetzt auf dem Platz liegt, darf dieses Spiel ohne Rückfrage überschreiben.
static func remember(slot: int) -> void:
	_recover(slot)
	_own.erase(slot)
	_known[slot] = _seen(slot)


## Kennung dessen, was auf dem Platz liegt. Bis ein neues Spiel zum ersten Mal speichert, zählt das vorige Spiel mit: Dann verliert es
## seinen Platz.
static func _seen(slot: int) -> String:
	return FileAccess.get_md5(path(slot)) + ("" if _own.has(slot) else FileAccess.get_md5(other_game_path(slot)))


## Liegt auf dem Platz ein heiler Stand, der erst nach dem Laden oder letzten Speichern dieses Spiels dorthin kam (zweites
## Fenster, hineinkopiert)? Dann seine Kennung, sonst "". Vor dem Überschreiben fragt das Spiel (world.gd).
static func other_save(slot: int) -> String:
	_recover(slot)
	var found: String = _seen(slot)
	return "" if found == _known.get(slot, "") or _load(path(slot)).is_empty() else found


## Ist die Datei heil? Was dieses Spiel schon geprüft hat und seitdem gleich groß und gleich alt ist, packt es nicht noch einmal aus:
## Bei großen Ständen dauert das fast ein ganzes Bild.
static func _is_sound(file_path: String) -> bool:
	return FileAccess.file_exists(file_path) and (_sound.has(_stamp(file_path)) or not _load(file_path).is_empty())


static func _stamp(file_path: String) -> Array:
	return [FileAccess.get_size(file_path), FileAccess.get_modified_time(file_path)]


## Kopfdaten und Stand einer Datei; leer, wenn sie fehlt oder beschädigt ist.
static func _load(file_path: String) -> Array:
	var content: PackedByteArray = FileAccess.get_file_as_bytes(file_path)
	var parts: Array[PackedByteArray] = []
	var at: int = 0
	while at + 4 <= content.size() and parts.size() < 3:
		var end: int = at + 4 + content.decode_u32(at)
		if end > content.size():
			return []
		parts.append(content.slice(at + 4, end))
		at = end
	if parts.size() < 2 or at != content.size():
		return []
	if parts.size() == 3 and parts[2] != var_to_bytes(_checksum(content.slice(0, at - parts[2].size() - 4))):
		return []
	var header: Variant = bytes_to_var(parts[0])
	var state: Variant = bytes_to_var(parts[1])
	if not (header is Dictionary and state is Dictionary):
		return []
	# Von früher, ohne Prüfzahl: Heil ist die Datei, wenn sie wieder gepackt genau dieselben Bytes ergibt.
	if parts.size() == 2 and (header.has("checksum") or var_to_bytes(header) != parts[0] or var_to_bytes(state) != parts[1]):
		return []
	for part: Dictionary in [header, state]:
		for key: String in TYPES:
			if part.has(key) and typeof(part[key]) != TYPES[key]:
				return []
	if header.get("game", 0) == 0:  # von früher, ohne Kennung: Der Inhalt ist eine. Wer hier weiterspielt, nimmt sie mit.
		header["game"] = _checksum(content).decode_u32(0)
	_sound[_stamp(file_path)] = true
	return [header, state]


## Ein Teil der Datei, so wie store_var ihn schreibt: Länge, dann Inhalt.
static func _record(value: Variant) -> PackedByteArray:
	var content: PackedByteArray = var_to_bytes(value)
	var result := PackedByteArray([0, 0, 0, 0])
	result.encode_u32(0, content.size())
	return result + content


## MD5: Gegen Absicht muss die Prüfzahl nicht schützen, und sie rechnet viermal so schnell wie SHA-256 (jedes Speichern hält das Bild an).
static func _checksum(content: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(content)
	return context.finish()


## Warum dieser Spielstand nicht geladen werden kann ("" = er kann). block_names: Blöcke aus blocks.json in ihrer
## Reihenfolge; modes: data/modes.json.
## Das Gelände merkt sich Blöcke als Nummer in dieser Reihenfolge: neue Blöcke am Ende der Datei sind in Ordnung,
## umsortierte oder entfernte machen alte Stände unbrauchbar.
static func problem(header: Dictionary, block_names: Array, modes: Dictionary) -> String:
	if header.is_empty():
		return NO_SAVE
	if int(header.get("version", 0)) != VERSION:
		return "Stammt aus einer anderen Spielversion"
	if not modes.has(header.get("mode", "")):
		return "Den Spielmodus gibt es nicht mehr"
	var saved: Array = header.get("block_names", [])
	var class_id: String = header.get("class", "")  # "" = von früher, dann wird sie noch gewählt
	if saved.size() > block_names.size() and saved.slice(0, block_names.size()) == block_names \
			or not class_id.is_empty() and not _classes.has(class_id) or header.get("world", {}).get("version", 0) > WORLD_VERSION:
		return "Stammt aus einer neueren Spielversion"
	if saved != block_names.slice(0, saved.size()):
		return "Passt nicht mehr zu den Blöcken des Spiels"
	return ""


## Wie problem, aber für einen Stand dieses Platzes: erkennt auch Schäden.
static func slot_problem(slot: int, block_names: Array, modes: Dictionary, which: int = LAST) -> String:
	if not exists(slot) or which != LAST and not FileAccess.file_exists(_file(slot, which)):
		return NO_SAVE
	var header: Dictionary = read_header(slot, which)
	return BROKEN if header.is_empty() else problem(header, block_names, modes)


## Spielzeit als Text, z. B. „1 Std 5 min“ oder „12 min“.
static func play_time_text(seconds: float) -> String:
	var minutes: int = floori(seconds / 60.0)
	return GameData.say("%d min") % minutes if minutes < 60 else GameData.say("%d Std %d min") % [minutes / 60, minutes % 60]
