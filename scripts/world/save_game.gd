class_name SaveGame
extends RefCounted
## Spielstände: je Speicherplatz eine Datei. Vorne kleine Kopfdaten (für den Startbildschirm), dahinter der ganze Stand.
## Geschrieben wird mit Godots eigenem Format (store_var): das behält ganze Zahlen und Block-Koordinaten, anders als JSON.

const VERSION: int = 1  ## erhöhen, wenn sich der Aufbau des Spielstands ändert: ältere Stände werden dann abgelehnt
const SLOTS: int = 3

static var dir: String = "user://saves"  ## Tests schreiben woanders hin


static func path(slot: int) -> String:
	return "%s/slot_%d.sav" % [dir, slot]


## Schreibt erst in eine zweite Datei und benennt sie dann um: ein Absturz mitten im Schreiben lässt den alten Stand heil.
static func write(slot: int, header: Dictionary, state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var file := FileAccess.open(path(slot) + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	header["version"] = VERSION
	file.store_var(header)
	file.store_var(state)
	file.close()
	return DirAccess.rename_absolute(path(slot) + ".tmp", path(slot)) == OK


## Kopfdaten des Platzes: Modus, Spielzeit, Datum, Block-Namen ({} = leer oder unlesbar).
static func read_header(slot: int) -> Dictionary:
	return _read(slot, 1)


## Der ganze Stand ({} = leer oder unlesbar).
static func read(slot: int) -> Dictionary:
	return _read(slot, 2)


static func _read(slot: int, index: int) -> Dictionary:
	var file := FileAccess.open(path(slot), FileAccess.READ)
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
		return "Kein Spielstand"
	if int(header.get("version", 0)) != VERSION:
		return "Stammt aus einer anderen Spielversion"
	if not modes.has(header.get("mode", "")):
		return "Den Spielmodus gibt es nicht mehr"
	var saved: Array = header.get("block_names", [])
	if saved.size() > block_names.size() or saved != block_names.slice(0, saved.size()):
		return "Passt nicht mehr zu den Blöcken des Spiels"
	return ""


## Spielzeit als Text, z. B. „1:05 h“ oder „12 min“.
static func play_time_text(seconds: float) -> String:
	var minutes: int = floori(seconds / 60.0)
	return "%d min" % minutes if minutes < 60 else "%d:%02d h" % [minutes / 60, minutes % 60]
