class_name Wins
extends RefCounted
## Welche Klasse auf welchem Schwierigkeitsgrad schon gewonnen hat, je Klasse eine Zeile, z. B. „mage=easy,hard“. Eine eigene Datei, damit
## ein gelöschter Spielstand keinen Sieg mitnimmt. Ist sie kaputt, zählt sie als leer: Gewonnene Stände tragen sich beim Laden wieder ein.

static var path: String = "user://siege.cfg"  ## Tests schreiben woanders hin


## Klasse -> gewonnene Grade (ids aus classes.json und difficulties.json).
static func all() -> Dictionary:
	var result: Dictionary = {}
	# Ohne die Datei gilt die Zwischendatei (siehe Options._stored). Als ASCII: UTF-8 meldete bei einer kaputten Datei jedes Zeichen als Fehler.
	for line: String in FileAccess.get_file_as_bytes(path if FileAccess.file_exists(path) else path + ".tmp").get_string_from_ascii().split("\n"):
		var parts: PackedStringArray = line.strip_edges().split("=")
		if parts.size() == 2 and parts[0].is_valid_ascii_identifier():
			result[parts[0]] = Array(parts[1].split(",")).filter(func(id: String) -> bool: return id.is_valid_ascii_identifier())
	return result


## Ohne Klasse (Welt ohne Startbildschirm) zählt nichts.
static func add(class_id: String, difficulty_id: String) -> void:
	var wins: Dictionary = all()
	var readable: bool = FileAccess.get_open_error() == OK or not FileAccess.file_exists(path)  # wie Options.save: sonst fehlten die alten Siege
	var grades: Array = wins.get_or_add(class_id, [])
	if class_id.is_empty() or grades.has(difficulty_id):
		return
	grades.append(difficulty_id)
	var lines: PackedStringArray = []
	for id: String in wins:
		lines.append("%s=%s" % [id, ",".join(wins[id])])
	if not (readable and SaveGame.write_file(path + ".tmp", "\n".join(lines).to_ascii_buffer()) and SaveGame.move(path + ".tmp", path)):
		Program.note("Der Sieg ließ sich nicht merken. Der Spielstand trägt ihn beim nächsten Laden nach.")
