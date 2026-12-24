class_name SaveGame
extends RefCounted
## Spielstände: je Speicherplatz der letzte Stand und der vorige. Eine Datei besteht aus drei Teilen: Kopfdaten (für den
## Startbildschirm), der ganze Stand, dann eine Prüfzahl über beides, an der jeder Schaden auffällt.
## Geschrieben wird mit Godots eigenem Format (wie store_var): das behält ganze Zahlen und Block-Koordinaten, anders als JSON.

const VERSION: int = 1  ## erhöhen, wenn sich der Aufbau des Spielstands ändert: ältere Stände werden dann abgelehnt
const SLOTS: int = 3
const NO_SAVE: String = "Kein Spielstand"
const BROKEN: String = "Der Spielstand ist beschädigt"
## Was der Startbildschirm und die Welt ungeprüft benutzen. Stände von früher haben keine Prüfzahl: dort fällt ein Schaden sonst
## erst als Skriptfehler auf, und der beendet die gebaute Fassung.
const TYPES: Dictionary = {"mode": TYPE_STRING, "difficulty": TYPE_STRING, "class": TYPE_STRING, "saved_at": TYPE_STRING,
	"game_version": TYPE_STRING, "level": TYPE_INT, "version": TYPE_INT, "play_time": TYPE_FLOAT, "block_names": TYPE_ARRAY, "terrain": TYPE_DICTIONARY,
	"player": TYPE_DICTIONARY, "villages": TYPE_ARRAY, "forest": TYPE_DICTIONARY, "ai": TYPE_DICTIONARY, "end": TYPE_DICTIONARY}

static var dir: String = "user://saves"  ## Tests schreiben woanders hin
static var settle_seconds: float = 60.0  ## so lange gilt ein Stand als vielleicht noch nicht auf der Platte (_too_soon)
static var _known: Dictionary = {}  ## Platz -> Kennung des Stands, den dieses Spiel geladen, geschrieben oder angekündigt hat (remember)
static var _own: Dictionary = {}  ## dasselbe ohne den angekündigten: „Neues Spiel“ kündigt nur an, der Stand dort ist aus einem anderen Spiel
static var _sound: Dictionary = {}  ## [Größe, Zeit] der Dateien, die dieses Spiel schon geprüft hat (_is_sound)


static func path(slot: int) -> String:
	return "%s/slot_%d.sav" % [dir, slot]


static func previous_path(slot: int) -> String:
	return "%s/slot_%d_previous.sav" % [dir, slot]


## Zwischenname: Der bisherige Stand wartet hier, bis der neue sicher liegt. Dann erst wird er zum vorigen.
static func replaced_path(slot: int) -> String:
	return previous_path(slot) + ".tmp"


## Beschädigte Dateien werden nie gelöscht, sondern durchnummeriert danebengelegt.
static func damaged_path(slot: int, number: int) -> String:
	return "%s/slot_%d_damaged_%d.sav" % [dir, slot, number]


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
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(content)
	file.close()
	# Probe: ein volles Laufwerk fällt beim Schreiben nicht auf, erst die Datei ist dann zu kurz.
	if FileAccess.get_file_as_bytes(tmp) != content:
		DirAccess.remove_absolute(tmp)
		return false
	var room: bool = not FileAccess.file_exists(last) \
		or (_move(last, replaced_path(slot)) if _is_sound(last) else _set_aside(last, slot))
	if not (room and _move(tmp, last)):
		if not FileAccess.file_exists(last):
			_move(replaced_path(slot), last)
		if FileAccess.file_exists(last):  # sonst ist die Zwischendatei der letzte Stand und bleibt liegen
			DirAccess.remove_absolute(tmp)
		return false
	if _too_soon(slot) and FileAccess.get_md5(replaced_path(slot)) == _own.get(slot, ""):
		DirAccess.remove_absolute(replaced_path(slot))
	else:
		_make_previous(slot)  # auch einen ganz jungen, wenn er aus einem anderen Spiel ist
	_sound[_stamp(last)] = true
	_known[slot] = FileAccess.get_md5(last)
	_own[slot] = _known[slot]
	return true


## Das Betriebssystem bringt Geschriebenes erst nach einigen Sekunden wirklich auf die Platte, und Godot kann das nicht
## erzwingen. Wer zweimal kurz nacheinander speichert, behält deshalb den älteren vorigen: sonst träfe ein Stromausfall beide.
static func _too_soon(slot: int) -> bool:
	return absf(Time.get_unix_time_from_system() - FileAccess.get_modified_time(replaced_path(slot))) < settle_seconds \
		and _is_sound(previous_path(slot))


