class_name SaveGame
extends RefCounted
## Spielstände: je Speicherplatz eine Datei. Vorne kleine Kopfdaten (für den Startbildschirm), dahinter der ganze Stand.
## Geschrieben wird mit Godots eigenem Format (store_var): das behält ganze Zahlen und Block-Koordinaten, anders als JSON.

const VERSION: int = 1  ## erhöhen, wenn sich der Aufbau des Spielstands ändert: ältere Stände werden dann abgelehnt
const SLOTS: int = 3
const NO_SAVE: String = "Kein Spielstand"
const BROKEN: String = "Die Datei ist beschädigt"

static var dir: String = "user://saves"  ## Tests schreiben woanders hin


static func path(slot: int) -> String:
	return "%s/slot_%d.sav" % [dir, slot]


## Schreibt erst in eine zweite Datei, liest sie zur Probe und benennt sie dann um: ein Absturz oder ein volles
## Laufwerk mitten im Schreiben lässt den alten Stand heil.
static func write(slot: int, header: Dictionary, state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	_recover(slot)
	var tmp: String = path(slot) + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	header["version"] = VERSION
	file.store_var(header)
	file.store_var(state)
	file.close()
	# Probe: ein volles Laufwerk fällt beim Schreiben nicht auf, erst die Datei ist dann zu kurz.
	if _read_file(tmp, 2).size() != state.size():
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, path(slot)) != OK:
		# Windows kann die alte Datei schon gelöscht haben: dann ist die Zwischendatei der einzige Stand und bleibt liegen
		if FileAccess.file_exists(path(slot)):
			DirAccess.remove_absolute(tmp)
		return false
	return true


## Windows ersetzt eine Datei beim Umbenennen in zwei Schritten (alte löschen, neue verschieben). Stürzt der Rechner
## genau dazwischen ab, liegt der fertige Stand noch unter dem Zwischennamen: dann nimm den.
static func _recover(slot: int) -> void:
	if not FileAccess.file_exists(path(slot)) and FileAccess.file_exists(path(slot) + ".tmp"):
		DirAccess.rename_absolute(path(slot) + ".tmp", path(slot))


## Liegt auf dem Platz eine Datei (auch eine unlesbare)?
static func exists(slot: int) -> bool:
	_recover(slot)
	return FileAccess.file_exists(path(slot))


## Kopfdaten des Platzes: Modus, Spielzeit, Datum, Block-Namen ({} = leer oder unlesbar).
static func read_header(slot: int) -> Dictionary:
	return _read(slot, 1)


## Der ganze Stand ({} = leer oder unlesbar).
static func read(slot: int) -> Dictionary:
	return _read(slot, 2)


static func _read(slot: int, index: int) -> Dictionary:
	_recover(slot)
	return _read_file(path(slot), index)


static func _read_file(file_path: String, index: int) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	var value: Variant = null
	for i: int in index:
		if file == null or file.get_position() >= file.get_length():
			return {}
		value = file.get_var()
	return value if value is Dictionary else {}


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


## Wie problem, aber für die Datei des Platzes: prüft auch, ob der ganze Stand lesbar ist (nicht nur die Kopfdaten).
static func slot_problem(slot: int, block_names: Array, modes: Dictionary) -> String:
	if not exists(slot):
		return NO_SAVE
	if read(slot).is_empty():
		return BROKEN
	return problem(read_header(slot), block_names, modes)


## Spielzeit als Text, z. B. „1:05 h“ oder „12 min“.
static func play_time_text(seconds: float) -> String:
	var minutes: int = floori(seconds / 60.0)
	return "%d min" % minutes if minutes < 60 else "%d:%02d h" % [minutes / 60, minutes % 60]