## Der ersetzte Stand wird zum vorigen. Klappt das nicht gleich, holt _recover es nach.
static func _make_previous(slot: int) -> void:
	var previous: String = previous_path(slot)
	if not FileAccess.file_exists(replaced_path(slot)):
		return
	if not _is_sound(replaced_path(slot)):
		_set_aside(replaced_path(slot), slot)
	elif not FileAccess.file_exists(previous) or _is_sound(previous) or _set_aside(previous, slot):
		_move(replaced_path(slot), previous)


static func _set_aside(file_path: String, slot: int) -> bool:
	var number: int = 1
	while FileAccess.file_exists(damaged_path(slot, number)):
		number += 1
	return _move(file_path, damaged_path(slot, number))


## Umbenennen mit etwas Geduld: Virenscanner halten frisch geschriebene Dateien unter Windows kurz fest.
static func _move(from: String, to: String) -> bool:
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
		_move(tmp, path(slot))
	if not FileAccess.file_exists(replaced_path(slot)):
		return
	if not FileAccess.file_exists(path(slot)):
		_move(replaced_path(slot), path(slot))
	elif not _too_soon(slot):
		_make_previous(slot)


## Der Spieler nimmt den vorigen Stand: er rückt an die Stelle des letzten. Der ist beschädigt und kommt beiseite, oder er ist heil
## und die beiden tauschen (swap). false = es ging nicht oder ist inzwischen anders, als der Startbildschirm es gezeigt hat
## (zweites Fenster). Dann liegt alles noch da.
static func restore_previous(slot: int, swap: bool = false) -> bool:
	_recover(slot)
	if _load(previous_path(slot)).is_empty():
		return false
	if FileAccess.file_exists(path(slot)):
		if _load(path(slot)).is_empty() == swap:
			return false
		if not (_move(path(slot), replaced_path(slot)) if swap else _set_aside(path(slot), slot)):
			return false
	if not _move(previous_path(slot), path(slot)):
		if swap:
			_move(replaced_path(slot), path(slot))
		return false
	_make_previous(slot)
	return true


## Liegt auf dem Platz ein Stand (auch ein unlesbarer)?
static func exists(slot: int) -> bool:
	_recover(slot)
	return FileAccess.file_exists(path(slot)) or FileAccess.file_exists(previous_path(slot))


## Kopfdaten des Platzes: Modus, Spielzeit, Datum, Block-Namen ({} = leer oder beschädigt). previous: die des vorigen Stands.
static func read_header(slot: int, previous: bool = false) -> Dictionary:
	return _read(slot, 0, previous)


## Der ganze Stand ({} = leer oder beschädigt).
static func read(slot: int, previous: bool = false) -> Dictionary:
	if not previous:
		remember(slot)
		_own[slot] = _known[slot]
	return _read(slot, 1, previous)


static func _read(slot: int, index: int, previous: bool) -> Dictionary:
	_recover(slot)
	var parts: Array = _load(previous_path(slot) if previous else path(slot))
	return {} if parts.is_empty() else parts[index]


## Was jetzt auf dem Platz liegt, darf dieses Spiel ohne Rückfrage überschreiben.
static func remember(slot: int) -> void:
	_recover(slot)
	_known[slot] = FileAccess.get_md5(path(slot))
	_own.erase(slot)


## Liegt auf dem Platz ein heiler Stand, der erst nach dem Laden oder letzten Speichern dieses Spiels dorthin kam (zweites
## Fenster, hineinkopiert)? Dann seine Kennung, sonst "". Vor dem Überschreiben fragt das Spiel (world.gd).
static func other_save(slot: int) -> String:
	_recover(slot)
	var found: String = FileAccess.get_md5(path(slot))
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
	if saved.size() > block_names.size() or saved != block_names.slice(0, saved.size()):
		return "Passt nicht mehr zu den Blöcken des Spiels"
	return ""


## Wie problem, aber für die Datei des Platzes: erkennt auch Schäden. previous: der vorige Stand des Platzes.
static func slot_problem(slot: int, block_names: Array, modes: Dictionary, previous: bool = false) -> String:
	if not exists(slot):
		return NO_SAVE
	var header: Dictionary = read_header(slot, previous)
	return BROKEN if header.is_empty() else problem(header, block_names, modes)


## Spielzeit als Text, z. B. „1:05 h“ oder „12 min“.
static func play_time_text(seconds: float) -> String:
	var minutes: int = floori(seconds / 60.0)
	return "%d min" % minutes if minutes < 60 else "%d:%02d h" % [minutes / 60, minutes % 60]
